# Drivers e clientes

Todo acesso ao Oracle passa por um driver que fala o protocolo do Oracle Net. A grande divisão é entre drivers **thin** (implementam o protocolo na própria linguagem, sem instalar nada) e **thick** (usam a biblioteca C do Oracle Client, o OCI, que vem no **Instant Client**).

## Comparação

| Driver | Linguagem / uso | Exige Instant Client | Observações |
|---|---|---|---|
| **JDBC thin** (`ojdbc8`, `ojdbc11`, `ojdbc17`) | Java, ferramentas (DataGrip, DBeaver, SQL Developer, SQLcl), servidores de aplicação, ERPs em Java | Não | O mais usado. O número do jar indica a versão mínima do Java |
| JDBC OCI | Java | Sim | Raro; só para recursos que exigem a camada C |
| **python-oracledb** thin (padrão) | Python | Não | Sucessor do cx_Oracle. Não suporta criptografia nativa (NNE) — **testado**: DPY-3001 |
| python-oracledb thick | Python | Sim (`oracledb.init_oracle_client()`) | NNE, alguns tipos e recursos avançados |
| **node-oracledb** thin (padrão desde a 6.0) / thick | Node.js, TypeScript | thick: sim | Mesma divisão do Python; confira a lista de recursos por modo na versão em uso |
| **ODP.NET Managed / Core** | .NET Framework / .NET (Core) | Não | `Oracle.ManagedDataAccess` / `Oracle.ManagedDataAccess.Core` |
| ODP.NET Unmanaged | .NET Framework | Sim | Legado |
| **Oracle ODBC** | Excel, Access, ferramentas genéricas | Sim (+ pacote ODBC do Instant Client) | Ponte para quem só fala ODBC |
| **OCI / Instant Client** | C/C++, base de SQL*Plus, PHP OCI8, Perl DBD::Oracle, Go (godror), modos thick | — | É o "Oracle Client" |
| Pro*C/C++ | C com SQL embutido (pré-compilador) | Sim (SDK) | Código legado |

**Como escolher** (**Recomendação**): use o driver thin oficial da linguagem; vá para thick só quando um requisito concreto exigir (NNE obrigatório no servidor, autenticação Kerberos em certos drivers, tipo de dado ou recurso específico listado como "thick only"). Thin elimina a instalação e a compatibilidade de versões do Instant Client em cada máquina.

## Versões: cliente × servidor

- Cliente mais novo que o servidor é o caso normal e suportado dentro da matriz de interoperabilidade da Oracle (por exemplo, driver 23ai contra banco 19c). **Testado**: JDBC 23.26 e python-oracledb 26.2 contra 21c XE.
- Cliente muito antigo contra banco novo falha na autenticação (ORA-28040, ORA-01017 com verificador de senha 12c). Atualize o driver.
- Driver antigo também perde recursos: Easy Connect Plus exige cliente 19c+.

## Identificar o driver de uma sessão

```sql
SELECT ci.client_driver, ci.client_version
  FROM v$session_connect_info ci
 WHERE ci.sid = SYS_CONTEXT('USERENV', 'SID');
```

Valores vistos no laboratório: `SQL*PLUS`, `python-oracledb thn : 26.2.0`. Útil para inventariar quem ainda usa driver antigo antes de mudar `SQLNET.ALLOWED_LOGON_VERSION_SERVER` ou exigir criptografia ([04](04-sqlnet-e-seguranca-de-rede.md)).

## O código de cada linguagem

A seção [18 — Integrações](../18-integracoes/README.md) traz o uso de cada driver na aplicação: binds, lote, LOBs, transações, tratamento de erro e pool. Aqui fica só o que é conexão:

| Linguagem | Onde |
|---|---|
| Princípios comuns a todos os drivers | [18/01](../18-integracoes/01-principios.md) |
| Python | [18/02](../18-integracoes/02-python.md) |
| Java (JDBC) | [18/03](../18-integracoes/03-java-jdbc.md) |
| Node.js e TypeScript | [18/04](../18-integracoes/04-node-typescript.md) |
| C#, PowerShell e shell | [18/05](../18-integracoes/05-csharp-powershell-shell.md) |

## Armadilhas

- **Vários Oracle Clients na mesma máquina** (Windows): o primeiro no `PATH` vence. Programas 32 bits precisam de cliente 32 bits.
- **Mensagens de erro diferentes por driver.** Drivers thin podem trazer código próprio com o ORA equivalente entre parênteses (`DPY-6001 ... (Similar to ORA-12514)`). E o texto do mesmo erro mudou entre versões: host que não resolve deu ORA-12154 no cliente 21c e ORA-12262 no cliente 26ai (**testado**).

## Veja também

- [Métodos de nomeação e URLs JDBC](02-metodos-de-nomeacao.md)
- [Connection pools](06-connection-pools.md)
- [sqlnet.ora e segurança na rede](04-sqlnet-e-seguranca-de-rede.md)
- [SQLcl](../12-sqlplus-sqlcl/10-sqlcl.md)
- [Princípios de integração](../18-integracoes/01-principios.md)

## Documentação oficial

- [JDBC Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjdbc/index.html)
- [python-oracledb — documentação](https://python-oracledb.readthedocs.io/)
- [node-oracledb — documentação](https://node-oracledb.readthedocs.io/)
- [Oracle Instant Client](https://www.oracle.com/database/technologies/instant-client.html)
- [Oracle Data Provider for .NET](https://www.oracle.com/database/technologies/appdev/dotnet/odp.html)
