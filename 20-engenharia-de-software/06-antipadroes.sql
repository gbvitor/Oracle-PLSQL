-- =============================================================================
-- Tópico : Antipadrões medidos — linha a linha × conjunto, COMMIT no laço,
--          COUNT(*) para saber se existe, função sobre coluna indexada,
--          WHEN OTHERS THEN NULL deixando dado pela metade
-- Seção  : 20-engenharia-de-software
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente); SELECT ANY DICTIONARY (V$MYSTAT);
--          cerca de 5 MB na cota
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Os números de tempo variam com a máquina; o que importa é a ORDEM DE GRANDEZA
-- entre as variantes. Leituras lógicas variam bem menos.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100

-- Tabela de trabalho: 20.000 movimentos, data com hora, coluna sem índice.
CREATE TABLE tmp_movimentos AS
SELECT LEVEL                                        AS id_movimento,
       MOD(LEVEL, 50) + 1                           AS id_produto,
       DATE '2026-01-01' + MOD(LEVEL, 300) + MOD(LEVEL, 24) / 24 AS data_mov,
       MOD(LEVEL * 7, 100) + 1                      AS quantidade,
       CAST('N' AS CHAR(1))                         AS processado,
       RPAD('obs', 40, '.')                         AS observacao
  FROM dual CONNECT BY LEVEL <= 20000;

ALTER TABLE tmp_movimentos ADD CONSTRAINT pk_tmp_movimentos PRIMARY KEY (id_movimento);
CREATE INDEX tmp_ix_mov_data ON tmp_movimentos (data_mov);
EXEC DBMS_STATS.GATHER_TABLE_STATS(USER, 'TMP_MOVIMENTOS')

CREATE OR REPLACE FUNCTION tmp_leituras RETURN NUMBER IS
    v NUMBER;
BEGIN
    SELECT m.value INTO v FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
     WHERE n.name = 'session logical reads';
    RETURN v;
END tmp_leituras;
/

-- -----------------------------------------------------------------------------
-- A1. Linha a linha ("slow by slow") × um comando de conjunto.
--     A2. O mesmo laço com COMMIT a cada linha.
-- -----------------------------------------------------------------------------
-- Esperado: cada variante marca 20000 linhas. O conjunto lê de 3 a 100 vezes menos
-- blocos que o laço; o laço com COMMIT por linha é o que mais lê e o mais lento.
-- Tempos em centésimos (cs) oscilam entre execuções (no laboratório, numa das
-- rodadas no 21c XE o UPDATE de conjunto chegou a levar mais que o laço); repita
-- e olhe as leituras lógicas, que são o sinal estável.
DECLARE
    v_t0 PLS_INTEGER; v_l0 NUMBER; v_n PLS_INTEGER;

    PROCEDURE medir (p_nome IN VARCHAR2) IS
    BEGIN
        DBMS_OUTPUT.PUT_LINE(RPAD(p_nome, 34) || LPAD(v_n, 6) || ' linhas  '
            || LPAD(DBMS_UTILITY.GET_TIME - v_t0, 5) || ' cs  '
            || LPAD(tmp_leituras - v_l0, 8) || ' leituras lógicas');
    END medir;
BEGIN
    -- Laço: um UPDATE por linha, dirigido por cursor.
    v_t0 := DBMS_UTILITY.GET_TIME; v_l0 := tmp_leituras; v_n := 0;
    FOR r IN (SELECT id_movimento FROM tmp_movimentos) LOOP
        UPDATE tmp_movimentos SET processado = 'S' WHERE id_movimento = r.id_movimento;
        v_n := v_n + 1;
    END LOOP;
    medir('A1 laço, um UPDATE por linha');
    ROLLBACK;

    -- Conjunto: um UPDATE.
    v_t0 := DBMS_UTILITY.GET_TIME; v_l0 := tmp_leituras;
    UPDATE tmp_movimentos SET processado = 'S';
    v_n := SQL%ROWCOUNT;
    medir('A1 conjunto, um UPDATE');
    ROLLBACK;

    -- Laço com COMMIT por linha: cada COMMIT espera a gravação do redo em disco.
    v_t0 := DBMS_UTILITY.GET_TIME; v_l0 := tmp_leituras; v_n := 0;
    FOR r IN (SELECT id_movimento FROM tmp_movimentos) LOOP
        UPDATE tmp_movimentos SET processado = 'S' WHERE id_movimento = r.id_movimento;
        COMMIT;
        v_n := v_n + 1;
    END LOOP;
    medir('A2 laço com COMMIT por linha');
    UPDATE tmp_movimentos SET processado = 'N';
    COMMIT;
