-- =============================================================================
-- Tópico : Padrão outbox — evento gravado na mesma transação do negócio,
--          consumidor com FOR UPDATE SKIP LOCKED, retentativa e idempotência
-- Seção  : 18-integracoes
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Roda numa sessão só. Para ver o SKIP LOCKED dividindo o trabalho, abra duas
-- sessões e chame tmp_pkg_outbox.processar nas duas ao mesmo tempo (seção 02/11).
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED

-- Saída: o que precisa ser avisado a outro sistema.
CREATE TABLE tmp_outbox (
    id_evento      NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_tmp_outbox PRIMARY KEY,
    tipo           VARCHAR2(40)  NOT NULL,
    chave          VARCHAR2(60)  NOT NULL,
    payload        CLOB          NOT NULL CONSTRAINT ck_tmp_outbox_json CHECK (payload IS JSON),
    situacao       VARCHAR2(10)  DEFAULT 'PENDENTE' NOT NULL
                   CONSTRAINT ck_tmp_outbox_sit CHECK (situacao IN ('PENDENTE', 'ENVIADO', 'ERRO')),
    tentativas     NUMBER(3)     DEFAULT 0 NOT NULL,
    proxima_em     TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL,
    ultimo_erro    VARCHAR2(400),
    -- Idempotência do produtor: o mesmo fato não gera dois eventos.
    CONSTRAINT uk_tmp_outbox_chave UNIQUE (tipo, chave)
);

-- Índice que o consumidor usa: só pendentes, por ordem de vencimento.
CREATE INDEX tmp_ix_outbox_fila ON tmp_outbox (situacao, proxima_em);

-- Entrada do lado de quem recebe (simulado aqui): a chave da mensagem é única,
-- então reentregar a mesma mensagem não aplica o efeito duas vezes.
CREATE TABLE tmp_inbox (
    tipo        VARCHAR2(40) NOT NULL,
    chave       VARCHAR2(60) NOT NULL,
    recebido_em TIMESTAMP    DEFAULT SYSTIMESTAMP NOT NULL,
    CONSTRAINT pk_tmp_inbox PRIMARY KEY (tipo, chave)
);

CREATE OR REPLACE PACKAGE tmp_pkg_outbox AS
    -- Produtor: chamado DENTRO da transação de negócio. Sem COMMIT.
    PROCEDURE publicar (p_tipo IN VARCHAR2, p_chave IN VARCHAR2, p_payload IN CLOB);
    -- Consumidor: pega até p_lote eventos vencidos, entrega e marca. Devolve quantos tratou.
    FUNCTION processar (p_lote IN PLS_INTEGER DEFAULT 10) RETURN PLS_INTEGER;
    -- Simulação de falha do destino, para o exemplo de retentativa.
    g_destino_fora BOOLEAN := FALSE;
END tmp_pkg_outbox;
/

CREATE OR REPLACE PACKAGE BODY tmp_pkg_outbox AS

    PROCEDURE publicar (p_tipo IN VARCHAR2, p_chave IN VARCHAR2, p_payload IN CLOB) IS
    BEGIN
        INSERT INTO tmp_outbox (tipo, chave, payload) VALUES (p_tipo, p_chave, p_payload);
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            NULL;   -- já publicado: publicar de novo é inofensivo (idempotente)
    END publicar;

    -- "Entrega" ao destino. Na vida real: HTTP, fila, arquivo — FORA da transação
    -- que segura as travas, sempre que possível (ver tópico 07).
    PROCEDURE entregar (p_tipo IN VARCHAR2, p_chave IN VARCHAR2) IS
    BEGIN
        IF g_destino_fora THEN
            RAISE_APPLICATION_ERROR(-20010, 'destino indisponível');
        END IF;
        INSERT INTO tmp_inbox (tipo, chave) VALUES (p_tipo, p_chave);
    EXCEPTION
        WHEN DUP_VAL_ON_INDEX THEN
            NULL;   -- reentrega: o destino já tem; consumidor idempotente
    END entregar;

    FUNCTION processar (p_lote IN PLS_INTEGER DEFAULT 10) RETURN PLS_INTEGER IS
        CURSOR c_fila IS
            SELECT id_evento, tipo, chave, tentativas
              FROM tmp_outbox
             WHERE situacao = 'PENDENTE'
               AND proxima_em <= SYSTIMESTAMP
             ORDER BY proxima_em
               FOR UPDATE SKIP LOCKED;
        TYPE t_fila IS TABLE OF c_fila%ROWTYPE;
        v_fila t_fila;
        v_erro VARCHAR2(400);
    BEGIN
        -- ROWNUM com SKIP LOCKED devolveria menos linhas do que o pedido:
        -- o limite é aplicado no FETCH (ver 02-clausulas/11-for-update.md).
        OPEN c_fila;
        FETCH c_fila BULK COLLECT INTO v_fila LIMIT p_lote;
        CLOSE c_fila;

        FOR i IN 1 .. v_fila.COUNT LOOP
            BEGIN
                SAVEPOINT sp_evento;
                entregar(v_fila(i).tipo, v_fila(i).chave);
                UPDATE tmp_outbox SET situacao = 'ENVIADO', ultimo_erro = NULL
                 WHERE id_evento = v_fila(i).id_evento;
            EXCEPTION
                WHEN OTHERS THEN
                    -- SQLERRM não pode ser usado dentro de SQL (PLS-00231): copie antes.
                    v_erro := SUBSTR(SQLERRM, 1, 400);
                    ROLLBACK TO sp_evento;
                    -- Retentativa com espera crescente; depois de 5, para e espera gente.
                    UPDATE tmp_outbox
                       SET tentativas  = tentativas + 1,
                           situacao    = CASE WHEN tentativas + 1 >= 5 THEN 'ERRO' ELSE 'PENDENTE' END,
                           proxima_em  = SYSTIMESTAMP + NUMTODSINTERVAL(POWER(2, tentativas + 1), 'MINUTE'),
                           ultimo_erro = v_erro
                     WHERE id_evento = v_fila(i).id_evento;
            END;
        END LOOP;
        COMMIT;     -- solta as travas do lote
        RETURN v_fila.COUNT;
    END processar;

