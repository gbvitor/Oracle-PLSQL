"""Testa o próprio bloco PL/SQL do kit 15, em Oracle descartável."""
import os
from pathlib import Path

import pytest

pytestmark = pytest.mark.integracao
SCRIPT = Path(__file__).resolve().parents[3] / "kit" / "sql" / "15-buscar-valor.sql"


def executar(con, **alteracoes):
    texto = SCRIPT.read_text(encoding="utf-8")
    bloco = texto[texto.index("\nDECLARE\n") + 1:texto.index("\n/\n")]
    params = dict(valor="10000000000103", dono=con.username.upper(), tabela="CLIENTES",
                  todas="N", modo="IGUAL", max_linhas=10000, max_colunas=20)
    params.update(alteracoes)
    with con.cursor() as cur:
        cur.callproc("dbms_output.enable", [None])
        cur.execute(bloco, params)
        linha, status = cur.var(str, size=32767), cur.var(int)
        saida = []
        while True:
            cur.callproc("dbms_output.get_line", [linha, status])
            if status.getvalue():
                break
            saida.append(linha.getvalue())
    return "\n".join(saida)


@pytest.fixture
def con():
    import oracledb
    with oracledb.connect(user=os.environ["ORA_USER"], password=os.environ["ORA_PASSWORD"],
                          dsn=os.environ["ORA_DSN"]) as c:
        yield c


def test_busca_nominal(con):
    s = executar(con)
    assert "ACHADO CLIENTES.DOCUMENTO linhas=1" in s
    assert "erros=0" in s
    assert "COBERTURA CANDIDATAS_VISIVEIS_MEDIDAS" in s


def test_limite_linhas_nao_informa_zero(con):
    s = executar(con, max_linhas=1)
    assert "motivo=LIMITE_LINHAS" in s
    assert "medidas=0 achados=0" in s
    assert "COBERTURA PARCIAL_OU_NAO_MEDIDA" in s
    assert "ACHADO " not in s


def test_limite_colunas(con):
    s = executar(con, max_colunas=1)
    assert "tentadas=1 medidas=1" in s
    assert "COBERTURA PARCIAL_OU_NAO_MEDIDA" in s


def test_escopo_inexistente(con):
    s = executar(con, tabela="TMP_INEXISTENTE_K15_9084")
    assert "candidatas=0" in s
    assert "COBERTURA PARCIAL_OU_NAO_MEDIDA" in s


def test_schema_inteiro_exige_autorizacao(con):
    import oracledb
    with pytest.raises(oracledb.DatabaseError) as exc:
        executar(con, tabela=None)
    assert exc.value.args[0].code == 20002


def test_busca_contem_sem_curinga(con):
    s = executar(con, modo="CONTEM", valor="%")
    assert "achados=0" in s
    assert "erros=0" in s


@pytest.mark.skipif(os.environ.get("ORA_TESTE_DDL") != "1", reason="DDL apenas em laboratório descartável")
def test_limite_independe_de_estatisticas(con):
    from uuid import uuid4
    tabela = "TMP_K15_" + uuid4().hex[:10].upper()
    with con.cursor() as cur:
        cur.execute(f"CREATE TABLE {tabela} (texto VARCHAR2(20))")
        try:
            cur.execute(f"INSERT INTO {tabela} VALUES ('ALVO')")
            cur.execute(f"INSERT INTO {tabela} VALUES ('ALVO')")
            con.commit()
            cur.execute("SELECT num_rows FROM user_tables WHERE table_name=:t", t=tabela)
            assert cur.fetchone()[0] is None
            s = executar(con, tabela=tabela, valor="ALVO", max_linhas=1)
            assert "motivo=LIMITE_LINHAS" in s
            assert "ACHADO " not in s
        finally:
            cur.execute(f"DROP TABLE {tabela} PURGE")
