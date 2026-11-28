-- =============================================================================
-- Playbook: 03 — Divergência entre tela, relatório e tabela: reconciliar a
--           mesma medida por dois caminhos e decompor a diferença até a linha
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : schema de exemplo (00-ambiente)
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Cenário: "a tela de vendas mostra um total e o relatório gerencial outro,
-- para o mesmo período". Os dois caminhos estão escritos como duas views
-- temporárias, para a reconciliação trabalhar sobre elas como trabalharia
-- sobre o SQL real de cada lado. Só leitura sobre o schema de exemplo.
-- =============================================================================

SET LINESIZE 200
COLUMN caminho   FORMAT A10
COLUMN status    FORMAT A10
COLUMN column_name FORMAT A14
COLUMN mes       FORMAT A7
COLUMN momento   FORMAT A14
COLUMN causa     FORMAT A60

VARIABLE inicio VARCHAR2(10)
VARIABLE fim    VARCHAR2(10)
EXEC :inicio := '2025-01-01'
EXEC :fim    := '2026-10-30'

-- Caminho A — "relatório gerencial": mostra o nome do vendedor (INNER JOIN com
-- funcionarios), exclui cancelados e filtra a data com BETWEEN sobre uma coluna
-- que tem hora.
CREATE OR REPLACE VIEW tmp_pb03_relatorio AS
SELECT p.id_pedido, p.data_pedido, p.status, p.id_vendedor, f.nome AS vendedor,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor
  FROM pedidos p
  JOIN funcionarios f ON f.id_funcionario = p.id_vendedor
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status <> 'CANCELADO'
 GROUP BY p.id_pedido, p.data_pedido, p.status, p.id_vendedor, f.nome;

-- Caminho B — "tela de consulta": todos os status, vendedor opcional (LEFT JOIN).
CREATE OR REPLACE VIEW tmp_pb03_tela AS
SELECT p.id_pedido, p.data_pedido, p.status, p.id_vendedor, f.nome AS vendedor,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor
  FROM pedidos p
  LEFT JOIN funcionarios f ON f.id_funcionario = p.id_vendedor
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 GROUP BY p.id_pedido, p.data_pedido, p.status, p.id_vendedor, f.nome;

-- -----------------------------------------------------------------------------
-- 1. A divergência, medida. Cada lado com o filtro de data que ele usa.
-- Esperado: RELATORIO 20 pedidos 117348.03 | TELA 24 pedidos 122815.43
-- -----------------------------------------------------------------------------
SELECT 'RELATORIO' AS caminho, COUNT(*) AS pedidos, SUM(valor) AS total
  FROM tmp_pb03_relatorio
 WHERE data_pedido BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')
UNION ALL
SELECT 'TELA', COUNT(*), SUM(valor)
  FROM tmp_pb03_tela
 WHERE TRUNC(data_pedido) BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD');

-- -----------------------------------------------------------------------------
-- 2. Decompor pela primeira dimensão suspeita: status.
--    Linha só de um lado indica filtro implícito diferente; diferença dentro
--    do mesmo status manda descer para outra dimensão.
-- Esperado: CANCELADO só na TELA (1798); ABERTO +3150 e ENTREGUE +519.4
-- -----------------------------------------------------------------------------
SELECT NVL(r.status, t.status) AS status,
       r.pedidos AS ped_relatorio, t.pedidos AS ped_tela,
       r.total   AS tot_relatorio, t.total   AS tot_tela,
       NVL(t.total, 0) - NVL(r.total, 0) AS diferenca
  FROM (SELECT status, COUNT(*) AS pedidos, SUM(valor) AS total
          FROM tmp_pb03_relatorio
         WHERE data_pedido BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')
         GROUP BY status) r
  FULL OUTER JOIN
       (SELECT status, COUNT(*) AS pedidos, SUM(valor) AS total
          FROM tmp_pb03_tela
         WHERE TRUNC(data_pedido) BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')
         GROUP BY status) t
    ON t.status = r.status
 ORDER BY 1;

