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
      --senha-sys 'senha' --laboratorio-descartavel [--filtro 09-] [--saida testes/resultados]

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

from avaliacao import avaliar, RE_ERRO
from evidencias import (InventarioInvalido, inventario, ultima_etapa, saida_timeout,
                        separar_itens, diferencas_objetos)

RAIZ = Path(__file__).resolve().parent.parent
DESTINO = "/tmp/repo"
USUARIO = "estudo"
SENHA = "Estudo#2026"

RE_TESTE = re.compile(r"^--\s*Teste\s*:\s*(\w+)\s*(?:[—-]\s*(.*))?$", re.M | re.I)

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
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SET HEADING OFF FEEDBACK OFF PAGESIZE 0 LINESIZE 300 TRIMSPOOL ON
SELECT 'OBJ ' || object_type || ' ' || object_name FROM user_objects
 WHERE object_name NOT LIKE 'BIN$%' AND object_name NOT LIKE 'SYS_%'
   AND object_name NOT LIKE 'ISEQ$%'
 ORDER BY 1;
SELECT 'INVALID ' || object_type || ' ' || object_name FROM user_objects
 WHERE status = 'INVALID' AND object_name NOT LIKE 'BIN$%' AND object_name NOT LIKE 'SYS_%'
   AND object_name NOT LIKE 'ISEQ$%'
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
PROMPT INVENTARIO_FIM_OK
EXIT SUCCESS ROLLBACK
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
    interromper: bool = False


def sh(args: list[str], entrada: str | None = None, timeout: int = 300) -> tuple[int, str]:
    try:
        p = subprocess.run(args, input=entrada, capture_output=True, text=True,
                           timeout=timeout, encoding="utf-8", errors="replace")
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired as exc:
        return -999, saida_timeout(exc.stdout, exc.stderr)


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
        rc, out = self.como_estudo(LISTAR_OBJETOS, timeout=60)
        return inventario(rc, out)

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


def executar_script(db: Banco, rel: str, modo: str, cwd: str, timeout: int,
                    chamada: str | None = None, protegidos=()) -> Resultado:
    res = Resultado(script=rel, modo=modo)
    texto = (RAIZ / rel).read_text(encoding="utf-8")
    if Path(rel).name == "instalar.sql":
        # O instalador chama os outros scripts da pasta: os erros esperados estão neles.
        texto = "\n".join(f.read_text(encoding="utf-8") for f in sorted((RAIZ / rel).parent.glob("*.sql")))
    nome = chamada or Path(rel).name
    try:
        antes = db.objetos()
    except InventarioInvalido as exc:
        res.situacao = "falha"
        res.observacoes.append(f"inventário anterior inválido; script não executado: {exc}")
        res.interromper = True
        return res
    t0 = time.time()
    roteiro = PREAMBULO + f"@{nome}\nROLLBACK;\nEXIT\n"
    if modo == "dba":
        rc, saida = db.como_dba(roteiro, cwd=cwd, timeout=timeout)
    else:
        rc, saida = db.como_estudo(roteiro, cwd=cwd, timeout=timeout)
    res.segundos = round(time.time() - t0, 1)
    if rc == -999:
        res.observacoes.append("última etapa PB10: " + ultima_etapa(saida) if "playbooks/10-" in rel else "estado após timeout não comprovado")
        res.interromper = True
        avaliar(res, texto, saida, rc)
        return res
    try:
        depois = db.objetos()
    except InventarioInvalido as exc:
        res.observacoes.append(f"inventário posterior inválido: {exc}")
        res.interromper = True
        avaliar(res, texto, saida, rc)
        return res
    dados_antes = {x for x in antes if x.startswith("DADOS ")}
    dados_depois = {x for x in depois if x.startswith("DADOS ")}
    alteradas = sorted({x.split()[1] for x in dados_depois ^ dados_antes})
    if alteradas:
        res.observacoes.append("dados de exemplo alterados: " + ", ".join(alteradas))
    nome_script = Path(rel).name
    novos, removidos, invalidos = diferencas_objetos(
        antes, depois, protegidos, limpeza=nome_script.startswith("99-"))
    # Instaladores/preparações podem criar objetos; não podem apagar os protegidos
    # nem introduzir objetos inválidos. 99-* pode remover só objetos não protegidos.
    if not (nome_script == "instalar.sql" or nome_script.startswith("00-")):
        res.objetos_restantes = novos
    if removidos:
        res.observacoes.append("objetos removidos: " + ", ".join(removidos))
    if invalidos:
        res.observacoes.append("novos objetos inválidos: " + ", ".join(invalidos))
    avaliar(res, texto, saida, rc)
    if rc != 0 or res.objetos_restantes or alteradas or removidos or invalidos:
        res.interromper = True
    return res


