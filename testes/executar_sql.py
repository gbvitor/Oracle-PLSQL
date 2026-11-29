#!/usr/bin/env python3
"""
Executor dos scripts .sql do repositório contra um Oracle real em container.

Para cada script:
  1. guarda a lista de objetos do usuário de estudo;
  2. roda o script no SQL*Plus de dentro do container (docker exec);
  3. coleta os códigos ORA-/PLS-/SP2- da saída;
  4. compara com os códigos que o próprio script cita (comentários "Esperado:");
  5. confere se o script deixou objetos para trás (convenção de limpeza);
  6. procura "FALHOU" (testes de aceite) e "compilation errors".

Classificação do script pelo cabeçalho (linha "-- Teste  : ..."):
  automatico (padrão) | dba (roda como SYSTEM) | manual (não roda: duas sessões,
  servidor de arquivos, interação) — o motivo vem depois do traço.

Uso:
  python3 testes/executar_sql.py --container ora21 --pdb XEPDB1 \
      --senha-sys 'senha' [--filtro 09-] [--saida testes/resultados]

Só biblioteca padrão; precisa do docker no PATH.
"""
from __future__ import annotations

import argparse
import json
import re
import subprocess
import sys
import time
from dataclasses import dataclass, field, asdict
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = "/tmp/repo"
USUARIO = "estudo"
SENHA = "Estudo#2026"

# Códigos que aparecem como "moldura" de outro erro e não indicam falha sozinhos.
MOLDURA = {"ORA-06512", "ORA-06550", "ORA-04088", "ORA-06502"}
RE_ERRO = re.compile(r"\b(ORA-\d{5}|PLS-\d{5}|SP2-\d{4})\b")
RE_TESTE = re.compile(r"^--\s*Teste\s*:\s*(\w+)\s*(?:[—-]\s*(.*))?$", re.M | re.I)
# [23ai+] Linhas de detalhe acrescentadas a um erro principal, ex.:
#   ORA-03301: (detalhes do erro ORA-00001) a linha com valores ... já existe
RE_DETALHE = re.compile(r"^(ORA-\d{5}): \((?:detalhes do erro|error details for) ORA-\d{5}\)", re.M | re.I)
RE_COMPILACAO = re.compile(r"(compilation errors|erros de compila)", re.I)

PREAMBULO = """\
SET ECHO OFF
SET TERMOUT ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 200
SET TRIMSPOOL ON
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
"""

LISTAR_OBJETOS = """\
SET HEADING OFF FEEDBACK OFF PAGESIZE 0 LINESIZE 300 TRIMSPOOL ON
SELECT object_type || ' ' || object_name FROM user_objects
 WHERE object_name NOT LIKE 'BIN$%' AND object_name NOT LIKE 'SYS_%'
   AND object_name NOT LIKE 'ISEQ$$%'
 ORDER BY 1;
-- Impressão digital dos dados do schema de exemplo: detecta script que confirma
-- alteração sem desfazer (contaminando os scripts seguintes).
SELECT 'DADOS ' || t || ' ' || v FROM (
  SELECT 'departamentos' t, COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*))) v FROM departamentos UNION ALL
  SELECT 'funcionarios',    COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM funcionarios  UNION ALL
  SELECT 'clientes',        COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM clientes      UNION ALL
  SELECT 'categorias',      COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM categorias    UNION ALL
  SELECT 'produtos',        COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM produtos      UNION ALL
  SELECT 'pedidos',         COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM pedidos       UNION ALL
  SELECT 'itens_pedido',    COUNT(*) || ':' || SUM(ORA_HASH(JSON_OBJECT(*)))   FROM itens_pedido);
EXIT
"""


@dataclass
class Resultado:
    script: str
    modo: str
    situacao: str = "pendente"   # ok | falha | aviso | ignorado
    segundos: float = 0.0
    erros_obtidos: list[str] = field(default_factory=list)
    erros_inesperados: list[str] = field(default_factory=list)
    objetos_restantes: list[str] = field(default_factory=list)
    observacoes: list[str] = field(default_factory=list)
    trecho: str = ""


def sh(args: list[str], entrada: str | None = None, timeout: int = 300) -> tuple[int, str]:
    try:
        p = subprocess.run(args, input=entrada, capture_output=True, text=True,
                           timeout=timeout, encoding="utf-8", errors="replace")
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired as exc:
        saida = (exc.stdout or b"")
        if isinstance(saida, bytes):
            saida = saida.decode("utf-8", "replace")
        return -999, saida + "\n<<TIMEOUT>>"


