import copy
import json
from types import SimpleNamespace

import pytest

from oradiag.cobertura import escolher, sql_dicionario, motivos_gate, VISOES_DBA
from oradiag.cli import main
from oradiag.janela import assinatura, avaliar_janela
from oradiag.diff import comparar, relatorio


class Cursor:
    def __init__(self, negadas=(), codigo=942):
        self.negadas = set(negadas)
        self.codigo = codigo
        self.consultas = []

    def execute(self, sql):
        self.consultas.append(sql)
        if sql.split()[3].removeprefix("SYS.") in self.negadas:
            raise RuntimeError(SimpleNamespace(code=self.codigo))


def test_auto_dba():
    c = Cursor()
    assert escolher(c, "auto") == ("DBA", [])
    assert len(c.consultas) == len(VISOES_DBA)


@pytest.mark.parametrize("codigo", [942, 1031, 41900])
def test_auto_nao_mistura_visoes(codigo):
    assert escolher(Cursor(["DBA_SOURCE"], codigo), "auto") == ("ALL", ["DBA_SOURCE"])


def test_dba_exige_acesso():
    with pytest.raises(ValueError, match="DBA_SOURCE"):
        escolher(Cursor(["DBA_SOURCE"], 1031), "dba")


def test_falha_nao_e_falta_de_privilegio():
    with pytest.raises(RuntimeError):
        escolher(Cursor(["DBA_SOURCE"], 3113), "auto")


def test_all_explicito_sem_sondagem():
    c = Cursor()
    assert escolher(c, "all") == ("ALL", [])
    assert not c.consultas


def test_sql_dicionario():
    assert sql_dicionario("SELECT * FROM all_source WHERE owner=:o", "DBA") == "SELECT * FROM SYS.DBA_SOURCE WHERE owner=:o"
    assert sql_dicionario("SELECT * FROM all_tab_privs WHERE table_schema=:o", "DBA") == "SELECT * FROM SYS.DBA_TAB_PRIVS WHERE owner=:o"
    assert sql_dicionario("SELECT * FROM all_tab_privs WHERE table_schema=:o", "ALL") == "SELECT * FROM SYS.ALL_TAB_PRIVS WHERE table_schema=:o"


def completo(snap):
    a = copy.deepcopy(snap)
    a["formato"] = 4
    a["dependencias"] = {}
    a["meta"]["cobertura"] = {"versao": 4, "dicionario": "DBA", "schema_existe": True, "pendencias": [],
                             "janela": avaliar_janela(assinatura([]), assinatura([])),
                             "grants_recebidos": "coletado"}
    return a


def test_gate_recusa_cobertura_desconhecida(snap):
    a = completo(snap)
    del a["meta"]["cobertura"]
    assert motivos_gate(a)
    assert "Cobertura não comprovada" in relatorio(a, a, comparar(a, a))


def test_gate_recusa_all_e_grants_nao_coletados(snap):
    a = completo(snap)
    a["meta"]["cobertura"].update(dicionario="ALL", grants_recebidos="nao_coletado")
    assert len(motivos_gate(a)) == 2


def test_gate_aceita_apenas_categorias_coletadas(snap):
    a = completo(snap)
    assert not motivos_gate(a)
    del a["codigo"]
    assert motivos_gate(a)


def test_cli_gate(snap, tmp_path):
    a = completo(snap)
    p, q = tmp_path / "a.json", tmp_path / "b.json"
    p.write_text(json.dumps(a))
    q.write_text(json.dumps(a))
    args = ["diff", str(p), str(q), "--falhar-se-diferente"]
    assert main(args) == 0
    a["meta"]["cobertura"]["dicionario"] = "ALL"
    q.write_text(json.dumps(a))
    assert main(args) == 2


def test_gate_recusa_fk_nao_resolvida(snap):
    a = completo(snap)
    a["meta"]["cobertura"]["pendencias"] = ["FK com referência não resolvida"]
    assert motivos_gate(a)


def test_gate_recusa_formato_2(snap):
    a = completo(snap)
    a["formato"] = 2
    assert motivos_gate(a)


def test_gate_recusa_janela_alterada(snap):
    a = completo(snap)
    a["meta"]["cobertura"]["janela"] = avaliar_janela(assinatura([]), assinatura([{"id": 1}]))
    assert motivos_gate(a)


def test_gate_recusa_snapshot_antigo_sem_janela(snap):
    a = completo(snap)
    del a["meta"]["cobertura"]["janela"]
    assert motivos_gate(a)
