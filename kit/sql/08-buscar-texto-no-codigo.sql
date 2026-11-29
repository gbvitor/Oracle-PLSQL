-- =============================================================================
-- Kit    : Buscar texto no código armazenado, com linhas de contexto; também em
--          views e jobs
-- Seção  : kit/sql
-- Versão : 19c (ALL_VIEWS.TEXT_VC exige 12c+)
-- Requer : ALL_SOURCE, ALL_VIEWS, ALL_SCHEDULER_JOBS, ALL_USERS
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :termo     texto procurado (sem diferenciar maiúsculas; sem curingas)
--   :dono      schema (padrão: usuário conectado); '%' = todos os de aplicação
--   :contexto  linhas antes e depois de cada ocorrência (padrão: 2)
-- Casos de uso: quem grava nesta coluna? quem chama esta procedure? onde está
-- esta mensagem de erro? onde se usa este código de status?
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 500
COLUMN objeto FORMAT A50
COLUMN m      FORMAT A2
COLUMN texto  FORMAT A140 TRUNCATED

VARIABLE dono     VARCHAR2(128)
VARIABLE termo    VARCHAR2(200)
VARIABLE contexto NUMBER
EXEC :dono := USER
EXEC :termo := 'UPDATE PEDIDOS'
EXEC :contexto := 2

-- 1. Resumo: em quais objetos o termo aparece, e quantas vezes.
-- Esperado (schema de exemplo, sem código): vazio.
SELECT s.owner || '.' || s.name || ' (' || s.type || ')' AS objeto,
       COUNT(*)    AS ocorrencias,
       MIN(s.line) AS primeira_linha
  FROM all_source s
  JOIN all_users u
    ON u.username = s.owner
   AND u.oracle_maintained = 'N'
 WHERE s.owner LIKE NVL(UPPER(:dono), USER)
   AND UPPER(s.text) LIKE '%' || UPPER(:termo) || '%'
 GROUP BY s.owner, s.name, s.type
 ORDER BY s.owner, s.name, s.type;

-- 2. Cada ocorrência com :contexto linhas em volta; ">>" marca a linha encontrada.
-- O termo é procurado linha a linha: um comando quebrado em duas linhas
-- ("UPDATE" numa, "PEDIDOS" na outra) não é encontrado; procure por partes.
WITH achados AS (
    SELECT s.owner, s.name, s.type, s.line
      FROM all_source s
      JOIN all_users u
        ON u.username = s.owner
       AND u.oracle_maintained = 'N'
     WHERE s.owner LIKE NVL(UPPER(:dono), USER)
       AND UPPER(s.text) LIKE '%' || UPPER(:termo) || '%'
)
SELECT DISTINCT
       s.owner || '.' || s.name || ' (' || s.type || ')' AS objeto,
       s.line,
       CASE WHEN UPPER(s.text) LIKE '%' || UPPER(:termo) || '%' THEN '>>' END AS m,
       RTRIM(REPLACE(s.text, CHR(10))) AS texto
  FROM all_source s
  JOIN achados a
    ON a.owner = s.owner
   AND a.name  = s.name
   AND a.type  = s.type
   AND s.line BETWEEN a.line - NVL(:contexto, 2) AND a.line + NVL(:contexto, 2)
 ORDER BY objeto, s.line;

-- 3. Views cujo texto contém o termo. TEXT_VC traz só os primeiros 4000 caracteres;
-- view maior pode ter o termo depois disso (use DBMS_METADATA.GET_DDL para conferir).
SELECT v.owner || '.' || v.view_name AS objeto, v.text_length
  FROM all_views v
  JOIN all_users u
    ON u.username = v.owner
   AND u.oracle_maintained = 'N'
 WHERE v.owner LIKE NVL(UPPER(:dono), USER)
   AND UPPER(v.text_vc) LIKE '%' || UPPER(:termo) || '%'
 ORDER BY 1;

-- 4. Jobs do scheduler cuja ação contém o termo.
SELECT j.owner || '.' || j.job_name AS objeto, j.job_type, j.enabled,
       SUBSTR(j.job_action, 1, 140) AS texto
  FROM all_scheduler_jobs j
 WHERE j.owner LIKE NVL(UPPER(:dono), USER)
   AND UPPER(j.job_action) LIKE '%' || UPPER(:termo) || '%'
 ORDER BY 1;

-- Fora do alcance deste script: código de aplicação (Java, BeanShell, relatórios),
-- consultas de materialized views (ALL_MVIEWS.QUERY é LONG) e código wrapped
-- (ALL_SOURCE mostra o texto ofuscado).
