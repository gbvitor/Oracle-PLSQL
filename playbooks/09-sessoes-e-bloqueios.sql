-- =============================================================================
-- Playbook: 09 — Sessões travadas e bloqueios: quem bloqueia quem, o que está
--           esperando, qual objeto e qual linha
-- Seção   : playbooks
-- Versão  : 19c (DBMS_SESSION.SLEEP exige 18c+)
-- Requer  : usuário de estudo com SELECT ANY DICTIONARY (00-ambiente); CREATE JOB
-- Teste   : manual — demonstração dependente do Scheduler; o CI usa três conexões Oracle controladas (test_pb09.py)
-- Validado: CI #34 passou em 21c, falhou em 26ai; demonstração manual não homologada integralmente.
--
-- Execute apenas em laboratório descartável. Se uma verificação falhar, não
-- reutilize o schema sem investigar os objetos e jobs temporários remanescentes.
-- Para rodar sozinho, sem abrir outras sessões, a cadeia de bloqueio é montada
-- por dois jobs do scheduler:
--   TMP_PB09_SEGURA : atualiza o cliente 1, NÃO faz commit e dorme 45 s
--                     (a "transação esquecida aberta numa ferramenta gráfica");
--   TMP_PB09_ESPERA : tenta atualizar o mesmo cliente e fica esperando.
-- Esta sessão diagnostica. A parte 4 provoca ORA-30006 (21c) ou ORA-00054 +
-- ORA-40097 (26ai): espera com WAIT expirou.
-- O passo a passo com sessões manuais está em 13-administracao/07-locks-e-bloqueios.sql.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
COLUMN arvore        FORMAT A34
COLUMN event         FORMAT A30 TRUNCATED
COLUMN module        FORMAT A14 TRUNCATED
COLUMN action        FORMAT A16 TRUNCATED
COLUMN object_name   FORMAT A18
COLUMN job_name      FORMAT A16
COLUMN nome          FORMAT A24
COLUMN locked_mode   FORMAT A14
COLUMN status        FORMAT A10

CREATE TABLE tmp_pb09_clientes AS SELECT id_cliente, nome, limite_credito FROM clientes;
ALTER TABLE tmp_pb09_clientes ADD CONSTRAINT pk_tmp_pb09_clientes PRIMARY KEY (id_cliente);

VARIABLE t_inicio VARCHAR2(40)
EXEC :t_inicio := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM')

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name   => 'TMP_PB09_SEGURA',
        job_type   => 'PLSQL_BLOCK',
        job_action => q'[BEGIN
                            DBMS_APPLICATION_INFO.SET_MODULE('FERRAMENTA_GUI', 'edicao manual');
                            UPDATE tmp_pb09_clientes SET limite_credito = limite_credito + 1
                             WHERE id_cliente = 1;
                            DBMS_SESSION.SLEEP(45);
                            ROLLBACK;
                         END;]',
        auto_drop  => FALSE,
        enabled    => TRUE);
END;
/

-- Confirma que o primeiro job adquiriu uma trava na tabela didática.
-- Uma sessão iniciada não é, por si só, evidência de lock.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
    v_n PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. 30 LOOP
        SELECT COUNT(*) INTO v_n
          FROM v$locked_object lo
          JOIN user_objects o ON o.object_id = lo.object_id
          JOIN v$session s ON s.sid = lo.session_id
         WHERE o.object_name = 'TMP_PB09_CLIENTES'
           AND s.username = USER
           AND s.module = 'FERRAMENTA_GUI'
           AND lo.locked_mode = 3;
        EXIT WHEN v_n > 0;
        DBMS_SESSION.SLEEP(1);
    END LOOP;
    IF v_n = 0 THEN
        RAISE_APPLICATION_ERROR(-20931, 'FALHOU: lock do primeiro job nao observado');
    END IF;
