# CLIENTES

Clientes pessoa fisica (F) e juridica (J)

## Colunas

| # | Coluna | Tipo | Nulo | Default | Comentário |
|---|---|---|---|---|---|
| 1 | ID_CLIENTE | NUMBER(6) | não |  |  |
| 2 | NOME | VARCHAR2(100) | não |  |  |
| 3 | TIPO_PESSOA | CHAR(1) | não |  |  |
| 4 | DOCUMENTO | VARCHAR2(14) | não |  | CPF (11 digitos) ou CNPJ (14 digitos), so numeros, valores ficticios |
| 5 | EMAIL | VARCHAR2(120) | sim |  |  |
| 6 | CIDADE | VARCHAR2(60) | não |  |  |
| 7 | UF | CHAR(2) | não |  |  |
| 8 | DATA_CADASTRO | DATE | não | SYSDATE |  |
| 9 | LIMITE_CREDITO | NUMBER(12,2) | sim |  | Limite de credito, nulo significa nao analisado |
| 10 | ATIVO | CHAR(1) | não | 'S' |  |

## Constraints

| Nome | Tipo | Colunas | Referência / condição | Estado |
|---|---|---|---|---|
| PK_CLIENTES | PK | ID_CLIENTE |  | ENABLED |
| UK_CLIENTES_DOCUMENTO | UNIQUE | DOCUMENTO |  | ENABLED |
| CK_CLIENTES_ATIVO | CHECK | ATIVO | ativo IN ('S', 'N') | ENABLED |
| CK_CLIENTES_TIPO | CHECK | TIPO_PESSOA | tipo_pessoa IN ('F', 'J') | ENABLED |

## Referenciada por

| Tabela | FK | Colunas |
|---|---|---|
| [PEDIDOS](PEDIDOS.md) | FK_PEDIDOS_CLIENTE | ID_CLIENTE |

## Índices

| Nome | Único | Colunas | Tipo | Estado |
|---|---|---|---|---|
| PK_CLIENTES | sim | ID_CLIENTE | NORMAL | VALID |
| UK_CLIENTES_DOCUMENTO | sim | DOCUMENTO | NORMAL | VALID |
