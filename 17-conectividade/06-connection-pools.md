# Connection pools

Criar uma sessão Oracle custa caro: processo (ou thread) no servidor, memória, autenticação, às vezes dezenas de milissegundos. Uma aplicação que abre e fecha conexão a cada requisição gasta mais tempo conectando do que trabalhando. O **pool** mantém sessões abertas e as **empresta** a quem precisa.

Este tópico trata do que o pool significa **para o banco**. A configuração em cada linguagem está em [18 — Integrações](../18-integracoes/01-principios.md).

## Onde fica o pool

| Pool | Onde | Exemplos |
|---|---|---|
| Do lado da aplicação | No processo da aplicação | UCP e HikariCP (Java), `oracledb.create_pool` (Python), `oracledb.createPool` (Node), pool do ODP.NET |
| **DRCP** `[11g+]` | No servidor do banco | Processos pré-criados, emprestados por sessão de cliente |
| Proxy (CMAN) | Entre aplicação e banco | Oracle Connection Manager; fora do escopo aqui |

## Dimensionamento: menor do que parece

A intuição "mais conexões = mais vazão" está errada a partir de um ponto. O banco tem um número finito de CPUs; centenas de sessões ativas ao mesmo tempo só disputam CPU, latches e locks, e a vazão **cai**.

**Recomendação** (alinhada com a orientação do grupo Real-World Performance da Oracle):

- **Pool pequeno e estável**: `mínimo = máximo`. Pool que cresce sob carga provoca *connection storm* — justamente quando o banco está mais ocupado, chegam dezenas de logins novos.
- **Ponto de partida**, não regra: poucas conexões por núcleo de CPU do servidor do banco, somando **todos** os pools de todos os servidores de aplicação. Dez servidores com pool de 50 são 500 sessões.
- **Meça**: espera por conexão no pool (fila na aplicação) é aceitável; fila de sessões ativas no banco não.

## DRCP

```sql
-- como SYSDBA no CDB$ROOT
EXEC DBMS_CONNECTION_POOL.START_POOL
EXEC DBMS_CONNECTION_POOL.STOP_POOL
```

O cliente pede o pool com `:pooled` no Easy Connect ou `(SERVER = POOLED)` no descritor. **Testado** (21c XE): pool iniciado, sessão com `V$SESSION.SERVER = POOLED`, estatísticas em `V$CPOOL_CC_STATS` na classe `LAB_S17.SHARED` (padrão `<USUÁRIO>.SHARED` quando a aplicação não define *connection class*). Com o pool parado, a conexão foi recusada (DPY-6000, equivalente a ORA-12520).

Use quando há muitos clientes que não mantêm pool próprio (scripts de vida curta, muitos processos). Com pool bem configurado na aplicação, o DRCP raramente acrescenta algo.

## Validação, vida máxima e vazamento

| Problema | Sintoma | Prevenção |
|---|---|---|
| Conexão morta no pool (firewall, reinício do banco) | ORA-03113 / ORA-03135 na primeira chamada | Validar ao emprestar (o python-oracledb faz *ping* após `ping_interval`, padrão 60 s; no JDBC, `isValid`); tempo de vida máximo menor que o timeout do firewall (`maxLifetime` no HikariCP); `SQLNET.EXPIRE_TIME` ([04](04-sqlnet-e-seguranca-de-rede.md)) |
| **Vazamento** (conexão emprestada e nunca devolvida) | Pool esgotado, timeout ao pedir conexão; sessões INACTIVE acumulando no banco | `try-with-resources` / `with` / `finally`; detector de vazamento (`leakDetectionThreshold` no HikariCP) |
| Conexão devolvida com transação aberta | Locks presos, outras sessões esperando | Commit/rollback explícitos; ver abaixo |

O [script](06-connection-pools.sql) mostra o retrato do pool visto pelo banco: sessões por máquina e programa, ociosas com transação aberta, limites de processos e sessões, configuração e uso do DRCP.

## Estado residual: o que vem junto com a conexão emprestada

A sessão emprestada **não é zerada** na devolução. Experimento com pool de uma sessão em python-oracledb 26.2 ([exemplos/pool_estado_residual.py](exemplos/pool_estado_residual.py)), **testado** em 21c e 26ai:

| Estado deixado pelo empréstimo anterior | No empréstimo seguinte |
|---|---|
| `ALTER SESSION SET NLS_DATE_FORMAT = 'YYYY'` | **Continua** valendo |
| `DBMS_SESSION.SET_IDENTIFIER('usuario-A')` | **Continua** (o próximo usuário "vira" o usuário A nos logs e na auditoria) |
| UPDATE sem COMMIT | Desfeito: o python-oracledb faz rollback na devolução (em JDBC/UCP/HikariCP, depende de configuração e versão — confira) |
| `session_callback` do pool | Rodou **uma vez**, quando a sessão foi criada, não a cada empréstimo |

Outros estados que sobrevivem: variáveis de package (ORA-04068 se o package for recompilado), tabelas temporárias com `ON COMMIT PRESERVE ROWS`, `DBMS_APPLICATION_INFO` (MODULE/ACTION), roles habilitadas com `SET ROLE`.

**Recomendação**: quem altera o estado da sessão é responsável por restaurá-lo antes de devolver; ou o código define todo o estado de que precisa ao emprestar (NLS explícito, `SET_IDENTIFIER` a cada requisição). Nunca dependa do NLS da sessão em código de aplicação: use máscara explícita ([máscaras de formato](../referencias/03-mascaras-de-formato.md)).

## Veja também

- [Princípios de integração (pool, transação, binds)](../18-integracoes/01-principios.md)
- [Java e JDBC (UCP, HikariCP)](../18-integracoes/03-java-jdbc.md)
- [Python](../18-integracoes/02-python.md)
- [Packages: estado e ORA-04068](../09-plsql-avancado/03-packages.md)
- [Locks e bloqueios](../13-administracao/07-locks-e-bloqueios.md)
- [Identidade e instrumentação da sessão](07-identidade-e-instrumentacao.md)

## Documentação oficial

- [Database Development Guide 19c (capítulo sobre DRCP)](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/index.html)
- [Universal Connection Pool Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjucp/index.html)
- [python-oracledb — Connection Pooling](https://python-oracledb.readthedocs.io/en/latest/user_guide/connection_handling.html)
- [PL/SQL Packages and Types Reference — DBMS_CONNECTION_POOL](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_CONNECTION_POOL.html)
