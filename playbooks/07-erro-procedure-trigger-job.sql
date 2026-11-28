-- =============================================================================
-- Playbook: 07 — Erro em procedure, trigger ou job: ler a pilha, achar o dado
--           que provoca o erro, reproduzir sem efeito, histórico do scheduler
--           e DML error logging
-- Seção   : playbooks
-- Versão  : 19c (DBMS_SESSION.SLEEP exige 18c+; coluna ERRORS do histórico
--           do scheduler exige 12.2+)
-- Requer  : schema de exemplo (00-ambiente); CREATE JOB
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Erros provocados de propósito: ORA-01476 (divisão por zero, com a pilha
-- ORA-06512) e ORA-02290 (CHECK violada, registrada pelo DML error logging).
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN job_name      FORMAT A16
COLUMN status        FORMAT A10
COLUMN errors        FORMAT A70 TRUNCATED
COLUMN ora_err_mesg$ FORMAT A60 TRUNCATED
COLUMN ora_err_tag$  FORMAT A12
COLUMN id_pedido     FORMAT A9
COLUMN nr_item       FORMAT A7
COLUMN quantidade    FORMAT A10

-- -----------------------------------------------------------------------------
-- Cenário: itens copiados sem a CHECK de quantidade, com uma linha ruim.
-- Uma rotina de duas camadas calcula o preço médio por pedido.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb07_itens AS SELECT * FROM itens_pedido;
INSERT INTO tmp_pb07_itens VALUES (1013, 9, 8, 0, 32.50, 0);
COMMIT;

CREATE OR REPLACE PACKAGE tmp_pb07_calculo IS
    PROCEDURE preco_medio_pedido (p_id_pedido IN NUMBER);
    PROCEDURE todos;
END;
/
CREATE OR REPLACE PACKAGE BODY tmp_pb07_calculo IS
    FUNCTION medio (p_valor IN NUMBER, p_qtd IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN ROUND(p_valor / p_qtd, 2);
    END medio;

    PROCEDURE preco_medio_pedido (p_id_pedido IN NUMBER) IS
        v NUMBER;
    BEGIN
        FOR r IN (SELECT nr_item, quantidade, quantidade * preco_unitario AS valor
                    FROM tmp_pb07_itens WHERE id_pedido = p_id_pedido) LOOP
            v := medio(r.valor, r.quantidade);
        END LOOP;
    END preco_medio_pedido;

    PROCEDURE todos IS
    BEGIN
        FOR p IN (SELECT DISTINCT id_pedido FROM tmp_pb07_itens ORDER BY id_pedido) LOOP
            preco_medio_pedido(p.id_pedido);
        END LOOP;
    END todos;
END;
/

-- -----------------------------------------------------------------------------
-- 1. O erro como o usuário vê. Ler de cima para baixo: a primeira linha é o
--    erro; cada ORA-06512 é uma chamada, da mais interna para a mais externa.
-- Esperado: ORA-01476, depois ORA-06512 na linha 4 do corpo (MEDIO), na 12
--           (PRECO_MEDIO_PEDIDO), na 19 (TODOS) e no bloco anônimo. As linhas
--           12 e 19 aparecem duas vezes (Testado em 21c e 26ai); o que importa
--           é a ordem: de dentro para fora.
-- -----------------------------------------------------------------------------
EXEC tmp_pb07_calculo.todos

-- -----------------------------------------------------------------------------
-- 2. A pilha diz ONDE, não COM QUAL DADO. Rodar com tratamento que registra o
--    parâmetro e o backtrace (o que um log de produção deveria guardar).
-- Esperado: ERRO no pedido 1013 com ORA-01476 e o backtrace
-- -----------------------------------------------------------------------------
BEGIN
    FOR p IN (SELECT DISTINCT id_pedido FROM tmp_pb07_itens ORDER BY id_pedido) LOOP
        BEGIN
            tmp_pb07_calculo.preco_medio_pedido(p.id_pedido);
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('ERRO no pedido ' || p.id_pedido || ': ' || SQLERRM);
                DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
        END;
    END LOOP;
END;
/

-- 3. Com o parâmetro em mãos, a linha exata pelo dado.
-- Esperado: item 9 do pedido 1013, quantidade 0
SELECT id_pedido, nr_item, quantidade FROM tmp_pb07_itens
 WHERE id_pedido = 1013 AND quantidade = 0;

-- 4. Reproduzir sem efeito colateral: savepoint, chamada, rollback ao savepoint.
--    Numa rotina que grava, é assim que se repete o erro em teste (ou, com
--    muito cuidado, em produção) sem deixar nada gravado.
SAVEPOINT antes_da_reproducao;
-- Esperado: ORA-01476
EXEC tmp_pb07_calculo.preco_medio_pedido(1013)
ROLLBACK TO antes_da_reproducao;

-- -----------------------------------------------------------------------------
-- 5. O mesmo erro dentro de um job: ninguém vê a tela. A evidência fica no
--    histórico do scheduler.
-- -----------------------------------------------------------------------------
-- O histórico guarda execuções anteriores do mesmo nome de job (retenção de
-- dias): filtrar pelo instante de início desta investigação.
VARIABLE t_inicio VARCHAR2(40)
EXEC :t_inicio := TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM')

BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name   => 'TMP_PB07_JOB',
        job_type   => 'PLSQL_BLOCK',
        job_action => 'BEGIN tmp_pb07_calculo.todos; END;',
        enabled    => TRUE,
        auto_drop  => FALSE);
