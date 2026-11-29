from oradiag.normalizar import fonte, linhas, sha256, valor


def test_linhas_preserva_texto():
    texto = "\n\nPACKAGE p IS   \r\nEND;  \n\n"
    assert "\n".join(linhas(texto)) == texto


def test_fonte_remove_schema_da_primeira_linha():
    assert fonte('PACKAGE BODY "VENDAS"."PKG" IS\nEND;')[0] == 'PACKAGE BODY "PKG" IS'
    assert fonte("procedure vendas.limpar is\nbegin null; end;")[0] == "procedure limpar is"
    assert fonte("PACKAGE pkg IS")[0] == "PACKAGE pkg IS"


def test_hash_preserva_diferenca_de_fim_de_linha():
    assert sha256(fonte("PACKAGE p IS\r\nEND;\r\n")) != sha256(fonte("PACKAGE p IS\nEND;"))


def test_valor_normaliza_default():
    assert valor("SYSDATE \n") == "SYSDATE"
    assert valor("  ") is None
    assert valor(None) is None


def test_valor_preserva_literais_e_identificadores():
    for a, b in [
        ("'A  B'", "'A B'"),
        ("q'[A  B]'", "q'[A B]'"),
        ('"A  B"', '"A B"'),
        ("'A\n B'", "'A B'"),
    ]:
        assert valor(a) != valor(b)


def test_valor_preserva_comentario_de_linha():
    assert valor("1 -- comentario\n + 2") != valor("1 -- comentario + 2")


def test_hash_preserva_espacos_em_literal_multilinha():
    a = "PROCEDURE p IS\nBEGIN\n x := q'[A  \nB]';\nEND;"
    b = a.replace("A  \n", "A\n")
    assert sha256(fonte(a)) != sha256(fonte(b))
