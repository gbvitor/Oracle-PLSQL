#!/usr/bin/env python3
"""
Gera referencias/05-glossario.md a partir de referencias/glossario/*.toml.

- Ordena os termos alfabeticamente, agrupados por letra.
- Índice por categoria e tabela de siglas.
- 'rel' vira link para o termo; 'onde' vira link para o arquivo (só se existir:
  caminhos inexistentes são relatados e omitidos, para não publicar link quebrado).
- --verificar: não grava; falha (código 1) se o arquivo gerado estiver desatualizado
  ou se houver termo relacionado inexistente. Útil em CI.

Só biblioteca padrão (tomllib, Python 3.11+).
"""
from __future__ import annotations

import sys
import tomllib
import unicodedata
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
FONTE = RAIZ / "referencias" / "glossario"
DESTINO = RAIZ / "referencias" / "05-glossario.md"
sys.path.insert(0, str(Path(__file__).parent))
from verificar_links import ancora_github  # noqa: E402

CATEGORIAS = {
    "arquitetura": "Arquitetura", "sql": "SQL", "plsql": "PL/SQL", "transacao": "Transação e concorrência",
    "performance": "Performance", "seguranca": "Segurança", "rede": "Rede e conexão",
    "integracao": "Integração", "dados": "Dados, ETL e analítico", "admin": "Administração",
    "ferramentas": "Ferramentas", "engenharia": "Engenharia de software",
}


def chave(t: str) -> str:
    return unicodedata.normalize("NFKD", t).encode("ascii", "ignore").decode().lower()


def carregar() -> tuple[list[dict], list[dict]]:
    termos, armadilhas = [], []
    for arq in sorted(FONTE.glob("*.toml")):
        dados = tomllib.loads(arq.read_text(encoding="utf-8"))
        termos += dados.get("termo", [])
        armadilhas += dados.get("armadilha", [])
    return sorted(termos, key=lambda t: chave(t["en"])), armadilhas


def gerar(termos: list[dict], armadilhas: list[dict], problemas: list[str]) -> str:
    nomes = {t["en"] for t in termos}
    repetidos = {n for n in nomes if sum(1 for t in termos if t["en"] == n) > 1}
    problemas += [f"termo repetido: {n}" for n in sorted(repetidos)]
    ancora = {t["en"]: ancora_github(t["en"]) for t in termos}

    out = ["<!-- Arquivo GERADO por manutencao/gerar_glossario.py a partir de referencias/glossario/*.toml. Não edite à mão. -->",
           "", "# Glossário bilíngue", "",
           "Termos como aparecem na documentação oficial (em inglês), com a tradução usada no Brasil, o significado "
           "técnico, onde o termo aparece e o que não confundir. Quando a tradução literal atrapalha, o termo em "
           "inglês é mantido — é ele que se encontra em mensagens, ferramentas e fóruns.", "",
           f"{len(termos)} termos · [por letra](#por-letra) · [por categoria](#por-categoria) · "
           "[siglas](#siglas) · [armadilhas de tradução](#armadilhas-de-tradução)", "",
           "Para acrescentar ou corrigir: edite `referencias/glossario/*.toml` e rode "
           "`python3 manutencao/gerar_glossario.py`.", ""]

    out += ["## Por categoria", ""]
    for cat, titulo in CATEGORIAS.items():
        da_cat = [t for t in termos if t.get("cat") == cat]
        if da_cat:
            out.append(f"- **{titulo}:** " + " · ".join(f"[{t['en']}](#{ancora[t['en']]})" for t in da_cat))
    out += ["", "## Siglas", "", "| Sigla | Significado | Termo |", "|---|---|---|"]
    for t in termos:
        if t.get("sigla"):
            sig = t["en"].split(" (")[0]
            out.append(f"| {sig} | {t['sigla']} | [{t['en']}](#{ancora[t['en']]}) |")

    out += ["", "## Armadilhas de tradução", "", "| Em inglês | Não é | É | Por quê |", "|---|---|---|---|"]
    for a in armadilhas:
        out.append(f"| {a['en']} | {a['errado']} | {a['certo']} | {a['explicacao']} |")

    out += ["", "## Por letra", ""]
    letras = sorted({chave(t["en"])[0].upper() for t in termos})
    out.append(" · ".join(f"[{l}](#{l.lower()})" for l in letras))
    letra_atual = None
    for t in termos:
        l = chave(t["en"])[0].upper()
        if l != letra_atual:
            out += ["", f"### {l}", ""]
            letra_atual = l
        out.append(f"#### {t['en']}")
        out.append("")
        meta = []
        if t.get("pt"):
            meta.append(f"**PT:** {t['pt']}")
        if t.get("sigla"):
            meta.append(f"**Sigla:** {t['sigla']}")
        meta.append(f"**Categoria:** {CATEGORIAS.get(t.get('cat', ''), t.get('cat', ''))}")
        if t.get("versao"):
            meta.append(f"**Versão:** {t['versao']}")
        out.append(" · ".join(meta) + "  ")
        out.append(t["def"])
        for campo, rotulo in (("contexto", "Onde aparece"), ("nao_confundir", "Não confundir"), ("ex", "Exemplo")):
            if t.get(campo):
                valor = f"`{t[campo]}`" if campo == "ex" and "`" not in t[campo] else t[campo]
                out += ["", f"- *{rotulo}:* {valor}"]
        rel = []
        for r in t.get("rel", []):
            if r in ancora:
                rel.append(f"[{r}](#{ancora[r]})")
            else:
                problemas.append(f"{t['en']}: relacionado inexistente '{r}'")
        if rel:
            out += ["", "- *Relacionados:* " + " · ".join(rel)]
        links = []
        for caminho in t.get("onde", []):
            if (RAIZ / caminho).exists():
                links.append(f"[{caminho.removesuffix('.md').removesuffix('/README')}](../{caminho})")
            else:
                problemas.append(f"{t['en']}: arquivo ainda inexistente '{caminho}' (omitido)")
        if links:
            out += ["", "- *No repositório:* " + " · ".join(links)]
        out.append("")
    return "\n".join(out).rstrip() + "\n"


def main() -> int:
    termos, armadilhas = carregar()
    problemas: list[str] = []
    texto = gerar(termos, armadilhas, problemas)
    for p in problemas:
        print("aviso:", p)
    graves = [p for p in problemas if "omitido" not in p]
    if "--verificar" in sys.argv:
        atual = DESTINO.read_text(encoding="utf-8") if DESTINO.exists() else ""
        if atual != texto:
            print("05-glossario.md desatualizado: rode manutencao/gerar_glossario.py")
            return 1
        return 1 if graves else 0
    DESTINO.write_text(texto, encoding="utf-8")
    print(f"{DESTINO.relative_to(RAIZ)}: {len(termos)} termos, {len(armadilhas)} armadilhas.")
    return 1 if graves else 0


if __name__ == "__main__":
    sys.exit(main())
