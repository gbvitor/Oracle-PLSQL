# FUNCIONARIOS

Funcionarios, id_gerente aponta para o superior imediato

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_FUNCIONARIO | NUMBER(6) | não |  |  |
| 2 | NOME | VARCHAR2(100) | não |  |  |
| 3 | EMAIL | VARCHAR2(120) | não |  |  |
| 4 | CARGO | VARCHAR2(40) | não |  |  |
| 5 | SALARIO | NUMBER(10,2) | não |  |  |
| 6 | PCT_COMISSAO | NUMBER(5,2) | sim |  | Percentual de comissao sobre vendas (5 = 5%), nulo para quem nao vende |
| 7 | DATA_ADMISSAO | DATE | não |  |  |
| 8 | ID_GERENTE | NUMBER(6) | sim |  | Superior imediato, nulo apenas para a diretoria geral |
| 9 | ID_DEPARTAMENTO | NUMBER(4) | sim |  |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_FUNCIONARIOS | PK | ID_FUNCIONARIO |  | ENABLED |
| UK_FUNCIONARIOS_EMAIL | UNIQUE | EMAIL |  | ENABLED |
| FK_FUNCIONARIOS_DEPTO | FK | ID_DEPARTAMENTO | [DEPARTAMENTOS](DEPARTAMENTOS.md) | ENABLED |
| FK_FUNCIONARIOS_GERENTE | FK | ID_GERENTE | [FUNCIONARIOS](FUNCIONARIOS.md) | ENABLED |
| CK_FUNCIONARIOS_COMISSAO | CHECK | PCT_COMISSAO | pct_comissao BETWEEN 0 AND 50 | ENABLED |
| CK_FUNCIONARIOS_SALARIO | CHECK | SALARIO | salario > 0 | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [FUNCIONARIOS](FUNCIONARIOS.md) | FK_FUNCIONARIOS_GERENTE | ID_GERENTE |
| [PEDIDOS](PEDIDOS.md) | FK_PEDIDOS_VENDEDOR | ID_VENDEDOR |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| IX_FUNCIONARIOS_DEPTO |  | ID_DEPARTAMENTO | NORMAL | VALID |
| IX_FUNCIONARIOS_GERENTE |  | ID_GERENTE | NORMAL | VALID |
| PK_FUNCIONARIOS | sim | ID_FUNCIONARIO | NORMAL | VALID |
| UK_FUNCIONARIOS_EMAIL | sim | EMAIL | NORMAL | VALID |
