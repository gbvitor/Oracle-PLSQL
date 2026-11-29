# Cadeias e dependências entre jobs

## O problema

Um processo noturno raramente é um passo só: extrair, validar, carregar, recalcular resumos, gerar o relatório. Cada passo só pode começar se o anterior terminou bem, e uma falha precisa desviar para um caminho de aviso. Três formas de resolver, em ordem de complexidade:

| Forma | Como | Bom para | Problema |
|---|---|---|---|
| **Uma procedure que chama as outras** | `pkg_noturno.executar` chama os passos em sequência | Poucos passos, tudo no mesmo banco | Retomar do meio exige código; paralelismo não |
| **Jobs com horários escalonados** | Passo 2 às 02:30 "porque o 1 costuma acabar às 02:20" | Nada | Dia em que o passo 1 demora, o 2 roda sobre dado incompleto. Antipadrão |
| **Cadeia (chain)** do agendador | Passos e regras declarados; o agendador decide o que dispara | Fluxo com desvios e passos paralelos, tudo dentro do banco | Mais objetos; depuração menos óbvia; privilégios extras |
| **Orquestrador externo** | Airflow, Control-M, Rundeck, cron + script, pipeline de CI | Fluxo que atravessa sistemas | Mais uma peça de infraestrutura |

## Como uma cadeia funciona

```mermaid
flowchart LR
    I((início)) --> E[EXTRAIR]
    E -- SUCCEEDED --> V[VALIDAR]
    V -- SUCCEEDED --> C[CARREGAR]
    C -- COMPLETED --> F((END))
    E -- FAILED --> A[AVISAR]
    V -- FAILED --> A
    C -- FAILED --> A
    A -- COMPLETED --> FE((END 20910))
```

- **Passo** (`DEFINE_CHAIN_STEP`): aponta para um program (ou para outra cadeia, ou para um evento).
- **Regra** (`DEFINE_CHAIN_RULE`): condição sobre o estado dos passos (`SUCCEEDED`, `FAILED`, `COMPLETED`, `STOPPED`, ou `TRUE` para o início) e uma ação (`START passo1, passo2` ou `END [código]`). Vários passos na mesma ação rodam em paralelo.
- **Job** do tipo `CHAIN`: o que de fato dispara a cadeia, com horário ou manualmente.
- `COMPLETED` = terminou, com sucesso ou falha. Útil para regras de "fim de qualquer jeito".

O script [02-cadeias-e-dependencias.sql](02-cadeias-e-dependencias.sql) monta exatamente o fluxo acima, com o passo VALIDAR falhando de propósito.

## O que o teste mostrou

- **Privilégios**: `CREATE_CHAIN` falhou com ORA-01031 para um usuário com `CREATE JOB` (**Testado**, 21c e 26ai). Cadeias usam o Rules Engine por baixo e exigem `CREATE RULE`, `CREATE RULE SET` e `CREATE EVALUATION CONTEXT`, concedidos com `DBMS_RULE_ADM.GRANT_SYSTEM_PRIVILEGE` ([00-preparar-dba.sql](00-preparar-dba.sql)).
- **Status final enganoso**: com a regra de fim `AVISAR COMPLETED → END`, o job da cadeia terminou **`SUCCEEDED`** embora um passo tenha falhado. Com `END 20910`, terminou `FAILED` com `ERROR# = 20910` (**Testado**). Sem o código no `END` do caminho de erro, qualquer monitoramento que olhe só o status do job da cadeia acha que deu tudo certo — a mesma falha silenciosa de [01](01-scheduler-em-producao.md), em outra forma.
- **Histórico por passo**: `USER_SCHEDULER_JOB_RUN_DETAILS` tem uma linha por passo (`JOB_SUBNAME` = nome do passo) e uma para a cadeia (sem subnome); `ADDITIONAL_INFO` traz `CHAIN_LOG_ID` e `STEP_NAME`, que ligam as linhas de uma mesma execução.
- **Limpeza**: `DROP_CHAIN(..., force => TRUE)` removeu passos e regras sem deixar objetos no schema (**Testado**); os programs são removidos à parte.

## Operar uma cadeia em execução

| Rotina / visão | Para |
|---|---|
| `USER_SCHEDULER_RUNNING_CHAINS` | Estado de cada passo da execução corrente |
| `DBMS_SCHEDULER.ALTER_RUNNING_CHAIN` | Marcar um passo como `SUCCEEDED` depois de corrigir à mão e deixar a cadeia seguir |
| `DBMS_SCHEDULER.RUN_CHAIN` | Iniciar uma cadeia a partir de passos escolhidos (retomada do meio) |
| `evaluation_interval` (atributo da cadeia) | Reavaliar regras periodicamente, além de ao fim de cada passo |

Uma cadeia sem regra que leve a `END` em algum caminho fica parada (`CHAIN_STALLED`) esperando para sempre. Toda combinação de sucesso e falha precisa terminar em `END`.

## Quando um orquestrador externo é melhor

**Recomendação**, não regra:

| Critério | Cadeia no banco | Orquestrador externo |
|---|---|---|
| Todos os passos são SQL/PL/SQL no mesmo banco | Natural | Exagero |
| Passos em outros bancos, APIs, arquivos em outros servidores | Possível (jobs externos, credenciais), mas frágil | Natural |
| Equipe de dados já usa Airflow/similar | Mais um lugar para olhar | Visibilidade única |
| Reprocessar um intervalo de datas (backfill) | Código próprio | Recurso pronto em várias ferramentas |
| Versionar o fluxo como código | DDL de cadeia em script | Arquivo do orquestrador em Git |
| Banco sem acesso de DBA para os grants | Bloqueia | Indiferente |

O meio-termo frequente: o orquestrador externo chama **uma procedure por passo** no banco (ou um job do banco via `RUN_JOB`), e a lógica de dados fica no banco, testável. O fluxo fica fora; o trabalho fica dentro.

## Armadilhas

- Passos que se pisam: dois passos paralelos atualizando a mesma tabela podem travar um ao outro ([locks](../06-dml-e-transacoes/08-locks.md)).
- Retomar uma cadeia do meio só é seguro se os passos forem idempotentes ([01](01-scheduler-em-producao.md), [carga idempotente](04-padroes-etl-elt.md)).
- O nome dos passos nas condições é sem aspas e em maiúsculas; o agendador normaliza a ação para `START "PASSO"`.

## Documentação oficial

- [Database Administrator's Guide — Creating and Managing Job Chains](https://docs.oracle.com/en/database/oracle/oracle-database/19/admin/creating-and-managing-job-chains.html)
- [PL/SQL Packages and Types Reference — DBMS_SCHEDULER](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SCHEDULER.html)
- [PL/SQL Packages and Types Reference — DBMS_RULE_ADM](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_RULE_ADM.html)

## Veja também

- [DBMS_SCHEDULER em produção](01-scheduler-em-producao.md)
- [Padrões de ETL e ELT](04-padroes-etl-elt.md)
- [Padrões de integração](../18-integracoes/09-padroes-de-integracao.md)
- [Playbook 07 — erro em procedure, trigger ou job](../playbooks/07-erro-procedure-trigger-job.md)
- [Kit: jobs e falhas](../kit/sql/10-jobs-e-falhas.sql)
