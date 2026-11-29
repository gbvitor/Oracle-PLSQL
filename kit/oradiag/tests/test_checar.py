import json

import pytest

from oradiag.checar import checar, codigo_saida, relatorio
from oradiag.cli import main
from oradiag.janela import assinatura, avaliar_janela


@pytest.fixture
def atual(snap):
    snap["formato"] = 4
    snap["dependencias"] = {}
    a = assinatura([])
    snap["meta"]["cobertura"] = {
        "versao": 4, "dicionario": "DBA", "schema_existe": True,
        "grants_recebidos": "coletado", "pendencias": [],
        "janela": avaliar_janela(a, a),
    }
    return snap


def test_regras_objetivas(atual):
    atual["objetos"]["PACKAGE BODY PKG"] = "INVALID"
    atual["tabelas"]["CLIENTES"]["indices"]["PK_CLIENTES"]["status"] = "UNUSABLE"
    atual["triggers"]["TRG_PEDIDOS"]["status"] = "DISABLED"
    c = atual["tabelas"]["PEDIDOS"]["constraints"]["FK_PEDIDOS_CLIENTE"]
    c.update(status="DISABLED", validada=False)
    res = checar(atual)
    assert res["resumo"] == {"erro": 2, "aviso": 3, "info": 1}
    assert {a["regra"] for a in res["achados"]} == {
        "OBJ-001", "IDX-001", "TRG-001", "CON-001", "CON-002", "TAB-001"}
    assert codigo_saida(res, True) == 1


def test_avisos_nao_bloqueiam(atual):
    atual["triggers"]["TRG_PEDIDOS"]["status"] = "DISABLED"
    atual["tabelas"]["CLIENTES"]["indices"]["PK_CLIENTES"]["status"] = "N/A"
    res = checar(atual)
    assert res["resumo"] == {"erro": 0, "aviso": 1, "info": 1}
    assert codigo_saida(res, True) == 0


def test_cobertura_insuficiente_prevalece(atual):
    atual["meta"]["cobertura"]["dicionario"] = "ALL"
    atual["objetos"]["PACKAGE BODY PKG"] = "INVALID"
    res = checar(atual)
    assert codigo_saida(res, True) == 2
    assert codigo_saida(res, False) == 0
    assert "Cobertura insuficiente" in relatorio(res)
    assert res["resumo"]["erro"] == 1


def test_categoria_ausente_nao_e_aprovacao(atual):
    del atual["objetos"]
    assert codigo_saida(checar(atual), True) == 2


def test_formato_antigo_recusado(snap):
    with pytest.raises(ValueError, match="formato atual"):
        checar(snap)


def test_metadados_malformados(atual):
    atual["tabelas"]["CLIENTES"]["constraints"]["PK_CLIENTES"]["validada"] = "SIM"
    with pytest.raises(ValueError, match="validada"):
        checar(atual)


def test_cli_json(atual, tmp_path):
    p = tmp_path / "snapshot.json"
    q = tmp_path / "resultado.json"
    p.write_text(json.dumps(atual), encoding="utf-8")
    assert main(["checar", str(p), "--json", "-o", str(q), "--falhar-se-erros"]) == 0
    assert json.loads(q.read_text(encoding="utf-8"))["schema"] == "VENDAS"


def test_cli_invalido(tmp_path):
    p = tmp_path / "snapshot.json"
    p.write_text("[]", encoding="utf-8")
    assert main(["checar", str(p)]) == 2
