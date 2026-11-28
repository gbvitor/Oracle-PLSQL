-- =============================================================================
-- Kit    : Espaço — maiores segmentos, espaço por tabela somando índices e LOBs,
--          e uso das tablespaces
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : DBA_SEGMENTS, DBA_INDEXES, DBA_LOBS, DBA_TABLESPACE_USAGE_METRICS
--          (SELECT ANY DICTIONARY ou SELECT_CATALOG_ROLE)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :dono  schema (padrão: usuário conectado)
--   :top   quantas linhas (padrão: 20)
-- Tamanho de segmento é espaço ALOCADO, não ocupado: depois de um DELETE grande o
-- segmento continua do mesmo tamanho até um SHRINK/MOVE. Tabela recém-criada com
-- deferred segment creation (padrão) não tem segmento até a primeira linha.
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 200
COLUMN segment_name    FORMAT A32
COLUMN partition_name  FORMAT A20
COLUMN segment_type    FORMAT A18
COLUMN tabela          FORMAT A32
COLUMN tablespace_name FORMAT A20

VARIABLE dono VARCHAR2(128)
VARIABLE top  NUMBER
EXEC :dono := USER
EXEC :top := 20

-- 1. Maiores segmentos do schema.
SELECT *
  FROM (SELECT segment_name, partition_name, segment_type, tablespace_name,
               ROUND(bytes / 1024 / 1024, 2) AS mb, extents
          FROM dba_segments
         WHERE owner = NVL(UPPER(:dono), USER)
         ORDER BY bytes DESC)
 WHERE ROWNUM <= NVL(:top, 20);

-- 2. Espaço por tabela, somando os índices e os segmentos LOB dela.
WITH seg AS (
    SELECT s.owner, s.segment_name, s.segment_type, s.bytes
      FROM dba_segments s
     WHERE s.owner = NVL(UPPER(:dono), USER)
),
por_tabela AS (
    SELECT s.segment_name AS tabela, 'TABELA' AS parte, s.bytes
      FROM seg s
     WHERE s.segment_type LIKE 'TABLE%'
    UNION ALL
    SELECT i.table_name, 'INDICE', s.bytes
      FROM seg s
      JOIN dba_indexes i ON i.owner = s.owner AND i.index_name = s.segment_name
     WHERE s.segment_type LIKE 'INDEX%'
    UNION ALL
    SELECT l.table_name, 'LOB', s.bytes
      FROM seg s
      JOIN dba_lobs l ON l.owner = s.owner AND l.segment_name = s.segment_name
     WHERE s.segment_type LIKE 'LOB%'
)
SELECT *
  FROM (SELECT tabela,
               ROUND(SUM(CASE WHEN parte = 'TABELA' THEN bytes END) / 1048576, 2) AS mb_tabela,
               ROUND(SUM(CASE WHEN parte = 'INDICE' THEN bytes END) / 1048576, 2) AS mb_indices,
               ROUND(SUM(CASE WHEN parte = 'LOB'    THEN bytes END) / 1048576, 2) AS mb_lobs,
               ROUND(SUM(bytes) / 1048576, 2) AS mb_total
          FROM por_tabela
         GROUP BY tabela
         ORDER BY SUM(bytes) DESC)
 WHERE ROWNUM <= NVL(:top, 20);

-- 3. Uso das tablespaces (percentual sobre o máximo, já contando autoextend).
-- USED_SPACE e TABLESPACE_SIZE vêm em blocos.
SELECT m.tablespace_name,
       ROUND(m.used_space * t.block_size / 1048576)      AS usado_mb,
       ROUND(m.tablespace_size * t.block_size / 1048576) AS maximo_mb,
       ROUND(m.used_percent, 1)                          AS pct_usado
  FROM dba_tablespace_usage_metrics m
  JOIN dba_tablespaces t ON t.tablespace_name = m.tablespace_name
 ORDER BY m.used_percent DESC;

-- 4. Cota do schema em cada tablespace (MAX_BYTES = -1 significa ilimitada).
SELECT tablespace_name, ROUND(bytes / 1048576, 2) AS usado_mb,
       CASE max_bytes WHEN -1 THEN 'ilimitada' ELSE TO_CHAR(ROUND(max_bytes / 1048576)) || ' MB' END AS cota
  FROM dba_ts_quotas
 WHERE username = NVL(UPPER(:dono), USER)
 ORDER BY tablespace_name;
