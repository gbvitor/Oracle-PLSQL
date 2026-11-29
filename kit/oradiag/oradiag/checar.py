"""Regras objetivas e alertas sobre snapshots locais, sem conexão Oracle."""
from __future__ import annotations

from dataclasses import dataclass, asdict

from . import FORMATO
from .cobertura import motivos_gate


@dataclass(frozen=True)
class Achado:
    regra: str
    nivel: str
    objeto: str
    detalhe: str


def _mapa(v, campo):
    if not isinstance(v, dict):
        raise ValueError("campo ausente ou inválido: " + campo)
    return v


def _texto(v, campo):
    if not isinstance(v, str) or not v:
        raise ValueError("campo ausente ou inválido: " + campo)
    return v


def checar(snap: dict) -> dict:
    """Analisa estados registrados; não afirma ausência de problemas fora da captura."""
    _mapa(snap, "snapshot")
    if snap.get("formato") != FORMATO:
        raise ValueError("checar exige snapshot do formato atual")
    schema = _texto(snap.get("schema"), "schema")
    meta = _mapa(snap.get("meta"), "meta")
    if "cobertura" in meta:
        _mapa(meta["cobertura"], "meta.cobertura")
    achados = []

    def add(regra, nivel, obj, detalhe):
        achados.append(Achado(regra, nivel, obj, detalhe))

    # Categoria ausente: cobertura insuficiente (não é ausência de objetos).
    for nome, estado in _mapa(snap.get("objetos", {}), "objetos").items():
        _texto(estado, "objetos." + nome)
        if estado == "INVALID":
            add("OBJ-001", "erro", nome, "Objeto com STATUS INVALID.")

    for nome, t in _mapa(snap.get("tabelas", {}), "tabelas").items():
        _mapa(t, nome)
        cons = _mapa(t.get("constraints"), nome + ".constraints")
        inds = _mapa(t.get("indices"), nome + ".indices")
        tipos = set()
        for k, c in cons.items():
            _mapa(c, k)
            tipos.add(_texto(c.get("tipo"), k + ".tipo"))
            estado = _texto(c.get("status"), k + ".status")
            if type(c.get("validada")) is not bool:
                raise ValueError("campo ausente ou inválido: " + k + ".validada")
            if estado == "DISABLED":
                add("CON-001", "aviso", nome + "." + k, "Constraint desabilitada; confirme a intenção.")
            if not c["validada"]:
                add("CON-002", "aviso", nome + "." + k, "Constraint não validada; confirme os dados existentes.")
        if "P" not in tipos:
            add("TAB-001", "info", nome, "Nenhuma PK encontrada nas constraints capturadas; pode ser intencional.")
        for k, i in inds.items():
            estado = _texto(_mapa(i, k).get("status"), k + ".status")
            if estado == "UNUSABLE":
                add("IDX-001", "erro", nome + "." + k, "Índice com STATUS UNUSABLE.")
            # N/A para índices particionados não significa inválido.

    for nome, t in _mapa(snap.get("triggers", {}), "triggers").items():
        if _texto(_mapa(t, nome).get("status"), nome + ".status") == "DISABLED":
            add("TRG-001", "aviso", nome, "Trigger desabilitado; confirme a intenção.")

    achados.sort(key=lambda a: ({"erro": 0, "aviso": 1, "info": 2}[a.nivel], a.regra, a.objeto))
    motivos = motivos_gate(snap)
    return {"schema": schema, "formato": FORMATO, "cobertura_suficiente": not motivos,
            "limites_cobertura": motivos,
            "resumo": {n: sum(a.nivel == n for a in achados) for n in ("erro", "aviso", "info")},
            "achados": [asdict(a) for a in achados]}


def codigo_saida(res: dict, estrito: bool) -> int:
    if not estrito:
        return 0
    if not res["cobertura_suficiente"]:
        return 2
    return 1 if res["resumo"]["erro"] else 0


def relatorio(res: dict) -> str:
    def cel(v):
        return str(v).replace("|", r"\|").replace("\r", " ").replace("\n", " ")
    out = ["# Verificação do snapshot", "", "Schema: " + cel(res["schema"]),
           "", "Análise restrita às regras e metadados coletados; não certifica integridade do banco.", ""]
    if res["limites_cobertura"]:
        out += ["> Cobertura insuficiente para gate: " + "; ".join(res["limites_cobertura"]), ""]
    out += ["Erros: {erro} · Avisos: {aviso} · Informações: {info}".format(**res["resumo"]), ""]
    if res["achados"]:
        out += ["| Regra | Nível | Objeto | Detalhe |", "|---|---|---|---|"]
        out += ["| {regra} | {nivel} | {objeto} | {detalhe} |".format(**{k: cel(v) for k, v in a.items()})
                for a in res["achados"]]
    else:
        out.append("Nenhum achado nas regras executadas.")
    return "\n".join(out) + "\n"
