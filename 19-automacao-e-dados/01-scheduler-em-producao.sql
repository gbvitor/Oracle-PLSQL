-- =============================================================================
-- Tópico : DBMS_SCHEDULER em produção — program, schedule nomeado, rotina
--          idempotente, falha silenciosa, max_failures, max_runs, logging,
--          painel de saúde dos jobs
-- Seção  : 19-automacao-e-dados
-- Versão : 19c (DBMS_SESSION.SLEEP exige 18c+; colunas OUTPUT e ERRORS de
--          USER_SCHEDULER_JOB_RUN_DETAILS exigem 12.2+)
-- Requer : schema de exemplo (00-ambiente); CREATE JOB, CREATE PROCEDURE,
--          CREATE TABLE; JOB_QUEUE_PROCESSES maior que 0
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Base: 13-administracao/08-dbms-scheduler.sql (criar, agendar, acompanhar).
-- Aqui, o que muda quando o job é de produção. Leva cerca de 40 segundos,
-- porque espera os jobs rodarem.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 100
COLUMN job_name        FORMAT A18
COLUMN status          FORMAT A10
COLUMN state           FORMAT A10
COLUMN output          FORMAT A40
COLUMN errors          FORMAT A50
COLUMN operation       FORMAT A10
COLUMN logging_level   FORMAT A8
COLUMN situacao        FORMAT A12
COLUMN mensagem        FORMAT A50
COLUMN alerta          FORMAT A40
COLUMN ultimo_status   FORMAT A10
COLUMN argument_name   FORMAT A12
COLUMN default_value   FORMAT A12
COLUMN program_name    FORMAT A18
COLUMN schedule_name   FORMAT A16
COLUMN repeat_interval FORMAT A30

-- 0. O agendador está ligado? Banco restaurado para teste costuma vir com 0.
-- Esperado: valor maior que 0
SELECT value AS job_queue_processes FROM v$parameter WHERE name = 'job_queue_processes';

-- -----------------------------------------------------------------------------
-- 1. A rotina: idempotente por data de referência.
--    Rodar duas vezes para o mesmo dia não pode duplicar nada. A tabela de
--    controle diz o que já foi feito; o MERGE garante que o resultado é o mesmo
--    mesmo se o controle for apagado.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_resumo_dia (
    data_ref      DATE          CONSTRAINT pk_tmp_resumo_dia PRIMARY KEY,
    qtd_pedidos   NUMBER        NOT NULL,
    valor_liquido NUMBER(14,2)  NOT NULL
);

CREATE TABLE tmp_exec_rotina (
    rotina     VARCHAR2(30)  NOT NULL,
    data_ref   DATE          NOT NULL,
    situacao   VARCHAR2(12)  NOT NULL,
    inicio     TIMESTAMP     NOT NULL,
    fim        TIMESTAMP,
    mensagem   VARCHAR2(400),
    CONSTRAINT pk_tmp_exec_rotina PRIMARY KEY (rotina, data_ref),
    CONSTRAINT ck_tmp_exec_rotina CHECK (situacao IN ('EXECUTANDO', 'OK', 'ERRO'))
);

CREATE OR REPLACE PROCEDURE tmp_proc_resumo_dia (
    p_data_ref  IN VARCHAR2,              -- 'YYYY-MM-DD': argumento de job chega como texto
    p_reprocessar IN VARCHAR2 DEFAULT 'N'
) IS
    c_rotina  CONSTANT VARCHAR2(30) := 'RESUMO_DIA';
    v_data    DATE := TO_DATE(p_data_ref, 'YYYY-MM-DD');
    v_sit     tmp_exec_rotina.situacao%TYPE;
    v_qtd     NUMBER;

    PROCEDURE registrar (p_situacao IN VARCHAR2, p_msg IN VARCHAR2) IS
        PRAGMA AUTONOMOUS_TRANSACTION;   -- o registro sobrevive ao ROLLBACK da rotina
    BEGIN
        MERGE INTO tmp_exec_rotina e
        USING (SELECT c_rotina AS rotina, v_data AS data_ref FROM dual) s
           ON (e.rotina = s.rotina AND e.data_ref = s.data_ref)
         WHEN MATCHED THEN UPDATE
              SET situacao = p_situacao, mensagem = p_msg,
                  inicio = CASE WHEN p_situacao = 'EXECUTANDO' THEN SYSTIMESTAMP ELSE e.inicio END,
                  fim    = CASE WHEN p_situacao = 'EXECUTANDO' THEN NULL ELSE SYSTIMESTAMP END
         WHEN NOT MATCHED THEN INSERT (rotina, data_ref, situacao, inicio, mensagem)
              VALUES (s.rotina, s.data_ref, p_situacao, SYSTIMESTAMP, p_msg);
        COMMIT;
    END registrar;
