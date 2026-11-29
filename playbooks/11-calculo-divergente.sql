-- =============================================================================
-- Playbook: 11 — Cálculo acumulado ou regra de negócio divergente: refazer o
--           cálculo em SQL com colunas intermediárias e isolar a regra que
--           difere (arredondamento, ordem de descontos, janela, data de corte)
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : schema de exemplo (00-ambiente)
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Só leitura.
-- =============================================================================

SET LINESIZE 200
COLUMN vendedor FORMAT A16

-- -----------------------------------------------------------------------------
-- 1. Refazer o cálculo passo a passo: cada etapa numa coluna. É assim que se
--    compara com a planilha de quem reclamou, coluna por coluna.
--    Comissão = valor líquido × pct_comissao / 100, por pedido entregue/faturado.
-- -----------------------------------------------------------------------------
SELECT p.id_pedido, i.nr_item,
       i.quantidade * i.preco_unitario                                   AS bruto,
       i.quantidade * i.preco_unitario * i.pct_desconto / 100            AS desconto,
       i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100)      AS liquido_exato,
       ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2) AS liquido_item,
       f.pct_comissao,
       ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100) * f.pct_comissao / 100, 2)
                                                                          AS comissao_item
  FROM pedidos p
  JOIN funcionarios f ON f.id_funcionario = p.id_vendedor
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.id_pedido = 1001
 ORDER BY i.nr_item;

-- -----------------------------------------------------------------------------
-- 2. Arredondamento por item × no total: a mesma regra, dois resultados.
-- Esperado: 1 a 2 centavos de diferença em 4 dos 5 vendedores (Testado)
-- -----------------------------------------------------------------------------
SELECT f.nome AS vendedor,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100) * f.pct_comissao / 100, 2))
           AS comissao_por_item,
       ROUND(SUM(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100)) * MAX(f.pct_comissao) / 100, 2)
           AS comissao_no_total,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100) * f.pct_comissao / 100, 2))
     - ROUND(SUM(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100)) * MAX(f.pct_comissao) / 100, 2)
           AS diferenca
  FROM pedidos p
  JOIN funcionarios f ON f.id_funcionario = p.id_vendedor
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status IN ('ENTREGUE', 'FATURADO')
 GROUP BY f.nome
 ORDER BY f.nome;

-- -----------------------------------------------------------------------------
-- 3. Ordem e forma de aplicar descontos: 10% e depois 5% não é 15%.
-- Esperado: cascata 855, soma 850; desconto efetivo 14,5% × 15%
-- -----------------------------------------------------------------------------
SELECT 1000 * (1 - 0.10) * (1 - 0.05) AS em_cascata,
       1000 * (1 - (0.10 + 0.05))     AS somados,
       ROUND((1 - (1 - 0.10) * (1 - 0.05)) * 100, 2) AS pct_efetivo_cascata
  FROM dual;

-- -----------------------------------------------------------------------------
-- 4. Acumulado com empate na ordem. SUM() OVER (ORDER BY x) usa, por padrão,
--    RANGE: linhas com o mesmo x recebem o MESMO acumulado (o do grupo todo).
-- Esperado: em ACUM_RANGE os três itens do pedido 1001 têm o mesmo valor
--           (1045.5); em ACUM_ROWS crescem item a item (598, 808, 1045.5)
-- -----------------------------------------------------------------------------
SELECT id_pedido, nr_item,
       ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2) AS liquido,
       SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2))
           OVER (ORDER BY id_pedido) AS acum_range,
       SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2))
           OVER (ORDER BY id_pedido, nr_item ROWS UNBOUNDED PRECEDING) AS acum_rows
  FROM itens_pedido
 WHERE id_pedido IN (1001, 1002)
 ORDER BY id_pedido, nr_item;

-- -----------------------------------------------------------------------------
-- 5. Data de corte com hora: "acumulado até 28/03/2025".
-- Esperado: ATE_COM_IGUAL perde o pedido 1006 (28/03 11:00); ATE_COM_MENOR o inclui
-- -----------------------------------------------------------------------------
SELECT COUNT(CASE WHEN data_pedido <= DATE '2025-03-28' THEN 1 END)    AS ate_com_igual,
       COUNT(CASE WHEN data_pedido <  DATE '2025-03-28' + 1 THEN 1 END) AS ate_com_menor
  FROM pedidos
 WHERE data_pedido >= DATE '2025-01-01';

-- -----------------------------------------------------------------------------
-- 6. Acumulado mensal recalculado do zero, para comparar com o valor gravado
--    ou exibido pelo sistema mês a mês: a primeira linha que difere aponta o
--    mês em que a regra (ou o dado) mudou.
-- Esperado: 18 meses com movimento, de 2025-01 (17322) a 2026-10 (121017.43)
-- -----------------------------------------------------------------------------
SELECT TO_CHAR(TRUNC(p.data_pedido, 'MM'), 'YYYY-MM') AS mes,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS no_mes,
       SUM(SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)))
           OVER (ORDER BY TRUNC(p.data_pedido, 'MM')) AS acumulado
  FROM pedidos p
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status <> 'CANCELADO'
 GROUP BY TRUNC(p.data_pedido, 'MM')
 ORDER BY 1;
