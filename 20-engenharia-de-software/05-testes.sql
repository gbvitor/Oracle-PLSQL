-- =============================================================================
-- Tópico : Testes em banco — asserção mínima, regra pura, relógio injetado,
--          teste de relatório por conjunto (MINUS nos dois sentidos), isolamento
--          por ROLLBACK, orçamento de leituras lógicas
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); SELECT ANY DICTIONARY (V$MYSTAT)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200

-- -----------------------------------------------------------------------------
-- 1. Código sob teste.
--    dias_em_atraso recebe a "data de hoje" como parâmetro com DEFAULT SYSDATE:
--    em produção ninguém passa; no teste, a data é fixa e o resultado, previsível.
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tmp_dias_em_atraso (
    p_vencimento IN DATE,
    p_hoje       IN DATE DEFAULT SYSDATE
) RETURN NUMBER IS
BEGIN
    RETURN GREATEST(TRUNC(p_hoje) - TRUNC(p_vencimento), 0);
END tmp_dias_em_atraso;
/

-- O relatório como VIEW: o teste valida exatamente o SQL que o relatório usa.
CREATE OR REPLACE VIEW tmp_vw_vendas_cliente_ano AS
SELECT p.id_cliente,
       EXTRACT(YEAR FROM p.data_pedido) AS ano,
       SUM(ROUND(i.quantidade * i.preco_unitario * (1 - i.pct_desconto / 100), 2)) AS valor
  FROM pedidos p
  JOIN itens_pedido i ON i.id_pedido = p.id_pedido
 WHERE p.status <> 'CANCELADO'
 GROUP BY p.id_cliente, EXTRACT(YEAR FROM p.data_pedido);

-- -----------------------------------------------------------------------------
-- 2. Suite sem framework: asserção, contagem, saída OK/FALHOU (o mesmo formato dos
--    testes de aceite de 16-mini-projetos). Com utPLSQL, cada bloco vira um teste.
-- -----------------------------------------------------------------------------
DECLARE
    v_total  PLS_INTEGER := 0;
    v_falhas PLS_INTEGER := 0;
    v_qtd    NUMBER;
    v_antes  NUMBER;
    v_depois NUMBER;

    PROCEDURE conferir (p_nome IN VARCHAR2, p_ok IN BOOLEAN) IS
    BEGIN
        v_total := v_total + 1;
        IF NVL(p_ok, FALSE) THEN
            DBMS_OUTPUT.PUT_LINE('OK      ' || p_nome);
        ELSE
            v_falhas := v_falhas + 1;
            DBMS_OUTPUT.PUT_LINE('FALHOU  ' || p_nome);
        END IF;
    END conferir;

    FUNCTION leituras RETURN NUMBER IS
        v NUMBER;
    BEGIN
        SELECT m.value INTO v FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
         WHERE n.name = 'session logical reads';
        RETURN v;
    END leituras;
