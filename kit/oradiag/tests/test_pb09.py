"""PB09: bloqueio real em três conexões, sem dependência do Scheduler."""
import os
import re
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from uuid import uuid4

import pytest

pytestmark = pytest.mark.integracao
SCRIPT = Path(__file__).resolve().parents[3] / "playbooks" / "09-sessoes-e-bloqueios.sql"


def consulta(nome, tabela):
    texto = SCRIPT.read_text(encoding="utf-8")
    sql = texto.split("-- PB09_QUERY_" + nome + "\n", 1)[1].split(";", 1)[0]
    # Nome gerado pelo próprio teste, nunca entrada externa.
    assert re.fullmatch(r"TMP_PB09_[A-F0-9]{10}", tabela)
    return sql.replace("tmp_pb09_clientes", tabela)


def ler(cur, nome, tabela):
    cur.execute(consulta(nome, tabela))
    return cur.fetchall()


def sid(con):
    with con.cursor() as cur:
        cur.execute("SELECT SYS_CONTEXT('USERENV','SID') FROM dual")
        return int(cur.fetchone()[0])


@pytest.mark.skipif(os.environ.get("ORA_TESTE_DDL") != "1",
                    reason="DDL apenas em laboratório descartável autorizado")
def test_pb09_bloqueio_real():
    import oracledb

    args = dict(user=os.environ["ORA_USER"], password=os.environ["ORA_PASSWORD"],
                dsn=os.environ["ORA_DSN"])
    sufixo = uuid4().hex[:10].upper()
    tabela = "TMP_PB09_" + sufixo
    mod_a, mod_b = "PB09_A_" + sufixo, "PB09_B_" + sufixo
    with oracledb.connect(**args) as obs, oracledb.connect(**args) as a, \
            oracledb.connect(**args) as b:
        for con in (obs, a, b):
            con.call_timeout = 30000
            con.autocommit = False
        sa, sb = sid(a), sid(b)
        criado = False
        with obs.cursor() as c:
            try:
                c.execute(f"CREATE TABLE {tabela} (id_cliente NUMBER PRIMARY KEY, nome VARCHAR2(30), valor NUMBER)")
                criado = True
                c.execute(f"INSERT INTO {tabela} VALUES (1, 'FICTICIO', 0)")
                obs.commit()

                with a.cursor() as ca:
                    ca.callproc("dbms_application_info.set_module", [mod_a, "segura"])
                    ca.execute(f"UPDATE {tabela} SET valor=1 WHERE id_cliente=1")
                    assert ca.rowcount == 1

                # O observador não grava nem retém lock ao testar o WAIT.
                with pytest.raises(oracledb.DatabaseError) as exc:
                    c.execute(f"SELECT id_cliente FROM {tabela} WHERE id_cliente=1 FOR UPDATE WAIT 2")
                    c.fetchall()
                assert exc.value.args[0].code in (54, 30006)
                obs.rollback()

                with b.cursor() as cb:
                    cb.callproc("dbms_application_info.set_module", [mod_b, "espera"])

                def aguardar_linha():
                    # Apenas esta thread usa a conexão b durante a espera.
                    try:
                        with b.cursor() as cb:
                            cb.execute(f"UPDATE {tabela} SET valor=2 WHERE id_cliente=1")
                            return cb.rowcount
                    finally:
                        b.rollback()

                with ThreadPoolExecutor(max_workers=1) as pool:
                    futuro = pool.submit(aguardar_linha)
                    try:
                        prazo = time.monotonic() + 15
                        while time.monotonic() < prazo:
                            esperas = ler(c, "ESPERA", tabela)
                            if any(r[0] == sb and r[4] == sa
                                   and r[3] == "enq: TX - row lock contention" for r in esperas):
                                break
                            if futuro.done():
                                pytest.fail("UPDATE terminou antes de observar o bloqueio esperado")
                            time.sleep(0.1)
                        else:
                            pytest.fail("cadeia TX entre as sessões conhecidas não observada")

                        arvore = ler(c, "ARVORE", tabela)
                        assert any(r[1] == sa and r[0].strip() == mod_a for r in arvore)
                        assert any(r[1] == sb and r[0].strip() == mod_b for r in arvore)
                        objetos = ler(c, "OBJETO", tabela)
                        assert any(r[0] == sa and r[2] == tabela and r[3] == "row-X (SX)" for r in objetos)
                        linhas = ler(c, "LINHA", tabela)
                        assert (mod_b, tabela, 1, "FICTICIO") in linhas
                    finally:
                        # Libera o bloqueador antes de aguardar/juntar a thread,
                        # inclusive se uma asserção falhar.
                        a.rollback()
                    assert futuro.result(timeout=35) == 1

                c.execute(f"SELECT valor FROM {tabela} WHERE id_cliente=1")
                assert c.fetchone()[0] == 0  # ambas as transações revertidas
            finally:
                a.rollback()
                b.rollback()
                obs.rollback()
                if criado:
                    c.execute(f"DROP TABLE {tabela} PURGE")
