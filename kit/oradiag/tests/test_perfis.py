"""Permissões reais em contas novas, apenas no container descartável autorizado."""
import os
import re
import secrets
from pathlib import Path

import pytest

from oradiag.cobertura import VISOES_DBA, motivos_gate

pytestmark = [
    pytest.mark.integracao,
    pytest.mark.skipif(os.environ.get("ORA_TESTE_DDL") != "1"
                       or not os.environ.get("ORA_SYS_PASSWORD"),
                       reason="requer autorização explícita e SYS no laboratório descartável"),
]
ROTEIRO = Path(__file__).resolve().parents[3] / "00-ambiente" / "05-perfis-laboratorio.sql"


def test_perfis_separados():
    import oracledb
    from oradiag.snapshot import capturar

    dsn = os.environ["ORA_DSN"]
    roles = []
    users = []
    nomes = ("DEV", "JOB", "DBLINK", "DIAG", "AGENTE")
    esperado = {"LAB_OPL_" + n for n in nomes}
    texto = ROTEIRO.read_text(encoding="utf-8")
    sql = "\n".join(l for l in texto.splitlines()
                    if not l.startswith("--") and not l.startswith("WHENEVER"))
    stmts = [s.strip() for s in sql.split(";") if s.strip()]
    # Detecta divergência entre a lista de views do papel e a implementação.
    concedidas = set(re.findall(r"GRANT SELECT ON SYS\.(DBA_\w+) TO LAB_OPL_DIAG", sql))
    assert concedidas == set(VISOES_DBA)

    with oracledb.connect(user="sys", password=os.environ["ORA_SYS_PASSWORD"],
                          dsn=dsn, mode=oracledb.AUTH_MODE_SYSDBA) as adm:
        with adm.cursor() as cur:
            cur.execute("SELECT SYS_CONTEXT('USERENV','CON_NAME') FROM dual")
            assert cur.fetchone()[0] not in ("CDB$ROOT", "PDB$SEED")
            cur.execute("SELECT role FROM dba_roles WHERE role LIKE 'LAB_OPL_%'")
            assert not (set(r[0] for r in cur) & esperado), "papéis já existem; não alterar"
            try:
                for stmt in stmts:
                    cur.execute(stmt)
                    if stmt.startswith("CREATE ROLE "):
                        roles.append(stmt.split()[2])

                contas = {}
                for tipo in ("DEV", "DIAG", "AGENTE"):
                    nome = "LAB_OPL_U_" + secrets.token_hex(5).upper()
                    senha = "LabA9_" + secrets.token_hex(12)
                    cur.execute(f'CREATE USER {nome} IDENTIFIED BY "{senha}"')
                    users.append(nome)
                    cur.execute(f"GRANT LAB_OPL_{tipo} TO {nome}")
                    contas[tipo] = dict(user=nome, password=senha, dsn=dsn)

                # 26ai usa ORA-41900 para falta de privilégio de objeto.
                # Não aceitar qualquer erro, nem usar 41900 para falha de CREATE TABLE.
                def negado(c, comando, codigos=(1031, 942, 41900)):
                    with pytest.raises(oracledb.DatabaseError) as exc:
                        c.execute(comando)
                    assert exc.value.args[0].code in codigos

                with oracledb.connect(**contas["AGENTE"]) as con:
                    with con.cursor() as c:
                        c.execute("SELECT COUNT(*) FROM estudo.produtos")
                        assert c.fetchone()[0] > 0
                        negado(c, "SELECT * FROM estudo.produtos WHERE 1=0 FOR UPDATE")
                        negado(c, "LOCK TABLE estudo.produtos IN EXCLUSIVE MODE NOWAIT")
                        negado(c, "UPDATE estudo.produtos SET nome=nome WHERE 1=0")
                        negado(c, "SELECT COUNT(*) FROM estudo.clientes")
                        negado(c, "SELECT COUNT(*) FROM sys.dba_objects")
                        negado(c, "CREATE TABLE tmp_nao_autorizada (id NUMBER)", (1031,))
                        c.execute("SELECT privilege FROM session_privs")
                        assert set(r[0] for r in c) == {"CREATE SESSION"}

                with oracledb.connect(**contas["DIAG"]) as con:
                    snap = capturar(con, "ESTUDO", dicionario="dba")
                    assert {"CLIENTES", "PRODUTOS"} <= set(snap["tabelas"])
                    assert not motivos_gate(snap)
                    with con.cursor() as c:
                        negado(c, "SELECT COUNT(*) FROM estudo.clientes")
                        negado(c, "CREATE TABLE tmp_nao_autorizada (id NUMBER)", (1031,))

                with oracledb.connect(**contas["DEV"]) as con:
                    with con.cursor() as c:
                        c.execute("SELECT privilege FROM session_privs")
                        privs = {r[0] for r in c}
                        assert {"CREATE SESSION", "CREATE TABLE", "CREATE PROCEDURE"} <= privs
                        assert not ({"CREATE JOB", "CREATE DATABASE LINK", "SELECT ANY DICTIONARY",
                                     "SELECT ANY TABLE", "READ ANY TABLE"} & privs)
            finally:
                for nome in reversed(users):
                    cur.execute(f"DROP USER {nome} CASCADE")
                for papel in reversed(roles):
                    cur.execute(f"DROP ROLE {papel}")