END;
/

-- -----------------------------------------------------------------------------
-- A3. COUNT(*) para saber se existe. COUNT lê tudo que casa; EXISTS para na primeira.
-- -----------------------------------------------------------------------------
-- Esperado: as duas respostas "sim"; COUNT com muito mais leituras que EXISTS
-- (coluna id_produto sem índice: COUNT varre a tabela toda; EXISTS para cedo)
DECLARE
    v_l0 NUMBER; v_qtd NUMBER; v_existe NUMBER;
BEGIN
    v_l0 := tmp_leituras;
    SELECT COUNT(*) INTO v_qtd FROM tmp_movimentos WHERE id_produto = 7;
    DBMS_OUTPUT.PUT_LINE('A3 COUNT(*) > 0 ........ ' || CASE WHEN v_qtd > 0 THEN 'sim' END
                         || ', ' || (tmp_leituras - v_l0) || ' leituras');

    v_l0 := tmp_leituras;
    SELECT COUNT(*) INTO v_existe FROM dual
     WHERE EXISTS (SELECT 1 FROM tmp_movimentos WHERE id_produto = 7);
    DBMS_OUTPUT.PUT_LINE('A3 EXISTS .............. ' || CASE WHEN v_existe = 1 THEN 'sim' END
                         || ', ' || (tmp_leituras - v_l0) || ' leituras');
END;
/

-- -----------------------------------------------------------------------------
-- A4. Função sobre coluna indexada: TRUNC(data_mov) = dia impede o índice comum.
--     A faixa [dia, dia + 1) usa o índice e dá o mesmo resultado.
-- -----------------------------------------------------------------------------
-- Esperado: TABLE ACCESS FULL
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM tmp_movimentos WHERE TRUNC(data_mov) = DATE '2026-03-15';
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC'));

-- Esperado: INDEX RANGE SCAN em TMP_IX_MOV_DATA
EXPLAIN PLAN FOR
SELECT COUNT(*) FROM tmp_movimentos
 WHERE data_mov >= DATE '2026-03-15' AND data_mov < DATE '2026-03-15' + 1;
SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY(format => 'BASIC'));

-- Mesma resposta nas duas formas. Esperado: dois números iguais
SELECT (SELECT COUNT(*) FROM tmp_movimentos WHERE TRUNC(data_mov) = DATE '2026-03-15') AS com_trunc,
       (SELECT COUNT(*) FROM tmp_movimentos
         WHERE data_mov >= DATE '2026-03-15' AND data_mov < DATE '2026-03-15' + 1)  AS com_faixa
  FROM dual;

-- -----------------------------------------------------------------------------
-- A5. WHEN OTHERS THEN NULL: o lote "termina bem" com dado pela metade.
-- -----------------------------------------------------------------------------
-- Esperado: NENHUMA saída e nenhum erro: o bloco "terminou bem"
-- (o ORA-12899 da linha 50 foi engolido pelo WHEN OTHERS THEN NULL)
DECLARE
    v_alteradas NUMBER;
BEGIN
    BEGIN
        FOR r IN (SELECT id_movimento FROM tmp_movimentos WHERE id_movimento <= 100 ORDER BY 1) LOOP
            -- A linha 50 viola o tamanho da coluna (CHAR(1)): ORA-12899, engolido.
            UPDATE tmp_movimentos
               SET processado = CASE WHEN r.id_movimento = 50 THEN 'SIM' ELSE 'S' END
             WHERE id_movimento = r.id_movimento;
        END LOOP;
        DBMS_OUTPUT.PUT_LINE('A5 lote concluído (aparentemente)');
    END;
    SELECT COUNT(*) INTO v_alteradas FROM tmp_movimentos WHERE processado = 'S';
    DBMS_OUTPUT.PUT_LINE('A5 sem tratamento: nunca chega aqui');
EXCEPTION
    WHEN OTHERS THEN NULL;
END;
/

-- O bloco acima parou na linha 50 e o erro sumiu: 49 linhas alteradas ficaram
-- PENDENTES na transação, e um COMMIT de qualquer código depois as gravaria.
-- Esperado: 49
SELECT COUNT(*) AS pendentes_na_transacao FROM tmp_movimentos WHERE processado = 'S';
ROLLBACK;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP FUNCTION tmp_leituras;
DROP TABLE tmp_movimentos PURGE;
