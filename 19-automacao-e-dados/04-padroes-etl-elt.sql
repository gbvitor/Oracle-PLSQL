-- =============================================================================
-- Tópico : Padrões de ETL/ELT — pipeline em miniatura: controle de lote, marca
--          d'água, extração com validação (INSERT FIRST), carga idempotente
--          (MERGE), reconciliação, reprocessamento; carga direta (ORA-12838);
--          troca de partição
-- Seção  : 19-automacao-e-dados
-- Versão : 19c (identity exige 12c+). A parte 7 exige a opção Partitioning
--          (Enterprise Edition; incluída no XE e no Free): sem ela, ORA-00439.
-- Requer : schema de exemplo (00-ambiente); CREATE TABLE, CREATE PROCEDURE, CREATE VIEW
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
--
-- Origem: os itens de pedido do schema de exemplo (somente leitura) mais uma
-- tabela com duas linhas defeituosas, simulando o que chega de outro sistema.
-- Destino: uma tabela fato de vendas. Nada do schema de exemplo é alterado.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 220
SET PAGESIZE 100
COLUMN situacao FORMAT A10
COLUMN mensagem FORMAT A60
COLUMN motivo   FORMAT A22
COLUMN processo FORMAT A12

-- -----------------------------------------------------------------------------
-- 1. Estruturas: origem, controle, lote, staging, rejeitadas, destino.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_origem_extra (
    id_pedido   NUMBER(8),
    nr_item     NUMBER(3),
    data_pedido DATE,
    id_cliente  NUMBER(6),
    id_produto  NUMBER(6),
    quantidade  NUMBER(10,3),
    preco       NUMBER(10,2)
);

-- Duas linhas defeituosas: produto inexistente e quantidade zero.
INSERT INTO tmp_origem_extra VALUES (9001, 1, DATE '2026-11-01', 1, 999, 2, 10);
INSERT INTO tmp_origem_extra VALUES (9002, 1, DATE '2026-11-02', 1,   1, 0, 10);
COMMIT;

-- A "origem" que o pipeline enxerga.
CREATE OR REPLACE VIEW tmp_vw_origem AS
SELECT p.id_pedido, i.nr_item, p.data_pedido, p.id_cliente, i.id_produto, i.quantidade,
       ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2) AS valor_liquido
  FROM pedidos p
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status <> 'CANCELADO'
UNION ALL
SELECT id_pedido, nr_item, data_pedido, id_cliente, id_produto, quantidade, ROUND(quantidade * preco, 2)
  FROM tmp_origem_extra;

CREATE TABLE tmp_etl_controle (
    processo      VARCHAR2(30) CONSTRAINT pk_tmp_etl_controle PRIMARY KEY,
    marca         DATE         NOT NULL,     -- maior data já carregada
    atualizado_em TIMESTAMP
);

CREATE TABLE tmp_etl_lote (
    id_lote       NUMBER GENERATED ALWAYS AS IDENTITY CONSTRAINT pk_tmp_etl_lote PRIMARY KEY,
    processo      VARCHAR2(30)  NOT NULL,
    inicio        TIMESTAMP     NOT NULL,
    fim           TIMESTAMP,
    situacao      VARCHAR2(10)  NOT NULL,
    marca_inicial DATE,
    marca_final   DATE,
    lidas         NUMBER,
    rejeitadas    NUMBER,
    gravadas      NUMBER,
    valor_origem  NUMBER(14,2),
    valor_destino NUMBER(14,2),
    mensagem      VARCHAR2(400)
);

CREATE TABLE tmp_stg_vendas (
    id_lote       NUMBER       NOT NULL,
    id_pedido     NUMBER(8)    NOT NULL,
    nr_item       NUMBER(3)    NOT NULL,
    data_pedido   DATE         NOT NULL,
    id_cliente    NUMBER(6)    NOT NULL,
    id_produto    NUMBER(6)    NOT NULL,
    quantidade    NUMBER(10,3) NOT NULL,
    valor_liquido NUMBER(12,2) NOT NULL
);

CREATE TABLE tmp_rej_vendas (
    id_lote     NUMBER        NOT NULL,
    id_pedido   NUMBER(8),
    nr_item     NUMBER(3),
    id_produto  NUMBER(6),
    quantidade  NUMBER(10,3),
    motivo      VARCHAR2(60)  NOT NULL
);

