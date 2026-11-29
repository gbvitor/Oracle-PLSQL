-- =============================================================================
-- Tópico : Arquitetura de código PL/SQL — package em camadas, spec estável,
--          verificação de camada pelo dicionário
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); CREATE PROCEDURE
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Três packages, uma por camada, para aprovar um pedido em aberto:
--   tmp_api_pedidos     camada de dados: única que faz DML em pedidos/clientes
--   tmp_rn_credito      regra de negócio: calcula e valida crédito (só leitura)
--   tmp_svc_aprovacao   serviço: orquestra o caso de uso, controla a transação
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN name            FORMAT A20
COLUMN referenced_name FORMAT A20
COLUMN referenced_type FORMAT A16
COLUMN object_name     FORMAT A20
COLUMN object_type     FORMAT A14
COLUMN status          FORMAT A8

-- -----------------------------------------------------------------------------
-- 1. Camada de dados. Esconde as tabelas: quem está acima não escreve SQL de DML.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_api_pedidos IS
    -- Valor líquido de um pedido (regra de cálculo única para o sistema todo).
    FUNCTION valor_pedido (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN NUMBER;

    -- Exposição de crédito: soma dos pedidos ABERTO e FATURADO do cliente,
    -- opcionalmente sem contar um pedido (o que está sendo aprovado).
    FUNCTION exposicao_cliente (p_id_cliente IN clientes.id_cliente%TYPE,
                                p_exceto     IN pedidos.id_pedido%TYPE DEFAULT NULL) RETURN NUMBER;

    FUNCTION limite_cliente (p_id_cliente IN clientes.id_cliente%TYPE) RETURN NUMBER;

    -- Lê o pedido travando a linha: evita duas aprovações simultâneas do mesmo pedido.
    FUNCTION ler_pedido_para_alterar (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN pedidos%ROWTYPE;

    PROCEDURE mudar_status (p_id_pedido IN pedidos.id_pedido%TYPE, p_status IN pedidos.status%TYPE);
END tmp_api_pedidos;
/

CREATE OR REPLACE PACKAGE BODY tmp_api_pedidos IS
    FUNCTION valor_pedido (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN NUMBER IS
        v_valor NUMBER;
    BEGIN
        SELECT NVL(SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2)), 0)
          INTO v_valor
          FROM itens_pedido
         WHERE id_pedido = p_id_pedido;
        RETURN v_valor;
    END valor_pedido;

    FUNCTION exposicao_cliente (p_id_cliente IN clientes.id_cliente%TYPE,
                                p_exceto     IN pedidos.id_pedido%TYPE DEFAULT NULL) RETURN NUMBER IS
        v_total NUMBER;
    BEGIN
        SELECT NVL(SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)), 0)
          INTO v_total
          FROM pedidos p
          JOIN itens_pedido i ON i.id_pedido = p.id_pedido
         WHERE p.id_cliente = p_id_cliente
           AND p.status IN ('ABERTO', 'FATURADO')
           AND (p_exceto IS NULL OR p.id_pedido <> p_exceto);
        RETURN v_total;
    END exposicao_cliente;

    FUNCTION limite_cliente (p_id_cliente IN clientes.id_cliente%TYPE) RETURN NUMBER IS
        v_limite clientes.limite_credito%TYPE;
    BEGIN
        SELECT limite_credito INTO v_limite FROM clientes WHERE id_cliente = p_id_cliente;
        RETURN v_limite;
    END limite_cliente;

    FUNCTION ler_pedido_para_alterar (p_id_pedido IN pedidos.id_pedido%TYPE) RETURN pedidos%ROWTYPE IS
        r pedidos%ROWTYPE;
    BEGIN
        SELECT * INTO r FROM pedidos WHERE id_pedido = p_id_pedido FOR UPDATE;
        RETURN r;
    END ler_pedido_para_alterar;

    PROCEDURE mudar_status (p_id_pedido IN pedidos.id_pedido%TYPE, p_status IN pedidos.status%TYPE) IS
    BEGIN
        UPDATE pedidos SET status = p_status WHERE id_pedido = p_id_pedido;
    END mudar_status;
END tmp_api_pedidos;
/

