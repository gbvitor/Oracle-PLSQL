-- =============================================================================
-- Kit    : Objetos inválidos e o erro de cada um; índices inutilizáveis,
--          constraints e triggers desabilitados
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : ALL_OBJECTS, ALL_ERRORS, ALL_INDEXES, ALL_CONSTRAINTS, ALL_TRIGGERS
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetro: :dono (padrão: usuário conectado).
-- Um objeto INVALID nem sempre está quebrado: depois de alterar uma tabela, o
-- código que depende dela fica INVALID e recompila sozinho na próxima chamada.
-- Está quebrado quando ALL_ERRORS tem linha para ele.
-- =============================================================================

SET LINESIZE 220
SET PAGESIZE 100
COLUMN objeto   FORMAT A45
COLUMN texto    FORMAT A90 WORD_WRAPPED
COLUMN nome     FORMAT A40

VARIABLE dono VARCHAR2(128)
EXEC :dono := USER

-- 1. Objetos inválidos, com a quantidade de erros registrados.
-- Esperado: vazio num schema saudável. qtd_erros = 0 indica invalidação em cascata
-- (recompila na próxima execução); qtd_erros > 0 indica código quebrado.
SELECT o.object_type,
       o.object_name,
       TO_CHAR(o.last_ddl_time, 'YYYY-MM-DD HH24:MI') AS ultima_ddl,
       (SELECT COUNT(*)
          FROM all_errors e
         WHERE e.owner = o.owner
           AND e.name  = o.object_name
           AND e.type  = o.object_type
           AND e.attribute = 'ERROR')                AS qtd_erros
  FROM all_objects o
 WHERE o.owner  = NVL(UPPER(:dono), USER)
   AND o.status = 'INVALID'
 ORDER BY qtd_erros DESC, o.object_type, o.object_name;

-- 2. Os erros de compilação, linha a linha (o mesmo que SHOW ERRORS, para todos).
-- Leia o primeiro erro de cada objeto: os seguintes costumam ser consequência dele.
SELECT e.type || ' ' || e.name AS objeto,
       e.line,
       e.position,
       e.attribute,
       e.text
  FROM all_errors e
 WHERE e.owner = NVL(UPPER(:dono), USER)
 ORDER BY e.type, e.name, e.sequence;

-- 3. Índices inutilizáveis (UNUSABLE): consultas deixam de usá-los e DML pode
-- falhar com ORA-01502. Causa típica: ALTER TABLE ... MOVE sem UPDATE INDEXES,
-- carga direta, manutenção de partição.
SELECT i.table_name, i.index_name, NULL AS particao, i.status
  FROM all_indexes i
 WHERE i.owner = NVL(UPPER(:dono), USER)
   AND i.status = 'UNUSABLE'
UNION ALL
SELECT i.table_name, ip.index_name, ip.partition_name, ip.status
  FROM all_ind_partitions ip
  JOIN all_indexes i
    ON i.owner      = ip.index_owner
   AND i.index_name = ip.index_name
 WHERE ip.index_owner = NVL(UPPER(:dono), USER)
   AND ip.status = 'UNUSABLE'
 ORDER BY 1, 2, 3;

-- 4. Constraints desabilitadas ou não validadas: a regra não está garantida para
-- os dados existentes (NOT VALIDATED) ou nem para os novos (DISABLED).
SELECT c.table_name,
       c.constraint_name AS nome,
       c.constraint_type,
       c.status,
       c.validated,
       c.rely
  FROM all_constraints c
 WHERE c.owner = NVL(UPPER(:dono), USER)
   AND (c.status = 'DISABLED' OR c.validated = 'NOT VALIDATED')
   AND c.table_name NOT LIKE 'BIN$%'
 ORDER BY c.table_name, c.constraint_name;

-- 5. Triggers desabilitados: uma regra de negócio pode estar desligada sem ninguém saber.
SELECT t.table_name, t.trigger_name AS nome, t.triggering_event, t.status
  FROM all_triggers t
 WHERE t.owner = NVL(UPPER(:dono), USER)
   AND t.status = 'DISABLED'
 ORDER BY t.table_name, t.trigger_name;

-- Para recompilar o que estiver inválido (não é somente leitura; rode à parte):
--   EXEC DBMS_UTILITY.COMPILE_SCHEMA(schema => USER, compile_all => FALSE)
-- ou, como DBA, @?/rdbms/admin/utlrp.sql para o banco inteiro.
