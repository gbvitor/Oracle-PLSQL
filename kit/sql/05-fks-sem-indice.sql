-- =============================================================================
-- Kit    : Chaves estrangeiras sem índice de apoio
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_CONSTRAINTS, ALL_CONS_COLUMNS, ALL_INDEXES, ALL_IND_COLUMNS, ALL_TABLES
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetro: :dono (padrão: usuário conectado).
-- Por que importa: sem índice cujas colunas iniciais sejam as da FK, um DELETE
-- na tabela pai (ou UPDATE da chave do pai) precisa de trava de tabela (TM) na
-- filha durante o comando, e cada verificação lê a filha inteira. É causa
-- clássica de bloqueio "inexplicável" e de lentidão em exclusão.
-- Quando NÃO criar: tabela pai que nunca tem DELETE nem UPDATE de chave, e filha
-- que nunca é consultada pela FK; o índice só custaria espaço e DML.
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN tabela        FORMAT A30
COLUMN fk            FORMAT A32
COLUMN colunas       FORMAT A40
COLUMN tabela_pai    FORMAT A30
COLUMN sugestao      FORMAT A90

VARIABLE dono VARCHAR2(128)
EXEC :dono := USER

-- Uma FK está coberta quando existe um índice cujas N primeiras colunas são
-- exatamente as N colunas da FK, em qualquer ordem.
-- Esperado (schema de exemplo): vazio — o 02-criar-schema.sql já indexa as FKs.
WITH fk_col AS (
    SELECT c.owner, c.table_name, c.constraint_name, c.r_owner, c.r_constraint_name,
           cc.column_name, cc.position
      FROM all_constraints c
      JOIN all_cons_columns cc
        ON cc.owner           = c.owner
       AND cc.constraint_name = c.constraint_name
       AND cc.table_name      = c.table_name
     WHERE c.constraint_type = 'R'
       AND c.owner = NVL(UPPER(:dono), USER)
       AND c.table_name NOT LIKE 'BIN$%'
),
fk AS (
    SELECT owner, table_name, constraint_name, r_owner, r_constraint_name,
           COUNT(*) AS n,
           LISTAGG(column_name, ', ') WITHIN GROUP (ORDER BY position) AS colunas
      FROM fk_col
     GROUP BY owner, table_name, constraint_name, r_owner, r_constraint_name
)
SELECT f.table_name      AS tabela,
       f.constraint_name AS fk,
       f.colunas,
       p.table_name      AS tabela_pai,
       t.num_rows        AS linhas_filha,
       'CREATE INDEX ix_' || LOWER(SUBSTR(f.table_name, 1, 20)) || '_' ||
       LOWER(SUBSTR(REPLACE(f.colunas, ', ', '_'), 1, 15)) ||
       ' ON ' || LOWER(f.table_name) || ' (' || LOWER(f.colunas) || ');' AS sugestao
  FROM fk f
  JOIN all_constraints p
    ON p.owner           = f.r_owner
   AND p.constraint_name = f.r_constraint_name
  LEFT JOIN all_tables t
    ON t.owner      = f.owner
   AND t.table_name = f.table_name
 WHERE NOT EXISTS (
        SELECT 1
          FROM all_indexes i
         WHERE i.table_owner = f.owner
           AND i.table_name  = f.table_name
           AND i.status     <> 'UNUSABLE'
           AND f.n = (SELECT COUNT(*)
                        FROM all_ind_columns ic
                        JOIN fk_col fc
                          ON fc.owner           = f.owner
                         AND fc.constraint_name = f.constraint_name
                         AND fc.column_name     = ic.column_name
                       WHERE ic.index_owner     = i.owner
                         AND ic.index_name      = i.index_name
                         AND ic.column_position <= f.n))
 ORDER BY t.num_rows DESC NULLS LAST, f.table_name, f.constraint_name;

-- A sugestão é ponto de partida: confira o nome (limite de 128 caracteres no 12.2+,
-- 30 antes), a convenção do projeto e se um índice composto existente pode ser
-- reordenado em vez de criar outro.
