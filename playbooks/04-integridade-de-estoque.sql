-- =============================================================================
-- Playbook: 04 — Integridade de estoque: saldo materializado × movimentos,
--           kardex recalculado, saldo negativo, movimento sem documento,
--           reserva presa; correção com backup e plano de retorno
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : schema de exemplo (00-ambiente), para o status dos pedidos
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Monta um estoque pequeno em tabelas tmp_pb04_ com cinco defeitos plantados,
-- acha cada um com SQL de leitura, corrige o saldo, valida e mostra o retorno.
-- O mini-projeto 16-mini-projetos/01-estoque usa o mesmo desenho (saldo
-- materializado + movimentos), em versão completa.
-- =============================================================================

SET LINESIZE 200
COLUMN situacao  FORMAT A28
COLUMN tipo      FORMAT A8
COLUMN documento FORMAT A10
COLUMN motivo    FORMAT A34

-- -----------------------------------------------------------------------------
-- Cenário
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb04_saldos (
    id_produto  NUMBER(6)    NOT NULL,
    id_deposito NUMBER(4)    NOT NULL,
    quantidade  NUMBER(12,3) NOT NULL,
    CONSTRAINT pk_tmp_pb04_saldos PRIMARY KEY (id_produto, id_deposito)
);

CREATE TABLE tmp_pb04_movimentos (
    id_movimento NUMBER(8)    CONSTRAINT pk_tmp_pb04_mov PRIMARY KEY,
    id_produto   NUMBER(6)    NOT NULL,
    id_deposito  NUMBER(4)    NOT NULL,
    data_mov     DATE         NOT NULL,
    tipo         VARCHAR2(8)  NOT NULL,
    sinal        NUMBER(1)    NOT NULL,
    quantidade   NUMBER(12,3) NOT NULL,
    documento    VARCHAR2(20)
);

CREATE TABLE tmp_pb04_reservas (
    id_reserva  NUMBER(8)    CONSTRAINT pk_tmp_pb04_res PRIMARY KEY,
    id_produto  NUMBER(6)    NOT NULL,
    id_deposito NUMBER(4)    NOT NULL,
    quantidade  NUMBER(12,3) NOT NULL,
    id_pedido   NUMBER(8)    NOT NULL,
    status      VARCHAR2(10) NOT NULL,
    criada_em   DATE         NOT NULL
);

-- Produto 1 / depósito 1: saídas antes da entrada (fica negativo) e saldo
-- materializado divergente da soma (15 gravado, 10 pelos movimentos).
INSERT INTO tmp_pb04_movimentos VALUES (1, 1, 1, DATE '2026-03-01', 'ENTRADA', 1, 50, 'NF-501');
INSERT INTO tmp_pb04_movimentos VALUES (2, 1, 1, DATE '2026-03-05', 'SAIDA',  -1, 30, 'PED-1018');
INSERT INTO tmp_pb04_movimentos VALUES (3, 1, 1, DATE '2026-03-05', 'SAIDA',  -1, 30, 'PED-1019');
INSERT INTO tmp_pb04_movimentos VALUES (4, 1, 1, DATE '2026-03-09', 'ENTRADA', 1, 20, 'NF-502');
INSERT INTO tmp_pb04_saldos VALUES (1, 1, 15);
-- Produto 2 / depósito 1: entrada sem documento de origem; saldo correto (80).
INSERT INTO tmp_pb04_movimentos VALUES (5, 2, 1, DATE '2026-03-02', 'ENTRADA', 1, 100, NULL);
INSERT INTO tmp_pb04_movimentos VALUES (6, 2, 1, DATE '2026-03-10', 'SAIDA',  -1, 20, 'PED-1020');
INSERT INTO tmp_pb04_saldos VALUES (2, 1, 80);
-- Produto 3 / depósito 2: saldo sem nenhum movimento.
INSERT INTO tmp_pb04_saldos VALUES (3, 2, 7);
-- Produto 4 / depósito 1: movimentos sem linha de saldo.
INSERT INTO tmp_pb04_movimentos VALUES (7, 4, 1, DATE '2026-03-03', 'ENTRADA', 1, 12, 'NF-503');
-- Reservas: uma de pedido em aberto (legítima), duas presas (pedido já entregue
-- e pedido cancelado continuam reservando).
INSERT INTO tmp_pb04_reservas VALUES (1, 2, 1, 30, 1022, 'ATIVA', DATE '2026-09-29');
INSERT INTO tmp_pb04_reservas VALUES (2, 2, 1, 40, 1001, 'ATIVA', DATE '2025-01-08');
INSERT INTO tmp_pb04_reservas VALUES (3, 2, 1, 25, 1007, 'ATIVA', DATE '2025-04-14');
COMMIT;

