# Métodos de nomeação: Easy Connect, tnsnames.ora, LDAP

O **identificador de conexão** (o que vem depois do `@`) precisa virar um endereço de rede e um nome de serviço. Quem faz essa tradução é o **método de nomeação** (*naming method*). Os três usados na prática:

| Método | Onde fica a configuração | Bom para | Cuidado |
|---|---|---|---|
| **Easy Connect** / **Easy Connect Plus** `[19c]` | Na própria string | Scripts, contêineres, aplicações com configuração por variável de ambiente | Repetida em cada lugar que conecta |
| **tnsnames.ora** (*local naming*) | Arquivo no cliente, na pasta `TNS_ADMIN` | Ambientes com vários bancos, failover, descritores longos | Um arquivo por máquina; divergências entre cópias |
| **Diretório (LDAP)** | Servidor de diretório (OID, OUD, Active Directory) + `ldap.ora` | Empresas com muitos clientes e bancos: muda num lugar só | Mais uma dependência na hora de conectar |

A ordem de tentativa é definida no `sqlnet.ora` do cliente por `NAMES.DIRECTORY_PATH`, por exemplo `(TNSNAMES, EZCONNECT)`. Um identificador sem `/` e sem `:` é tratado como alias.

## Easy Connect

```text
[//]host[:porta][/serviço][:tipo_de_servidor][/nome_da_instância]
```

- Porta padrão: 1521. Tipo de servidor: `dedicated`, `shared` ou `pooled` (DRCP).
- `sqlplus estudo@//localhost:1521/FREEPDB1` — as `//` iniciais são opcionais.

## Easy Connect Plus `[19c]`

O 19c ampliou a sintaxe: protocolo, vários hosts e parâmetros no formato de URL, sem precisar de `tnsnames.ora`.

```text
[protocolo://]host1[,host2][:porta][/serviço][?parametro=valor[&parametro=valor]]
```

```text
tcp://db-a.example.com,db-b.example.com:1521/vendas?connect_timeout=10&retry_count=3&retry_delay=2
tcps://db.example.com:2484/vendas?wallet_location=/caminho/wallet&ssl_server_dn_match=on
```

**Testado** no laboratório, com sucesso, nos clientes SQL*Plus 21.3, SQLcl 26.3, python-oracledb 26.2 (thin) e JDBC thin 23.26:
`connect_timeout`, `transport_connect_timeout`, `retry_count`, `retry_delay`, `load_balance` e lista de hosts separados por vírgula. Os parâmetros de TLS (`tcps://`, `wallet_location`, `ssl_server_dn_match`) estão **documentados**, mas não foram testados aqui (o laboratório não tem TLS configurado).

**Recomendação**: `connect_timeout` e `retry_count` em toda string de aplicação. Sem eles, uma rede que descarta pacotes deixa a aplicação esperando o timeout do sistema operacional, que pode passar de um minuto.

Nem todo cliente aceita todos os parâmetros, e clientes anteriores ao 19c não entendem a sintaxe nova. Na dúvida, confira a documentação do driver em uso.

## tnsnames.ora

Modelo completo e comentado: [modelos/tnsnames.exemplo.ora](modelos/tnsnames.exemplo.ora).

```text
VENDAS_PRD =
  (DESCRIPTION =
    (CONNECT_TIMEOUT = 10)(RETRY_COUNT = 3)(RETRY_DELAY = 2)
    (ADDRESS_LIST =
      (LOAD_BALANCE = OFF)(FAILOVER = ON)
      (ADDRESS = (PROTOCOL = TCP)(HOST = db-prd-a.example.com)(PORT = 1521))
      (ADDRESS = (PROTOCOL = TCP)(HOST = db-prd-b.example.com)(PORT = 1521))
    )
    (CONNECT_DATA = (SERVER = DEDICATED)(SERVICE_NAME = vendas_oltp.example.com))
  )
```

| Elemento | Faz |
|---|---|
| `DESCRIPTION` | Um destino; `DESCRIPTION_LIST` agrupa vários |
| `ADDRESS` | Protocolo (`TCP`, `TCPS`, `IPC`), host e porta |
| `ADDRESS_LIST` | Vários endereços para o mesmo destino |
| `FAILOVER = ON` | Se um endereço não responde, tenta o próximo |
| `LOAD_BALANCE = ON` | Sorteia a ordem dos endereços (distribui conexões) |
| `CONNECT_TIMEOUT`, `TRANSPORT_CONNECT_TIMEOUT`, `RETRY_COUNT`, `RETRY_DELAY` | Limites de tempo e novas tentativas |
| `CONNECT_DATA` | O que pedir: `SERVICE_NAME`, `SERVER` (`DEDICATED`, `SHARED`, `POOLED`), `INSTANCE_NAME` |

