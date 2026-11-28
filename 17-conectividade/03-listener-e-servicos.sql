-- =============================================================================
-- Tópico : Listener e serviços — o que o banco registra e como criar um
--          serviço por aplicação
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : conexão como SYSTEM (ou DBA) NO PDB
--          (sqlplus system@//localhost:1521/FREEPDB1). DBMS_SERVICE em
--          instância única; em RAC/Oracle Restart use srvctl.
-- Teste  : dba — cria e remove um serviço no PDB
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN name         FORMAT A30
COLUMN network_name FORMAT A30
COLUMN pdb          FORMAT A12

-- 1. Serviços ativos que este PDB registrou no listener.
-- Esperado: ao menos o serviço com o nome do PDB (freepdb1 ou xepdb1)
SELECT name, network_name, con_id
  FROM v$active_services
 ORDER BY name;

-- 2. Serviços definidos (ativos ou não) no dicionário do PDB.
SELECT name, network_name, pdb
  FROM dba_services
 ORDER BY name;

-- 3. Criar e iniciar um serviço só para relatórios.
--    START_SERVICE registra o serviço no listener na hora (registro dinâmico,
--    feito pelo processo LREG); não é preciso mexer no listener.ora.
BEGIN
    DBMS_SERVICE.CREATE_SERVICE(service_name => 'tmp_lab_relatorios',
                                network_name => 'tmp_lab_relatorios');
    DBMS_SERVICE.START_SERVICE('tmp_lab_relatorios');
END;
/

-- Esperado: tmp_lab_relatorios | tmp_lab_relatorios | 3 (ou o CON_ID do PDB)
SELECT name, network_name, con_id
  FROM v$active_services
 WHERE name = 'tmp_lab_relatorios';

-- A partir daqui, "lsnrctl services" no servidor mostra o serviço novo e
-- este Easy Connect funciona:   usuario@//localhost:1521/tmp_lab_relatorios
-- Quem entrar por ele aparece com V$SESSION.SERVICE_NAME = 'tmp_lab_relatorios'.

-- 4. Sessões por serviço: a pergunta que o serviço dedicado permite responder.
-- Esperado: uma linha por serviço com sessões de usuário
SELECT service_name, COUNT(*) AS sessoes
  FROM v$session
 WHERE username IS NOT NULL
 GROUP BY service_name
 ORDER BY sessoes DESC;

-- 5. Limpeza: parar (sessões existentes continuam) e remover.
BEGIN
    DBMS_SERVICE.STOP_SERVICE('tmp_lab_relatorios');
    DBMS_SERVICE.DELETE_SERVICE('tmp_lab_relatorios');
END;
/

-- Esperado: 0
SELECT COUNT(*) AS restantes FROM dba_services WHERE name = 'tmp_lab_relatorios';
