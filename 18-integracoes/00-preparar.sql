-- =============================================================================
-- Tópico : Preparação da seção 18 — API de integração usada pelos exemplos
--          em Python, Java, Node.js, C#, PowerShell e Shell
-- Seção  : 18-integracoes
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); CREATE PROCEDURE, CREATE TABLE
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Cria dois objetos com o prefixo int_ (não tmp_, porque os exemplos das outras
-- linguagens dependem deles entre uma execução e outra):
--
--   INT_EVENTOS          tabela de eventos recebidos/gerados, com payload JSON (CLOB)
--   INT_API_PEDIDOS      package que a aplicação chama:
--       valor_pedido(id)                      function: valor líquido do pedido
--       pedidos_do_cliente(id, qtd, cursor)   procedure: OUT NUMBER + OUT SYS_REFCURSOR
--       registrar_evento(tipo, payload, id)   procedure: recebe CLOB, devolve o id gerado
--
-- Erros de negócio saem como ORA-20001 (cliente inexistente) e ORA-20002
-- (payload que não é JSON), para o cliente tratar pelo código.
-- Para remover: 99-limpar.sql.
-- =============================================================================

CREATE TABLE int_eventos (
    id_evento   NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_int_eventos PRIMARY KEY,
    tipo        VARCHAR2(40)  NOT NULL,
    payload     CLOB          NOT NULL,
    criado_em   TIMESTAMP WITH TIME ZONE DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT ck_int_eventos_json CHECK (payload IS JSON)
);

CREATE OR REPLACE PACKAGE int_api_pedidos AS
    e_cliente_inexistente EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_cliente_inexistente, -20001);

    -- Valor líquido de um pedido (soma dos itens com desconto). NULL se não existe.
    FUNCTION valor_pedido (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN NUMBER;

    -- Pedidos de um cliente, do mais recente para o mais antigo.
    -- p_qtd devolve quantos são; p_pedidos fica aberto para o chamador ler e FECHAR.
    PROCEDURE pedidos_do_cliente (
        p_id_cliente IN  clientes.id_cliente%TYPE,
        p_qtd        OUT NUMBER,
        p_pedidos    OUT SYS_REFCURSOR);

    -- Grava um evento. Não faz COMMIT: quem chama controla a transação.
    PROCEDURE registrar_evento (
        p_tipo      IN  int_eventos.tipo%TYPE,
        p_payload   IN  CLOB,
        p_id_evento OUT int_eventos.id_evento%TYPE);
END int_api_pedidos;
/

CREATE OR REPLACE PACKAGE BODY int_api_pedidos AS

    FUNCTION valor_pedido (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2))
          INTO v_total
          FROM itens_pedido
         WHERE id_pedido = p_id_pedido;
        RETURN v_total;
    END valor_pedido;

    PROCEDURE pedidos_do_cliente (
        p_id_cliente IN  clientes.id_cliente%TYPE,
        p_qtd        OUT NUMBER,
        p_pedidos    OUT SYS_REFCURSOR)
    IS
        v_existe PLS_INTEGER;
    BEGIN
        SELECT COUNT(*) INTO v_existe FROM clientes WHERE id_cliente = p_id_cliente;
        IF v_existe = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, 'Cliente ' || p_id_cliente || ' inexistente');
        END IF;

        SELECT COUNT(*) INTO p_qtd FROM pedidos WHERE id_cliente = p_id_cliente;

        OPEN p_pedidos FOR
            SELECT p.id_pedido,
                   p.data_pedido,
                   p.status,
                   valor_pedido(p.id_pedido) AS valor
              FROM pedidos p
             WHERE p.id_cliente = p_id_cliente
             ORDER BY p.data_pedido DESC, p.id_pedido DESC;
    END pedidos_do_cliente;

    PROCEDURE registrar_evento (
        p_tipo      IN  int_eventos.tipo%TYPE,
        p_payload   IN  CLOB,
        p_id_evento OUT int_eventos.id_evento%TYPE)
    IS
        e_check EXCEPTION;
        PRAGMA EXCEPTION_INIT(e_check, -2290);
    BEGIN
        INSERT INTO int_eventos (tipo, payload)
        VALUES (p_tipo, p_payload)
        RETURNING id_evento INTO p_id_evento;
    EXCEPTION
        WHEN e_check THEN
            RAISE_APPLICATION_ERROR(-20002, 'Payload do evento ' || p_tipo || ' não é JSON válido');
    END registrar_evento;

END int_api_pedidos;
/

SHOW ERRORS PACKAGE BODY int_api_pedidos

-- Conferência rápida da API pelo próprio SQL*Plus.
-- Esperado: 1045.5
SELECT int_api_pedidos.valor_pedido(1001) AS valor FROM dual;

-- Esperado: ORA-20001 (Cliente 999 inexistente)
DECLARE
    v_qtd NUMBER;
    v_rc  SYS_REFCURSOR;
BEGIN
    int_api_pedidos.pedidos_do_cliente(999, v_qtd, v_rc);
END;
/
