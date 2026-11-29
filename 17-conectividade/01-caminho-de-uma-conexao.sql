-- =============================================================================
-- Tópico : O caminho de uma conexão — a sessão que eu ganhei
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); SELECT_CATALOG_ROLE / SELECT ANY
--          DICTIONARY (concedidos em 00-ambiente/01-criar-usuario.sql)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN item      FORMAT A22
COLUMN valor     FORMAT A60
COLUMN username  FORMAT A12
COLUMN program   FORMAT A32
COLUMN server    FORMAT A10
COLUMN service_name FORMAT A18
COLUMN spid      FORMAT A10
COLUMN client_driver FORMAT A26
COLUMN network_service_banner FORMAT A75

-- 1. Por onde entrei: serviço, container, instância, protocolo.
-- Esperado: SERVICE_NAME = nome do PDB (freepdb1 ou xepdb1), CON_NAME = o PDB,
--           NETWORK_PROTOCOL = tcp (ou vazio se a conexão foi local, sem listener)
SELECT 'SERVICE_NAME'     AS item, SYS_CONTEXT('USERENV', 'SERVICE_NAME')     AS valor FROM dual UNION ALL
SELECT 'CON_NAME',                 SYS_CONTEXT('USERENV', 'CON_NAME')                  FROM dual UNION ALL
SELECT 'INSTANCE_NAME',            SYS_CONTEXT('USERENV', 'INSTANCE_NAME')             FROM dual UNION ALL
SELECT 'SERVER_HOST',              SYS_CONTEXT('USERENV', 'SERVER_HOST')               FROM dual UNION ALL
SELECT 'NETWORK_PROTOCOL',         SYS_CONTEXT('USERENV', 'NETWORK_PROTOCOL')          FROM dual UNION ALL
SELECT 'IP_ADDRESS',               SYS_CONTEXT('USERENV', 'IP_ADDRESS')                FROM dual UNION ALL
SELECT 'AUTHENTICATION_METHOD',    SYS_CONTEXT('USERENV', 'AUTHENTICATION_METHOD')     FROM dual UNION ALL
SELECT 'SID',                      SYS_CONTEXT('USERENV', 'SID')                       FROM dual;

-- 2. A sessão e o processo servidor que o listener criou para ela.
-- SERVER = DEDICATED (um processo só meu), SHARED (shared server) ou POOLED (DRCP).
-- SPID é o PID do processo no sistema operacional do servidor.
-- Esperado: 1 linha, SERVER = DEDICATED
SELECT s.sid, s.serial#, s.username, s.server, s.service_name, s.program, p.spid
  FROM v$session s
  JOIN v$process p ON p.addr = s.paddr
 WHERE s.sid = SYS_CONTEXT('USERENV', 'SID');

-- 3. O que foi negociado na rede: driver do cliente, versão, adaptadores.
-- Uma linha por serviço de rede. Se aparecer "AES256 Encryption service adapter"
-- a sessão está com criptografia nativa (tópico 04).
-- Esperado: CLIENT_DRIVER = SQL*PLUS (ou o driver usado); banners do TCP/IP,
--           Encryption e Crypto-checksumming
SELECT ci.client_driver, ci.client_version, ci.network_service_banner
  FROM v$session_connect_info ci
 WHERE ci.sid = SYS_CONTEXT('USERENV', 'SID');

-- 4. Quantas sessões existem por tipo de servidor e por serviço.
-- Sessões de fundo (USERNAME nulo) ficam de fora.
-- Esperado: ao menos uma linha DEDICATED no serviço do PDB
SELECT server, service_name, COUNT(*) AS sessoes
  FROM v$session
 WHERE username IS NOT NULL
 GROUP BY server, service_name
 ORDER BY sessoes DESC;
