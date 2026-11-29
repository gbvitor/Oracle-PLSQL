-- =============================================================================
-- Tópico : Modelagem analítica e BI — star schema, view de consumo, totais com
--          ROLLUP e GROUPING_ID, materialized view para painel com refresh agendado
-- Seção  : 19-automacao-e-dados
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); CREATE TABLE, CREATE VIEW,
--          CREATE MATERIALIZED VIEW, CREATE JOB
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-29)
-- =============================================================================

SET LINESIZE 200
SET PAGESIZE 100
COLUMN categoria_grupo FORMAT A14
COLUMN categoria       FORMAT A16
COLUMN nivel           FORMAT A14
COLUMN mview_name      FORMAT A20
COLUMN staleness       FORMAT A14
COLUMN comments        FORMAT A60
COLUMN column_name     FORMAT A16

-- -----------------------------------------------------------------------------
-- 1. Dimensões.
-- -----------------------------------------------------------------------------
-- Tempo: uma linha por dia, com os atributos que o BI usa para agrupar e filtrar.
-- Gerada, não derivada dos pedidos: dia sem venda também existe (e aparece com zero).
CREATE TABLE tmp_dim_tempo AS
SELECT TO_NUMBER(TO_CHAR(d, 'YYYYMMDD'))                       AS id_tempo,
       d                                                       AS data,
       EXTRACT(YEAR FROM d)                                    AS ano,
       TO_NUMBER(TO_CHAR(d, 'Q'))                              AS trimestre,
       EXTRACT(MONTH FROM d)                                   AS mes,
       TO_CHAR(d, 'YYYY-MM')                                   AS ano_mes,
       TO_CHAR(d, 'fmMonth', 'NLS_DATE_LANGUAGE = PORTUGUESE') AS nome_mes,
       CASE WHEN TO_CHAR(d, 'DY', 'NLS_DATE_LANGUAGE = AMERICAN') IN ('SAT', 'SUN')
            THEN 'N' ELSE 'S' END                              AS dia_util
  FROM (SELECT DATE '2025-01-01' + LEVEL - 1 AS d
          FROM dual
       CONNECT BY LEVEL <= DATE '2026-12-31' - DATE '2025-01-01' + 1);

ALTER TABLE tmp_dim_tempo ADD CONSTRAINT pk_tmp_dim_tempo PRIMARY KEY (id_tempo);

-- Produto: a hierarquia de categorias achatada em colunas. O BI não sabe
-- percorrer auto-relacionamento; ele quer "grupo" e "categoria" lado a lado.
CREATE TABLE tmp_dim_produto AS
WITH arvore AS (
    SELECT id_categoria, nome, CONNECT_BY_ROOT nome AS raiz
      FROM categorias
     START WITH id_categoria_pai IS NULL
   CONNECT BY PRIOR id_categoria = id_categoria_pai
)
SELECT p.id_produto, p.nome AS produto, a.raiz AS categoria_grupo, a.nome AS categoria,
       p.unidade, p.ativo
  FROM produtos p
  JOIN arvore a ON a.id_categoria = p.id_categoria;

ALTER TABLE tmp_dim_produto ADD CONSTRAINT pk_tmp_dim_produto PRIMARY KEY (id_produto);

CREATE TABLE tmp_dim_cliente AS
SELECT id_cliente, nome AS cliente,
       CASE tipo_pessoa WHEN 'F' THEN 'Pessoa fisica' ELSE 'Pessoa juridica' END AS tipo_pessoa,
       cidade, uf
  FROM clientes;

ALTER TABLE tmp_dim_cliente ADD CONSTRAINT pk_tmp_dim_cliente PRIMARY KEY (id_cliente);

-- -----------------------------------------------------------------------------
-- 2. Fato. Grão: um item de pedido. Decidir o grão é a primeira decisão do
--    modelo: tudo o que a fato soma precisa estar nesse nível.
--    Pedidos cancelados ficam de fora (regra do modelo, 00-ambiente).
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_fato_vendas AS
SELECT TO_NUMBER(TO_CHAR(p.data_pedido, 'YYYYMMDD')) AS id_tempo,
       i.id_produto,
       p.id_cliente,
       p.id_pedido,
       i.nr_item,
       i.quantidade,
       ROUND(i.quantidade * i.preco_unitario, 2)                             AS valor_bruto,
       ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2) AS valor_liquido
  FROM pedidos p
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status <> 'CANCELADO';

