-- =============================================================================
-- Tópico : Carga de arquivos — external table (ORACLE_LOADER) tipada e "crua",
--          bad file e log, validação em SQL, inline external table
-- Seção  : 19-automacao-e-dados
-- Versão : 19c (inline external table exige 18c+; EXTERNAL MODIFY exige 12.2+;
--          VALIDATE_CONVERSION exige 12.2+)
-- Requer : schema de exemplo; DIRECTORY dir_carga com READ e WRITE
--          (00-preparar-dba.sql). Não funciona no FreeSQL.
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- O arquivo é criado pelo próprio script com UTL_FILE, no servidor do banco,
-- para o exemplo não depender de copiar nada. Em produção, o arquivo chega
-- por outro processo (SFTP, compartilhamento, aplicação).
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
COLUMN descricao    FORMAT A18
COLUMN preco_txt    FORMAT A10
COLUMN vigencia_txt FORMAT A12
COLUMN problema     FORMAT A16

-- 1. O arquivo: cabeçalho, campo com separador entre aspas, um preço inválido,
--    uma data inexistente (31/02) e vírgula decimal.
DECLARE
    f UTL_FILE.FILE_TYPE;
BEGIN
    f := UTL_FILE.FOPEN('DIR_CARGA', 'tmp_precos.csv', 'w');
    UTL_FILE.PUT_LINE(f, 'codigo;descricao;preco;vigencia');
    UTL_FILE.PUT_LINE(f, '1;Notebook 14;4599,90;01/12/2026');
    UTL_FILE.PUT_LINE(f, '2;"Mouse; sem fio";89,90;01/12/2026');
    UTL_FILE.PUT_LINE(f, '3;Teclado;abc;01/12/2026');
    UTL_FILE.PUT_LINE(f, '4;Monitor 24;1199,00;31/02/2026');
    UTL_FILE.PUT_LINE(f, '5;Cadeira;899,00;01/12/2026');
    UTL_FILE.FCLOSE(f);
END;
/

-- 2. External table TIPADA: o driver converte e rejeita o que não converte.
CREATE TABLE tmp_ext_precos (
    codigo    NUMBER(6),
    descricao VARCHAR2(100),
    preco     NUMBER(10,2),
    vigencia  DATE
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY dir_carga
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        BADFILE dir_carga:'tmp_precos.bad'
        LOGFILE dir_carga:'tmp_precos.log'
        FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        ( codigo,
          descricao,
          preco    CHAR(20),
          vigencia CHAR(10) DATE_FORMAT DATE MASK "DD/MM/YYYY" )
    )
    LOCATION ('tmp_precos.csv')
)
REJECT LIMIT UNLIMITED;

-- A sessão está com vírgula decimal (NLS_NUMERIC_CHARACTERS = ',.' no NLS_LANG
-- brasileiro), mas o driver NÃO usa o NLS da sessão para converter o número.
-- Esperado: não há linhas selecionadas (as 5 linhas rejeitadas, ORA-01722 no log)
SELECT * FROM tmp_ext_precos ORDER BY codigo;

-- O que foi rejeitado e por quê: bad file (a linha original) e log (o erro).
-- Esperado: 5 linhas BAD e mensagens ORA-01722 no LOG
DECLARE
    f UTL_FILE.FILE_TYPE;
    l VARCHAR2(4000);
BEGIN
    f := UTL_FILE.FOPEN('DIR_CARGA', 'tmp_precos.bad', 'r');
    LOOP
        BEGIN
            UTL_FILE.GET_LINE(f, l);
            DBMS_OUTPUT.PUT_LINE('BAD: ' || l);
        EXCEPTION
            WHEN NO_DATA_FOUND THEN EXIT;
        END;
    END LOOP;
    UTL_FILE.FCLOSE(f);

    f := UTL_FILE.FOPEN('DIR_CARGA', 'tmp_precos.log', 'r');
    LOOP
        BEGIN
            UTL_FILE.GET_LINE(f, l);
            IF l LIKE '%ORA-%' THEN
                DBMS_OUTPUT.PUT_LINE('LOG: ' || l);
            END IF;
        EXCEPTION
            WHEN NO_DATA_FOUND THEN EXIT;
        END;
    END LOOP;
    UTL_FILE.FCLOSE(f);