BEGIN
    BEGIN
        SELECT situacao INTO v_sit
          FROM tmp_exec_rotina
         WHERE rotina = c_rotina AND data_ref = v_data;
    EXCEPTION
        WHEN NO_DATA_FOUND THEN v_sit := NULL;
    END;

    IF v_sit = 'OK' AND p_reprocessar = 'N' THEN
        DBMS_OUTPUT.PUT_LINE('ja processado: ' || p_data_ref);
        RETURN;                                   -- segunda execução não faz nada
    END IF;

    registrar('EXECUTANDO', NULL);
    DBMS_APPLICATION_INFO.SET_MODULE('RESUMO_DIA', p_data_ref);   -- aparece em V$SESSION

    MERGE INTO tmp_resumo_dia r
    USING (SELECT v_data AS data_ref,
                  COUNT(DISTINCT p.id_pedido) AS qtd,
                  NVL(SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)), 0) AS valor
             FROM pedidos p
             JOIN itens_pedido i ON i.id_pedido = p.id_pedido
            WHERE p.data_pedido >= v_data AND p.data_pedido < v_data + 1
              AND p.status <> 'CANCELADO') s
       ON (r.data_ref = s.data_ref)
     WHEN MATCHED THEN UPDATE SET qtd_pedidos = s.qtd, valor_liquido = s.valor
     WHEN NOT MATCHED THEN INSERT (data_ref, qtd_pedidos, valor_liquido) VALUES (s.data_ref, s.qtd, s.valor);
    v_qtd := SQL%ROWCOUNT;

    COMMIT;
    registrar('OK', 'linhas gravadas: ' || v_qtd);
    DBMS_OUTPUT.PUT_LINE('processado: ' || p_data_ref);
    DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
EXCEPTION
    WHEN OTHERS THEN
        ROLLBACK;
        registrar('ERRO', SUBSTR(SQLERRM || ' | ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 400));
        DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
        RAISE;                                    -- o job PRECISA terminar FAILED
END tmp_proc_resumo_dia;
/

-- -----------------------------------------------------------------------------
-- 2. Program + schedule nomeado + job: três objetos em vez de um.
--    O program diz O QUE roda (com argumentos e valores padrão); o schedule diz
--    QUANDO; o job liga os dois. Vários jobs podem compartilhar o mesmo program
--    (rotina com datas diferentes) ou o mesmo schedule (janela noturna).
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_PROGRAM(
        program_name        => 'TMP_PRG_RESUMO_DIA',
        program_type        => 'STORED_PROCEDURE',
        program_action      => 'TMP_PROC_RESUMO_DIA',
        number_of_arguments => 2,
        enabled             => FALSE,
        comments            => 'Resumo diário de vendas; idempotente por data');
    DBMS_SCHEDULER.DEFINE_PROGRAM_ARGUMENT('TMP_PRG_RESUMO_DIA', 1, 'P_DATA_REF',    'VARCHAR2', '2026-01-01');
    DBMS_SCHEDULER.DEFINE_PROGRAM_ARGUMENT('TMP_PRG_RESUMO_DIA', 2, 'P_REPROCESSAR', 'VARCHAR2', 'N');
    DBMS_SCHEDULER.ENABLE('TMP_PRG_RESUMO_DIA');

    DBMS_SCHEDULER.CREATE_SCHEDULE(
        schedule_name   => 'TMP_SCH_MADRUGADA',
        start_date      => SYSTIMESTAMP,
        repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0',
        comments        => 'Janela da madrugada');
END;
/

-- Esperado: P_DATA_REF 2026-01-01 | P_REPROCESSAR N
SELECT program_name, argument_position, argument_name, default_value
  FROM user_scheduler_program_args
 WHERE program_name = 'TMP_PRG_RESUMO_DIA'
 ORDER BY argument_position;

-- Job recorrente que usa os dois. Criado desligado: no laboratório, não queremos
-- que rode às 02:30.
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name      => 'TMP_JOB_RESUMO_NOTURNO',
        program_name  => 'TMP_PRG_RESUMO_DIA',
        schedule_name => 'TMP_SCH_MADRUGADA',
        enabled       => FALSE,
        auto_drop     => FALSE,
        comments      => 'Produção: liga com ENABLE depois de testado');
    -- Atributos que todo job de produção deveria ter decididos, não herdados:
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_RESUMO_NOTURNO', 'max_failures',  3);
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_RESUMO_NOTURNO', 'max_run_duration', INTERVAL '30' MINUTE);
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_RESUMO_NOTURNO', 'logging_level', DBMS_SCHEDULER.LOGGING_FULL);
END;
/

-- Esperado: TMP_JOB_RESUMO_NOTURNO | TMP_PRG_RESUMO_DIA | TMP_SCH_MADRUGADA | DISABLED | 3 | FULL
SELECT job_name, program_name, schedule_name, state, max_failures, logging_level
  FROM user_scheduler_jobs
 WHERE job_name = 'TMP_JOB_RESUMO_NOTURNO';

-- -----------------------------------------------------------------------------
-- 3. Execução avulsa do mesmo program, com argumento diferente do padrão,
--    para uma data que tem pedidos. Depois, a mesma execução de novo:
--    a rotina percebe que já fez e não duplica.
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name     => 'TMP_JOB_AVULSO_1',
        program_name => 'TMP_PRG_RESUMO_DIA',
        enabled      => FALSE,
        auto_drop    => TRUE);
    DBMS_SCHEDULER.SET_JOB_ARGUMENT_VALUE('TMP_JOB_AVULSO_1', 'P_DATA_REF', '2025-03-11');
    DBMS_SCHEDULER.ENABLE('TMP_JOB_AVULSO_1');
