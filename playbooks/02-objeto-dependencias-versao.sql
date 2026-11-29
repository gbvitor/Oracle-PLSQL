-- =============================================================================
-- Playbook: 02 — Investigar objeto: status, datas, dependências, triggers,
--           ordem de disparo e versão do código realmente implantada
-- Seção   : playbooks
-- Versão  : 19c (FOLLOWS exige 11g+)
-- Requer  : schema de exemplo (00-ambiente)
-- Teste   : automatico
-- Validado: exemplo original em 21c XE e 26ai Free (2026-11-28);
--           novas asserções de compilação ainda não executadas
--
-- Simula um pequeno sistema (tabela, view, procedure e três triggers), aplica
-- um "ajuste direto em produção" e mostra como o dicionário denuncia cada passo.
-- A parte 6 provoca de propósito um erro de compilação (ORA-00904 dentro de
-- USER_ERRORS) para mostrar como ler o motivo.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN object_name      FORMAT A22
COLUMN object_type      FORMAT A10
COLUMN status           FORMAT A8
COLUMN criado           FORMAT A17
COLUMN ultimo_ddl       FORMAT A17
COLUMN arvore           FORMAT A40
COLUMN trigger_name     FORMAT A22
COLUMN trigger_type     FORMAT A16
COLUMN triggering_event FORMAT A26
COLUMN referenced_trigger_name FORMAT A22
COLUMN impressao        FORMAT 999999999999999
COLUMN name             FORMAT A20
COLUMN type             FORMAT A10
COLUMN ordering_type    FORMAT A8
COLUMN situacao         FORMAT A10
COLUMN texto_antes      FORMAT A45 TRUNCATED
COLUMN texto_agora      FORMAT A45 TRUNCATED
COLUMN text             FORMAT A70 TRUNCATED

-- -----------------------------------------------------------------------------
-- Montagem do cenário
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb02_precos AS
SELECT id_produto, nome, preco_unitario, CAST(NULL AS DATE) AS alterado_em
  FROM produtos;

CREATE OR REPLACE VIEW tmp_pb02_v_precos AS
SELECT id_produto, nome, preco_unitario FROM tmp_pb02_precos;

CREATE OR REPLACE PROCEDURE tmp_pb02_reajustar (p_pct IN NUMBER) IS
BEGIN
    UPDATE tmp_pb02_precos
       SET preco_unitario = ROUND(preco_unitario * (1 + p_pct / 100), 2);
END;
/

CREATE OR REPLACE TRIGGER tmp_pb02_trg_data
    BEFORE UPDATE ON tmp_pb02_precos FOR EACH ROW
BEGIN
    :NEW.alterado_em := SYSDATE;
END;
/

-- Segundo trigger do mesmo tipo: sem FOLLOWS, a ordem entre os dois não é garantida.
CREATE OR REPLACE TRIGGER tmp_pb02_trg_teto
    BEFORE UPDATE ON tmp_pb02_precos FOR EACH ROW
    FOLLOWS tmp_pb02_trg_data
BEGIN
    IF :NEW.preco_unitario > 5000 THEN
        :NEW.preco_unitario := 5000;
    END IF;
END;
/

-- Terceiro trigger, desabilitado: existe, aparece no dicionário, não dispara.
CREATE OR REPLACE TRIGGER tmp_pb02_trg_bloqueio
    BEFORE DELETE ON tmp_pb02_precos
    DISABLE
BEGIN
    RAISE_APPLICATION_ERROR(-20001, 'Exclusao de preco nao permitida');
END;
/

-- -----------------------------------------------------------------------------
-- 1. Ficha dos objetos: tipo, status, criação e último DDL.
--    LAST_DDL_TIME muda com CREATE OR REPLACE, ALTER ... COMPILE, GRANT e
--    REVOKE; não é "data da última alteração do código" com precisão. Para
--    isso, compare o texto (parte 4).
-- Esperado: 6 objetos TMP_PB02_, todos VALID
-- -----------------------------------------------------------------------------
SELECT object_name, object_type, status,
       TO_CHAR(created, 'DD/MM/YY HH24:MI:SS')       AS criado,
       TO_CHAR(last_ddl_time, 'DD/MM/YY HH24:MI:SS') AS ultimo_ddl
  FROM user_objects
 WHERE object_name LIKE 'TMP_PB02%'
 ORDER BY object_type, object_name;

