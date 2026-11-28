# Debugging de PL/SQL

Depurar código de banco é diferente de depurar uma aplicação: o código roda **no servidor**, muitas vezes chamado por outro sistema, às vezes dentro de um job sem ninguém olhando, e o erro pode depender dos dados daquele momento. As ferramentas, da mais barata para a mais cara:

| Ferramenta | Pergunta que responde | Custo / requisito |
|---|---|---|
| Ler a pilha do erro (`ORA-06512`) | Onde quebrou | Nenhum ([rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md)) |
| `PLSQL_WARNINGS` | Há algo suspeito no código antes de rodar? | Nenhum |
| Reproduzir com os dados do caso | É o código ou o dado? | Acesso aos dados; disciplina |
| Instrumentação e log | O que ele estava fazendo, com que valores | Código prévio ([instrumentação](03-instrumentacao.md)) |
| Compilação condicional | Mostrar diagnóstico só quando pedido, sem custo em produção | Recompilar com flag |
| Debugger (SQL Developer, DataGrip) | Passo a passo, variáveis, breakpoints | `DEBUG CONNECT SESSION`; não em produção |
| Profiler (`DBMS_HPROF`) | Onde o **tempo** está indo | Grant de `EXECUTE` por SYS |

## Método antes de ferramenta

1. **Reproduza** com o menor caso possível: o id do pedido, a data, o usuário. Se não reproduz, compare o ambiente (dados, parâmetros NLS, versão do objeto: ver [comparação entre ambientes](10-comparacao-de-ambientes-e-checklist.md)).
2. **Leia a pilha inteira.** A primeira linha é o erro; as `ORA-06512` mostram o caminho, de baixo (quem chamou primeiro) para cima.
3. **Confira a versão do código**: `USER_OBJECTS.LAST_DDL_TIME` e `USER_SOURCE` dizem o que está compilado, não o que está no seu editor. "Funcionava ontem" muitas vezes é "alguém recompilou hoje".
4. **Uma hipótese por vez**, testada com uma consulta ou um bloco que a confirme ou derrube.

O [playbook de erro em procedure, trigger e job](../playbooks/07-erro-procedure-trigger-job.md) organiza esse roteiro para o caso de produção.

## Avisos de compilação

```sql
ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL', 'DISABLE:05018';
```

Depois de compilar, os avisos ficam em `USER_ERRORS` com `ATTRIBUTE = 'WARNING'`. Os que mais pegam bug real (**Testado** em 21c e 26ai):

| Aviso | Significa | Por que importa |
|---|---|---|
| PLW-07204 | Conversão fora do tipo da coluna (`coluna_texto = 123`) | Conversão na coluna anula índice e dá ORA-01722 no primeiro dado com letra ([conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md)) |
| PLW-06002 | Código inalcançável | Geralmente um `RETURN` ou `EXIT` no lugar errado |
| PLW-06009 | `WHEN OTHERS` sem `RAISE` | Erro engolido ([tratamento de erros](02-tratamento-de-erros.md)) |
| PLW-05018 | Unidade sem `AUTHID` explícito | Ruído na maioria dos sistemas; desligue com `'DISABLE:05018'` se não for política da casa |

O parâmetro também pode ser fixado por objeto: `ALTER PROCEDURE p COMPILE PLSQL_WARNINGS = 'ENABLE:ALL' REUSE SETTINGS`.

## Compilação condicional

Código de diagnóstico que **existe só quando pedido**, sem `IF v_debug` avaliado em produção a cada linha:

```sql
$IF $$depurar $THEN
    DBMS_OUTPUT.PUT_LINE('[' || $$PLSQL_UNIT || ' linha ' || $$PLSQL_LINE || '] p_x=' || p_x);
$END
```

```sql
ALTER PROCEDURE tmp_calcula COMPILE PLSQL_CCFLAGS = 'depurar:TRUE' REUSE SETTINGS;
```

| Elemento | Uso |
|---|---|
| `$IF ... $THEN ... $ELSIF ... $ELSE ... $END` | Escolhe o código na compilação |
| `PLSQL_CCFLAGS = 'nome:valor, ...'` | Define `$$nome` (BOOLEAN, PLS_INTEGER ou NULL); fica gravado em `USER_PLSQL_OBJECT_SETTINGS` |
| `$$PLSQL_UNIT`, `$$PLSQL_LINE` | Unidade e linha atuais |
| `$$PLSQL_UNIT_OWNER`, `$$PLSQL_UNIT_TYPE` `[12.2+]` | Dono e tipo da unidade |
| `DBMS_DB_VERSION.VERSION`, `RELEASE`, `VER_LE_19`... | Versão do banco, para um código só servir a várias versões |
| `$ERROR 'mensagem' $END` | Falha a compilação com a mensagem: "exige 19c" em vez de um erro obscuro |
| `DBMS_PREPROCESSOR.PRINT_POST_PROCESSED_SOURCE` | Mostra o código que o compilador realmente viu |

**Testado**: `DBMS_DB_VERSION.VERSION` devolve 21 no 21c e **23** no 26ai (a release 26ai é numericamente 23.26). Código com `$IF DBMS_DB_VERSION.VERSION >= 23` pega 23ai e 26ai juntos.

Usos que valem: diagnóstico detalhado ligado numa recompilação de investigação; código que precisa compilar em 19c e em 23ai aproveitando recursos novos; asserções de desenvolvimento desligadas em produção. **Cuidado**: o objeto compilado com flag de depuração é **outro código**; lembre de recompilar sem ela (o script faz), ou o diagnóstico fica ligado em produção. Compare `PLSQL_CCFLAGS` entre ambientes.

