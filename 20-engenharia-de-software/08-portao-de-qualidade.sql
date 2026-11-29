-- =============================================================================
-- Tópico : Portão de qualidade para CI — recompila o schema com avisos tratados
--          como erro e falha (código de saída <> 0) se sobrar objeto inválido
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : usuário dono do código; nenhum objeto criado
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Uso no pipeline, depois de instalar o código num banco efêmero:
--     sqlplus -s -L usuario/senha@//host:1521/SERVICO @08-portao-de-qualidade.sql
--     echo $?        -> 0 aprovado; diferente de 0 reprovado
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF
SET LINESIZE 200
SET PAGESIZE 100
COLUMN tipo     FORMAT A14
COLUMN objeto   FORMAT A30
COLUMN linha    FORMAT 99999
COLUMN problema FORMAT A100

-- 1. Política de avisos do projeto. Aqui: WHEN OTHERS sem RAISE (06009) reprova;
--    os demais avisos aparecem no relatório sem reprovar. AUTHID implícito (05018)
--    é ruído neste projeto.
ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL', 'DISABLE:05018', 'ERROR:06009';

-- 2. Recompila TUDO com a política da sessão (reuse_settings => FALSE). Sem isso, cada
--    objeto manteria as configurações com que foi compilado na instalação.
BEGIN
    DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => TRUE, reuse_settings => FALSE);
END;
/

-- 3. Relatório: erros e avisos por objeto.
PROMPT == Erros e avisos de compilação
SELECT type AS tipo, name AS objeto, line AS linha, attribute || ' ' || text AS problema
  FROM user_errors
 ORDER BY CASE attribute WHEN 'ERROR' THEN 0 ELSE 1 END, name, sequence;

PROMPT == Objetos inválidos
SELECT object_type AS tipo, object_name AS objeto
  FROM user_objects
 WHERE status = 'INVALID'
 ORDER BY 1, 2;

-- 4. O veredito: erro levantado = SQL*Plus sai com código de falha.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
DECLARE
    v_invalidos NUMBER;
    v_erros     NUMBER;
BEGIN
    SELECT COUNT(*) INTO v_invalidos FROM user_objects WHERE status = 'INVALID';
    SELECT COUNT(*) INTO v_erros     FROM user_errors  WHERE attribute = 'ERROR';
    IF v_invalidos > 0 OR v_erros > 0 THEN
        -- Esperado (só quando há problema): ORA-20900
        RAISE_APPLICATION_ERROR(-20900, 'Portão reprovado: ' || v_invalidos
                                || ' objeto(s) inválido(s), ' || v_erros || ' erro(s) de compilação');
    END IF;
    DBMS_OUTPUT.PUT_LINE('Portão aprovado: nenhum objeto inválido, nenhum erro de compilação.');
END;
/
WHENEVER SQLERROR CONTINUE
ALTER SESSION SET PLSQL_WARNINGS = 'DISABLE:ALL';
SET FEEDBACK ON
