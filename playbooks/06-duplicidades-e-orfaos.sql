-- =============================================================================
-- Playbook: 06 — Duplicidades e registros órfãos: chave de negócio, isolar o
--           sobrevivente, medir impacto nas tabelas filhas, achar órfãos e
--           FK não declarada; correção com backup
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : schema de exemplo (00-ambiente)
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Copia clientes e pedidos para tmp_pb06_ sem as constraints (como num
-- sistema que não declara FK), planta duplicidades com formatação diferente
-- e pedidos órfãos, investiga e corrige.
-- =============================================================================

SET LINESIZE 200
COLUMN nome         FORMAT A28
COLUMN chave        FORMAT A16
COLUMN acao         FORMAT A12
COLUMN table_name   FORMAT A20
COLUMN column_name  FORMAT A16
COLUMN ids          FORMAT A12

CREATE TABLE tmp_pb06_clientes AS SELECT * FROM clientes;
CREATE TABLE tmp_pb06_pedidos  AS SELECT * FROM pedidos;
-- Coluna mais larga, como no sistema legado que aceita documento com máscara.
ALTER TABLE tmp_pb06_clientes MODIFY (documento VARCHAR2(20));

-- Duplicidades plantadas: o mesmo CNPJ com máscara, o mesmo CPF com espaço.
INSERT INTO tmp_pb06_clientes (id_cliente, nome, tipo_pessoa, documento, cidade, uf, data_cadastro, ativo)
VALUES (101, 'PAPELARIA CENTRAL LTDA', 'J', '10.000.000/0001-01', 'Sao Paulo', 'SP', DATE '2026-05-02', 'S');
INSERT INTO tmp_pb06_clientes (id_cliente, nome, tipo_pessoa, documento, cidade, uf, data_cadastro, ativo)
VALUES (102, 'Marcos A. Silva', 'F', ' 20000000001', 'Goiania', 'GO', DATE '2026-06-10', 'S');
-- Pedidos ligados aos duplicados, e dois órfãos (cliente que não existe).
INSERT INTO tmp_pb06_pedidos (id_pedido, id_cliente, data_pedido, status) VALUES (2001, 101, DATE '2026-06-01', 'ENTREGUE');
INSERT INTO tmp_pb06_pedidos (id_pedido, id_cliente, data_pedido, status) VALUES (2002, 102, DATE '2026-07-01', 'ABERTO');
INSERT INTO tmp_pb06_pedidos (id_pedido, id_cliente, data_pedido, status) VALUES (2003, 999, DATE '2026-07-15', 'ABERTO');
INSERT INTO tmp_pb06_pedidos (id_pedido, id_cliente, data_pedido, status) VALUES (2004, 998, DATE '2026-07-16', 'ABERTO');
COMMIT;

-- -----------------------------------------------------------------------------
-- 1. Definir a chave de negócio e normalizá-la. A UNIQUE de documento não pegou
--    nada porque o texto é diferente; o documento só com dígitos é o mesmo.
-- Esperado: 2 chaves duplicadas (10000000000101 e 20000000001), 2 linhas cada
-- -----------------------------------------------------------------------------
SELECT REGEXP_REPLACE(documento, '[^0-9]') AS chave, COUNT(*) AS linhas,
       LISTAGG(id_cliente, ', ') WITHIN GROUP (ORDER BY id_cliente) AS ids
  FROM tmp_pb06_clientes
 GROUP BY REGEXP_REPLACE(documento, '[^0-9]')
HAVING COUNT(*) > 1;

-- -----------------------------------------------------------------------------
-- 2. Isolar o sobrevivente de cada grupo com ROW_NUMBER e uma regra explícita:
--    o cadastro mais antigo fica. A regra é decisão de negócio; escreva-a.
-- Esperado: 1 e 4 MANTER; 101 e 102 ELIMINAR (sobrevivente 1 e 4)
-- -----------------------------------------------------------------------------
SELECT id_cliente, nome, data_cadastro,
       REGEXP_REPLACE(documento, '[^0-9]') AS chave,
       CASE WHEN rn = 1 THEN 'MANTER' ELSE 'ELIMINAR' END AS acao,
       sobrevivente
  FROM (SELECT c.*,
               ROW_NUMBER() OVER (PARTITION BY REGEXP_REPLACE(documento, '[^0-9]')
                                  ORDER BY data_cadastro, id_cliente) AS rn,
               FIRST_VALUE(id_cliente) OVER (PARTITION BY REGEXP_REPLACE(documento, '[^0-9]')
                                             ORDER BY data_cadastro, id_cliente) AS sobrevivente,
               COUNT(*) OVER (PARTITION BY REGEXP_REPLACE(documento, '[^0-9]')) AS qtd
          FROM tmp_pb06_clientes c)
 WHERE qtd > 1
 ORDER BY chave, rn;

