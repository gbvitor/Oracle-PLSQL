-- =============================================================================
-- MODELO de roteiro de implantação (SQL*Plus / SQLcl)
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Teste  : manual — modelo para copiar e adaptar; não roda sozinho
-- Validado: não executado como um todo — as partes vêm de
--           09-implantacao-e-rollback.sql e 08-portao-de-qualidade.sql, testados
--
-- Uso:  sql usuario@servico @implantar.sql IMPL-2026-11-28
-- Estrutura suposta do pacote:
--   antes/     verificacoes.sql, foto.sql      (só leitura + backup)
--   mudancas/  01-....sql, 02-....sql          (o que muda, em ordem)
--   depois/    verificacoes.sql                (inválidos, testes de fumaça)
--   rollback/  rollback.sql                    (preparado ANTES, testado em homologação)
-- =============================================================================

SET DEFINE ON
SET VERIFY OFF
SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET TIMING ON

DEFINE impl = &1

-- Log da implantação: tudo o que aparecer na tela fica no arquivo.
SPOOL implantacao_&impl..log

PROMPT == Implantação &impl
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')    AS banco,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS usuario,
       TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SS TZH:TZM') AS inicio
  FROM dual;

-- Pare aqui se este não for o banco certo. (Em automação, compare com um valor esperado.)
PAUSE Confira banco e usuário acima. ENTER para continuar, Ctrl+C para abortar.

-- Erro em qualquer passo daqui em diante: sai, desfaz o pendente, código de falha.
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR  EXIT FAILURE ROLLBACK

PROMPT == 1. Verificações prévias (inválidos, dependentes, sessões, travas)
@@antes/verificacoes.sql

PROMPT == 2. Foto do código e cópia dos dados que serão alterados
@@antes/foto.sql

-- DDL espera até 30 s por trava em vez de falhar na hora (ORA-00054).
ALTER SESSION SET DDL_LOCK_TIMEOUT = 30;

PROMPT == 3. Mudanças
@@mudancas/01-tabelas.sql
@@mudancas/02-codigo.sql
@@mudancas/03-dados.sql

PROMPT == 4. Verificações posteriores
@@depois/verificacoes.sql

-- Registro da versão instalada (tabela do projeto).
INSERT INTO app_versoes (implantacao, momento, usuario)
VALUES ('&impl', SYSTIMESTAMP, SYS_CONTEXT('USERENV', 'SESSION_USER'));
COMMIT;

PROMPT == Implantação &impl concluída
SPOOL OFF
EXIT SUCCESS
