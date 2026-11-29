# Princípios de integração com o Oracle (valem para qualquer linguagem)

Python, Java, Node.js, C# e Shell mudam a sintaxe; os problemas são os mesmos. Este tópico reúne as regras que decidem se uma integração é rápida, correta e segura. Os tópicos seguintes mostram cada regra no driver de cada linguagem, com código executado contra o laboratório.

Os exemplos chamam a package `int_api_pedidos`, criada por [00-preparar.sql](00-preparar.sql) sobre o [schema de exemplo](../00-ambiente/modelo-de-dados.md). Como a aplicação chega até o banco (listener, Easy Connect, TNS, wallet, pool, DRCP) está em [17 — Conectividade](../17-conectividade/README.md).

## 1. Round-trip é a unidade de custo

Cada ida e volta entre cliente e servidor custa latência de rede: fração de milissegundo na mesma máquina, vários milissegundos entre data centers. Mil comandos de 0,1 ms no banco com 2 ms de rede levam 2,1 s, quase tudo esperando a rede. Reduzir round-trips costuma valer mais que otimizar o SQL.

**Testado** (21c XE e 26ai Free, contando `SQL*Net roundtrips to/from client` em `V$MYSTAT` antes e depois):

| Operação | Python | Java | Node.js |
|---|---|---|---|
| 500 `INSERT` um a um | 500 round-trips | — | — |
| 500 `INSERT` em lote (`executemany` / `executeBatch` / `executeMany`) | 1 | 1 | 1 (0 a 1 no 26ai) |
| Ler 5.000 linhas com 10 linhas por round-trip | 501 | 501 (`setFetchSize(10)`, o padrão do JDBC) | 501 |
| Ler 5.000 linhas com 1.000 linhas por round-trip | 6 | 6 | 6 |

As regras que saem daí:

- **Escrever em lote.** N linhas numa chamada com array de binds, nunca um laço de `execute`.
- **Ler em blocos grandes.** Ajuste o tamanho do fetch (`arraysize`/`prefetchrows`, `setFetchSize`, `fetchArraySize`) ao volume esperado. O padrão do JDBC (10) é pequeno para relatório e exportação.
- **Juntar lógica em uma chamada** quando ela é naturalmente transacional: uma procedure que valida, grava e devolve faz em 1 round-trip o que a aplicação faria em 5. É o argumento mais forte a favor de PL/SQL ([tópico 10](10-quando-nao-usar-plsql.md)).
- **Evitar N+1**: um `SELECT` por linha de outro `SELECT`. Um join ou um `IN` com array resolve no servidor.

## 2. Bind variables sempre

O valor vai separado do texto do SQL (`WHERE status = :status`, `?` no JDBC). Três ganhos:

1. **Segurança**: o valor nunca é interpretado como SQL; injeção fica impossível por construção ([SQL dinâmico e injeção](../09-plsql-avancado/09-sql-dinamico.md)).
2. **Desempenho**: o texto é sempre o mesmo, então o cursor é reaproveitado (soft parse) em vez de compilado a cada valor (hard parse) — [bind variables na seção 11](../11-performance/07-bind-variables.md).
3. **Tipo correto**: data vai como data, número como número, sem conversão implícita dependente de NLS.

O que **não** aceita bind: nome de tabela, coluna, `ORDER BY` dinâmico. Para esses, valide contra uma lista fechada ou `DBMS_ASSERT` antes de concatenar — os exemplos fazem isso (`tabela.isidentifier()` em Python; regex no Shell).

## 3. Quem controla a transação é quem sabe onde ela termina

| Driver | Autocommit padrão |
|---|---|
| JDBC | **Ligado** — cada comando é uma transação |
| ODP.NET | Ligado quando não há `OracleTransaction` aberta |
| python-oracledb | Desligado (**Testado**) |
| node-oracledb | Desligado (`oracledb.autoCommit = false`, **Testado**) |
| SQL*Plus / SQLcl | Desligado; `EXIT` faz commit por padrão (`EXITCOMMIT ON`) |

Com autocommit ligado, um pedido com cabeçalho e três itens pode ficar gravado pela metade se o terceiro item falhar. Regras:

- **Desligue o autocommit** em JDBC sempre que a operação tiver mais de um comando, e faça `commit`/`rollback` explícitos.
- **A procedure de API não faz `COMMIT`** quando pode ser chamada no meio de uma transação maior (é o caso de `registrar_evento`). Quem chama decide. Exceção consciente: rotinas que são, elas mesmas, a unidade de trabalho inteira (um job noturno).
- **Lote com erro deixa sobra.** **Testado** no JDBC: num `executeBatch` de 4 linhas com PK repetida na 3ª, o driver levantou `BatchUpdateException` (`ORA-00001`, `updateCounts=[1, 1]`) e **as 2 primeiras linhas ficaram gravadas na transação**. Sem `rollback`, um `commit` posterior as confirmaria.
- Em pool de conexões, transação aberta devolvida ao pool contamina o próximo usuário. O pool do driver normalmente faz rollback ao devolver, mas não dependa disso: feche a transação antes.

## 4. Tipos: onde a fronteira muda o valor

