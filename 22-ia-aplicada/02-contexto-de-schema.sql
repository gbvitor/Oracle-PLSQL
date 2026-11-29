-- =============================================================================
-- Tópico : Contexto de schema compacto para um assistente de IA
-- Seção  : 22-ia-aplicada
-- Versão : 19c (SEARCH_CONDITION_VC exige 12c+; JSON_ARRAYAGG 12.2+)
-- Requer : schema de exemplo (00-ambiente); só leitura do dicionário (ALL_*)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
--
-- Gera, sem criar nenhum objeto e sem ler nenhuma linha de dado de negócio:
--   Parte 1 — Markdown: tabela, linhas (estatística), comentário, colunas com tipo,
--             obrigatoriedade, valores distintos (estatística) e comentário; PK, FKs,
--             CHECKs escritos pelo desenvolvedor (os domínios: status IN (...)).
--   Parte 2 — o mesmo em JSON, para ferramentas.
-- Para gravar em arquivo: SPOOL contexto.md antes e SPOOL OFF depois (12-sqlplus-sqlcl/06).
-- Troque :dono para documentar outro schema que você enxerga.
-- =============================================================================

SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 400
SET TRIMSPOOL ON
SET TRIMOUT ON
SET LONG 1000000
SET LONGCHUNKSIZE 1000000

VARIABLE dono VARCHAR2(128)
EXEC :dono := USER

-- Parte 1 — Markdown.
-- Esperado: "## CLIENTES (12 linhas) — Clientes pessoa fisica..." (o número de linhas vem da
-- estatística; "?" se a tabela nunca foi analisada), colunas, PK, FK e CHECK de cada tabela.
WITH tabs AS (
    SELECT t.table_name, t.num_rows, c.comments
      FROM all_tables t
      LEFT JOIN all_tab_comments c
        ON c.owner = t.owner AND c.table_name = t.table_name
     WHERE t.owner = :dono
       AND t.table_name NOT LIKE 'TMP\_%' ESCAPE '\'
       AND t.table_name NOT LIKE 'DBTOOLS$%'
       AND t.nested = 'NO'
       AND t.secondary = 'N'
),
cols AS (
    SELECT c.table_name, c.column_id,
           '- `' || LOWER(c.column_name) || '` ' || c.data_type
           || CASE
                  WHEN c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2') THEN '(' || c.char_length || ')'
                  WHEN c.data_type = 'NUMBER' AND c.data_precision IS NOT NULL
                      THEN '(' || c.data_precision || NVL2(NULLIF(c.data_scale, 0), ',' || c.data_scale, '') || ')'
              END
           || CASE c.nullable WHEN 'N' THEN ' obrigatória' END
           || CASE WHEN c.num_distinct IS NOT NULL THEN ' · ~' || c.num_distinct || ' distintos' END
           || CASE WHEN cc.comments IS NOT NULL THEN ' — ' || cc.comments END AS linha
      FROM all_tab_columns c
      LEFT JOIN all_col_comments cc
        ON cc.owner = c.owner AND cc.table_name = c.table_name AND cc.column_name = c.column_name
     WHERE c.owner = :dono
),
restricoes AS (
    SELECT k.table_name, k.constraint_type, k.constraint_name,
           k.search_condition_vc,
           (SELECT LISTAGG(LOWER(kc.column_name), ', ') WITHIN GROUP (ORDER BY kc.position)
              FROM all_cons_columns kc
             WHERE kc.owner = k.owner AND kc.constraint_name = k.constraint_name) AS colunas,
           (SELECT MAX(LOWER(r.table_name)) || '(' ||
                   LISTAGG(LOWER(rc.column_name), ', ') WITHIN GROUP (ORDER BY rc.position) || ')'
              FROM all_constraints r
              JOIN all_cons_columns rc
                ON rc.owner = r.owner AND rc.constraint_name = r.constraint_name
             WHERE r.owner = k.r_owner AND r.constraint_name = k.r_constraint_name) AS destino
      FROM all_constraints k
     WHERE k.owner = :dono
       AND k.constraint_type IN ('P', 'R', 'C')
       AND k.generated = 'USER NAME'
)
SELECT linha
  FROM (
        SELECT table_name, 0 AS ordem, 0 AS sub,
               CHR(10) || '## ' || table_name || ' (' || NVL(TO_CHAR(num_rows), '?') || ' linhas)'
               || CASE WHEN comments IS NOT NULL THEN ' — ' || comments END AS linha
          FROM tabs
        UNION ALL
        SELECT c.table_name, 1, c.column_id, c.linha
          FROM cols c JOIN tabs t ON t.table_name = c.table_name
        UNION ALL
        SELECT r.table_name,
               CASE r.constraint_type WHEN 'P' THEN 2 WHEN 'R' THEN 3 ELSE 4 END,
               ROW_NUMBER() OVER (PARTITION BY r.table_name, r.constraint_type ORDER BY r.constraint_name),
               CASE r.constraint_type
                   WHEN 'P' THEN '- PK: ' || r.colunas
                   WHEN 'R' THEN '- FK: ' || r.colunas || ' → ' || r.destino
                   ELSE '- CHECK: ' || r.search_condition_vc
               END
          FROM restricoes r JOIN tabs t ON t.table_name = r.table_name
       )
 ORDER BY table_name, ordem, sub;

-- Parte 2 — JSON (uma linha; formate com SET SQLFORMAT json-formatted no SQLcl, ou jq).
-- Esperado: [{"tabela":"CATEGORIAS","linhas":...,"colunas":[{"nome":"ID_CATEGORIA","tipo":"NUMBER",...}...]},...]
SELECT JSON_ARRAYAGG(
           JSON_OBJECT(
               'tabela'      VALUE t.table_name,
               'linhas'      VALUE t.num_rows,
               'comentario'  VALUE tc.comments,
               'colunas'     VALUE (
                   SELECT JSON_ARRAYAGG(
                              JSON_OBJECT('nome'        VALUE c.column_name,
                                          'tipo'        VALUE c.data_type,
                                          'obrigatoria' VALUE CASE c.nullable WHEN 'N' THEN 'S' ELSE 'N' END,
                                          'comentario'  VALUE cc.comments
                                          ABSENT ON NULL)
                              ORDER BY c.column_id RETURNING CLOB)
                     FROM all_tab_columns c
                     LEFT JOIN all_col_comments cc
                       ON cc.owner = c.owner AND cc.table_name = c.table_name
                      AND cc.column_name = c.column_name
                    WHERE c.owner = t.owner AND c.table_name = t.table_name)
               ABSENT ON NULL RETURNING CLOB)
           ORDER BY t.table_name RETURNING CLOB) AS contexto_json
  FROM all_tables t
  LEFT JOIN all_tab_comments tc
    ON tc.owner = t.owner AND tc.table_name = t.table_name
 WHERE t.owner = :dono
   AND t.table_name NOT LIKE 'TMP\_%' ESCAPE '\'
   AND t.table_name NOT LIKE 'DBTOOLS$%'
   AND t.nested = 'NO'
   AND t.secondary = 'N';

SET HEADING ON
SET FEEDBACK ON
SET PAGESIZE 100