class Banco:
    def __init__(self, container: str, pdb: str, senha_sys: str, usuario: str = USUARIO):
        self.usuario = usuario
        self.destino = DESTINO if usuario == USUARIO else f"{DESTINO}-{usuario}"
        self.container = container
        self.pdb = pdb
        self.senha_sys = senha_sys

    def sqlplus(self, usuario: str, senha: str, roteiro: str, cwd: str | None = None,
                timeout: int = 300) -> tuple[int, str]:
        cwd = cwd or self.destino
        cmd = ["docker", "exec", "-i", "-w", cwd,
               "-e", "NLS_LANG=BRAZILIAN PORTUGUESE_BRAZIL.AL32UTF8",
               "-e", "NLS_DATE_FORMAT=DD/MM/RR",
               self.container, "sqlplus", "-s", "-L",
               f"{usuario}/\"{senha}\"@{self.pdb}"]
        return sh(cmd, roteiro, timeout)

    def como_estudo(self, roteiro: str, cwd: str | None = None, timeout: int = 300):
        return self.sqlplus(self.usuario, SENHA, roteiro, cwd, timeout)

    def como_dba(self, roteiro: str, cwd: str | None = None, timeout: int = 300):
        return self.sqlplus("system", self.senha_sys, roteiro, cwd, timeout)

    def objetos(self) -> set[str]:
        _, out = self.como_estudo(LISTAR_OBJETOS, timeout=60)
        return {l.strip() for l in out.splitlines() if l.strip() and not l.startswith("ORA-")}

    def copiar_repositorio(self) -> None:
        sh(["docker", "exec", "-u", "0", self.container, "rm", "-rf", self.destino])
        rc, out = sh(["docker", "cp", str(RAIZ), f"{self.container}:{self.destino}"])
        if rc != 0:
            sys.exit(f"falha ao copiar o repositório: {out}")
        # O SQL*Plus do container roda como 'oracle'; os arquivos chegam como root.
        sh(["docker", "exec", "-u", "0", self.container, "chmod", "-R", "a+rwX", self.destino])


def modo_do_script(texto: str) -> tuple[str, str]:
    m = RE_TESTE.search(texto[:3000])
    if not m:
        return "automatico", ""
    return m.group(1).lower(), (m.group(2) or "").strip()


def avaliar(res: Resultado, texto_script: str, saida: str, rc: int) -> None:
    obtidos = sorted(set(RE_ERRO.findall(saida)))
    res.erros_obtidos = obtidos
    detalhes = set(RE_DETALHE.findall(saida))
    citados = set(RE_ERRO.findall(texto_script)) | detalhes
    # Códigos de aplicação e exceções nomeadas citados sem o prefixo ORA-.
    for m in re.finditer(r"(?:RAISE_APPLICATION_ERROR\s*\(\s*|EXCEPTION_INIT\s*\(\s*\w+\s*,\s*)-(\d{4,5})",
                         texto_script, re.I):
        citados.add(f"ORA-{int(m.group(1)):05d}")
    # "Criado com advertências de compilação" (SP2-0804 etc.) é aviso, não erro.
    avisos = set(re.findall(r"^(SP2-\d{4}): .*(?:advert[eê]ncia|warning)", saida, re.M | re.I))
    inesperados = [e for e in obtidos if e not in citados and e not in MOLDURA and e not in avisos]
    # Cabeçalho "-- Teste  : automatico — saída lista erros como dado": a saída mostra
    # códigos de erro como conteúdo (histórico de jobs, alert log), não como falha.
    if re.search(r"^--\s*Teste\s*:.*erros como dado", texto_script[:3000], re.M | re.I):
        inesperados = []
    res.erros_inesperados = inesperados
    if rc == -999:
        res.observacoes.append("timeout (provável espera por trava ou entrada)")
    if "FALHOU" in saida:
        res.observacoes.append("teste de aceite com FALHOU")
    if RE_COMPILACAO.search(saida) and not re.search(r"compila|SHOW ERRORS|PLS-", texto_script, re.I):
        res.observacoes.append("objeto criado com erro de compilação")
    falhou = bool(inesperados) or rc == -999 or "FALHOU" in saida or \
        "objeto criado com erro de compilação" in res.observacoes
    if falhou:
        res.situacao = "falha"
    elif res.objetos_restantes or any(o.startswith("dados de exemplo") for o in res.observacoes):
        res.situacao = "aviso"
    else:
        res.situacao = "ok"
    # Trecho da saída em volta do primeiro problema, para o relatório.
    alvo = (inesperados[0] if inesperados else "FALHOU" if "FALHOU" in saida else
            "TIMEOUT" if rc == -999 else None)
    if alvo:
        i = saida.find(alvo)
        res.trecho = saida[max(0, i - 900): i + 400]


