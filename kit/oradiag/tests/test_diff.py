import copy

import pytest

from oradiag.diff import comparar, ha_diferenca, relatorio


def test_snapshot_igual_nao_tem_diferenca(snap):
    outro = dict(snap, meta=dict(snap["meta"], capturado_em="2027-01-01"))
    res = comparar(snap, outro)
    assert not ha_diferenca(res)
    assert "Nenhuma diferença nos metadados coletados." in relatorio(snap, outro, res)


def test_estatisticas_sao_ignoradas(snap):
    outro = copy.deepcopy(snap)
    outro["estatisticas"]["CLIENTES"]["linhas"] = 999
    assert not ha_diferenca(comparar(snap, outro))


def test_coluna_nova_tipo_alterado_indice_removido(snap):
    b = copy.deepcopy(snap)
    b["tabelas"]["CLIENTES"]["colunas"]["TELEFONE"] = dict(
        b["tabelas"]["CLIENTES"]["colunas"]["NOME"], posicao=3, tipo="VARCHAR2(20)", nulo=True)
    b["tabelas"]["CLIENTES"]["colunas"]["NOME"]["tipo"] = "VARCHAR2(150)"
    del b["tabelas"]["CLIENTES"]["indices"]["PK_CLIENTES"]
    res = comparar(snap, b)
    det = res["tabelas"].diferentes["CLIENTES"]
    assert det["colunas"].so_b == ["TELEFONE"]
    assert det["colunas"].diferentes["NOME"] == {"tipo": ("VARCHAR2(100)", "VARCHAR2(150)")}
    assert det["indices"].so_a == ["PK_CLIENTES"]
    md = relatorio(snap, b, res)
    assert "| Coluna `TELEFONE` | — | existe |" in md
    assert "| `NOME`.tipo | VARCHAR2(100) | VARCHAR2(150) |" in md


def test_codigo_alterado_gera_diff_unificado(snap):
    b = copy.deepcopy(snap)
    b["codigo"]["PACKAGE BODY PKG"] = {"hash": "y", "linhas": 3,
                                       "fonte": ["PACKAGE BODY pkg IS", "-- novo", "END;"]}
    md = relatorio(snap, b, comparar(snap, b))
    assert "```diff" in md and "+-- novo" in md


def test_codigo_sem_fonte_avisa(snap):
    b = copy.deepcopy(snap)
    for s in (snap, b):
        s["codigo"]["PACKAGE BODY PKG"].pop("fonte")
    b["codigo"]["PACKAGE BODY PKG"]["hash"] = "y"
    assert "--com-fonte" in relatorio(snap, b, comparar(snap, b))


def test_tabela_so_em_um_lado_e_grants(snap):
    b = copy.deepcopy(snap)
    del b["tabelas"]["PEDIDOS"]
    b["grants_concedidos"] = []
    res = comparar(snap, b)
    assert res["tabelas"].so_a == ["PEDIDOS"]
    assert res["grants_concedidos"].so_a == ["SELECT ON CLIENTES TO RELATORIO"]


def test_formatos_incompativeis(snap):
    b = copy.deepcopy(snap)
    b["formato"] = 2
    with pytest.raises(ValueError, match="formatos de snapshot incompatíveis"):
        comparar(snap, b)


def test_aviso_snapshot_legado(snap):
    assert "snapshots legados" in relatorio(snap, snap, comparar(snap, snap))
