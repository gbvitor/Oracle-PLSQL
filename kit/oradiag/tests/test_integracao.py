"""Integração: precisa de ORA_DSN, ORA_USER e ORA_PASSWORD apontando para um schema
com o schema de exemplo do repositório (00-ambiente) instalado."""
import os

import pytest

from oradiag.diff import comparar, ha_diferenca

pytestmark = pytest.mark.integracao


def test_snapshot_do_schema_de_exemplo_e_deterministico():
    import oracledb

    from oradiag.snapshot import capturar

    with oracledb.connect(user=os.environ["ORA_USER"], password=os.environ["ORA_PASSWORD"],
                          dsn=os.environ["ORA_DSN"]) as con:
        a = capturar(con, con.username, com_fonte=True)
        b = capturar(con, con.username, com_fonte=True)
    assert {"CLIENTES", "PEDIDOS", "ITENS_PEDIDO"} <= set(a["tabelas"])
    itens = a["tabelas"]["ITENS_PEDIDO"]
    assert itens["constraints"]["FK_ITENS_PEDIDO_PEDIDO"]["on_delete"] == "CASCADE"
    assert itens["constraints"]["PK_ITENS_PEDIDO"]["colunas"] == ["ID_PEDIDO", "NR_ITEM"]
    assert not any(k.startswith("(gerado) C") and "IS NOT NULL" in k
                   for k in a["tabelas"]["CLIENTES"]["constraints"])
    assert not ha_diferenca(comparar(a, b))



def test_dicionarios_all_e_dba_no_schema_didatico():
    import oracledb
    from oradiag.snapshot import capturar
    from oradiag.cobertura import motivos_gate

    with oracledb.connect(user=os.environ["ORA_USER"], password=os.environ["ORA_PASSWORD"],
                          dsn=os.environ["ORA_DSN"]) as con:
        a = capturar(con, con.username, dicionario="all")
        b = capturar(con, con.username, dicionario="dba")
        assert a["meta"]["cobertura"]["dicionario"] == "ALL"
        assert b["meta"]["cobertura"]["dicionario"] == "DBA"
        assert {"CLIENTES", "PEDIDOS"} <= set(a["tabelas"]) & set(b["tabelas"])
        assert motivos_gate(a)
        assert not motivos_gate(b)
        with pytest.raises(ValueError, match="schema inexistente"):
            capturar(con, "ORADIAG_SCHEMA_NAO_EXISTE_9084", dicionario="dba")
