# Identidade e instrumentação da sessão

Quando um servidor de aplicação conecta com **um único usuário do banco** (o caso de quase todo ERP e sistema web), o banco vê dezenas de sessões idênticas: mesmo `USERNAME`, mesma `MACHINE`, mesmo `PROGRAM`. Sem instrumentação, perguntas como "qual usuário do sistema está travando a tabela?" ou "qual tela dispara essa consulta lenta?" não têm resposta no banco.

A instrumentação é a aplicação **dizer ao banco** quem e o quê.

## Os quatro campos

| Campo | Responde | Define com | Limite |
|---|---|---|---|
| `MODULE` | Qual parte do sistema (tela, rotina, job) | `DBMS_APPLICATION_INFO.SET_MODULE` | 48 bytes |
| `ACTION` | O que ela está fazendo agora (etapa) | `SET_MODULE` / `SET_ACTION` | 32 bytes |
| `CLIENT_INFO` | Texto livre (lote, parâmetro) | `SET_CLIENT_INFO` | 64 bytes |
| `CLIENT_IDENTIFIER` | **Para quem**: o usuário final | `DBMS_SESSION.SET_IDENTIFIER` | 64 bytes |

Os drivers definem os mesmos campos sem ida extra ao banco — os valores seguem junto com a próxima chamada. **Testado** com python-oracledb (`conn.module`, `conn.action`, `conn.clientinfo`, `conn.client_identifier`): os quatro apareceram em `V$SESSION` na primeira consulta. No JDBC, `Connection.setClientInfo` com as chaves `OCSID.MODULE`, `OCSID.ACTION`, `OCSID.CLIENTID`; detalhes em [18/03](../18-integracoes/03-java-jdbc.md).

O [script](07-identidade-e-instrumentacao.sql) marca a sessão, lê de volta em `V$SESSION` e em PL/SQL, e mostra o padrão de limpar a marcação no fim (inclusive no erro).

## Onde a instrumentação aparece

- `V$SESSION` (`MODULE`, `ACTION`, `CLIENT_INFO`, `CLIENT_IDENTIFIER`) — diagnóstico ao vivo, bloqueios ([13/06](../13-administracao/06-sessoes.md), [13/07](../13-administracao/07-locks-e-bloqueios.md)).
- `V$SQL.MODULE` e `ACTION` — qual módulo trouxe aquele SQL ao shared pool.
- ASH e AWR (Diagnostics Pack): consumo por módulo e ação ao longo do tempo.
- Auditoria unificada: `UNIFIED_AUDIT_TRAIL.CLIENT_IDENTIFIER` liga o registro ao usuário final ([13/12](../13-administracao/12-auditoria.md)).
- `DBMS_MONITOR`: trace por `CLIENT_IDENTIFIER` ou por serviço/módulo/ação, e estatísticas agregadas (`V$SERV_MOD_ACT_STATS`, `V$CLIENT_STATS`). Exige privilégio de DBA.

## O contexto USERENV

`SYS_CONTEXT('USERENV', 'parametro')` lê o ambiente da sessão sem acessar `V$` e sem privilégio especial. Os mais úteis:

| Parâmetro | Valor |
|---|---|
| `SESSION_USER` / `CURRENT_SCHEMA` | Quem logou / schema padrão para nomes sem prefixo |
| `PROXY_USER` | Usuário que se conectou em nome de outro (*proxy authentication*) |
| `OS_USER`, `HOST`, `TERMINAL`, `IP_ADDRESS` | Origem informada pelo cliente |
| `CLIENT_PROGRAM_NAME` | Programa do cliente |
| `SERVICE_NAME`, `CON_NAME`, `DB_NAME`, `INSTANCE_NAME`, `SERVER_HOST` | Onde a sessão está |
| `SID` | Identificador da sessão |
| `MODULE`, `ACTION`, `CLIENT_INFO`, `CLIENT_IDENTIFIER` | Instrumentação |
| `AUTHENTICATION_METHOD` | `PASSWORD`, `OS`, `SSL`... |

Todos os parâmetros da lista do script foram **testados** em 21c e 26ai.

**Atenção**: `OS_USER`, `HOST`, `TERMINAL` e `IP_ADDRESS` vêm do cliente ou da rede e, atrás de servidor de aplicação, mostram o servidor, não o usuário. `CLIENT_IDENTIFIER` também é definido pela aplicação: serve para rastrear, não como controle de segurança contra quem tem acesso direto ao banco.

## Padrões

- **Rotina longa**: `SET_MODULE` no início, `SET_ACTION` a cada etapa, `SET_MODULE(NULL, NULL)` no fim **e** no `EXCEPTION`. Para progresso numérico, `SET_SESSION_LONGOPS` ([pacotes nativos](../09-plsql-avancado/16-pacotes-nativos.md)).
- **Aplicação com pool**: definir `CLIENT_IDENTIFIER` a cada requisição, ao emprestar a conexão; limpar ao devolver. Senão, o próximo usuário herda a identidade do anterior ([06](06-connection-pools.md), **testado**).
- **Log da aplicação**: gravar `MODULE`, `ACTION` e `CLIENT_IDENTIFIER` em cada registro facilita cruzar o log com `V$SESSION` e AWR ([mini-projeto de log](../16-mini-projetos/04-log-e-auditoria/README.md)).
- **Customizações em ERP** (rotinas Java/BeanShell, relatórios): marcar `MODULE` com o nome da customização faz ela aparecer separada do resto do sistema no diagnóstico.

## Quando não vale

Scripts de uso único e consultas manuais dispensam instrumentação. O custo de chamar `SET_ACTION` é baixo, mas dentro de um laço de milhões de linhas, marque por lote, não por linha.

## Veja também

- [Sessões: identificar, monitorar e encerrar](../13-administracao/06-sessoes.md)
- [Visões V$](../10-dicionario-de-dados/09-visoes-v.md)
- [Pacotes nativos: DBMS_APPLICATION_INFO](../09-plsql-avancado/16-pacotes-nativos.md)
- [Ferramentas de performance (ASH, AWR)](../11-performance/10-ferramentas.md)
- [Connection pools](06-connection-pools.md)

## Documentação oficial

- [PL/SQL Packages and Types Reference — DBMS_APPLICATION_INFO](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_APPLICATION_INFO.html)
- [PL/SQL Packages and Types Reference — DBMS_SESSION](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SESSION.html)
- [SQL Language Reference — SYS_CONTEXT](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/SYS_CONTEXT.html)
- [PL/SQL Packages and Types Reference — DBMS_MONITOR](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_MONITOR.html)