**Testado**: com o primeiro `ADDRESS` apontando para um host inexistente e `FAILOVER = ON`, o SQL*Plus conectou pelo segundo.

### Onde o cliente procura o arquivo

1. Na pasta da variável de ambiente `TNS_ADMIN` (a forma recomendada: fica explícito qual arquivo vale);
2. em `$ORACLE_HOME/network/admin` (ou, no Instant Client, `network/admin` dentro da pasta dele).

Drivers thin (JDBC thin, python-oracledb thin, node-oracledb thin) também leem `tnsnames.ora`, mas precisam saber onde: `TNS_ADMIN`, propriedade `oracle.net.tns_admin` (JDBC) ou parâmetro `config_dir` (python-oracledb). Ferramentas gráficas como DataGrip e SQL Developer têm campo próprio para a pasta.

## SERVICE_NAME × SID

| | SID | SERVICE_NAME |
|---|---|---|
| Identifica | Uma **instância** | Um **serviço**: o PDB ou um serviço de aplicação |
| Em multitenant | Leva ao `CDB$ROOT` | Leva ao PDB do serviço |
| Em RAC | Amarra a um nó | Qualquer nó que ofereça o serviço |
| Situação | Legado | Padrão |

**Testado**: conectar por `SID=XE` (21c) ou `SID=FREE` (26ai) com um usuário do PDB dá **ORA-01017** — o usuário não existe no `CDB$ROOT` — em SQL*Plus, python-oracledb e JDBC. Ao herdar uma configuração antiga com SID, troque por `SERVICE_NAME`; o erro ORA-12505 ("listener does not currently know of SID") também desaparece.

## URLs do JDBC thin

| Formato | Exemplo | Situação |
|---|---|---|
| Easy Connect | `jdbc:oracle:thin:@//host:1521/servico` | Padrão |
| Easy Connect Plus | `jdbc:oracle:thin:@tcp://host:1521/servico?connect_timeout=5` | Driver 19c+ |
| Descritor completo | `jdbc:oracle:thin:@(DESCRIPTION=(ADDRESS=...)(CONNECT_DATA=(SERVICE_NAME=...)))` | Failover, vários endereços |
| Alias TNS | `jdbc:oracle:thin:@VENDAS_PRD` com `oracle.net.tns_admin` | Reusa o `tnsnames.ora` |
| SID `[legado]` | `jdbc:oracle:thin:@host:1521:SID` | Evitar |

Todos testados com ojdbc11 23.26.2: [exemplos/UrlsJdbc.java](exemplos/UrlsJdbc.java). Atenção: `host:porta:SID` é sintaxe **só do JDBC**; no SQL*Plus a mesma string resultou em ORA-12545. Para configurar o driver na aplicação, ver [Java e JDBC](../18-integracoes/03-java-jdbc.md).

## Armadilhas

- **Dois `tnsnames.ora` na máquina.** O cliente usa o primeiro que encontra; o outro, editado com cuidado, é ignorado. `tnsping ALIAS` mostra qual arquivo foi lido (linha "Used parameter files").
- **Alias com domínio.** Se o `sqlnet.ora` tiver `NAMES.DEFAULT_DOMAIN`, o alias `VENDAS` é procurado como `VENDAS.dominio`.
- **Senha com `@` ou `/` na string.** Quebra o parse; use aspas (`usuario/"s@nha"@destino`) ou peça a senha interativamente.

## Veja também

- [Conexão no SQL*Plus e SQLcl](../12-sqlplus-sqlcl/01-conexao.md)
- [Listener e serviços](03-listener-e-servicos.md)
- [Modelos de configuração](modelos/README.md)
- [Diagnóstico de falhas de conexão](09-diagnostico-de-conexao.md)
- [Multitenant: CDB e PDB](../13-administracao/02-multitenant.md)
- [Python com python-oracledb](../18-integracoes/02-python.md)

## Documentação oficial

- [Net Services Administrator's Guide — Configuring Naming Methods (Easy Connect)](https://docs.oracle.com/en/database/oracle/oracle-database/19/netag/configuring-naming-methods.html)
- [Net Services Reference — Local Naming Parameters (tnsnames.ora)](https://docs.oracle.com/en/database/oracle/oracle-database/19/netrf/local-naming-parameters-in-tns-ora-file.html)
- [JDBC Developer's Guide — Data Sources and URLs](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjdbc/data-sources-and-URLs.html)