-- -----------------------------------------------------------------------------
-- 2. Quem depende da tabela, em árvore (o que pode quebrar se ela mudar).
-- Esperado: TMP_PB02_PRECOS com VIEW, PROCEDURE e os três TRIGGERs abaixo;
-- TRG_TETO aparece também debaixo de TRG_DATA: o FOLLOWS cria dependência
-- entre os dois triggers.
-- -----------------------------------------------------------------------------
SELECT LPAD(' ', 2 * (LEVEL - 1)) || name || ' (' || type || ')' AS arvore
  FROM (SELECT name, type, referenced_name
          FROM user_dependencies
         WHERE referenced_type <> 'NON-EXISTENT'
        UNION ALL
        SELECT 'TMP_PB02_PRECOS', 'TABLE', NULL FROM dual)
 START WITH name = 'TMP_PB02_PRECOS' AND referenced_name IS NULL
CONNECT BY NOCYCLE PRIOR name = referenced_name
 ORDER SIBLINGS BY name;

-- -----------------------------------------------------------------------------
-- 3. Triggers da tabela: momento, evento, status e ordem declarada.
--    Antes de investigar "o valor muda sozinho", liste os triggers.
-- Esperado: TRG_BLOQUEIO DISABLED; TRG_DATA e TRG_TETO ENABLED (BEFORE EACH ROW, UPDATE)
-- -----------------------------------------------------------------------------
SELECT trigger_name, trigger_type, triggering_event, status
  FROM user_triggers
 WHERE table_name = 'TMP_PB02_PRECOS'
 ORDER BY trigger_name;

-- Esperado: TMP_PB02_TRG_TETO FOLLOWS TMP_PB02_TRG_DATA
SELECT trigger_name, ordering_type, referenced_trigger_name
  FROM user_trigger_ordering
 WHERE trigger_name LIKE 'TMP_PB02%';

-- -----------------------------------------------------------------------------
-- 4. Qual versão do código está implantada?
--    Guarda-se uma "foto" do fonte (no trabalho real: o arquivo do repositório,
--    ou USER_SOURCE de outro ambiente). Depois alguém aplica um ajuste direto.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb02_foto_fonte AS
SELECT name, type, line, text FROM user_source WHERE name = 'TMP_PB02_REAJUSTAR';

-- Impressão digital do fonte: linhas e soma de hashes por linha. O mesmo texto
-- dá o mesmo número em qualquer banco; uma vírgula muda o número. Não é hash
-- criptográfico (serve para detectar diferença, não para provar integridade).
-- Esperado: 5 linhas e 11350925483 (o mesmo número em 21c e 26ai: Testado)
SELECT name, COUNT(*) AS linhas, SUM(ORA_HASH(line || '|' || text)) AS impressao
  FROM user_source
 WHERE name = 'TMP_PB02_REAJUSTAR'
 GROUP BY name;

-- O "ajuste direto em produção": arredondamento trocado sem passar pelo repositório.
CREATE OR REPLACE PROCEDURE tmp_pb02_reajustar (p_pct IN NUMBER) IS
BEGIN
    UPDATE tmp_pb02_precos
       SET preco_unitario = TRUNC(preco_unitario * (1 + p_pct / 100), 2);
END;
/

-- Esperado: mesma quantidade de linhas, impressão diferente (12900059569)
SELECT name, COUNT(*) AS linhas, SUM(ORA_HASH(line || '|' || text)) AS impressao
  FROM user_source
 WHERE name = 'TMP_PB02_REAJUSTAR'
 GROUP BY name;