CREATE TABLE tmp_fato_vendas (
    id_pedido     NUMBER(8)    NOT NULL,
    nr_item       NUMBER(3)    NOT NULL,
    data_pedido   DATE         NOT NULL,
    id_cliente    NUMBER(6)    NOT NULL,
    id_produto    NUMBER(6)    NOT NULL,
    quantidade    NUMBER(10,3) NOT NULL,
    valor_liquido NUMBER(12,2) NOT NULL,
    id_lote       NUMBER       NOT NULL,     -- linhagem: qual lote gravou por último
    CONSTRAINT pk_tmp_fato_vendas PRIMARY KEY (id_pedido, nr_item)
);

INSERT INTO tmp_etl_controle (processo, marca) VALUES ('VENDAS', DATE '2026-01-01');
COMMIT;

-- -----------------------------------------------------------------------------
-- 2. O pipeline.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE PACKAGE tmp_pkg_etl AS
    FUNCTION executar (p_processo IN VARCHAR2 DEFAULT 'VENDAS') RETURN NUMBER;
END tmp_pkg_etl;
/

CREATE OR REPLACE PACKAGE BODY tmp_pkg_etl AS

    -- Registro do lote em transação autônoma: sobrevive ao ROLLBACK do pipeline.
    PROCEDURE gravar_lote (p_lote IN tmp_etl_lote%ROWTYPE) IS
        PRAGMA AUTONOMOUS_TRANSACTION;
    BEGIN
        UPDATE tmp_etl_lote
           SET fim = p_lote.fim, situacao = p_lote.situacao, marca_final = p_lote.marca_final,
               lidas = p_lote.lidas, rejeitadas = p_lote.rejeitadas, gravadas = p_lote.gravadas,
               valor_origem = p_lote.valor_origem, valor_destino = p_lote.valor_destino,
               mensagem = p_lote.mensagem
         WHERE id_lote = p_lote.id_lote;
        COMMIT;
    END gravar_lote;

    FUNCTION abrir_lote (p_processo IN VARCHAR2, p_marca IN DATE) RETURN NUMBER IS
        PRAGMA AUTONOMOUS_TRANSACTION;
        v_id NUMBER;
    BEGIN
        INSERT INTO tmp_etl_lote (processo, inicio, situacao, marca_inicial)
        VALUES (p_processo, SYSTIMESTAMP, 'EXECUTANDO', p_marca)
        RETURNING id_lote INTO v_id;
        COMMIT;
        RETURN v_id;
    END abrir_lote;

    FUNCTION executar (p_processo IN VARCHAR2 DEFAULT 'VENDAS') RETURN NUMBER IS
        v_lote   tmp_etl_lote%ROWTYPE;
        v_marca  DATE;
        v_qtd_dest NUMBER;
    BEGIN
        -- Trava a linha de controle: duas execuções simultâneas do mesmo processo
        -- esperam uma pela outra em vez de carregar o mesmo intervalo duas vezes.
        SELECT marca INTO v_marca
          FROM tmp_etl_controle
         WHERE processo = p_processo
           FOR UPDATE;

        v_lote.id_lote := abrir_lote(p_processo, v_marca);

        -- Extração + validação numa passada: cada linha vai para a staging ou para
        -- as rejeitadas, com o motivo. Nada de laço linha a linha.
        INSERT FIRST
            WHEN motivo IS NOT NULL THEN
                INTO tmp_rej_vendas (id_lote, id_pedido, nr_item, id_produto, quantidade, motivo)
                VALUES (v_lote.id_lote, id_pedido, nr_item, id_produto, quantidade, motivo)
            ELSE
                INTO tmp_stg_vendas (id_lote, id_pedido, nr_item, data_pedido, id_cliente,
                                     id_produto, quantidade, valor_liquido)
                VALUES (v_lote.id_lote, id_pedido, nr_item, data_pedido, id_cliente,
                        id_produto, quantidade, valor_liquido)
        SELECT o.*,
               CASE
                   WHEN pr.id_produto IS NULL THEN 'produto inexistente'
                   WHEN o.quantidade <= 0      THEN 'quantidade nao positiva'
                   WHEN cl.id_cliente IS NULL  THEN 'cliente inexistente'
               END AS motivo
          FROM tmp_vw_origem o
          LEFT JOIN produtos pr ON pr.id_produto = o.id_produto
          LEFT JOIN clientes cl ON cl.id_cliente = o.id_cliente
         WHERE o.data_pedido > v_marca;
        v_lote.lidas := SQL%ROWCOUNT;

        SELECT COUNT(*) INTO v_lote.rejeitadas FROM tmp_rej_vendas WHERE id_lote = v_lote.id_lote;

        -- Carga idempotente: a chave natural decide inserir ou atualizar; a condição
        -- de mudança evita "atualizar" com os mesmos valores.
        MERGE INTO tmp_fato_vendas f
        USING (SELECT * FROM tmp_stg_vendas WHERE id_lote = v_lote.id_lote) s
           ON (f.id_pedido = s.id_pedido AND f.nr_item = s.nr_item)
         WHEN MATCHED THEN UPDATE
              SET f.quantidade = s.quantidade, f.valor_liquido = s.valor_liquido,
                  f.data_pedido = s.data_pedido, f.id_lote = s.id_lote
              WHERE DECODE(f.quantidade, s.quantidade, 0, 1) = 1
                 OR DECODE(f.valor_liquido, s.valor_liquido, 0, 1) = 1
         WHEN NOT MATCHED THEN INSERT
              (id_pedido, nr_item, data_pedido, id_cliente, id_produto, quantidade, valor_liquido, id_lote)
              VALUES (s.id_pedido, s.nr_item, s.data_pedido, s.id_cliente, s.id_produto,
                      s.quantidade, s.valor_liquido, s.id_lote);
        v_lote.gravadas := SQL%ROWCOUNT;

        -- Reconciliação: o que a staging diz que devia estar no destino, está?
        -- Compara contagem e soma pela chave, não pelo id_lote (linha que não mudou
        -- continua com o id do lote anterior, e está certa).
        SELECT COUNT(*), NVL(SUM(s.valor_liquido), 0), COUNT(f.id_pedido), NVL(SUM(f.valor_liquido), 0)
          INTO v_lote.lidas, v_lote.valor_origem, v_qtd_dest, v_lote.valor_destino
          FROM tmp_stg_vendas s
          LEFT JOIN tmp_fato_vendas f ON f.id_pedido = s.id_pedido AND f.nr_item = s.nr_item
         WHERE s.id_lote = v_lote.id_lote;
        v_lote.lidas := v_lote.lidas + v_lote.rejeitadas;

        IF v_qtd_dest <> v_lote.lidas - v_lote.rejeitadas
           OR v_lote.valor_destino <> v_lote.valor_origem THEN
            RAISE_APPLICATION_ERROR(-20950, 'reconciliacao falhou: origem ' || v_lote.valor_origem
                                            || ', destino ' || v_lote.valor_destino);
        END IF;

        -- A marca avança para o maior valor CARREGADO, não para SYSDATE: o que foi
        -- alterado na origem durante a carga entra na próxima.
        SELECT NVL(MAX(data_pedido), v_marca) INTO v_lote.marca_final
          FROM tmp_stg_vendas WHERE id_lote = v_lote.id_lote;
        UPDATE tmp_etl_controle
           SET marca = v_lote.marca_final, atualizado_em = SYSTIMESTAMP
         WHERE processo = p_processo;

        -- staging, destino e marca juntos: ou tudo, ou nada
        COMMIT;

        v_lote.fim := SYSTIMESTAMP;
        v_lote.situacao := 'OK';
        gravar_lote(v_lote);
        RETURN v_lote.id_lote;
    EXCEPTION
        WHEN OTHERS THEN
            ROLLBACK;
            v_lote.fim := SYSTIMESTAMP;
            v_lote.situacao := 'ERRO';
            v_lote.mensagem := SUBSTR(SQLERRM, 1, 400);
            IF v_lote.id_lote IS NOT NULL THEN
                gravar_lote(v_lote);
            END IF;
            RAISE;
    END executar;