-- -----------------------------------------------------------------------------
-- 3. Descer até a linha: pareamento por pedido, com TODAS as causas que se
--    aplicam a cada linha (uma linha pode ter mais de uma).
-- Esperado: 1005 e 1012 sem vendedor; 1007 cancelado; 1024 sem vendedor E
--           hora no último dia
-- -----------------------------------------------------------------------------
SELECT t.id_pedido, t.status, TO_CHAR(t.data_pedido, 'DD/MM/YY HH24:MI') AS momento,
       t.valor,
       RTRIM(CASE WHEN t.status = 'CANCELADO' THEN 'cancelado; ' END
          || CASE WHEN t.id_vendedor IS NULL THEN 'sem vendedor (INNER JOIN); ' END
          || CASE WHEN t.data_pedido > TO_DATE(:fim, 'YYYY-MM-DD') THEN 'hora no ultimo dia (BETWEEN); ' END,
             '; ') AS causa
  FROM tmp_pb03_tela t
 WHERE TRUNC(t.data_pedido) BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')
   AND NOT EXISTS (SELECT 1 FROM tmp_pb03_relatorio r
                    WHERE r.id_pedido = t.id_pedido
                      AND r.data_pedido BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD'))
 ORDER BY t.id_pedido;

-- O caminho inverso também: linha que só o relatório tem, ou valor diferente
-- para o mesmo pedido. Aqui não há nenhuma; num caso real, pode haver.
-- Esperado: não há linhas selecionadas
SELECT r.id_pedido, r.valor AS valor_relatorio, t.valor AS valor_tela
  FROM tmp_pb03_relatorio r
  LEFT JOIN tmp_pb03_tela t ON t.id_pedido = r.id_pedido
 WHERE r.data_pedido BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')
   AND (t.id_pedido IS NULL OR t.valor <> r.valor);

-- -----------------------------------------------------------------------------
-- 4. As linhas achadas fecham a diferença? Se sobrar resíduo, há causa não achada.
-- Esperado: diferenca 5467.4, explicado 5467.4, residuo 0
-- -----------------------------------------------------------------------------
WITH r AS (SELECT * FROM tmp_pb03_relatorio
            WHERE data_pedido BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')),
     t AS (SELECT * FROM tmp_pb03_tela
            WHERE TRUNC(data_pedido) BETWEEN TO_DATE(:inicio, 'YYYY-MM-DD') AND TO_DATE(:fim, 'YYYY-MM-DD')),
     totais AS (SELECT (SELECT SUM(valor) FROM t) - (SELECT SUM(valor) FROM r) AS diferenca FROM dual),
     explicado AS (SELECT SUM(t.valor) AS valor
                     FROM t WHERE NOT EXISTS (SELECT 1 FROM r WHERE r.id_pedido = t.id_pedido))
SELECT totais.diferenca, explicado.valor AS explicado_pelas_linhas,
       totais.diferenca - explicado.valor AS residuo
  FROM totais CROSS JOIN explicado;

-- -----------------------------------------------------------------------------
-- 5. Pré-condições que evitam metade das divergências.
-- 5a. A coluna de data tem hora? Se tiver, BETWEEN com DATE perde o último dia.
-- Esperado: 24 pedidos, 24 com hora diferente de 00:00
-- -----------------------------------------------------------------------------
SELECT COUNT(*) AS pedidos,
       COUNT(CASE WHEN data_pedido <> TRUNC(data_pedido) THEN 1 END) AS com_hora
  FROM pedidos;

-- 5b. A FK usada no INNER JOIN aceita nulo? Se aceita, o join descarta linhas.
-- Esperado: ID_VENDEDOR nullable = Y, 3 pedidos com nulo
SELECT column_name, nullable,
       (SELECT COUNT(*) FROM pedidos WHERE id_vendedor IS NULL) AS linhas_nulas
  FROM user_tab_columns
 WHERE table_name = 'PEDIDOS' AND column_name = 'ID_VENDEDOR';

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP VIEW tmp_pb03_tela;
DROP VIEW tmp_pb03_relatorio;
