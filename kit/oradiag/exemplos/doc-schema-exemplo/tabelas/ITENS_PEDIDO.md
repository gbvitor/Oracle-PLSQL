# ITENS_PEDIDO

Itens do pedido, preco_unitario e o praticado na venda, nao o de tabela

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_PEDIDO | NUMBER(8) | não |  |  |
| 2 | NR_ITEM | NUMBER(3) | não |  |  |
| 3 | ID_PRODUTO | NUMBER(6) | não |  |  |
| 4 | QUANTIDADE | NUMBER(10,3) | não |  |  |
| 5 | PRECO_UNITARIO | NUMBER(10,2) | não |  |  |
| 6 | PCT_DESCONTO | NUMBER(5,2) | não | 0 | Desconto do item em percentual (10 = 10%) |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_ITENS_PEDIDO | PK | ID_PEDIDO, NR_ITEM |  | ENABLED |
| FK_ITENS_PEDIDO_PEDIDO | FK | ID_PEDIDO | [PEDIDOS](PEDIDOS.md) ON DELETE CASCADE | ENABLED |
| FK_ITENS_PEDIDO_PRODUTO | FK | ID_PRODUTO | [PRODUTOS](PRODUTOS.md) | ENABLED |
| CK_ITENS_PEDIDO_DESCONTO | CHECK | PCT_DESCONTO | pct_desconto BETWEEN 0 AND 100 | ENABLED |
| CK_ITENS_PEDIDO_QTD | CHECK | QUANTIDADE | quantidade > 0 | ENABLED |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| IX_ITENS_PEDIDO_PRODUTO |  | ID_PRODUTO | NORMAL | VALID |
| PK_ITENS_PEDIDO | sim | ID_PEDIDO, NR_ITEM | NORMAL | VALID |