END tmp_pkg_etl;
/

-- -----------------------------------------------------------------------------
-- 3. Primeira execução: carrega o que é posterior a 01/01/2026.
-- -----------------------------------------------------------------------------
VARIABLE v_lote NUMBER
EXEC :v_lote := tmp_pkg_etl.executar

-- Esperado: lote 1 OK, marca 01/01/2026 -> 30/10/2026; lidas 18, rejeitadas 2,
--           gravadas 16; valor_origem = valor_destino = 35703,2
SELECT id_lote, situacao, TO_CHAR(marca_inicial, 'DD/MM/YYYY') AS marca_ini,
       TO_CHAR(marca_final, 'DD/MM/YYYY') AS marca_fim,
       lidas, rejeitadas, gravadas, valor_origem, valor_destino
  FROM tmp_etl_lote ORDER BY id_lote;

-- Esperado: 9001 produto inexistente | 9002 quantidade nao positiva
SELECT id_lote, id_pedido, motivo FROM tmp_rej_vendas ORDER BY id_lote, id_pedido;

-- -----------------------------------------------------------------------------
-- 4. Segunda execução, sem nada novo na origem.
--    As rejeitadas de novembro voltam (são posteriores à marca, que parou em
--    30/10 porque elas não foram carregadas): rejeição recorrente é sinal para
--    corrigir a origem, não para ignorar.
-- -----------------------------------------------------------------------------
EXEC :v_lote := tmp_pkg_etl.executar

