-- =============================================================================
-- Kit    : Tabelas sem chave primária (e sem nenhuma chave única)
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_TABLES, ALL_CONSTRAINTS, ALL_INDEXES
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetro: :dono (padrão: usuário conectado).
-- Sem PK, duplicidade entra sem aviso, não há como apontar FK para a tabela,
-- ferramentas de replicação/CDC e editores de dados (DataGrip, SQL Developer)
-- não conseguem identificar a linha com segurança. Exceções legítimas: staging
-- de carga, log só de inserção, tabela temporária.
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN table_name  FORMAT A30
COLUMN situacao    FORMAT A34
COLUMN temporaria  FORMAT A10

VARIABLE dono VARCHAR2(128)
EXEC :dono := USER

-- Esperado (schema de exemplo): vazio — todas as tabelas têm PK.
SELECT t.table_name,
       t.num_rows,
       TO_CHAR(t.last_analyzed, 'YYYY-MM-DD') AS analisada,
       t.temporary                            AS temporaria,
       CASE
           WHEN EXISTS (SELECT 1 FROM all_constraints u
                         WHERE u.owner = t.owner AND u.table_name = t.table_name
                           AND u.constraint_type = 'U')
               THEN 'sem PK, mas com UNIQUE'
           WHEN EXISTS (SELECT 1 FROM all_indexes i
                         WHERE i.table_owner = t.owner AND i.table_name = t.table_name
                           AND i.uniqueness = 'UNIQUE')
               THEN 'sem PK, mas com índice único'
           ELSE 'sem nenhuma chave'
       END AS situacao
  FROM all_tables t
 WHERE t.owner = NVL(UPPER(:dono), USER)
   AND t.nested = 'NO'
   AND t.dropped = 'NO'
   AND t.table_name NOT LIKE 'MLOG$%'
   AND t.table_name NOT LIKE 'RUPD$%'
   AND NOT EXISTS (SELECT 1 FROM all_constraints c
                    WHERE c.owner = t.owner
                      AND c.table_name = t.table_name
                      AND c.constraint_type = 'P')
 ORDER BY CASE WHEN t.temporary = 'Y' THEN 1 ELSE 0 END, t.num_rows DESC NULLS LAST, t.table_name;

-- Próximo passo para uma tabela sem chave: medir se a candidata é única de fato.
--   SELECT col1, col2, COUNT(*) FROM tabela GROUP BY col1, col2 HAVING COUNT(*) > 1;
-- Ver 05-consultas/08-duplicidades.md.
