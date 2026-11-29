# 17 — Conectividade e sessões

Como um cliente chega ao banco e o que acontece no caminho: Oracle Net, nomeação (Easy Connect, `tnsnames.ora`), listener e serviços, segurança de rede, drivers, pools, identidade da sessão, database links e diagnóstico de falhas de conexão.

Para quem desenvolve aplicações, integra sistemas ou dá suporte e precisa responder "por que não conecta?", "por que o banco tem 400 sessões?" ou "qual usuário do sistema está por trás desta sessão?". O uso dos drivers dentro do código da aplicação fica em [18 — Integrações](../18-integracoes/README.md).

Pré-requisitos: [Conexão no SQL*Plus e SQLcl](../12-sqlplus-sqlcl/01-conexao.md), [Multitenant](../13-administracao/02-multitenant.md) e [Sessões](../13-administracao/06-sessoes.md).

| # | Tópico | Explicação | Script |
|---|---|---|---|
| 01 | O caminho de uma conexão: listener, processo servidor, sessão; dedicated, shared server, DRCP | [md](01-caminho-de-uma-conexao.md) | [sql](01-caminho-de-uma-conexao.sql) |
| 02 | Métodos de nomeação: Easy Connect e Easy Connect Plus, tnsnames.ora, LDAP, SERVICE_NAME × SID, URLs JDBC | [md](02-metodos-de-nomeacao.md) | — |
| 03 | Listener e serviços: registro dinâmico, lsnrctl, serviço por aplicação com DBMS_SERVICE (exige DBA) | [md](03-listener-e-servicos.md) | [sql](03-listener-e-servicos.sql) |
| 04 | sqlnet.ora e segurança na rede: criptografia nativa e TLS, timeouts, autenticação, licenciamento | [md](04-sqlnet-e-seguranca-de-rede.md) | — |
| 05 | Drivers e clientes: thin × thick, Instant Client, comparação por linguagem | [md](05-drivers-e-clientes.md) | — |
| 06 | Connection pools: dimensionamento, DRCP, validação, vazamento, estado residual da sessão | [md](06-connection-pools.md) | [sql](06-connection-pools.sql) |
| 07 | Identidade e instrumentação: MODULE, ACTION, CLIENT_IDENTIFIER, USERENV | [md](07-identidade-e-instrumentacao.md) | [sql](07-identidade-e-instrumentacao.sql) |
| 08 | Database links: tipos, transação distribuída, performance, segurança (exige CREATE DATABASE LINK) | [md](08-database-links.md) | [sql](08-database-links.sql) |
| 09 | Diagnóstico de falhas de conexão: árvore de decisão e tabela de erros | [md](09-diagnostico-de-conexao.md) | [sql](09-diagnostico-de-conexao.sql) |

Também na seção:

- [modelos/](modelos/README.md) — `tnsnames.ora` e `sqlnet.ora` (cliente e servidor) comentados, com valores fictícios.
- [exemplos/](exemplos/README.md) — diagnóstico de conexão em Python, estado residual em pool, formatos de URL JDBC.

## Validação

Scripts e exemplos executados em 2026-11-28 contra Oracle 21c XE 21.3 e Oracle AI Database 26ai Free 23.26.4. Também testados no laboratório: Easy Connect Plus em SQL*Plus 21.3, SQLcl 26.3, python-oracledb 26.2 e JDBC thin 23.26; failover no `tnsnames.ora`; DRCP; criptografia nativa exigida pelo servidor; reprodução dos erros de conexão da tabela do [tópico 09](09-diagnostico-de-conexao.md). TLS (TCPS), LDAP, shared server e RAC não foram testados (o laboratório não tem essa infraestrutura); o texto sobre eles se apoia na documentação.

Continua em [18 — Integrações](../18-integracoes/README.md).
