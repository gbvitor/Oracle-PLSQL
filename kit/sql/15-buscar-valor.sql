-- =============================================================================
-- Kit    : Busca limitada de um valor nas colunas de tabelas visíveis
-- Seção  : kit/sql
-- Versão : 19c (VALIDATE_CONVERSION exige 12.2+)
-- Requer : ALL_TAB_COLUMNS, ALL_TABLES e acesso de leitura aos objetos
-- Teste  : automatico
-- Erros esperados: nenhum
-- Validado: revisão dos limites pendente de execução integrada.
--
-- Somente leitura. Padrão: uma tabela do laboratório, até 10000 linhas por
-- consulta e 20 colunas. Para busca no schema visível inteiro, informe
-- :tabela = NULL e :todas = 'S' conscientemente.
-- NUM_ROWS é informativo; não autoriza ignorar o limite de leitura lógica.
-- Cada consulta agrega no máximo max_linhas + 1 linhas da tabela, antes de
-- testar o valor. Se ultrapassar o limite, a coluna é NÃO MEDIDA.
-- Isso limita linhas entregues à agregação, não I/O, CPU ou tempo de execução.
-- Sem ORDER BY: a seleção limitada não é amostra representativa.
-- IGUAL usa igualdade (CHAR/NCHAR: remove espaços finais da coluna).
-- CONTEM usa INSTR (texto literal, sem curingas LIKE); não pesquisa NUMBER.
-- Comparações e conversão numérica seguem a sessão/NLS. Sem garantia de
-- consistência entre consultas; ALL_ não garante visibilidade de todo o schema.
-- Não imprime os valores armazenados. Rode primeiro em ambiente não produtivo.
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET FEEDBACK OFF

VARIABLE valor       VARCHAR2(4000)
VARIABLE dono        VARCHAR2(128)
VARIABLE tabela      VARCHAR2(128)
VARIABLE todas       VARCHAR2(1)
VARIABLE modo        VARCHAR2(10)
VARIABLE max_linhas  NUMBER
VARIABLE max_colunas NUMBER
EXEC :valor := '10000000000103'
EXEC :dono := USER
EXEC :tabela := 'CLIENTES'
EXEC :todas := 'N'
EXEC :modo := 'IGUAL'
EXEC :max_linhas := 10000
EXEC :max_colunas := 20

