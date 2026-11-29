# Schema LAB_KIT

Gerado por oradiag 0.1.0 a partir de snapshot de 2026-11-28T22:05:47+00:00 (Oracle Database 21c Express Edition Release 21.0.0.0.0 - Production Version 21.3.0.0.0).

- [Diagrama de relacionamentos](er.md)

## Tabelas

| Tabela | Colunas | Linhas (estatística) | Comentário |
|---|---|---|---|
| [CATEGORIAS](tabelas/CATEGORIAS.md) | 3 |  | Arvore de categorias de produto, id_categoria_pai nulo indica raiz |
| [CLIENTES](tabelas/CLIENTES.md) | 10 |  | Clientes pessoa fisica (F) e juridica (J) |
| [DEPARTAMENTOS](tabelas/DEPARTAMENTOS.md) | 3 |  | Departamentos da empresa |
| [FUNCIONARIOS](tabelas/FUNCIONARIOS.md) | 9 |  | Funcionarios, id_gerente aponta para o superior imediato |
| [ITENS_PEDIDO](tabelas/ITENS_PEDIDO.md) | 6 |  | Itens do pedido, preco_unitario e o praticado na venda, nao o de tabela |
| [PEDIDOS](tabelas/PEDIDOS.md) | 6 |  | Cabecalho do pedido de venda |
| [PRODUTOS](tabelas/PRODUTOS.md) | 6 |  | Catalogo de produtos com preco de tabela atual |

## Código PL/SQL

- `PACKAGE BODY PKG_VENDAS`
- `PACKAGE PKG_VENDAS`
