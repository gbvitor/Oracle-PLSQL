-- =============================================================================
-- Tópico : REGEXP_LIKE
-- Seção  : 03-expressoes-e-condicoes
-- Versão : 19c
-- Requer : schema de exemplo (00-ambiente)
-- =============================================================================

-- 1. Alternativa: nomes que terminam com Ltda, ME ou SA.
-- Esperado: 7 (1, 2, 3, 6, 8, 10, 11: exatamente as pessoas jurídicas)
SELECT id_cliente, nome, tipo_pessoa
  FROM clientes
 WHERE REGEXP_LIKE(nome, ' (Ltda|ME|SA)$')
 ORDER BY id_cliente;

-- 2. Ignorando maiúsculas com o parâmetro 'i'.
-- Esperado: 0 | 1
SELECT (SELECT COUNT(*) FROM clientes WHERE REGEXP_LIKE(nome, '^papel'))      AS sensivel,
       (SELECT COUNT(*) FROM clientes WHERE REGEXP_LIKE(nome, '^papel', 'i')) AS com_i
  FROM dual;

-- 3. Validação de formato: documento com 11 ou 14 dígitos, nada mais.
-- Esperado: 0 inválidos
SELECT id_cliente, documento
  FROM clientes
 WHERE NOT REGEXP_LIKE(documento, '^([0-9]{11}|[0-9]{14})$');

-- 4. Âncoras importam: sem ^ e $, 14 dígitos também casam com {11}.
-- Esperado: 12 | 5
SELECT (SELECT COUNT(*) FROM clientes WHERE REGEXP_LIKE(documento, '[0-9]{11}'))   AS sem_ancora,
       (SELECT COUNT(*) FROM clientes WHERE REGEXP_LIKE(documento, '^[0-9]{11}$')) AS com_ancora
  FROM dual;

-- 5. Coerência entre tipo de pessoa e tamanho do documento.
-- Esperado: nenhuma linha
SELECT id_cliente, tipo_pessoa, documento
  FROM clientes
 WHERE (tipo_pessoa = 'F' AND NOT REGEXP_LIKE(documento, '^[0-9]{11}$'))
    OR (tipo_pessoa = 'J' AND NOT REGEXP_LIKE(documento, '^[0-9]{14}$'));

-- 6. E-mail com estrutura mínima: algo@algo.algo, sem espaço.
--    Lista de teste com casos válidos e inválidos.
WITH emails AS (
    SELECT 'ana.ribeiro@empresa.example' AS email FROM dual UNION ALL
    SELECT 'sem-arroba.example'                  FROM dual UNION ALL
    SELECT 'com espaco@empresa.example'          FROM dual UNION ALL
    SELECT 'ponto@semdominio'                    FROM dual UNION ALL
    SELECT 'ok@sub.dominio.example'              FROM dual
)
SELECT email,
       CASE WHEN REGEXP_LIKE(email, '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$')
            THEN 'valido' ELSE 'invalido' END AS situacao
  FROM emails;
-- válidos: o 1o e o 5o

-- 7. Auditoria dos e-mails cadastrados com o mesmo padrão.
-- Esperado: nenhuma linha (os nulos ficam de fora: REGEXP_LIKE de NULL é UNKNOWN)
SELECT id_cliente, email
  FROM clientes
 WHERE email IS NOT NULL
   AND NOT REGEXP_LIKE(email, '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$');

-- 8. REGEXP_LIKE em CHECK: a regra passa a ser garantida pelo banco.
--    Armadilha: a FAIXA [A-Z] segue o NLS_SORT da sessão. Com ordenação
--    linguística (WEST_EUROPEAN é o padrão quando o NLS_LANG do cliente é
--    BRAZILIAN PORTUGUESE), a faixa inclui minúsculas e letras acentuadas,
--    mesmo com o parâmetro 'c'. Testado no 21c XE e no 26ai Free.
ALTER SESSION SET NLS_SORT = WEST_EUROPEAN;

-- Esperado: aceita | aceita
SELECT CASE WHEN REGEXP_LIKE('sp', '^[A-Z]{2}$')      THEN 'aceita' ELSE 'recusa' END AS faixa,
       CASE WHEN REGEXP_LIKE('sp', '^[A-Z]{2}$', 'c') THEN 'aceita' ELSE 'recusa' END AS faixa_com_c
  FROM dual;

-- Lista explícita de caracteres não depende da ordenação.
-- Esperado: recusa | aceita
SELECT CASE WHEN REGEXP_LIKE('sp', '^[ABCDEFGHIJKLMNOPQRSTUVWXYZ]{2}$') THEN 'aceita' ELSE 'recusa' END AS minuscula,
       CASE WHEN REGEXP_LIKE('SP', '^[ABCDEFGHIJKLMNOPQRSTUVWXYZ]{2}$') THEN 'aceita' ELSE 'recusa' END AS maiuscula
  FROM dual;

ALTER TABLE clientes ADD CONSTRAINT tmp_ck_clientes_uf
    CHECK (REGEXP_LIKE(uf, '^[ABCDEFGHIJKLMNOPQRSTUVWXYZ]{2}$'));

-- Esperado: ORA-02290 (restrição de verificação violada), mesmo com NLS_SORT linguístico
UPDATE clientes SET uf = 'sp' WHERE id_cliente = 1;

-- ROLLBACK antes da DDL: se o UPDATE acima não tivesse falhado, o DROP abaixo
-- (DDL, commit implícito) confirmaria a alteração no schema de exemplo.
ROLLBACK;
ALTER TABLE clientes DROP CONSTRAINT tmp_ck_clientes_uf;
ALTER SESSION SET NLS_SORT = BINARY;
