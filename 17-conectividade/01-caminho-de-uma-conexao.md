# O caminho de uma conexão

Quase todo problema de conexão fica mais simples quando se sabe **em que etapa** ele acontece. Uma conexão Oracle não é "abrir uma porta e mandar SQL": passa por resolução de nome, listener, serviço, criação de processo, autenticação e só então vira uma sessão.

## As etapas

```mermaid
sequenceDiagram
    participant C as Cliente (driver)
    participant L as Listener (porta 1521)
    participant P as Processo servidor
    participant I as Instância / PDB
    C->>C: 1. Resolve o identificador (Easy Connect, tnsnames.ora, LDAP)
    C->>L: 2. TCP até host:porta, pede o SERVICE_NAME
    L->>L: 3. Conhece o serviço? (registro dinâmico feito pelo LREG)
    L->>P: 4. Cria (dedicated) ou escolhe (shared/DRCP) o processo
    L-->>C: 5. Entrega a conexão ao processo e sai do caminho
    C->>P: 6. Negociação de rede (criptografia, checksum) e autenticação
    P->>I: 7. Sessão criada no PDB do serviço
    C->>P: 8. SQL e respostas, sem passar mais pelo listener
```

| Etapa | Falha típica | Tópico |
|---|---|---|
| 1. Resolver o nome | ORA-12154, ORA-12262 | [02](02-metodos-de-nomeacao.md) |
| 2. Chegar na porta | ORA-12541, ORA-12170, ORA-12543 | [09](09-diagnostico-de-conexao.md) |
| 3. Listener conhece o serviço | ORA-12514, ORA-12505 | [03](03-listener-e-servicos.md) |
| 4. Processo disponível | ORA-12519, ORA-12520, ORA-00020 | [06](06-connection-pools.md), [09](09-diagnostico-de-conexao.md) |
| 6. Rede e autenticação | ORA-01017, ORA-28000, ORA-28001, ORA-01045, ORA-28040, DPY-3001 | [04](04-sqlnet-e-seguranca-de-rede.md), [09](09-diagnostico-de-conexao.md) |
| 8. Durante o uso | ORA-03113, ORA-03135 | [09](09-diagnostico-de-conexao.md) |

Duas consequências práticas:

- **O listener só participa do começo.** Se o listener cair, as sessões existentes continuam funcionando; só conexões novas falham. Reiniciar o listener não derruba ninguém.
- **Uma sessão não é uma conexão de rede qualquer.** É memória no servidor (PGA), um processo (ou parte de um) e estado: transação, variáveis de package, parâmetros `ALTER SESSION`. Criar sessão é caro — por isso existem pools ([06](06-connection-pools.md)).

## Três arquiteturas de processo servidor

| Modo | Como funciona | Quando |
|---|---|---|
| **Dedicated server** (padrão) | Um processo no servidor para cada sessão, do login ao logout | Quase sempre. Aplicações com pool do lado da aplicação, ferramentas, batch |
| **Shared server** (antigo MTS) | Poucos processos atendem muitas sessões; um *dispatcher* distribui as chamadas | Muitas sessões ociosas e memória curta; raro hoje. Operações longas (batch, DBA) devem usar dedicated |
| **DRCP** (*Database Resident Connection Pooling*) `[11g+]` | Um pool de processos no servidor, emprestados por chamada de sessão e devolvidos | Muitos clientes que não conseguem manter pool próprio (scripts PHP/Python de vida curta, muitos servidores de aplicação) |

O tipo aparece em `V$SESSION.SERVER`: `DEDICATED`, `SHARED` ou `POOLED`. **Testado** (21c XE): com o DRCP iniciado, uma conexão `localhost:1521/XEPDB1:pooled` apareceu com `SERVER = POOLED`; sem ele, a mesma string falhou com `DPY-6000` no python-oracledb (equivalente ao ORA-12520).

## A sessão que eu ganhei

O [script](01-caminho-de-uma-conexao.sql) responde, de dentro da própria sessão:

- por qual serviço e em qual container entrei (`SYS_CONTEXT('USERENV', 'SERVICE_NAME' | 'CON_NAME')`);
- qual processo do sistema operacional me atende (`V$PROCESS.SPID`, ligado por `V$SESSION.PADDR`);
- qual driver o cliente usou e o que foi negociado na rede (`V$SESSION_CONNECT_INFO`).

`V$SESSION_CONNECT_INFO.CLIENT_DRIVER` é uma das colunas mais úteis e menos conhecidas: identifica o driver mesmo quando `PROGRAM` é genérico. **Testado**: `SQL*PLUS` e `python-oracledb thn : 26.2.0` (o "thn" indica modo thin). Em `NETWORK_SERVICE_BANNER`, uma linha "AES256 Encryption service adapter" indica criptografia nativa ativa ([04](04-sqlnet-e-seguranca-de-rede.md)).

## Armadilhas

- **"O banco está no ar" não basta.** Instância aberta com PDB fechado, ou serviço não registrado, dá ORA-12514 com tudo "no ar".
- **Conexão local sem listener.** `sqlplus / as sysdba` no servidor usa o protocolo local (bequeath), não passa pelo listener. Funcionar assim não prova que a rede funciona.
- **Conexão ao CDB por engano.** Serviço do CDB (`FREE`, `XE`) em vez do PDB: o usuário local do PDB não existe ali e o erro é ORA-01017, que parece senha errada. **Testado** nos dois bancos do laboratório.

## Veja também

- [Arquitetura da instância e processos](../13-administracao/01-arquitetura.md)
- [Multitenant: CDB, PDB e serviços](../13-administracao/02-multitenant.md)
- [Conexão no SQL*Plus e SQLcl](../12-sqlplus-sqlcl/01-conexao.md)
- [Sessões: identificar, monitorar e encerrar](../13-administracao/06-sessoes.md)
- [Princípios de integração com o banco](../18-integracoes/01-principios.md)
- [Diagnóstico de falhas de conexão](09-diagnostico-de-conexao.md)

## Documentação oficial

- [Net Services Administrator's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/netag/index.html)
- [Database Concepts — Process Architecture (dedicated e shared server)](https://docs.oracle.com/en/database/oracle/oracle-database/19/cncpt/process-architecture.html)
- [Database Reference — V$SESSION_CONNECT_INFO](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/V-SESSION_CONNECT_INFO.html)