-- Esperado no exemplo: CLIENTES.DOCUMENTO com 1 linha, sem omissões.
DECLARE
    v_valor     VARCHAR2(4000) := :valor;
    v_dono      VARCHAR2(128) := NVL(:dono, USER);
    v_tabela    VARCHAR2(128) := :tabela;
    v_todas     VARCHAR2(1) := NVL(UPPER(:todas), 'N');
    v_modo      VARCHAR2(10) := NVL(UPPER(:modo), 'IGUAL');
    v_max       NUMBER := NVL(:max_linhas, 10000);
    v_max_col   NUMBER := NVL(:max_colunas, 20);
    v_numerico  NUMBER;
    v_sql       VARCHAR2(4000);
    v_col       VARCHAR2(300);
    v_pred      VARCHAR2(1000);
    v_qtd       NUMBER;
    v_lidas     NUMBER;
    v_candidatas NUMBER := 0;
    v_tentadas  NUMBER := 0;
    v_medidas   NUMBER := 0;
    v_achados   NUMBER := 0;
    v_limite    NUMBER := 0;
    v_erros     NUMBER := 0;
    v_orcamento NUMBER := 0;

    FUNCTION identificador(p_nome VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
        RETURN DBMS_ASSERT.ENQUOTE_NAME('"' || REPLACE(p_nome, '"', '""') || '"', FALSE);
    END;
BEGIN
    IF v_valor IS NULL THEN
        RAISE_APPLICATION_ERROR(-20001, 'Informe :valor');
    END IF;
    IF v_todas NOT IN ('S', 'N') OR (v_tabela IS NULL AND v_todas <> 'S') THEN
        RAISE_APPLICATION_ERROR(-20002, 'Informe :tabela ou autorize :todas = S');
    END IF;
    IF v_modo NOT IN ('IGUAL', 'CONTEM') THEN
        RAISE_APPLICATION_ERROR(-20003, 'Modo invalido');
    END IF;
    IF v_max < 1 OR v_max > 1000000 OR v_max <> TRUNC(v_max)
        OR v_max_col < 1 OR v_max_col > 1000 OR v_max_col <> TRUNC(v_max_col) THEN
        RAISE_APPLICATION_ERROR(-20004, 'Limites invalidos: linhas 1..1000000, colunas 1..1000');
    END IF;
    SELECT VALIDATE_CONVERSION(v_valor AS NUMBER) INTO v_numerico FROM dual;
    FOR c IN (
        SELECT c.table_name, c.column_name, c.data_type
          FROM all_tab_columns c
          JOIN all_tables t ON t.owner = c.owner AND t.table_name = c.table_name
         WHERE c.owner = v_dono
           AND (v_tabela IS NULL OR c.table_name = v_tabela)
           AND t.temporary = 'N' AND t.nested = 'NO' AND t.dropped = 'NO'
           AND t.table_name NOT LIKE 'BIN$%'
           AND NOT EXISTS (SELECT 1 FROM all_external_tables e
                            WHERE e.owner = t.owner AND e.table_name = t.table_name)
           AND (c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR')
                OR (c.data_type = 'NUMBER' AND v_numerico = 1 AND v_modo = 'IGUAL'))
         ORDER BY c.table_name, c.column_id
    ) LOOP
        v_candidatas := v_candidatas + 1;
        IF v_tentadas >= v_max_col THEN
            v_orcamento := v_orcamento + 1;
            CONTINUE;
        END IF;
        v_tentadas := v_tentadas + 1;
        BEGIN
            v_col := identificador(c.column_name);
            -- O alias fixo evita colisão com nomes de coluna da tabela.
            v_pred := CASE
                WHEN c.data_type = 'NUMBER' THEN 'x = TO_NUMBER(:v)'
                WHEN v_modo = 'CONTEM' THEN 'INSTR(x, :v) > 0'
                WHEN c.data_type IN ('CHAR', 'NCHAR') THEN 'RTRIM(x) = :v'
                ELSE 'x = :v'
            END;
            v_sql := 'SELECT COUNT(*), NVL(SUM(CASE WHEN ' || v_pred
                  || ' THEN 1 ELSE 0 END),0) FROM (SELECT ' || v_col || ' AS x FROM '
                  || identificador(v_dono) || '.' || identificador(c.table_name)
                  || ' WHERE ROWNUM <= :lim)';
            EXECUTE IMMEDIATE v_sql INTO v_lidas, v_qtd USING v_valor, v_max + 1;
            IF v_lidas > v_max THEN
                v_limite := v_limite + 1;
                DBMS_OUTPUT.PUT_LINE('NAO_MEDIDA ' || c.table_name || '.' || c.column_name
                                     || ' motivo=LIMITE_LINHAS');
            ELSE
                v_medidas := v_medidas + 1;
                IF v_qtd > 0 THEN
                    v_achados := v_achados + 1;
                    DBMS_OUTPUT.PUT_LINE('ACHADO ' || c.table_name || '.' || c.column_name
                                         || ' linhas=' || v_qtd);
                END IF;
            END IF;
        EXCEPTION
            WHEN OTHERS THEN
                v_erros := v_erros + 1;
                DBMS_OUTPUT.PUT_LINE('NAO_MEDIDA ' || c.table_name || '.' || c.column_name
                                     || ' motivo=ERRO codigo=' || SQLCODE);
        END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('RESUMO candidatas=' || v_candidatas || ' tentadas=' || v_tentadas
                         || ' medidas=' || v_medidas || ' achados=' || v_achados
                         || ' limite_linhas=' || v_limite || ' limite_colunas=' || v_orcamento
                         || ' erros=' || v_erros);
    IF v_candidatas = 0 OR v_medidas <> v_candidatas THEN
        DBMS_OUTPUT.PUT_LINE('COBERTURA PARCIAL_OU_NAO_MEDIDA');
    ELSE
        DBMS_OUTPUT.PUT_LINE('COBERTURA CANDIDATAS_VISIVEIS_MEDIDAS');
    END IF;
    -- As falhas de leitura são relatadas com cobertura parcial; não confundir
    -- resultado parcial com inexistência do valor. O teste de integração verifica
    -- os contadores do caso nominal e de limites.
END;
/

SET FEEDBACK ON
