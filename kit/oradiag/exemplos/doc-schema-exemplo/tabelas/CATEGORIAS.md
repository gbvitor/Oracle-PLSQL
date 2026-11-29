# CATEGORIAS

Arvore de categorias de produto, id_categoria_pai nulo indica raiz

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_CATEGORIA | NUMBER(4) | não |  |  |
| 2 | NOME | VARCHAR2(60) | não |  |  |
| 3 | ID_CATEGORIA_PAI | NUMBER(4) | sim |  |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_CATEGORIAS | PK | ID_CATEGORIA |  | ENABLED |
| FK_CATEGORIAS_PAI | FK | ID_CATEGORIA_PAI | [CATEGORIAS](CATEGORIAS.md) | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [CATEGORIAS](CATEGORIAS.md) | FK_CATEGORIAS_PAI | ID_CATEGORIA_PAI |
| [PRODUTOS](PRODUTOS.md) | FK_PRODUTOS_CATEGORIA | ID_CATEGORIA |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| IX_CATEGORIAS_PAI |  | ID_CATEGORIA_PAI | NORMAL | VALID |
| PK_CATEGORIAS | sim | ID_CATEGORIA | NORMAL | VALID |
