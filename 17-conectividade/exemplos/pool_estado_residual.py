#!/usr/bin/env python3
"""
pool_estado_residual.py — o que a conexão emprestada do pool "lembra" do
empréstimo anterior.

Demonstra, com um pool de UMA sessão (para garantir que é a mesma):
  - ALTER SESSION (NLS) e CLIENT_IDENTIFIER sobrevivem à devolução ao pool;
  - transação aberta NÃO sobrevive: o driver faz rollback na devolução;
  - session_callback roda quando a sessão é criada, não a cada empréstimo.

Uso:
    export ORA_USER=estudo ORA_PASSWORD='Estudo#2026' ORA_DSN=localhost:1521/FREEPDB1
    python3 pool_estado_residual.py

Resultado obtido em Oracle 21c XE e 26ai Free com python-oracledb 26.2
(ver ../06-connection-pools.md):
    2o empréstimo: mesmo SID, NLS_DATE_FORMAT='YYYY', CLIENT_IDENTIFIER='usuario-A',
                   transação = None
    callback executado 1 vez para 2 empréstimos
"""
import os

import oracledb

USUARIO = os.environ["ORA_USER"]
SENHA = os.environ["ORA_PASSWORD"]
DSN = os.environ["ORA_DSN"]

SQL_ESTADO = """
    SELECT SYS_CONTEXT('USERENV', 'SID'),
           TO_CHAR(SYSDATE),
           SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'),
           DBMS_TRANSACTION.LOCAL_TRANSACTION_ID
      FROM dual"""

chamadas_callback = 0


def preparar_sessao(conn: oracledb.Connection, tag_pedida: str | None) -> None:
    """Chamada pelo pool quando a sessão é NOVA (ou quando a tag pedida difere)."""
    global chamadas_callback
    chamadas_callback += 1
    conn.cursor().execute("ALTER SESSION SET NLS_DATE_FORMAT = 'DD/MM/YYYY'")


pool = oracledb.create_pool(user=USUARIO, password=SENHA, dsn=DSN,
                            min=1, max=1, increment=0,
                            session_callback=preparar_sessao)

# 1º empréstimo: muda o estado da sessão e deixa uma transação aberta.
with pool.acquire() as conn:
    cur = conn.cursor()
    cur.execute("ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY'")
    cur.execute("BEGIN DBMS_SESSION.SET_IDENTIFIER('usuario-A'); END;")
    cur.execute("UPDATE clientes SET limite_credito = limite_credito WHERE id_cliente = 1")
    print("1o empréstimo: sid, data, identificador, transação =", cur.execute(SQL_ESTADO).fetchone())
# saiu do bloco sem COMMIT: a conexão volta ao pool

# 2º empréstimo: outro "usuário" da aplicação recebe a mesma sessão.
with pool.acquire() as conn:
    print("2o empréstimo: sid, data, identificador, transação =",
          conn.cursor().execute(SQL_ESTADO).fetchone())

print(f"callback executado {chamadas_callback} vez para 2 empréstimos")
pool.close()
