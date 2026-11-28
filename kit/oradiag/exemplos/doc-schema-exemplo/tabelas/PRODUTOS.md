# PRODUTOS

Catalogo de produtos com preco de tabela atual

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_PRODUTO | NUMBER(6) | não |  |  |
| 2 | NOME | VARCHAR2(100) | não |  |  |
| 3 | ID_CATEGORIA | NUMBER(4) | não |  |  |
| 4 | UNIDADE | VARCHAR2(5) | não |  |  |
| 5 | PRECO_UNITARIO | NUMBER(10,2) | não |  |  |
| 6 | ATIVO | CHAR(1) | não | 'S' |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_PRODUTOS | PK | ID_PRODUTO |  | ENABLED |
| FK_PRODUTOS_CATEGORIA | FK | ID_CATEGORIA | [CATEGORIAS](CATEGORIAS.md) | ENABLED |
| CK_PRODUTOS_ATIVO | CHECK | ATIVO | ativo IN ('S', 'N') | ENABLED |
| CK_PRODUTOS_PRECO | CHECK | PRECO_UNITARIO | preco_unitario >= 0 | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [ITENS_PEDIDO](ITENS_PEDIDO.md) | FK_ITENS_PEDIDO_PRODUTO | ID_PRODUTO |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| IX_PRODUTOS_CATEGORIA |  | ID_CATEGORIA | NORMAL | VALID |
| PK_PRODUTOS | sim | ID_PRODUTO | NORMAL | VALID |
