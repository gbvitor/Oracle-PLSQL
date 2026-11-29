#!/usr/bin/env python3
"""
Verifica os links internos de todos os .md: arquivo de destino existe e, quando o
link tem âncora (#secao), o título correspondente existe no destino.
Links externos (http/https/mailto) não são acessados.

Uso: python3 manutencao/verificar_links.py   (código de saída 1 se houver link quebrado)
"""
from __future__ import annotations

import re
import sys
import unicodedata
from pathlib import Path
from urllib.parse import unquote

RAIZ = Path(__file__).resolve().parent.parent
RE_LINK = re.compile(r"(?<!!)\[[^\]]*\]\(([^)\s]+)(?:\s+\"[^\"]*\")?\)")
RE_TITULO = re.compile(r"^#{1,6}\s+(.*?)\s*#*\s*$")
IGNORAR = {".git", "node_modules", "site", ".venv", "venv"}


def ancora_github(titulo: str) -> str:
    """Âncora no formato que o GitHub gera para um título."""
    t = re.sub(r"<[^>]+>", "", titulo)
    t = re.sub(r"[`*_]|\[([^\]]*)\]\([^)]*\)", lambda m: m.group(1) or "", t)
    t = t.strip().lower()
    t = "".join(c for c in t if c.isalnum() or c in " -_" or unicodedata.category(c).startswith("M"))
    return t.replace(" ", "-")


def ancoras(arq: Path, cache: dict[Path, set[str]]) -> set[str]:
    if arq not in cache:
        vistos: dict[str, int] = {}
        res = set()
        em_codigo = False
        for l in arq.read_text(encoding="utf-8").splitlines():
            if l.lstrip().startswith("```"):
                em_codigo = not em_codigo
            if em_codigo:
                continue
            m = RE_TITULO.match(l)
            if m:
                a = ancora_github(m.group(1))
                n = vistos.get(a, 0)
                vistos[a] = n + 1
                res.add(a if n == 0 else f"{a}-{n}")
        cache[arq] = res
    return cache[arq]


def arquivos_md() -> list[Path]:
    return sorted(p for p in RAIZ.rglob("*.md")
                  if not any(parte in IGNORAR for parte in p.relative_to(RAIZ).parts))


def main() -> int:
    cache: dict[Path, set[str]] = {}
    quebrados: list[str] = []
    total = 0
    for arq in arquivos_md():
        em_codigo = False
        for n, linha in enumerate(arq.read_text(encoding="utf-8").splitlines(), 1):
            if linha.lstrip().startswith("```"):
                em_codigo = not em_codigo
                continue
            if em_codigo:
                continue
            sem_inline = re.sub(r"`[^`]*`", "", linha)
            for m in RE_LINK.finditer(sem_inline):
                alvo = m.group(1)
                if re.match(r"^(https?:|mailto:|ftp:)", alvo):
                    continue
                total += 1
                caminho, _, ancora = alvo.partition("#")
                destino = (arq.parent / unquote(caminho)).resolve() if caminho else arq
                rel = arq.relative_to(RAIZ)
                if not destino.exists():
                    quebrados.append(f"{rel}:{n}: arquivo inexistente -> {alvo}")
                    continue
                if ancora and destino.suffix == ".md" and destino.is_file():
                    if unquote(ancora).lower() not in ancoras(destino, cache):
                        quebrados.append(f"{rel}:{n}: âncora inexistente -> {alvo}")
    print(f"{total} links internos verificados em {len(arquivos_md())} arquivos.")
    if quebrados:
        print(f"{len(quebrados)} quebrados:")
        print("\n".join(quebrados))
        return 1
    print("Nenhum link quebrado.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