BEGIN
    -- Unitário: regra pura, com data fixa. Inclui os limites (mesmo dia, antes do vencimento).
    conferir('U01 vence hoje = 0 dias',
             tmp_dias_em_atraso(DATE '2026-03-10', DATE '2026-03-10') = 0);
    conferir('U02 venceu ontem = 1 dia',
             tmp_dias_em_atraso(DATE '2026-03-09', DATE '2026-03-10') = 1);
    conferir('U03 ainda não venceu = 0, nunca negativo',
             tmp_dias_em_atraso(DATE '2026-03-20', DATE '2026-03-10') = 0);
    conferir('U04 hora do dia não muda o resultado',
             tmp_dias_em_atraso(DATE '2026-03-09', TIMESTAMP '2026-03-10 23:59:59') = 1);
    conferir('U05 vencimento NULL devolve NULL (decisão documentada)',
             tmp_dias_em_atraso(NULL, DATE '2026-03-10') IS NULL);

    -- Relatório: o conjunto obtido tem de ser IGUAL ao esperado. MINUS nos dois
    -- sentidos: linhas que sobram E linhas que faltam. Um sentido só deixa passar metade.
    SELECT COUNT(*) INTO v_qtd FROM (
        (SELECT id_cliente, valor FROM tmp_vw_vendas_cliente_ano WHERE ano = 2025
         MINUS
         SELECT id_cliente, valor FROM (
             SELECT  1 id_cliente,  4403    valor FROM dual UNION ALL
             SELECT  2,  9964.18 FROM dual UNION ALL
             SELECT  3, 21439.94 FROM dual UNION ALL
             SELECT  4,   139.7  FROM dual UNION ALL
             SELECT  5,   379    FROM dual UNION ALL
             SELECT  6,  4371.11 FROM dual UNION ALL
             SELECT  7,   988.9  FROM dual UNION ALL
             SELECT  9,   379.7  FROM dual UNION ALL
             SELECT 10, 43248.7  FROM dual))
        UNION ALL
        (SELECT id_cliente, valor FROM (
             SELECT  1 id_cliente,  4403    valor FROM dual UNION ALL
             SELECT  2,  9964.18 FROM dual UNION ALL
             SELECT  3, 21439.94 FROM dual UNION ALL
             SELECT  4,   139.7  FROM dual UNION ALL
             SELECT  5,   379    FROM dual UNION ALL
             SELECT  6,  4371.11 FROM dual UNION ALL
             SELECT  7,   988.9  FROM dual UNION ALL
             SELECT  9,   379.7  FROM dual UNION ALL
             SELECT 10, 43248.7  FROM dual)
         MINUS
         SELECT id_cliente, valor FROM tmp_vw_vendas_cliente_ano WHERE ano = 2025));
    conferir('R01 vendas por cliente em 2025 = conjunto esperado (sem sobra nem falta)', v_qtd = 0);

    -- Integração com dados, isolada por SAVEPOINT: o teste altera e desfaz.
    SAVEPOINT sp_teste;
    UPDATE pedidos SET status = 'CANCELADO' WHERE id_pedido = 1001;
    SELECT valor INTO v_qtd FROM tmp_vw_vendas_cliente_ano WHERE id_cliente = 1 AND ano = 2025;
    conferir('I01 pedido cancelado sai do relatório (4403 - 1045,5 = 3357,5)', v_qtd = 3357.5);
    ROLLBACK TO sp_teste;
    SELECT valor INTO v_qtd FROM tmp_vw_vendas_cliente_ano WHERE id_cliente = 1 AND ano = 2025;
    conferir('I02 depois do ROLLBACK TO, o dado voltou', v_qtd = 4403);

    -- Orçamento de trabalho: a consulta do relatório não pode passar de N leituras
    -- lógicas. Mais estável que tempo; um salto indica plano que mudou. O limite
    -- (aqui folgado) é calibrado medindo antes.
    v_antes := leituras;
    SELECT COUNT(*) INTO v_qtd FROM tmp_vw_vendas_cliente_ano;
    v_depois := leituras;
    DBMS_OUTPUT.PUT_LINE('        (leituras lógicas da consulta: ' || (v_depois - v_antes) || ')');
    conferir('P01 relatório completo em menos de 500 leituras lógicas', v_depois - v_antes < 500);

    DBMS_OUTPUT.PUT_LINE(v_total - v_falhas || ' de ' || v_total || ' testes passaram');
END;
/

-- -----------------------------------------------------------------------------
-- 3. Por que os dois sentidos: o obtido tem tudo o que se esperava e UMA LINHA A
--    MAIS. O teste "esperado MINUS obtido = 0" passa e esconde o erro; só o sentido
--    "obtido MINUS esperado" o encontra.
-- -----------------------------------------------------------------------------
-- Esperado: so_esperado_menos_obtido = 0 (parece certo) e so_obtido_menos_esperado = 1
WITH obtido AS (
    SELECT 1 id, 10 v FROM dual UNION ALL SELECT 2, 20 FROM dual UNION ALL SELECT 3, 30 FROM dual
), esperado AS (
    SELECT 1 id, 10 v FROM dual UNION ALL SELECT 2, 20 FROM dual
)
SELECT (SELECT COUNT(*) FROM (SELECT * FROM esperado MINUS SELECT * FROM obtido)) AS so_esperado_menos_obtido,
       (SELECT COUNT(*) FROM (SELECT * FROM obtido MINUS SELECT * FROM esperado)) AS so_obtido_menos_esperado
  FROM dual;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
ROLLBACK;
DROP VIEW tmp_vw_vendas_cliente_ano;
DROP FUNCTION tmp_dias_em_atraso;