END;
/

EXEC DBMS_SESSION.SLEEP(6)

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name     => 'TMP_JOB_AVULSO_2',
        program_name => 'TMP_PRG_RESUMO_DIA',
        enabled      => FALSE,
        auto_drop    => TRUE);
    DBMS_SCHEDULER.SET_JOB_ARGUMENT_VALUE('TMP_JOB_AVULSO_2', 'P_DATA_REF', '2025-03-11');
    DBMS_SCHEDULER.ENABLE('TMP_JOB_AVULSO_2');
END;
/

EXEC DBMS_SESSION.SLEEP(6)

-- A coluna OUTPUT [12.2+] guarda o que a rotina escreveu com DBMS_OUTPUT.
-- Esperado: TMP_JOB_AVULSO_1 SUCCEEDED "processado: 2025-03-11"
--           TMP_JOB_AVULSO_2 SUCCEEDED "ja processado: 2025-03-11"
SELECT job_name, status, error#, output
  FROM user_scheduler_job_run_details
 WHERE job_name IN ('TMP_JOB_AVULSO_1', 'TMP_JOB_AVULSO_2')
 ORDER BY log_id;

-- Esperado: uma linha só para 2025-03-11, situação OK
SELECT r.data_ref, r.qtd_pedidos, r.valor_liquido, e.situacao, e.mensagem
  FROM tmp_resumo_dia r
  JOIN tmp_exec_rotina e ON e.data_ref = r.data_ref
 ORDER BY r.data_ref;

-- -----------------------------------------------------------------------------
-- 4. O job que falha em silêncio.
--    WHEN OTHERS THEN NULL engole o erro: o agendador registra SUCCEEDED e
--    ninguém é avisado. É o defeito mais comum em job de produção.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE tmp_proc_silenciosa IS
    v NUMBER;
BEGIN
    DBMS_OUTPUT.PUT_LINE('inicio');
    v := 1 / 0;                                   -- ORA-01476, que ninguém verá
    DBMS_OUTPUT.PUT_LINE('fim');
EXCEPTION
    WHEN OTHERS THEN NULL;
END tmp_proc_silenciosa;
/

BEGIN
    DBMS_SCHEDULER.CREATE_JOB('TMP_JOB_SILENCIOSO', job_type => 'STORED_PROCEDURE',
        job_action => 'TMP_PROC_SILENCIOSA', enabled => TRUE, auto_drop => TRUE);
    -- O mesmo trabalho, agora com o erro propagado.
    DBMS_SCHEDULER.CREATE_JOB('TMP_JOB_HONESTO', job_type => 'PLSQL_BLOCK',
        job_action => 'DECLARE v NUMBER; BEGIN DBMS_OUTPUT.PUT_LINE(''inicio''); v := 1 / 0; END;',
        enabled => TRUE, auto_drop => TRUE);
END;
/

EXEC DBMS_SESSION.SLEEP(6)

-- Esperado: TMP_JOB_SILENCIOSO SUCCEEDED, error# 0, output "inicio" (o "fim" nunca saiu)
--           TMP_JOB_HONESTO    FAILED,    error# 1476, errors "ORA-01476: o divisor é igual a zero"
SELECT job_name, status, error#, output, errors
  FROM user_scheduler_job_run_details
 WHERE job_name IN ('TMP_JOB_SILENCIOSO', 'TMP_JOB_HONESTO')
 ORDER BY log_id;