END;
/

-- 3. External table "CRUA": tudo texto. O driver só separa os campos; a
--    conversão e a validação ficam em SQL, onde dá para dizer o motivo de cada
--    rejeição e escolher a máscara e o NLS na chamada.
CREATE TABLE tmp_ext_precos_txt (
    codigo       VARCHAR2(20),
    descricao    VARCHAR2(200),
    preco_txt    VARCHAR2(40),
    vigencia_txt VARCHAR2(40)
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY dir_carga
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1
        NOBADFILE NOLOGFILE NODISCARDFILE
        FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        ( codigo CHAR(20), descricao CHAR(200), preco_txt CHAR(40), vigencia_txt CHAR(40) )
    )
    LOCATION ('tmp_precos.csv')
)
REJECT LIMIT UNLIMITED;

-- Esperado: 5 linhas; 3 com "preco invalido", 4 com "data invalida", as outras sem problema
SELECT codigo, descricao, preco_txt, vigencia_txt,
       CASE
           WHEN VALIDATE_CONVERSION(codigo AS NUMBER) = 0 THEN 'codigo invalido'
           WHEN VALIDATE_CONVERSION(preco_txt AS NUMBER, '999999D99',
                                    'NLS_NUMERIC_CHARACTERS = '',.''') = 0 THEN 'preco invalido'
           WHEN VALIDATE_CONVERSION(vigencia_txt AS DATE, 'DD/MM/YYYY') = 0 THEN 'data invalida'
       END AS problema
  FROM tmp_ext_precos_txt
 ORDER BY codigo;

-- A conversão das válidas, com máscara e NLS explícitos.
-- Esperado: 1 | 4599,9 ; 2 | 89,9 ; 5 | 899
SELECT TO_NUMBER(codigo) AS codigo,
       TO_NUMBER(preco_txt, '999999D99', 'NLS_NUMERIC_CHARACTERS = '',.''') AS preco,
       TO_DATE(vigencia_txt, 'DD/MM/YYYY') AS vigencia
  FROM tmp_ext_precos_txt
 WHERE VALIDATE_CONVERSION(preco_txt AS NUMBER, '999999D99', 'NLS_NUMERIC_CHARACTERS = '',.''') = 1
   AND VALIDATE_CONVERSION(vigencia_txt AS DATE, 'DD/MM/YYYY') = 1
 ORDER BY 1;

-- 4. EXTERNAL MODIFY [12.2+]: mesma definição, outro arquivo, só nesta consulta.
--    Útil quando o nome do arquivo muda a cada dia.
-- Esperado: 5
SELECT COUNT(*) AS linhas
  FROM tmp_ext_precos_txt EXTERNAL MODIFY (LOCATION ('tmp_precos.csv'));

-- 5. Inline external table [18c+]: sem CREATE TABLE, direto na consulta.
--    Bom para inspeção pontual de um arquivo; para carga recorrente, a tabela
--    criada é mais fácil de versionar e conceder.
-- Esperado: 1 Notebook 14 | 2 Mouse; sem fio
SELECT *
  FROM EXTERNAL (
        (codigo NUMBER(6), descricao VARCHAR2(100))
        TYPE ORACLE_LOADER
        DEFAULT DIRECTORY dir_carga
        ACCESS PARAMETERS (
            RECORDS DELIMITED BY NEWLINE SKIP 1 NOBADFILE NOLOGFILE
            FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
            (codigo CHAR(6), descricao CHAR(100)))
        LOCATION ('tmp_precos.csv')
        REJECT LIMIT UNLIMITED)
 WHERE codigo <= 2;

-- 6. Limpeza: tabelas e arquivos no servidor.
DROP TABLE tmp_ext_precos;
DROP TABLE tmp_ext_precos_txt;

BEGIN
    UTL_FILE.FREMOVE('DIR_CARGA', 'tmp_precos.csv');
    UTL_FILE.FREMOVE('DIR_CARGA', 'tmp_precos.bad');
    UTL_FILE.FREMOVE('DIR_CARGA', 'tmp_precos.log');
END;
/
