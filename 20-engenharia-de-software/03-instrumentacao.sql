-- =============================================================================
-- Tópico : Instrumentação e observabilidade — módulo/ação, identificador de
--          execução, progresso em V$SESSION_LONGOPS, métricas por etapa
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); SELECT ANY DICTIONARY concedido
--          DIRETAMENTE (00-ambiente faz isso) para ler V$MYSTAT dentro da package
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN module      FORMAT A14
COLUMN action      FORMAT A18
COLUMN client_info FORMAT A16
COLUMN client_identifier FORMAT A18
COLUMN opname      FORMAT A16
COLUMN target      FORMAT A12
COLUMN etapa       FORMAT A18
COLUMN units       FORMAT A8
COLUMN sql_text    FORMAT A60

-- -----------------------------------------------------------------------------
-- 1. Onde as métricas ficam: uma linha por etapa de cada execução.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_exec_metricas (
    id_execucao     NUMBER        NOT NULL,
    processo        VARCHAR2(48)  NOT NULL,
    etapa           VARCHAR2(32)  NOT NULL,
    inicio          TIMESTAMP     NOT NULL,
    segundos        NUMBER,
    linhas          NUMBER,
    leituras_logicas NUMBER,
    CONSTRAINT pk_tmp_exec_metricas PRIMARY KEY (id_execucao, etapa)
);

CREATE SEQUENCE tmp_seq_execucao;

-- -----------------------------------------------------------------------------
-- 2. Package de instrumentação. Pequena de propósito: o que custa caro em
--    instrumentação é a falta de padrão, não o código.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_instr IS
    FUNCTION  iniciar (p_processo IN VARCHAR2) RETURN NUMBER;
    PROCEDURE etapa (p_nome IN VARCHAR2);
    PROCEDURE fim_etapa (p_linhas IN NUMBER DEFAULT NULL);
    PROCEDURE progresso (p_feito IN NUMBER, p_total IN NUMBER, p_unidade IN VARCHAR2 DEFAULT 'linhas');
    PROCEDURE finalizar;
END tmp_instr;
/

CREATE OR REPLACE PACKAGE BODY tmp_instr IS
    g_id_execucao NUMBER;
    g_processo    VARCHAR2(48);
    g_etapa       VARCHAR2(32);
    g_inicio      TIMESTAMP;
    g_leituras    NUMBER;
    g_rindex      BINARY_INTEGER;
    g_slno        BINARY_INTEGER;

    -- Leituras lógicas acumuladas da própria sessão (V$MYSTAT).
    FUNCTION leituras_da_sessao RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT m.value INTO v
          FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
         WHERE n.name = 'session logical reads';
        RETURN v;
    END leituras_da_sessao;

    -- Grava a métrica mesmo que o processo faça ROLLBACK depois.
    PROCEDURE gravar (p_linhas IN NUMBER) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        -- Function privada (só no body) não pode ser chamada DENTRO de um SQL:
        -- PLS-00231. Calcula antes, em PL/SQL, e passa como variável.
        v_leituras NUMBER := leituras_da_sessao - g_leituras;
    BEGIN
        INSERT INTO tmp_exec_metricas (id_execucao, processo, etapa, inicio, segundos, linhas, leituras_logicas)
        VALUES (g_id_execucao, g_processo, g_etapa, g_inicio,
                EXTRACT(SECOND FROM (SYSTIMESTAMP - g_inicio))
                  + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - g_inicio))
                  + 3600 * EXTRACT(HOUR FROM (SYSTIMESTAMP - g_inicio)),
                p_linhas, v_leituras);
        COMMIT;
    END gravar;

    FUNCTION iniciar (p_processo IN VARCHAR2) RETURN NUMBER IS
    BEGIN
        g_id_execucao := tmp_seq_execucao.NEXTVAL;
        g_processo    := p_processo;
        g_rindex      := DBMS_APPLICATION_INFO.SET_SESSION_LONGOPS_NOHINT;
        -- Módulo = processo; CLIENT_INFO = id da execução (correlaciona sessão, log e métrica).
        DBMS_APPLICATION_INFO.SET_MODULE(module_name => p_processo, action_name => 'inicio');
        DBMS_APPLICATION_INFO.SET_CLIENT_INFO('exec=' || g_id_execucao);
        RETURN g_id_execucao;
    END iniciar;

    PROCEDURE etapa (p_nome IN VARCHAR2) IS
    BEGIN
        g_etapa    := p_nome;
        g_inicio   := SYSTIMESTAMP;
        g_leituras := leituras_da_sessao;
        DBMS_APPLICATION_INFO.SET_ACTION(p_nome);
    END etapa;

    PROCEDURE fim_etapa (p_linhas IN NUMBER DEFAULT NULL) IS
    BEGIN
        gravar(p_linhas);
    END fim_etapa;

    PROCEDURE progresso (p_feito IN NUMBER, p_total IN NUMBER, p_unidade IN VARCHAR2 DEFAULT 'linhas') IS
    BEGIN
        DBMS_APPLICATION_INFO.SET_SESSION_LONGOPS(
            rindex      => g_rindex,
            slno        => g_slno,
            op_name     => g_processo,
            target_desc => g_etapa,
            context     => g_id_execucao,
            sofar       => p_feito,
            totalwork   => p_total,
            units       => p_unidade);
    END progresso;

    PROCEDURE finalizar IS
    BEGIN
        -- Limpar é obrigatório com pool de conexões: a próxima requisição que pegar
        -- esta sessão herdaria módulo e client_info de um processo que já acabou.
        DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
        DBMS_APPLICATION_INFO.SET_CLIENT_INFO(NULL);
        g_id_execucao := NULL;
    END finalizar;
