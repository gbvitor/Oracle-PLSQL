# Java com JDBC

JDBC é a API padrão do Java para banco relacional; o driver da Oracle é o `ojdbc` (thin: Java puro, sem Oracle Client). `ojdbc11` é o artefato para Java 11+, e `ojdbc8` para Java 8. A Oracle publica no Maven Central (`com.oracle.database.jdbc`). **Documentado**: drivers JDBC mais novos conectam em bancos de versões anteriores suportadas, inclusive 19c — confira a matriz de interoperabilidade no JDBC FAQ antes de atualizar em produção.

Código completo e testado: [java/](java/) — [pom.xml](java/pom.xml) e [Exemplos.java](java/src/main/java/lab/Exemplos.java).

**Testado**: ojdbc11 e ucp11 23.26.4.0.0, Java 21 (compilado para release 17), Maven 3.9, contra 21c XE e 26ai Free — 8 verificações OK nas duas versões.

## Rodar

```bash
cd 18-integracoes/java
export ORA_USER=estudo ORA_PASSWORD='Estudo#2026' ORA_DSN=localhost:1521/FREEPDB1
mvn -q compile exec:java
```

URL de conexão: `jdbc:oracle:thin:@` + Easy Connect (`localhost:1521/FREEPDB1`) ou + alias TNS / descritor completo ([17 — Conectividade](../17-conectividade/README.md)). Se a saída mostrar `?` no lugar de acentos, é a codificação do terminal (`LANG=C.UTF-8`), não do banco.

## Os padrões, no driver

| Necessidade | JDBC | No código |
|---|---|---|
| Transação controlada | `conn.setAutoCommit(false)` — o padrão do JDBC é **ligado** | `conectar` |
| Bind | `PreparedStatement` com `?` | `contarPedidos` |
| Function | `prepareCall("{? = call pkg.fn(?)}")` + `registerOutParameter` | `valorPedido` |
| REF CURSOR | `registerOutParameter(n, Types.REF_CURSOR)` e `getObject(n, ResultSet.class)` | `pedidosDoCliente` |
| Erro | `SQLException.getErrorCode()` | `codigoDoErro` |
| Lote | `addBatch()` / `executeBatch()` | `cargaEmLote` |
| Fetch | `setFetchSize(n)` (padrão do driver Oracle: 10) | `roundtripsDoFetch` |
| Pool | UCP (`PoolDataSourceFactory`) ou HikariCP | `main` |
| Identificação | `setClientInfo("OCSID.MODULE", ...)`, `"OCSID.CLIENTID"` | `conectar` |
| Recursos | try-with-resources em `Connection`, `Statement`, `ResultSet` | todos |

`Types.REF_CURSOR` é o padrão JDBC 4.2; código antigo usa `oracle.jdbc.OracleTypes.CURSOR` e `getObject(n)` com cast para `ResultSet` — funcionam igual.

## Resultados que o programa comprova

- `valor_pedido(1001)` volta como `BigDecimal` `1045.5` (dinheiro nunca em `double`).
- REF CURSOR com os 4 pedidos do cliente 1, do mais recente para o mais antigo.
- Cliente inexistente: `getErrorCode() == 20001`.
- `executeBatch` de 500 linhas: **1 round-trip**.
- **Lote com erro no meio**: 4 linhas com PK repetida na 3ª → `BatchUpdateException` com `ORA-00001` e `updateCounts=[1, 1]`; **as 2 primeiras ficaram gravadas** na transação até o `rollback`. Com autocommit ligado, teriam sido confirmadas.
- Fetch de 5.000 linhas: 501 round-trips com `fetchSize 10`, 6 com 1.000.

## Java dentro de um ERP: scripts BeanShell e customizações

Muitos ERPs permitem regras e rotinas customizadas em BeanShell ou Java que rodam dentro do servidor de aplicação e recebem uma conexão (ou um objeto de acesso a dados) já aberta pelo próprio ERP. BeanShell executa Java, então os mesmos cuidados valem — com um agravante: **a transação não é sua**.

- **Bind sempre.** Concatenar o valor de um campo de tela no SQL é injeção, mesmo "só para uso interno".
- **Não faça `commit` nem `rollback`** na conexão recebida, a menos que a documentação do ERP diga que aquela rotina é dona da transação. Um `commit` no meio de uma ação do ERP confirma metade da operação dele; um `rollback` desfaz o que ele já tinha gravado.
- **Não feche a conexão recebida**; feche o que você abriu (`PreparedStatement`, `ResultSet`) em `finally`. Em BeanShell, sem try-with-resources em versões antigas, use `try { ... } finally { if (rs != null) rs.close(); ... }`.
- **Não mude o estado da sessão** (`ALTER SESSION`, `NLS_*`, `autocommit`) — a conexão volta ao pool e o próximo usuário herda.
- **Erros de negócio**: prefira o mecanismo de mensagem do ERP a deixar a `SQLException` subir crua; registre o código ORA no log.
- **Performance**: rotina disparada por linha (em cada item de um documento) com consulta dentro vira N+1. Leia o necessário uma vez, em lote.
- Lógica que precisa valer para **todas** as entradas de dados (inclusive importações e outras telas) é candidata a ficar no banco — constraint, trigger ou package — e não no script de uma tela ([tópico 10](10-quando-nao-usar-plsql.md)).

## Armadilhas

- **Autocommit ligado** por padrão. A primeira linha depois de abrir a conexão: `setAutoCommit(false)`.
- **`ORA-01000`** por `ResultSet`/`Statement` não fechados — clássico em código pré-Java 7 e em scripts.
- **`Statement` com concatenação** em vez de `PreparedStatement`.
- **`getDouble` para valor monetário.**
- **`setFetchSize` padrão (10)** em relatórios e exportações.
- **Timeout**: `Statement.setQueryTimeout` para consultas; propriedades de conexão do driver (`oracle.net.CONNECT_TIMEOUT`, `oracle.jdbc.ReadTimeout`) para rede — confira os nomes na documentação da versão do driver.
- **Pool** mal dimensionado: mais conexões não é mais vazão; cada uma é uma sessão (e um processo dedicado) no banco. Veja [17 — Conectividade](../17-conectividade/README.md).

## Veja também

- [Princípios de integração](01-principios.md)
- [REF CURSOR](../09-plsql-avancado/10-ref-cursor.md)
- [Transações](../06-dml-e-transacoes/06-transacoes.md)
- [Tratamento de erros](../20-engenharia-de-software/02-tratamento-de-erros.md)
- [Playbooks de investigação](../playbooks/README.md)

## Documentação oficial

- [JDBC Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjdbc/index.html)
- [Universal Connection Pool Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjucp/index.html)
- [Oracle JDBC FAQ (interoperabilidade de versões)](https://www.oracle.com/database/technologies/faq-jdbc.html)
