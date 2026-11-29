# Node.js e TypeScript com node-oracledb

`node-oracledb` é o driver oficial da Oracle para Node.js. Desde a versão 6 roda em modo **thin** por padrão (JavaScript puro, sem Instant Client); o modo thick continua disponível com `oracledb.initOracleClient()`. A API é toda assíncrona (`async`/`await`). Os tipos para TypeScript vêm do pacote `@types/oracledb`.

Código completo e testado: [node/](node/) — [package.json](node/package.json), [src/exemplos.ts](node/src/exemplos.ts).

**Testado**: node-oracledb 26.0.0, Node 22, TypeScript 5.9 (`tsc --noEmit` sem erros), execução com `tsx`, contra 21c XE e 26ai Free — 8 verificações OK nas duas versões.

## Rodar

```bash
cd 18-integracoes/node
npm install
export ORA_USER=estudo ORA_PASSWORD='Estudo#2026' ORA_DSN=localhost:1521/FREEPDB1
npm run verificar-tipos
npm run exemplos            # termina com código 1 se alguma verificação falhar
```

## Os padrões, no driver

| Necessidade | node-oracledb |
|---|---|
| Conexão | `await oracledb.getConnection({ user, password, connectString })` |
| Pool | `await oracledb.createPool({ ..., poolMin, poolMax })`; `pool.getConnection()`; `conn.close()` devolve |
| Bind nomeado | `conn.execute(sql, { status: "ABERTO" })` |
| Linhas como objeto | `{ outFormat: oracledb.OUT_FORMAT_OBJECT }` (nomes de coluna em maiúsculas) |
| OUT e function | `{ ret: { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 40 } }` num bloco `BEGIN :ret := ...; END;` |
| REF CURSOR | `{ dir: oracledb.BIND_OUT, type: oracledb.CURSOR }` → `ResultSet`; `getRow()`/`getRows(n)` e **`close()`** |
| Lote | `conn.executeMany(sql, linhas, { batchErrors: true, bindDefs })` |
| Fetch | `fetchArraySize` (padrão 100) e `prefetchRows` por chamada ou global |
| Transação | `oracledb.autoCommit` (padrão `false`), `conn.commit()`, `conn.rollback()` |
| Identificação | `conn.module`, `conn.action`, `conn.clientId` |

## Resultados que o programa comprova

- `autoCommit` desligado por padrão.
- Valor do pedido 1001 como **string** `"1045.5"`: buscar `NUMBER` como texto evita o `number` binário do JavaScript (para valores monetários e IDs maiores que 2^53). Global: `oracledb.fetchTypeHandler`; por bind: `type: oracledb.STRING`.
- REF CURSOR lido com `getRow()` e fechado em `finally`.
- `errorNum === 20001` para cliente inexistente.
- `executeMany` com `batchErrors`: 3 linhas inseridas, erros nas posições 2 (`ORA-00001`) e 3 (`ORA-12899`), em 1 round-trip.
- Fetch de 5.000 linhas: 501 round-trips com `fetchArraySize 10`, 6 com 1.000.

## Armadilhas

- **`batchErrors` sem `errorNum`.** **Testado** no 26.0.0 thin, nas duas versões do banco: cada item de `result.batchErrors` trouxe `offset` e `message`, mas `errorNum` e `code` vieram `undefined` — diferente do erro de um `execute`, que traz os dois. O exemplo extrai o código da mensagem (`/ORA-\d{5}/`). Confira na sua versão antes de depender de `errorNum`.
- **Esquecer `await`** em `commit`/`close`: a promessa fica pendente e a conexão vai para o pool com transação aberta.
- **`bindDefs` em `executeMany`**: sem eles, o driver deduz o tamanho máximo das strings pela primeira linha; uma linha posterior maior pode falhar. Declare o `maxSize`.
- **Conexão por requisição sem pool** numa API HTTP: latência alta e sessões demais no banco. Crie o pool na inicialização e feche (`pool.close(n)`) no desligamento.
- **Resultados enormes com `execute`** trazem tudo para a memória: use `resultSet: true` ou `queryStream()`.

## Veja também

- [Princípios de integração](01-principios.md)
- [ORDS](08-ords.md) — quando a melhor API Node é não escrever uma
- [Padrões de integração](09-padroes-de-integracao.md)
- [17 — Conectividade](../17-conectividade/README.md)

## Documentação oficial

- [node-oracledb — documentação](https://node-oracledb.readthedocs.io/en/latest/)
- [node-oracledb — Batch Statement Execution](https://node-oracledb.readthedocs.io/en/latest/user_guide/batch_statement.html)