def executar_script(db: Banco, rel: str, modo: str, cwd: str, timeout: int,
                    chamada: str | None = None) -> Resultado:
    res = Resultado(script=rel, modo=modo)
    texto = (RAIZ / rel).read_text(encoding="utf-8")
    if Path(rel).name == "instalar.sql":
        # O instalador chama os outros scripts da pasta: os erros esperados estão neles.
        texto = "\n".join(f.read_text(encoding="utf-8") for f in sorted((RAIZ / rel).parent.glob("*.sql")))
    nome = chamada or Path(rel).name
    antes = db.objetos()
    t0 = time.time()
    roteiro = PREAMBULO + f"@{nome}\nROLLBACK;\nEXIT\n"
    if modo == "dba":
        rc, saida = db.como_dba(roteiro, cwd=cwd, timeout=timeout)
    else:
        rc, saida = db.como_estudo(roteiro, cwd=cwd, timeout=timeout)
    res.segundos = round(time.time() - t0, 1)
    depois = db.objetos()
    dados_antes = {x for x in antes if x.startswith("DADOS ")}
    dados_depois = {x for x in depois if x.startswith("DADOS ")}
    alteradas = sorted({x.split()[1] for x in dados_depois - dados_antes})
    if alteradas:
        res.observacoes.append("dados de exemplo alterados: " + ", ".join(alteradas))
    antes, depois = antes - dados_antes, depois - dados_depois
    # Instaladores e preparações deixam objetos de propósito; o par 99-* remove.
    if not (Path(rel).name == "instalar.sql" or Path(rel).name.startswith("00-")):
        res.objetos_restantes = sorted(depois - antes)
    avaliar(res, texto, saida, rc)
    return res


def preparar_usuario(db: Banco) -> None:
    criar = (RAIZ / "00-ambiente" / "01-criar-usuario.sql").read_text(encoding="utf-8")
    criar = re.sub(r"\bestudo\b", db.usuario, criar)
    roteiro = PREAMBULO + f"""
BEGIN
  FOR s IN (SELECT sid, serial# FROM v$session WHERE username = UPPER('{db.usuario}')) LOOP
    EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
  END LOOP;
END;
/
BEGIN EXECUTE IMMEDIATE 'DROP USER {db.usuario} CASCADE'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
{criar}
EXIT
"""
    rc, out = db.como_dba(roteiro)
    if "ORA-" in out:
        print(out)
    rc, out = db.como_estudo(PREAMBULO + "@instalar.sql\nEXIT\n", cwd=f"{db.destino}/00-ambiente")
    if "FALHA" in out or "ORA-" in out:
        print(out)
        sys.exit("instalação do schema de exemplo falhou")


def listar_unidades(filtro: str | None) -> list[tuple[str, str]]:
    """Devolve (caminho relativo, cwd relativo) na ordem de execução."""
    unidades: list[tuple[str, str]] = []
    for secao in sorted(p for p in RAIZ.iterdir() if p.is_dir() and re.match(r"\d\d-", p.name)):
        if secao.name == "00-ambiente":
            continue
        if secao.name == "16-mini-projetos":
            for proj in sorted(p for p in secao.iterdir() if p.is_dir()):
                unidades.append((str((proj / "instalar.sql").relative_to(RAIZ)), str(proj.relative_to(RAIZ))))
                unidades.append((str((proj / "99-remover.sql").relative_to(RAIZ)), str(proj.relative_to(RAIZ))))
            continue
        scripts = sorted(secao.rglob("*.sql"))
        primeiros = [s for s in scripts if s.name.startswith("00-")]
        ultimos = [s for s in scripts if s.name.startswith("99-")]
        meio = [s for s in scripts if s not in primeiros and s not in ultimos]
        for s in primeiros + meio + ultimos:
            unidades.append((str(s.relative_to(RAIZ)), str(s.parent.relative_to(RAIZ))))
    for extra in ("playbooks", "kit"):
        pasta = RAIZ / extra
        if pasta.is_dir():
            for s in sorted(pasta.rglob("*.sql")):
                unidades.append((str(s.relative_to(RAIZ)), str(s.parent.relative_to(RAIZ))))
    if filtro:
        unidades = [u for u in unidades if filtro in u[0]]
    return unidades


