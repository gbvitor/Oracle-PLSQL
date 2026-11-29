-- =============================================================================
-- Playbook: 01 — Estrutura desconhecida: achar tabela por valor, coluna por
--           nome ou comentário, e o código que grava numa tabela
-- Seção   : playbooks
-- Versão  : 19c (VALIDATE_CONVERSION exige 12.2+)
-- Requer  : schema de exemplo (00-ambiente); SELECT_CATALOG_ROLE para a parte 4
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Tudo aqui é leitura, exceto os objetos tmp_pb01_ da parte 3, criados para
-- simular "código desconhecido" e removidos no fim.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN owner        FORMAT A12
COLUMN table_name   FORMAT A16
COLUMN column_name  FORMAT A18
COLUMN data_type    FORMAT A10
COLUMN origem       FORMAT A10
COLUMN texto        FORMAT A60 TRUNCATED
COLUMN name         FORMAT A22
COLUMN type         FORMAT A10

-- Parâmetros da investigação. Troque os valores; nada é pedido interativamente.
VARIABLE dono          VARCHAR2(128)
VARIABLE valor         VARCHAR2(200)
VARIABLE padrao        VARCHAR2(100)
VARIABLE limite_linhas NUMBER
EXEC :dono := USER
EXEC :valor := 'Tech Solucoes'
EXEC :padrao := 'VEND'
EXEC :limite_linhas := 1000000

-- -----------------------------------------------------------------------------
-- 1. Achar a tabela por um valor visto na tela.
--    Varre as colunas de texto (e as numéricas, se o valor for número) das
--    tabelas do dono, com três proteções:
--      - nomes passam por DBMS_ASSERT.ENQUOTE_NAME (sem injeção pelo dicionário);
--      - o valor vai como bind, nunca concatenado;
--      - tabelas com mais de :limite_linhas (estatística) ficam de fora e são
--        listadas, para decidir depois se vale a varredura.
--    Para em ROWNUM = 1 por coluna: só interessa saber ONDE o valor aparece.
-- Esperado (com 'Tech Solucoes'): ACHADO CLIENTES.NOME
-- -----------------------------------------------------------------------------
DECLARE
    v_sql      VARCHAR2(1000);
    v_achou    PLS_INTEGER;
    -- 1 se o valor também é número. NUMBER e não BOOLEAN: BOOLEAN dentro de SQL
    -- só existe a partir do 23ai, e a variável é usada no WHERE do cursor.
    v_numero   PLS_INTEGER := VALIDATE_CONVERSION(:valor AS NUMBER);
    v_varridas PLS_INTEGER := 0;
BEGIN
    FOR c IN (SELECT tc.owner, tc.table_name, tc.column_name, tc.data_type, t.num_rows
                FROM all_tab_columns tc
                JOIN all_tables t ON t.owner = tc.owner AND t.table_name = tc.table_name
               WHERE tc.owner = :dono
                 AND tc.table_name NOT LIKE 'TMP%'
                 AND (tc.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR')
                      OR (v_numero = 1 AND tc.data_type = 'NUMBER'))
               ORDER BY tc.table_name, tc.column_id)
    LOOP
        IF c.num_rows > :limite_linhas THEN
            DBMS_OUTPUT.PUT_LINE('PULADA ' || c.table_name || '.' || c.column_name
                                 || ' (' || c.num_rows || ' linhas pela estatística)');
            CONTINUE;
        END IF;

        v_sql := 'SELECT COUNT(*) FROM '
              || DBMS_ASSERT.ENQUOTE_NAME(c.owner, FALSE) || '.'
              || DBMS_ASSERT.ENQUOTE_NAME(c.table_name, FALSE)
              || ' WHERE '
              || CASE WHEN c.data_type = 'NUMBER'
                      THEN DBMS_ASSERT.ENQUOTE_NAME(c.column_name, FALSE) || ' = TO_NUMBER(:v)'
                      ELSE 'UPPER(' || DBMS_ASSERT.ENQUOTE_NAME(c.column_name, FALSE)
                           || ') LIKE ''%'' || UPPER(:v) || ''%'''
                 END
              || ' AND ROWNUM = 1';
        EXECUTE IMMEDIATE v_sql INTO v_achou USING :valor;
        v_varridas := v_varridas + 1;
        IF v_achou > 0 THEN
            DBMS_OUTPUT.PUT_LINE('ACHADO ' || c.table_name || '.' || c.column_name);
        END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(v_varridas || ' colunas varridas');
END;
/

-- O mesmo com um número: o id de pedido 1002 aparece em PEDIDOS e ITENS_PEDIDO.
-- Esperado: ACHADO ITENS_PEDIDO.ID_PEDIDO e ACHADO PEDIDOS.ID_PEDIDO
EXEC :valor := '1002'
DECLARE
    v_achou PLS_INTEGER;
BEGIN
    FOR c IN (SELECT owner, table_name, column_name
                FROM all_tab_columns
               WHERE owner = :dono AND data_type = 'NUMBER' AND table_name NOT LIKE 'TMP%'
               ORDER BY table_name, column_id)
    LOOP
        EXECUTE IMMEDIATE
            'SELECT COUNT(*) FROM ' || DBMS_ASSERT.ENQUOTE_NAME(c.owner, FALSE) || '.'
            || DBMS_ASSERT.ENQUOTE_NAME(c.table_name, FALSE) || ' WHERE '
            || DBMS_ASSERT.ENQUOTE_NAME(c.column_name, FALSE) || ' = TO_NUMBER(:v) AND ROWNUM = 1'
            INTO v_achou USING :valor;
        IF v_achou > 0 THEN
            DBMS_OUTPUT.PUT_LINE('ACHADO ' || c.table_name || '.' || c.column_name);
        END IF;
    END LOOP;
