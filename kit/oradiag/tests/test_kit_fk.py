"""Testa a consulta real de classificação de FKs no laboratório."""
import os
from pathlib import Path
from uuid import uuid4

import pytest

pytestmark = pytest.mark.integracao
SCRIPT = Path(__file__).resolve().parents[3] / "kit" / "sql" / "05-fks-sem-indice.sql"


def consultar(con, alertas="N"):
    texto = SCRIPT.read_text(encoding="utf-8")
    consulta = texto.split("-- CONSULTA_FK_INICIO\n", 1)[1].split("-- CONSULTA_FK_FIM", 1)[0].strip().rstrip(";")
    with con.cursor() as cur:
        cur.execute(consulta, dono=con.username.upper(), somente_alertas=alertas)
        nomes = [d[0].lower() for d in cur.description]
        linhas = [dict(zip(nomes, r)) for r in cur]
        return {r["fk"]: r for r in linhas}


@pytest.fixture
def con():
    import oracledb
    with oracledb.connect(user=os.environ["ORA_USER"], password=os.environ["ORA_PASSWORD"],
                          dsn=os.environ["ORA_DSN"]) as c:
        yield c


def test_fk_schema_didatico(con):
    linhas = consultar(con)
    assert linhas
    assert all(r["diagnostico"] == "CANDIDATO_CONVENCIONAL" for r in linhas.values())
    assert not consultar(con, "S")


@pytest.mark.skipif(os.environ.get("ORA_TESTE_DDL") != "1", reason="DDL apenas no laboratório descartável")
def test_fk_composta_e_estados_de_indice(con):
    x = "TMP_K05_" + uuid4().hex[:8].upper()
    pai, filha, fk, ix = (x + s for s in ("P", "F", "K", "I"))
    tabelas = []
    with con.cursor() as cur:
        try:
            cur.execute(f"CREATE TABLE {pai} (a NUMBER, b NUMBER, PRIMARY KEY (a,b))")
            tabelas.append(pai)
            cur.execute(f"CREATE TABLE {filha} (a NUMBER, b NUMBER, c NUMBER, CONSTRAINT {fk} FOREIGN KEY (a,b) REFERENCES {pai}(a,b))")
            tabelas.append(filha)
            assert consultar(con)[fk]["diagnostico"] == "SEM_CANDIDATO_VISIVEL"
            cur.execute(f"CREATE INDEX {ix} ON {filha}(c,a,b)")
            assert consultar(con)[fk]["diagnostico"] == "SEM_CANDIDATO_VISIVEL"
            cur.execute(f"DROP INDEX {ix}")
            cur.execute(f"CREATE INDEX {ix} ON {filha}(b,a,c)")
            assert consultar(con)[fk]["diagnostico"] == "CANDIDATO_CONVENCIONAL"
            assert fk not in consultar(con, "S")
            cur.execute(f"ALTER INDEX {ix} INVISIBLE")
            r = consultar(con)[fk]
            assert r["diagnostico"] == "CANDIDATOS_EXIGEM_REVISAO" and r["invisiveis"] == 1
            cur.execute(f"ALTER INDEX {ix} VISIBLE")
            cur.execute(f"ALTER INDEX {ix} UNUSABLE")
            r = consultar(con)[fk]
            assert r["diagnostico"] == "CANDIDATOS_EXIGEM_REVISAO" and r["inutilizaveis"] == 1
            cur.execute(f"ALTER TABLE {filha} DISABLE CONSTRAINT {fk}")
            assert consultar(con)[fk]["diagnostico"] == "FK_DESABILITADA_REVISAR"
        finally:
            for tabela in reversed(tabelas):
                cur.execute(f"DROP TABLE {tabela} PURGE")


@pytest.mark.skipif(os.environ.get("ORA_TESTE_DDL") != "1", reason="DDL apenas no laboratório descartável")
def test_fk_indice_particionado(con):
    x = "TMP_K05_" + uuid4().hex[:8].upper()
    pai, filha, fk, ix = (x + s for s in ("P", "F", "K", "I"))
    tabelas = []
    with con.cursor() as cur:
        try:
            cur.execute(f"CREATE TABLE {pai} (id NUMBER PRIMARY KEY)")
            tabelas.append(pai)
            cur.execute(f"""CREATE TABLE {filha} (id NUMBER, CONSTRAINT {fk} FOREIGN KEY (id) REFERENCES {pai}(id))
                PARTITION BY RANGE(id) (PARTITION p1 VALUES LESS THAN (100), PARTITION p2 VALUES LESS THAN (MAXVALUE))""")
            tabelas.append(filha)
            cur.execute(f"CREATE INDEX {ix} ON {filha}(id) LOCAL")
            r = consultar(con)[fk]
            assert r["diagnostico"] == "CANDIDATOS_EXIGEM_REVISAO"
            assert r["particionados"] == 1
            cur.execute(f"ALTER INDEX {ix} MODIFY PARTITION p1 UNUSABLE")
            assert consultar(con)[fk]["inutilizaveis"] == 1
        finally:
            for tabela in reversed(tabelas):
                cur.execute(f"DROP TABLE {tabela} PURGE")