END tmp_instr;
/

-- -----------------------------------------------------------------------------
-- 3. Um processo instrumentado: duas etapas, progresso por lote.
-- -----------------------------------------------------------------------------
VARIABLE v_exec NUMBER

DECLARE
    v_total NUMBER;
    v_feito NUMBER := 0;
    v_lixo  NUMBER;
BEGIN
    :v_exec := tmp_instr.iniciar('TMP_CARGA_DEMO');

    tmp_instr.etapa('ler_pedidos');
    SELECT COUNT(*) INTO v_total FROM pedidos;
    FOR r IN (SELECT id_pedido FROM pedidos ORDER BY id_pedido) LOOP
        SELECT COUNT(*) INTO v_lixo FROM itens_pedido WHERE id_pedido = r.id_pedido;
        v_feito := v_feito + 1;
        IF MOD(v_feito, 6) = 0 OR v_feito = v_total THEN
            tmp_instr.progresso(v_feito, v_total, 'pedidos');
        END IF;
    END LOOP;
    tmp_instr.fim_etapa(v_feito);

    tmp_instr.etapa('marcar_revisados');
    UPDATE pedidos SET observacao = 'revisado' WHERE status = 'ABERTO';
    tmp_instr.fim_etapa(SQL%ROWCOUNT);

    -- Sem finalizar ainda: o passo 4 olha a sessão "em andamento".
END;
/

-- -----------------------------------------------------------------------------
-- 4. O que o DBA (ou você, de outra sessão) enxerga.
-- -----------------------------------------------------------------------------
-- Esperado: MODULE = TMP_CARGA_DEMO, ACTION = marcar_revisados, CLIENT_INFO = exec=1
SELECT module, action, client_info
  FROM v$session
 WHERE sid = SYS_CONTEXT('USERENV', 'SID');

-- Comportamento observado: no 26ai a mesma linha é atualizada a cada chamada (como
-- documentado); no 21c XE 21.3 cada chamada criou uma linha nova. Ler a de maior SOFAR
-- funciona nos dois.
-- Esperado: TMP_CARGA_DEMO | ler_pedidos | SOFAR 24 de TOTALWORK 24 pedidos
SELECT opname, target_desc AS target, context, sofar, totalwork, units
  FROM v$session_longops
 WHERE sid = SYS_CONTEXT('USERENV', 'SID')
   AND opname = 'TMP_CARGA_DEMO'
 ORDER BY sofar DESC
 FETCH FIRST 1 ROW ONLY;

-- O SQL executado com o módulo ligado fica marcado com ele em V$SQL (o módulo
-- registrado é o do momento do primeiro parse do cursor).
-- Esperado: o UPDATE ... 'revisado' e os SELECT da etapa ler_pedidos
SELECT module, action, executions, SUBSTR(sql_text, 1, 60) AS sql_text
  FROM v$sql
 WHERE module = 'TMP_CARGA_DEMO'
   AND sql_text NOT LIKE '%v$sql%'
 ORDER BY action, sql_text;

-- -----------------------------------------------------------------------------
-- 5. As métricas sobrevivem ao ROLLBACK do processo (gravação autônoma).
-- -----------------------------------------------------------------------------
ROLLBACK;
EXEC tmp_instr.finalizar

-- Esperado: ler_pedidos 24 linhas | marcar_revisados 3 linhas; leituras > 0
SELECT etapa, linhas, leituras_logicas, CASE WHEN segundos >= 0 THEN 'medido' END AS tempo
  FROM tmp_exec_metricas
 WHERE id_execucao = :v_exec
 ORDER BY inicio;

-- Depois de finalizar, a sessão volta a ficar sem marcação.
-- Esperado: MODULE e CLIENT_INFO vazios (o SQL*Plus pode repor o próprio módulo)
SELECT module, action, client_info
  FROM v$session
 WHERE sid = SYS_CONTEXT('USERENV', 'SID');

-- -----------------------------------------------------------------------------
-- 6. CLIENT_IDENTIFIER: o usuário da APLICAÇÃO quando todos entram com o mesmo
--    usuário de banco (pool). Aparece em V$SESSION, na auditoria e em SYS_CONTEXT.
-- -----------------------------------------------------------------------------
EXEC DBMS_SESSION.SET_IDENTIFIER('maria.souza')

-- Esperado: maria.souza nas duas colunas
SELECT SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER') AS via_contexto,
       (SELECT client_identifier FROM v$session WHERE sid = SYS_CONTEXT('USERENV', 'SID')) AS client_identifier
  FROM dual;

EXEC DBMS_SESSION.CLEAR_IDENTIFIER

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP PACKAGE  tmp_instr;
DROP SEQUENCE tmp_seq_execucao;
DROP TABLE    tmp_exec_metricas PURGE;
