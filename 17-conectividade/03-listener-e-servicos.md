# Listener e serviços

O **listener** é o processo que escuta a porta (normalmente 1521), recebe o pedido de conexão e o entrega a um processo servidor. Ele não executa SQL e não participa da sessão depois de criada ([01](01-caminho-de-uma-conexao.md)). O **serviço** é o nome lógico que o cliente pede: ele separa "para onde conectar" de "qual instância atende".

## Como o listener conhece os serviços

| Registro | Como | Status em `lsnrctl status` |
|---|---|---|
| **Dinâmico** (padrão) | A instância anuncia seus serviços ao listener. No 12c+, quem faz isso é o processo de fundo **LREG** (antes, o PMON) | `READY` |
| **Estático** | Entrada `SID_LIST_<listener>` no `listener.ora` | `UNKNOWN` (o listener não sabe se a instância está de pé) |

O registro estático só é necessário em casos específicos: ligar a instância remotamente com ela parada (ferramentas de DBA, Data Guard). Para aplicações, o dinâmico basta.

Se o listener não está na porta 1521 do mesmo host, a instância precisa saber onde ele está: parâmetro `LOCAL_LISTENER` (e `REMOTE_LISTENER` em RAC, apontando para o SCAN). Depois de mudar, `ALTER SYSTEM REGISTER` força o registro na hora.

## Comandos do lsnrctl (no servidor)

| Comando | Mostra / faz |
|---|---|
| `lsnrctl status` | Versão, endpoints (portas), arquivo de parâmetros, log, resumo dos serviços |
| `lsnrctl services` | Cada serviço, instância e *handlers* (dedicated, dispatchers), com contagem de conexões recusadas |
| `lsnrctl reload` | Relê o `listener.ora` sem derrubar o listener |
| `lsnrctl stop` / `start` | Para / inicia. Sessões existentes **não** caem |

No laboratório (imagens de contêiner), `lsnrctl status` mostra o serviço do PDB (`freepdb1` / `xepdb1`), o do CDB (`FREE` / `XE`) e um serviço com nome hexadecimal (o GUID do PDB, de uso interno).

## Serviço por aplicação

Cada PDB nasce com um serviço com o próprio nome. Para produção, a **recomendação** é criar serviços por **carga de trabalho** (OLTP, relatórios, integração, batch) e não usar o serviço padrão do PDB nas aplicações. O motivo é o que se ganha:

- **Identificação**: `V$SESSION.SERVICE_NAME`, AWR e `V$SERVICE_STATS` separam o consumo por serviço. "Os relatórios estão pesando no banco" vira uma consulta, não um palpite.
- **Controle**: o Resource Manager pode mapear serviço para grupo de consumo (limitar CPU dos relatórios).
- **Manutenção**: parar o serviço de integração impede conexões novas daquela carga sem afetar as outras.
- **RAC e Data Guard**: o serviço escolhe em que nó roda e para onde vai no failover; a string de conexão não muda.

```sql
BEGIN
    DBMS_SERVICE.CREATE_SERVICE(service_name => 'vendas_relatorios', network_name => 'vendas_relatorios');
    DBMS_SERVICE.START_SERVICE('vendas_relatorios');
END;
/
```

O [script](03-listener-e-servicos.sql) cria, consulta e remove um serviço. **Testado** como SYSTEM no PDB, nos dois bancos: o serviço apareceu em `V$ACTIVE_SERVICES` e em `lsnrctl services` imediatamente, sem tocar no `listener.ora`.

| Ambiente | Como gerenciar serviços |
|---|---|
| Instância única, sem Grid Infrastructure | `DBMS_SERVICE` |
| RAC ou Oracle Restart | `srvctl add service` / `srvctl start service` (o Clusterware cuida de reiniciar e realocar) |

**Depende do contexto**: em instância única, garanta que o serviço volte depois de reiniciar o banco ou reabrir o PDB. Um caminho comum é um trigger `AFTER STARTUP ON DATABASE` que chama `DBMS_SERVICE.START_SERVICE`. Teste o comportamento na sua versão antes de confiar.

## Consultas úteis

| Pergunta | Onde |
|---|---|
| Quais serviços estão ativos | `V$ACTIVE_SERVICES` |
| Quais serviços existem no PDB | `DBA_SERVICES` |
| Quem entrou por qual serviço | `V$SESSION.SERVICE_NAME` |
| Consumo por serviço | `V$SERVICE_STATS`, AWR (Diagnostics Pack) |

## Armadilhas

- **ORA-12514 com o banco aberto**: o PDB está fechado (o serviço dele só existe com o PDB aberto), o nome do serviço tem domínio diferente do pedido, ou a instância registrou num listener que não é o da porta usada (`LOCAL_LISTENER`).
- **`SERVICE_NAMES` como parâmetro**: o jeito antigo de definir serviços. Em multitenant, use `DBMS_SERVICE` dentro do PDB.
- **Serviço com o mesmo nome em dois PDBs** do mesmo CDB: conflito no listener. Nomeie com prefixo do PDB ou do sistema.

## Veja também

- [Multitenant: CDB e PDB](../13-administracao/02-multitenant.md)
- [Parâmetros de inicialização](../13-administracao/11-parametros-e-nls.md)
- [Métodos de nomeação](02-metodos-de-nomeacao.md)
- [Identidade e instrumentação da sessão](07-identidade-e-instrumentacao.md)
- [Diagnóstico de falhas de conexão](09-diagnostico-de-conexao.md)

## Documentação oficial

- [Net Services Administrator's Guide — Configuring and Administering Oracle Net Listener](https://docs.oracle.com/en/database/oracle/oracle-database/19/netag/configuring-and-administering-oracle-net-listener.html)
- [PL/SQL Packages and Types Reference — DBMS_SERVICE](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SERVICE.html)
- [Net Services Reference — Listener Control Utility](https://docs.oracle.com/en/database/oracle/oracle-database/19/netrf/listener-control-utility.html)
