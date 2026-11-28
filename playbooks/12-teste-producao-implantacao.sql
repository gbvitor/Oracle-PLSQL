-- =============================================================================
-- Playbook: 12 — Comparar teste × produção e implantar uma alteração com
--           controle: pré-condição, foto antes, script que para no primeiro
--           erro, verificação depois e retorno testado
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : schema de exemplo (00-ambiente)
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Os dois "ambientes" são simulados no mesmo schema por prefixo:
--   tmp_pb12_hml_*  (homologação)   tmp_pb12_prd_*  (produção)
-- No trabalho real, a comparação é entre dois schemas (ALL_ com OWNER), dois
-- bancos (via DB link ou fotos exportadas) — ver o kit e a seção 20.
-- =============================================================================

SET LINESIZE 200
SET SERVEROUTPUT ON SIZE UNLIMITED
COLUMN coluna     FORMAT A16
COLUMN tipo_hml   FORMAT A16
COLUMN tipo_prd   FORMAT A16
COLUMN situacao   FORMAT A22
COLUMN lado       FORMAT A10
COLUMN chave      FORMAT A16
COLUMN column_name FORMAT A14
COLUMN data_type  FORMAT A10
COLUMN valor      FORMAT A10

-- Cenário: a homologação já recebeu uma mudança que a produção não tem.
CREATE TABLE tmp_pb12_prd_clientes (
    id_cliente NUMBER(6) PRIMARY KEY, nome VARCHAR2(100) NOT NULL, uf CHAR(2) NOT NULL);
CREATE TABLE tmp_pb12_hml_clientes (
    id_cliente NUMBER(6) PRIMARY KEY, nome VARCHAR2(150) NOT NULL, uf CHAR(2) NOT NULL,
    segmento VARCHAR2(10) DEFAULT 'VAREJO' NOT NULL);
CREATE TABLE tmp_pb12_prd_parametros (chave VARCHAR2(30) PRIMARY KEY, valor VARCHAR2(100));
CREATE TABLE tmp_pb12_hml_parametros (chave VARCHAR2(30) PRIMARY KEY, valor VARCHAR2(100));
INSERT INTO tmp_pb12_prd_parametros VALUES ('DIAS_VENCIMENTO', '30');
INSERT INTO tmp_pb12_prd_parametros VALUES ('LIMITE_PADRAO', '5000');
INSERT INTO tmp_pb12_hml_parametros VALUES ('DIAS_VENCIMENTO', '28');
INSERT INTO tmp_pb12_hml_parametros VALUES ('LIMITE_PADRAO', '5000');
INSERT INTO tmp_pb12_hml_parametros VALUES ('SEGMENTO_PADRAO', 'VAREJO');
INSERT INTO tmp_pb12_prd_clientes SELECT id_cliente, nome, uf FROM clientes;
COMMIT;

-- -----------------------------------------------------------------------------
-- 1. Estrutura: colunas de uma tabela nos dois ambientes.
-- Esperado: NOME com tamanho diferente; SEGMENTO só em HML
-- -----------------------------------------------------------------------------
WITH h AS (SELECT column_name, data_type || '(' || NVL(data_precision, char_length) || ')' AS tipo, nullable
             FROM user_tab_columns WHERE table_name = 'TMP_PB12_HML_CLIENTES'),
     p AS (SELECT column_name, data_type || '(' || NVL(data_precision, char_length) || ')' AS tipo, nullable
             FROM user_tab_columns WHERE table_name = 'TMP_PB12_PRD_CLIENTES')
SELECT NVL(h.column_name, p.column_name) AS coluna, h.tipo AS tipo_hml, p.tipo AS tipo_prd,
       CASE WHEN p.column_name IS NULL THEN 'SO EM HML'
            WHEN h.column_name IS NULL THEN 'SO EM PRD'
            WHEN h.tipo <> p.tipo THEN 'TIPO/TAMANHO DIFERENTE'
            WHEN h.nullable <> p.nullable THEN 'NULIDADE DIFERENTE' END AS situacao
  FROM h FULL OUTER JOIN p ON p.column_name = h.column_name
 WHERE p.column_name IS NULL OR h.column_name IS NULL
    OR h.tipo <> p.tipo OR h.nullable <> p.nullable
 ORDER BY 1;

-- -----------------------------------------------------------------------------
-- 2. Dados de referência (parâmetros, tabelas de domínio): MINUS nos dois sentidos.
-- Esperado: DIAS_VENCIMENTO diferente (28 × 30); SEGMENTO_PADRAO só em HML
-- -----------------------------------------------------------------------------
SELECT 'SO EM HML' AS lado, chave, valor FROM
      (SELECT chave, valor FROM tmp_pb12_hml_parametros
       MINUS
       SELECT chave, valor FROM tmp_pb12_prd_parametros)