END;
/

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name   => 'TMP_PB09_ESPERA',
        job_type   => 'PLSQL_BLOCK',
        job_action => q'[BEGIN
                            DBMS_APPLICATION_INFO.SET_MODULE('FATURAMENTO', 'atualiza limite');
                            UPDATE tmp_pb09_clientes SET limite_credito = limite_credito + 2
                             WHERE id_cliente = 1;
                            ROLLBACK;
                         END;]',
        auto_drop  => FALSE,
        enabled    => TRUE);
END;
/

-- Espera até o segundo job estar de fato bloqueado (início de job pode levar
-- alguns segundos, conforme a carga e a versão), no máximo 20 s.
DECLARE
    v_n PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. 20 LOOP
        SELECT COUNT(*) INTO v_n FROM v$session
         WHERE username = USER AND module = 'FATURAMENTO'
           AND blocking_session_status = 'VALID' AND blocking_session IS NOT NULL;
        EXIT WHEN v_n > 0;
        DBMS_SESSION.SLEEP(1);
    END LOOP;
    IF v_n = 0 THEN
        RAISE_APPLICATION_ERROR(-20932, 'FALHOU: espera do segundo job nao observada');
    END IF;
END;
/

-- -----------------------------------------------------------------------------
-- 1. Quem está esperando e por quem.
-- Esperado: a sessão do FATURAMENTO, evento enq: TX - row lock contention,
--           blocking_session = SID da FERRAMENTA_GUI
-- -----------------------------------------------------------------------------
-- PB09_QUERY_ESPERA
SELECT s.sid, s.module, s.action, s.event, s.blocking_session, s.seconds_in_wait
  FROM v$session s
 WHERE s.blocking_session IS NOT NULL
   AND s.username = USER;

-- -----------------------------------------------------------------------------
-- 2. A árvore de bloqueio, a partir de quem não espera ninguém.
--    O topo costuma estar INACTIVE: transação aberta, nenhum SQL rodando.
--    (Aqui o topo dorme dentro de um job; numa ferramenta gráfica seria
--    INACTIVE com SQL_ID nulo e last_call_et crescendo.)
-- Esperado:
--   FERRAMENTA_GUI  (topo)
--     FATURAMENTO   enq: TX - row lock contention
-- -----------------------------------------------------------------------------
-- PB09_QUERY_ARVORE
WITH s AS (SELECT sid, serial#, status, module, event, blocking_session, last_call_et
             FROM v$session WHERE username = USER)
SELECT LPAD(' ', 2 * (LEVEL - 1)) || module AS arvore, sid, status, event, last_call_et
  FROM s
 START WITH blocking_session IS NULL
        AND sid IN (SELECT blocking_session FROM s WHERE blocking_session IS NOT NULL)
CONNECT BY PRIOR sid = blocking_session;

-- -----------------------------------------------------------------------------
-- 3. Qual objeto está travado e por quem; e a linha exata que o waiter quer.
-- Esperado: TMP_PB09_CLIENTES travada (modo 3, row-X) pelas duas sessões;
--           ROW_WAIT_OBJ# do waiter aponta a tabela e o ROWID dá o cliente 1
-- -----------------------------------------------------------------------------
-- PB09_QUERY_OBJETO
SELECT lo.session_id AS sid, s.module, o.object_name,
       DECODE(lo.locked_mode, 2, 'row-S (SS)', 3, 'row-X (SX)', 4, 'share', 5, 'S/Row-X', 6, 'exclusive',
              TO_CHAR(lo.locked_mode)) AS locked_mode
  FROM v$locked_object lo
  JOIN user_objects o ON o.object_id = lo.object_id
  JOIN v$session s ON s.sid = lo.session_id
 ORDER BY lo.session_id;

