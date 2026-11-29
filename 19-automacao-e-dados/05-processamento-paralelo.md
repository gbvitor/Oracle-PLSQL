# Processamento paralelo

## Duas coisas diferentes com o mesmo nome

| | `DBMS_PARALLEL_EXECUTE` | Execução paralela (parallel query / DML) |
|---|---|---|
| O que é | Divide uma tabela em pedaços (*chunks*) e roda **o mesmo comando** em cada pedaço, por jobs do agendador | Um único comando SQL executado por vários processos escravos (*PX servers*) |
| Transação | **Uma por chunk**: cada pedaço tem seu `COMMIT` | Uma só, do comando inteiro |
| Falha | Só o chunk falha; os outros ficam gravados; `RESUME_TASK` retoma | O comando inteiro é desfeito |
| Licença | Todas as edições (usa o agendador) | **Enterprise Edition** (a Standard Edition não tem parallel query/DML) |
| Bom para | Atualizar milhões de linhas sem segurar undo e lock por horas; reprocessar com retomada | Consultas e cargas de grande volume em DW, com CPU e I/O sobrando |

## DBMS_PARALLEL_EXECUTE

```sql
DBMS_PARALLEL_EXECUTE.CREATE_TASK('AJUSTE');
DBMS_PARALLEL_EXECUTE.CREATE_CHUNKS_BY_NUMBER_COL('AJUSTE', USER, 'LANCAMENTOS', 'ID', 5000);
DBMS_PARALLEL_EXECUTE.RUN_TASK('AJUSTE',
    'UPDATE lancamentos SET valor_ajustado = valor * 1.1
      WHERE id BETWEEN :start_id AND :end_id AND valor_ajustado IS NULL',
    DBMS_SQL.NATIVE, parallel_level => 4);
```

| Forma de dividir | Rotina | Quando |
|---|---|---|
| Por ROWID | `CREATE_CHUNKS_BY_ROWID` (`by_row` = linhas ou blocos) | Padrão: divide pelos blocos físicos, independente da chave |
| Por coluna numérica | `CREATE_CHUNKS_BY_NUMBER_COL` | Chave numérica bem distribuída; os chunks são faixas iguais de valor, não de linhas |
| Por consulta | `CREATE_CHUNKS_BY_SQL` | Divisão de negócio: por empresa, por mês, por filial |

Os binds do comando têm nome fixo: `:start_id` e `:end_id`. Acompanhe por `USER_PARALLEL_EXECUTE_TASKS` (estado da tarefa) e `USER_PARALLEL_EXECUTE_CHUNKS` (estado, erro e faixa de cada chunk). Exige `CREATE JOB`.

### O que o teste mostrou

**Testado** (21c e 26ai, [05-processamento-paralelo.sql](05-processamento-paralelo.sql)): numa tabela de 20.000 linhas em 4 chunks, um valor inválido fez o chunk 3 violar uma `CHECK` (ORA-02290). A tarefa terminou `FINISHED_WITH_ERROR`; os outros três chunks ficaram **gravados** (15.000 linhas ajustadas). Depois de corrigir o dado, `RESUME_TASK` reprocessou só o chunk com erro e a tarefa terminou `FINISHED`, com as 20.000 linhas.

Duas consequências de desenho:

- **O comando precisa ser idempotente**: `AND valor_ajustado IS NULL` garante que um chunk reprocessado não aplica o ajuste duas vezes. Sem isso, `RESUME_TASK` depois de uma falha parcial dentro de um chunk (ou um reprocessamento manual) dobra o efeito.
- **Não há atomicidade global**: durante e depois de uma falha, parte da tabela está ajustada e parte não. Se o negócio não tolera esse estado intermediário visível, não é caso para esta ferramenta.

## Execução paralela (Enterprise Edition)

```sql
ALTER SESSION ENABLE PARALLEL DML;
INSERT /*+ APPEND PARALLEL(f, 4) */ INTO fato_vendas f SELECT /*+ PARALLEL(s, 4) */ * FROM stg_vendas s;
COMMIT;
```

- Parallel DML precisa ser habilitado na sessão; sem isso, só a parte de consulta é paralela.
- Depois de DML paralela, a sessão não lê a tabela antes do `COMMIT` (ORA-12838), como na carga direta.
- O grau efetivo depende de `PARALLEL_MAX_SERVERS`, do Resource Manager e da carga do servidor: o hint pede, o banco concede o que pode.

## Quando paralelo atrapalha

**Recomendação**: comece serial, meça, e só paralelize com motivo.

- **OLTP**: processos paralelos competem com os usuários pela mesma CPU e pelo mesmo disco. Um relatório paralelo às 10h deixa o sistema lento para todos.
- **Gargalo que não é CPU**: se o limite é I/O de disco, uma trava de linha ou uma sequence com cache pequeno, mais processos só aumentam a espera.
- **Volume pequeno**: o custo de coordenar os processos supera o ganho; tabelas de milhares de linhas não precisam de paralelo.
- **Contenção no mesmo bloco**: chunks que atualizam linhas vizinhas de índice (chave sequencial) disputam os mesmos blocos de índice.
- **Comando lento por plano ruim**: paralelizar um plano errado é fazer o trabalho errado mais depressa. Antes, [leia o plano](../11-performance/04-lendo-um-plano.md).

## Alternativas

- Um único `UPDATE`/`MERGE` set-based, serial, costuma bastar até dezenas de milhões de linhas, se undo e janela permitirem.
- `CREATE TABLE ... AS SELECT` com a regra aplicada + troca de nomes, em vez de atualizar tudo (sem undo do `UPDATE`).
- Commit por bloco com marcação de situação ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)), quando a lógica é por linha.

## Documentação oficial

- [PL/SQL Packages and Types Reference — DBMS_PARALLEL_EXECUTE](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_PARALLEL_EXECUTE.html)
- [VLDB and Partitioning Guide — Using Parallel Execution](https://docs.oracle.com/en/database/oracle/oracle-database/19/vldbg/parallel-exec-intro.html)
- [Database Licensing Information User Manual](https://docs.oracle.com/en/database/oracle/oracle-database/19/dblic/index.html)

## Veja também

- [Processamento em lote com commit por bloco](../15-casos-de-uso/11-processamento-em-lote.md)
- [BULK COLLECT e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md)
- [Padrões de ETL e ELT](04-padroes-etl-elt.md)
- [DBMS_SCHEDULER em produção](01-scheduler-em-producao.md) — os chunks rodam como jobs
- [Locks](../06-dml-e-transacoes/08-locks.md)