ALTER TABLE tmp_fato_vendas ADD CONSTRAINT pk_tmp_fato_vendas PRIMARY KEY (id_pedido, nr_item);
ALTER TABLE tmp_fato_vendas ADD CONSTRAINT fk_tmp_fato_tempo   FOREIGN KEY (id_tempo)   REFERENCES tmp_dim_tempo;
ALTER TABLE tmp_fato_vendas ADD CONSTRAINT fk_tmp_fato_produto FOREIGN KEY (id_produto) REFERENCES tmp_dim_produto;
ALTER TABLE tmp_fato_vendas ADD CONSTRAINT fk_tmp_fato_cliente FOREIGN KEY (id_cliente) REFERENCES tmp_dim_cliente;

-- Esperado: 53 itens (54 menos o item do pedido cancelado); 0 sem dimensão
SELECT COUNT(*) AS itens,
       SUM(CASE WHEN t.id_tempo IS NULL OR pr.id_produto IS NULL THEN 1 ELSE 0 END) AS sem_dimensao
  FROM tmp_fato_vendas f
  LEFT JOIN tmp_dim_tempo t    ON t.id_tempo = f.id_tempo
  LEFT JOIN tmp_dim_produto pr ON pr.id_produto = f.id_produto;

-- -----------------------------------------------------------------------------
-- 3. View de consumo: o contrato com a ferramenta de BI.
--    Nomes de negócio, joins já feitos, nenhuma regra para o usuário lembrar.
--    O BI aponta para a view; a estrutura por baixo pode mudar sem quebrar painel.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE VIEW tmp_vw_bi_vendas AS
SELECT t.data            AS data_venda,
       t.ano,
       t.trimestre,
       t.ano_mes,
       t.nome_mes,
       pr.categoria_grupo,
       pr.categoria,
       pr.produto,
       c.cliente,
       c.tipo_pessoa,
       c.uf,
       f.id_pedido       AS numero_pedido,
       f.quantidade,
       f.valor_bruto,
       f.valor_liquido,
       f.valor_bruto - f.valor_liquido AS valor_desconto
  FROM tmp_fato_vendas f
  JOIN tmp_dim_tempo   t  ON t.id_tempo    = f.id_tempo
  JOIN tmp_dim_produto pr ON pr.id_produto = f.id_produto
  JOIN tmp_dim_cliente c  ON c.id_cliente  = f.id_cliente;

COMMENT ON TABLE tmp_vw_bi_vendas IS 'Vendas por item, sem pedidos cancelados. Grão: item de pedido.';
COMMENT ON COLUMN tmp_vw_bi_vendas.valor_liquido IS 'Quantidade x preço praticado, menos desconto do item. Em reais.';
COMMENT ON COLUMN tmp_vw_bi_vendas.valor_bruto   IS 'Quantidade x preço praticado, antes do desconto. Em reais.';

-- A documentação viaja com a view: ferramentas de BI e o DataGrip leem estes comentários.
-- Esperado: comentário da view e de duas colunas
SELECT column_name, comments FROM user_col_comments
 WHERE table_name = 'TMP_VW_BI_VENDAS' AND comments IS NOT NULL
UNION ALL
SELECT '(view)', comments FROM user_tab_comments WHERE table_name = 'TMP_VW_BI_VENDAS';

-- -----------------------------------------------------------------------------
-- 4. Totais e subtotais no banco, com rótulo: ROLLUP + GROUPING_ID.
--    (Sintaxe em 02-clausulas/04-group-by.md.)
-- -----------------------------------------------------------------------------
-- Esperado: 2025 Escritorio 53586,31 (8 pedidos) e Informatica 31727,92 (11);
--   subtotal 2025 85314,23 com 15 pedidos — e não 19: o mesmo pedido tem itens
--   nos dois grupos. Contagem distinta não se soma; o subtotal precisa ser
--   calculado (ROLLUP faz isso), nunca somado na ferramenta.
--   2026: 27302,92 + 8400,28 = 35703,2 (8 pedidos); total geral 121017,43 (23)
SELECT CASE GROUPING_ID(ano, categoria_grupo)
            WHEN 0 THEN 'detalhe'
            WHEN 1 THEN 'subtotal ano'
            WHEN 3 THEN 'total geral'
       END AS nivel,
       ano,
       categoria_grupo,
       SUM(valor_liquido) AS valor_liquido,
       COUNT(DISTINCT numero_pedido) AS pedidos
  FROM tmp_vw_bi_vendas
 GROUP BY ROLLUP (ano, categoria_grupo)
 ORDER BY ano NULLS LAST, GROUPING_ID(ano, categoria_grupo), categoria_grupo;

