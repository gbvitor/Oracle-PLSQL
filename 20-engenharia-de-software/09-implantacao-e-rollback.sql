-- =============================================================================
-- Tópico : Implantação controlada — verificações prévias, foto do código antes,
--          rollback de código a partir da foto, backup e restauração de dados
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); SELECT_CATALOG_ROLE (V$ACCESS,
--          V$LOCKED_OBJECT)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET LONG 20000
COLUMN objeto      FORMAT A26
COLUMN tipo        FORMAT A14
COLUMN dependente  FORMAT A26
COLUMN owner       FORMAT A12
COLUMN versao      FORMAT A20
COLUMN texto       FORMAT A80

-- A "versão 1" em produção: uma function e uma view que depende dela.
CREATE OR REPLACE FUNCTION tmp_preco_final (p_preco IN NUMBER, p_desc IN NUMBER) RETURN NUMBER IS
BEGIN
    RETURN ROUND(p_preco * (1 - p_desc / 100), 2);   -- v1
END tmp_preco_final;
/
CREATE OR REPLACE VIEW tmp_vw_itens AS
SELECT id_pedido, nr_item, tmp_preco_final(preco_unitario, pct_desconto) AS preco_final
  FROM itens_pedido;

-- -----------------------------------------------------------------------------
-- 1. Verificações ANTES de implantar.
-- -----------------------------------------------------------------------------
-- 1a. O schema já tem inválidos? (Se tem, separe o que é seu do que já estava.)
-- Esperado: nenhuma linha
SELECT object_type AS tipo, object_name AS objeto FROM user_objects WHERE status = 'INVALID';

-- 1b. Quem depende do que vou mudar (análise de impacto).
-- Esperado: TMP_VW_ITENS (VIEW) depende de TMP_PRECO_FINAL
SELECT name AS dependente, type AS tipo, referenced_name AS objeto
  FROM user_dependencies
 WHERE referenced_name = 'TMP_PRECO_FINAL';

-- 1c. Alguém está EXECUTANDO o objeto agora? Recompilar espera essas sessões
--     (library cache pin) e quem estiver esperando trava junto.
-- Esperado: nenhuma linha neste laboratório
SELECT a.sid, a.owner, a.object AS objeto, a.type AS tipo
  FROM v$access a
 WHERE a.owner = USER AND a.object = 'TMP_PRECO_FINAL'
   AND a.sid <> SYS_CONTEXT('USERENV', 'SID');

-- 1d. Alguma tabela que o pacote altera está travada por outra transação?
--     ALTER TABLE em tabela com transação aberta espera ou falha (ORA-00054).
-- Esperado: nenhuma linha neste laboratório
SELECT o.object_name AS objeto, l.session_id AS sid, l.locked_mode
  FROM v$locked_object l JOIN user_objects o ON o.object_id = l.object_id
 WHERE l.session_id <> SYS_CONTEXT('USERENV', 'SID');

-- -----------------------------------------------------------------------------
-- 2. Foto do código antes: o DDL atual de cada objeto que o pacote vai tocar.
--    Em tabela (consulta fácil) e, em projeto real, também em arquivo (spool).
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_bkp_fonte (
    implantacao  VARCHAR2(30)  NOT NULL,
    tipo         VARCHAR2(30)  NOT NULL,
    objeto       VARCHAR2(128) NOT NULL,
    momento      TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    last_ddl     DATE,
    ddl          CLOB,
    CONSTRAINT pk_tmp_bkp_fonte PRIMARY KEY (implantacao, tipo, objeto)
);

INSERT INTO tmp_bkp_fonte (implantacao, tipo, objeto, last_ddl, ddl)
SELECT 'IMPL-2026-11-28', o.object_type, o.object_name, o.last_ddl_time,
       DBMS_METADATA.GET_DDL(REPLACE(o.object_type, ' ', '_'), o.object_name)
  FROM user_objects o
 WHERE o.object_name IN ('TMP_PRECO_FINAL', 'TMP_VW_ITENS');
