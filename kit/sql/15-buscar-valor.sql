-- =============================================================================
-- Kit    : Em que tabela e coluna está gravado este valor? Busca de um valor em
--          todas as colunas de texto (e de número, se o valor for numérico)
-- Seção  : kit/sql
-- Versão : 19c (VALIDATE_CONVERSION exige 12.2+)
-- Requer : ALL_TAB_COLUMNS, ALL_TABLES e SELECT nas tabelas pesquisadas
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Somente leitura (só executa SELECT COUNT). Parâmetros:
--   :valor       valor procurado
--   :dono        schema (padrão: usuário conectado)
--   :modo        IGUAL (padrão; usa índice quando existe) ou CONTEM (LIKE '%valor%',
--                lê a tabela inteira; muito mais caro)
--   :max_linhas  pula tabelas com mais linhas que isto pelas estatísticas
--                (padrão: 1.000.000); as puladas são listadas no fim
-- Colunas CHAR são comparadas sem completar com espaços: em CHAR(10), 'ABC'
-- não casa com 'ABC       ' no modo IGUAL; use CONTEM nesse caso.
-- Uso típico: um número de documento aparece na tela do sistema e ninguém sabe
-- em que tabela ele fica. Rode em homologação ou fora do pico: são várias
-- consultas por tabela.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF

VARIABLE valor      VARCHAR2(4000)
VARIABLE dono       VARCHAR2(128)
VARIABLE modo       VARCHAR2(10)
VARIABLE max_linhas NUMBER
EXEC :valor := '10000000000103'
EXEC :dono := USER
EXEC :modo := 'IGUAL'
EXEC :max_linhas := 1000000

-- Esperado (schema de exemplo, valor '10000000000103'): CLIENTES.DOCUMENTO com 1 linha.
-- Como o valor é numérico, colunas NUMBER também são pesquisadas (sem achado aqui).
DECLARE
    v_valor    VARCHAR2(4000) := :valor;
    v_dono     VARCHAR2(128)  := NVL(UPPER(:dono), USER);
    -- Flags em VARCHAR2, não BOOLEAN: até o 21c, variável BOOLEAN não pode ser
    -- usada dentro de SQL (no 21c: ORA-06550 com ORA-00920); o 23ai passou a aceitar.
    v_contem   VARCHAR2(1)    := CASE WHEN NVL(UPPER(:modo), 'IGUAL') = 'CONTEM' THEN 'S' ELSE 'N' END;
    v_max      NUMBER         := NVL(:max_linhas, 1000000);
    v_numerico VARCHAR2(1);
    v_sql      VARCHAR2(1000);
    v_qtd      NUMBER;
    v_achados  PLS_INTEGER    := 0;
    v_puladas  VARCHAR2(32767);
BEGIN
    IF v_valor IS NULL THEN
        RAISE_APPLICATION_ERROR(-20001, 'Informe :valor');
    END IF;
    SELECT VALIDATE_CONVERSION(v_valor AS NUMBER) INTO v_qtd FROM dual;
    v_numerico := CASE WHEN v_qtd = 1 THEN 'S' ELSE 'N' END;
    FOR c IN (SELECT c.table_name, c.column_name, c.data_type, t.num_rows
                FROM all_tab_columns c
                JOIN all_tables t
                  ON t.owner = c.owner
                 AND t.table_name = c.table_name
               WHERE c.owner = v_dono
                 AND t.temporary = 'N'
                 AND t.nested = 'NO'
                 AND t.table_name NOT LIKE 'BIN$%'
                 AND (c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR')
                      OR (c.data_type = 'NUMBER' AND v_numerico = 'S' AND v_contem = 'N'))
               ORDER BY c.table_name, c.column_id) LOOP
        IF c.num_rows > v_max THEN
            IF v_puladas IS NULL OR INSTR(v_puladas, c.table_name || ' ') = 0 THEN
                v_puladas := v_puladas || c.table_name || ' ';
            END IF;
            CONTINUE;
        END IF;
        v_sql := 'SELECT COUNT(*) FROM '
              || DBMS_ASSERT.ENQUOTE_NAME(v_dono, FALSE) || '.'
              || DBMS_ASSERT.ENQUOTE_NAME(c.table_name, FALSE)
              || ' WHERE ' || DBMS_ASSERT.ENQUOTE_NAME(c.column_name, FALSE)
              || CASE
                     WHEN c.data_type = 'NUMBER' THEN ' = TO_NUMBER(:v)'
                     WHEN v_contem = 'S'         THEN ' LIKE ''%'' || :v || ''%'''
                     ELSE ' = :v'
                 END;
        BEGIN
            EXECUTE IMMEDIATE v_sql INTO v_qtd USING v_valor;
            IF v_qtd > 0 THEN
                v_achados := v_achados + 1;
                DBMS_OUTPUT.PUT_LINE(RPAD(c.table_name || '.' || c.column_name, 60)
                                     || LPAD(v_qtd, 10) || ' linha(s)');
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                DBMS_OUTPUT.PUT_LINE('erro em ' || c.table_name || '.' || c.column_name
                                     || ': ' || SQLERRM);
        END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(v_achados || ' coluna(s) com o valor.');
    IF v_puladas IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE('Puladas por tamanho: ' || v_puladas);
    END IF;
END;
/

SET FEEDBACK ON
