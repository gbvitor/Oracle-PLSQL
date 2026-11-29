-- =============================================================================
-- Tópico : Connection pools — o que o banco mostra sobre pools e DRCP
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); leitura do dicionário e das V$
--          (SELECT ANY DICTIONARY). Iniciar/parar o DRCP exige SYSDBA no
--          CDB$ROOT e não é feito aqui (ver o .md).
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN machine       FORMAT A24
COLUMN program       FORMAT A30
COLUMN username      FORMAT A14
COLUMN connection_pool FORMAT A30
COLUMN status        FORMAT A10

-- 1. Retrato de um pool visto do banco: sessões por máquina e programa,
--    separadas em ativas e ociosas, com a ociosidade mais longa.
--    Pool saudável: número estável de sessões, a maioria INACTIVE por pouco
--    tempo. Sinal de vazamento: o número só cresce, com ociosas de horas.
-- Esperado: ao menos a linha desta sessão (ACTIVE)
SELECT username, machine, program, status,
       COUNT(*)           AS sessoes,
       MAX(last_call_et)  AS max_segundos_no_estado
  FROM v$session
 WHERE username IS NOT NULL
 GROUP BY username, machine, program, status
 ORDER BY username, machine, program, status;

-- 2. Sessão ociosa COM transação aberta: o caso que trava os outros.
--    Uma conexão devolvida (ou esquecida) sem COMMIT/ROLLBACK segura locks.
-- Esperado: nenhuma linha neste laboratório
SELECT s.sid, s.serial#, s.username, s.machine, s.program,
       s.last_call_et AS segundos_ociosa, t.start_time AS inicio_transacao
  FROM v$session s
  JOIN v$transaction t ON t.addr = s.taddr
 WHERE s.status = 'INACTIVE'
   AND s.last_call_et > 60
 ORDER BY s.last_call_et DESC;

-- 3. Quanto falta para o limite de processos e sessões do banco.
--    Pools mal dimensionados batem aqui primeiro (ORA-12519, ORA-00020, ORA-00018).
-- Esperado: processes e sessions com current_utilization bem abaixo de limit_value
SELECT resource_name, current_utilization, max_utilization, limit_value
  FROM v$resource_limit
 WHERE resource_name IN ('processes', 'sessions');

-- 4. DRCP: configuração e estado do pool do servidor.
-- Esperado: SYS_DEFAULT_CONNECTION_POOL com STATUS INACTIVE (padrão: parado)
--           ou ACTIVE, se alguém o iniciou
SELECT connection_pool, status, minsize, maxsize, inactivity_timeout, max_think_time
  FROM dba_cpool_info;

-- 5. DRCP: uso por classe de conexão (vazio enquanto ninguém usar o pool).
--    Classe padrão quando a aplicação não define uma: <USUARIO>.SHARED.
SELECT cclass_name, num_requests, num_hits, num_misses, num_waits
  FROM v$cpool_cc_stats
 ORDER BY num_requests DESC;