COMMIT;

-- Esperado: FUNCTION e VIEW guardadas
SELECT tipo, objeto, DBMS_LOB.GETLENGTH(ddl) AS tamanho FROM tmp_bkp_fonte ORDER BY tipo;

-- -----------------------------------------------------------------------------
-- 3. Implantação da versão 2, com DDL_LOCK_TIMEOUT: espera até 10 s por trava em
--    vez de falhar na hora com ORA-00054 (vale para DDL em tabela).
-- -----------------------------------------------------------------------------
ALTER SESSION SET DDL_LOCK_TIMEOUT = 10;

CREATE OR REPLACE FUNCTION tmp_preco_final (p_preco IN NUMBER, p_desc IN NUMBER) RETURN NUMBER IS
BEGIN
    RETURN TRUNC(p_preco * (1 - p_desc / 100), 2);   -- v2: trunca em vez de arredondar
END tmp_preco_final;
/

-- 4. Verificação depois: nada inválido, e o comportamento mudou como previsto.
-- Esperado: nenhuma linha inválida (a view revalida sozinha no primeiro uso)
SELECT object_type AS tipo, object_name AS objeto FROM user_objects WHERE status = 'INVALID'
   AND object_name LIKE 'TMP\_%' ESCAPE '\';
-- Esperado: 9,85 (a v1 daria 9,86)
SELECT tmp_preco_final(10.95, 10) AS v2 FROM dual;

-- -----------------------------------------------------------------------------
-- 5. Rollback de CÓDIGO: reaplica o DDL guardado na foto.
-- -----------------------------------------------------------------------------
DECLARE
    v_ddl CLOB;
BEGIN
    SELECT ddl INTO v_ddl FROM tmp_bkp_fonte
     WHERE implantacao = 'IMPL-2026-11-28' AND objeto = 'TMP_PRECO_FINAL';
    EXECUTE IMMEDIATE v_ddl;
    DBMS_OUTPUT.PUT_LINE('TMP_PRECO_FINAL restaurada da foto IMPL-2026-11-28');
END;
/

-- Esperado: 9,86 (v1 de volta) e o comentário "-- v1" no fonte
SELECT tmp_preco_final(10.95, 10) AS depois_do_rollback FROM dual;
SELECT TRIM(text) AS texto FROM user_source WHERE name = 'TMP_PRECO_FINAL' AND text LIKE '%RETURN%ROUND%';

-- -----------------------------------------------------------------------------
-- 6. Rollback de DADOS: correção em massa com cópia das linhas afetadas.
--    Flashback (13-administracao/09) depende do undo disponível; a cópia não.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_bkp_itens_20261128 AS
SELECT * FROM itens_pedido WHERE pct_desconto > 0;

UPDATE itens_pedido SET pct_desconto = 0 WHERE pct_desconto > 0;
-- Esperado: 0 itens com desconto depois da "correção"
SELECT COUNT(*) AS com_desconto FROM itens_pedido WHERE pct_desconto > 0;

-- Desfazer pela cópia (funciona mesmo depois do COMMIT e de dias passados).
MERGE INTO itens_pedido i
USING tmp_bkp_itens_20261128 b
   ON (i.id_pedido = b.id_pedido AND i.nr_item = b.nr_item)
 WHEN MATCHED THEN UPDATE SET i.pct_desconto = b.pct_desconto;

-- Esperado: a mesma contagem da cópia, nas duas colunas
SELECT (SELECT COUNT(*) FROM itens_pedido WHERE pct_desconto > 0) AS restaurados,
       (SELECT COUNT(*) FROM tmp_bkp_itens_20261128)              AS na_copia
  FROM dual;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
ROLLBACK;
ALTER SESSION SET DDL_LOCK_TIMEOUT = 0;
DROP TABLE tmp_bkp_itens_20261128 PURGE;
DROP TABLE tmp_bkp_fonte PURGE;
DROP VIEW tmp_vw_itens;
DROP FUNCTION tmp_preco_final;