END;
/

-- Espera o job terminar (no máximo 60 s).
DECLARE
    v_n PLS_INTEGER := 0;
BEGIN
    FOR i IN 1 .. 60 LOOP
        SELECT COUNT(*) INTO v_n FROM user_scheduler_job_run_details
         WHERE job_name = 'TMP_PB07_JOB' AND log_date >= TO_TIMESTAMP_TZ(:t_inicio, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM');
        EXIT WHEN v_n > 0;
        DBMS_SESSION.SLEEP(1);
    END LOOP;
END;
/

-- Esperado: TMP_PB07_JOB FAILED, error# 1476, ERRORS com a pilha completa
SELECT job_name, status, error#, errors
  FROM user_scheduler_job_run_details
 WHERE job_name = 'TMP_PB07_JOB' AND log_date >= TO_TIMESTAMP_TZ(:t_inicio, 'YYYY-MM-DD HH24:MI:SS.FF TZH:TZM');

-- Visão de saúde dos jobs: falhas consecutivas e próxima execução.
-- Esperado: TMP_PB07_JOB com failure_count 1
SELECT job_name, enabled, state, run_count, failure_count
  FROM user_scheduler_jobs
 WHERE job_name = 'TMP_PB07_JOB';

EXEC DBMS_SCHEDULER.DROP_JOB('TMP_PB07_JOB')

-- -----------------------------------------------------------------------------
-- 6. Carga em lote que falha "em algum lugar" entre milhares de linhas:
--    DML error logging grava as linhas rejeitadas com o motivo e segue.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb07_destino (
    id_pedido  NUMBER(8),
    nr_item    NUMBER(3),
    quantidade NUMBER(10,3) CONSTRAINT ck_tmp_pb07_qtd CHECK (quantidade > 0)
);

EXEC DBMS_ERRLOG.CREATE_ERROR_LOG(dml_table_name => 'TMP_PB07_DESTINO', err_log_table_name => 'TMP_PB07_ERROS')

-- Esperado: 54 linhas criadas (a ruim foi para a tabela de erros)
INSERT INTO tmp_pb07_destino (id_pedido, nr_item, quantidade)
SELECT id_pedido, nr_item, quantidade FROM tmp_pb07_itens
   LOG ERRORS INTO tmp_pb07_erros ('carga-teste') REJECT LIMIT UNLIMITED;

-- Esperado: 1 linha, ORA-02290, pedido 1013 item 9. As colunas de dado da
-- tabela de erros são VARCHAR2: guardam o valor que não entrou, como texto.
SELECT ora_err_number$, ora_err_mesg$, ora_err_tag$, id_pedido, nr_item, quantidade
  FROM tmp_pb07_erros;

ROLLBACK;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb07_erros PURGE;
DROP TABLE tmp_pb07_destino PURGE;
DROP PACKAGE tmp_pb07_calculo;
DROP TABLE tmp_pb07_itens PURGE;
