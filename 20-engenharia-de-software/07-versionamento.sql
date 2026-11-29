-- =============================================================================
-- Tópico : Versionamento — extrair o DDL do schema com DBMS_METADATA, um arquivo
--          por objeto, pronto para entrar no Git
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente). SQL*Plus ou SQLcl com HOST liberado
--          (cria pastas com mkdir -p: Linux/macOS; no Windows, troque o comando).
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Uso:  @07-versionamento.sql             grava em /tmp/ddl_export/<tipo>/<nome>.sql
--       @07-versionamento.sql ./db/src     grava na pasta indicada
-- O script só LÊ o dicionário; não cria nem altera objetos.
-- =============================================================================

SET DEFINE ON
SET VERIFY OFF
SET FEEDBACK OFF
SET LINESIZE 32767
SET LONG 2000000
SET LONGCHUNKSIZE 32767
SET PAGESIZE 0
SET TRIMSPOOL ON
SET HEADING OFF

-- Argumento opcional: se o script for chamado sem argumento, a consulta sem linhas
-- define a variável 1 vazia (sem perguntar nada); o NVL aplica o padrão.
SET TERMOUT OFF
COLUMN 1 NEW_VALUE 1
SELECT NULL AS "1" FROM dual WHERE 1 = 0;
COLUMN destino NEW_VALUE destino
SELECT NVL('&1', '/tmp/ddl_export') AS destino FROM dual;
SET TERMOUT ON

-- -----------------------------------------------------------------------------
-- 1. Transformações: DDL limpo, comparável entre ambientes.
--    Sem STORAGE/TABLESPACE (mudam de ambiente para ambiente), sem o nome do schema
--    (o mesmo script instala em outro usuário), com terminador.
-- -----------------------------------------------------------------------------
BEGIN
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SEGMENT_ATTRIBUTES', FALSE);
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'STORAGE', FALSE);
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SQLTERMINATOR', TRUE);
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'PRETTY', TRUE);
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'EMIT_SCHEMA', FALSE);
    -- FKs em arquivo próprio (ref_constraints), para a ordem de criação não importar.
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'REF_CONSTRAINTS', FALSE);
END;
/

-- -----------------------------------------------------------------------------
-- 2. Gera um script com um bloco SPOOL + GET_DDL por objeto e o executa.
--    Tipos do DBMS_METADATA usam '_' (PACKAGE_SPEC); pasta em minúsculas.
-- -----------------------------------------------------------------------------
SET TERMOUT OFF
SPOOL &&destino._gerar.sql
SELECT 'HOST mkdir -p &&destino/' || pasta || CHR(10)
    || 'SPOOL &&destino/' || pasta || '/' || LOWER(object_name) || '.sql' || CHR(10)
    || 'SELECT DBMS_METADATA.GET_DDL(''' || tipo_md || ''', ''' || object_name || ''') FROM dual;' || CHR(10)
    || CASE WHEN tipo_md = 'TABLE' THEN
          'SELECT DBMS_METADATA.GET_DEPENDENT_DDL(''COMMENT'', ''' || object_name || ''') FROM dual'
          || ' WHERE EXISTS (SELECT 1 FROM user_col_comments WHERE table_name = ''' || object_name
          || ''' AND comments IS NOT NULL UNION ALL SELECT 1 FROM user_tab_comments WHERE table_name = '''
          || object_name || ''' AND comments IS NOT NULL);' || CHR(10)
       END
    || 'SPOOL OFF'
  FROM (
        SELECT object_name,
               CASE object_type WHEN 'PACKAGE' THEN 'PACKAGE_SPEC'
                                WHEN 'PACKAGE BODY' THEN 'PACKAGE_BODY'
                                WHEN 'TYPE' THEN 'TYPE_SPEC'
                                WHEN 'TYPE BODY' THEN 'TYPE_BODY'
                                ELSE REPLACE(object_type, ' ', '_') END AS tipo_md,
               LOWER(REPLACE(object_type, ' ', '_')) || 's' AS pasta
          FROM user_objects
         WHERE object_type IN ('TABLE', 'VIEW', 'SEQUENCE', 'PROCEDURE', 'FUNCTION',
                               'PACKAGE', 'PACKAGE BODY', 'TRIGGER', 'TYPE', 'TYPE BODY',
                               'MATERIALIZED VIEW', 'SYNONYM')
           AND object_name NOT LIKE 'BIN$%'
           AND object_name NOT LIKE 'SYS\_%' ESCAPE '\'
           AND object_name NOT LIKE 'TMP\_%' ESCAPE '\'
           AND object_name NOT LIKE 'ISEQ$$%'
           AND generated = 'N'
        UNION ALL
        -- Índices que não são de constraint (os de PK/UK saem com a tabela).
        SELECT index_name, 'INDEX', 'indexes'
          FROM user_indexes i
         WHERE index_type NOT IN ('LOB')
           AND NOT EXISTS (SELECT 1 FROM user_constraints c WHERE c.index_name = i.index_name)
           AND index_name NOT LIKE 'SYS\_%' ESCAPE '\'
           AND index_name NOT LIKE 'TMP\_%' ESCAPE '\'
        UNION ALL
        SELECT constraint_name, 'REF_CONSTRAINT', 'ref_constraints'
          FROM user_constraints
         WHERE constraint_type = 'R'
           AND table_name NOT LIKE 'TMP\_%' ESCAPE '\'
       )
 ORDER BY pasta, object_name;
SPOOL OFF

@&&destino._gerar.sql
SET TERMOUT ON
HOST rm -f &&destino._gerar.sql

-- -----------------------------------------------------------------------------
-- 3. Conferência: o que foi gravado.
-- Esperado (schema de exemplo): tables/ com 7 arquivos, indexes/ com 8,
-- ref_constraints/ com 8
-- -----------------------------------------------------------------------------
SET FEEDBACK ON
SET HEADING ON
SET PAGESIZE 100
SET LINESIZE 200
PROMPT == Arquivos gerados
HOST for d in &&destino/*/; do echo "$(basename $d): $(ls $d | wc -l)"; done
PROMPT == Exemplo: tables/clientes.sql
HOST head -20 &&destino/tables/clientes.sql

BEGIN
    DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'DEFAULT');
END;
/
UNDEFINE destino
UNDEFINE 1