-- Ticket médio CERTO: soma dividida pela contagem de pedidos no mesmo nível.
-- A média das médias por mês (o que um BI faz se o modelo entregar "ticket por
-- mês" e o usuário pedir a média do ano) dá outro número.
-- Esperado: 2025 5687,62 x 6267,09 | 2026 4462,9 x 5388,42
SELECT ano,
       ROUND(SUM(valor_liquido) / COUNT(DISTINCT numero_pedido), 2) AS ticket_medio,
       ROUND(AVG(ticket_mes), 2)                                    AS media_das_medias
  FROM (SELECT ano, ano_mes, numero_pedido, valor_liquido,
               SUM(valor_liquido) OVER (PARTITION BY ano_mes)
               / COUNT(DISTINCT numero_pedido) OVER (PARTITION BY ano_mes) AS ticket_mes
          FROM tmp_vw_bi_vendas)
 GROUP BY ano
 ORDER BY ano;

-- -----------------------------------------------------------------------------
-- 5. Materialized view para o painel: o resumo mensal calculado uma vez,
--    lido muitas. Refresh agendado por job (criado desligado).
-- -----------------------------------------------------------------------------
CREATE MATERIALIZED VIEW tmp_mv_painel_mes
    BUILD IMMEDIATE
    REFRESH COMPLETE ON DEMAND
AS
SELECT ano_mes, categoria_grupo,
       SUM(valor_liquido)            AS valor_liquido,
       COUNT(DISTINCT numero_pedido) AS pedidos
  FROM tmp_vw_bi_vendas
 GROUP BY ano_mes, categoria_grupo;

-- Esperado: FRESH
SELECT mview_name, staleness, refresh_method, TO_CHAR(last_refresh_date, 'DD/MM/YYYY') AS ultimo
  FROM user_mviews WHERE mview_name = 'TMP_MV_PAINEL_MES';

-- Chega uma venda nova na fato.
INSERT INTO tmp_fato_vendas (id_tempo, id_produto, id_cliente, id_pedido, nr_item,
                             quantidade, valor_bruto, valor_liquido)
VALUES (20261130, 1, 1, 9999, 1, 1, 100, 100);
COMMIT;

-- Esperado: STALE (ou NEEDS_COMPILE): o painel está desatualizado até o refresh
SELECT mview_name, staleness FROM user_mviews WHERE mview_name = 'TMP_MV_PAINEL_MES';

-- atomic_refresh => TRUE (padrão): DELETE + INSERT numa transação; quem consulta
-- durante o refresh vê os dados antigos. FALSE: TRUNCATE + INSERT direto, mais
-- rápido, mas o painel fica VAZIO durante o refresh.
EXEC DBMS_MVIEW.REFRESH('TMP_MV_PAINEL_MES', method => 'C', atomic_refresh => TRUE)

-- Esperado: FRESH, e novembro/2026 aparece
SELECT mview_name, staleness FROM user_mviews WHERE mview_name = 'TMP_MV_PAINEL_MES';
SELECT ano_mes, categoria_grupo, valor_liquido FROM tmp_mv_painel_mes WHERE ano_mes = '2026-11';

-- O refresh agendado: depois da carga noturna, não num horário "chutado".
-- Em produção, ele é o último passo da cadeia de carga (tópico 02).
BEGIN
    DBMS_SCHEDULER.CREATE_JOB(
        job_name        => 'TMP_JOB_REFRESH_PAINEL',
        job_type        => 'PLSQL_BLOCK',
        job_action      => 'BEGIN DBMS_MVIEW.REFRESH(''TMP_MV_PAINEL_MES'', method => ''C''); END;',
        repeat_interval => 'FREQ=DAILY; BYHOUR=6; BYMINUTE=0; BYSECOND=0',
        enabled         => FALSE,
        comments        => 'Atualiza o painel de vendas');
END;
/

-- -----------------------------------------------------------------------------
-- 6. Limpeza.
-- -----------------------------------------------------------------------------
EXEC DBMS_SCHEDULER.DROP_JOB('TMP_JOB_REFRESH_PAINEL')
DROP MATERIALIZED VIEW tmp_mv_painel_mes;
DROP VIEW tmp_vw_bi_vendas;
DROP TABLE tmp_fato_vendas PURGE;
DROP TABLE tmp_dim_cliente PURGE;
DROP TABLE tmp_dim_produto PURGE;
DROP TABLE tmp_dim_tempo PURGE;
