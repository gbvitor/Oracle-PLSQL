-- =============================================================================
-- Kit    : Mapa de triggers — o que dispara em cada tabela, em que momento,
--          em que ordem, ligado ou não
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_TRIGGERS, ALL_TRIGGER_ORDERING, ALL_TRIGGER_COLS, ALL_OBJECTS
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetros:
--   :dono    schema dos triggers (padrão: usuário conectado)
--   :tabela  filtra uma tabela (vazio = todas)
-- Pergunta típica: "o UPDATE nesta tabela faz mais coisa do que parece?".
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 200
COLUMN table_name       FORMAT A30
COLUMN trigger_name     FORMAT A32
COLUMN momento          FORMAT A26
COLUMN triggering_event FORMAT A28
COLUMN when_clause      FORMAT A40 TRUNCATED
COLUMN depois_de        FORMAT A32

VARIABLE dono   VARCHAR2(128)
VARIABLE tabela VARCHAR2(128)
EXEC :dono := USER
EXEC :tabela := NULL

-- 1. Quantos triggers por tabela e quantos estão desligados.
-- Esperado: tabela com muitos triggers de linha é candidata a lentidão em carga
-- em lote e a efeitos colaterais difíceis de rastrear.
SELECT t.table_name,
       COUNT(*)                                              AS triggers,
       SUM(CASE WHEN t.status = 'DISABLED' THEN 1 ELSE 0 END) AS desligados,
       SUM(CASE WHEN t.trigger_type LIKE '%EACH ROW%' THEN 1 ELSE 0 END) AS de_linha,
       SUM(CASE WHEN t.trigger_type = 'COMPOUND' THEN 1 ELSE 0 END)      AS compound
  FROM all_triggers t
 WHERE t.owner = NVL(UPPER(:dono), USER)
   AND (:tabela IS NULL OR t.table_name = UPPER(:tabela))
 GROUP BY t.table_name
 ORDER BY triggers DESC, t.table_name;

-- 2. Detalhe: momento, evento, condição WHEN, estado e validade (compilado ou não).
-- "momento" junta TRIGGER_TYPE (BEFORE EACH ROW, AFTER STATEMENT, INSTEAD OF,
-- COMPOUND) com o tipo do objeto-base (TABLE, VIEW, SCHEMA, DATABASE).
SELECT t.table_name,
       t.trigger_name,
       t.trigger_type || ' / ' || t.base_object_type AS momento,
       t.triggering_event,
       t.when_clause,
       t.status,
       o.status AS compilacao
  FROM all_triggers t
  JOIN all_objects o
    ON o.owner       = t.owner
   AND o.object_name = t.trigger_name
   AND o.object_type = 'TRIGGER'
 WHERE t.owner = NVL(UPPER(:dono), USER)
   AND (:tabela IS NULL OR t.table_name = UPPER(:tabela))
 ORDER BY t.table_name, t.triggering_event, t.trigger_type, t.trigger_name;

-- 3. Ordem declarada (FOLLOWS / PRECEDES). Sem ordem declarada, triggers do mesmo
-- tipo na mesma tabela disparam em ordem não garantida.
SELECT o.trigger_name,
       o.ordering_type,
       o.referenced_trigger_name AS depois_de
  FROM all_trigger_ordering o
 WHERE o.trigger_owner = NVL(UPPER(:dono), USER)
 ORDER BY o.trigger_name;

-- 4. Triggers de UPDATE OF coluna: só disparam quando a coluna está no SET.
SELECT c.table_name, c.trigger_name, c.column_name, c.column_list
  FROM all_trigger_cols c
 WHERE c.trigger_owner = NVL(UPPER(:dono), USER)
   AND (:tabela IS NULL OR c.table_name = UPPER(:tabela))
 ORDER BY c.table_name, c.trigger_name, c.column_name;

-- 5. Triggers de sistema e de schema (LOGON, DDL, SERVERERROR): não aparecem
-- quando se procura pela tabela, mas agem em todas as sessões ou em toda DDL.
SELECT t.owner, t.trigger_name, t.trigger_type, t.triggering_event, t.base_object_type, t.status
  FROM all_triggers t
 WHERE t.base_object_type IN ('SCHEMA', 'DATABASE')
   AND (t.owner = NVL(UPPER(:dono), USER) OR t.base_object_type = 'DATABASE')
   AND t.owner NOT IN ('SYS', 'SYSTEM', 'XDB', 'MDSYS', 'LBACSYS', 'GSMADMIN_INTERNAL')
 ORDER BY t.owner, t.trigger_name;

-- Para ler o corpo de um trigger: ALL_SOURCE (TYPE = 'TRIGGER') ou
--   SELECT DBMS_METADATA.GET_DDL('TRIGGER', 'NOME', 'DONO') FROM dual;