-- -----------------------------------------------------------------------------
-- 1. Saldo materializado × soma dos movimentos, nos dois sentidos.
-- Esperado: (1,1) DIVERGENTE 15 × 10; (3,2) SALDO SEM MOVIMENTO; (4,1) MOVIMENTO SEM SALDO
-- -----------------------------------------------------------------------------
SELECT NVL(s.id_produto, m.id_produto)   AS id_produto,
       NVL(s.id_deposito, m.id_deposito) AS id_deposito,
       s.quantidade AS saldo_gravado,
       m.soma       AS saldo_movimentos,
       CASE WHEN m.id_produto IS NULL THEN 'SALDO SEM MOVIMENTO'
            WHEN s.id_produto IS NULL THEN 'MOVIMENTO SEM SALDO'
            ELSE 'DIVERGENTE' END AS situacao
  FROM tmp_pb04_saldos s
  FULL OUTER JOIN (SELECT id_produto, id_deposito, SUM(sinal * quantidade) AS soma
                     FROM tmp_pb04_movimentos
                    GROUP BY id_produto, id_deposito) m
    ON m.id_produto = s.id_produto AND m.id_deposito = s.id_deposito
 WHERE DECODE(s.quantidade, m.soma, 0, 1) = 1
 ORDER BY 1, 2;

-- -----------------------------------------------------------------------------
-- 2. Kardex recalculado: saldo depois de cada movimento.
--    O ORDER BY precisa de desempate (id_movimento): dois movimentos no mesmo
--    dia, sem desempate, dão saldo intermediário diferente a cada execução.
-- Esperado (produto 1): 50, 20, -10, 10 — negativo depois do movimento 3
-- -----------------------------------------------------------------------------
SELECT id_movimento, TO_CHAR(data_mov, 'DD/MM/YY') AS data_mov, tipo, documento,
       sinal * quantidade AS movimento,
       SUM(sinal * quantidade) OVER (PARTITION BY id_produto, id_deposito
                                     ORDER BY data_mov, id_movimento
                                     ROWS UNBOUNDED PRECEDING) AS saldo_apos
  FROM tmp_pb04_movimentos
 WHERE id_produto = 1 AND id_deposito = 1
 ORDER BY data_mov, id_movimento;

-- 3. Todos os pares que ficaram negativos em algum momento, com o primeiro momento.
-- Esperado: produto 1 / depósito 1, movimento 3, mínimo -10
SELECT id_produto, id_deposito,
       MIN(id_movimento) KEEP (DENSE_RANK FIRST ORDER BY data_mov, id_movimento) AS primeiro_mov_negativo,
       MIN(saldo_apos) AS menor_saldo
  FROM (SELECT m.*,
               SUM(sinal * quantidade) OVER (PARTITION BY id_produto, id_deposito
                                             ORDER BY data_mov, id_movimento
                                             ROWS UNBOUNDED PRECEDING) AS saldo_apos
          FROM tmp_pb04_movimentos m)
 WHERE saldo_apos < 0
 GROUP BY id_produto, id_deposito;

-- 4. Movimentos sem documento de origem (não rastreáveis).
-- Esperado: movimento 5 (entrada de 100 do produto 2)
SELECT id_movimento, id_produto, id_deposito, tipo, quantidade
  FROM tmp_pb04_movimentos
 WHERE documento IS NULL;

-- 5. Reservas presas: reserva ativa de pedido que já não pode reservar.
-- Esperado: reservas 2 (pedido ENTREGUE) e 3 (pedido CANCELADO)
SELECT r.id_reserva, r.id_pedido, p.status AS status_pedido, r.quantidade,
       TRUNC(SYSDATE - r.criada_em) AS dias,
       CASE WHEN p.id_pedido IS NULL THEN 'pedido inexistente'
            ELSE 'pedido ' || p.status || ' com reserva ativa' END AS motivo
  FROM tmp_pb04_reservas r
  LEFT JOIN pedidos p ON p.id_pedido = r.id_pedido
 WHERE r.status = 'ATIVA'
   AND (p.id_pedido IS NULL OR p.status IN ('FATURADO', 'ENTREGUE', 'CANCELADO'))
 ORDER BY r.id_reserva;

