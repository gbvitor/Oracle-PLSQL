-- =============================================================================
-- Kit    : SQL mais caros em memória (V$SQLAREA) — sem AWR, sem licença extra
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : V$SQLAREA, V$SQL (SELECT_CATALOG_ROLE ou SELECT ANY DICTIONARY)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :criterio  ELAPSED (padrão), CPU, GETS (leituras lógicas), DISK, EXEC
--   :schema    filtra pelo schema que fez o parse (vazio = todos)
--   :top       quantas linhas (padrão: 15)
-- V$SQLAREA tem uma linha por SQL (somando os cursores filhos), com o acumulado
-- desde que o SQL entrou na shared pool; o que saiu da memória sumiu daqui.
-- V$SQLSTATS é mais leve de consultar e retém as estatísticas por mais tempo, mas
-- não tem o schema que fez o parse (PARSING_SCHEMA_NAME) — por isso não é usada. Histórico por período é AWR/ASH, que exigem o
-- Diagnostics Pack (Enterprise Edition). Ver 11-performance/10-ferramentas.md.
-- =============================================================================

SET LINESIZE 240
SET PAGESIZE 200
COLUMN sql_id         FORMAT A14
COLUMN schema         FORMAT A14
COLUMN sql_text       FORMAT A70 TRUNCATED
COLUMN exemplo        FORMAT A70 TRUNCATED

VARIABLE criterio VARCHAR2(10)
VARIABLE schema   VARCHAR2(128)
VARIABLE top      NUMBER
EXEC :criterio := 'ELAPSED'
EXEC :schema := NULL
EXEC :top := 15

-- 1. Top N pelo critério escolhido, com médias por execução.
-- Um SQL rápido executado um milhão de vezes pode custar mais que um lento
-- executado uma vez: olhe o total E a média.
SELECT *
  FROM (SELECT s.sql_id,
               s.parsing_schema_name                            AS schema,
               s.executions                                     AS execucoes,
               ROUND(s.elapsed_time / 1e6, 1)                   AS tempo_total_s,
               ROUND(s.elapsed_time / 1e3 / NULLIF(s.executions, 0), 1) AS ms_por_exec,
               ROUND(s.cpu_time / 1e6, 1)                       AS cpu_s,
               s.buffer_gets                                    AS leituras_logicas,
               ROUND(s.buffer_gets / NULLIF(s.executions, 0))   AS leituras_por_exec,
               s.disk_reads                                     AS leituras_fisicas,
               ROUND(s.rows_processed / NULLIF(s.executions, 0), 1) AS linhas_por_exec,
               s.sql_text
          FROM v$sqlarea s
         WHERE (:schema IS NULL OR s.parsing_schema_name = UPPER(:schema))
           AND s.parsing_schema_name NOT IN ('SYS', 'SYSTEM')
         ORDER BY CASE UPPER(NVL(:criterio, 'ELAPSED'))
                      WHEN 'CPU'  THEN s.cpu_time
                      WHEN 'GETS' THEN s.buffer_gets
                      WHEN 'DISK' THEN s.disk_reads
                      WHEN 'EXEC' THEN s.executions
                      ELSE s.elapsed_time
                  END DESC)
 WHERE ROWNUM <= NVL(:top, 15);

-- 2. Mesmo SQL repetido com literais diferentes (sem bind variable): muitos
-- cursores com o mesmo FORCE_MATCHING_SIGNATURE. Cada um é um hard parse.
-- Ver 11-performance/07-bind-variables.md.
SELECT *
  FROM (SELECT s.force_matching_signature,
               COUNT(*)            AS cursores,
               SUM(s.executions)   AS execucoes,
               MIN(s.sql_id)       AS sql_id_exemplo,
               MIN(s.parsing_schema_name) AS schema,
               MIN(SUBSTR(s.sql_text, 1, 200)) AS exemplo
          FROM v$sqlarea s
         WHERE s.force_matching_signature <> 0
           AND (:schema IS NULL OR s.parsing_schema_name = UPPER(:schema))
           AND s.parsing_schema_name NOT IN ('SYS', 'SYSTEM')
         GROUP BY s.force_matching_signature
        HAVING COUNT(*) >= 5
         ORDER BY cursores DESC)
 WHERE ROWNUM <= NVL(:top, 15);

-- 3. Planos diferentes para o mesmo SQL (possível instabilidade de plano).
SELECT sql_id, COUNT(DISTINCT plan_hash_value) AS planos, SUM(executions) AS execucoes,
       ROUND(MIN(elapsed_time / NULLIF(executions, 0)) / 1e3, 1) AS melhor_ms,
       ROUND(MAX(elapsed_time / NULLIF(executions, 0)) / 1e3, 1) AS pior_ms
  FROM v$sql
 WHERE (:schema IS NULL OR parsing_schema_name = UPPER(:schema))
   AND parsing_schema_name NOT IN ('SYS', 'SYSTEM')
 GROUP BY sql_id
HAVING COUNT(DISTINCT plan_hash_value) > 1
 ORDER BY planos DESC, execucoes DESC
 FETCH FIRST 15 ROWS ONLY;

-- Próximo passo para um sql_id: o plano realmente usado, com estatísticas de execução:
--   SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR('sql_id', NULL, 'ALLSTATS LAST'));
-- (ALLSTATS LAST exige STATISTICS_LEVEL = ALL ou o hint GATHER_PLAN_STATISTICS na execução.)
