# SQL*Loader — exemplo executável

Roteiro do tópico [Carga de arquivos](../03-carga-de-arquivos.md). O `sqlldr` roda na máquina que tem o cliente Oracle (ou dentro do container do laboratório) e lê o arquivo **local**, ao contrário da external table, que lê no servidor.

| Arquivo | Papel |
|---|---|
| [precos.csv](precos.csv) | Dados: cabeçalho, linha com separador entre aspas, preço inválido, data 31/02, linha de controle com código 0 |
| [precos.ctl](precos.ctl) | Control file: separador, aspas, `WHEN`, máscara de data, expressão SQL na coluna |
| [tabela.sql](tabela.sql) / [remover.sql](remover.sql) | Cria e remove a tabela de staging |

## Rodar no container do laboratório

```bash
docker cp 19-automacao-e-dados/sqlldr oracle-free:/tmp/sqlldr
docker exec -it -w /tmp/sqlldr oracle-free sqlplus estudo/'Estudo#2026'@FREEPDB1 @tabela.sql
docker exec -it -w /tmp/sqlldr oracle-free sqlldr userid=estudo/'Estudo#2026'@FREEPDB1 control=precos.ctl log=precos.log
docker exec -it -w /tmp/sqlldr oracle-free bash -c 'cat precos.bad; cat precos.dsc'
docker exec -it -w /tmp/sqlldr oracle-free sqlplus estudo/'Estudo#2026'@FREEPDB1 @remover.sql
```

Resultado observado (**Testado**, 21c XE e 26ai Free):

```
3 Rows successfully loaded.
2 Rows not loaded due to data errors.
1 Row not loaded because all WHEN clauses were failed.
```

- `precos.bad`: as linhas 3 (`abc` no preço, ORA-01722) e 4 (31/02, ORA-01839).
- `precos.dsc`: a linha de código 0.
- Código de saída do `sqlldr`: **2** (aviso: houve rejeição). 0 = tudo carregado, 1 = falha, 3 = erro fatal. Script de automação deve testar o código, não só o texto do log.
- Rodar duas vezes com `APPEND` **duplica** as linhas: o SQL*Loader não sabe o que já carregou. Idempotência fica por conta do processo (staging truncada antes, ou `MERGE` da staging para o destino).
- `direct=true` (carga direta) também aceitou a expressão SQL da coluna `preco` nas duas versões.
