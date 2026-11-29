from oradiag.snapshot import tipo_coluna


def test_tipo_byte_e_char():
    base = {"data_type": "VARCHAR2", "char_length": 15, "data_length": 60}
    assert tipo_coluna(dict(base, char_used="C")) == "VARCHAR2(15 CHAR)"
    assert tipo_coluna(dict(base, char_used="B", data_length=15)) == "VARCHAR2(15 BYTE)"


def test_tipo_nacional_nao_recebe_sufixo_byte():
    assert tipo_coluna({"data_type": "NVARCHAR2", "char_length": 15,
                        "data_length": 30, "char_used": "C"}) == "NVARCHAR2(15)"
