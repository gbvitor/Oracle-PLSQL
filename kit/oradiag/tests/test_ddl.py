import pytest
from oradiag.ddl import extrair


class Lob:
    def read(self):
        return "\nCREATE TABLE T (X NUMBER)\n"


class Cursor:
    def __init__(self, v):
        self.v = v
        self.consultas = []

    def __enter__(self):
        return self

    def __exit__(self, *args):
        pass

    def execute(self, sql, **binds):
        self.consultas.append((sql, binds))

    def fetchone(self):
        return ("ESTUDO",) if len(self.consultas) == 1 and not self.consultas[0][1] else (self.v,)


class Con:
    def __init__(self, v):
        self.c = Cursor(v)

    def cursor(self):
        return self.c


def test_ddl_preserva_clob_e_binds():
    con = Con(Lob())
    assert extrair(con, "TABLE", "T") == "\nCREATE TABLE T (X NUMBER)\n"
    assert con.c.consultas[-1][1] == {"tipo": "TABLE", "nome": "T", "dono": "ESTUDO"}


def test_ddl_respeita_nome_exato():
    con = Con("ddl")
    assert extrair(con, "TABLE", "Nome Misto", "Meu Schema") == "ddl"
    assert con.c.consultas[-1][1]["nome"] == "Nome Misto"


@pytest.mark.parametrize("v", [None, "", "  "])
def test_ddl_ausente_falha(v):
    with pytest.raises(ValueError):
        extrair(Con(v), "TABLE", "T")


def test_ddl_tipo_nao_suportado():
    con = Con("ddl")
    with pytest.raises(ValueError):
        extrair(con, "USER", "T")
    assert not con.c.consultas
