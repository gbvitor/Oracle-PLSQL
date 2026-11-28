-- =============================================================================
-- Kit    : Inventário de objetos — o que existe no schema, em que estado,
--          e o que mudou recentemente
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_OBJECTS (vê o que o usuário pode acessar); para enxergar tudo de
--          outro schema, SELECT ANY DICTIONARY ou SELECT_CATALOG_ROLE (DBA_OBJECTS)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros (variáveis de ligação):
--   :dono  schema analisado (padrão: o usuário conectado)
--   :dias  janela para "mudou recentemente" (padrão: 7)
-- No DataGrip: pule as linhas VARIABLE/EXEC e rode cada consulta com Ctrl+Enter;
-- a IDE pede o valor de :dono e :dias (vazio = padrão).
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN object_type  FORMAT A24
COLUMN object_name  FORMAT A40
COLUMN status       FORMAT A8

VARIABLE dono VARCHAR2(128)
VARIABLE dias NUMBER
-- Para analisar outro schema: EXEC :dono := 'VENDAS'
EXEC :dono := USER
EXEC :dias := 7

-- 1. Quantos objetos de cada tipo e em que estado.
-- Esperado: uma linha por tipo e status; INVALID merece atenção (02-objetos-invalidos.sql).
SELECT object_type,
       status,
       COUNT(*)                                   AS qtd,
       TO_CHAR(MAX(last_ddl_time), 'YYYY-MM-DD HH24:MI') AS ultima_ddl
  FROM all_objects
 WHERE owner = NVL(UPPER(:dono), USER)
   AND object_name NOT LIKE 'BIN$%'
 GROUP BY object_type, status
 ORDER BY object_type, status;

-- 2. O que mudou nos últimos :dias dias.
-- LAST_DDL_TIME muda com qualquer DDL no objeto, inclusive GRANT, recompilação e
-- ALTER ... COMPILE; TIMESTAMP muda só quando a especificação muda. Diferença entre
-- os dois ajuda a separar "alteraram o código" de "só recompilaram".
-- Esperado: objetos criados ou alterados na janela, do mais recente para o mais antigo.
SELECT object_type,
       object_name,
       status,
       TO_CHAR(created, 'YYYY-MM-DD HH24:MI')       AS criado,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI') AS ultima_ddl,
       timestamp                                    AS especificacao
  FROM all_objects
 WHERE owner = NVL(UPPER(:dono), USER)
   AND object_name NOT LIKE 'BIN$%'
   AND last_ddl_time >= SYSDATE - NVL(:dias, 7)
 ORDER BY last_ddl_time DESC, object_type, object_name;

-- 3. Os 20 objetos alterados por último, qualquer que seja a data.
-- Útil logo depois de uma implantação: confere se o que subiu é o que devia subir.
SELECT object_type,
       object_name,
       status,
       TO_CHAR(last_ddl_time, 'YYYY-MM-DD HH24:MI:SS') AS ultima_ddl
  FROM all_objects
 WHERE owner = NVL(UPPER(:dono), USER)
   AND object_name NOT LIKE 'BIN$%'
 ORDER BY last_ddl_time DESC
 FETCH FIRST 20 ROWS ONLY;

-- 4. Lixeira: tabelas apagadas que ainda podem voltar com FLASHBACK TABLE ... TO BEFORE DROP.
-- Esperado: vazio na maioria dos schemas; DBA_RECYCLEBIN para outro dono.
SELECT original_name, type, droptime, can_undrop
  FROM user_recyclebin
 WHERE NVL(UPPER(:dono), USER) = USER
 ORDER BY droptime DESC;
