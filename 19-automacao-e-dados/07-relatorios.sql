-- =============================================================================
-- Tópico : Relatórios — a consulta do relatório testada fora da ferramenta:
--          binds, faixa de data semiaberta, bind TIMESTAMP contra coluna DATE,
--          agregação no banco versus subrelatório por linha
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
--
-- O JasperReports (e qualquer ferramenta via JDBC) envia a consulta com
-- parâmetros como binds. Aqui, os mesmos binds no SQL*Plus, para conferir
-- resultado e plano sem abrir a ferramenta.
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN cliente   FORMAT A32
COLUMN plan_table_output FORMAT A120

-- -----------------------------------------------------------------------------
-- 1. Os parâmetros do relatório, como a ferramenta mandaria.
--    No Jasper: $P{DATA_INICIO}, $P{DATA_FIM}, $P{UF} na queryString.
-- -----------------------------------------------------------------------------
VARIABLE data_inicio VARCHAR2(10)
VARIABLE data_fim    VARCHAR2(10)
VARIABLE uf          VARCHAR2(2)
EXEC :data_inicio := '2025-03-01'
EXEC :data_fim    := '2025-03-31'
EXEC :uf          := NULL

-- A consulta do relatório: faixa SEMIABERTA (>= início, < fim + 1), porque
-- data_pedido tem hora. Filtro opcional por UF com "(:uf IS NULL OR ...)".
-- Esperado: pedidos 1005 (11/03, 21:12) e 1006 (28/03)
SELECT p.id_pedido,
       TO_CHAR(p.data_pedido, 'DD/MM/YYYY HH24:MI') AS data_pedido,
       c.nome AS cliente,
       c.uf,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor_liquido
  FROM pedidos p
  JOIN clientes c     ON c.id_cliente = p.id_cliente
  JOIN itens_pedido i ON i.id_pedido  = p.id_pedido
 WHERE p.data_pedido >= TO_DATE(:data_inicio, 'YYYY-MM-DD')
   AND p.data_pedido <  TO_DATE(:data_fim, 'YYYY-MM-DD') + 1
   AND p.status <> 'CANCELADO'
   AND (:uf IS NULL OR c.uf = :uf)
 GROUP BY p.id_pedido, p.data_pedido, c.nome, c.uf
 ORDER BY p.data_pedido;

-- O erro clássico: BETWEEN com a data sem hora perde o último dia depois de 00:00.
-- Com fim em 11/03, o pedido das 21:12 de 11/03 some.
-- Esperado: não há linhas selecionadas
SELECT p.id_pedido
  FROM pedidos p
 WHERE p.data_pedido BETWEEN DATE '2025-03-11' AND DATE '2025-03-11';

-- -----------------------------------------------------------------------------
-- 2. Bind TIMESTAMP contra coluna DATE.
--    Parâmetro java.util.Date / java.sql.Timestamp costuma chegar ao Oracle como
--    TIMESTAMP. Comparado a uma coluna DATE, quem é convertida é a COLUNA, e o
--    índice da coluna deixa de servir para a faixa.
-- -----------------------------------------------------------------------------
-- Com valor do tipo da coluna: o predicado compara a coluna "pura", e o índice
-- IX_PEDIDOS_DATA pode ser usado. (Numa tabela de 24 linhas o otimizador pode
-- preferir o full scan mesmo assim: Testado, o 21c usou o índice e o 26ai não.)
-- Esperado: access ou filter com "DATA_PEDIDO">=TO_DATE(...)
EXPLAIN PLAN FOR
SELECT id_pedido FROM pedidos
 WHERE data_pedido >= TO_DATE(:data_inicio, 'YYYY-MM-DD')
   AND data_pedido <  TO_DATE(:data_fim, 'YYYY-MM-DD');
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +PREDICATE'));

-- Com valor TIMESTAMP: a coluna é convertida, o predicado vira
-- INTERNAL_FUNCTION("DATA_PEDIDO") e o índice não serve para a faixa.
-- Esperado: TABLE ACCESS FULL e filter(INTERNAL_FUNCTION("DATA_PEDIDO")>=...)
EXPLAIN PLAN FOR
SELECT id_pedido FROM pedidos
 WHERE data_pedido >= TO_TIMESTAMP(:data_inicio, 'YYYY-MM-DD')
   AND data_pedido <  TO_TIMESTAMP(:data_fim, 'YYYY-MM-DD');
SELECT plan_table_output FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC +PREDICATE'));

-- -----------------------------------------------------------------------------
-- 3. Subrelatório por linha versus agregação no banco.
--    Um subrelatório de "itens" para cada pedido executa uma consulta por pedido
--    (N+1). A mesma informação sai numa consulta, já agregada.
-- -----------------------------------------------------------------------------
-- Esperado: uma linha por pedido de março/2025 com qtd de itens e o item mais caro
SELECT p.id_pedido,
       COUNT(*) AS itens,
       MAX(pr.nome) KEEP (DENSE_RANK LAST ORDER BY i.quantidade * i.preco_unitario) AS item_mais_caro,
       LISTAGG(pr.nome, ', ') WITHIN GROUP (ORDER BY i.nr_item) AS produtos
  FROM pedidos p
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
  JOIN produtos pr    ON pr.id_produto = i.id_produto
 WHERE p.data_pedido >= TO_DATE(:data_inicio, 'YYYY-MM-DD')
   AND p.data_pedido <  TO_DATE(:data_fim, 'YYYY-MM-DD') + 1
 GROUP BY p.id_pedido
 ORDER BY p.id_pedido;

-- Limpeza: a PLAN_TABLE é temporária de sessão; nada a remover.