-- -----------------------------------------------------------------------------
-- 2. Regra de negócio. Não faz DML e não faz COMMIT: só decide.
--    Recebe os valores como parâmetro em vez de consultar: fica testável sem dados.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_rn_credito IS
    e_credito_insuficiente EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_credito_insuficiente, -20301);

    -- Função pura: mesma entrada, mesma saída, sem tocar em tabela.
    FUNCTION credito_disponivel (p_limite IN NUMBER, p_exposicao IN NUMBER) RETURN NUMBER;

    PROCEDURE validar (p_limite IN NUMBER, p_exposicao IN NUMBER, p_valor_novo IN NUMBER);
END tmp_rn_credito;
/

CREATE OR REPLACE PACKAGE BODY tmp_rn_credito IS
    FUNCTION credito_disponivel (p_limite IN NUMBER, p_exposicao IN NUMBER) RETURN NUMBER IS
    BEGIN
        -- Limite NULL = sem limite cadastrado = sem crédito (decisão de negócio explícita).
        RETURN NVL(p_limite, 0) - NVL(p_exposicao, 0);
    END credito_disponivel;

    PROCEDURE validar (p_limite IN NUMBER, p_exposicao IN NUMBER, p_valor_novo IN NUMBER) IS
    BEGIN
        IF p_valor_novo > credito_disponivel(p_limite, p_exposicao) THEN
            RAISE_APPLICATION_ERROR(-20301,
                'Crédito insuficiente: disponível ' || credito_disponivel(p_limite, p_exposicao)
                || ', pedido ' || p_valor_novo);
        END IF;
    END validar;
END tmp_rn_credito;
/

-- -----------------------------------------------------------------------------
-- 3. Serviço (caso de uso). Orquestra as camadas e é o ÚNICO dono da transação.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_svc_aprovacao IS
    PROCEDURE aprovar (p_id_pedido IN NUMBER, p_confirmar IN BOOLEAN DEFAULT TRUE);
END tmp_svc_aprovacao;
/

CREATE OR REPLACE PACKAGE BODY tmp_svc_aprovacao IS
    PROCEDURE aprovar (p_id_pedido IN NUMBER, p_confirmar IN BOOLEAN DEFAULT TRUE) IS
        r pedidos%ROWTYPE;
        v_valor NUMBER;
    BEGIN
        r := tmp_api_pedidos.ler_pedido_para_alterar(p_id_pedido);
        IF r.status <> 'ABERTO' THEN
            RAISE_APPLICATION_ERROR(-20302, 'Pedido ' || p_id_pedido || ' não está ABERTO: ' || r.status);
        END IF;

        v_valor := tmp_api_pedidos.valor_pedido(p_id_pedido);
        tmp_rn_credito.validar(
            p_limite     => tmp_api_pedidos.limite_cliente(r.id_cliente),
            p_exposicao  => tmp_api_pedidos.exposicao_cliente(r.id_cliente, p_exceto => p_id_pedido),
            p_valor_novo => v_valor);

        tmp_api_pedidos.mudar_status(p_id_pedido, 'FATURADO');
        DBMS_OUTPUT.PUT_LINE('Pedido ' || p_id_pedido || ' aprovado, valor ' || v_valor);

        -- O COMMIT fica na borda, e é opcional: quem chama em lote (ou o teste)
        -- pode querer controlar a transação.
        IF p_confirmar THEN
            COMMIT;
        END IF;
    END aprovar;
END tmp_svc_aprovacao;
/

-- -----------------------------------------------------------------------------
-- 4. Usando. A regra pura é testável sem nenhum dado.
-- -----------------------------------------------------------------------------
-- Esperado: 1000 e -500
SELECT tmp_rn_credito.credito_disponivel(5000, 4000) AS disponivel_1,
       tmp_rn_credito.credito_disponivel(NULL, 500)  AS disponivel_2
  FROM dual;

-- Cliente 9 (limite 4000, sem outros pedidos em aberto): pedido 1023 de 899 é aprovado.
-- p_confirmar => FALSE para o script poder desfazer no fim.
-- Esperado: Pedido 1023 aprovado, valor 899
EXEC tmp_svc_aprovacao.aprovar(1023, p_confirmar => FALSE)

-- Aprovar de novo: o pedido já não está ABERTO.
-- Esperado: ORA-20302
EXEC tmp_svc_aprovacao.aprovar(1023, p_confirmar => FALSE)

-- Cliente 7 não tem limite cadastrado (NULL): crédito zero, pedido recusado.
-- Primeiro cria um pedido aberto para ele, só nesta transação.
INSERT INTO pedidos (id_pedido, id_cliente, id_vendedor, data_pedido, status)
VALUES (9901, 7, NULL, DATE '2026-11-01', 'ABERTO');
INSERT INTO itens_pedido (id_pedido, nr_item, id_produto, quantidade, preco_unitario, pct_desconto)
VALUES (9901, 1, 1, 1, 100, 0);

