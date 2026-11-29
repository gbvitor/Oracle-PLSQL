-- =============================================================================
-- Tópico : Comparação entre ambientes — inventário com assinatura por objeto
--          (código e estrutura de tabela) e comparação de duas fotos
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente). Nenhum privilégio extra: usa ORA_HASH
--          e STANDARD_HASH [12c+], não DBMS_CRYPTO (que exige grant de SYS).
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Em ambientes reais, a mesma consulta roda em cada banco; as fotos são comparadas
-- por DB link, por arquivo (CSV) ou pela ferramenta kit/oradiag. Aqui, "teste" e
-- "produção" são duas fotos do mesmo schema, antes e depois de uma mudança.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN tipo        FORMAT A14
COLUMN objeto      FORMAT A26
COLUMN situacao    FORMAT A10
COLUMN detalhe     FORMAT A60
COLUMN assinatura  FORMAT A16
COLUMN assinatura_teste FORMAT A16
COLUMN assinatura_prod  FORMAT A16
COLUMN grantee   FORMAT A12
COLUMN privilege FORMAT A20
COLUMN parameter FORMAT A24
COLUMN value     FORMAT A20
COLUMN plsql_code_type FORMAT A12
COLUMN plsql_ccflags   FORMAT A20

-- -----------------------------------------------------------------------------
-- 1. O inventário. Uma linha por objeto, com uma ASSINATURA que muda quando o
--    conteúdo muda:
--    - código (USER_SOURCE): soma de ORA_HASH de cada linha numerada, mais a
--      contagem de linhas e o tamanho total;
--    - tabela (USER_TAB_COLUMNS): o mesmo sobre a definição de cada coluna.
--    ORA_HASH tem 32 bits: a chance de uma alteração passar despercebida existe,
--    mas é desprezível para este uso (detectar divergência). Para assinatura
--    criptográfica, DBMS_CRYPTO.HASH sobre o DDL, com o grant.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW tmp_vw_inventario AS
WITH codigo AS (
    SELECT type AS tipo, name AS objeto,
           COUNT(*) || ':' || SUM(LENGTH(text)) || ':' || SUM(ORA_HASH(line || '|' || text)) AS conteudo
      FROM user_source
     GROUP BY type, name
), tabela AS (
    SELECT 'TABLE' AS tipo, table_name AS objeto,
           COUNT(*) || ':' || SUM(ORA_HASH(column_id || '|' || column_name || '|' || data_type || '|'
                 || data_length || '|' || data_precision || '|' || data_scale || '|' || nullable)) AS conteudo
      FROM user_tab_columns
     WHERE table_name IN (SELECT table_name FROM user_tables)
     GROUP BY table_name
), indice AS (
    SELECT 'INDEX' AS tipo, index_name AS objeto,
           COUNT(*) || ':' || SUM(ORA_HASH(column_position || '|' || table_name || '|' || column_name
                 || '|' || descend)) AS conteudo
      FROM user_ind_columns
     GROUP BY index_name
)
SELECT o.object_type AS tipo,
       o.object_name AS objeto,
       o.status,
       o.last_ddl_time,
       -- Objetos sem conteúdo comparável aqui (sequence) ficam sem assinatura.
       CASE WHEN COALESCE(c.conteudo, t.conteudo, i.conteudo) IS NOT NULL THEN
            SUBSTR(RAWTOHEX(STANDARD_HASH(COALESCE(c.conteudo, t.conteudo, i.conteudo), 'SHA256')), 1, 16)
       END AS assinatura
  FROM user_objects o
  LEFT JOIN codigo c ON c.tipo = o.object_type AND c.objeto = o.object_name
  LEFT JOIN tabela t ON t.tipo = o.object_type AND t.objeto = o.object_name
  LEFT JOIN indice i ON i.tipo = o.object_type AND i.objeto = o.object_name
 WHERE o.object_type IN ('TABLE', 'VIEW', 'PROCEDURE', 'FUNCTION', 'PACKAGE', 'PACKAGE BODY',
                         'TRIGGER', 'TYPE', 'TYPE BODY', 'SEQUENCE', 'INDEX')
   AND o.object_name NOT LIKE 'BIN$%'
   AND o.object_name NOT IN ('TMP_VW_INVENTARIO', 'TMP_INV_TESTE', 'TMP_INV_PRODUCAO');

-- -----------------------------------------------------------------------------
-- 2. "Ambiente de teste": um objeto de código e a foto.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tmp_taxa_frete (p_uf IN VARCHAR2) RETURN NUMBER IS
BEGIN
    RETURN CASE p_uf WHEN 'SP' THEN 0 ELSE 25 END;
END tmp_taxa_frete;
/
CREATE OR REPLACE PROCEDURE tmp_obsoleta IS BEGIN NULL; END tmp_obsoleta;
/

CREATE TABLE tmp_inv_teste AS SELECT * FROM tmp_vw_inventario;

-- -----------------------------------------------------------------------------
-- 3. "Produção" divergiu: alguém corrigiu a function direto, criou um índice,
--    aumentou uma coluna e removeu uma procedure.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tmp_taxa_frete (p_uf IN VARCHAR2) RETURN NUMBER IS
BEGIN
    RETURN CASE p_uf WHEN 'SP' THEN 0 WHEN 'RJ' THEN 15 ELSE 25 END;