-- PB09_QUERY_LINHA
SELECT s.module, o.object_name, c.id_cliente, c.nome
  FROM v$session s
  JOIN user_objects o ON o.object_id = s.row_wait_obj#
  JOIN tmp_pb09_clientes c
    ON c.rowid = DBMS_ROWID.ROWID_CREATE(1, o.data_object_id, s.row_wait_file#,
                                         s.row_wait_block#, s.row_wait_row#)
 WHERE s.blocking_session IS NOT NULL
   AND s.username = USER;

-- -----------------------------------------------------------------------------
-- 4. Esta sessão tentando a mesma linha sem ficar presa: FOR UPDATE WAIT n.
--    Em rotina que não pode travar, NOWAIT (ORA-00054) ou WAIT n (ORA-30006).
-- Esperado: depois de 2 segundos, ORA-30006 no 21c; no 26ai, ORA-00054 com
--           ORA-40097 e o id da transação que segura a linha (Testado: a
--           mensagem mudou entre versões; trate os dois códigos no código)
-- -----------------------------------------------------------------------------
-- O erro de espera é intencional; os demais erros não são aceitos.
-- O bloco exige que a tentativa seja recusada e não retém eventual lock.
DECLARE
    v_id NUMBER;
BEGIN
    BEGIN
        SELECT id_cliente INTO v_id FROM tmp_pb09_clientes
         WHERE id_cliente = 1 FOR UPDATE WAIT 2;
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20933, 'FALHOU: lock esperado nao impediu SELECT FOR UPDATE');
    EXCEPTION
        WHEN OTHERS THEN
            IF SQLCODE NOT IN (-30006, -54) THEN
                RAISE;
            END IF;
            DBMS_OUTPUT.PUT_LINE('Espera limitada confirmada: ' || SQLERRM);
            ROLLBACK;
    END;
END;
/

-- -----------------------------------------------------------------------------
-- 5. Exige conclusão registrada dos dois jobs e ausência de execução ativa.
-- RUNNING_JOBS vazio isoladamente não prova que um job terminou.
-- Sem auto_drop: os objetos persistem até a remoção explícita.
-- -----------------------------------------------------------------------------
DECLARE
    v_n PLS_INTEGER := 0;
    v_running PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. 75 LOOP
        SELECT COUNT(DISTINCT job_name) INTO v_n
          FROM user_scheduler_job_run_details
         WHERE job_name IN ('TMP_PB09_SEGURA', 'TMP_PB09_ESPERA')
           AND status = 'SUCCEEDED'
           AND log_date >= TO_TIMESTAMP_TZ(:t_inicio, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM');
        SELECT COUNT(*) INTO v_running
          FROM user_scheduler_running_jobs
         WHERE job_name IN ('TMP_PB09_SEGURA', 'TMP_PB09_ESPERA');
        EXIT WHEN v_n = 2 AND v_running = 0;
        DBMS_SESSION.SLEEP(1);
    END LOOP;
    IF v_n <> 2 OR v_running <> 0 THEN
        RAISE_APPLICATION_ERROR(-20934, 'FALHOU: conclusao dos dois jobs nao comprovada');
    END IF;
END;
/

-- Esperado: TMP_PB09_SEGURA e TMP_PB09_ESPERA SUCCEEDED; limite do cliente 1 inalterado
SELECT job_name, status FROM user_scheduler_job_run_details
 WHERE job_name LIKE 'TMP_PB09%' AND log_date >= TO_TIMESTAMP_TZ(:t_inicio, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM')
 ORDER BY job_name;
SELECT c.limite_credito - o.limite_credito AS diferenca
  FROM tmp_pb09_clientes c JOIN clientes o ON o.id_cliente = c.id_cliente
 WHERE c.id_cliente = 1;

-- -----------------------------------------------------------------------------
-- Limpeza explícita, sem forçar parada de job em execução.
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.DROP_JOB('TMP_PB09_ESPERA', force => FALSE);
    DBMS_SCHEDULER.DROP_JOB('TMP_PB09_SEGURA', force => FALSE);
END;
/
DROP TABLE tmp_pb09_clientes PURGE;
WHENEVER SQLERROR CONTINUE
