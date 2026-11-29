# DEPARTAMENTOS

Departamentos da empresa

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_DEPARTAMENTO | NUMBER(4) | não |  |  |
| 2 | NOME | VARCHAR2(60) | não |  |  |
| 3 | CIDADE | VARCHAR2(60) | sim |  |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_DEPARTAMENTOS | PK | ID_DEPARTAMENTO |  | ENABLED |
| UK_DEPARTAMENTOS_NOME | UNIQUE | NOME |  | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [FUNCIONARIOS](FUNCIONARIOS.md) | FK_FUNCIONARIOS_DEPTO | ID_DEPARTAMENTO |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| PK_DEPARTAMENTOS | sim | ID_DEPARTAMENTO | NORMAL | VALID |
| UK_DEPARTAMENTOS_NOME | sim | NOME | NORMAL | VALID |