-- -----------------------------------------------------------------------------
-- 3. Impacto: quantas linhas filhas apontam para cada duplicado. Apagar sem
--    remapear cria órfãos (ou falha na FK, quando ela existe).
-- Esperado: 101 com 1 pedido; 102 com 1 pedido
-- -----------------------------------------------------------------------------
SELECT c.id_cliente, COUNT(p.id_pedido) AS pedidos
  FROM tmp_pb06_clientes c
  LEFT JOIN tmp_pb06_pedidos p ON p.id_cliente = c.id_cliente
 WHERE c.id_cliente IN (101, 102)
 GROUP BY c.id_cliente
 ORDER BY 1;

-- -----------------------------------------------------------------------------
-- 4. Órfãos: filho cujo pai não existe.
-- Esperado: pedidos 2003 (cliente 999) e 2004 (cliente 998)
-- -----------------------------------------------------------------------------
SELECT p.id_pedido, p.id_cliente, p.status
  FROM tmp_pb06_pedidos p
 WHERE NOT EXISTS (SELECT 1 FROM tmp_pb06_clientes c WHERE c.id_cliente = p.id_cliente)
 ORDER BY p.id_pedido;

-- -----------------------------------------------------------------------------
-- 5. FK não declarada: colunas com nome de chave (ID_%) que não estão em FK
--    nem em PK. Candidatas, a confirmar com o teste de órfãos da consulta 4.
-- Esperado: TMP_PB06_CLIENTES.ID_CLIENTE e TMP_PB06_PEDIDOS.ID_CLIENTE, ID_PEDIDO,
-- ID_VENDEDOR (o CTAS não copia PK nem FK: só NOT NULL)
-- -----------------------------------------------------------------------------
SELECT tc.table_name, tc.column_name
  FROM user_tab_columns tc
 WHERE tc.table_name LIKE 'TMP_PB06%'
   AND tc.column_name LIKE 'ID\_%' ESCAPE '\'
   AND NOT EXISTS (SELECT 1
                     FROM user_cons_columns cc
                     JOIN user_constraints k ON k.constraint_name = cc.constraint_name
                    WHERE cc.table_name = tc.table_name
                      AND cc.column_name = tc.column_name
                      AND k.constraint_type IN ('P', 'R'))
 ORDER BY 1, 2;

-- -----------------------------------------------------------------------------
-- 6. Correção: backup, remapear filhos para o sobrevivente, apagar duplicados,
--    validar, COMMIT. Os órfãos NÃO são apagados aqui: precisam de decisão
--    (cliente a recuperar? pedido de teste?) e vão para uma tabela de pendência.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_pb06_mapa AS
SELECT id_cliente AS id_antigo, sobrevivente AS id_novo
  FROM (SELECT id_cliente,
               FIRST_VALUE(id_cliente) OVER (PARTITION BY REGEXP_REPLACE(documento, '[^0-9]')
                                             ORDER BY data_cadastro, id_cliente) AS sobrevivente
          FROM tmp_pb06_clientes)
 WHERE id_cliente <> sobrevivente;

CREATE TABLE tmp_pb06_clientes_bkp AS
SELECT * FROM tmp_pb06_clientes WHERE id_cliente IN (SELECT id_antigo FROM tmp_pb06_mapa);
CREATE TABLE tmp_pb06_pedidos_bkp AS
SELECT * FROM tmp_pb06_pedidos WHERE id_cliente IN (SELECT id_antigo FROM tmp_pb06_mapa);

-- Esperado: 2 linhas atualizadas
UPDATE tmp_pb06_pedidos p
   SET id_cliente = (SELECT m.id_novo FROM tmp_pb06_mapa m WHERE m.id_antigo = p.id_cliente)
 WHERE id_cliente IN (SELECT id_antigo FROM tmp_pb06_mapa);

-- Esperado: 2 linhas excluídas
DELETE FROM tmp_pb06_clientes WHERE id_cliente IN (SELECT id_antigo FROM tmp_pb06_mapa);

-- Validação: nenhuma chave duplicada e nenhum órfão NOVO (só os dois de antes).
-- Esperado: duplicadas 0, orfaos 2
SELECT (SELECT COUNT(*) FROM (SELECT 1 FROM tmp_pb06_clientes
                               GROUP BY REGEXP_REPLACE(documento, '[^0-9]') HAVING COUNT(*) > 1)) AS duplicadas,
       (SELECT COUNT(*) FROM tmp_pb06_pedidos p
         WHERE NOT EXISTS (SELECT 1 FROM tmp_pb06_clientes c WHERE c.id_cliente = p.id_cliente)) AS orfaos
  FROM dual;

COMMIT;

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb06_pedidos_bkp PURGE;
DROP TABLE tmp_pb06_clientes_bkp PURGE;
DROP TABLE tmp_pb06_mapa PURGE;
DROP TABLE tmp_pb06_pedidos PURGE;
DROP TABLE tmp_pb06_clientes PURGE;
