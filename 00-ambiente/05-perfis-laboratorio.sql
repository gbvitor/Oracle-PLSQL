-- =============================================================================
-- Tópico : Perfis opcionais do laboratório descartável
-- Seção  : 00-ambiente
-- Versão : 19c
-- Requer : SYS no PDB de laboratório, após instalar o schema ESTUDO.
-- Teste  : manual (instalação opcional); integração automatizada em container CI.
-- Validado: pendente de execução integrada.
-- Não executar em produção. Não cria usuários nem senhas, não concede a ninguém
-- os papéis criados. Não substitui 01-criar-usuario.sql, que atende à suíte completa.
-- Não é idempotente: se algum papel existir, interrompa e investigue.
-- DDL tem COMMIT implícito; em falha parcial, inventarie o que foi criado.
-- =============================================================================

-- Execute com SQL*Plus/SQLcl em sessão exclusiva, no PDB descartável.
WHENEVER SQLERROR EXIT SQL.SQLCODE
WHENEVER OSERROR EXIT FAILURE

CREATE ROLE LAB_OPL_DEV;
CREATE ROLE LAB_OPL_JOB;
CREATE ROLE LAB_OPL_DBLINK;
CREATE ROLE LAB_OPL_DIAG;
CREATE ROLE LAB_OPL_AGENTE;

-- Desenvolvedor: objetos próprios; quota deve ser definida separadamente.
GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE SEQUENCE,
      CREATE SYNONYM, CREATE PROCEDURE, CREATE TRIGGER, CREATE TYPE,
      CREATE MATERIALIZED VIEW TO LAB_OPL_DEV;

-- Integração: extensões independentes, apenas quando necessárias.
GRANT CREATE JOB TO LAB_OPL_JOB;
GRANT CREATE DATABASE LINK TO LAB_OPL_DBLINK;

-- Diagnóstico: views específicas necessárias ao oradiag no modo DBA.
-- ATENÇÃO: abrangem todos os schemas do PDB, não só ESTUDO.
-- Não concede SELECT ANY DICTIONARY nem SELECT_CATALOG_ROLE.
GRANT CREATE SESSION TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TABLES TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TAB_COMMENTS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TAB_COLS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_COL_COMMENTS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_CONS_COLUMNS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_CONSTRAINTS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_IND_COLUMNS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_IND_EXPRESSIONS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_INDEXES TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_VIEWS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_SOURCE TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TRIGGERS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_SEQUENCES TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_SYNONYMS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_OBJECTS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TAB_PRIVS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TAB_IDENTITY_COLS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_TRIGGER_ORDERING TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_DEPENDENCIES TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_USERS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_SYS_PRIVS TO LAB_OPL_DIAG;
GRANT SELECT ON SYS.DBA_ROLE_PRIVS TO LAB_OPL_DIAG;

-- Agente: somente objeto de exemplo com dados fictícios explicitamente escolhido.
-- READ não autoriza SELECT FOR UPDATE nem LOCK TABLE.
GRANT CREATE SESSION TO LAB_OPL_AGENTE;
GRANT READ ON ESTUDO.PRODUTOS TO LAB_OPL_AGENTE;

-- Nenhum papel recebe DBA ou privilégios ANY.
-- Atribua papéis somente a contas novas e dedicadas; PUBLIC, outros papéis e
-- grants diretos também precisam ser avaliados. Não conceda esses papéis a PUBLIC.
