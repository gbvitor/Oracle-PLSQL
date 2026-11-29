-- =============================================================================
-- Kit    : Sessões e bloqueios — quem está conectado, quem espera por quem,
--          qual objeto e qual linha, transações abertas há muito tempo
-- Seção  : kit/sql
-- Versão : 19c
-- Requer : V$SESSION, V$LOCKED_OBJECT, V$TRANSACTION, V$SQLAREA (SELECT_CATALOG_ROLE
--          ou SELECT ANY DICTIONARY); em RAC, troque V$ por GV$ e inclua INST_ID
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura. Parâmetro: :usuario filtra sessões de um usuário (vazio = todos).
-- O script GERA o comando para encerrar a sessão bloqueadora, mas não o executa:
-- antes de matar, descubra o que a sessão está fazendo e quem é o dono (uma
-- transação longa de fechamento pode levar o mesmo tempo para desfazer).
-- =============================================================================

SET LINESIZE 240
SET PAGESIZE 200
COLUMN arvore      FORMAT A30
COLUMN username    FORMAT A14
COLUMN machine     FORMAT A20 TRUNCATED
COLUMN program     FORMAT A22 TRUNCATED
COLUMN module      FORMAT A20 TRUNCATED
COLUMN event       FORMAT A32 TRUNCATED
COLUMN objeto      FORMAT A36
COLUMN encerrar    FORMAT A55
COLUMN sql_text    FORMAT A60 TRUNCATED

VARIABLE usuario VARCHAR2(128)
EXEC :usuario := NULL

-- 1. Sessões de usuário ativas ou com transação aberta.
-- LAST_CALL_ET: segundos desde a última chamada (em INACTIVE, há quanto tempo está
-- ociosa; uma sessão INACTIVE com transação aberta segura travas sem fazer nada).
SELECT s.sid, s.serial#, s.username, s.status, s.machine, s.program, s.module,
       s.sql_id, s.event, s.last_call_et,
       CASE WHEN t.addr IS NOT NULL THEN 'S' ELSE 'N' END AS transacao_aberta
  FROM v$session s
  LEFT JOIN v$transaction t ON t.addr = s.taddr
 WHERE s.type = 'USER'
   AND (:usuario IS NULL OR s.username = UPPER(:usuario))
   AND (s.status = 'ACTIVE' OR t.addr IS NOT NULL)
   AND s.sid <> SYS_CONTEXT('USERENV', 'SID')
 ORDER BY s.status, s.last_call_et DESC;

-- 2. Árvore de bloqueio: do topo (quem não espera ninguém) para os que esperam.
-- Esperado: vazio quando não há bloqueio.
WITH s AS (
    SELECT sid, serial#, username, status, event, blocking_session, seconds_in_wait,
           sql_id, prev_sql_id, last_call_et
      FROM v$session
)
SELECT LPAD(' ', 2 * (LEVEL - 1)) || s.sid AS arvore,
       s.serial#, s.username, s.status, s.event, s.seconds_in_wait,
       NVL(s.sql_id, s.prev_sql_id) AS sql_id
  FROM s
 START WITH s.blocking_session IS NULL
        AND s.sid IN (SELECT blocking_session FROM v$session WHERE blocking_session IS NOT NULL)
CONNECT BY NOCYCLE PRIOR s.sid = s.blocking_session
 ORDER SIBLINGS BY s.sid;

-- 3. Sessões no topo da cadeia, com o comando para encerrar (não executado aqui).
-- Esperado: vazio quando não há bloqueio.
SELECT b.sid, b.serial#, b.username, b.status, b.machine, b.program, b.last_call_et,
       (SELECT COUNT(*) FROM v$session w WHERE w.final_blocking_session = b.sid) AS esperando,
       'ALTER SYSTEM KILL SESSION ''' || b.sid || ',' || b.serial# || ''' IMMEDIATE;' AS encerrar
  FROM v$session b
 WHERE b.sid IN (SELECT final_blocking_session FROM v$session WHERE final_blocking_session IS NOT NULL)
 ORDER BY esperando DESC;

-- 4. Quem espera: em que objeto e em qual linha (ROWID montado a partir de ROW_WAIT_*).
-- Com o ROWID dá para ver a linha disputada: SELECT * FROM tabela WHERE ROWID = '...'.
SELECT w.sid, w.username, w.blocking_session, w.event,
       o.owner || '.' || o.object_name AS objeto,
       CASE WHEN w.row_wait_obj# > 0 AND o.data_object_id IS NOT NULL THEN
           DBMS_ROWID.ROWID_CREATE(1, o.data_object_id, w.row_wait_file#,
                                   w.row_wait_block#, w.row_wait_row#)
       END AS rowid_disputado
  FROM v$session w
  LEFT JOIN dba_objects o ON o.object_id = w.row_wait_obj#
 WHERE w.blocking_session IS NOT NULL
 ORDER BY w.seconds_in_wait DESC;

-- 5. Objetos travados por DML (trava TM) e por quem.
SELECT lo.session_id AS sid, s.username, o.owner || '.' || o.object_name AS objeto,
       o.object_type,
       DECODE(lo.locked_mode, 2, 'RS (row share)', 3, 'RX (row exclusive)', 4, 'S (share)',
              5, 'SRX', 6, 'X (exclusive)', lo.locked_mode) AS modo
  FROM v$locked_object lo
  JOIN dba_objects o ON o.object_id = lo.object_id
  JOIN v$session s   ON s.sid = lo.session_id
 WHERE (:usuario IS NULL OR s.username = UPPER(:usuario))
 ORDER BY objeto, sid;

-- 6. Transações abertas, da mais antiga para a mais nova, com o volume de undo.
-- Transação aberta há horas costuma ser tela de aplicação sem COMMIT ou script
-- interrompido no meio.
SELECT s.sid, s.serial#, s.username, s.status, s.machine, s.program,
       t.start_time, t.used_ublk AS blocos_undo, t.used_urec AS registros_undo,
       q.sql_text
  FROM v$transaction t
  JOIN v$session s ON s.taddr = t.addr
  LEFT JOIN v$sqlarea q ON q.sql_id = NVL(s.sql_id, s.prev_sql_id)
 WHERE (:usuario IS NULL OR s.username = UPPER(:usuario))
 ORDER BY t.start_date;
