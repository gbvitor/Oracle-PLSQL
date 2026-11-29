-- =============================================================================
-- Kit    : Evidência de índices de apoio a chaves estrangeiras
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_CONSTRAINTS, ALL_CONS_COLUMNS, ALL_INDEXES, ALL_IND_COLUMNS,
--          ALL_TABLES, ALL_IND_PARTITIONS, ALL_IND_SUBPARTITIONS
-- Teste  : automatico
-- Erros esperados: nenhum
-- Validado: revisão pendente de execução integrada.
-- Somente leitura. :dono = usuário conectado; nome exato do dicionário.
-- :somente_alertas = S omite apenas FKs com candidato convencional confirmado.
-- ALL_ limita a visibilidade. Ausência de candidato visível não prova ausência
-- de índice. Não gera DDL. Não comprova plano de execução nem comportamento
-- de locks; avalie a carga e a necessidade de indexar antes de qualquer mudança.
-- =============================================================================
SET LINESIZE 260
SET PAGESIZE 100
COLUMN tabela FORMAT A30
COLUMN fk FORMAT A32
COLUMN tabela_pai FORMAT A30
COLUMN diagnostico FORMAT A38

VARIABLE dono VARCHAR2(128)
VARIABLE somente_alertas VARCHAR2(1)
EXEC :dono := USER
EXEC :somente_alertas := 'S'

-- CONSULTA_FK_INICIO
WITH fk_col AS (
    SELECT c.owner, c.table_name, c.constraint_name, c.r_owner,
           c.r_constraint_name, c.status, cc.column_name, cc.position
      FROM all_constraints c
      LEFT JOIN all_cons_columns cc
        ON cc.owner = c.owner AND cc.constraint_name = c.constraint_name
       AND cc.table_name = c.table_name
     WHERE c.constraint_type = 'R'
       AND c.owner = NVL(:dono, USER)
       AND c.table_name NOT LIKE 'BIN$%'
),
fk AS (
    SELECT owner, table_name, constraint_name, r_owner, r_constraint_name, status,
           COUNT(column_name) AS n
      FROM fk_col
     GROUP BY owner, table_name, constraint_name, r_owner, r_constraint_name, status
),
candidatos AS (
    SELECT f.owner, f.constraint_name, i.owner AS index_owner, i.index_name,
           i.index_type, i.status, i.partitioned, i.visibility,
           CASE WHEN EXISTS (
                    SELECT 1 FROM all_ind_partitions ip
                     WHERE ip.index_owner = i.owner AND ip.index_name = i.index_name
                       AND ip.status = 'UNUSABLE'
                ) OR EXISTS (
                    SELECT 1 FROM all_ind_subpartitions isp
                     WHERE isp.index_owner = i.owner AND isp.index_name = i.index_name
                       AND isp.status = 'UNUSABLE'
                ) THEN 1 ELSE 0 END AS parte_inutilizavel
      FROM fk f
      JOIN all_indexes i ON i.table_owner = f.owner AND i.table_name = f.table_name
     WHERE f.n > 0
       AND f.n = (
            SELECT COUNT(DISTINCT fc.column_name)
              FROM all_ind_columns ic
              JOIN fk_col fc ON fc.owner = f.owner
                            AND fc.constraint_name = f.constraint_name
                            AND fc.column_name = ic.column_name
             WHERE ic.index_owner = i.owner AND ic.index_name = i.index_name
               AND ic.column_position <= f.n
        )
),
resumo AS (
    SELECT owner, constraint_name,
           COUNT(*) AS candidatos,
           SUM(CASE WHEN index_type = 'NORMAL' AND status = 'VALID'
                     AND partitioned = 'NO' AND visibility = 'VISIBLE'
                    THEN 1 ELSE 0 END) AS convencionais,
           SUM(CASE WHEN status = 'UNUSABLE' OR parte_inutilizavel = 1
                    THEN 1 ELSE 0 END) AS inutilizaveis,
           SUM(CASE WHEN partitioned = 'YES' THEN 1 ELSE 0 END) AS particionados,
           SUM(CASE WHEN visibility = 'INVISIBLE' THEN 1 ELSE 0 END) AS invisiveis
      FROM candidatos
     GROUP BY owner, constraint_name
),
resultado AS (
    SELECT f.owner, f.table_name AS tabela, f.constraint_name AS fk,
           f.status AS status_fk, f.n AS colunas_fk,
           f.r_owner AS dono_pai, f.r_constraint_name AS chave_pai,
           p.table_name AS tabela_pai, t.num_rows AS linhas_estimadas,
           NVL(r.candidatos, 0) AS candidatos_visiveis,
           NVL(r.convencionais, 0) AS convencionais,
           NVL(r.inutilizaveis, 0) AS inutilizaveis,
           NVL(r.particionados, 0) AS particionados,
           NVL(r.invisiveis, 0) AS invisiveis,
           CASE
             WHEN f.n = 0 THEN 'COLUNAS_NAO_MEDIDAS'
             WHEN f.status <> 'ENABLED' THEN 'FK_DESABILITADA_REVISAR'
             WHEN NVL(r.convencionais, 0) > 0 THEN 'CANDIDATO_CONVENCIONAL'
             WHEN NVL(r.candidatos, 0) = 0 THEN 'SEM_CANDIDATO_VISIVEL'
             ELSE 'CANDIDATOS_EXIGEM_REVISAO'
           END AS diagnostico
      FROM fk f
      LEFT JOIN resumo r ON r.owner = f.owner AND r.constraint_name = f.constraint_name
      LEFT JOIN all_constraints p ON p.owner = f.r_owner
                                 AND p.constraint_name = f.r_constraint_name
      LEFT JOIN all_tables t ON t.owner = f.owner AND t.table_name = f.table_name
)
SELECT resultado.*
  FROM resultado
 WHERE NVL(UPPER(:somente_alertas), 'S') <> 'S'
    OR diagnostico <> 'CANDIDATO_CONVENCIONAL'
 ORDER BY linhas_estimadas DESC NULLS LAST, tabela, fk;
-- CONSULTA_FK_FIM

-- Índice convencional: B-tree NORMAL, visível, não particionado, VALID e
-- todas as colunas da FK nas primeiras N posições, em qualquer ordem.
-- Índices particionados, invisíveis, de função, bitmap e demais tipos são
-- candidatos para revisão, não classificados como inexistentes ou inúteis.
-- Partições/subpartições UNUSABLE visíveis são contabilizadas por índice;
-- zero não prova que todas estão acessíveis ou utilizáveis.
-- Pai invisível permanece no relatório com tabela_pai nula.
-- Linhas estimadas são estatísticas, não contagem atual.
