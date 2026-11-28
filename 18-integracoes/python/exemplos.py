"""Integração Python × Oracle com python-oracledb (modo thin).

Pré-requisitos: schema de exemplo (00-ambiente) e 18-integracoes/00-preparar.sql
no mesmo usuário. Uso:

    export ORA_USER=estudo ORA_PASSWORD='...' ORA_DSN=localhost:1521/FREEPDB1
    python exemplos.py

Cada função mostra um padrão; test_integracao.py confere os resultados.
"""
from __future__ import annotations

import json
from decimal import Decimal

import oracledb

from conexao import conectar, criar_pool


# --- 1. Consulta com bind variable ------------------------------------------
def pedidos_por_status(conn: oracledb.Connection, status: str) -> list[tuple]:
    # :status é bind variable: o texto do SQL é sempre o mesmo (um cursor
    # compartilhado no servidor) e o valor nunca é interpretado como SQL.
    # NUNCA: f"... WHERE status = '{status}'" — injeção e hard parse a cada valor.
    sql = """SELECT id_pedido, id_cliente, data_pedido
               FROM pedidos
              WHERE status = :status
              ORDER BY id_pedido"""
    with conn.cursor() as cur:
        cur.arraysize = 500          # linhas por round-trip no fetch (padrão 100)
        cur.execute(sql, status=status)
        return cur.fetchall()


# --- 2. Function PL/SQL ------------------------------------------------------
def valor_pedido(conn: oracledb.Connection, id_pedido: int) -> Decimal | None:
    with conn.cursor() as cur:
        # Retorno como Decimal: valor monetário não deve virar float binário.
        return cur.callfunc("int_api_pedidos.valor_pedido", Decimal, [id_pedido])


# --- 3. Procedure com OUT NUMBER e OUT SYS_REFCURSOR -------------------------
def pedidos_do_cliente(conn: oracledb.Connection, id_cliente: int) -> tuple[int, list[tuple]]:
    with conn.cursor() as cur:
        qtd = cur.var(int)
        ref = cur.var(oracledb.DB_TYPE_CURSOR)
        cur.callproc("int_api_pedidos.pedidos_do_cliente", [id_cliente, qtd, ref])
        # Quem consome o REF CURSOR fecha: o "with" fecha mesmo se der erro.
        # Cursor esquecido aberto acumula até ORA-01000 (maximum open cursors).
        with ref.getvalue() as rc:
            linhas = rc.fetchall()
        return qtd.getvalue(), linhas


# --- 4. Tratamento de erro pelo código ORA -----------------------------------
def pedidos_do_cliente_ou_vazio(conn: oracledb.Connection, id_cliente: int) -> tuple[int, list]:
    try:
        return pedidos_do_cliente(conn, id_cliente)
    except oracledb.DatabaseError as exc:
        erro, = exc.args
        # Decida pelo código (estável), não pelo texto (muda com NLS_LANGUAGE).
        if erro.code == 20001:
            return 0, []
        raise


# --- 5. CLOB de entrada grande e controle de transação -----------------------
def registrar_evento(conn: oracledb.Connection, tipo: str, payload: dict) -> int:
    texto = json.dumps(payload, ensure_ascii=False)
    with conn.cursor() as cur:
        id_evento = cur.var(int)
        # Acima de 32 KB, string em parâmetro PL/SQL precisa ir como LOB.
        # createlob cria um LOB temporário no servidor com o conteúdo.
        valor = conn.createlob(oracledb.DB_TYPE_CLOB, texto) if len(texto) > 32000 else texto
        cur.callproc("int_api_pedidos.registrar_evento", [tipo, valor, id_evento])
        return id_evento.getvalue()
    # Sem commit aqui: quem chama decide (ver gravar_eventos_atomicamente).


def gravar_eventos_atomicamente(conn: oracledb.Connection, eventos: list[tuple[str, dict]]) -> list[int]:
    """Tudo ou nada: se um evento falhar, nenhum fica gravado."""
    ids = []
    try:
        for tipo, payload in eventos:
            ids.append(registrar_evento(conn, tipo, payload))
        conn.commit()
        return ids
    except Exception:
        conn.rollback()
        raise


# --- 6. Lote: executemany com batcherrors ------------------------------------
def carga_em_lote(conn: oracledb.Connection, tabela: str, linhas: list[tuple]) -> tuple[int, list]:
    """Uma chamada, N linhas. Com batcherrors, as linhas válidas entram e as
    inválidas voltam com o erro e a posição (como o SAVE EXCEPTIONS do FORALL)."""
    if not tabela.isidentifier():      # nome de objeto não aceita bind: valide
        raise ValueError("nome de tabela inválido")
    with conn.cursor() as cur:
        cur.executemany(f"INSERT INTO {tabela} (id, descricao) VALUES (:1, :2)",
                        linhas, batcherrors=True)
        # A ordem da lista de erros não é garantida: ordene pela posição.
        erros = sorted((e.offset, e.full_code) for e in cur.getbatcherrors())
        return cur.rowcount, erros


def roundtrips(conn: oracledb.Connection) -> int:
    """Round-trips desta sessão até agora (exige acesso a V$MYSTAT/V$STATNAME)."""
    with conn.cursor() as cur:
        cur.execute("""SELECT s.value
                         FROM v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#
                        WHERE n.name = 'SQL*Net roundtrips to/from client'""")
        return int(cur.fetchone()[0])


# --- 7. DataFrame (opcional: pip install -r requirements-df.txt) -------------
def vendas_por_categoria_df(conn: oracledb.Connection):
    import pyarrow  # noqa: F401 - só para falhar cedo se não estiver instalado

    odf = conn.fetch_df_all(statement="""
        SELECT c.nome AS categoria,
               SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor
          FROM itens_pedido i
          JOIN produtos   pr ON pr.id_produto   = i.id_produto
          JOIN categorias c  ON c.id_categoria  = pr.id_categoria
          JOIN pedidos    p  ON p.id_pedido     = i.id_pedido
         WHERE p.status <> 'CANCELADO'
         GROUP BY c.nome
         ORDER BY valor DESC""")
    # OracleDataFrame expõe o formato Apache Arrow; daí para pandas sem cópia por linha.
    return pyarrow.table(odf).to_pandas()


def main() -> None:
    with conectar() as conn:
        print("autocommit padrão do python-oracledb:", conn.autocommit)
        print("1. pedidos ABERTO:", pedidos_por_status(conn, "ABERTO"))
        print("2. valor do pedido 1001:", valor_pedido(conn, 1001))
        qtd, linhas = pedidos_do_cliente(conn, 1)
        print(f"3. cliente 1: {qtd} pedidos; primeiro: {linhas[0]}")
        print("4. cliente 999:", pedidos_do_cliente_ou_vazio(conn, 999))
        ids = gravar_eventos_atomicamente(conn, [("TESTE", {"origem": "python", "ok": True})])
        print("5. evento gravado:", ids)
        with conn.cursor() as cur:
            cur.execute("DELETE FROM int_eventos WHERE id_evento = :1", [ids[0]])
        conn.commit()
        try:
            print("7. DataFrame:\n", vendas_por_categoria_df(conn))
        except ImportError:
            print("7. DataFrame: instale requirements-df.txt para ver este exemplo")

    pool = criar_pool()
    with pool.acquire() as conn:
        print("pool: conexão emprestada, versão do servidor", conn.version)
    pool.close()


if __name__ == "__main__":
    main()
