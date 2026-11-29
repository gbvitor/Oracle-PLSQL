-- =============================================================================
-- Tópico : Database links — criar, usar, transação distribuída, erros
-- Seção  : 17-conectividade
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente) e o privilégio CREATE DATABASE LINK
--          (como SYSTEM: GRANT CREATE DATABASE LINK TO estudo;).
--          O link aponta para o PRÓPRIO PDB (loopback), via listener na porta
--          1521 do servidor; troque o host/porta se o seu listener for outro.
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
COLUMN db_link  FORMAT A20
COLUMN username FORMAT A12
COLUMN host     FORMAT A32
COLUMN usuario_remoto FORMAT A16
COLUMN transacao FORMAT A20

-- 1. Um link "conectado" (sem CONNECT TO): entra no remoto como o mesmo
--    usuário, com a mesma senha, de quem usa o link. Montado com o nome do
--    serviço atual, o script roda igual em FREEPDB1 e XEPDB1.
--    A forma "fixa" guarda usuário e senha no dicionário:
--      CREATE DATABASE LINK lnk_erp CONNECT TO leitor IDENTIFIED BY "..." USING 'ALIAS_TNS';
--    Num link real, o USING traz um alias TNS ou um Easy Connect do OUTRO banco.
DECLARE
    v_destino VARCHAR2(200) := 'localhost:1521/' || SYS_CONTEXT('USERENV', 'SERVICE_NAME');
BEGIN
    EXECUTE IMMEDIATE 'CREATE DATABASE LINK tmp_lnk_conectado USING ''' || v_destino || '''';
    DBMS_OUTPUT.PUT_LINE('tmp_lnk_conectado -> ' || v_destino);
END;
/

-- 2. O que o dicionário mostra (a senha do link fixo nunca aparece aqui).
-- Esperado: TMP_LNK_CONECTADO, USERNAME nulo, HOST = localhost:1521/<serviço>
SELECT db_link, username, host, created
  FROM user_db_links
 ORDER BY db_link;

-- 3. Usar: nome@link em qualquer lugar onde caberia uma tabela.
-- Esperado: 12 | o mesmo usuário desta sessão
SELECT COUNT(*) AS clientes_remotos FROM clientes@tmp_lnk_conectado;
SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS usuario_remoto FROM dual@tmp_lnk_conectado;

-- 4. Surpresa: uma consulta remota já abre transação local.
--    Por isso é preciso COMMIT ou ROLLBACK antes de fechar o link.
-- Esperado: TRANSACAO não nula (ex.: 5.15.883)
SELECT DBMS_TRANSACTION.LOCAL_TRANSACTION_ID AS transacao FROM dual;

-- Fechar com a transação aberta falha.
-- Esperado: ORA-02080 (database link is in use)
ALTER SESSION CLOSE DATABASE LINK tmp_lnk_conectado;

ROLLBACK;
-- Esperado: sessão alterada (agora sem transação)
ALTER SESSION CLOSE DATABASE LINK tmp_lnk_conectado;

-- 5. Transação distribuída: a alteração remota faz parte da MESMA transação
--    local; COMMIT usa two-phase commit, ROLLBACK desfaz os dois lados.
UPDATE clientes@tmp_lnk_conectado
   SET limite_credito = limite_credito
 WHERE id_cliente = 1;
-- Esperado: 1 linha atualizada; depois ROLLBACK
ROLLBACK;

-- 6. Erros típicos.
-- Objeto inexistente do outro lado: o erro remoto vem acompanhado de ORA-02063.
-- Esperado: ORA-00942 seguido de ORA-02063 (precedendo linha a partir de TMP_LNK_CONECTADO)
SELECT COUNT(*) FROM tabela_que_nao_existe@tmp_lnk_conectado;

-- Link que não existe (ou nome errado).
-- Esperado: ORA-02019 (descrição de conexão para o banco de dados remoto não localizada)
SELECT COUNT(*) FROM clientes@tmp_lnk_que_nao_existe;

ROLLBACK;

-- 7. Quais links desta sessão estão abertos agora.
-- Esperado: TMP_LNK_CONECTADO com LOGGED_ON = YES e IN_TRANSACTION = YES
--           (a consulta acima abriu transação de novo)
SELECT 'clientes' AS teste, COUNT(*) AS linhas FROM clientes@tmp_lnk_conectado;
SELECT db_link, logged_on, open_cursors, in_transaction, update_sent
  FROM v$dblink;

-- Limpeza
ROLLBACK;
ALTER SESSION CLOSE DATABASE LINK tmp_lnk_conectado;
DROP DATABASE LINK tmp_lnk_conectado;
