-- =============================================================================
-- Kit    : Jobs — o que está agendado, o que está rodando, o que falhou e por quê
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_SCHEDULER_JOBS, ALL_SCHEDULER_RUNNING_JOBS,
--          ALL_SCHEDULER_JOB_RUN_DETAILS; DBA_JOBS (consulta 5) exige
--          SELECT ANY DICTIONARY ou SELECT_CATALOG_ROLE
-- Teste  : automatico — saída lista erros como dado
-- Validado: consultas originais em 21c XE e 26ai Free (2026-11-28);
--           formatação CSV da consulta 3 pendente de execução integrada
--
-- Somente leitura. Parâmetros:
--   :dono  dono dos jobs (padrão: usuário conectado); '%' = todos os visíveis
--   :dias  janela do histórico de execuções (padrão: 7)
-- O histórico depende do LOGGING_LEVEL da classe do job e é expurgado pelo
-- próprio scheduler (LOG_HISTORY, 30 dias por padrão): falha antiga pode não estar mais lá.
-- O contrário também acontece: o histórico NÃO é apagado com DROP USER (testado no
-- 21c); um usuário recriado com o mesmo nome herda as execuções antigas. Para limpar:
-- DBMS_SCHEDULER.PURGE_LOG (exige MANAGE SCHEDULER).
-- =============================================================================

SET LINESIZE 230
SET PAGESIZE 200
COLUMN owner           FORMAT A14
COLUMN job_name        FORMAT A30
COLUMN state           FORMAT A10
COLUMN proxima         FORMAT A17
COLUMN ultima          FORMAT A17
COLUMN status          FORMAT A10
COLUMN erro            FORMAT A80 WORD_WRAPPED
COLUMN what            FORMAT A60 TRUNCATED

VARIABLE dono VARCHAR2(128)
VARIABLE dias NUMBER
EXEC :dono := USER
EXEC :dias := 7

-- 1. Situação de cada job: ligado, estado, última e próxima execução, falhas.
-- Atenção a: ENABLED = FALSE inesperado, STATE = BROKEN, FAILURE_COUNT subindo,
-- NEXT_RUN_DATE no passado (o job deveria ter rodado e não rodou).
SELECT j.owner,
       j.job_name,
       j.enabled,
       j.state,
       TO_CHAR(j.last_start_date, 'YYYY-MM-DD HH24:MI') AS ultima,
       j.last_run_duration,
       TO_CHAR(j.next_run_date, 'YYYY-MM-DD HH24:MI')   AS proxima,
       j.run_count,
       j.failure_count,
       j.max_failures
  FROM all_scheduler_jobs j
 WHERE j.owner LIKE NVL(UPPER(:dono), USER)
 ORDER BY j.failure_count DESC, j.owner, j.job_name;

-- 2. O que está rodando agora, há quanto tempo e em qual sessão.
SELECT r.owner, r.job_name, r.session_id, r.elapsed_time, r.cpu_used
  FROM all_scheduler_running_jobs r
 WHERE r.owner LIKE NVL(UPPER(:dono), USER)
 ORDER BY r.elapsed_time DESC;

-- 3. Execuções com problema nos últimos :dias dias, com a mensagem de erro.
-- ERROR# é o código ORA; ERRORS traz a pilha de erro gravada pelo scheduler, e
-- ADDITIONAL_INFO complementa (por exemplo, o motivo de STOPPED).
-- SQL*Plus: CSV com aspas e quebras representadas por | mantém cada mensagem
-- histórica em uma linha de dados, distinta de um diagnóstico ORA do cliente.
SET MARKUP CSV ON QUOTE ON
SELECT d.owner,
       d.job_name,
       TO_CHAR(d.actual_start_date, 'YYYY-MM-DD HH24:MI:SS') AS inicio,
       d.run_duration,
       d.status,
       d.error#,
       REPLACE(REPLACE(NVL(d.errors, d.additional_info), CHR(13), ' '),
               CHR(10), ' | ') AS erro
  FROM all_scheduler_job_run_details d
 WHERE d.owner LIKE NVL(UPPER(:dono), USER)
   AND d.status <> 'SUCCEEDED'
   AND d.log_date >= SYSTIMESTAMP - NUMTODSINTERVAL(NVL(:dias, 7), 'DAY')
 ORDER BY d.log_date DESC;
SET MARKUP CSV OFF

-- 4. Resumo por job na janela: execuções, falhas, duração média e máxima.
-- Duração crescendo dia após dia costuma ser volume crescendo ou plano piorando.
SELECT d.owner,
       d.job_name,
       COUNT(*)                                                 AS execucoes,
       SUM(CASE WHEN d.status <> 'SUCCEEDED' THEN 1 ELSE 0 END) AS falhas,
       ROUND(AVG(EXTRACT(DAY FROM d.run_duration) * 86400
               + EXTRACT(HOUR FROM d.run_duration) * 3600
               + EXTRACT(MINUTE FROM d.run_duration) * 60
               + EXTRACT(SECOND FROM d.run_duration)))         AS media_s,
       ROUND(MAX(EXTRACT(DAY FROM d.run_duration) * 86400
               + EXTRACT(HOUR FROM d.run_duration) * 3600
               + EXTRACT(MINUTE FROM d.run_duration) * 60
               + EXTRACT(SECOND FROM d.run_duration)))         AS maximo_s
  FROM all_scheduler_job_run_details d
 WHERE d.owner LIKE NVL(UPPER(:dono), USER)
   AND d.log_date >= SYSTIMESTAMP - NUMTODSINTERVAL(NVL(:dias, 7), 'DAY')
 GROUP BY d.owner, d.job_name
 ORDER BY falhas DESC, maximo_s DESC NULLS LAST;

-- 5. Jobs legados (DBMS_JOB). No 19c, jobs criados por DBMS_JOB são executados
-- pelo scheduler e também aparecem nas consultas acima com nome DBMS_JOB$_<n>.
-- BROKEN = 'Y' e FAILURES > 0 são os sinais de problema.
SELECT j.job, j.schema_user, j.broken, j.failures,
       TO_CHAR(j.last_date, 'YYYY-MM-DD HH24:MI') AS ultima,
       TO_CHAR(j.next_date, 'YYYY-MM-DD HH24:MI') AS proxima,
       j.interval, j.what
  FROM dba_jobs j
 WHERE j.schema_user LIKE NVL(UPPER(:dono), USER)
 ORDER BY j.failures DESC NULLS LAST, j.job;
