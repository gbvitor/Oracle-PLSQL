-- SQL*Loader: carga de precos.csv em tmp_stg_precos (ver README.md desta pasta)
-- WHEN manda a linha de controle (codigo 0) para o discard file; erro de conversão vai para o bad file.
-- Expressão SQL na coluna (preco) é aceita aqui, mas NÃO na external table (ORACLE_LOADER).
OPTIONS (SKIP=1, ERRORS=100)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE 'precos.csv'
BADFILE 'precos.bad'
DISCARDFILE 'precos.dsc'
APPEND
INTO TABLE tmp_stg_precos
WHEN (codigo != '0')
FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
( codigo,
  descricao,
  preco    "TO_NUMBER(:preco, '999999D99', 'NLS_NUMERIC_CHARACTERS='',.''')",
  vigencia DATE "DD/MM/YYYY",
  carregado_em SYSDATE
)
