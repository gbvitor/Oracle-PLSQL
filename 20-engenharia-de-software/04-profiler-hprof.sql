-- =============================================================================
-- Tópico : Profiler hierárquico (DBMS_HPROF) com dados em tabela
-- Seção  : 20-engenharia-de-software
-- Versão : 19c (START_PROFILING sem diretório e ANALYZE por trace_id: 18c+)
-- Requer : GRANT EXECUTE ON DBMS_HPROF concedido por SYS (SYSTEM não tem GRANT
--          OPTION sobre ele: ORA-00942). No PDB, como SYS:
--              GRANT EXECUTE ON dbms_hprof TO estudo;
-- Teste  : manual — exige grant feito por SYS
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28), com o grant
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN module   FORMAT A14
COLUMN function FORMAT A28

-- 1. Tabelas do profiler no próprio schema (DBMSHP_RUNS, DBMSHP_FUNCTION_INFO,
--    DBMSHP_PARENT_CHILD_INFO, DBMSHP_TRACE_DATA). force_it recria se existirem.
EXEC DBMS_HPROF.CREATE_TABLES(force_it => TRUE)

-- 2. Uma rotina com duas partes de custo diferente.
CREATE OR REPLACE PROCEDURE tmp_lento IS
    v NUMBER := 0;
    PROCEDURE calculo_pesado IS
    BEGIN
        FOR i IN 1 .. 300000 LOOP
            v := v + SQRT(i);
        END LOOP;
    END calculo_pesado;
BEGIN
    calculo_pesado;
    FOR r IN (SELECT * FROM itens_pedido) LOOP
        v := v + r.quantidade;
    END LOOP;
END tmp_lento;
/

-- 3. Perfilar e analisar. A FUNCTION analyze devolve o runid; a PROCEDURE de
--    mesmo nome, com report_clob, devolve o relatório HTML.
VARIABLE v_run NUMBER
DECLARE
    v_trace NUMBER;
    v_html  CLOB;
BEGIN
    v_trace := DBMS_HPROF.START_PROFILING;
    tmp_lento;
    DBMS_HPROF.STOP_PROFILING;
    :v_run := DBMS_HPROF.ANALYZE(trace_id => v_trace, run_comment => 'tmp_lento');
    DBMS_HPROF.ANALYZE(trace_id => v_trace, report_clob => v_html);
    DBMS_OUTPUT.PUT_LINE('run ' || :v_run || ', relatório HTML com ' || DBMS_LOB.GETLENGTH(v_html) || ' caracteres');
END;
/

-- 4. Onde o tempo foi (microssegundos). FUNCTION_ELAPSED_TIME = tempo na própria
--    rotina; SUBTREE_ELAPSED_TIME = ela mais o que chamou.
-- Esperado: TMP_LENTO.CALCULO_PESADO no topo; __sql_fetch_line... para o cursor
SELECT module, function, line#, calls, function_elapsed_time AS proprio_us, subtree_elapsed_time AS subarvore_us
  FROM dbmshp_function_info
 WHERE runid = :v_run
 ORDER BY function_elapsed_time DESC
 FETCH FIRST 6 ROWS ONLY;

-- Limpeza: a procedure e as tabelas do profiler.
DROP PROCEDURE tmp_lento;
BEGIN
    FOR t IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'DBMSHP\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'DROP TABLE ' || t.table_name || ' CASCADE CONSTRAINTS PURGE';
    END LOOP;
    FOR s IN (SELECT sequence_name FROM user_sequences WHERE sequence_name LIKE 'DBMSHP\_%' ESCAPE '\') LOOP
        EXECUTE IMMEDIATE 'DROP SEQUENCE ' || s.sequence_name;
    END LOOP;
END;
/
