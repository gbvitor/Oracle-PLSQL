# DBMS_SCHEDULER em produção

O básico — criar um job, escrever o calendário, consultar as execuções — está em [Jobs: DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md). Este tópico trata do que muda quando o job sustenta um processo de negócio: ele vai falhar algum dia, vai rodar duas vezes por engano, vai ser esquecido desligado. O desenho precisa prever isso.

## O que um job de produção precisa ter

| Requisito | Como | Por quê |
|---|---|---|
| Código em procedure ou package | `job_type => 'STORED_PROCEDURE'` ou `program_name` | Versionável, compilado, testável fora do agendador |
| **Idempotência** | Rotina recebe a **data de referência** como parâmetro e grava com `MERGE` ou "apaga e regrava" daquela data | Rodar de novo (retomada, engano, reprocessamento) dá o mesmo resultado, sem duplicar |
| Erro **propagado** | `RAISE` no fim do `WHEN OTHERS`, depois de registrar | Sem isso, o agendador registra `SUCCEEDED` (seção abaixo) |
| Registro próprio da execução | Tabela de controle gravada com transação autônoma | O histórico do agendador some em `LOG_HISTORY` dias e não guarda regra de negócio (data processada, quantidades) |
| Limites decididos | `max_failures`, `max_run_duration`, `max_runs` | Valor herdado é "sem limite"; um job travado ou falhando em loop passa despercebido |
| Identificação na sessão | `DBMS_APPLICATION_INFO.SET_MODULE` | Quem olha `V$SESSION` sabe o que aquela sessão está fazendo ([sessões](../13-administracao/06-sessoes.md)) |
| Alguém olhando | Painel de saúde (abaixo) ou alerta | Job quebrado não reclama |

## Program, schedule e job

O `CREATE_JOB` com tudo dentro é prático para um job único. Quando há várias rotinas e janelas, separar ajuda:

| Objeto | Diz | Criado com |
|---|---|---|
| **Program** | O que roda e que argumentos aceita, com valor padrão | `CREATE_PROGRAM` + `DEFINE_PROGRAM_ARGUMENT` |
| **Schedule** | Quando roda | `CREATE_SCHEDULE` |
| **Job** | Liga um program a um schedule (ou a um horário próprio) e pode trocar os valores dos argumentos | `CREATE_JOB(program_name => ..., schedule_name => ...)` + `SET_JOB_ARGUMENT_VALUE` |

Vantagens: um program serve a vários jobs (o noturno e um reprocessamento avulso, com outra data); mudar a janela noturna num schedule muda todos os jobs que o usam. O preço é ter três objetos para manter e remover.

Argumentos de job chegam como texto (`VARCHAR2`) quando definidos por `SET_JOB_ARGUMENT_VALUE` com literal; por isso o script recebe a data como `'YYYY-MM-DD'` e converte dentro da rotina, com máscara explícita. **Recomendação**: parâmetros de job em texto ISO, nunca `DATE` dependente de `NLS_DATE_FORMAT` da sessão do agendador.

## O job que falha em silêncio

```sql
EXCEPTION
    WHEN OTHERS THEN NULL;   -- o agendador vê sucesso
```

**Testado** (21c e 26ai): a execução aparece como `SUCCEEDED`, `ERROR# = 0`. O mesmo vale para `WHEN OTHERS` que só grava log e não relança. É o defeito mais comum em job de produção e o mais caro: o processo parou de fazer o trabalho e o monitoramento diz que está tudo bem. O padrão correto é registrar e **relançar** (`RAISE`), como na rotina do script.

Duas colunas de `USER_SCHEDULER_JOB_RUN_DETAILS` `[12.2+]` ajudam a ver o que aconteceu: `OUTPUT` (o que a rotina escreveu com `DBMS_OUTPUT`) e `ERRORS` (a pilha de erro completa, além do `ERROR#`). Antes do 12.2, só `ADDITIONAL_INFO`.

## Limites e estados

| Atributo | Efeito (**Testado**) |
|---|---|
| `max_failures = n` | Depois de *n* falhas **seguidas**, o job vai para `STATE = 'BROKEN'` e `ENABLED = 'FALSE'`: não roda mais até alguém dar `ENABLE` |
| `max_runs = n` | Depois de *n* execuções, `STATE = 'COMPLETED'` e desligado (ou apagado, com `auto_drop`) |
| `max_run_duration` | Ao passar do tempo, o agendador gera o evento `JOB_OVER_MAX_DUR`; **não** interrompe a execução. Interromper é `STOP_JOB` |
| `restartable` | Se `TRUE`, a execução que falhou — inclusive por queda da instância — é reiniciada do começo; a documentação descreve novas tentativas automáticas com intervalo crescente. Logo, a rotina **pode rodar mais de uma vez**: só faz sentido se for idempotente |
| `logging_level` | `LOGGING_OFF`, `LOGGING_RUNS`, `LOGGING_FAILED_RUNS`, `LOGGING_FULL` (inclui criação, alteração, `ENABLE`) |

O nível de log efetivo combina o do job e o da **job class**. **Testado**: job com `logging_level` `OFF` (o valor exibido por padrão) na `DEFAULT_JOB_CLASS` (que é `RUNS`) teve todas as execuções registradas; com `FULL` no job, o log passou a ter também `ENABLE` e `COMPLETED`. Na prática, vale o mais detalhado dos dois.

## Job classes

Agrupam jobs com o mesmo nível de log, retenção de histórico (`log_history`, em dias) e grupo de consumo do Resource Manager (para limitar CPU dos jobs noturnos). Exigem `MANAGE SCHEDULER` para criar — **Testado**: ORA-27486 para o usuário comum. O padrão é o DBA criar e conceder o uso:

```sql
-- como DBA
BEGIN
    DBMS_SCHEDULER.CREATE_JOB_CLASS(
        job_class_name => 'CLS_ETL_NOTURNO',
        logging_level  => DBMS_SCHEDULER.LOGGING_FULL,
        log_history    => 90);
END;
/
GRANT EXECUTE ON sys.cls_etl_noturno TO app_etl;

-- como o dono do job
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(..., job_class => 'SYS.CLS_ETL_NOTURNO', ...);
END;
/
```

## Notificação

`DBMS_SCHEDULER.ADD_JOB_EMAIL_NOTIFICATION` `[11.2+]` manda e-mail em eventos do job (falha, quebra, passou do tempo), mas exige servidor SMTP configurado no banco (`email_server`, via `SET_SCHEDULER_ATTRIBUTE`) e ACL de rede. Em muitos ambientes isso não é liberado; a alternativa comum é um job de monitoramento que consulta o painel abaixo e grava alerta numa tabela lida por outra ferramenta, ou uma ferramenta de monitoramento externa consultando as mesmas visões.

## O painel de saúde

A consulta da parte 6 do script devolve só o que merece atenção: jobs `BROKEN`, desligados, com a última execução em falha, rodando além do tempo, ou ligados sem próxima execução. Uma versão mais completa, para qualquer schema, está no kit: [10-jobs-e-falhas.sql](../kit/sql/10-jobs-e-falhas.sql). O roteiro de investigação de um job que falhou é o [playbook 07](../playbooks/07-erro-procedure-trigger-job.md).

| Visão | Use para |
|---|---|
| `USER_SCHEDULER_JOBS` | Estado atual: `STATE`, `ENABLED`, `FAILURE_COUNT`, `NEXT_RUN_DATE`, limites |
| `USER_SCHEDULER_JOB_RUN_DETAILS` | Cada execução: `STATUS`, `ERROR#`, `ERRORS`, `OUTPUT`, `RUN_DURATION`, `CPU_USED` |
| `USER_SCHEDULER_JOB_LOG` | Eventos: `RUN`, `BROKEN`, `COMPLETED`, `ENABLE`, `UPDATE`... |
| `USER_SCHEDULER_RUNNING_JOBS` | O que está rodando agora e em que sessão (`SESSION_ID`) |
| `USER_SCHEDULER_PROGRAM_ARGS`, `USER_SCHEDULER_JOB_ARGS` | Argumentos definidos e valores usados |

## Armadilhas

- **Histórico que não se limpa sozinho rápido**: `PURGE_LOG` exige `MANAGE SCHEDULER` (**Testado**: ORA-27486). O agendador apaga depois de `LOG_HISTORY` dias (padrão 30). Para histórico de negócio mais longo, use a tabela de controle da rotina.
- **`JOB_QUEUE_PROCESSES = 0`** em banco restaurado para homologação: os jobs ficam `SCHEDULED` e nunca rodam. Muitas equipes zeram o parâmetro de propósito, para a cópia não disparar e-mails e integrações de produção — e quem **não** zera tem os jobs de produção rodando na homologação. Confira antes de concluir que "o job não funciona".
- **Job criado ligado em ambiente errado**: script de implantação que cria job com `enabled => TRUE` em homologação passa a rodar lá. Crie desligado e ligue em um passo explícito.
- **Fuso horário**: `start_date` com `SYSTIMESTAMP` carrega o fuso do servidor; a execução segue esse fuso, inclusive horário de verão onde houver ([13/08](../13-administracao/08-dbms-scheduler.md)).
- **Roles não valem**: o job roda com os privilégios diretos do dono, como uma procedure `DEFINER` ([AUTHID](../09-plsql-avancado/14-authid.md)). "Funciona no meu SQL Developer e falha no job" costuma ser isso: ORA-00942 ou ORA-01031 só no job.
- **`RUN_JOB` com `use_current_session => TRUE`** roda na sua sessão, com suas roles e seu NLS: bom para depurar, mas não prova que o job agendado vai funcionar.

## Quando não usar o agendador do banco

Ele é ótimo para trabalho que começa e termina no banco. Para processos que dependem de arquivos em outros servidores, APIs, várias tecnologias e aprovação humana, um orquestrador externo costuma ser melhor — critérios em [Cadeias e dependências](02-cadeias-e-dependencias.md).

## Versão

Tudo existe no 19c. `DBMS_SESSION.SLEEP` `[18c+]` (antes, `DBMS_LOCK.SLEEP`, que exige grant). Colunas `OUTPUT` e `ERRORS` `[12.2+]`.

## Documentação oficial

- [Database Administrator's Guide — Scheduling Jobs with Oracle Scheduler](https://docs.oracle.com/en/database/oracle/oracle-database/19/admin/scheduling-jobs-with-oracle-scheduler.html)
- [Database Administrator's Guide — Administering Oracle Scheduler](https://docs.oracle.com/en/database/oracle/oracle-database/19/admin/administering-oracle-scheduler.html)
- [PL/SQL Packages and Types Reference — DBMS_SCHEDULER](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SCHEDULER.html)

## Veja também

- [Jobs: DBMS_SCHEDULER (básico)](../13-administracao/08-dbms-scheduler.md)
- [Transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md) — registro que sobrevive ao `ROLLBACK`
- [Rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md) — backtrace no registro de falha
- [Processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md) — retomada sem duplicar
- [Playbook 07 — erro em procedure, trigger ou job](../playbooks/07-erro-procedure-trigger-job.md)
- [Kit: jobs e falhas](../kit/sql/10-jobs-e-falhas.sql)
