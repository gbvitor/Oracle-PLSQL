-- =============================================================================
-- Playbook: 10 — Auditoria de usuários e permissões: quem pode o quê (direto,
--           por role, de objeto, ANY, PUBLIC), contas sem uso, e o que dá
--           para saber de uma alteração de dado sem auditoria ligada
-- Seção   : playbooks
-- Versão  : 19c (DBA_USERS.LAST_LOGIN exige 12c+)
-- Requer  : usuário de estudo com SELECT ANY DICTIONARY (00-ambiente)
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29, teste isolado
--           da correção do SCN pelo Claude; execução integral pendente)
-- =============================================================================

SET LINESIZE 200
COLUMN usuario      FORMAT A20
COLUMN caminho      FORMAT A40
COLUMN privilegio   FORMAT A30
COLUMN privilege    FORMAT A26
COLUMN grantee      FORMAT A12
COLUMN table_name   FORMAT A18
COLUMN username     FORMAT A20
COLUMN account_status FORMAT A16
COLUMN profile      FORMAT A10
COLUMN operacao     FORMAT A8
COLUMN inicio       FORMAT A20
COLUMN origem       FORMAT A26

VARIABLE usuario VARCHAR2(128)
EXEC :usuario := USER

-- -----------------------------------------------------------------------------
-- 1. Roles do usuário, inclusive as recebidas por outras roles (árvore).
-- Esperado: SELECT_CATALOG_ROLE e as roles que ela contém (HS_ADMIN_SELECT_ROLE...)
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 1 roles
SELECT LPAD(' ', 2 * (LEVEL - 1)) || granted_role AS caminho, admin_option, default_role
  FROM dba_role_privs
 START WITH grantee = :usuario
CONNECT BY PRIOR granted_role = grantee;

-- -----------------------------------------------------------------------------
-- 2. Privilégios de sistema efetivos: diretos e via qualquer role da árvore,
--    com a origem. Privilégio ANY e de administração em destaque.
-- Esperado: CREATE TABLE, CREATE PROCEDURE... DIRETO; SELECT ANY DICTIONARY
--           DIRETO marcado ANY
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 2 privilegios de sistema
WITH roles AS (
    SELECT granted_role AS role
      FROM dba_role_privs
     START WITH grantee = :usuario
    CONNECT BY PRIOR granted_role = grantee)
SELECT privilege AS privilegio, 'DIRETO' AS origem, admin_option,
       CASE WHEN privilege LIKE '% ANY %' OR privilege LIKE 'ALTER SYSTEM%'
                 OR privilege LIKE 'GRANT ANY%' THEN 'ANY/ADMIN' END AS alerta
  FROM dba_sys_privs WHERE grantee = :usuario
UNION ALL
SELECT p.privilege, 'ROLE ' || p.grantee, p.admin_option,
       CASE WHEN p.privilege LIKE '% ANY %' THEN 'ANY/ADMIN' END
  FROM dba_sys_privs p
 WHERE p.grantee IN (SELECT role FROM roles)
 ORDER BY 4 NULLS LAST, 1;

-- -----------------------------------------------------------------------------
-- 3. Privilégios de objeto: o que outros podem fazer nos MEUS objetos, com
--    PUBLIC em destaque (PUBLIC = todo usuário do banco, atual e futuro).
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 3a criacao da tabela
CREATE TABLE tmp_pb10_tabela AS SELECT id_cliente, nome, limite_credito FROM clientes;
PROMPT PB10_ETAPA: 3b grant
GRANT SELECT ON tmp_pb10_tabela TO PUBLIC;

-- Esperado: TMP_PB10_TABELA, SELECT, PUBLIC
PROMPT PB10_ETAPA: 3c privilegios de objeto
SELECT table_name, privilege, grantee, grantable
  FROM dba_tab_privs
 WHERE owner = :usuario
 ORDER BY CASE grantee WHEN 'PUBLIC' THEN 0 ELSE 1 END, table_name;

-- -----------------------------------------------------------------------------
-- 4. Contas: situação, perfil, último login, expiração. Conta aberta sem login
--    há muito tempo é candidata a bloqueio. Exclui contas mantidas pela Oracle.
-- Esperado: o usuário de estudo OPEN, com último login de hoje
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 4 contas
SELECT username, account_status, profile,
       TO_CHAR(last_login, 'DD/MM/YY HH24:MI') AS ultimo_login,
       TRUNC(SYSDATE - CAST(last_login AS DATE)) AS dias_sem_login,
       expiry_date
  FROM dba_users
 WHERE oracle_maintained = 'N'
 ORDER BY last_login NULLS FIRST;

-- -----------------------------------------------------------------------------
-- 5. "Quem mudou este dado?" sem auditoria ligada. O que o undo ainda conta.
--    Usa a tabela CLIENTES do schema de exemplo (criada na instalação): numa
--    tabela criada segundos antes, a consulta de versões não enxerga nada e
--    o filtro por tempo dá ORA-01466 (Testado). O valor original é restaurado.
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 5 preparar valor original
VARIABLE original NUMBER
EXEC SELECT limite_credito INTO :original FROM clientes WHERE id_cliente = 1

-- Delimitar o histórico ao experimento, depois das DDLs anteriores.
VARIABLE scn_inicio NUMBER
EXEC SELECT current_scn INTO :scn_inicio FROM v$database

PROMPT PB10_ETAPA: 5 alterar valor
UPDATE clientes SET limite_credito = 99999 WHERE id_cliente = 1;
COMMIT;
PROMPT PB10_ETAPA: 5 restaurar valor
UPDATE clientes SET limite_credito = :original WHERE id_cliente = 1;
COMMIT;

-- 5a. ORA_ROWSCN: SCN aproximado do último commit que tocou o BLOCO da linha
--     (por linha só se a tabela for criada com ROWDEPENDENCIES). Diz "quando,
--     mais ou menos", nunca "quem".
-- Esperado: um SCN recente e um horário de hoje
PROMPT PB10_ETAPA: 5a SCN
SELECT id_cliente, limite_credito, ORA_ROWSCN AS scn,
       TO_CHAR(SCN_TO_TIMESTAMP(ORA_ROWSCN), 'DD/MM/YY HH24:MI:SS') AS quando
  FROM clientes WHERE id_cliente = 1;

-- 5b. Flashback Version Query: as versões da linha que ainda estão no undo,
--     com operação, instante e id da transação (XID). Sem o usuário: para isso
--     é FLASHBACK_TRANSACTION_QUERY (SELECT ANY TRANSACTION + supplemental
--     logging) ou LogMiner. Depois da retenção do undo, não há mais nada.
-- Esperado: as duas versões U produzidas pelos UPDATEs do passo 5.
-- Testado: MINVALUE pode causar consumo excessivo de TEMP após ADD/DROP CHECK
-- em 21c/26ai; o limite posterior à DDL resolveu o caso reproduzido.
PROMPT PB10_ETAPA: 5b Flashback Version Query
SELECT versions_operation AS operacao,
       TO_CHAR(versions_starttime, 'DD/MM/YY HH24:MI:SS') AS inicio,
       versions_xid, limite_credito
  FROM clientes VERSIONS BETWEEN SCN :scn_inicio AND MAXVALUE
 WHERE id_cliente = 1
 ORDER BY versions_startscn NULLS FIRST;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
PROMPT PB10_ETAPA: 6 limpeza
DROP TABLE tmp_pb10_tabela PURGE;
PROMPT PB10_ETAPA: fim
