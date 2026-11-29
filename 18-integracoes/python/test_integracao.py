"""Testes de integração contra um Oracle real (laboratório, nunca produção).

    pip install -r requirements.txt          (+ requirements-df.txt para o teste de DataFrame)
    export ORA_USER=... ORA_PASSWORD=... ORA_DSN=localhost:1521/FREEPDB1
    pytest -v

Exigem o schema de exemplo e 18-integracoes/00-preparar.sql no usuário.
Os testes que gravam desfazem o que fizeram.
"""
from __future__ import annotations

import datetime as dt
from decimal import Decimal

import oracledb
import pytest

import exemplos
from conexao import conectar


@pytest.fixture()
def conn():
    with conectar() as c:
        yield c
        c.rollback()


@pytest.fixture()
def tabela_lote(conn):
    with conn.cursor() as cur:
        cur.execute("""CREATE TABLE tmp_int_lote (
                           id        NUMBER CONSTRAINT pk_tmp_int_lote PRIMARY KEY,
                           descricao VARCHAR2(10) NOT NULL)""")
    yield "tmp_int_lote"
    with conn.cursor() as cur:
        cur.execute("DROP TABLE tmp_int_lote PURGE")


def test_autocommit_desligado_por_padrao(conn):
    assert conn.autocommit is False


def test_consulta_com_bind(conn):
    linhas = exemplos.pedidos_por_status(conn, "ABERTO")
    assert linhas and all(isinstance(l[2], dt.datetime) for l in linhas)


def test_function_devolve_decimal(conn):
    assert exemplos.valor_pedido(conn, 1001) == Decimal("1045.5")
    assert exemplos.valor_pedido(conn, -1) is None


def test_procedure_com_ref_cursor(conn):
    qtd, linhas = exemplos.pedidos_do_cliente(conn, 1)
    assert qtd == 4 == len(linhas)
    assert [l[0] for l in linhas] == [1022, 1015, 1006, 1001]


def test_erro_de_negocio_pelo_codigo(conn):
    with pytest.raises(oracledb.DatabaseError) as exc:
        exemplos.pedidos_do_cliente(conn, 999)
    erro, = exc.value.args
    assert erro.code == 20001 and erro.full_code == "ORA-20001"
    assert exemplos.pedidos_do_cliente_ou_vazio(conn, 999) == (0, [])


def test_clob_grande_e_rollback(conn):
    payload = {"itens": ["x" * 100] * 1000}           # ~100 KB de JSON
    id_evento = exemplos.registrar_evento(conn, "GRANDE", payload)
    with conn.cursor() as cur:
        cur.execute("SELECT DBMS_LOB.GETLENGTH(payload) FROM int_eventos WHERE id_evento = :1", [id_evento])
        assert cur.fetchone()[0] > 100_000
    conn.rollback()
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM int_eventos WHERE id_evento = :1", [id_evento])
        assert cur.fetchone()[0] == 0


def test_payload_invalido_vira_erro_20002_e_nada_fica(conn):
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM int_eventos")
        antes = cur.fetchone()[0]
    with pytest.raises(oracledb.DatabaseError) as exc:
        with conn.cursor() as cur:
            ident = cur.var(int)
            cur.callproc("int_api_pedidos.registrar_evento", ["RUIM", "isto não é json", ident])
    assert exc.value.args[0].code == 20002
    with conn.cursor() as cur:
        cur.execute("SELECT COUNT(*) FROM int_eventos")
        assert cur.fetchone()[0] == antes


def test_executemany_com_batcherrors(conn, tabela_lote):
    linhas = [(1, "um"), (2, "dois"), (2, "repetido"), (3, "texto longo demais"), (4, "quatro")]
    inseridas, erros = exemplos.carga_em_lote(conn, tabela_lote, linhas)
    assert inseridas == 3
    assert erros == [(2, "ORA-00001"), (3, "ORA-12899")]


def test_executemany_economiza_round_trips(conn, tabela_lote):
    dados = [(i, f"d{i}") for i in range(1, 1001)]
    inicio = exemplos.roundtrips(conn)
    with conn.cursor() as cur:
        for linha in dados[:500]:
            cur.execute("INSERT INTO tmp_int_lote VALUES (:1, :2)", linha)
    meio = exemplos.roundtrips(conn)
    with conn.cursor() as cur:
        cur.executemany("INSERT INTO tmp_int_lote VALUES (:1, :2)", dados[500:])
    fim = exemplos.roundtrips(conn)
    um_a_um = meio - inicio - 1        # desconta a consulta de medição
    em_lote = fim - meio - 1
    print(f"\nround-trips: 500 execute = {um_a_um}; executemany(500) = {em_lote}")
    assert um_a_um >= 500 and em_lote <= 3


def test_arraysize_reduz_round_trips_do_fetch(conn):
    sql = "SELECT level FROM dual CONNECT BY level <= 5000"
    medidas = {}
    for tamanho in (10, 1000):
        inicio = exemplos.roundtrips(conn)
        with conn.cursor() as cur:
            cur.arraysize = tamanho
            cur.prefetchrows = tamanho
            cur.execute(sql)
            assert len(cur.fetchall()) == 5000
        medidas[tamanho] = exemplos.roundtrips(conn) - inicio - 1
    print(f"\nround-trips para 5000 linhas: arraysize 10 = {medidas[10]}; 1000 = {medidas[1000]}")
    assert medidas[10] > 10 * medidas[1000]


def test_number_como_float_x_decimal(conn):
    sql = "SELECT 0.1, 0.2, 0.1 + 0.2 FROM dual"
    with conn.cursor() as cur:
        cur.execute(sql)
        a, b, soma_no_banco = cur.fetchone()
    # NUMBER é decimal no banco; o padrão do driver é float (binário) no Python.
    assert a + b != soma_no_banco                # 0.30000000000000004 != 0.3
    with conn.cursor() as cur:
        # Por cursor: NUMBER chega como Decimal. Global: oracledb.defaults.fetch_decimals = True
        cur.outputtypehandler = lambda c, meta: (
            c.var(Decimal, arraysize=c.arraysize)
            if meta.type_code is oracledb.DB_TYPE_NUMBER else None)
        cur.execute(sql)
        a, b, soma_no_banco = cur.fetchone()
    assert a + b == soma_no_banco == Decimal("0.3")


def test_timestamp_with_time_zone(conn):
    with conn.cursor() as cur:
        cur.execute("""SELECT TIMESTAMP '2026-03-10 12:00:00 -03:00',
                              CAST(TIMESTAMP '2026-03-10 12:00:00 -03:00' AS DATE)
                         FROM dual""")
        tstz, data = cur.fetchone()
    # Documenta o comportamento do driver: o valor chega como datetime;
    # o teste imprime o tzinfo para o leitor ver o que a versão instalada faz.
    print(f"\nTSTZ -> {tstz!r}; DATE -> {data!r}")
    assert isinstance(tstz, dt.datetime) and isinstance(data, dt.datetime)
    assert data.tzinfo is None


def test_dataframe(conn):
    pytest.importorskip("pyarrow")
    pytest.importorskip("pandas")
    df = exemplos.vendas_por_categoria_df(conn)
    assert list(df.columns) == ["CATEGORIA", "VALOR"]
    assert len(df) > 0