## DBMS_OUTPUT: o que ele não é

- Só aparece **no fim da chamada**, para a sessão que executou e se o cliente pediu (`SET SERVEROUTPUT ON`). Num job ou numa chamada da aplicação, some.
- Linha acima de 32767 bytes: ORA-20000 (ORU-10028) (**Testado**).
- Buffer limitado pelo cliente (`SIZE UNLIMITED` no SQL*Plus).
- Não é log: para depurar algo que roda sem você olhando, use a [instrumentação](03-instrumentacao.md) ou o [log autônomo](../16-mini-projetos/04-log-e-auditoria/README.md).

## Debugger interativo

SQL Developer, extensão SQL Developer para VS Code e DataGrip depuram PL/SQL com breakpoints, passo a passo e inspeção de variáveis. Requisitos usuais:

- Privilégios `DEBUG CONNECT SESSION` e, para depurar objeto de outro schema, `DEBUG` no objeto (ou `DEBUG ANY PROCEDURE`).
- Objeto compilado para depuração (as ferramentas fazem isso: `COMPILE DEBUG`, ou compilam com `PLSQL_OPTIMIZE_LEVEL` baixo).
- O SQL Developer usa por padrão o protocolo DBMS_DEBUG_JDWP, em que o **banco conecta de volta** na máquina do desenvolvedor: firewall e ACL de rede (`DBMS_NETWORK_ACL_ADMIN`) costumam ser o obstáculo.

**Recomendação**: debugger só em desenvolvimento ou cópia. Em produção, um breakpoint segura travas e sessões. Os detalhes de configuração mudam por versão de ferramenta; consulte a documentação dela ([ferramentas](../21-ferramentas/README.md)). Não foi testado neste repositório (sem interface gráfica no laboratório).

## Profiler hierárquico: onde está o tempo

`DBMS_HPROF` mede o tempo gasto em cada subprograma e em cada SQL chamado por ele, com a árvore de quem chamou quem. A partir do 18c grava em tabelas, sem diretório no servidor:

```sql
EXEC DBMS_HPROF.CREATE_TABLES(force_it => TRUE)

DECLARE
    v_trace NUMBER;
BEGIN
    v_trace := DBMS_HPROF.START_PROFILING;
    minha_rotina;
    DBMS_HPROF.STOP_PROFILING;
    :v_run := DBMS_HPROF.ANALYZE(trace_id => v_trace, run_comment => 'teste');
END;
/
SELECT function, calls, function_elapsed_time, subtree_elapsed_time
  FROM dbmshp_function_info WHERE runid = :v_run ORDER BY 3 DESC;
```

Fatos verificados no laboratório (21c XE e 26ai Free):

- O usuário comum **não tem** `EXECUTE` em `DBMS_HPROF` (PLS-00201). O grant tem de ser dado por **SYS**: `SYSTEM` recebe ORA-00942 ao tentar, porque não tem `GRANT OPTION` sobre o pacote.
- `ANALYZE` tem várias sobrecargas: a **function** com `trace_id` devolve o `runid`; a **procedure** com `trace_id` e `report_clob` devolve um relatório HTML. Misturar os dois (function com `report_clob`) dá PLS-00306. Confira assinaturas assim em `ALL_ARGUMENTS`.
- Tempos em microssegundos. O SQL aparece como `__sql_fetch_lineN` / `__static_sql_exec_lineN`, com a linha.

Script completo, com limpeza das tabelas do profiler: [04-profiler-hprof.sql](04-profiler-hprof.sql) (manual, exige o grant). Alternativas: `DBMS_PROFILER` (por linha, mais antigo), `DBMS_PLSQL_CODE_COVERAGE` `[12.2+]` (cobertura de blocos, útil com testes), e, para SQL, o [plano real e as estatísticas](../11-performance/03-display-cursor.md).

## Exemplo executável

[04-debugging.sql](04-debugging.sql): avisos PLW-07204 e PLW-06002; procedure com diagnóstico em `$IF $$depurar`, ligada e desligada por `PLSQL_CCFLAGS`; código pós-processado; ramo por versão com `$ERROR`; limites do `DBMS_OUTPUT`. **Testado** em 21c XE e 26ai Free.

## Armadilhas

- Depurar no editor a versão errada do código: compare com `USER_SOURCE`.
- `DBMS_OUTPUT` dentro de laço de milhões de linhas: estoura memória do cliente e não ajuda.
- Esquecer a flag de depuração ligada: diagnóstico vazando dado na saída de produção.
- "Corrigir" o erro com `WHEN OTHERS THEN NULL` para a tela parar de reclamar: o erro continua, agora invisível.
- Reproduzir com dados diferentes dos do caso real e concluir que "não é o código".

## Documentação oficial

- [PL/SQL Language Reference — Conditional Compilation](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-language-fundamentals.html)
- [PL/SQL Language Reference — Compile-Time Warnings](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-error-handling.html)
- [PL/SQL Packages and Types Reference — DBMS_HPROF](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_HPROF.html)
- [PL/SQL Packages and Types Reference — DBMS_PREPROCESSOR](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_PREPROCESSOR.html)
- [Database Development Guide 19c (capítulo "Using the PL/SQL Hierarchical Profiler")](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/index.html)

## Veja também

- [Rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md)
- [Instrumentação e observabilidade](03-instrumentacao.md)
- [SQL lento dentro de PL/SQL](../11-performance/09-sql-lento-em-plsql.md)
- [Testes](05-testes.md)
- [Playbooks de investigação](../playbooks/README.md)
