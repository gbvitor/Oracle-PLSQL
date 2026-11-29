#!/usr/bin/env python3
"""
Busca lexical (BM25) nos documentos .md do repositório, em trechos por seção "##".

Sem dependências e sem chamar serviço externo: serve para achar o trecho certo e,
com --contexto, montar um bloco de contexto citável para colar num assistente de IA.
Usa indices/catalogo.json (título, área, resumo e "citado por" de cada documento)
quando existe; sem ele, lê só os .md.

Uso:
  python3 22-ia-aplicada/rag/buscar.py "tabela mutante trigger"
  python3 22-ia-aplicada/rag/buscar.py "ORA-12514 listener" -k 3 --contexto
  python3 22-ia-aplicada/rag/buscar.py "estoque negativo" --area playbooks
"""
from __future__ import annotations

import argparse
import json
import math
import re
import sys
import unicodedata
from collections import Counter
from dataclasses import dataclass
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
IGNORAR = {".git", "node_modules", "site", ".venv", "venv"}
PARADAS = set("""
a o os as um uma uns umas de do da dos das em no na nos nas por para com sem que se e ou
ao aos à às é ser foi são como mais menos não sim mas quando onde qual quais isso este esta
esse essa isto aquilo cada todo toda todos todas sobre entre até também já ele ela eles elas
the of and to in is for on with be by as an at or it this that from
""".split())
RE_TOKEN = re.compile(r"[a-z0-9_$#]+(?:-[0-9]+)?")


def normalizar(texto: str) -> list[str]:
    sem_acento = unicodedata.normalize("NFKD", texto.lower())
    sem_acento = "".join(c for c in sem_acento if not unicodedata.combining(c))
    return [t for t in RE_TOKEN.findall(sem_acento) if t not in PARADAS and len(t) > 1]


@dataclass
class Trecho:
    caminho: str
    titulo_doc: str
    secao: str
    texto: str
    tokens: list[str]
    area: str
    citado_por: int


def ancora(secao: str) -> str:
    """Âncora no estilo do GitHub: minúsculas, sem pontuação, espaços viram hífen."""
    s = secao.strip().lower()
    s = re.sub(r"[^\w\- ]", "", s, flags=re.UNICODE)
    return s.replace(" ", "-")


def carregar_catalogo() -> dict[str, dict]:
    arq = RAIZ / "indices" / "catalogo.json"
    if not arq.exists():
        return {}
    dados = json.loads(arq.read_text(encoding="utf-8"))
    return {d["caminho"]: d for d in dados.get("documentos", [])}


def fatiar(caminho: Path, meta: dict) -> list[Trecho]:
    rel = caminho.relative_to(RAIZ).as_posix()
    texto = caminho.read_text(encoding="utf-8", errors="replace")
    linhas = texto.splitlines()
    titulo = next((l[2:].strip() for l in linhas if l.startswith("# ")), rel)
    area = meta.get("area") or rel.split("/")[0]
    citado = len(meta.get("citado_por", []))
    trechos, secao, buffer = [], "", []
    em_codigo = False

    def fechar():
        corpo = "\n".join(buffer).strip()
        if corpo:
            # O título do documento e da seção entram nos tokens com peso extra.
            tokens = normalizar(corpo) + normalizar(titulo) * 2 + normalizar(secao) * 3
            trechos.append(Trecho(rel, titulo, secao, corpo, tokens, area, citado))

    for linha in linhas:
        if linha.startswith("```"):
            em_codigo = not em_codigo
        if not em_codigo and linha.startswith("## "):
            fechar()
            secao, buffer = linha[3:].strip(), []
        elif not linha.startswith("# "):
            buffer.append(linha)
    fechar()
    return trechos


class BM25:
    def __init__(self, trechos: list[Trecho], k1: float = 1.4, b: float = 0.75):
        self.trechos, self.k1, self.b = trechos, k1, b
        self.freqs = [Counter(t.tokens) for t in trechos]
        self.tam = [len(t.tokens) for t in trechos]
        self.media = sum(self.tam) / max(len(self.tam), 1)
        df = Counter()
        for f in self.freqs:
            df.update(f.keys())
        n = len(trechos)
        self.idf = {termo: math.log(1 + (n - q + 0.5) / (q + 0.5)) for termo, q in df.items()}

    def pontuar(self, consulta: list[str]) -> list[tuple[float, Trecho]]:
        saida = []
        for i, f in enumerate(self.freqs):
            s = 0.0
            for termo in consulta:
                if termo in f:
                    tf = f[termo]
                    s += self.idf[termo] * tf * (self.k1 + 1) / (
                        tf + self.k1 * (1 - self.b + self.b * self.tam[i] / self.media))
            if s > 0:
                # Desempate leve a favor de documentos muito citados (hubs do repositório).
                s *= 1 + 0.02 * math.log1p(self.trechos[i].citado_por)
                saida.append((s, self.trechos[i]))
        return sorted(saida, key=lambda x: -x[0])


def indexar(area: str | None) -> list[Trecho]:
    catalogo = carregar_catalogo()
    trechos: list[Trecho] = []
    for md in sorted(RAIZ.rglob("*.md")):
        if IGNORAR & set(md.relative_to(RAIZ).parts):
            continue
        rel = md.relative_to(RAIZ).as_posix()
        if area and not rel.startswith(area):
            continue
        trechos.extend(fatiar(md, catalogo.get(rel, {})))
    return trechos


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("consulta")
    ap.add_argument("-k", type=int, default=5, help="quantos trechos devolver (padrão 5)")
    ap.add_argument("--area", help="limita a uma pasta, ex.: playbooks, 09-plsql-avancado")
    ap.add_argument("--contexto", action="store_true",
                    help="imprime os trechos inteiros, com a fonte, prontos para colar num assistente")
    ap.add_argument("--json", action="store_true", help="saída em JSON")
    args = ap.parse_args()

    trechos = indexar(args.area)
    if not trechos:
        print("nenhum documento encontrado", file=sys.stderr)
        return 1
    resultado = BM25(trechos).pontuar(normalizar(args.consulta))[: args.k]
    if args.json:
        print(json.dumps([{"pontuacao": round(s, 3), "caminho": t.caminho, "secao": t.secao,
                           "ancora": ancora(t.secao), "titulo": t.titulo_doc, "texto": t.texto}
                          for s, t in resultado], ensure_ascii=False, indent=1))
    elif args.contexto:
        print("Use SOMENTE os trechos abaixo. Cite a fonte de cada afirmação. "
              "Se a resposta não estiver nos trechos, diga que não está.\n")
        for n, (s, t) in enumerate(resultado, 1):
            print(f"[{n}] Fonte: {t.caminho}#{ancora(t.secao)} — {t.titulo_doc} › {t.secao}\n")
            print(t.texto[:3000], "\n")
    else:
        for s, t in resultado:
            resumo = " ".join(t.texto.split())[:140]
            print(f"{s:6.2f}  {t.caminho}#{ancora(t.secao)}\n        {t.titulo_doc} › {t.secao}\n        {resumo}…")
    return 0


if __name__ == "__main__":
    sys.exit(main())
