-- =============================================================================
-- Kit    : Perfil das colunas de uma tabela — nulos, distintos, mínimo e máximo,
--          pelas estatísticas (barato) e medido de verdade (opcional)
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_TAB_COLUMNS, ALL_TAB_COL_STATISTICS; SELECT na tabela para medir
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :dono    dono da tabela (padrão: usuário conectado)
--   :tabela  tabela a perfilar (o padrão CLIENTES é do schema de exemplo)
--   :medir   'S' para medir lendo a tabela; 'N' (padrão) usa só estatísticas
-- Medir lê a tabela inteira uma vez por coluna: em tabela grande, rode fora do
-- horário de pico ou use uma cópia. Estatísticas podem estar velhas: confira
-- LAST_ANALYZED antes de concluir algo a partir delas.
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 200
SET SERVEROUTPUT ON SIZE UNLIMITED
COLUMN column_name FORMAT A30
COLUMN tipo        FORMAT A14
COLUMN minimo      FORMAT A24 TRUNCATED
COLUMN maximo      FORMAT A24 TRUNCATED
COLUMN histogram   FORMAT A15

VARIABLE dono   VARCHAR2(128)
VARIABLE tabela VARCHAR2(128)
VARIABLE medir  VARCHAR2(1)
EXEC :dono := USER
EXEC :tabela := 'CLIENTES'
EXEC :medir := 'N'

-- 1. Pelas estatísticas do otimizador (não lê a tabela).
-- LOW_VALUE/HIGH_VALUE ficam em formato interno; a conversão abaixo cobre NUMBER,
-- texto e DATE (só a data, sem hora). Valores de texto podem vir truncados nas
-- estatísticas, e NUM_DISTINCT pode ser estimado por amostragem.
SELECT c.column_name,
       c.data_type AS tipo,
       c.nullable,
       s.num_nulls,
       s.num_distinct,
       CASE
           WHEN s.low_value IS NULL THEN NULL
           WHEN c.data_type = 'NUMBER' THEN TO_CHAR(UTL_RAW.CAST_TO_NUMBER(s.low_value))
           WHEN c.data_type IN ('VARCHAR2', 'CHAR') THEN UTL_RAW.CAST_TO_VARCHAR2(s.low_value)
           WHEN c.data_type = 'DATE' THEN
               TO_CHAR(100 * (TO_NUMBER(SUBSTR(RAWTOHEX(s.low_value), 1, 2), 'XX') - 100)
                       + (TO_NUMBER(SUBSTR(RAWTOHEX(s.low_value), 3, 2), 'XX') - 100), 'FM0000') || '-' ||
               TO_CHAR(TO_NUMBER(SUBSTR(RAWTOHEX(s.low_value), 5, 2), 'XX'), 'FM00') || '-' ||
               TO_CHAR(TO_NUMBER(SUBSTR(RAWTOHEX(s.low_value), 7, 2), 'XX'), 'FM00')
       END AS minimo,
       CASE
           WHEN s.high_value IS NULL THEN NULL
           WHEN c.data_type = 'NUMBER' THEN TO_CHAR(UTL_RAW.CAST_TO_NUMBER(s.high_value))
           WHEN c.data_type IN ('VARCHAR2', 'CHAR') THEN UTL_RAW.CAST_TO_VARCHAR2(s.high_value)
           WHEN c.data_type = 'DATE' THEN
               TO_CHAR(100 * (TO_NUMBER(SUBSTR(RAWTOHEX(s.high_value), 1, 2), 'XX') - 100)
                       + (TO_NUMBER(SUBSTR(RAWTOHEX(s.high_value), 3, 2), 'XX') - 100), 'FM0000') || '-' ||
               TO_CHAR(TO_NUMBER(SUBSTR(RAWTOHEX(s.high_value), 5, 2), 'XX'), 'FM00') || '-' ||
               TO_CHAR(TO_NUMBER(SUBSTR(RAWTOHEX(s.high_value), 7, 2), 'XX'), 'FM00')
       END AS maximo,
       s.histogram,
       TO_CHAR(s.last_analyzed, 'YYYY-MM-DD') AS analisada
  FROM all_tab_columns c
  LEFT JOIN all_tab_col_statistics s
    ON s.owner       = c.owner
   AND s.table_name  = c.table_name
   AND s.column_name = c.column_name
 WHERE c.owner      = NVL(UPPER(:dono), USER)
   AND c.table_name = UPPER(:tabela)
 ORDER BY c.column_id;

-- 2. Medido (só com :medir = 'S'): uma consulta por coluna, nomes protegidos com
-- DBMS_ASSERT. Colunas LOB, LONG e de tipo objeto ficam de fora.
DECLARE
    v_dono   VARCHAR2(130) := DBMS_ASSERT.ENQUOTE_NAME(NVL(UPPER(:dono), USER), FALSE);
    v_tabela VARCHAR2(130) := DBMS_ASSERT.ENQUOTE_NAME(UPPER(:tabela), FALSE);
    v_total  NUMBER;
    v_preen  NUMBER;
    v_dist   NUMBER;
    v_min    VARCHAR2(100);
    v_max    VARCHAR2(100);
    v_col    VARCHAR2(130);
BEGIN
    IF NVL(UPPER(:medir), 'N') <> 'S' THEN
        DBMS_OUTPUT.PUT_LINE('Medição não pedida (:medir = ''S'' para medir).');
        RETURN;
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || v_dono || '.' || v_tabela INTO v_total;
    DBMS_OUTPUT.PUT_LINE(RPAD('coluna', 31) || LPAD('preenchidas', 12) || LPAD('nulas', 10)
                         || LPAD('distintas', 11) || '  mínimo | máximo');
    FOR c IN (SELECT column_name, data_type
                FROM all_tab_columns
               WHERE owner = NVL(UPPER(:dono), USER)
                 AND table_name = UPPER(:tabela)
                 AND data_type NOT IN ('CLOB', 'NCLOB', 'BLOB', 'BFILE', 'LONG', 'LONG RAW', 'XMLTYPE')
                 AND data_type_owner IS NULL
               ORDER BY column_id) LOOP
        v_col := DBMS_ASSERT.ENQUOTE_NAME(c.column_name, FALSE);
        EXECUTE IMMEDIATE
            'SELECT COUNT(' || v_col || '), COUNT(DISTINCT ' || v_col || '), '
            || 'SUBSTR(TO_CHAR(MIN(' || v_col || ')), 1, 40), SUBSTR(TO_CHAR(MAX(' || v_col || ')), 1, 40) '
            || 'FROM ' || v_dono || '.' || v_tabela
            INTO v_preen, v_dist, v_min, v_max;
        DBMS_OUTPUT.PUT_LINE(RPAD(c.column_name, 31) || LPAD(v_preen, 12) || LPAD(v_total - v_preen, 10)
                             || LPAD(v_dist, 11) || '  ' || v_min || ' | ' || v_max);
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('Total de linhas: ' || v_total);
END;
/

-- 3. Distribuição de uma coluna específica (troque STATUS e PEDIDOS): os valores mais
-- frequentes dizem mais sobre a semântica do que o nome da coluna.
--   SELECT status, COUNT(*), ROUND(RATIO_TO_REPORT(COUNT(*)) OVER () * 100, 1) AS pct
--     FROM pedidos GROUP BY status ORDER BY 2 DESC;