-- Esperado: ORA-20301 (Crédito insuficiente: disponível 0, pedido 100)
EXEC tmp_svc_aprovacao.aprovar(9901, p_confirmar => FALSE)

ROLLBACK;

-- -----------------------------------------------------------------------------
-- 5. Verificação de camada pelo dicionário: quem depende DIRETAMENTE de tabela?
--    Pela regra deste exemplo, só tmp_api_* pode. tmp_rn_credito não aparece;
--    tmp_svc_aprovacao aparece só por causa de pedidos%ROWTYPE (tipo, não DML).
-- Esperado: TMP_API_PEDIDOS -> CLIENTES, ITENS_PEDIDO, PEDIDOS;
--           TMP_SVC_APROVACAO -> PEDIDOS
-- -----------------------------------------------------------------------------
SELECT DISTINCT d.name, d.referenced_name, d.referenced_type
  FROM user_dependencies d
 WHERE d.name LIKE 'TMP\_%' ESCAPE '\'
   AND d.referenced_type = 'TABLE'
 ORDER BY d.name, d.referenced_name;

-- Grafo entre as camadas: o serviço depende das duas outras; elas não dependem dele.
-- Esperado: TMP_SVC_APROVACAO -> TMP_API_PEDIDOS e TMP_RN_CREDITO (PACKAGE)
SELECT DISTINCT d.name, d.type, d.referenced_name, d.referenced_type
  FROM user_dependencies d
 WHERE d.name LIKE 'TMP\_%' ESCAPE '\'
   AND d.referenced_name LIKE 'TMP\_%' ESCAPE '\'
   AND d.name <> d.referenced_name
 ORDER BY 1, 3;

-- -----------------------------------------------------------------------------
-- 6. Spec estável: mudar só o BODY de uma camada não invalida quem a usa.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE BODY tmp_rn_credito IS
    -- Nova regra: tolerância de 5% sobre o limite. A spec não mudou.
    FUNCTION credito_disponivel (p_limite IN NUMBER, p_exposicao IN NUMBER) RETURN NUMBER IS
    BEGIN
        RETURN NVL(p_limite, 0) * 1.05 - NVL(p_exposicao, 0);
    END credito_disponivel;

    PROCEDURE validar (p_limite IN NUMBER, p_exposicao IN NUMBER, p_valor_novo IN NUMBER) IS
    BEGIN
        IF p_valor_novo > credito_disponivel(p_limite, p_exposicao) THEN
            RAISE_APPLICATION_ERROR(-20301, 'Crédito insuficiente');
        END IF;
    END validar;
END tmp_rn_credito;
/

-- Esperado: todos VALID (o body do serviço continua válido)
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name LIKE 'TMP\_%' ESCAPE '\'
 ORDER BY object_name, object_type;

-- Agora muda a SPEC de forma incompatível (parâmetro novo obrigatório em validar).
CREATE OR REPLACE PACKAGE tmp_rn_credito IS
    e_credito_insuficiente EXCEPTION;
    PRAGMA EXCEPTION_INIT(e_credito_insuficiente, -20301);
    FUNCTION credito_disponivel (p_limite IN NUMBER, p_exposicao IN NUMBER) RETURN NUMBER;
    PROCEDURE validar (p_limite IN NUMBER, p_exposicao IN NUMBER, p_valor_novo IN NUMBER,
                       p_moeda IN VARCHAR2);
END tmp_rn_credito;
/

-- Esperado: TMP_RN_CREDITO (body) e TMP_SVC_APROVACAO (body) INVALID
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name LIKE 'TMP\_%' ESCAPE '\'
 ORDER BY object_name, object_type;

-- A recompilação do serviço falha: a chamada não passa p_moeda.
-- Esperado: Advertência de compilação; erro PLS-00306 em USER_ERRORS
ALTER PACKAGE tmp_svc_aprovacao COMPILE BODY;

SELECT name, line, text FROM user_errors WHERE name = 'TMP_SVC_APROVACAO' ORDER BY sequence;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP PACKAGE tmp_svc_aprovacao;
DROP PACKAGE tmp_rn_credito;
DROP PACKAGE tmp_api_pedidos;
