-- =============================================================================
-- Tópico : Diagnóstico de conexão — o lado do servidor
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); leitura do dicionário e das V$
--          (SELECT ANY DICTIONARY). DBA_USERS exige o mesmo privilégio.
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN name            FORMAT A28
COLUMN value           FORMAT A70
COLUMN username        FORMAT A20
COLUMN account_status  FORMAT A20
COLUMN profile         FORMAT A16
COLUMN machine         FORMAT A24
COLUMN program         FORMAT A30

-- 1. O serviço que o cliente pede existe e está ativo? (ORA-12514)
-- Esperado: o serviço do PDB na lista
SELECT name AS servico_ativo FROM v$active_services ORDER BY name;

-- 2. A conta do usuário que não entra: bloqueada, expirada, em carência? (ORA-28000, ORA-28001)
-- Esperado: OPEN para o usuário de estudo
SELECT username, account_status, lock_date, expiry_date, profile
  FROM dba_users
 WHERE username = SYS_CONTEXT('USERENV', 'SESSION_USER');

-- 3. Limites de processos e sessões (ORA-12519/12520 no listener, ORA-00020, ORA-00018).
--    MAX_UTILIZATION mostra o pico desde a abertura da instância.
-- Esperado: current_utilization < limit_value
SELECT resource_name, current_utilization, max_utilization, limit_value
  FROM v$resource_limit
 WHERE resource_name IN ('processes', 'sessions');

-- 4. Quem está ocupando as sessões: máquina e programa.
-- Esperado: ao menos esta sessão
SELECT machine, program, COUNT(*) AS sessoes
  FROM v$session
 WHERE username IS NOT NULL
 GROUP BY machine, program
 ORDER BY sessoes DESC
 FETCH FIRST 15 ROWS ONLY;

-- 5. Onde estão o alert log e os traces (ORA-03113/03135: o processo servidor
--    morreu? o alert log diz; o log do listener fica em diag/tnslsnr).
-- Esperado: caminhos de Diag Alert e Diag Trace
SELECT name, value
  FROM v$diag_info
 WHERE name IN ('ADR Base', 'Diag Alert', 'Diag Trace', 'Default Trace File');

-- 6. Parâmetros de rede e de sessão relevantes para conexão.
-- Esperado: processes, sessions, local_listener (pode ser nulo), remote_login_passwordfile
SELECT name, value
  FROM v$parameter
 WHERE name IN ('processes', 'sessions', 'local_listener', 'remote_listener',
                'service_names', 'remote_login_passwordfile', 'sec_max_failed_login_attempts')
 ORDER BY name;
