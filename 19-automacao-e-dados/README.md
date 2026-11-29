# 19 — Automação, ETL e dados analíticos

Para quem precisa que o banco trabalhe sozinho e entregue dados confiáveis: jobs que rodam de madrugada, cargas de arquivos e de outros sistemas, resumos para painel, relatórios e exportações agendadas. O foco é o que separa o exemplo de livro do processo de produção — idempotência, retomada, reconciliação, falha visível — com cada comportamento importante **testado** no Oracle 21c XE e no 26ai Free.

Pré-requisitos: [DBMS_SCHEDULER básico](../13-administracao/08-dbms-scheduler.md), [MERGE](../06-dml-e-transacoes/05-merge.md), [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md) e [GROUP BY com ROLLUP](../02-clausulas/04-group-by.md).

## Preparação

[Cadeias](02-cadeias-e-dependencias.md), [carga de arquivos](03-carga-de-arquivos.md) e [automação de relatórios](08-automacao-de-relatorios.md) precisam de privilégios que o usuário de estudo não tem: rode [00-preparar-dba.sql](00-preparar-dba.sql) como SYSTEM (cria o `DIRECTORY dir_carga` e concede os privilégios do Rules Engine). Para desfazer, [99-limpar-dba.sql](99-limpar-dba.sql). No FreeSQL, esses três ficam só na leitura.

| # | Tópico | Conteúdo | Script |
|---|---|---|---|
| 01 | [DBMS_SCHEDULER em produção](01-scheduler-em-producao.md) | Program, schedule nomeado, job class; rotina idempotente com controle de execução; job que falha em silêncio; `max_failures` → BROKEN, `max_runs` → COMPLETED; `logging_level`; painel de saúde | [sql](01-scheduler-em-producao.sql) |
| 02 | [Cadeias e dependências](02-cadeias-e-dependencias.md) | Chains: passos, regras, desvio por falha, `END` com código; privilégios do Rules Engine; quando usar um orquestrador externo | [sql](02-cadeias-e-dependencias.sql) |
| 03 | [Carga de arquivos](03-carga-de-arquivos.md) | External table tipada × crua, bad/log file, NLS ignorado pelo driver, `EXTERNAL MODIFY`, inline external; SQL*Loader com control file e códigos de saída | [sql](03-carga-de-arquivos.sql), [sqlldr/](sqlldr/README.md) |
| 04 | [Padrões de ETL e ELT](04-padroes-etl-elt.md) | Pipeline completo: marca d'água, lote, `INSERT FIRST` com validação, `MERGE` idempotente, reconciliação, reprocessamento; carga direta e ORA-12838; troca de partição | [sql](04-padroes-etl-elt.sql) |
| 05 | [Processamento paralelo](05-processamento-paralelo.md) | `DBMS_PARALLEL_EXECUTE` por número e por ROWID, falha num chunk e `RESUME_TASK`; parallel DML (EE); quando paralelo atrapalha | [sql](05-processamento-paralelo.sql) |
| 06 | [Modelagem analítica e BI](06-modelagem-analitica-e-bi.md) | Star schema sobre o schema de exemplo, view de consumo como contrato, medidas não aditivas, MV de painel e `atomic_refresh`, boas práticas com ferramentas de BI | [sql](06-modelagem-analitica-e-bi.sql) |
| 07 | [Relatórios (JasperReports e afins)](07-relatorios.md) | SQL como contrato, `$P{}` × `$P!{}` × `$X{}`, faixa de data semiaberta, bind TIMESTAMP contra coluna DATE, subrelatório N+1, testar fora da ferramenta | [sql](07-relatorios.sql) |
| 08 | [Automação de relatórios e exportações](08-automacao-de-relatorios.md) | Dentro × fora do banco, nome temporário e renomeação, idempotência, conferência do arquivo, e-mail com `UTL_SMTP`/`UTL_MAIL` | [sql](08-automacao-de-relatorios.sql) |

## Achados dos testes

Comportamentos que surpreendem e que os scripts demonstram:

- Job com `WHEN OTHERS THEN NULL` termina **SUCCEEDED** ([01](01-scheduler-em-producao.md)).
- Cadeia com um passo `FAILED` termina **SUCCEEDED** se a regra de fim não tiver código de erro ([02](02-cadeias-e-dependencias.md)).
- External table tipada **ignorou o `NLS_NUMERIC_CHARACTERS` da sessão** e rejeitou todos os números com vírgula decimal ([03](03-carga-de-arquivos.md)).
- `sqlldr` com `APPEND` rodado duas vezes duplica as linhas ([03](sqlldr/README.md)).
- Leitura da tabela logo após `INSERT /*+ APPEND */`: ORA-12838 no 21c, permitida no 26ai ([04](04-padroes-etl-elt.md)).
- Contagem distinta por grupo não soma ao total do ano: 8 + 11 pedidos por categoria, 15 no ano ([06](06-modelagem-analitica-e-bi.md)).
- Bind `TIMESTAMP` contra coluna `DATE` converte a coluna (`INTERNAL_FUNCTION`) ([07](07-relatorios.md)).

## Ferramentas relacionadas

- [Kit: jobs e falhas](../kit/sql/10-jobs-e-falhas.sql) — painel de jobs de qualquer schema
- [Playbook 07 — erro em procedure, trigger ou job](../playbooks/07-erro-procedure-trigger-job.md)
- [Playbook 03 — divergência de dados](../playbooks/03-divergencia-de-dados.md) — reconciliação depois do fato
- [18 — Integrações](../18-integracoes/README.md) — outbox, filas, scripts externos

Continua em [20 — Engenharia de software](../20-engenharia-de-software/README.md).
