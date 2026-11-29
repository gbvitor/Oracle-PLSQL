# sqlnet.ora e segurança na rede

O `sqlnet.ora` configura o comportamento do Oracle Net **no lado em que está**: no cliente, vale para as conexões que saem dele; no servidor, para as que chegam. Fica na mesma pasta do `tnsnames.ora` (`TNS_ADMIN` ou `$ORACLE_HOME/network/admin`). Modelos comentados: [cliente](modelos/sqlnet-cliente.exemplo.ora) e [servidor](modelos/sqlnet-servidor.exemplo.ora).

O processo servidor lê o `sqlnet.ora` ao nascer: uma mudança no servidor vale para **conexões novas**, sem reiniciar o banco. **Testado** no 21c XE.

## Criptografia: duas opções

| | Criptografia nativa (NNE) | TLS (TCPS) |
|---|---|---|
| Configuração | Parâmetros no `sqlnet.ora` dos dois lados | Certificados, wallet (`orapki`), endpoint `TCPS` no listener |
| Autentica o servidor | Não | Sim (certificado; com `SSL_SERVER_DN_MATCH`) |
| Drivers thin | JDBC thin suporta; **python-oracledb thin não** | Todos os drivers atuais |
| Esforço | Baixo | Maior (emissão e renovação de certificados) |

**Licenciamento** (**Documentado**, *Database Licensing Information*): criptografia de rede (nativa e TLS) e autenticação forte deixaram de fazer parte do Advanced Security e estão incluídas em todas as edições licenciadas. O que continua no Advanced Security é, entre outros, o TDE (criptografia dos dados em disco) e o Data Redaction. Confirme sempre no documento de licenciamento da sua versão.

### Criptografia nativa (NNE)

```text
SQLNET.ENCRYPTION_SERVER = REQUESTED      # REJECTED | ACCEPTED (padrão) | REQUESTED | REQUIRED
SQLNET.ENCRYPTION_TYPES_SERVER = (AES256)
SQLNET.CRYPTO_CHECKSUM_SERVER = REQUESTED
SQLNET.CRYPTO_CHECKSUM_TYPES_SERVER = (SHA256)
```

A criptografia acontece se um lado **pede** (`REQUESTED`/`REQUIRED`) e o outro **aceita**. Com os padrões dos dois lados (`ACCEPTED` × `ACCEPTED`), **não há criptografia** — o tráfego, inclusive os dados das consultas, passa em claro.

**Testado** (21c XE, servidor com `ENCRYPTION_SERVER = REQUIRED`):

- SQL*Plus conectou e `V$SESSION_CONNECT_INFO.NETWORK_SERVICE_BANNER` passou a mostrar "AES256 Encryption service adapter";
- python-oracledb em modo thin foi **recusado**: `DPY-3001: Native Network Encryption and Data Integrity is only supported in python-oracledb thick mode`.

Ligar `REQUIRED` sem inventário dos clientes derruba integrações. **Recomendação**: começar com `REQUESTED`, medir quem negocia (consulta em [01-caminho-de-uma-conexao.sql](01-caminho-de-uma-conexao.sql)), tratar os clientes thin (thick mode ou TLS) e só então exigir.

Algoritmos antigos (DES, 3DES, RC4, MD5, SHA-1) foram descontinuados nas versões recentes; use AES e SHA-2. Para ambientes novos, a direção da Oracle é TLS.

### TLS (TCPS)

Peças: certificado do servidor num wallet do servidor; endpoint `(PROTOCOL = TCPS)(PORT = 2484)` no `listener.ora` (2484 é convenção); no cliente, o certificado da autoridade que assinou (wallet do cliente ou repositório de certificados do driver) e `SSL_SERVER_DN_MATCH = YES` para conferir que o servidor é quem diz ser. A string fica `tcps://host:2484/servico` ([02](02-metodos-de-nomeacao.md)). Não testado neste laboratório.

## Timeouts

| Parâmetro | Lado | Faz |
|---|---|---|
| `SQLNET.EXPIRE_TIME` (minutos) | Servidor | Sonda periódica das conexões: detecta cliente morto e mantém viva a conexão ociosa diante de firewall que corta por inatividade |
| `SQLNET.INBOUND_CONNECT_TIMEOUT` (s) | Servidor | Prazo para o cliente concluir conexão e autenticação; o listener tem o seu (`INBOUND_CONNECT_TIMEOUT_<listener>` no `listener.ora`) |
| `SQLNET.OUTBOUND_CONNECT_TIMEOUT` (s) | Cliente | Prazo para estabelecer a conexão (equivale a `CONNECT_TIMEOUT` na string) |
| `SQLNET.RECV_TIMEOUT` / `SQLNET.SEND_TIMEOUT` (s) | Ambos | Prazo de espera por dados numa chamada |

`RECV_TIMEOUT` no cliente aborta também uma consulta legítima que demora mais que o prazo. Prefira timeout na aplicação, por chamada (`setQueryTimeout` no JDBC, `call_timeout` no python-oracledb, [18](../18-integracoes/01-principios.md)).

Sintoma clássico de firewall cortando conexão ociosa: a aplicação pega do pool uma conexão parada há horas e recebe ORA-03113 ou ORA-03135 na primeira chamada. Remédios: `SQLNET.EXPIRE_TIME` no servidor, validação de conexão e tempo de vida máximo no pool ([06](06-connection-pools.md)).

## Autenticação e controle de acesso

| Parâmetro | Faz | Cuidado |
|---|---|---|
| `SQLNET.AUTHENTICATION_SERVICES` | Métodos além de senha: `NTS` (Windows), `BEQ`, `KERBEROS5`, `TCPS`, `NONE`, `ALL` | `NTS` em cliente Windows fora do domínio pode atrasar ou falhar a conexão (ORA-12638); `NONE` resolve quando não se usa autenticação do Windows |
| `SQLNET.ALLOWED_LOGON_VERSION_SERVER` | Versão mínima do protocolo de verificação de senha | Clientes muito antigos falham com **ORA-28040**; baixar o valor reabre verificadores fracos. A saída certa é atualizar o driver |
| `TCP.VALIDNODE_CHECKING`, `TCP.INVITED_NODES`, `TCP.EXCLUDED_NODES` | Lista de máquinas aceitas ou recusadas pelo listener | Exige reiniciar o listener; esquecer o servidor de aplicação na lista derruba a produção |

Senhas fora de scripts: wallet com credenciais (*Secure External Password Store*, `mkstore`) permite `sqlplus /@ALIAS`. Ver também [Usuários, perfis e senhas](../13-administracao/03-usuarios-e-perfis.md).

## Veja também

- [O caminho de uma conexão](01-caminho-de-uma-conexao.md)
- [Drivers e clientes](05-drivers-e-clientes.md)
- [Auditoria unificada](../13-administracao/12-auditoria.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
- [Diagnóstico de falhas de conexão](09-diagnostico-de-conexao.md)

## Documentação oficial

- [Security Guide — Configuring Oracle Database Network Encryption and Data Integrity](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/configuring-network-data-encryption-and-integrity.html)
- [Security Guide — Configuring Transport Layer Security Authentication](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/configuring-secure-sockets-layer-authentication.html)
- [Net Services Reference — Parameters for the sqlnet.ora File](https://docs.oracle.com/en/database/oracle/oracle-database/19/netrf/parameters-for-the-sqlnet.ora.html)
- [Database Licensing Information User Manual 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/dblic/index.html)
