-- =============================================================================
-- Tópico : Automação de relatórios e exportações — job que gera arquivo no
--          servidor com UTL_FILE, entrega atômica (grava .tmp e renomeia),
--          conferência do arquivo, limpeza
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : schema de exemplo; DIRECTORY dir_carga com READ e WRITE
--          (00-preparar-dba.sql); CREATE JOB, CREATE PROCEDURE
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN status FORMAT A10
COLUMN output FORMAT A60

-- 1. A rotina: um arquivo por data de referência, nome previsível, conteúdo
--    escrito num nome temporário e renomeado no fim. Quem busca o arquivo
--    (outro sistema, um script de envio) só vê o nome final quando ele está
--    completo.
CREATE OR REPLACE PROCEDURE tmp_proc_exportar_vendas (p_data_ref IN VARCHAR2) IS
    c_dir    CONSTANT VARCHAR2(30) := 'DIR_CARGA';
    v_mes    DATE := TRUNC(TO_DATE(p_data_ref, 'YYYY-MM-DD'), 'MM');
    v_final  VARCHAR2(100) := 'tmp_vendas_' || TO_CHAR(v_mes, 'YYYYMM') || '.csv';
    v_temp   VARCHAR2(100) := v_final || '.tmp';
    v_arq    UTL_FILE.FILE_TYPE;
    v_linhas PLS_INTEGER := 0;

    -- Campo CSV: entre aspas, com aspas internas duplicadas (RFC 4180).
    FUNCTION campo (p IN VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN '"' || REPLACE(p, '"', '""') || '"';
    END campo;
BEGIN
    v_arq := UTL_FILE.FOPEN(c_dir, v_temp, 'w', 32767);
    UTL_FILE.PUT_LINE(v_arq, 'pedido;data;cliente;valor_liquido');
    FOR r IN (SELECT p.id_pedido, p.data_pedido, c.nome,
                     SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor
                FROM pedidos p
                JOIN clientes c     ON c.id_cliente = p.id_cliente
                JOIN itens_pedido i ON i.id_pedido  = p.id_pedido
               WHERE p.data_pedido >= v_mes AND p.data_pedido < ADD_MONTHS(v_mes, 1)
                 AND p.status <> 'CANCELADO'
               GROUP BY p.id_pedido, p.data_pedido, c.nome
               ORDER BY p.id_pedido) LOOP
        UTL_FILE.PUT_LINE(v_arq,
               r.id_pedido || ';' || TO_CHAR(r.data_pedido, 'DD/MM/YYYY') || ';' || campo(r.nome) || ';'
            || TO_CHAR(r.valor, 'FM9999999990D00', 'NLS_NUMERIC_CHARACTERS = '',.'''));
        v_linhas := v_linhas + 1;
    END LOOP;
    UTL_FILE.FCLOSE(v_arq);

    -- overwrite => TRUE: reprocessar o mês substitui o arquivo (idempotente).
    UTL_FILE.FRENAME(c_dir, v_temp, c_dir, v_final, overwrite => TRUE);
    DBMS_OUTPUT.PUT_LINE(v_final || ': ' || v_linhas || ' pedidos');
EXCEPTION
    WHEN OTHERS THEN
        IF UTL_FILE.IS_OPEN(v_arq) THEN
            UTL_FILE.FCLOSE(v_arq);
        END IF;
        -- O .tmp incompleto fica para investigação; o nome final nunca aparece pela metade.
        RAISE;
END tmp_proc_exportar_vendas;
/

-- 2. O job (aqui, uma execução avulsa; em produção, mensal e depois da carga).
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name            => 'TMP_JOB_EXPORTAR',
        job_type            => 'STORED_PROCEDURE',
        job_action          => 'TMP_PROC_EXPORTAR_VENDAS',
        number_of_arguments => 1,
        enabled             => FALSE,
        auto_drop           => TRUE);
    DBMS_SCHEDULER.SET_JOB_ARGUMENT_VALUE('TMP_JOB_EXPORTAR', 1, '2025-03-15');
    DBMS_SCHEDULER.ENABLE('TMP_JOB_EXPORTAR');
END;
/

EXEC DBMS_SESSION.SLEEP(6)

-- Esperado: SUCCEEDED, output "tmp_vendas_202503.csv: 2 pedidos"
SELECT status, error#, output
  FROM user_scheduler_job_run_details
 WHERE job_name = 'TMP_JOB_EXPORTAR'
   AND log_date > SYSTIMESTAMP - INTERVAL '5' MINUTE
 ORDER BY log_id;

-- 3. Conferir o arquivo sem sair do banco: existe, tamanho, conteúdo; o .tmp sumiu.
-- Esperado: final existe = TRUE; tmp existe = FALSE; 3 linhas (cabeçalho + 2)
DECLARE
    v_existe  BOOLEAN;
    v_tamanho NUMBER;
    v_bloco   BINARY_INTEGER;
    v_arq     UTL_FILE.FILE_TYPE;
    v_linha   VARCHAR2(4000);
BEGIN
    UTL_FILE.FGETATTR('DIR_CARGA', 'tmp_vendas_202503.csv', v_existe, v_tamanho, v_bloco);
    DBMS_OUTPUT.PUT_LINE('final existe = ' || CASE WHEN v_existe THEN 'TRUE' ELSE 'FALSE' END
                         || ', ' || v_tamanho || ' bytes');
    UTL_FILE.FGETATTR('DIR_CARGA', 'tmp_vendas_202503.csv.tmp', v_existe, v_tamanho, v_bloco);
    DBMS_OUTPUT.PUT_LINE('tmp existe = ' || CASE WHEN v_existe THEN 'TRUE' ELSE 'FALSE' END);

    v_arq := UTL_FILE.FOPEN('DIR_CARGA', 'tmp_vendas_202503.csv', 'r');
    LOOP
        BEGIN
            UTL_FILE.GET_LINE(v_arq, v_linha);
            DBMS_OUTPUT.PUT_LINE(v_linha);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN EXIT;
        END;
    END LOOP;
    UTL_FILE.FCLOSE(v_arq);
END;
/

-- 4. Reprocessar o mesmo mês substitui o arquivo, não cria outro.
EXEC tmp_proc_exportar_vendas('2025-03-01')

-- 5. Limpeza: arquivo no servidor e procedure. O job se apagou (auto_drop).
EXEC UTL_FILE.FREMOVE('DIR_CARGA', 'tmp_vendas_202503.csv')
DROP PROCEDURE tmp_proc_exportar_vendas;
