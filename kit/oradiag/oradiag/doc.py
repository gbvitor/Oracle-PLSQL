"""Documentação Markdown de um schema a partir de um snapshot (não acessa o banco)."""
from __future__ import annotations

import re
from collections import defaultdict
from pathlib import Path
from typing import Any


def _cel(v: Any) -> str:
    if v is None or v == "" or v == []:
        return ""
    if isinstance(v, bool):
        return "sim" if v else ""
    if isinstance(v, list):
        v = ", ".join(map(str, v))
    return str(v).replace("|", "\\|").replace("\n", " ")


def _ident(nome: str) -> str:
    """Nome aceito pelo Mermaid (letras, dígitos, _ e -)."""
    return re.sub(r"[^A-Za-z0-9_-]", "_", nome)


def referencias(snap: dict) -> dict[str, list[tuple[str, str, list[str]]]]:
    """tabela pai -> [(tabela filha, nome da FK, colunas)]"""
    ref: dict[str, list[tuple[str, str, list[str]]]] = defaultdict(list)
    for tab, t in snap["tabelas"].items():
        for nome, k in t["constraints"].items():
            if k["tipo"] == "R" and k["referencia"]:
                ref[k["referencia"]].append((tab, nome, k["colunas"]))
    return ref


def mermaid_er(snap: dict) -> str:
    out = ["erDiagram"]
    for tab, t in sorted(snap["tabelas"].items()):
        pk = {c for k in t["constraints"].values() if k["tipo"] == "P" for c in k["colunas"]}
        fk = {c for k in t["constraints"].values() if k["tipo"] == "R" for c in k["colunas"]}
        out.append(f"    {_ident(tab)} {{")
        for col, c in sorted(t["colunas"].items(), key=lambda x: x[1]["posicao"] or 0):
            marca = ",".join(m for m, s in (("PK", pk), ("FK", fk)) if col in s)
            tipo = _ident(c["tipo"].split("(")[0].replace(" ", "_"))
            out.append(f"        {tipo} {_ident(col.lower())}{(' ' + marca) if marca else ''}")
        out.append("    }")
    for tab, t in sorted(snap["tabelas"].items()):
        for nome, k in sorted(t["constraints"].items()):
            if k["tipo"] != "R" or not k["referencia"] or "." in k["referencia"]:
                continue
            opcional = any(t["colunas"].get(c, {}).get("nulo") for c in k["colunas"])
            pai = "|o" if opcional else "||"
            out.append(f'    {_ident(k["referencia"])} {pai}--o{{ {_ident(tab)} : "{_ident(nome.lower())}"}}')
    return "\n".join(out)


