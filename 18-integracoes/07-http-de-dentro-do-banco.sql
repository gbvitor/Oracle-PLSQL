-- =============================================================================
-- Tópico : Chamar serviço HTTP de dentro do banco — ACL, UTL_HTTP, timeout,
--          status de resposta, POST com JSON
-- Seção  : 18-integracoes
-- Versão : 19c
-- Requer : Parte 1 [DBA]; Parte 2 como o usuário de estudo; um serviço HTTP
--          acessível pelo SERVIDOR do banco (não pela sua máquina).
-- Teste  : manual — precisa de servidor HTTP alcançável pelo banco e de ACL concedida por DBA
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28), com um servidor de eco
--           em Python no host do Docker (172.17.0.1:8099)
--
-- Troque HOST e PORTA pelos do seu serviço. No laboratório com Docker, o host
-- visto de dentro do container costuma ser o gateway da rede bridge:
--     docker network inspect bridge -f '{{(index .IPAM.Config 0).Gateway}}'
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- -----------------------------------------------------------------------------
-- Parte 1 [DBA] — sem ACL, toda chamada falha com ORA-24247.
-- A ACL libera um host (e faixa de portas) para um usuário, por privilégio:
-- 'connect' (abrir conexão) ou 'http' (só UTL_HTTP/HTTPURITYPE). [12c+]
-- -----------------------------------------------------------------------------
-- BEGIN
--     DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
--         host       => '172.17.0.1',
--         lower_port => 8099,
--         upper_port => 8099,
--         ace        => xs$ace_type(privilege_list => xs$name_list('http'),
--                                   principal_name => 'ESTUDO',
--                                   principal_type => xs_acl.ptype_db));
-- END;
-- /
-- Conferir:  SELECT host, lower_port, upper_port, principal, privilege
--              FROM dba_host_aces WHERE principal = 'ESTUDO';
-- Remover:   DBMS_NETWORK_ACL_ADMIN.REMOVE_HOST_ACE com os mesmos argumentos.

-- -----------------------------------------------------------------------------
-- Parte 2 — como o usuário de estudo.
-- -----------------------------------------------------------------------------

-- 2.1 GET simples. UTL_HTTP.REQUEST devolve só os primeiros 2000 bytes do corpo
--     e não mostra o status: serve para teste, não para integração.
-- Esperado: {"ok": true, "caminho": "/ping"}  (sem ACL: ORA-29273 com ORA-24247)
SELECT UTL_HTTP.REQUEST('http://172.17.0.1:8099/ping') AS resposta FROM dual;

-- 2.2 POST com JSON, status, cabeçalhos, timeout e fechamento garantido.
DECLARE
    c_url    CONSTANT VARCHAR2(200) := 'http://172.17.0.1:8099/pedidos';
    v_corpo  VARCHAR2(4000);
    v_req    UTL_HTTP.REQ;
    v_resp   UTL_HTTP.RESP;
    v_linha  VARCHAR2(32767);
    v_saida  VARCHAR2(32767);
BEGIN
    SELECT JSON_OBJECT('pedido' VALUE id_pedido, 'status' VALUE status)
      INTO v_corpo
      FROM pedidos
     WHERE id_pedido = 1001;

    -- Sem timeout, uma chamada a um serviço parado segura a sessão (e as travas
    -- da transação) pelo timeout padrão de 60 s.
    UTL_HTTP.SET_TRANSFER_TIMEOUT(5);

    v_req := UTL_HTTP.BEGIN_REQUEST(c_url, 'POST', 'HTTP/1.1');
    UTL_HTTP.SET_HEADER(v_req, 'Content-Type', 'application/json; charset=utf-8');
    -- Content-Length em BYTES: com acento, LENGTH (caracteres) daria menos.
    UTL_HTTP.SET_HEADER(v_req, 'Content-Length', LENGTHB(CONVERT(v_corpo, 'AL32UTF8')));
    UTL_HTTP.SET_BODY_CHARSET(v_req, 'UTF-8');
    UTL_HTTP.WRITE_TEXT(v_req, v_corpo);

    v_resp := UTL_HTTP.GET_RESPONSE(v_req);
    BEGIN
        LOOP
            UTL_HTTP.READ_LINE(v_resp, v_linha, TRUE);
            v_saida := v_saida || v_linha;
        END LOOP;
    EXCEPTION
        WHEN UTL_HTTP.END_OF_BODY THEN
            NULL;
    END;
    UTL_HTTP.END_RESPONSE(v_resp);

    -- Esperado: status 201 e o pedido 1001 ecoado
    DBMS_OUTPUT.PUT_LINE('status ' || v_resp.status_code || ': ' || v_saida);
EXCEPTION
    WHEN OTHERS THEN
        -- Sem isto, a resposta fica aberta e, depois de algumas falhas, a sessão
        -- esgota as conexões HTTP (ORA-29270: too many open HTTP requests).
        BEGIN UTL_HTTP.END_RESPONSE(v_resp); EXCEPTION WHEN OTHERS THEN NULL; END;
        RAISE;
END;
/

-- 2.3 Status de erro do serviço NÃO é exceção: o código precisa olhar status_code.
DECLARE
    v_req  UTL_HTTP.REQ;
    v_resp UTL_HTTP.RESP;
BEGIN
    -- GET_RESPONSE recebe o REQ como IN OUT: precisa de variável (PLS-00363 se
    -- passar a chamada de BEGIN_REQUEST direto).
    v_req  := UTL_HTTP.BEGIN_REQUEST('http://172.17.0.1:8099/erro');
    v_resp := UTL_HTTP.GET_RESPONSE(v_req);
    -- Esperado: status 503 (sem exceção)
    DBMS_OUTPUT.PUT_LINE('status ' || v_resp.status_code || ' ' || v_resp.reason_phrase);
    UTL_HTTP.END_RESPONSE(v_resp);
END;
/

-- 2.4 Serviço lento: o timeout corta a espera.
-- Esperado: ORA-29276 (transfer timeout) depois de ~2 s, dentro de ORA-29273
BEGIN
    UTL_HTTP.SET_TRANSFER_TIMEOUT(2);
    DBMS_OUTPUT.PUT_LINE(UTL_HTTP.REQUEST('http://172.17.0.1:8099/lento'));
END;
/
