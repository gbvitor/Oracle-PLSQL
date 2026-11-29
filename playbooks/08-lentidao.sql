-- =============================================================================
-- Playbook: 08 — Consulta ou processo lento: medir antes de mexer, plano real
--           com estatísticas de execução, conversão implícita que desliga o
--           índice e N+1 vindo da aplicação, visto em V$SQL
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : usuário de estudo com SELECT ANY DICTIONARY (00-ambiente), ~10 MB
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Os detalhes de cada técnica estão na seção 11-performance; aqui está a
-- sequência de investigação. Não usa AWR/ASH (exigem Diagnostics Pack).
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 200
SET SERVEROUTPUT OFF
COLUMN plan_table_output FORMAT A160
COLUMN texto             FORMAT A50 TRUNCATED

CREATE TABLE tmp_pb08_documentos (
    id_documento NUMBER(8)    CONSTRAINT pk_tmp_pb08_doc PRIMARY KEY,
    codigo_ext   VARCHAR2(12) NOT NULL,
    id_cliente   NUMBER(6)    NOT NULL,
    emitido_em   DATE         NOT NULL,
    valor        NUMBER(12,2) NOT NULL
);

INSERT /*+ APPEND */ INTO tmp_pb08_documentos
SELECT LEVEL, TO_CHAR(500000 + LEVEL), MOD(LEVEL, 12) + 1,
       DATE '2025-01-01' + MOD(LEVEL, 600) + MOD(LEVEL, 97) / 97,
       MOD(LEVEL * 7, 1000) + 0.5
  FROM dual CONNECT BY LEVEL <= 100000;
COMMIT;

CREATE INDEX tmp_pb08_ix_codigo  ON tmp_pb08_documentos (codigo_ext);
CREATE INDEX tmp_pb08_ix_emitido ON tmp_pb08_documentos (emitido_em);
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'TMP_PB08_DOCUMENTOS')

-- -----------------------------------------------------------------------------
-- 1. A consulta "lenta", como veio da aplicação: código comparado com número.
--    gather_plan_statistics faz o Oracle medir linhas e buffers de cada passo.
-- -----------------------------------------------------------------------------
SELECT /*+ gather_plan_statistics */ id_documento, valor
  FROM tmp_pb08_documentos
 WHERE codigo_ext = 512345;

-- Plano REAL da última execução, com estimado (E-Rows) × real (A-Rows) e Buffers.
-- Esperado: TABLE ACCESS FULL; em Predicate Information,
--           filter(TO_NUMBER("CODIGO_EXT")=512345): a conversão implícita está
--           na COLUNA, por isso o índice não serve. Buffers na casa das centenas.
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));

-- 2. A mesma consulta com o tipo certo.
SELECT /*+ gather_plan_statistics */ id_documento, valor
  FROM tmp_pb08_documentos
 WHERE codigo_ext = '512345';

-- Esperado: INDEX RANGE SCAN em TMP_PB08_IX_CODIGO, Buffers de um dígito
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));

-- -----------------------------------------------------------------------------
-- 3. Medir em V$SQL: o "antes e depois" em números, não em impressão.
--    buffer_gets / executions é a medida mais estável entre execuções.
-- Esperado: ~460 buffers por execução com número × 4 com texto (Testado 21c e 26ai)
-- -----------------------------------------------------------------------------
SELECT sql_id, executions, buffer_gets,
       ROUND(buffer_gets / NULLIF(executions, 0)) AS buffers_por_exec,
       ROUND(elapsed_time / NULLIF(executions, 0)) AS microsseg_por_exec,
       SUBSTR(sql_text, 1, 50) AS texto
  FROM v$sql
 WHERE sql_text LIKE 'SELECT /*+ gather_plan_statistics */ id_documento, valor%'
   AND parsing_schema_name = USER
 ORDER BY buffers_por_exec DESC;

-- -----------------------------------------------------------------------------
-- 4. N+1: o processo é lento porque faz uma consulta por linha. Simulação de
--    uma tela/relatório que, para cada cliente, busca o total separado.
-- -----------------------------------------------------------------------------
DECLARE
    v_total NUMBER;
BEGIN
    FOR c IN (SELECT LEVEL AS id_cliente FROM dual CONNECT BY LEVEL <= 12) LOOP
        FOR d IN (SELECT id_documento FROM tmp_pb08_documentos
                   WHERE id_cliente = c.id_cliente AND ROWNUM <= 50) LOOP
            SELECT valor INTO v_total FROM tmp_pb08_documentos WHERE id_documento = d.id_documento;
        END LOOP;
    END LOOP;
END;
/

-- O sinal em V$SQL: um comando simples com muitas execuções e ~1 linha por execução.
-- Esperado: o SELECT VALOR ... WHERE ID_DOCUMENTO = :B1 com 600 execuções,
--           rows_por_exec = 1
SELECT sql_id, executions, rows_processed,
       ROUND(rows_processed / NULLIF(executions, 0), 1) AS rows_por_exec,
       SUBSTR(sql_text, 1, 50) AS texto
  FROM v$sql
 WHERE parsing_schema_name = USER
   AND UPPER(sql_text) LIKE '%TMP_PB08_DOCUMENTOS%'
   AND executions >= 100
 ORDER BY executions DESC;

-- A correção do N+1 é uma consulta só, com join e agregação.
-- Esperado: 12 linhas, uma por cliente
SELECT id_cliente, COUNT(*) AS documentos, SUM(valor) AS total
  FROM tmp_pb08_documentos
 GROUP BY id_cliente
 ORDER BY id_cliente;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb08_documentos PURGE;
SET SERVEROUTPUT ON SIZE UNLIMITED
