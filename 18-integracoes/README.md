# 18 — Integrações: linguagens, APIs e serviços

Como outros programas conversam com o Oracle e como o Oracle conversa com outros sistemas: drivers de Python, Java, Node.js/TypeScript, C#, PowerShell e Shell; JSON e XML como contrato; HTTP de dentro do banco; ORDS; padrões assíncronos (outbox, fila, idempotência); e o critério para decidir onde a lógica deve ficar.

Para quem desenvolve aplicação, integração, ETL ou customização de ERP sobre Oracle. Os exemplos de cada linguagem foram **executados** contra Oracle 21c XE e 26ai Free, e o texto cita os resultados medidos (round-trips, comportamento de lote com erro, tipos) — o que não pôde ser executado está marcado.

Pré-requisitos: [schema de exemplo](../00-ambiente/README.md), [REF CURSOR](../09-plsql-avancado/10-ref-cursor.md), [transações](../06-dml-e-transacoes/06-transacoes.md). Como a conexão chega ao banco (listener, Easy Connect, TNS, wallet, pool): [17 — Conectividade](../17-conectividade/README.md).

Rode [00-preparar.sql](00-preparar.sql) antes dos exemplos de linguagem: ele cria a package `int_api_pedidos` e a tabela `int_eventos` que todos usam. [99-limpar.sql](99-limpar.sql) remove.

| # | Tópico | Explicação | Código | Validação |
|---|---|---|---|---|
| 01 | Princípios: round-trip, bind, lote, fetch, transação, tipos, erros, REF CURSOR, checklist | [md](01-principios.md) | — | Medições dos [tópicos 02](02-python.md)–04 |
| 02 | Python com python-oracledb: pool, executemany, callproc, LOB, DataFrame | [md](02-python.md) | [python/](python/) | 13 testes pytest, 21c e 26ai |
| 03 | Java com JDBC e UCP; cuidados em scripts BeanShell/Java de ERP | [md](03-java-jdbc.md) | [java/](java/) | 8 verificações, 21c e 26ai |
| 04 | Node.js e TypeScript com node-oracledb | [md](04-node-typescript.md) | [node/](node/) | 8 verificações + `tsc`, 21c e 26ai |
| 05 | C# (ODP.NET), PowerShell e Shell (SQL*Plus/SQLcl) | [md](05-csharp-powershell-shell.md) | [csharp/](csharp/) · [powershell/](powershell/) · [shell/](shell/) | Shell testado; C# e PowerShell não executados |
| 06 | JSON e XML na fronteira: contrato de saída, validação de entrada, XMLTABLE | [md](06-json-e-xml-na-fronteira.md) | [sql](06-json-e-xml-na-fronteira.sql) | 21c e 26ai |
| 07 | HTTP de dentro do banco: ACL, UTL_HTTP, wallet, timeout, riscos | [md](07-http-de-dentro-do-banco.md) | [sql](07-http-de-dentro-do-banco.sql) | 21c e 26ai (manual, com servidor de eco) |
| 08 | ORDS: AutoREST, módulos e handlers, REST-Enabled SQL, OAuth2 | [md](08-ords.md) | — | Não executado (sem ORDS no laboratório) |
| 09 | Padrões: síncrono × assíncrono, outbox, inbox e webhooks, AQ/TxEventQ, CDC, reprocessamento | [md](09-padroes-de-integracao.md) | [sql](09-outbox-e-fila.sql) | 21c e 26ai |
| 10 | Onde colocar a lógica: PL/SQL ou aplicação | [md](10-quando-nao-usar-plsql.md) | — | — |

Ordem sugerida: 01, depois a linguagem que você usa (02–05), 06, 09, 07, 08 e 10.

## Variáveis de ambiente dos exemplos

Todos os programas leem a conexão do ambiente — nunca senha no código:

```bash
export ORA_USER=estudo
export ORA_PASSWORD='Estudo#2026'
export ORA_DSN=localhost:1521/FREEPDB1
```

Continua em [19 — Automação e dados](../19-automacao-e-dados/README.md).