-- Onde exatamente mudou: comparação linha a linha com a foto.
-- Esperado: linha 4, ROUND na foto e TRUNC agora
SELECT NVL(a.line, f.line) AS linha,
       CASE WHEN f.line IS NULL THEN 'NOVA'
            WHEN a.line IS NULL THEN 'REMOVIDA'
            ELSE 'ALTERADA' END AS situacao,
       TRIM(f.text) AS texto_antes,
       TRIM(a.text) AS texto_agora
  FROM (SELECT line, text FROM user_source WHERE name = 'TMP_PB02_REAJUSTAR') a
  FULL OUTER JOIN tmp_pb02_foto_fonte f ON f.line = a.line
 WHERE DECODE(a.text, f.text, 0, 1) = 1
 ORDER BY linha;

-- -----------------------------------------------------------------------------
-- 5. Invalidação em cascata: mudar o tipo de uma coluna usada invalida quem a usa.
--    Desde o 11g a dependência é fina: acrescentar coluna que ninguém usa não
--    invalida nada; mudar coluna usada, sim.
-- -----------------------------------------------------------------------------
ALTER TABLE tmp_pb02_precos MODIFY (preco_unitario NUMBER(12,2));

-- Esperado (21c e 26ai): VIEW, PROCEDURE, TRG_TETO e TRG_BLOQUEIO INVALID;
-- TRG_DATA continua VALID. Note que TRG_BLOQUEIO nem usa a coluna: a regra de
-- quem é invalidado é do Oracle e pode mudar entre versões. Não deduza; consulte.
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name LIKE 'TMP_PB02%' AND object_type <> 'TABLE'
 ORDER BY object_type, object_name;

-- Objeto inválido se recompila sozinho no próximo uso. Usar a procedure:
EXEC tmp_pb02_reajustar(0)
ROLLBACK;

-- Esperado: TMP_PB02_REAJUSTAR VALID de novo (os outros, quando forem usados ou compilados)
SELECT object_name, status FROM user_objects WHERE object_name = 'TMP_PB02_REAJUSTAR';

-- Recompilar tudo que estiver inválido no schema, sem esperar o uso:
EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE)

-- Esperado: nenhum objeto TMP_PB02 inválido
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name LIKE 'TMP_PB02%' AND status <> 'VALID';

-- -----------------------------------------------------------------------------
-- 6. Quando a recompilação falha: USER_ERRORS diz linha e motivo.
--    Remover a coluna usada quebra a view e a procedure de vez (erro de compilação).
-- -----------------------------------------------------------------------------
-- Antes da falha intencional, verificar que todos os objetos do cenário estão válidos.
DECLARE
    v_invalidos NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_invalidos FROM user_objects
     WHERE object_name LIKE 'TMP_PB02%' AND status <> 'VALID';
    IF v_invalidos <> 0 THEN
        DBMS_OUTPUT.PUT_LINE('FALHOU: objeto inválido antes da falha intencional');
    END IF;
END;
/
ALTER TABLE tmp_pb02_precos DROP COLUMN preco_unitario;
-- Esperado: advertência de erros de compilação na procedure, demonstrada em USER_ERRORS.
ALTER PROCEDURE tmp_pb02_reajustar COMPILE;

DECLARE
    v_erros NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_erros FROM user_errors
     WHERE name = 'TMP_PB02_REAJUSTAR' AND type = 'PROCEDURE'
       AND attribute = 'ERROR' AND text LIKE '%ORA-00904%';
    IF v_erros = 0 THEN
        DBMS_OUTPUT.PUT_LINE('FALHOU: erro de compilação esperado não encontrado');
    END IF;
END;
/

-- Esperado: linhas de erro da procedure (ORA-00904 identificador inválido)
SELECT name, type, line, position, text
  FROM user_errors
 WHERE name LIKE 'TMP_PB02%'
 ORDER BY name, sequence;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP VIEW tmp_pb02_v_precos;
DROP PROCEDURE tmp_pb02_reajustar;
DROP TABLE tmp_pb02_foto_fonte PURGE;
DROP TABLE tmp_pb02_precos PURGE;
