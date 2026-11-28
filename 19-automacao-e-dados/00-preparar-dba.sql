-- =============================================================================
-- Tópico : Preparação da seção 19 — diretório de arquivos e privilégios extras
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : conexão como SYSTEM (ou outro DBA) no PDB
--          Exemplo: sql system/<senha>@localhost:1521/FREEPDB1
-- Teste  : dba — cria DIRECTORY e concede privilégios do Rules Engine
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- O que este script faz, e por quê:
--   1. DIRECTORY dir_carga: objeto que aponta para uma pasta do SERVIDOR do banco.
--      Usado pelos tópicos 03 (external table) e 08 (UTL_FILE). Aqui aponta para
--      /tmp, que existe e é gravável pelo processo do banco nos containers de
--      laboratório. Em servidor real, use uma pasta dedicada, com dono e permissão
--      controlados — nunca a raiz de dados nem /tmp.
--   2. Privilégios do Rules Engine: DBMS_SCHEDULER.CREATE_CHAIN usa regras por baixo
--      e falha com ORA-01031 sem CREATE RULE, CREATE RULE SET e
--      CREATE EVALUATION CONTEXT (tópico 02).
--
-- Troque "estudo" se o seu usuário de laboratório tiver outro nome.
-- Para desfazer: 99-limpar-dba.sql.
-- Não se aplica ao FreeSQL (sem acesso de DBA); lá os tópicos 02, 03 e 08 ficam
-- só na leitura.
-- =============================================================================

CREATE OR REPLACE DIRECTORY dir_carga AS '/tmp';

GRANT READ, WRITE ON DIRECTORY dir_carga TO estudo;

BEGIN
    DBMS_RULE_ADM.GRANT_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_RULE_OBJ,               'ESTUDO');
    DBMS_RULE_ADM.GRANT_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_RULE_SET_OBJ,           'ESTUDO');
    DBMS_RULE_ADM.GRANT_SYSTEM_PRIVILEGE(DBMS_RULE_ADM.CREATE_EVALUATION_CONTEXT_OBJ, 'ESTUDO');
END;
/

-- Conferência.
-- Esperado: READ e WRITE em DIR_CARGA; CREATE EVALUATION CONTEXT, CREATE RULE, CREATE RULE SET
COLUMN grantee   FORMAT A10
COLUMN privilege FORMAT A28
COLUMN objeto    FORMAT A12
SELECT grantee, privilege, table_name AS objeto
  FROM dba_tab_privs
 WHERE grantee = 'ESTUDO' AND table_name = 'DIR_CARGA'
UNION ALL
SELECT grantee, privilege, NULL
  FROM dba_sys_privs
 WHERE grantee = 'ESTUDO'
   AND (privilege LIKE '%RULE%' OR privilege LIKE '%EVALUATION%')
 ORDER BY 2;
