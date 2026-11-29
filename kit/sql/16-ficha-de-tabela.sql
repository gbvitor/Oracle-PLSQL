-- =============================================================================
-- Kit    : Ficha completa de uma tabela — colunas, chaves, índices, quem aponta
--          para ela, triggers, quem depende dela, grants, tamanho e estatísticas
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : visões ALL_; tamanho em DBA_SEGMENTS (SELECT ANY DICTIONARY)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :dono    dono da tabela (padrão: usuário conectado)
--   :tabela  tabela (o padrão PEDIDOS é do schema de exemplo)
-- A primeira coisa a rodar antes de alterar, corrigir ou consultar uma tabela
-- que você não conhece.
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 200
COLUMN column_name   FORMAT A30
COLUMN tipo          FORMAT A18
COLUMN data_default  FORMAT A20
COLUMN comentario    FORMAT A50 TRUNCATED
COLUMN colunas       FORMAT A40
COLUMN referencia    FORMAT A40
COLUMN condicao      FORMAT A50 TRUNCATED
COLUMN dependente    FORMAT A45

VARIABLE dono   VARCHAR2(128)
VARIABLE tabela VARCHAR2(128)
EXEC :dono := USER
EXEC :tabela := 'PEDIDOS'

-- 1. Identidade: comentário, linhas pelas estatísticas, quando foram coletadas,
-- particionamento, tipo de log, tamanho alocado.
SELECT t.table_name, c.comments AS comentario, t.num_rows,
       TO_CHAR(t.last_analyzed, 'YYYY-MM-DD HH24:MI') AS analisada,
       t.partitioned, t.temporary, t.logging, t.tablespace_name,
       (SELECT ROUND(SUM(bytes) / 1048576, 2) FROM dba_segments s
         WHERE s.owner = t.owner AND s.segment_name = t.table_name) AS mb
  FROM all_tables t
  LEFT JOIN all_tab_comments c ON c.owner = t.owner AND c.table_name = t.table_name
 WHERE t.owner = NVL(UPPER(:dono), USER)
   AND t.table_name = UPPER(:tabela);

-- 2. Colunas.
SELECT c.column_id AS n, c.column_name,
       c.data_type ||
       CASE
           WHEN c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR')
               THEN '(' || c.char_length || DECODE(c.char_used, 'C', ' CHAR', '') || ')'
           WHEN c.data_type = 'NUMBER' AND c.data_precision IS NOT NULL
               THEN '(' || c.data_precision || NULLIF(',' || c.data_scale, ',0') || ')'
       END AS tipo,
       c.nullable, c.data_default, c.virtual_column AS virtual, c.identity_column AS ident,
       cc.comments AS comentario
  FROM all_tab_cols c
  LEFT JOIN all_col_comments cc
    ON cc.owner = c.owner AND cc.table_name = c.table_name AND cc.column_name = c.column_name
 WHERE c.owner = NVL(UPPER(:dono), USER)
   AND c.table_name = UPPER(:tabela)
   AND c.hidden_column = 'NO'
 ORDER BY c.column_id;

-- 3. Constraints (exceto NOT NULL), com colunas e, para FK, a tabela referenciada.
SELECT k.constraint_name, k.constraint_type AS t,
       (SELECT LISTAGG(cc.column_name, ', ') WITHIN GROUP (ORDER BY cc.position)
          FROM all_cons_columns cc
         WHERE cc.owner = k.owner AND cc.constraint_name = k.constraint_name) AS colunas,
       r.table_name || NULLIF(' (' || k.delete_rule || ')', ' (NO ACTION)') AS referencia,
       k.search_condition_vc AS condicao,
       k.status, k.validated
  FROM all_constraints k
  LEFT JOIN all_constraints r ON r.owner = k.r_owner AND r.constraint_name = k.r_constraint_name
 WHERE k.owner = NVL(UPPER(:dono), USER)
   AND k.table_name = UPPER(:tabela)
   AND NOT (k.constraint_type = 'C' AND k.search_condition_vc LIKE '%IS NOT NULL'
            AND k.generated = 'GENERATED NAME')
 ORDER BY DECODE(k.constraint_type, 'P', 1, 'U', 2, 'R', 3, 4), k.constraint_name;

-- 4. Quem aponta para esta tabela (FKs de outras tabelas) — o que impede ou é
-- afetado por um DELETE aqui.
SELECT f.owner || '.' || f.table_name AS referencia, f.constraint_name,
       (SELECT LISTAGG(cc.column_name, ', ') WITHIN GROUP (ORDER BY cc.position)
          FROM all_cons_columns cc
         WHERE cc.owner = f.owner AND cc.constraint_name = f.constraint_name) AS colunas,
       f.delete_rule, f.status
  FROM all_constraints f
  JOIN all_constraints p ON p.owner = f.r_owner AND p.constraint_name = f.r_constraint_name
 WHERE p.owner = NVL(UPPER(:dono), USER)
   AND p.table_name = UPPER(:tabela)
   AND f.constraint_type = 'R'
 ORDER BY 1;

-- 5. Índices, com colunas (ou expressão, para índice baseado em função).
SELECT i.index_name, i.index_type, i.uniqueness, i.status,
       (SELECT LISTAGG(ic.column_name || DECODE(ic.descend, 'DESC', ' DESC'), ', ')
                   WITHIN GROUP (ORDER BY ic.column_position)
          FROM all_ind_columns ic
         WHERE ic.index_owner = i.owner AND ic.index_name = i.index_name) AS colunas,
       i.distinct_keys, i.clustering_factor
  FROM all_indexes i
 WHERE i.table_owner = NVL(UPPER(:dono), USER)
   AND i.table_name = UPPER(:tabela)
 ORDER BY i.index_name;

-- 6. Triggers da tabela.
SELECT trigger_name, trigger_type, triggering_event, status, when_clause AS condicao
  FROM all_triggers
 WHERE table_owner = NVL(UPPER(:dono), USER)
   AND table_name = UPPER(:tabela)
 ORDER BY trigger_type, trigger_name;

-- 7. Quem depende da tabela (views, código, sinônimos) — primeiro nível.
-- A árvore completa está em 03-arvore-dependencias.sql.
SELECT d.owner || '.' || d.name AS dependente, d.type
  FROM all_dependencies d
 WHERE d.referenced_owner = NVL(UPPER(:dono), USER)
   AND d.referenced_name = UPPER(:tabela)
   AND d.referenced_type = 'TABLE'
 ORDER BY d.type, 1;

-- 8. Grants concedidos sobre a tabela.
SELECT grantee, privilege, grantable, grantor
  FROM all_tab_privs
 WHERE table_schema = NVL(UPPER(:dono), USER)
   AND table_name = UPPER(:tabela)
 ORDER BY grantee, privilege;
