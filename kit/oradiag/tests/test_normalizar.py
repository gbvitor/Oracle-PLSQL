from oradiag.normalizar import fonte, linhas, sha256, valor


def test_linhas_tira_espacos_e_vazias_das_pontas():
    assert linhas("\n\nPACKAGE p IS   \r\nEND;  \n\n") == ["PACKAGE p IS", "END;"]


def test_fonte_remove_schema_da_primeira_linha():
    assert fonte('PACKAGE BODY "VENDAS"."PKG" IS\nEND;')[0] == 'PACKAGE BODY "PKG" IS'
    assert fonte("procedure vendas.limpar is\nbegin null; end;")[0] == "procedure limpar is"
    assert fonte("PACKAGE pkg IS")[0] == "PACKAGE pkg IS"


def test_hash_ignora_diferenca_de_fim_de_linha():
    assert sha256(fonte("PACKAGE p IS\r\nEND;\r\n")) == sha256(fonte("PACKAGE p IS\nEND;"))


def test_valor_normaliza_default():
    assert valor("SYSDATE \n") == "SYSDATE"
    assert valor("  ") is None
    assert valor(None) is None
