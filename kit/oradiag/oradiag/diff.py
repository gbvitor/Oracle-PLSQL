"""Comparação de dois snapshots e relatório em Markdown.

O diff ignora "meta" e "estatisticas" (mudam a cada captura) e compara o resto.
"""
from __future__ import annotations

import difflib
from dataclasses import dataclass, field
from typing import Any

from .cobertura import motivos_gate

CATEGORIAS = [
    ("tabelas", "Tabelas"),
    ("views", "Views"),
    ("codigo", "Código PL/SQL"),
    ("triggers", "Triggers"),
    ("dependencias", "Dependências registradas"),
    ("sequencias", "Sequences"),
    ("sinonimos", "Sinônimos"),
    ("objetos", "Status de objetos"),
]
SUBPARTES = [("colunas", "Colunas"), ("constraints", "Constraints"), ("indices", "Índices")]


@dataclass
class Diferencas:
    so_a: list[str] = field(default_factory=list)
    so_b: list[str] = field(default_factory=list)
    diferentes: dict[str, Any] = field(default_factory=dict)
    iguais: int = 0

    @property
    def vazio(self) -> bool:
        return not (self.so_a or self.so_b or self.diferentes)


def _atributos(a: dict, b: dict, ignorar: tuple[str, ...] = ()) -> dict[str, tuple[Any, Any]]:
    return {k: (a.get(k), b.get(k)) for k in sorted(set(a) | set(b))
            if k not in ignorar and a.get(k) != b.get(k)}


def comparar_dicts(a: dict, b: dict, detalhar=None) -> Diferencas:
    d = Diferencas(so_a=sorted(set(a) - set(b)), so_b=sorted(set(b) - set(a)))
    for k in sorted(set(a) & set(b)):
        if a[k] == b[k]:
            d.iguais += 1
        else:
            d.diferentes[k] = detalhar(a[k], b[k]) if detalhar else (a[k], b[k])
    return d


def _detalhe_tabela(a: dict, b: dict) -> dict[str, Any]:
    det: dict[str, Any] = {"atributos": _atributos(a, b, ignorar=tuple(p for p, _ in SUBPARTES))}
    for parte, _ in SUBPARTES:
        det[parte] = comparar_dicts(a.get(parte, {}), b.get(parte, {}),
                                    lambda x, y: _atributos(x, y))
    return det


def _detalhe_fonte(a: dict, b: dict) -> dict[str, Any]:
    det: dict[str, Any] = {"atributos": _atributos(a, b, ignorar=("fonte", "texto", "hash"))}
    fa, fb = a.get("fonte") or a.get("texto"), b.get("fonte") or b.get("texto")
    if fa is not None and fb is not None:
        det["diff"] = list(difflib.unified_diff(fa, fb, "A", "B", lineterm="", n=2))
    else:
        det["diff"] = None
    return det


def comparar(a: dict, b: dict) -> dict[str, Any]:
    if a.get('formato') != b.get('formato') or a.get('formato') not in (1, 2, 3, 4):
        raise ValueError('formatos de snapshot incompatíveis; recapture os dois com a mesma versão')
    res: dict[str, Any] = {}
    for cat, _ in CATEGORIAS:
        if cat == "dependencias" and a["formato"] < 4:
            continue  # categoria ausente nos formatos anteriores
        detalhar = {"tabelas": _detalhe_tabela, "views": _detalhe_fonte,
                    "codigo": _detalhe_fonte}.get(cat)
        if detalhar is None:
            detalhar = (lambda x, y: (x, y)) if cat == "objetos" else (lambda x, y: _atributos(x, y))
        res[cat] = comparar_dicts(a.get(cat, {}), b.get(cat, {}), detalhar)
    for cat in ("grants_concedidos", "grants_recebidos"):
        sa, sb = set(a.get(cat, [])), set(b.get(cat, []))
        res[cat] = Diferencas(so_a=sorted(sa - sb), so_b=sorted(sb - sa), iguais=len(sa & sb))
    return res


def ha_diferenca(res: dict[str, Diferencas]) -> bool:
    return any(not d.vazio for d in res.values())


def _fmt(v: Any) -> str:
    if v is None:
        return "—"
    if isinstance(v, list):
        return ", ".join(map(str, v)) or "—"
    return str(v).replace("|", "\\|")