-- Esperado: lote 2 OK, lidas 2, rejeitadas 2, gravadas 0
SELECT id_lote, situacao, lidas, rejeitadas, gravadas FROM tmp_etl_lote WHERE id_lote = :v_lote;

-- -----------------------------------------------------------------------------
-- 5. Reprocessamento: alguém volta a marca para o início (correção na origem,
--    dúvida sobre a carga). O MERGE não duplica; nada mudou, nada é gravado.
-- -----------------------------------------------------------------------------
UPDATE tmp_etl_controle SET marca = DATE '2026-01-01' WHERE processo = 'VENDAS';
COMMIT;
EXEC :v_lote := tmp_pkg_etl.executar

-- Esperado: lote 3 OK, lidas 18, gravadas 0; a fato continua com 16 linhas, 35703,2
SELECT id_lote, situacao, lidas, rejeitadas, gravadas FROM tmp_etl_lote WHERE id_lote = :v_lote;
SELECT COUNT(*) AS linhas_fato, SUM(valor_liquido) AS total FROM tmp_fato_vendas;

-- -----------------------------------------------------------------------------
-- 6. Carga direta (INSERT /*+ APPEND */): mais rápida em volume, mas a própria
--    sessão não lê a tabela antes do COMMIT.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_fato_copia AS SELECT * FROM tmp_fato_vendas WHERE 1 = 0;

INSERT /*+ APPEND */ INTO tmp_fato_copia SELECT * FROM tmp_fato_vendas;

-- Esperado: até o 21c, ORA-12838 (não é possível ler/modificar um objeto depois de
-- modificá-lo em paralelo). [23ai+] a restrição caiu: a consulta devolve 16.
SELECT COUNT(*) FROM tmp_fato_copia;

COMMIT;

-- Esperado: 16
SELECT COUNT(*) AS linhas_copia FROM tmp_fato_copia;

-- -----------------------------------------------------------------------------
-- 7. Troca de partição: a carga de um mês é preparada numa tabela comum e
--    "entra" na tabela particionada por uma operação de dicionário, sem mover
--    dados. Exige Partitioning; em Standard Edition: ORA-00439.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_fato_part (
    id_pedido     NUMBER(8)    NOT NULL,
    nr_item       NUMBER(3)    NOT NULL,
    data_pedido   DATE         NOT NULL,
    valor_liquido NUMBER(12,2) NOT NULL
)
PARTITION BY RANGE (data_pedido) (
    PARTITION p_2026_09 VALUES LESS THAN (DATE '2026-10-01'),
    PARTITION p_2026_10 VALUES LESS THAN (DATE '2026-11-01')
);

-- A carga de outubro, numa tabela com a mesma estrutura.
CREATE TABLE tmp_carga_2026_10 AS
SELECT id_pedido, nr_item, data_pedido, valor_liquido
  FROM tmp_fato_vendas
 WHERE data_pedido >= DATE '2026-10-01' AND data_pedido < DATE '2026-11-01';

-- WITH VALIDATION (padrão) confere se todas as linhas cabem na partição.
ALTER TABLE tmp_fato_part EXCHANGE PARTITION p_2026_10 WITH TABLE tmp_carga_2026_10;

-- Esperado: particao 3 | carga 0 — a tabela de carga ficou vazia
-- (recebeu o conteúdo antigo da partição, que estava vazia)
SELECT 'particao' AS origem, COUNT(*) AS linhas FROM tmp_fato_part PARTITION (p_2026_10)
UNION ALL
SELECT 'carga', COUNT(*) FROM tmp_carga_2026_10;

-- -----------------------------------------------------------------------------
-- 8. Limpeza.
-- -----------------------------------------------------------------------------
DROP TABLE tmp_carga_2026_10 PURGE;
DROP TABLE tmp_fato_part PURGE;
DROP TABLE tmp_fato_copia PURGE;
DROP PACKAGE tmp_pkg_etl;
DROP VIEW tmp_vw_origem;
DROP TABLE tmp_fato_vendas PURGE;
DROP TABLE tmp_rej_vendas PURGE;
DROP TABLE tmp_stg_vendas PURGE;
DROP TABLE tmp_etl_lote PURGE;
DROP TABLE tmp_etl_controle PURGE;
DROP TABLE tmp_origem_extra PURGE;
