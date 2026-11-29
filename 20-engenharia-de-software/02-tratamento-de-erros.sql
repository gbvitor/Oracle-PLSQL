-- =============================================================================
-- Tópico : Arquitetura de tratamento de erros — catálogo de códigos, tradução
--          na camada certa, registro na borda, mensagem ao usuário × diagnóstico,
--          PLW-06009 como erro de compilação
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); CREATE TABLE, CREATE PROCEDURE
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET LONG 4000
COLUMN name      FORMAT A22
COLUMN attribute FORMAT A9
COLUMN text      FORMAT A90
COLUMN codigo    FORMAT 999999
COLUMN rotina    FORMAT A26
COLUMN origem    FORMAT A60

-- -----------------------------------------------------------------------------
-- 1. Catálogo de erros da aplicação: um lugar só para códigos e exceções.
--    Faixa -20400..-20499: erros de NEGÓCIO (esperados, mensagem vai ao usuário).
--    -20999: erro INTERNO (inesperado; usuário recebe só o número da ocorrência).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_erros IS
    c_pedido_inexistente  CONSTANT PLS_INTEGER := -20401;
    c_status_invalido     CONSTANT PLS_INTEGER := -20402;
    c_erro_interno        CONSTANT PLS_INTEGER := -20999;

    e_pedido_inexistente  EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_pedido_inexistente, -20401);
    e_status_invalido     EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_status_invalido, -20402);

    -- Levanta um erro de negócio do catálogo, com o contexto no texto.
    PROCEDURE levantar (p_codigo IN PLS_INTEGER, p_contexto IN VARCHAR2);

    FUNCTION e_erro_de_negocio (p_sqlcode IN PLS_INTEGER) RETURN BOOLEAN;
END tmp_erros;
/

CREATE OR REPLACE PACKAGE BODY tmp_erros IS
    PROCEDURE levantar (p_codigo IN PLS_INTEGER, p_contexto IN VARCHAR2) IS
        v_texto VARCHAR2(200);
    BEGIN
        v_texto := CASE p_codigo
                       WHEN c_pedido_inexistente THEN 'Pedido não encontrado'
                       WHEN c_status_invalido    THEN 'Situação do pedido não permite a operação'
                       ELSE 'Erro de negócio'
                   END;
        RAISE_APPLICATION_ERROR(p_codigo, v_texto || ': ' || p_contexto);
    END levantar;

    FUNCTION e_erro_de_negocio (p_sqlcode IN PLS_INTEGER) RETURN BOOLEAN IS
    BEGIN
        RETURN p_sqlcode BETWEEN -20499 AND -20400;
    END e_erro_de_negocio;
END tmp_erros;
/

-- -----------------------------------------------------------------------------
-- 2. Registro de erro em transação autônoma (sobrevive ao ROLLBACK de quem falhou).
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_log_erros (
    id_ocorrencia NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    momento       TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
    rotina        VARCHAR2(128),
    codigo        NUMBER,
    pilha         VARCHAR2(4000),
    backtrace     VARCHAR2(4000),
    contexto      VARCHAR2(4000)
);

CREATE OR REPLACE FUNCTION tmp_registrar_erro (p_rotina IN VARCHAR2, p_contexto IN VARCHAR2)
    RETURN NUMBER
IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    -- Lidos ANTES de qualquer outra coisa: são o estado do erro que está sendo tratado.
    v_codigo    NUMBER         := SQLCODE;
    v_pilha     VARCHAR2(4000) := SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK, 1, 4000);
    v_backtrace VARCHAR2(4000) := SUBSTR(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
    v_id        NUMBER;
BEGIN
    INSERT INTO tmp_log_erros (rotina, codigo, pilha, backtrace, contexto)
    VALUES (p_rotina, v_codigo, v_pilha, v_backtrace, SUBSTR(p_contexto, 1, 4000))
    RETURNING id_ocorrencia INTO v_id;
    COMMIT;
    RETURN v_id;
END tmp_registrar_erro;
/

-- -----------------------------------------------------------------------------
-- 3. Camadas. A de dados TRADUZ o erro técnico em erro de domínio, porque só ela
--    sabe o que NO_DATA_FOUND significa ali. A do meio NÃO trata nada.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tmp_status_pedido (p_id IN NUMBER) RETURN VARCHAR2 IS
    v_status pedidos.status%TYPE;
BEGIN
    SELECT status INTO v_status FROM pedidos WHERE id_pedido = p_id;
    RETURN v_status;
EXCEPTION
    WHEN NO_DATA_FOUND THEN
        tmp_erros.levantar(tmp_erros.c_pedido_inexistente, 'id ' || p_id);
END tmp_status_pedido;
/

CREATE OR REPLACE PROCEDURE tmp_calcular_rateio (p_id IN NUMBER, p_partes IN NUMBER) IS
    v_valor NUMBER;
BEGIN
    IF tmp_status_pedido(p_id) = 'CANCELADO' THEN
        tmp_erros.levantar(tmp_erros.c_status_invalido, 'pedido ' || p_id || ' cancelado');
    END IF;
    SELECT SUM(quantidade * preco_unitario) INTO v_valor FROM itens_pedido WHERE id_pedido = p_id;
    -- Bug proposital: p_partes = 0 dá ORA-01476 (divisor igual a zero), um erro INESPERADO.
    DBMS_OUTPUT.PUT_LINE('Valor por parte: ' || ROUND(v_valor / p_partes, 2));
END tmp_calcular_rateio;
/

-- -----------------------------------------------------------------------------
-- 4. Borda (ponto de entrada chamado pela tela, job ou API). É o ÚNICO lugar com
--    WHEN OTHERS. Erro de negócio passa com a mensagem; erro inesperado é registrado
--    e o usuário recebe só o número da ocorrência.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE tmp_api_rateio (p_id IN NUMBER, p_partes IN NUMBER) IS
    v_ocorrencia NUMBER;
BEGIN
    tmp_calcular_rateio(p_id, p_partes);
EXCEPTION
    WHEN OTHERS THEN
        IF tmp_erros.e_erro_de_negocio(SQLCODE) THEN
            RAISE;  -- mensagem já é para o usuário; nada a registrar
        END IF;
        v_ocorrencia := tmp_registrar_erro($$PLSQL_UNIT,
                                           'p_id=' || p_id || ' p_partes=' || p_partes);
        RAISE_APPLICATION_ERROR(tmp_erros.c_erro_interno,
            'Erro interno. Informe ao suporte a ocorrência ' || v_ocorrencia || '.');
END tmp_api_rateio;
/

-- Caminho feliz. Esperado: Valor por parte: 529 (1058 bruto, sem desconto, / 2)
EXEC tmp_api_rateio(1001, 2)

-- Erro de negócio traduzido na camada de dados.
-- Esperado: ORA-20401: Pedido não encontrado: id 9999
EXEC tmp_api_rateio(9999, 2)

-- Erro de negócio levantado no meio.
-- Esperado: ORA-20402: Situação do pedido não permite a operação: pedido 1007 cancelado
EXEC tmp_api_rateio(1007, 2)

-- Erro inesperado: o usuário recebe a ocorrência; o diagnóstico fica no log.
-- Esperado: ORA-20999: Erro interno. Informe ao suporte a ocorrência 1.
EXEC tmp_api_rateio(1001, 0)

-- O log guarda o erro original e a LINHA onde nasceu (dentro de TMP_CALCULAR_RATEIO),
-- mesmo tendo sido capturado duas chamadas acima.
-- Esperado: codigo -1476; backtrace citando "<usuário>.TMP_CALCULAR_RATEIO", line 9
SELECT id_ocorrencia, rotina, codigo, contexto, backtrace AS origem FROM tmp_log_erros;

-- -----------------------------------------------------------------------------
-- 5. O terceiro parâmetro de RAISE_APPLICATION_ERROR (TRUE) empilha o erro novo
--    SOBRE o original em vez de substituí-lo. Útil quando quem recebe precisa ver a
--    causa; ruim quando a causa é detalhe interno que não deve vazar.
--    O nome do parâmetro, declarado em DBMS_STANDARD, é KEEPERRORSTACK (consulte
--    ALL_ARGUMENTS). "keep_errors", que aparece em muitos textos, dá PLS-00306.
-- -----------------------------------------------------------------------------
-- Esperado: ORA-20998 seguido de ORA-01476 na mesma pilha
BEGIN
    DECLARE v NUMBER; BEGIN v := 1 / 0; END;
EXCEPTION
    WHEN ZERO_DIVIDE THEN
        RAISE_APPLICATION_ERROR(-20998, 'Falha no cálculo do rateio', keeperrorstack => TRUE);
END;
/

-- -----------------------------------------------------------------------------
-- 6. Armadilha: NO_DATA_FOUND dentro de function chamada por SQL NÃO aparece como
--    erro: o SQL trata como "sem valor" e devolve NULL. A tradução do passo 3
--    (para ORA-20401) é o que torna o problema visível.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tmp_status_ingenuo (p_id IN NUMBER) RETURN VARCHAR2 IS
    v_status pedidos.status%TYPE;
BEGIN
    SELECT status INTO v_status FROM pedidos WHERE id_pedido = p_id;
    RETURN v_status;
END tmp_status_ingenuo;
/

-- Esperado: uma linha com STATUS_INGENUO vazio (NULL), sem erro nenhum
SELECT 9999 AS id_pedido, tmp_status_ingenuo(9999) AS status_ingenuo FROM dual;

-- Com a tradução, o SQL falha como deveria.
-- Esperado: ORA-20401
SELECT 9999 AS id_pedido, tmp_status_pedido(9999) AS status_traduzido FROM dual;

-- -----------------------------------------------------------------------------
-- 7. WHEN OTHERS sem RAISE: o compilador avisa (PLW-06009) se os avisos estiverem
--    ligados. Com 'ERROR:06009', o aviso vira erro de compilação: é assim que um
--    pipeline de CI barra o antipadrão (ver 08-ci-cd.md).
-- -----------------------------------------------------------------------------
ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL';

CREATE OR REPLACE PROCEDURE tmp_engole_erro (p_id IN NUMBER) IS
BEGIN
    UPDATE pedidos SET observacao = 'x' WHERE id_pedido = p_id;
EXCEPTION
    WHEN OTHERS THEN NULL;
END tmp_engole_erro;
/

-- Esperado: SP2-0804 (criado com advertências); PLW-05018 (sem AUTHID explícito) e
-- PLW-06009 com ATTRIBUTE = WARNING; objeto VALID (aviso não impede)
SELECT name, attribute, line, text FROM user_errors WHERE name = 'TMP_ENGOLE_ERRO' ORDER BY sequence;
SELECT object_name, status FROM user_objects WHERE object_name = 'TMP_ENGOLE_ERRO';

ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL', 'ERROR:06009';

-- Esperado: aviso de compilação do SQL*Plus; PLS-06009 com ATTRIBUTE = ERROR; INVALID
ALTER PROCEDURE tmp_engole_erro COMPILE;
SELECT name, attribute, line, text FROM user_errors WHERE name = 'TMP_ENGOLE_ERRO' ORDER BY sequence;
SELECT object_name, status FROM user_objects WHERE object_name = 'TMP_ENGOLE_ERRO';

ALTER SESSION SET PLSQL_WARNINGS = 'DISABLE:ALL';

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
ROLLBACK;
DROP PROCEDURE tmp_engole_erro;
DROP FUNCTION  tmp_status_ingenuo;
DROP PROCEDURE tmp_api_rateio;
DROP PROCEDURE tmp_calcular_rateio;
DROP FUNCTION  tmp_status_pedido;
DROP FUNCTION  tmp_registrar_erro;
DROP TABLE     tmp_log_erros PURGE;
DROP PACKAGE   tmp_erros;