def _tabela_atributos(attrs: dict[str, tuple[Any, Any]], prefixo: str = "") -> list[str]:
    return [f"| {prefixo}{k} | {_fmt(va)} | {_fmt(vb)} |" for k, (va, vb) in attrs.items()]


def relatorio(a: dict, b: dict, res: dict[str, Diferencas]) -> str:
    rot_a = f"{a['schema']} @ {a['meta'].get('servico')} ({a['meta'].get('banco')})"
    rot_b = f"{b['schema']} @ {b['meta'].get('servico')} ({b['meta'].get('banco')})"
    out = ["# Comparação de schemas", "",
           f"- **A:** {rot_a}, capturado em {a['meta'].get('capturado_em')}",
           f"- **B:** {rot_b}, capturado em {b['meta'].get('capturado_em')}", ""]
    if a.get("formato") == 1 or b.get("formato") == 1:
        out.append("> Aviso: snapshots legados (formato 1) podem ocultar diferenças de espaços em literais; recapture antes de homologar.")
    elif a.get("formato") == 2 or b.get("formato") == 2:
        out.append("> Aviso: formato 2 não contém todos os atributos estruturais do formato 3; recapture antes de homologar.")
    elif a.get("formato") == 3 or b.get("formato") == 3:
        out.append("> Aviso: formato 3 não registra dependências e ordenação de triggers; recapture antes de homologar.")
    for snap, rot in ((a, "A"), (b, "B")):
        for av in snap["meta"].get("avisos", []):
            out.append(f"> Aviso ({rot}): {av}")
    limitado = False
    for snap, rot in ((a, "A"), (b, "B")):
        motivos = motivos_gate(snap)
        if motivos:
            limitado = True
            out.append(f"> Cobertura não comprovada ({rot}): " + "; ".join(motivos))
    out.append("\nComparação restrita aos metadados coletados. Não comprova igualdade integral do schema.")
    if limitado:
        out.append("Ausências em um lado podem decorrer de visibilidade ou coleta incompleta.")
    out += ["## Resumo", "", "| Categoria | Só em A | Só em B | Diferentes | Iguais |", "|---|---|---|---|---|"]
    nomes = dict(CATEGORIAS) | {"grants_concedidos": "Grants concedidos", "grants_recebidos": "Grants recebidos"}
    for cat, d in res.items():
        out.append(f"| {nomes[cat]} | {len(d.so_a)} | {len(d.so_b)} | {len(d.diferentes)} | {d.iguais} |")
    if not ha_diferenca(res):
        out += ["", "Nenhuma diferença nos metadados coletados."]
        return "\n".join(out) + "\n"

    for cat, d in res.items():
        if d.vazio:
            continue
        out += ["", f"## {nomes[cat]}", ""]
        if d.so_a:
            out.append("**Só em A:** " + ", ".join(f"`{x}`" for x in d.so_a))
            out.append("")
        if d.so_b:
            out.append("**Só em B:** " + ", ".join(f"`{x}`" for x in d.so_b))
            out.append("")
        for nome, det in d.diferentes.items():
            out += [f"### `{nome}`", ""]
            if cat == "tabelas":
                linhas = _tabela_atributos(det["atributos"])
                for parte, rot in SUBPARTES:
                    sub: Diferencas = det[parte]
                    linhas += [f"| {rot[:-1] if rot.endswith('s') else rot} `{x}` | existe | — |" for x in sub.so_a]
                    linhas += [f"| {rot[:-1] if rot.endswith('s') else rot} `{x}` | — | existe |" for x in sub.so_b]
                    for item, attrs in sub.diferentes.items():
                        linhas += _tabela_atributos(attrs, prefixo=f"`{item}`.")
                out += ["| O quê | A | B |", "|---|---|---|", *linhas, ""]
            elif cat in ("views", "codigo"):
                if det["atributos"]:
                    out += ["| Atributo | A | B |", "|---|---|---|", *_tabela_atributos(det["atributos"]), ""]
                if det["diff"]:
                    out += ["```diff", *det["diff"], "```", ""]
                elif det["diff"] is None:
                    out += ["Fonte diferente (hash). Capture com `--com-fonte` para ver o diff.", ""]
            elif cat == "objetos":
                out += [f"Status: A = {det[0]}, B = {det[1]}", ""]
            else:
                out += ["| Atributo | A | B |", "|---|---|---|", *_tabela_atributos(det), ""]
    return "\n".join(out) + "\n"
