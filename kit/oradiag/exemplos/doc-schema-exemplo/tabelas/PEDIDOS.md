# PEDIDOS

Cabecalho do pedido de venda

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_PEDIDO | NUMBER(8) | não |  |  |
| 2 | ID_CLIENTE | NUMBER(6) | não |  |  |
| 3 | ID_VENDEDOR | NUMBER(6) | sim |  | Funcionario que fez a venda, nulo para pedido feito pelo site |
| 4 | DATA_PEDIDO | DATE | não |  |  |
| 5 | STATUS | VARCHAR2(12) | não | 'ABERTO' |  |
| 6 | OBSERVACAO | VARCHAR2(400) | sim |  |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_PEDIDOS | PK | ID_PEDIDO |  | ENABLED |
| FK_PEDIDOS_CLIENTE | FK | ID_CLIENTE | [CLIENTES](CLIENTES.md) | ENABLED |
| FK_PEDIDOS_VENDEDOR | FK | ID_VENDEDOR | [FUNCIONARIOS](FUNCIONARIOS.md) | ENABLED |
| CK_PEDIDOS_STATUS | CHECK | STATUS | status IN ('ABERTO', 'FATURADO', 'ENTREGUE', 'CANCELADO') | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [ITENS_PEDIDO](ITENS_PEDIDO.md) | FK_ITENS_PEDIDO_PEDIDO | ID_PEDIDO |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| IX_PEDIDOS_CLIENTE |  | ID_CLIENTE | NORMAL | VALID |
| IX_PEDIDOS_DATA |  | DATA_PEDIDO | NORMAL | VALID |
| IX_PEDIDOS_VENDEDOR |  | ID_VENDEDOR | NORMAL | VALID |
| PK_PEDIDOS | sim | ID_PEDIDO | NORMAL | VALID |