-- -----------------------------------------------------------------------------
-- 5. Limites: max_failures leva a BROKEN; max_runs leva a COMPLETED.
--    Intervalo de 2 segundos só para o exemplo terminar rápido.
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_SCHEDULER.CREATE_JOB('TMP_JOB_QUEBRA', job_type => 'PLSQL_BLOCK',
        job_action      => 'BEGIN RAISE_APPLICATION_ERROR(-20902, ''origem indisponivel''); END;',
        repeat_interval => 'FREQ=SECONDLY; INTERVAL=2',
        enabled => FALSE, auto_drop => FALSE);
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_QUEBRA', 'max_failures', 2);
    DBMS_SCHEDULER.ENABLE('TMP_JOB_QUEBRA');

    DBMS_SCHEDULER.CREATE_JOB('TMP_JOB_LIMITADO', job_type => 'PLSQL_BLOCK',
        job_action      => 'BEGIN NULL; END;',
        repeat_interval => 'FREQ=SECONDLY; INTERVAL=2',
        enabled => FALSE, auto_drop => FALSE);
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_LIMITADO', 'max_runs', 2);
    DBMS_SCHEDULER.SET_ATTRIBUTE('TMP_JOB_LIMITADO', 'logging_level', DBMS_SCHEDULER.LOGGING_FULL);
    DBMS_SCHEDULER.ENABLE('TMP_JOB_LIMITADO');
END;
/

EXEC DBMS_SESSION.SLEEP(12)

-- Esperado: TMP_JOB_QUEBRA   FALSE BROKEN    run 2 failure 2
--           TMP_JOB_LIMITADO FALSE COMPLETED run 2 failure 0
SELECT job_name, enabled, state, run_count, failure_count, max_failures, max_runs, logging_level
  FROM user_scheduler_jobs
 WHERE job_name IN ('TMP_JOB_QUEBRA', 'TMP_JOB_LIMITADO')
 ORDER BY job_name;

-- Com LOGGING_FULL, o log registra também as mudanças de estado (ENABLE,
-- COMPLETED); com o padrão (RUNS, da job class DEFAULT_JOB_CLASS), só as execuções
-- e o BROKEN.
-- Esperado: TMP_JOB_LIMITADO ENABLE, RUN, RUN, COMPLETED | TMP_JOB_QUEBRA RUN, RUN, BROKEN
SELECT job_name, operation, status
  FROM user_scheduler_job_log
 WHERE job_name IN ('TMP_JOB_QUEBRA', 'TMP_JOB_LIMITADO')
 ORDER BY job_name, log_id;

-- -----------------------------------------------------------------------------
-- 6. Painel de saúde: a consulta que alguém deveria olhar todo dia
--    (ou um job de monitoramento, que alerta quando ela devolve linha).
-- -----------------------------------------------------------------------------
-- Esperado: TMP_JOB_QUEBRA "quebrado: nao roda mais"; TMP_JOB_RESUMO_NOTURNO "desligado"
SELECT j.job_name,
       j.state,
       j.failure_count,
       u.status AS ultimo_status,
       CASE
           WHEN j.state = 'BROKEN'                            THEN 'quebrado: nao roda mais'
           WHEN j.enabled = 'FALSE' AND j.state = 'DISABLED'  THEN 'desligado'
           WHEN u.status = 'FAILED'                           THEN 'ultima execucao falhou'
           WHEN j.state = 'RUNNING'
            AND j.last_start_date < SYSTIMESTAMP - NVL(j.max_run_duration, INTERVAL '2' HOUR)
                                                              THEN 'rodando ha tempo demais'
           WHEN j.enabled = 'TRUE' AND j.next_run_date IS NULL
            AND j.schedule_type <> 'ONCE'                     THEN 'ligado sem proxima execucao'
       END AS alerta
  FROM user_scheduler_jobs j
  LEFT JOIN LATERAL (
        SELECT d.status
          FROM user_scheduler_job_run_details d
         WHERE d.job_name = j.job_name
         ORDER BY d.log_id DESC
         FETCH FIRST 1 ROW ONLY) u ON 1 = 1
 WHERE j.job_name LIKE 'TMP%'
   AND j.state <> 'COMPLETED'
 ORDER BY j.job_name;

-- -----------------------------------------------------------------------------
-- 7. Limpeza. O histórico (USER_SCHEDULER_JOB_RUN_DETAILS e _JOB_LOG) fica:
--    é apagado pelo próprio agendador depois de LOG_HISTORY dias (padrão 30).
--    Apagar antes com DBMS_SCHEDULER.PURGE_LOG exige MANAGE SCHEDULER.
-- -----------------------------------------------------------------------------
BEGIN
    FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name LIKE 'TMP_JOB%') LOOP
        DBMS_SCHEDULER.DROP_JOB(j.job_name, force => TRUE);
    END LOOP;
    DBMS_SCHEDULER.DROP_PROGRAM('TMP_PRG_RESUMO_DIA', force => TRUE);
    DBMS_SCHEDULER.DROP_SCHEDULE('TMP_SCH_MADRUGADA', force => TRUE);
END;
/

DROP PROCEDURE tmp_proc_silenciosa;
DROP PROCEDURE tmp_proc_resumo_dia;
DROP TABLE tmp_exec_rotina PURGE;
DROP TABLE tmp_resumo_dia PURGE;