END tmp_pkg_outbox;
/

-- 1. Transação de negócio: muda o status E publica o evento. Ou os dois, ou nenhum.
BEGIN
    UPDATE pedidos SET status = 'FATURADO' WHERE id_pedido = 1022;
    tmp_pkg_outbox.publicar('PEDIDO_FATURADO', '1022',
        JSON_OBJECT('pedido' VALUE 1022, 'status' VALUE 'FATURADO'));
    tmp_pkg_outbox.publicar('PEDIDO_FATURADO', '1022',
        JSON_OBJECT('pedido' VALUE 1022, 'status' VALUE 'FATURADO'));   -- repetido: ignorado
    tmp_pkg_outbox.publicar('PEDIDO_FATURADO', '1023',
        JSON_OBJECT('pedido' VALUE 1023, 'status' VALUE 'FATURADO'));
END;
/

-- Esperado: 2 eventos PENDENTE (o repetido não entrou)
SELECT tipo, chave, situacao, tentativas FROM tmp_outbox ORDER BY id_evento;

-- 2. Destino fora do ar: o consumidor registra o erro e agenda a próxima tentativa.
BEGIN
    tmp_pkg_outbox.g_destino_fora := TRUE;
    DBMS_OUTPUT.PUT_LINE('tratados com destino fora: ' || tmp_pkg_outbox.processar);
END;
/

-- Esperado: 2 PENDENTE com tentativas = 1, proxima_em no futuro e ultimo_erro ORA-20010
SELECT chave, situacao, tentativas,
       CASE WHEN proxima_em > SYSTIMESTAMP THEN 'futuro' END AS proxima, ultimo_erro
  FROM tmp_outbox ORDER BY id_evento;

-- 3. Destino de volta. Antecipa a próxima tentativa só para o exemplo.
UPDATE tmp_outbox SET proxima_em = SYSTIMESTAMP;
COMMIT;

BEGIN
    tmp_pkg_outbox.g_destino_fora := FALSE;
    DBMS_OUTPUT.PUT_LINE('tratados: ' || tmp_pkg_outbox.processar);
    DBMS_OUTPUT.PUT_LINE('tratados na segunda chamada: ' || tmp_pkg_outbox.processar);
END;
/
-- Esperado: tratados: 2 | tratados na segunda chamada: 0

-- Esperado: 2 ENVIADO; tmp_inbox com 2 linhas
SELECT o.chave, o.situacao, o.tentativas, NVL2(i.chave, 'recebido', '-') AS destino
  FROM tmp_outbox o LEFT JOIN tmp_inbox i ON i.tipo = o.tipo AND i.chave = o.chave
 ORDER BY o.id_evento;

-- 4. Reentrega (ex.: o consumidor caiu depois de entregar e antes de marcar ENVIADO).
UPDATE tmp_outbox SET situacao = 'PENDENTE' WHERE chave = '1022';
COMMIT;
BEGIN
    DBMS_OUTPUT.PUT_LINE('reentregues: ' || tmp_pkg_outbox.processar);
END;
/
-- Esperado: reentregues: 1; tmp_inbox continua com 2 linhas (o destino é idempotente)
SELECT COUNT(*) AS linhas_no_destino FROM tmp_inbox;

-- Limpeza: devolve o status original dos pedidos e remove os objetos.
UPDATE pedidos SET status = 'ABERTO' WHERE id_pedido IN (1022, 1023);
COMMIT;
DROP PACKAGE tmp_pkg_outbox;
DROP TABLE tmp_inbox PURGE;
DROP TABLE tmp_outbox PURGE;
