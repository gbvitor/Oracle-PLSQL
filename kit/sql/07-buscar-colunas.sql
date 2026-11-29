-- =============================================================================
-- Kit    : Onde está esta informação? Busca de colunas por nome e por comentário
-- Seção  : kit/sql
-- Versão : 19c (ALL_USERS.ORACLE_MAINTAINED exige 12c+)
-- Requer : ALL_TAB_COLUMNS, ALL_COL_COMMENTS, ALL_TAB_COMMENTS, ALL_USERS
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :termo  trecho procurado no nome da coluna ou no comentário (sem curingas)
--   :dono   schema (padrão: usuário conectado); '%' = todos os schemas de
--           aplicação visíveis (exclui os mantidos pela Oracle)
-- Para procurar um VALOR (e não um nome de coluna), use 15-buscar-valor.sql.
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 200
COLUMN owner        FORMAT A16
COLUMN table_name   FORMAT A30
COLUMN column_name  FORMAT A30
COLUMN tipo         FORMAT A18
COLUMN comentario   FORMAT A60 TRUNCATED

VARIABLE dono  VARCHAR2(128)
VARIABLE termo VARCHAR2(200)
EXEC :dono := USER
EXEC :termo := 'CLIENTE'

-- 1. Colunas cujo nome ou comentário contém o termo.
-- Esperado (schema de exemplo, termo CLIENTE): ID_CLIENTE em CLIENTES e PEDIDOS, e
-- as colunas comentadas com "cliente".
SELECT c.owner,
       c.table_name,
       c.column_name,
       c.data_type ||
       CASE
           WHEN c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR', 'RAW')
               THEN '(' || c.char_length || ')'
           WHEN c.data_type = 'NUMBER' AND c.data_precision IS NOT NULL
               THEN '(' || c.data_precision || NULLIF(',' || c.data_scale, ',0') || ')'
       END AS tipo,
       c.nullable,
       cc.comments AS comentario
  FROM all_tab_columns c
  JOIN all_users u
    ON u.username = c.owner
   AND u.oracle_maintained = 'N'
  LEFT JOIN all_col_comments cc
    ON cc.owner       = c.owner
   AND cc.table_name  = c.table_name
   AND cc.column_name = c.column_name
 WHERE c.owner LIKE NVL(UPPER(:dono), USER)
   AND c.table_name NOT LIKE 'BIN$%'
   AND (UPPER(c.column_name) LIKE '%' || UPPER(:termo) || '%'
        OR UPPER(cc.comments) LIKE '%' || UPPER(:termo) || '%')
 ORDER BY c.owner, c.table_name, c.column_id;

-- 2. Tabelas e views cujo nome ou comentário contém o termo.
SELECT tc.owner, tc.table_name, tc.table_type, tc.comments AS comentario
  FROM all_tab_comments tc
  JOIN all_users u
    ON u.username = tc.owner
   AND u.oracle_maintained = 'N'
 WHERE tc.owner LIKE NVL(UPPER(:dono), USER)
   AND tc.table_name NOT LIKE 'BIN$%'
   AND (UPPER(tc.table_name) LIKE '%' || UPPER(:termo) || '%'
        OR UPPER(tc.comments) LIKE '%' || UPPER(:termo) || '%')
 ORDER BY tc.owner, tc.table_name;

-- 3. O mesmo nome de coluna em várias tabelas: candidatas a ligação, declarada ou
-- não. Quantas tabelas têm a coluna, e quantas a têm em FK.
SELECT c.column_name,
       COUNT(DISTINCT c.table_name) AS tabelas,
       COUNT(DISTINCT CASE WHEN fk.constraint_name IS NOT NULL THEN c.table_name END) AS em_fk
  FROM all_tab_columns c
  LEFT JOIN (SELECT cc.owner, cc.table_name, cc.column_name, cc.constraint_name
               FROM all_cons_columns cc
               JOIN all_constraints k
                 ON k.owner = cc.owner
                AND k.constraint_name = cc.constraint_name
              WHERE k.constraint_type = 'R') fk
    ON fk.owner       = c.owner
   AND fk.table_name  = c.table_name
   AND fk.column_name = c.column_name
 WHERE c.owner = NVL(UPPER(:dono), USER)
   AND UPPER(c.column_name) LIKE '%' || UPPER(:termo) || '%'
 GROUP BY c.column_name
 ORDER BY tabelas DESC, c.column_name;
