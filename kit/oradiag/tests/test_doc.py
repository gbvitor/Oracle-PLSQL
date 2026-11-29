from oradiag.doc import gerar, mermaid_er, referencias


def test_referencias_invertem_fk(snap):
    assert referencias(snap)["CLIENTES"] == [("PEDIDOS", "FK_PEDIDOS_CLIENTE", ["ID_CLIENTE"])]


def test_mermaid_marca_pk_fk_e_cardinalidade_opcional(snap):
    er = mermaid_er(snap)
    assert er.startswith("erDiagram")
    assert "NUMBER id_cliente PK" in er
    assert "NUMBER id_cliente FK" in er
    # ID_CLIENTE em PEDIDOS aceita nulo: pedido pode existir sem cliente
    assert 'CLIENTES |o--o{ PEDIDOS : "fk_pedidos_cliente"' in er


def test_gerar_cria_paginas(snap, tmp_path):
    gerar(snap, tmp_path)
    clientes = (tmp_path / "tabelas" / "CLIENTES.md").read_text(encoding="utf-8")
    assert "## Referenciada por" in clientes and "[PEDIDOS](PEDIDOS.md)" in clientes
    pedidos = (tmp_path / "tabelas" / "PEDIDOS.md").read_text(encoding="utf-8")
    assert "[CLIENTES](CLIENTES.md)" in pedidos and "TRG_PEDIDOS" in pedidos
    assert "[CLIENTES](tabelas/CLIENTES.md)" in (tmp_path / "README.md").read_text(encoding="utf-8")