END tmp_taxa_frete;
/
ALTER TABLE clientes MODIFY (email VARCHAR2(200));
CREATE INDEX tmp_ix_clientes_email ON clientes (email);
DROP PROCEDURE tmp_obsoleta;

CREATE TABLE tmp_inv_producao AS SELECT * FROM tmp_vw_inventario;

-- -----------------------------------------------------------------------------
-- 4. Comparação: FULL OUTER JOIN das duas fotos.
-- Esperado (4 linhas):
--   FUNCTION TMP_TAXA_FRETE   ALTERADO
--   INDEX    TMP_IX_CLIENTES_EMAIL  SÓ PROD
--   PROCEDURE TMP_OBSOLETA    SÓ TESTE
--   TABLE    CLIENTES         ALTERADO
-- -----------------------------------------------------------------------------
SELECT NVL(t.tipo, p.tipo)     AS tipo,
       NVL(t.objeto, p.objeto) AS objeto,
       CASE WHEN t.objeto IS NULL THEN 'SÓ PROD'
            WHEN p.objeto IS NULL THEN 'SÓ TESTE'
            WHEN t.status <> p.status THEN 'STATUS'
            ELSE 'ALTERADO' END AS situacao,
       t.assinatura AS assinatura_teste,
       p.assinatura AS assinatura_prod
  FROM tmp_inv_teste t
  FULL OUTER JOIN tmp_inv_producao p ON p.tipo = t.tipo AND p.objeto = t.objeto
 WHERE t.objeto IS NULL OR p.objeto IS NULL
    OR t.status <> p.status
    OR DECODE(t.assinatura, p.assinatura, 0, 1) = 1
 ORDER BY 1, 2;

-- -----------------------------------------------------------------------------
-- 5. Para um objeto ALTERADO, a diferença linha a linha (com DB link seria
--    user_source@prod de um lado). Aqui: a versão de "teste" foi guardada antes?
--    Não; por isso o passo 2 de 09-implantacao-e-rollback.sql guarda o DDL. A
--    consulta abaixo mostra o formato do diff entre duas fontes quaisquer.
-- Esperado: a linha do RETURN aparece como "só em B"
-- -----------------------------------------------------------------------------
WITH fonte_a AS (
    SELECT 1 AS line, 'FUNCTION tmp_taxa_frete (p_uf IN VARCHAR2) RETURN NUMBER IS' AS text FROM dual UNION ALL
    SELECT 2, 'BEGIN' FROM dual UNION ALL
    SELECT 3, '    RETURN CASE p_uf WHEN ''SP'' THEN 0 ELSE 25 END;' FROM dual UNION ALL
    SELECT 4, 'END tmp_taxa_frete;' FROM dual
), fonte_b AS (
    SELECT line, RTRIM(text, CHR(10)) AS text FROM user_source WHERE name = 'TMP_TAXA_FRETE'
)
SELECT 'só em A' AS lado, line, text AS detalhe FROM (SELECT * FROM fonte_a MINUS SELECT * FROM fonte_b)
UNION ALL
SELECT 'só em B', line, text FROM (SELECT * FROM fonte_b MINUS SELECT * FROM fonte_a)
 ORDER BY line, lado;

-- -----------------------------------------------------------------------------
-- 6. Além do código: o que mais costuma divergir entre ambientes.
-- -----------------------------------------------------------------------------
-- Grants que este schema DEU (quem pode usar os objetos).
-- Esperado: PUBLIC | <usuário> | INHERIT PRIVILEGES — concedido automaticamente a
-- todo usuário criado desde o 12c; nada mais no schema de exemplo
SELECT grantee, table_name AS objeto, privilege FROM user_tab_privs_made ORDER BY 1, 2, 3;

-- Parâmetros NLS que mudam resultado de conversão e de ordenação.
-- Esperado: os valores do banco (compare com os do outro ambiente)
SELECT parameter, value FROM nls_database_parameters
 WHERE parameter IN ('NLS_CHARACTERSET', 'NLS_NCHAR_CHARACTERSET', 'NLS_LENGTH_SEMANTICS', 'NLS_SORT', 'NLS_COMP')
 ORDER BY parameter;

-- Configurações de compilação por objeto (PLSQL_CCFLAGS de depuração esquecido,
-- otimização diferente, avisos).
-- Esperado: TMP_TAXA_FRETE com PLSQL_OPTIMIZE_LEVEL 2 e PLSQL_CCFLAGS vazio
SELECT name AS objeto, type AS tipo, plsql_optimize_level, plsql_code_type, plsql_ccflags
  FROM user_plsql_object_settings
 WHERE name LIKE 'TMP\_%' ESCAPE '\';

-- -----------------------------------------------------------------------------
-- Limpeza (desfaz também a "divergência" da tabela clientes)
-- -----------------------------------------------------------------------------
DROP INDEX tmp_ix_clientes_email;
ALTER TABLE clientes MODIFY (email VARCHAR2(120));
DROP FUNCTION tmp_taxa_frete;
DROP TABLE tmp_inv_producao PURGE;
DROP TABLE tmp_inv_teste PURGE;
DROP VIEW tmp_vw_inventario;