UNION ALL
SELECT 'SO EM PRD', chave, valor FROM
      (SELECT chave, valor FROM tmp_pb12_prd_parametros
       MINUS
       SELECT chave, valor FROM tmp_pb12_hml_parametros)
 ORDER BY 2, 1;

-- -----------------------------------------------------------------------------
-- 3. Implantação controlada da mudança em PRD. Daqui até o passo 3e, qualquer
--    erro encerra o script com ROLLBACK: nada de "continuar e ver no fim".
-- -----------------------------------------------------------------------------
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

-- 3a. Pré-condição: o ambiente está no estado que o script espera? Rodar o
--     script duas vezes, ou no ambiente errado, para aqui (ORA-20001).
DECLARE
    v_n PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_n FROM user_tab_columns
     WHERE table_name = 'TMP_PB12_PRD_CLIENTES' AND column_name = 'SEGMENTO';
    IF v_n > 0 THEN
        RAISE_APPLICATION_ERROR(-20001, 'Pre-condicao falhou: SEGMENTO ja existe');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Pre-condicao OK');
END;
/

-- 3b. Foto antes: estrutura e dados que a mudança toca. É o plano de retorno.
CREATE TABLE tmp_pb12_prd_clientes_bkp AS SELECT * FROM tmp_pb12_prd_clientes;
CREATE TABLE tmp_pb12_prd_parametros_bkp AS SELECT * FROM tmp_pb12_prd_parametros;

-- 3c. A mudança.
ALTER TABLE tmp_pb12_prd_clientes MODIFY (nome VARCHAR2(150));
ALTER TABLE tmp_pb12_prd_clientes ADD (segmento VARCHAR2(10) DEFAULT 'VAREJO' NOT NULL);
MERGE INTO tmp_pb12_prd_parametros d
USING tmp_pb12_hml_parametros o ON (d.chave = o.chave)
 WHEN MATCHED THEN UPDATE SET d.valor = o.valor WHERE DECODE(d.valor, o.valor, 0, 1) = 1
 WHEN NOT MATCHED THEN INSERT (chave, valor) VALUES (o.chave, o.valor);
COMMIT;

-- 3d. Verificação depois: o mesmo teste do passo 1 e do passo 2 tem que voltar vazio.
DECLARE
    v_dif PLS_INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_dif FROM (
        SELECT column_name, data_type, char_length, nullable FROM user_tab_columns
         WHERE table_name = 'TMP_PB12_HML_CLIENTES'
        MINUS
        SELECT column_name, data_type, char_length, nullable FROM user_tab_columns
         WHERE table_name = 'TMP_PB12_PRD_CLIENTES');
    SELECT v_dif + COUNT(*) INTO v_dif FROM (
        SELECT chave, valor FROM tmp_pb12_hml_parametros
        MINUS
        SELECT chave, valor FROM tmp_pb12_prd_parametros);
    IF v_dif > 0 THEN
        RAISE_APPLICATION_ERROR(-20002, 'Verificacao falhou: ' || v_dif || ' diferencas');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Verificacao pos-implantacao OK');
END;
/

-- Esperado: 12 clientes, todos VAREJO (o DEFAULT preencheu as linhas existentes)
SELECT segmento, COUNT(*) FROM tmp_pb12_prd_clientes GROUP BY segmento;

WHENEVER SQLERROR CONTINUE

-- -----------------------------------------------------------------------------
-- 4. Retorno (rollback de implantação). DDL não se desfaz com ROLLBACK: o
--    retorno é outro script, escrito e TESTADO antes da implantação.
--    Atenção: voltar NOME para 100 só funciona se nenhum nome novo passar de 100.
-- -----------------------------------------------------------------------------
ALTER TABLE tmp_pb12_prd_clientes DROP COLUMN segmento;
ALTER TABLE tmp_pb12_prd_clientes MODIFY (nome VARCHAR2(100));
DELETE FROM tmp_pb12_prd_parametros;
INSERT INTO tmp_pb12_prd_parametros SELECT * FROM tmp_pb12_prd_parametros_bkp;
COMMIT;

-- Esperado: de volta ao estado inicial — as mesmas diferenças do passo 1
SELECT column_name, data_type, char_length FROM user_tab_columns
 WHERE table_name = 'TMP_PB12_PRD_CLIENTES' ORDER BY column_id;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb12_prd_parametros_bkp PURGE;
DROP TABLE tmp_pb12_prd_clientes_bkp PURGE;
DROP TABLE tmp_pb12_hml_parametros PURGE;
DROP TABLE tmp_pb12_prd_parametros PURGE;
DROP TABLE tmp_pb12_hml_clientes PURGE;
DROP TABLE tmp_pb12_prd_clientes PURGE;
