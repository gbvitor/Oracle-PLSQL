-- =============================================================================
-- Kit    : Privilégios de um usuário — diretos, por role (recursivo) e de objeto;
--          e quem tem acesso aos objetos de um schema
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : DBA_SYS_PRIVS, DBA_ROLE_PRIVS, DBA_TAB_PRIVS, DBA_USERS
--          (SELECT ANY DICTIONARY ou SELECT_CATALOG_ROLE). Sem isso, para o próprio
--          usuário: SESSION_PRIVS, SESSION_ROLES, USER_TAB_PRIVS (consulta 7).
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :usuario  usuário auditado (padrão: o conectado)
--   :dono     schema cujos objetos se quer saber quem acessa (padrão: o conectado)
-- SYSDBA, SYSOPER e afins não aparecem aqui: ficam em V$PWFILE_USERS.
-- Lembrete: privilégio recebido por ROLE não vale dentro de procedure, function,
-- package ou view de outro dono com AUTHID DEFINER; só o privilégio direto vale
-- (ver 09-plsql-avancado/14-authid.md).
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 300
COLUMN caminho     FORMAT A50
COLUMN privilege   FORMAT A32
COLUMN via         FORMAT A30
COLUMN objeto      FORMAT A40
COLUMN grantee     FORMAT A24

VARIABLE usuario VARCHAR2(128)
VARIABLE dono    VARCHAR2(128)
EXEC :usuario := USER
EXEC :dono := USER

-- 1. Conta: estado, perfil, tablespace padrão, último login (LAST_LOGIN [12c+]).
SELECT username, account_status, profile, default_tablespace,
       TO_CHAR(created, 'YYYY-MM-DD') AS criada,
       TO_CHAR(lock_date, 'YYYY-MM-DD') AS travada_em,
       TO_CHAR(expiry_date, 'YYYY-MM-DD') AS expira_em,
       TO_CHAR(last_login, 'YYYY-MM-DD HH24:MI') AS ultimo_login
  FROM dba_users
 WHERE username = NVL(UPPER(:usuario), USER);

-- 2. Árvore de roles: as recebidas diretamente e as que vêm dentro delas.
-- DEFAULT_ROLE = 'NO' significa que a role só vale depois de SET ROLE.
SELECT LPAD(' ', 2 * (LEVEL - 1)) || granted_role AS caminho,
       admin_option, default_role, LEVEL AS nivel
  FROM dba_role_privs
 START WITH grantee = NVL(UPPER(:usuario), USER)
CONNECT BY NOCYCLE PRIOR granted_role = grantee
 ORDER SIBLINGS BY granted_role;

-- 3. Privilégios de sistema efetivos, com a origem (direto ou qual role).
WITH roles AS (
    SELECT DISTINCT granted_role
      FROM dba_role_privs
     START WITH grantee = NVL(UPPER(:usuario), USER)
    CONNECT BY NOCYCLE PRIOR granted_role = grantee
)
SELECT p.privilege, 'direto' AS via, p.admin_option
  FROM dba_sys_privs p
 WHERE p.grantee = NVL(UPPER(:usuario), USER)
UNION ALL
SELECT p.privilege, 'role ' || p.grantee, p.admin_option
  FROM dba_sys_privs p
 WHERE p.grantee IN (SELECT granted_role FROM roles)
 ORDER BY 1, 2;

-- 4. Privilégios de sistema perigosos (ANY, ALTER SYSTEM, GRANT ANY, BECOME USER...)
-- recebidos por qualquer caminho. Esperado: vazio para usuário de aplicação.
WITH roles AS (
    SELECT DISTINCT granted_role
      FROM dba_role_privs
     START WITH grantee = NVL(UPPER(:usuario), USER)
    CONNECT BY NOCYCLE PRIOR granted_role = grantee
)
SELECT p.privilege, p.grantee AS via
  FROM dba_sys_privs p
 WHERE (p.grantee = NVL(UPPER(:usuario), USER) OR p.grantee IN (SELECT granted_role FROM roles))
   AND (p.privilege LIKE '% ANY %' OR p.privilege IN
        ('ALTER SYSTEM', 'ALTER DATABASE', 'BECOME USER', 'GRANT ANY PRIVILEGE',
         'GRANT ANY ROLE', 'GRANT ANY OBJECT PRIVILEGE', 'ALTER USER', 'DROP USER',
         'CREATE USER', 'AUDIT SYSTEM', 'EXEMPT ACCESS POLICY'))
 ORDER BY 1;

-- 5. Privilégios de objeto: diretos e via role.
WITH roles AS (
    SELECT DISTINCT granted_role
      FROM dba_role_privs
     START WITH grantee = NVL(UPPER(:usuario), USER)
    CONNECT BY NOCYCLE PRIOR granted_role = grantee
)
SELECT t.owner || '.' || t.table_name AS objeto, t.type, t.privilege,
       CASE WHEN t.grantee = NVL(UPPER(:usuario), USER) THEN 'direto' ELSE 'role ' || t.grantee END AS via,
       t.grantable
  FROM dba_tab_privs t
 WHERE t.grantee = NVL(UPPER(:usuario), USER)
    OR t.grantee IN (SELECT granted_role FROM roles)
 ORDER BY CASE WHEN t.grantee = NVL(UPPER(:usuario), USER) THEN 0 ELSE 1 END, objeto, t.privilege
 FETCH FIRST 500 ROWS ONLY;

-- 6. Quem tem acesso aos objetos do schema :dono (concedido diretamente).
-- Grant para PUBLIC vale para todos os usuários do banco.
SELECT t.table_name AS objeto, t.type, t.grantee, t.privilege, t.grantable, t.grantor
  FROM dba_tab_privs t
 WHERE t.owner = NVL(UPPER(:dono), USER)
 ORDER BY t.table_name, t.grantee, t.privilege;

-- 7. Sem acesso às DBA_: o que a sessão atual tem habilitado agora.
SELECT 'privilegio' AS tipo, privilege AS nome FROM session_privs
UNION ALL
SELECT 'role', role FROM session_roles
 ORDER BY 1, 2;
