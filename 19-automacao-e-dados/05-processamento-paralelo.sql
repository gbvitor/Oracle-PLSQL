-- =============================================================================
-- Tópico : Processamento paralelo com DBMS_PARALLEL_EXECUTE — chunks por
--          número e por ROWID, falha em um chunk, retomada, limpeza
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : CREATE JOB e CREATE TABLE (00-ambiente); JOB_QUEUE_PROCESSES > 0
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
--
-- Uma tabela gerada de 20.000 linhas é atualizada em pedaços (chunks), cada
-- um numa transação própria, por jobs do agendador rodando em paralelo.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN task_name     FORMAT A16
COLUMN status        FORMAT A22
COLUMN error_message FORMAT A60

CREATE TABLE tmp_pe_lancamentos (
    id        NUMBER        CONSTRAINT pk_tmp_pe_lancamentos PRIMARY KEY,
    valor     NUMBER(12,2)  NOT NULL,
    valor_ajustado NUMBER(12,2),
    CONSTRAINT ck_tmp_pe_ajuste CHECK (valor_ajustado < 1000000)
);

INSERT INTO tmp_pe_lancamentos (id, valor)
SELECT LEVEL, MOD(LEVEL, 97) + 0.5 FROM dual CONNECT BY LEVEL <= 20000;

-- Um valor absurdo, como os que aparecem em dado real: o ajuste dele vai violar a CHECK.
UPDATE tmp_pe_lancamentos SET valor = 2000000 WHERE id = 12345;
COMMIT;

-- -----------------------------------------------------------------------------
-- 1. Chunks por faixa de número (a chave). Cada execução recebe :start_id e
--    :end_id — os nomes dos binds são fixos.
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_PARALLEL_EXECUTE.CREATE_TASK('TMP_PE_AJUSTE');
    DBMS_PARALLEL_EXECUTE.CREATE_CHUNKS_BY_NUMBER_COL(
        task_name    => 'TMP_PE_AJUSTE',
        table_owner  => USER,
        table_name   => 'TMP_PE_LANCAMENTOS',
        table_column => 'ID',
        chunk_size   => 5000);
END;
/

-- Esperado: 4 chunks UNASSIGNED, de 5000 ids cada
SELECT chunk_id, status, start_id, end_id
  FROM user_parallel_execute_chunks
 WHERE task_name = 'TMP_PE_AJUSTE'
 ORDER BY chunk_id;

-- A instrução é idempotente (só ajusta o que ainda não foi ajustado): um chunk
-- pode rodar de novo sem efeito duplicado.
BEGIN
    DBMS_PARALLEL_EXECUTE.RUN_TASK(
        task_name      => 'TMP_PE_AJUSTE',
        sql_stmt       => 'UPDATE tmp_pe_lancamentos
                              SET valor_ajustado = valor * 1.1
                            WHERE id BETWEEN :start_id AND :end_id
                              AND valor_ajustado IS NULL',
        language_flag  => DBMS_SQL.NATIVE,
        parallel_level => 2);
END;
/

-- Esperado: FINISHED_WITH_ERROR
SELECT task_name, status FROM user_parallel_execute_tasks WHERE task_name = 'TMP_PE_AJUSTE';

-- Esperado: três chunks PROCESSED e um PROCESSED_WITH_ERROR (ids 10001 a 15000) com ORA-02290
SELECT chunk_id, status, start_id, end_id, error_code, error_message
  FROM user_parallel_execute_chunks
 WHERE task_name = 'TMP_PE_AJUSTE'
 ORDER BY chunk_id;

-- Os chunks bons já estão gravados (cada um teve seu COMMIT); o ruim, não.
-- Esperado: 15000 ajustadas, 5000 pendentes
SELECT COUNT(valor_ajustado) AS ajustadas, COUNT(*) - COUNT(valor_ajustado) AS pendentes
  FROM tmp_pe_lancamentos;

-- -----------------------------------------------------------------------------
-- 2. Corrigir o dado e retomar: RESUME_TASK roda de novo, com a mesma instrução,
--    só os chunks que não terminaram bem.
-- -----------------------------------------------------------------------------
UPDATE tmp_pe_lancamentos SET valor = 20 WHERE id = 12345;
COMMIT;

EXEC DBMS_PARALLEL_EXECUTE.RESUME_TASK('TMP_PE_AJUSTE')

-- Esperado: FINISHED; 20000 ajustadas, 0 pendentes
SELECT task_name, status FROM user_parallel_execute_tasks WHERE task_name = 'TMP_PE_AJUSTE';
SELECT COUNT(valor_ajustado) AS ajustadas, COUNT(*) - COUNT(valor_ajustado) AS pendentes
  FROM tmp_pe_lancamentos;

EXEC DBMS_PARALLEL_EXECUTE.DROP_TASK('TMP_PE_AJUSTE')

-- -----------------------------------------------------------------------------
-- 3. Chunks por ROWID: não exige coluna numérica bem distribuída; divide pelos
--    blocos da tabela. chunk_size é em blocos (by_row => FALSE) ou linhas (TRUE).
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_PARALLEL_EXECUTE.CREATE_TASK('TMP_PE_ROWID');
    DBMS_PARALLEL_EXECUTE.CREATE_CHUNKS_BY_ROWID(
        task_name   => 'TMP_PE_ROWID',
        table_owner => USER,
        table_name  => 'TMP_PE_LANCAMENTOS',
        by_row      => TRUE,
        chunk_size  => 4000);
    DBMS_PARALLEL_EXECUTE.RUN_TASK('TMP_PE_ROWID',
        'UPDATE tmp_pe_lancamentos SET valor_ajustado = ROUND(valor_ajustado, 0)
          WHERE ROWID BETWEEN :start_id AND :end_id',
        DBMS_SQL.NATIVE, parallel_level => 2);
END;
/

-- Esperado: FINISHED; vários chunks, todos PROCESSED (o número depende dos blocos)
SELECT t.task_name, t.status, COUNT(c.chunk_id) AS chunks,
       SUM(CASE WHEN c.status = 'PROCESSED' THEN 1 ELSE 0 END) AS processados
  FROM user_parallel_execute_tasks t
  JOIN user_parallel_execute_chunks c ON c.task_name = t.task_name
 WHERE t.task_name = 'TMP_PE_ROWID'
 GROUP BY t.task_name, t.status;

-- -----------------------------------------------------------------------------
-- 4. Limpeza.
-- -----------------------------------------------------------------------------
EXEC DBMS_PARALLEL_EXECUTE.DROP_TASK('TMP_PE_ROWID')
DROP TABLE tmp_pe_lancamentos PURGE;
