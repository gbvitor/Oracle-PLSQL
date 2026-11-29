-- =============================================================================
-- Tópico : Cadeias (chains) do DBMS_SCHEDULER — passos, regras, desvio por
--          falha, status final da cadeia
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); CREATE JOB; privilégios do Rules
--          Engine (CREATE RULE, CREATE RULE SET, CREATE EVALUATION CONTEXT),
--          concedidos por 00-preparar-dba.sql. Sem eles: ORA-01031 no CREATE_CHAIN.
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Cadeia de três passos (extrair, validar, carregar) com um desvio para
-- "avisar" se qualquer passo falhar. O passo VALIDAR falha de propósito.
-- Leva cerca de 25 segundos.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
COLUMN job_subname     FORMAT A10
COLUMN status          FORMAT A10
COLUMN additional_info FORMAT A70
COLUMN condition       FORMAT A52
COLUMN action          FORMAT A18
COLUMN rule_name       FORMAT A12
COLUMN passo           FORMAT A14

CREATE TABLE tmp_log_cadeia (
    momento TIMESTAMP DEFAULT SYSTIMESTAMP,
    passo   VARCHAR2(30)
);

CREATE OR REPLACE PROCEDURE tmp_passo (p_nome IN VARCHAR2) IS
BEGIN
    INSERT INTO tmp_log_cadeia (passo) VALUES (p_nome);
    COMMIT;
    IF p_nome = 'VALIDAR' THEN
        RAISE_APPLICATION_ERROR(-20910, 'validacao reprovou o lote');
    END IF;
END tmp_passo;
/

-- 1. Um program por passo.
BEGIN
    DBMS_SCHEDULER.CREATE_PROGRAM('TMP_PG_EXTRAIR',  'PLSQL_BLOCK', 'BEGIN tmp_passo(''EXTRAIR'');  END;', enabled => TRUE);
    DBMS_SCHEDULER.CREATE_PROGRAM('TMP_PG_VALIDAR',  'PLSQL_BLOCK', 'BEGIN tmp_passo(''VALIDAR'');  END;', enabled => TRUE);
    DBMS_SCHEDULER.CREATE_PROGRAM('TMP_PG_CARREGAR', 'PLSQL_BLOCK', 'BEGIN tmp_passo(''CARREGAR''); END;', enabled => TRUE);
    DBMS_SCHEDULER.CREATE_PROGRAM('TMP_PG_AVISAR',   'PLSQL_BLOCK', 'BEGIN tmp_passo(''AVISAR'');   END;', enabled => TRUE);
END;
/

-- 2. A cadeia, os passos e as regras.
--    Regra = condição sobre o estado dos passos + ação (START passo, END).
--    "END 20910" termina a cadeia com erro: sem o código, a cadeia termina
--    SUCCEEDED mesmo com um passo FAILED no caminho.
BEGIN
    DBMS_SCHEDULER.CREATE_CHAIN('TMP_CADEIA', comments => 'extrair, validar, carregar');

    DBMS_SCHEDULER.DEFINE_CHAIN_STEP('TMP_CADEIA', 'EXTRAIR',  'TMP_PG_EXTRAIR');
    DBMS_SCHEDULER.DEFINE_CHAIN_STEP('TMP_CADEIA', 'VALIDAR',  'TMP_PG_VALIDAR');
    DBMS_SCHEDULER.DEFINE_CHAIN_STEP('TMP_CADEIA', 'CARREGAR', 'TMP_PG_CARREGAR');
    DBMS_SCHEDULER.DEFINE_CHAIN_STEP('TMP_CADEIA', 'AVISAR',   'TMP_PG_AVISAR');

    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA', 'TRUE',              'START EXTRAIR',  rule_name => 'R_INICIO');
    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA', 'EXTRAIR SUCCEEDED', 'START VALIDAR',  rule_name => 'R_VALIDAR');
    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA', 'VALIDAR SUCCEEDED', 'START CARREGAR', rule_name => 'R_CARREGAR');
    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA',
        'EXTRAIR FAILED OR VALIDAR FAILED OR CARREGAR FAILED',      'START AVISAR',   rule_name => 'R_FALHA');
    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA', 'CARREGAR COMPLETED', 'END',       rule_name => 'R_FIM');
    DBMS_SCHEDULER.DEFINE_CHAIN_RULE('TMP_CADEIA', 'AVISAR COMPLETED',   'END 20910', rule_name => 'R_FIM_ERRO');

    DBMS_SCHEDULER.ENABLE('TMP_CADEIA');
END;
/

-- Esperado: seis regras; as ações aparecem normalizadas (START "EXTRAIR")
SELECT rule_name, condition, action
  FROM user_scheduler_chain_rules
 WHERE chain_name = 'TMP_CADEIA'
 ORDER BY rule_name;

-- 3. Um job do tipo CHAIN dispara a cadeia.
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name   => 'TMP_JOB_CADEIA',
        job_type   => 'CHAIN',
        job_action => 'TMP_CADEIA',
        enabled    => TRUE,
        auto_drop  => TRUE);
END;
/

EXEC DBMS_SESSION.SLEEP(12)

-- Esperado: EXTRAIR, VALIDAR, AVISAR (CARREGAR não rodou)
SELECT passo FROM tmp_log_cadeia ORDER BY momento;

-- Cada passo tem sua linha (JOB_SUBNAME = passo) e a cadeia tem a dela (sem subnome).
-- Esperado: EXTRAIR SUCCEEDED | VALIDAR FAILED 20910 | AVISAR SUCCEEDED | (cadeia) FAILED 20910
SELECT job_subname, status, error#, additional_info
  FROM user_scheduler_job_run_details
 WHERE job_name = 'TMP_JOB_CADEIA'
   AND log_date > SYSTIMESTAMP - INTERVAL '5' MINUTE
 ORDER BY log_id;

-- 4. Limpeza. DROP_CHAIN com force remove passos e regras.
BEGIN
    DBMS_SCHEDULER.DROP_CHAIN('TMP_CADEIA', force => TRUE);
    FOR p IN (SELECT program_name FROM user_scheduler_programs WHERE program_name LIKE 'TMP_PG_%') LOOP
        DBMS_SCHEDULER.DROP_PROGRAM(p.program_name, force => TRUE);
    END LOOP;
END;
/

DROP PROCEDURE tmp_passo;
DROP TABLE tmp_log_cadeia PURGE;