END;
/

-- -----------------------------------------------------------------------------
-- 2. Achar colunas pelo nome OU pelo comentário.
--    Em sistema legado o nome da coluna pode ser sigla (CODPARC, VLRDESC); o
--    comentário, quando existe, costuma ter a palavra do negócio.
-- Esperado (com 'VEND'): PEDIDOS.ID_VENDEDOR pelo NOME e pelo COMENTARIO, e
-- FUNCIONARIOS.PCT_COMISSAO só pelo COMENTARIO ("comissao sobre vendas"): o nome
-- da coluna não tem a palavra procurada.
-- -----------------------------------------------------------------------------
SELECT tc.table_name, tc.column_name, tc.data_type, 'NOME' AS origem, cc.comments AS texto
  FROM all_tab_columns tc
  LEFT JOIN all_col_comments cc
    ON cc.owner = tc.owner AND cc.table_name = tc.table_name AND cc.column_name = tc.column_name
 WHERE tc.owner = :dono
   AND tc.column_name LIKE '%' || UPPER(:padrao) || '%'
UNION
SELECT cc.table_name, cc.column_name, tc.data_type, 'COMENTARIO', cc.comments
  FROM all_col_comments cc
  JOIN all_tab_columns tc
    ON tc.owner = cc.owner AND tc.table_name = cc.table_name AND tc.column_name = cc.column_name
 WHERE cc.owner = :dono
   AND UPPER(cc.comments) LIKE '%' || UPPER(:padrao) || '%'
 ORDER BY 1, 2;

-- -----------------------------------------------------------------------------
-- 3. Quem grava nesta tabela? Simulação: uma tabela, uma procedure que grava
--    nela com SQL estático, outra que grava com SQL dinâmico e um trigger.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb01_log (
    id_log    NUMBER GENERATED ALWAYS AS IDENTITY,
    momento   DATE DEFAULT SYSDATE,
    mensagem  VARCHAR2(200)
);

CREATE OR REPLACE PROCEDURE tmp_pb01_registrar (p_msg IN VARCHAR2) IS
BEGIN
    INSERT INTO tmp_pb01_log (mensagem) VALUES (p_msg);
END;
/

CREATE OR REPLACE PROCEDURE tmp_pb01_registrar_dinamico (p_msg IN VARCHAR2) IS
BEGIN
    EXECUTE IMMEDIATE 'insert into TMP_PB01_LOG (mensagem) values (:m)' USING p_msg;
END;
/

CREATE OR REPLACE PROCEDURE tmp_pb01_consultar IS
    v NUMBER;
BEGIN
    SELECT COUNT(*) INTO v FROM tmp_pb01_log;
END;
/

-- 3a. Dependências: quem REFERENCIA a tabela (lê ou grava, o dicionário não distingue).
-- Esperado: TMP_PB01_REGISTRAR e TMP_PB01_CONSULTAR. A versão dinâmica NÃO aparece.
SELECT name, type, referenced_type
  FROM all_dependencies
 WHERE referenced_owner = :dono
   AND referenced_name  = 'TMP_PB01_LOG'
 ORDER BY name;

-- 3b. Fonte: quem tem comando de escrita citando a tabela, inclusive em texto
--     de SQL dinâmico. Pega o que a dependência perde; pode dar falso positivo
--     (comentário, string que nunca roda). Confirmar lendo o trecho.
-- Esperado: TMP_PB01_REGISTRAR (linha 3) e TMP_PB01_REGISTRAR_DINAMICO (linha 3)
SELECT name, type, line, TRIM(text) AS texto
  FROM all_source
 WHERE owner = :dono
   AND REGEXP_LIKE(text, '(insert\s+into|update|delete\s+from|merge\s+into)\s+("?\w+"?\.)?"?tmp_pb01_log', 'i')
 ORDER BY name, line;

-- 3c. Código de FORA do banco (aplicação Java, BeanShell, relatório, ETL) não
--     aparece em nenhuma visão de código. A pista que resta é o SQL que ele
--     executou e que ainda está na shared pool. Aqui, a "aplicação" é o
--     próprio SQL*Plus.
INSERT INTO tmp_pb01_log (mensagem) VALUES ('gravado pela aplicacao');
EXEC tmp_pb01_registrar_dinamico('gravado por SQL dinamico')

-- Esperado: o INSERT acima e o insert dinâmico, com module e quantidade de execuções.
-- Na shared pool o texto fica enquanto o cursor não for removido por falta de
-- memória: ausência aqui não prova que ninguém grava.
SELECT sql_id, module, executions, SUBSTR(sql_text, 1, 60) AS texto
  FROM v$sql
 WHERE UPPER(sql_text) LIKE 'INSERT INTO TMP_PB01_LOG%'
   AND parsing_schema_name = :dono
 ORDER BY last_active_time DESC;

ROLLBACK;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP PROCEDURE tmp_pb01_consultar;
DROP PROCEDURE tmp_pb01_registrar_dinamico;
DROP PROCEDURE tmp_pb01_registrar;
DROP TABLE tmp_pb01_log PURGE;
