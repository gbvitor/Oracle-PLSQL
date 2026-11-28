"""Normalização de texto (fonte PL/SQL, views, defaults) para comparar e gerar hash."""
from __future__ import annotations

import hashlib
import re

_CABECALHO = re.compile(
    r'^(\s*(?:NON)?EDITIONABLE\s+)?'
    r'(\s*(?:PACKAGE\s+BODY|TYPE\s+BODY|PACKAGE|TYPE|PROCEDURE|FUNCTION|TRIGGER|JAVA\s+SOURCE)\s+)'
    r'(?:"?[A-Za-z0-9_$#]+"?\s*\.\s*)',
    re.I,
)


def linhas(texto: str | None) -> list[str]:
    """Quebra em linhas, tira espaço à direita e linhas vazias do fim."""
    if not texto:
        return []
    ls = [l.rstrip() for l in texto.replace("\r\n", "\n").replace("\r", "\n").split("\n")]
    while ls and not ls[-1]:
        ls.pop()
    while ls and not ls[0]:
        ls.pop(0)
    return ls


def fonte(texto: str | None) -> list[str]:
    """Fonte PL/SQL normalizado: sem o prefixo de schema na primeira linha
    (PACKAGE vendas.pkg -> PACKAGE pkg), para comparar ambientes com donos diferentes."""
    ls = linhas(texto)
    if ls:
        ls[0] = _CABECALHO.sub(lambda m: (m.group(1) or "") + m.group(2), ls[0], count=1)
    return ls


def valor(texto: str | None) -> str | None:
    """Default de coluna, condição de CHECK: sem espaços nas pontas; vazio vira None."""
    if texto is None:
        return None
    t = " ".join(texto.split())
    return t or None


def sha256(ls: list[str]) -> str:
    return hashlib.sha256("\n".join(ls).encode("utf-8")).hexdigest()