def preparar_usuario(db: Banco) -> None:
    criar = (RAIZ / "00-ambiente" / "01-criar-usuario.sql").read_text(encoding="utf-8")
    criar = re.sub(r"\bestudo\b", db.usuario, criar)
    # Não matar sessões nem apagar conta preexistente. Um laboratório novo
    # precisa ter o usuário ausente; --sem-preparo usa um schema já instalado.
    roteiro = f"""WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SET HEADING OFF FEEDBACK OFF PAGESIZE 0
SELECT 'USUARIO_EXISTE ' || COUNT(*) FROM dba_users WHERE username = UPPER('{db.usuario}');
EXIT SUCCESS ROLLBACK
"""
    rc, out = db.como_dba(roteiro)
    if rc != 0 or RE_ERRO.search(out) or out.strip() != "USUARIO_EXISTE 0":
        sys.exit("usuário existente ou descoberta inconclusiva; use container novo ou --sem-preparo em laboratório autorizado")
    rc, out = db.como_dba(PREAMBULO + "WHENEVER SQLERROR EXIT FAILURE ROLLBACK\n"
                         "WHENEVER OSERROR EXIT FAILURE ROLLBACK\n" + criar + "\nEXIT SUCCESS ROLLBACK\n")
    if rc != 0 or RE_ERRO.search(out):
        sys.exit("criação do usuário falhou; descarte o laboratório ou investigue")
    rc, out = db.como_estudo(PREAMBULO + "@instalar.sql\nEXIT\n", cwd=f"{db.destino}/00-ambiente")
    if rc != 0 or "FALHA" in out or RE_ERRO.search(out):
        sys.exit("instalação do schema de exemplo falhou; descarte o laboratório ou investigue")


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
    cont = {k: sum(1 for r in resultados if r.situacao == k) for k in ("ok", "aviso", "falha", "ignorado", "bloqueado")}
    linhas = [f"# Resultado da execução — {versao}", "",
              f"Scripts: {len(resultados)} · ok {cont['ok']} · aviso {cont['aviso']} · "
              f"falha {cont['falha']} · manuais {cont['ignorado']} · bloqueados {cont['bloqueado']}", "",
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
    ap.add_argument("--sem-preparo", action="store_true", help="usa schema didático já instalado")
    ap.add_argument("--laboratorio-descartavel", action="store_true", required=True,
                    help="confirma autorização: scripts executam DDL/DML em laboratório descartável")
    args = ap.parse_args()
    if not re.fullmatch(r"estudo(?:_[a-z0-9_]{1,20})?", args.usuario):
        ap.error("usuário deve ser estudo ou estudo_<sufixo> (minúsculas)")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", args.container):
        ap.error("nome/id de container inválido")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]*", args.pdb):
        ap.error("serviço de PDB inválido")

    db = Banco(args.container, args.pdb, args.senha_sys, args.usuario)
    db.copiar_repositorio()
    _, versao = db.como_dba("SET HEADING OFF FEEDBACK OFF\nSELECT banner_full FROM v$version;\nEXIT\n")
    versao = " ".join(versao.split())
    print(f"Banco: {versao}")
    if not args.sem_preparo:
        preparar_usuario(db)
        print("Usuário de estudo e schema de exemplo instalados.")
    try:
        protegidos, invalidos_iniciais, _ = separar_itens(db.objetos())
    except InventarioInvalido as exc:
        sys.exit(f"inventário inicial inválido: {exc}")
    if invalidos_iniciais:
        sys.exit("objetos inválidos no inventário inicial; não executar a suíte")

    resultados: list[Resultado] = []
    interrompido = False
    for rel, cwd in listar_unidades(args.filtro):
        texto = (RAIZ / rel).read_text(encoding="utf-8")
        modo, motivo = modo_do_script(texto)
        if interrompido:
            r = Resultado(script=rel, modo=modo, situacao="bloqueado", observacoes=["execução anterior sem garantia de isolamento"])
        elif modo == "manual":
            r = Resultado(script=rel, modo=modo, situacao="ignorado", observacoes=[motivo or "manual"])
        else:
            r = executar_script(db, rel, modo, f"{db.destino}/{cwd}", args.timeout, protegidos=protegidos)
        resultados.append(r)
        interrompido = interrompido or r.interromper
        marca = {"ok": "✔", "aviso": "~", "falha": "✘", "ignorado": "·", "bloqueado": "·"}[r.situacao]
        extra = " ".join(r.erros_inesperados + r.observacoes + r.objetos_restantes[:3])
        print(f"{marca} {rel} ({r.segundos}s) {extra}", flush=True)
        if r.situacao == "falha" and r.trecho:
            print("Trecho da saída (laboratório fictício):\n" + r.trecho, flush=True)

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