def pagina_tabela(snap: dict, tab: str, ref: dict) -> str:
    t = snap["tabelas"][tab]
    est = snap.get("estatisticas", {}).get(tab, {})
    out = [f"# {tab}", "", t["comentario"] or "_Sem comentário no dicionário._", ""]
    info = [f"linhas (estatística): {est.get('linhas')}" if est.get("linhas") is not None else None,
            "temporária" if t["temporaria"] else None, "particionada" if t["particionada"] else None]
    if any(info):
        out += ["; ".join(i for i in info if i), ""]
    out += ["## Colunas", "", "| # | Coluna | Tipo | Nulo | Default | Comentário |", "|---|---|---|---|---|---|"]
    for col, c in sorted(t["colunas"].items(), key=lambda x: x[1]["posicao"] or 0):
        out.append(f"| {c['posicao']} | {col} | {c['tipo']}{' (identity)' if c['identity'] else ''}"
                   f"{' (virtual)' if c['virtual'] else ''} | {'sim' if c['nulo'] else 'não'} | "
                   f"{_cel(c['default'])} | {_cel(c['comentario'])} |")
    if t["constraints"]:
        out += ["", "## Constraints", "", "| Nome | Tipo | Colunas | Referência / condição | Estado |",
                "|---|---|---|---|---|"]
        rotulo = {"P": "PK", "U": "UNIQUE", "R": "FK", "C": "CHECK"}
        for nome, k in sorted(t["constraints"].items(), key=lambda x: ("PURC".index(x[1]["tipo"]), x[0])):
            alvo = k["referencia"] if k["tipo"] == "R" else k["condicao"]
            if k["tipo"] == "R" and k["referencia"] and "." not in k["referencia"]:
                alvo = f"[{k['referencia']}]({k['referencia']}.md)"
                if k["on_delete"] and k["on_delete"] != "NO ACTION":
                    alvo += f" ON DELETE {k['on_delete']}"
            estado = k["status"] + ("" if k["validada"] else ", NOT VALIDATED")
            out.append(f"| {_cel(nome)} | {rotulo[k['tipo']]} | {_cel(k['colunas'])} | {_cel(alvo)} | {estado} |")
    if ref.get(tab):
        out += ["", "## Referenciada por", "", "| Tabela | FK | Colunas |", "|---|---|---|"]
        for filha, fk, cols in sorted(ref[tab]):
            out.append(f"| [{filha}]({filha}.md) | {_cel(fk)} | {_cel(cols)} |")
    if t["indices"]:
        out += ["", "## Índices", "", "| Nome | Único | Colunas | Tipo | Estado |", "|---|---|---|---|---|"]
        for nome, i in sorted(t["indices"].items()):
            out.append(f"| {_cel(nome)} | {'sim' if i['unico'] else ''} | {_cel(i['colunas'])} | "
                       f"{i['tipo']} | {i['status']} |")
    trg = sorted((n, x) for n, x in snap["triggers"].items() if x["tabela"] == tab)
    if trg:
        out += ["", "## Triggers", "", "| Nome | Momento | Evento | Estado |", "|---|---|---|---|"]
        for n, x in trg:
            out.append(f"| {n} | {x['momento']} | {x['evento']} | {x['status']} |")
    return "\n".join(out) + "\n"


def gerar(snap: dict, destino: Path) -> list[Path]:
    destino.mkdir(parents=True, exist_ok=True)
    (destino / "tabelas").mkdir(exist_ok=True)
    ref = referencias(snap)
    escritos = []
    for tab in sorted(snap["tabelas"]):
        p = destino / "tabelas" / f"{tab}.md"
        p.write_text(pagina_tabela(snap, tab, ref), encoding="utf-8")
        escritos.append(p)
    m = snap["meta"]
    indice = [f"# Schema {snap['schema']}", "",
              f"Gerado por {m.get('ferramenta')} a partir de snapshot de {m.get('capturado_em')} "
              f"({m.get('banco')}).", "", "- [Diagrama de relacionamentos](er.md)", "",
              "## Tabelas", "", "| Tabela | Colunas | Linhas (estatística) | Comentário |", "|---|---|---|---|"]
    for tab, t in sorted(snap["tabelas"].items()):
        linhas = snap.get("estatisticas", {}).get(tab, {}).get("linhas")
        indice.append(f"| [{tab}](tabelas/{tab}.md) | {len(t['colunas'])} | {_cel(linhas)} | "
                      f"{_cel(t['comentario'])} |")
    outros = [("Views", snap["views"]), ("Código PL/SQL", snap["codigo"]), ("Sequences", snap["sequencias"])]
    for titulo, itens in outros:
        if itens:
            indice += ["", f"## {titulo}", "", *[f"- `{n}`" for n in sorted(itens)]]
    invalidos = sorted(n for n, s in snap["objetos"].items() if s != "VALID")
    if invalidos:
        indice += ["", "## Objetos inválidos", "", *[f"- `{n}`" for n in invalidos]]
    (destino / "README.md").write_text("\n".join(indice) + "\n", encoding="utf-8")
    (destino / "er.md").write_text(f"# Relacionamentos de {snap['schema']}\n\n```mermaid\n"
                                    f"{mermaid_er(snap)}\n```\n", encoding="utf-8")
    return escritos + [destino / "README.md", destino / "er.md"]