-- 6. Disponível = saldo − reservas ativas. Negativo é sintoma de reserva presa.
-- Esperado: produto 2: saldo 80, reservado 95, disponível -15
SELECT s.id_produto, s.id_deposito, s.quantidade AS saldo,
       NVL(r.reservado, 0) AS reservado,
       s.quantidade - NVL(r.reservado, 0) AS disponivel
  FROM tmp_pb04_saldos s
  LEFT JOIN (SELECT id_produto, id_deposito, SUM(quantidade) AS reservado
               FROM tmp_pb04_reservas WHERE status = 'ATIVA'
              GROUP BY id_produto, id_deposito) r
    ON r.id_produto = s.id_produto AND r.id_deposito = s.id_deposito
 WHERE s.quantidade - NVL(r.reservado, 0) < 0;

-- -----------------------------------------------------------------------------
-- 7. Correção do saldo materializado.
--    a) backup das linhas que vão mudar (o plano de retorno);
--    b) correção a partir da fonte de verdade (os movimentos);
--    c) validação: a consulta 1 não pode devolver nada;
--    d) só então COMMIT.
--    O saldo do produto 3 (sem movimento) é ZERADO, não apagado: apagar linha
--    de saldo pode quebrar a tela que espera a linha. Decisão de negócio.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb04_saldos_bkp AS
SELECT s.*, SYSDATE AS copiado_em FROM tmp_pb04_saldos s;

-- Esperado: 4 linhas mescladas (1,1 atualizada; 3,2 zerada; 4,1 inserida; 2,1 igual)
MERGE INTO tmp_pb04_saldos s
USING (SELECT NVL(m.id_produto, s2.id_produto)   AS id_produto,
              NVL(m.id_deposito, s2.id_deposito) AS id_deposito,
              NVL(m.soma, 0)                     AS quantidade
         FROM (SELECT id_produto, id_deposito, SUM(sinal * quantidade) AS soma
                 FROM tmp_pb04_movimentos GROUP BY id_produto, id_deposito) m
         FULL OUTER JOIN tmp_pb04_saldos s2
           ON s2.id_produto = m.id_produto AND s2.id_deposito = m.id_deposito) c
   ON (s.id_produto = c.id_produto AND s.id_deposito = c.id_deposito)
 WHEN MATCHED THEN UPDATE SET s.quantidade = c.quantidade
 WHEN NOT MATCHED THEN INSERT (id_produto, id_deposito, quantidade)
                       VALUES (c.id_produto, c.id_deposito, c.quantidade);

-- Validação antes do COMMIT. Esperado: não há linhas selecionadas
SELECT s.id_produto, s.id_deposito, s.quantidade, m.soma
  FROM tmp_pb04_saldos s
  LEFT JOIN (SELECT id_produto, id_deposito, SUM(sinal * quantidade) AS soma
               FROM tmp_pb04_movimentos GROUP BY id_produto, id_deposito) m
    ON m.id_produto = s.id_produto AND m.id_deposito = s.id_deposito
 WHERE s.quantidade <> NVL(m.soma, 0);

COMMIT;

-- -----------------------------------------------------------------------------
-- 8. Plano de retorno, se a correção precisar ser desfeita depois do COMMIT:
--    restaurar do backup e remover as linhas que a correção inseriu.
-- -----------------------------------------------------------------------------
MERGE INTO tmp_pb04_saldos s
USING tmp_pb04_saldos_bkp b
   ON (s.id_produto = b.id_produto AND s.id_deposito = b.id_deposito)
 WHEN MATCHED THEN UPDATE SET s.quantidade = b.quantidade;

DELETE FROM tmp_pb04_saldos s
 WHERE NOT EXISTS (SELECT 1 FROM tmp_pb04_saldos_bkp b
                    WHERE b.id_produto = s.id_produto AND b.id_deposito = s.id_deposito);

-- Esperado: o estado original de volta (1,1)=15, (2,1)=80, (3,2)=7, sem (4,1)
SELECT id_produto, id_deposito, quantidade FROM tmp_pb04_saldos ORDER BY 1, 2;
ROLLBACK;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb04_saldos_bkp PURGE;
DROP TABLE tmp_pb04_reservas PURGE;
DROP TABLE tmp_pb04_movimentos PURGE;
DROP TABLE tmp_pb04_saldos PURGE;
