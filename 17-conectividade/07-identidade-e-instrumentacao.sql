-- =============================================================================
-- Tópico : Identidade e instrumentação da sessão — MODULE, ACTION,
--          CLIENT_INFO, CLIENT_IDENTIFIER e o contexto USERENV
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); leitura de V$SESSION
--          (SELECT ANY DICTIONARY, concedido em 00-ambiente)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN parametro FORMAT A24
COLUMN valor     FORMAT A50
COLUMN module    FORMAT A20
COLUMN action    FORMAT A20
COLUMN client_info FORMAT A20
COLUMN client_identifier FORMAT A22

-- 1. O contexto USERENV: quem sou, de onde venho, onde estou.
-- Esperado: SESSION_USER = o usuário de estudo; CURRENT_SCHEMA igual a ele
SELECT parametro, SYS_CONTEXT('USERENV', parametro) AS valor
  FROM (SELECT COLUMN_VALUE AS parametro
          FROM TABLE(sys.odcivarchar2list(
               'SESSION_USER', 'CURRENT_SCHEMA', 'PROXY_USER',
               'OS_USER', 'HOST', 'TERMINAL', 'IP_ADDRESS',
               'MODULE', 'ACTION', 'CLIENT_INFO', 'CLIENT_IDENTIFIER',
               'CLIENT_PROGRAM_NAME', 'SERVICE_NAME', 'CON_NAME', 'DB_NAME',
               'DB_UNIQUE_NAME', 'INSTANCE_NAME', 'SERVER_HOST', 'SID',
               'AUTHENTICATION_METHOD', 'LANGUAGE', 'NLS_TERRITORY')));

-- 2. Marcando a sessão. MODULE e ACTION dizem o que o código está fazendo;
--    CLIENT_INFO é texto livre; CLIENT_IDENTIFIER diz para quem (o usuário
--    final da aplicação, quando todas as sessões usam o mesmo usuário do banco).
BEGIN
    DBMS_APPLICATION_INFO.SET_MODULE(module_name => 'tmp_faturamento', action_name => 'calcular impostos');
    DBMS_APPLICATION_INFO.SET_CLIENT_INFO('lote 2026-11-28 #7');
    DBMS_SESSION.SET_IDENTIFIER('ana.souza@exemplo');
END;
/

-- 3. O mesmo visto de fora, como o DBA vê em V$SESSION.
-- Esperado: tmp_faturamento | calcular impostos | lote 2026-11-28 #7 | ana.souza@exemplo
SELECT module, action, client_info, client_identifier
  FROM v$session
 WHERE sid = SYS_CONTEXT('USERENV', 'SID');

-- 4. Ler de volta dentro do PL/SQL (por exemplo, para gravar no log).
-- Esperado: módulo=tmp_faturamento ação=calcular impostos id=ana.souza@exemplo
DECLARE
    v_modulo VARCHAR2(64);
    v_acao   VARCHAR2(64);
BEGIN
    DBMS_APPLICATION_INFO.READ_MODULE(v_modulo, v_acao);
    DBMS_OUTPUT.PUT_LINE('módulo=' || v_modulo || ' ação=' || v_acao
                         || ' id=' || SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER'));
END;
/

-- 5. Padrão para rotina longa: marcar cada etapa e LIMPAR no fim, inclusive
--    no erro. Sem a limpeza, a próxima tarefa que pegar esta sessão (num pool)
--    aparece com o módulo antigo.
CREATE OR REPLACE PROCEDURE tmp_processar_lote IS
BEGIN
    DBMS_APPLICATION_INFO.SET_MODULE('tmp_processar_lote', 'etapa 1: ler pendentes');
    DBMS_SESSION.SLEEP(0.1);
    DBMS_APPLICATION_INFO.SET_ACTION('etapa 2: gravar');
    DBMS_SESSION.SLEEP(0.1);
    DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
EXCEPTION
    WHEN OTHERS THEN
        DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
        RAISE;
END tmp_processar_lote;
/

EXEC tmp_processar_lote

-- Esperado: MODULE e ACTION nulos depois da rotina
SELECT module, action FROM v$session WHERE sid = SYS_CONTEXT('USERENV', 'SID');

-- 6. O que um DBA consulta com isso: sessões agrupadas por quem e pelo quê.
-- Esperado: ao menos a linha da própria sessão, com o CLIENT_IDENTIFIER acima
SELECT NVL(client_identifier, '(sem identificador)') AS client_identifier,
       NVL(module, '(sem módulo)') AS module,
       status, COUNT(*) AS sessoes
  FROM v$session
 WHERE username = SYS_CONTEXT('USERENV', 'SESSION_USER')
 GROUP BY client_identifier, module, status
 ORDER BY sessoes DESC;

-- Limpeza: desmarca a sessão e remove a procedure.
BEGIN
    DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
    DBMS_APPLICATION_INFO.SET_CLIENT_INFO(NULL);
    DBMS_SESSION.CLEAR_IDENTIFIER;
END;
/
DROP PROCEDURE tmp_processar_lote;
