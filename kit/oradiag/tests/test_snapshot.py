from oradiag.snapshot import tipo_coluna, secoes_trigger


def test_tipo_byte_e_char():
    base = {"data_type": "VARCHAR2", "char_length": 15, "data_length": 60}
    assert tipo_coluna(dict(base, char_used="C")) == "VARCHAR2(15 CHAR)"
    assert tipo_coluna(dict(base, char_used="B", data_length=15)) == "VARCHAR2(15 BYTE)"


def test_tipo_nacional_nao_recebe_sufixo_byte():
    assert tipo_coluna({"data_type": "NVARCHAR2", "char_length": 15,
                        "data_length": 30, "char_used": "C"}) == "NVARCHAR2(15)"


def test_trigger_simples_pelo_tipo():
    assert secoes_trigger({"trigger_type": "BEFORE EACH ROW",
                           "base_object_type": "TABLE", "before_row": "NO"}) == ["before_row"]


def test_trigger_composto_pelas_secoes():
    assert secoes_trigger({"trigger_type": "COMPOUND", "base_object_type": "TABLE",
                           "before_statement": "YES", "after_row": "YES"}) == ["before_statement", "after_row"]


def test_trigger_schema_nao_e_secao_dml():
    assert secoes_trigger({"trigger_type": "BEFORE STATEMENT", "base_object_type": "SCHEMA"}) == []
