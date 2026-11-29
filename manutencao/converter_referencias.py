#!/usr/bin/env python3
"""
Converte referências textuais ("seção 09, tópico 13", "(tópico 08)", "seção 11")
em links Markdown relativos, e lista as referências que apontam para tópico
inexistente. Pula blocos de código, código inline, títulos e texto que já é link.

Uso:
  python3 manutencao/converter_referencias.py            # só relata
  python3 manutencao/converter_referencias.py --aplicar  # grava

Serve também como verificador: em CI, rodar sem --aplicar e falhar se houver
referência textual nova não convertida (código de saída 1).
"""
from __future__ import annotations

import os
import re
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

SECOES = {p.name[:2]: p for p in RAIZ.iterdir() if p.is_dir() and re.match(r"\d\d-", p.name)}


def topico(secao: str, num: str) -> Path | None:
    pasta = SECOES.get(secao)
    if not pasta:
        return None
    if pasta.name == "16-mini-projetos":
        alvo = [p for p in pasta.iterdir() if p.is_dir() and p.name.startswith(num + "-")]
        return alvo[0] / "README.md" if alvo else None
    alvo = sorted(pasta.glob(f"{num}-*.md"))
    return alvo[0] if alvo else None


def rel(origem: Path, destino: Path) -> str:
    return os.path.relpath(destino, origem.parent).replace(os.sep, "/")


# Ordem importa: as formas mais longas primeiro.
PADROES = [
    # seção 09, tópico 13  |  Seção 05, tópicos 07 a 09
    re.compile(r"(?P<txt>[Ss]eção (?P<s>\d\d), tópicos? (?P<t>\d\d)(?P<resto> a \d\d| e \d\d)?)"),
    # seção 02 (tópico 13)
    re.compile(r"(?P<txt>[Ss]eção (?P<s>\d\d) \(tópico (?P<t>\d\d)\))"),
    # tópico 09 da seção 01
    re.compile(r"(?P<txt>tópico (?P<t>\d\d) da seção (?P<s>\d\d))"),
    # seções 08 e 09
    re.compile(r"(?P<txt>[Ss]eções (?P<s>\d\d) e (?P<s2>\d\d))"),
    # seção 11
    re.compile(r"(?P<txt>[Ss]eção (?P<s>\d\d))(?![\d,]| e \d\d|, tópico|\s*[–-]\s*\d)"),
    # (tópico 08) — na mesma seção do arquivo
    re.compile(r"(?P<txt>(?<![\[\w])tópicos? (?P<t>\d\d)(?P<resto> a \d\d| e \d\d)?)(?![\d\]])"),
]

RE_PROTEGIDO = re.compile(r"`[^`]*`|\[[^\]]*\]\([^)]*\)|<[^>]+>")


def converter_linha(linha: str, arq: Path, problemas: list[str], nlinha: int) -> str:
    secao_atual = arq.relative_to(RAIZ).parts[0][:2] if re.match(r"\d\d-", arq.relative_to(RAIZ).parts[0]) else None
    # Separa trechos protegidos (código inline, links já existentes, HTML).
    partes, ultimo = [], 0
    for m in RE_PROTEGIDO.finditer(linha):
        partes.append((False, linha[ultimo:m.start()]))
        partes.append((True, m.group(0)))
        ultimo = m.end()
    partes.append((False, linha[ultimo:]))

    saida = []
    for protegido, texto in partes:
        if protegido:
            saida.append(texto)
            continue
        for i, padrao in enumerate(PADROES):
            def troca(m: re.Match) -> str:
                g = m.groupdict()
                s = g.get("s") or secao_atual
                if s is None:
                    return m.group(0)
                if g.get("s2"):
                    a, b = SECOES.get(s), SECOES.get(g["s2"])
                    if not a or not b:
                        problemas.append(f"{arq.relative_to(RAIZ)}:{nlinha}: seção inexistente em '{g['txt']}'")
                        return m.group(0)
                    return (f"[seções {s}]({rel(arq, a / 'README.md')}) e "
                            f"[{g['s2']}]({rel(arq, b / 'README.md')})")
                if g.get("t"):
                    destino = topico(s, g["t"])
                else:
                    pasta = SECOES.get(s)
                    destino = pasta / "README.md" if pasta else None
                if destino is None or not destino.exists():
                    problemas.append(f"{arq.relative_to(RAIZ)}:{nlinha}: referência inexistente '{g['txt']}'")
                    return m.group(0)
                if destino.resolve() == arq.resolve():
                    return m.group(0)
                return f"[{g['txt']}]({rel(arq, destino)})"
            # Reaplica a proteção a cada padrão para não reconverter o que já virou link.
            pedacos, ult, novo = [], 0, ""
            for mm in RE_PROTEGIDO.finditer(texto):
                novo += padrao.sub(troca, texto[ult:mm.start()]) + mm.group(0)
                ult = mm.end()
            texto = novo + padrao.sub(troca, texto[ult:])
        saida.append(texto)
    return "".join(saida)


def processar(arq: Path, aplicar: bool, problemas: list[str]) -> int:
    linhas = arq.read_text(encoding="utf-8").split("\n")
    if linhas and "GERADO" in linhas[0]:
        return 0  # arquivo gerado (catálogo, glossário): não editar
    em_codigo = False
    mudou = 0
    for i, l in enumerate(linhas):
        if l.lstrip().startswith("```"):
            em_codigo = not em_codigo
            continue
        if em_codigo or l.lstrip().startswith("#"):
            continue
        nova = converter_linha(l, arq, problemas, i + 1)
        if nova != l:
            linhas[i] = nova
            mudou += 1
    if mudou and aplicar:
        arq.write_text("\n".join(linhas), encoding="utf-8")
    return mudou


def main() -> int:
    aplicar = "--aplicar" in sys.argv
    problemas: list[str] = []
    total = 0
    for arq in sorted(RAIZ.rglob("*.md")):
        if any(p.startswith(".") for p in arq.relative_to(RAIZ).parts):
            continue
        n = processar(arq, aplicar, problemas)
        if n:
            total += n
            print(f"{'convertido' if aplicar else 'a converter'}: {arq.relative_to(RAIZ)} ({n} linhas)")
    # Referências textuais quebradas dentro dos .sql (comentários): só relata.
    for arq in sorted(RAIZ.rglob("*.sql")):
        for i, l in enumerate(arq.read_text(encoding="utf-8").split("\n"), 1):
            for m in re.finditer(r"[Ss]eção (\d\d), tópico (\d\d)", l):
                if topico(m.group(1), m.group(2)) is None:
                    problemas.append(f"{arq.relative_to(RAIZ)}:{i}: referência inexistente '{m.group(0)}'")
    print(f"\nLinhas {'convertidas' if aplicar else 'a converter'}: {total}")
    if problemas:
        print("\nReferências quebradas:")
        print("\n".join(sorted(set(problemas))))
    return 1 if (problemas or (total and not aplicar)) else 0


if __name__ == "__main__":
    sys.exit(main())