| Oracle | Armadilha | Regra |
|---|---|---|
| `NUMBER` | Vira `float` binário em Python e `number` em JavaScript. **Testado**: `0.1 + 0.2` buscados como float dão `0.30000000000000004`, diferente do `0.3` calculado no banco | Dinheiro em `Decimal` (Python), `BigDecimal` (Java), `decimal` (C#), string ou biblioteca decimal (JavaScript) |
| `NUMBER` acima de 2^53 | JavaScript perde precisão em inteiros grandes (IDs de 19 dígitos) | Buscar como string |
| `DATE` | Tem hora, sem fuso. Chega como datetime "ingênuo" | Combine o fuso por contrato (UTC ou o do negócio) e documente |
| `TIMESTAMP WITH TIME ZONE` | **Testado** no python-oracledb 26.2 (thin): `TIMESTAMP '2026-03-10 12:00:00 -03:00'` chegou como `datetime(2026, 3, 10, 12, 0)` **sem tzinfo** — o deslocamento se perdeu | Converta para UTC no SQL (`SYS_EXTRACT_UTC`) ou envie como texto ISO 8601 com o offset |
| `CLOB` / `BLOB` | Acima de 32 KB, string em parâmetro PL/SQL precisa ir como LOB; leitura devolve localizador, não o texto | Crie LOB temporário (`createlob`) ou declare o tipo do bind; feche/libere LOBs |
| `VARCHAR2(n BYTE)` | Em `AL32UTF8`, acento ocupa 2 bytes: o texto cabe no cliente e estoura no banco (`ORA-12899`) | Colunas em `CHAR` semantics, validação de tamanho em bytes |
| `CHAR(n)` | Completa com espaços; comparar com bind `VARCHAR2` pode não casar | Evite `CHAR` em modelo novo |

Mais sobre os tipos: [tipos de dados](../01-fundamentos/03-tipos-de-dados.md) e [conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md).

## 5. Erro: decida pelo código, não pelo texto

O texto da mensagem muda com `NLS_LANGUAGE` e com a versão; o número não. Todos os drivers expõem o código:

| Driver | Onde está o código |
|---|---|
| python-oracledb | `exc.args[0].code` (20001) e `.full_code` (`'ORA-20001'`) |
| JDBC | `SQLException.getErrorCode()` (20001) |
| node-oracledb | `err.errorNum` (20001) e `err.code` (`'ORA-20001'`) — mas veja a armadilha de `batchErrors` no [tópico 04](04-node-typescript.md) |
| ODP.NET | `OracleException.Number` |
| SQL*Plus em shell | código de saída com `WHENEVER SQLERROR EXIT SQL.SQLCODE` — truncado em 8 bits no Unix ([tópico 05](05-csharp-powershell-shell.md)) |

Convenção recomendada para a API em PL/SQL: erros de negócio com `RAISE_APPLICATION_ERROR` numa faixa documentada (`-20001` cliente inexistente, `-20002` payload inválido...), traduzidos pela aplicação em resposta de negócio (HTTP 404, 422); qualquer outro código é falha técnica (HTTP 500, log, alerta). Arquitetura completa em [tratamento de erros](../20-engenharia-de-software/02-tratamento-de-erros.md).

## 6. Procedures com OUT e REF CURSOR

A forma padrão de uma procedure devolver linhas à aplicação é um parâmetro `OUT SYS_REFCURSOR` ([REF CURSOR](../09-plsql-avancado/10-ref-cursor.md)). Do lado do cliente:

- O cursor chega aberto; **quem lê fecha** (`with`, `try-with-resources`, `finally`). Cursor esquecido acumula até `ORA-01000` (maximum open cursors exceeded), o erro clássico de aplicação com pool.
- Parâmetros `OUT` escalares precisam de variável tipada (`cursor.var(int)`, `registerOutParameter`, `dir: BIND_OUT`).
- Chame a procedure com bind por **nome** quando o driver permitir: no ODP.NET o padrão é por posição (`BindByName = false`), e trocar a ordem dos parâmetros troca os valores sem erro.

## 7. Identifique a aplicação na sessão

Defina `module`, `action` e `client_identifier` ao conectar (atributo da conexão nos drivers; `DBMS_APPLICATION_INFO` em PL/SQL). Custa nada e faz a sessão aparecer com nome em `V$SESSION`, no AWR/ASH (Diagnostics Pack) e na auditoria — sem isso, investigar "quem está travando a tabela" começa por adivinhar ([instrumentação](../20-engenharia-de-software/README.md), [sessões](../13-administracao/06-sessoes.md)).

## Checklist de revisão de uma integração

- [ ] Todo valor externo entra por bind; identificadores dinâmicos validados contra lista fechada.
- [ ] Escrita em lote; tamanho de fetch adequado ao volume.
- [ ] Autocommit desligado onde há mais de um comando; commit/rollback explícitos; rollback no caminho de erro.
- [ ] Dinheiro em tipo decimal; contrato de fuso definido para datas.
- [ ] Erros tratados pelo código; faixa de erros de negócio documentada.
- [ ] Cursores, LOBs, statements e conexões fechados em `finally`/`with`.
- [ ] Credenciais fora do código (variável de ambiente, cofre, wallet); usuário de aplicação com privilégio mínimo.
- [ ] `module`/`client_identifier` definidos.
- [ ] Timeout definido para conexão e chamada (não esperar para sempre).

## Veja também

- [Python](02-python.md) · [Java/JDBC](03-java-jdbc.md) · [Node.js](04-node-typescript.md) · [C#, PowerShell e Shell](05-csharp-powershell-shell.md)
- [17 — Conectividade](../17-conectividade/README.md)
- [BULK COLLECT e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md) — o mesmo princípio de lote, dentro do banco
- [Bind variables e plano](../11-performance/07-bind-variables.md)
- [Transações](../06-dml-e-transacoes/06-transacoes.md)
- [Erros ORA- comuns](../referencias/04-erros-ora.md)

## Documentação oficial

- [python-oracledb](https://python-oracledb.readthedocs.io/en/latest/) · [node-oracledb](https://node-oracledb.readthedocs.io/en/latest/)
- [JDBC Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjdbc/index.html)
- [Oracle Data Provider for .NET Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/odpnt/index.html)
