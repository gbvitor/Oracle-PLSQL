-- =============================================================================
-- Tópico : Limpeza da seção 19 — desfaz 00-preparar-dba.sql
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : conexão como SYSTEM (ou outro DBA) no PDB
-- Teste  : dba — remove DIRECTORY e privilégios do Rules Engine
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

BEGIN
    DBMS_RULE_ADM.REVOKE_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_RULE_OBJ,               'ESTUDO');
    DBMS_RULE_ADM.REVOKE_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_RULE_SET_OBJ,           'ESTUDO');
    DBMS_RULE_ADM.REVOKE_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_EVALUATION_CONTEXT_OBJ, 'ESTUDO');
END;
/

-- Remover o DIRECTORY não apaga a pasta nem os arquivos do servidor; só o apontamento.
DROP DIRECTORY dir_carga;

-- Esperado: não há linhas selecionadas
SELECT directory_name FROM dba_directories WHERE directory_name = 'DIR_CARGA';