def relatorio_md(resultados: list[Resultado], versao: str) -> str:
    cont = {k: sum(1 for r in resultados if r.situacao == k) for k in ("ok", "aviso", "falha", "ignorado")}
    linhas = [f"# Resultado da execução — {versao}", "",
              f"Scripts: {len(resultados)} · ok {cont['ok']} · aviso {cont['aviso']} · "
              f"falha {cont['falha']} · não executados {cont['ignorado']}", "",
              "| Script | Modo | Situação | s | Erros obtidos | Inesperados | Objetos restantes | Observações |",
              "|---|---|---|---|---|---|---|---|"]
    for r in resultados:
        linhas.append("| {} | {} | {} | {} | {} | {} | {} | {} |".format(
            r.script, r.modo, r.situacao, r.segundos, " ".join(r.erros_obtidos),
            " ".join(r.erros_inesperados), " ".join(r.objetos_restantes[:6]),
            "; ".join(r.observacoes)))
    return "\n".join(linhas) + "\n"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--container", required=True)
    ap.add_argument("--pdb", required=True, help="serviço do PDB: XEPDB1 (XE 21c) ou FREEPDB1 (Free)")
    ap.add_argument("--senha-sys", required=True)
    ap.add_argument("--filtro", help="só scripts cujo caminho contém este texto")
    ap.add_argument("--saida", default=str(RAIZ / "testes" / "resultados"))
    ap.add_argument("--timeout", type=int, default=180)
    ap.add_argument("--usuario", default=USUARIO,
                    help="usuário de estudo (padrão estudo); use outro para rodar em paralelo")
    ap.add_argument("--sem-preparo", action="store_true", help="não recria o usuário de estudo")
    args = ap.parse_args()

    db = Banco(args.container, args.pdb, args.senha_sys, args.usuario)
    db.copiar_repositorio()
    _, versao = db.como_dba("SET HEADING OFF FEEDBACK OFF\nSELECT banner_full FROM v$version;\nEXIT\n")
    versao = " ".join(versao.split())
    print(f"Banco: {versao}")
    if not args.sem_preparo:
        preparar_usuario(db)
        print("Usuário de estudo e schema de exemplo instalados.")

    resultados: list[Resultado] = []
    for rel, cwd in listar_unidades(args.filtro):
        texto = (RAIZ / rel).read_text(encoding="utf-8")
        modo, motivo = modo_do_script(texto)
        if modo == "manual":
            r = Resultado(script=rel, modo=modo, situacao="ignorado", observacoes=[motivo or "manual"])
        else:
            r = executar_script(db, rel, modo, f"{db.destino}/{cwd}", args.timeout)
        resultados.append(r)
        marca = {"ok": "✔", "aviso": "~", "falha": "✘", "ignorado": "·"}[r.situacao]
        extra = " ".join(r.erros_inesperados + r.observacoes + r.objetos_restantes[:3])
        print(f"{marca} {rel} ({r.segundos}s) {extra}", flush=True)

    saida = Path(args.saida)
    saida.mkdir(parents=True, exist_ok=True)
    sufixo = args.container if args.usuario == USUARIO else f"{args.container}-{args.usuario}"
    (saida / f"{sufixo}.json").write_text(json.dumps(
        {"versao": versao, "resultados": [asdict(r) for r in resultados]}, ensure_ascii=False, indent=1),
        encoding="utf-8")
    (saida / f"{sufixo}.md").write_text(relatorio_md(resultados, versao), encoding="utf-8")
    falhas = [r for r in resultados if r.situacao == "falha"]
    print(f"\n{len(resultados)} scripts, {len(falhas)} falhas. Relatório em {saida}/{sufixo}.md")
    return 1 if falhas else 0


if __name__ == "__main__":
    sys.exit(main())
