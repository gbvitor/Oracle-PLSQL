import copy
import os
import sys
from pathlib import Path

import pytest

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))


def pytest_configure(config):
    config.addinivalue_line("markers", "integracao: precisa de banco (ORA_DSN, ORA_USER, ORA_PASSWORD)")


def pytest_collection_modifyitems(config, items):
    if os.environ.get("ORA_DSN"):
        return
    pular = pytest.mark.skip(reason="sem ORA_DSN: teste de integração não executado")
    for item in items:
        if "integracao" in item.keywords:
            item.add_marker(pular)


SNAP = {
    "formato": 1, "schema": "VENDAS",
    "meta": {"capturado_em": "2026-01-01T00:00:00+00:00", "banco": "teste", "servico": "s",
             "ferramenta": "oradiag", "com_fonte": True, "avisos": []},
    "estatisticas": {"CLIENTES": {"linhas": 10, "analisada": None}},
    "tabelas": {
        "CLIENTES": {
            "comentario": "Clientes", "temporaria": False, "particionada": False, "iot": None,
            "colunas": {
                "ID_CLIENTE": {"posicao": 1, "tipo": "NUMBER(6)", "nulo": False, "default": None,
                               "virtual": False, "identity": False, "comentario": None},
                "NOME": {"posicao": 2, "tipo": "VARCHAR2(100)", "nulo": False, "default": None,
                         "virtual": False, "identity": False, "comentario": "Razão social"},
            },
            "constraints": {"PK_CLIENTES": {"tipo": "P", "colunas": ["ID_CLIENTE"], "condicao": None,
                                            "referencia": None, "on_delete": None, "status": "ENABLED",
                                            "validada": True, "deferrable": False}},
            "indices": {"PK_CLIENTES": {"tipo": "NORMAL", "unico": True, "colunas": ["ID_CLIENTE"],
                                        "status": "VALID", "particionado": False}},
        },
        "PEDIDOS": {
            "comentario": None, "temporaria": False, "particionada": False, "iot": None,
            "colunas": {
                "ID_PEDIDO": {"posicao": 1, "tipo": "NUMBER(8)", "nulo": False, "default": None,
                              "virtual": False, "identity": False, "comentario": None},
                "ID_CLIENTE": {"posicao": 2, "tipo": "NUMBER(6)", "nulo": True, "default": None,
                               "virtual": False, "identity": False, "comentario": None},
            },
            "constraints": {"FK_PEDIDOS_CLIENTE": {"tipo": "R", "colunas": ["ID_CLIENTE"], "condicao": None,
                                                   "referencia": "CLIENTES", "on_delete": "NO ACTION",
                                                   "status": "ENABLED", "validada": True, "deferrable": False}},
            "indices": {},
        },
    },
    "views": {},
    "codigo": {"PACKAGE BODY PKG": {"hash": "x", "linhas": 2, "fonte": ["PACKAGE BODY pkg IS", "END;"]}},
    "triggers": {"TRG_PEDIDOS": {"tabela": "PEDIDOS", "momento": "BEFORE EACH ROW", "evento": "INSERT",
                                 "objeto_base": "TABLE", "status": "ENABLED", "when": None}},
    "sequencias": {}, "sinonimos": {},
    "objetos": {"TABLE CLIENTES": "VALID", "TABLE PEDIDOS": "VALID", "PACKAGE BODY PKG": "VALID"},
    "grants_concedidos": ["SELECT ON CLIENTES TO RELATORIO"], "grants_recebidos": [],
}


@pytest.fixture
def snap():
    return copy.deepcopy(SNAP)
