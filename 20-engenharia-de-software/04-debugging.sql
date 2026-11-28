-- =============================================================================
-- Tópico : Debugging — avisos de compilação, compilação condicional,
--          diretivas de consulta, DBMS_PREPROCESSOR, limites do DBMS_OUTPUT
-- Seção  : 20-engenharia-de-software
-- Versão : 19c ($$PLSQL_UNIT_OWNER e $$PLSQL_UNIT_TYPE exigem 12.2+)
-- Requer : schema de exemplo (00-ambiente); CREATE PROCEDURE
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN name      FORMAT A16
COLUMN attribute FORMAT A9
COLUMN text      FORMAT A100
COLUMN plsql_ccflags FORMAT A30

-- -----------------------------------------------------------------------------
-- 1. Avisos que apontam bug antes de rodar.
-- -----------------------------------------------------------------------------
ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL', 'DISABLE:05018';

CREATE OR REPLACE PROCEDURE tmp_suspeita (p_doc IN VARCHAR2) IS
    v_qtd NUMBER;
BEGIN
    -- Coluna VARCHAR2 comparada com número: conversão implícita na COLUNA,
    -- índice inutilizado e ORA-01722 esperando um documento com letra.
    SELECT COUNT(*) INTO v_qtd FROM clientes WHERE documento = 12345678000199;
    RETURN;
    DBMS_OUTPUT.PUT_LINE('nunca executa');
END tmp_suspeita;
/

-- Esperado: SP2-0804; PLW-07204 (conversão fora do tipo da coluna) e PLW-06002
-- (código inalcançável), com ATTRIBUTE = WARNING
SELECT name, attribute, line, text FROM user_errors WHERE name = 'TMP_SUSPEITA' ORDER BY line;

ALTER SESSION SET PLSQL_WARNINGS = 'DISABLE:ALL';

-- -----------------------------------------------------------------------------
-- 2. Compilação condicional: código de diagnóstico que existe só quando pedido.
--    PLSQL_CCFLAGS define as "variáveis de compilação"; $IF decide o que entra.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE tmp_calcula (p_x IN NUMBER) IS
    v NUMBER;
BEGIN
    $IF $$depurar $THEN
        DBMS_OUTPUT.PUT_LINE('[' || $$PLSQL_UNIT_OWNER || '.' || $$PLSQL_UNIT || ' '
                             || $$PLSQL_UNIT_TYPE || ' linha ' || $$PLSQL_LINE || '] p_x=' || p_x);
    $END
    v := p_x * 2;
    DBMS_OUTPUT.PUT_LINE('resultado ' || v);
END tmp_calcula;
/

-- Sem a flag, $$depurar é NULL (falso): só o resultado.
-- Esperado: resultado 42
EXEC tmp_calcula(21)

ALTER PROCEDURE tmp_calcula COMPILE PLSQL_CCFLAGS = 'depurar:TRUE' REUSE SETTINGS;

-- Esperado: [<USUÁRIO>.TMP_CALCULA PROCEDURE linha 6] p_x=21 e resultado 42
EXEC tmp_calcula(21)

-- A flag fica gravada com o objeto (e REUSE SETTINGS a mantém nas recompilações).
-- Esperado: depurar:TRUE
SELECT name, plsql_ccflags FROM user_plsql_object_settings WHERE name = 'TMP_CALCULA';

-- O código que o compilador realmente viu:
-- Esperado: o texto da procedure com a linha DBMS_OUTPUT do $IF já resolvida
BEGIN
    DBMS_PREPROCESSOR.PRINT_POST_PROCESSED_SOURCE('PROCEDURE', USER, 'TMP_CALCULA');
END;
/

-- Desliga para "produção": recompila sem a flag.
ALTER PROCEDURE tmp_calcula COMPILE PLSQL_CCFLAGS = '';

-- -----------------------------------------------------------------------------
-- 3. Código que depende de versão: DBMS_DB_VERSION + $ERROR barra compilação
--    em banco antigo demais, com mensagem clara, em vez de um erro obscuro depois.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE tmp_versao IS
BEGIN
    $IF DBMS_DB_VERSION.VERSION < 19 $THEN
        $ERROR 'tmp_versao exige Oracle 19c ou superior' $END
    $ELSIF DBMS_DB_VERSION.VERSION >= 23 $THEN
        DBMS_OUTPUT.PUT_LINE('Ramo 23ai+: pode usar BOOLEAN em SQL, IF EXISTS etc.');
    $ELSE
        DBMS_OUTPUT.PUT_LINE('Ramo 19c/21c');
    $END
END tmp_versao;
/

-- Esperado: "Ramo 19c/21c" no 19c e 21c; "Ramo 23ai+" no 23ai/26ai
EXEC tmp_versao

-- -----------------------------------------------------------------------------
-- 4. Limites do DBMS_OUTPUT.
-- -----------------------------------------------------------------------------
-- Linha acima de 32767 bytes não é aceita.
-- Esperado: ORA-20000 (ORU-10028: line length overflow)
BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('x', 32767, 'x') || 'y');
END;
/

-- A saída só aparece quando a CHAMADA termina: num processo de 10 minutos, nada
-- aparece durante os 10 minutos. E com SERVEROUTPUT OFF (job, aplicação), nada aparece.
SET SERVEROUTPUT OFF
-- Esperado: nenhuma saída
EXEC tmp_calcula(1)
SET SERVEROUTPUT ON SIZE UNLIMITED

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP PROCEDURE tmp_versao;
DROP PROCEDURE tmp_calcula;
DROP PROCEDURE tmp_suspeita;
