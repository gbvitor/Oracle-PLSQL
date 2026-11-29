#!/usr/bin/env python3
"""
Gera o catálogo do repositório a partir dos próprios .md:

  indices/catalogo.json  — um registro por documento: caminho, área, título, resumo
                           (primeiro parágrafo), títulos de seção (##), links internos
                           de saída e de entrada (backlinks), scripts .sql irmãos.
                           Base para busca, RAG e agentes.
  indices/catalogo.md    — todos os documentos em ordem alfabética de título, com o
                           resumo, e a lista dos mais citados (os "nós" do conhecimento).

--verificar: falha se os arquivos gerados estiverem desatualizados.
Só biblioteca padrão.
"""
from __future__ import annotations

import json
import os
import re
import sys
import unicodedata
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = RAIZ / "indices"
IGNORAR = {".git", "node_modules", "site", ".venv", "venv", "exemplos", ".github", "resultados-ci", ".pytest_cache"}
RE_LINK = re.compile(r"(?<!!)\[[^\]]*\]\(([^)\s#]+)(?:#[^)\s]*)?\)")


def arquivos() -> list[Path]:
    res = []
    for p in sorted(RAIZ.rglob("*.md")):
        partes = p.relative_to(RAIZ).parts
        if any(x in IGNORAR for x in partes) or partes[0] == "indices" and p.name.startswith("catalogo"):
            continue
        res.append(p)
    return res


def area(rel: str) -> str:
    topo = rel.split("/")[0]
    return topo if "/" in rel else "raiz"


def ler(p: Path) -> dict:
    texto = p.read_text(encoding="utf-8")
    sem_codigo = re.sub(r"```.*?```", "", texto, flags=re.S)
    linhas = sem_codigo.splitlines()
    titulo = next((l[2:].strip() for l in linhas if l.startswith("# ")), p.stem)
    resumo = ""
    for bloco in re.split(r"\n\s*\n", sem_codigo):
        b = bloco.strip()
        if b and not b.startswith(("#", "|", "<!--", ">", "-", "```", "!")):
            resumo = re.sub(r"\s+", " ", re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", b))
            break
    if len(resumo) > 300:
        resumo = resumo[:297].rsplit(" ", 1)[0] + "…"
    secoes = [l[3:].strip() for l in linhas if l.startswith("## ")]
    links = set()
    for m in RE_LINK.finditer(re.sub(r"`[^`]*`", "", sem_codigo)):
        alvo = m.group(1)
        if re.match(r"^[a-z]+:", alvo):
            continue
        destino = (p.parent / alvo).resolve()
        if destino.suffix == ".md" and destino.exists() and RAIZ in destino.parents:
            links.add(destino.relative_to(RAIZ).as_posix())
    sql = sorted(s.name for s in p.parent.glob(p.stem + "*.sql")) if p.name != "README.md" else []
    return {"titulo": titulo, "resumo": resumo, "secoes": secoes, "links": sorted(links), "sql": sql}


def chave(t: str) -> str:
    return unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode().lower()


def gerar() -> tuple[str, str]:
    docs = {}
    for p in arquivos():
        rel = p.relative_to(RAIZ).as_posix()
        docs[rel] = {"caminho": rel, "area": area(rel), **ler(p)}
    for d in docs.values():
        d["citado_por"] = []
    for rel, d in docs.items():
        for alvo in d["links"]:
            if alvo in docs and alvo != rel:
                docs[alvo]["citado_por"].append(rel)
    lista = [docs[k] for k in sorted(docs)]
    js = json.dumps({"documentos": lista}, ensure_ascii=False, indent=1) + "\n"

    md = ["<!-- Arquivo GERADO por manutencao/gerar_catalogo.py. Não edite à mão. -->", "",
          "# Catálogo de todos os documentos", "",
          f"{len(lista)} documentos em ordem alfabética, com o resumo de cada um. Use a busca do navegador "
          "(Ctrl+F) para achar um assunto. Versão estruturada, com links de entrada e saída de cada "
          "documento: [catalogo.json](catalogo.json).", "",
          "## Mais citados", "",
          "Os documentos para onde mais caminhos levam — bons pontos de partida e de revisão:", ""]
    for d in sorted(lista, key=lambda x: -len(x["citado_por"]))[:15]:
        md.append(f"- [{d['titulo']}](../{d['caminho']}) — citado por {len(d['citado_por'])}")
    md += ["", "## De A a Z", ""]
    for d in sorted(lista, key=lambda x: chave(x["titulo"])):
        if d["caminho"].endswith("README.md") and d["area"] != "raiz":
            rotulo = f"{d['titulo']} (índice de `{d['area']}`)"
        else:
            rotulo = d["titulo"]
        linha = f"- **[{rotulo}](../{d['caminho']})**"
        if d["resumo"]:
            linha += f" — {d['resumo']}"
        md.append(linha)
    return js, "\n".join(md) + "\n"


def main() -> int:
    js, md = gerar()
    alvo_js, alvo_md = DESTINO / "catalogo.json", DESTINO / "catalogo.md"
    if "--verificar" in sys.argv:
        ok = alvo_js.exists() and alvo_js.read_text(encoding="utf-8") == js and \
            alvo_md.exists() and alvo_md.read_text(encoding="utf-8") == md
        if not ok:
            print("catálogo desatualizado: rode manutencao/gerar_catalogo.py")
        return 0 if ok else 1
    DESTINO.mkdir(exist_ok=True)
    alvo_js.write_text(js, encoding="utf-8")
    alvo_md.write_text(md, encoding="utf-8")
    n = js.count('"caminho"')
    print(f"indices/catalogo.json e catalogo.md: {n} documentos.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
