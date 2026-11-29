-- =============================================================================
-- Playbook: 05 — Operações entre empresas e filiais: parear a saída de uma
--           empresa com a entrada na outra e classificar as divergências
-- Seção   : playbooks
-- Versão  : 19c
-- Requer  : nada além do usuário de estudo
-- Teste   : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
--
-- Uma tabela de documentos fiscais fictícios (tmp_pb05_documentos), com saídas
-- de uma empresa do grupo para outra e as entradas correspondentes. Cinco
-- situações plantadas: par perfeito, entrada faltando, valor divergente,
-- data fora do período e entrada sem saída.
-- =============================================================================

SET LINESIZE 200
COLUMN situacao FORMAT A32
COLUMN chave    FORMAT A12

CREATE TABLE tmp_pb05_documentos (
    id_documento    NUMBER(8)    CONSTRAINT pk_tmp_pb05_doc PRIMARY KEY,
    empresa         NUMBER(3)    NOT NULL,
    tipo            CHAR(1)      NOT NULL,   -- S = saída, E = entrada
    numero          NUMBER(9)    NOT NULL,   -- número do documento do EMITENTE
    empresa_emitente NUMBER(3)   NOT NULL,   -- na saída, a própria empresa
    empresa_destino NUMBER(3)    NOT NULL,
    data_documento  DATE         NOT NULL,
    valor           NUMBER(12,2) NOT NULL,
    quantidade      NUMBER(12,3) NOT NULL
);

-- Saídas da empresa 1 para a 2, e as entradas registradas na 2.
INSERT INTO tmp_pb05_documentos VALUES (1, 1, 'S', 5001, 1, 2, DATE '2026-09-10', 1000.00, 10);
INSERT INTO tmp_pb05_documentos VALUES (2, 2, 'E', 5001, 1, 2, DATE '2026-09-11', 1000.00, 10);
-- saída sem entrada
INSERT INTO tmp_pb05_documentos VALUES (3, 1, 'S', 5002, 1, 2, DATE '2026-09-20', 2500.00, 25);
-- valor e quantidade divergentes
INSERT INTO tmp_pb05_documentos VALUES (4, 1, 'S', 5003, 1, 2, DATE '2026-09-25',  800.00,  8);
INSERT INTO tmp_pb05_documentos VALUES (5, 2, 'E', 5003, 1, 2, DATE '2026-09-26',  880.00,  8.8);
-- saída no fim do mês, entrada no mês seguinte
INSERT INTO tmp_pb05_documentos VALUES (6, 1, 'S', 5004, 1, 2, DATE '2026-09-30',  300.00,  3);
INSERT INTO tmp_pb05_documentos VALUES (7, 2, 'E', 5004, 1, 2, DATE '2026-10-02',  300.00,  3);
-- entrada sem saída (lançada com o número errado: 5050 em vez de 5005)
INSERT INTO tmp_pb05_documentos VALUES (8, 1, 'S', 5005, 1, 2, DATE '2026-09-28',  450.00,  5);
INSERT INTO tmp_pb05_documentos VALUES (9, 2, 'E', 5050, 1, 2, DATE '2026-09-29',  450.00,  5);
COMMIT;

VARIABLE inicio VARCHAR2(10)
VARIABLE fim    VARCHAR2(10)
EXEC :inicio := '2026-09-01'
EXEC :fim    := '2026-09-30'

-- -----------------------------------------------------------------------------
-- 1. Totais de cada lado no período: a divergência que o fechamento enxerga.
-- Esperado: saídas 5050 (5 docs) | entradas 2330 (3 docs: a de 5004 é de outubro)
-- -----------------------------------------------------------------------------
SELECT tipo, COUNT(*) AS documentos, SUM(valor) AS total
  FROM tmp_pb05_documentos
 WHERE data_documento >= TO_DATE(:inicio, 'YYYY-MM-DD')
   AND data_documento <  TO_DATE(:fim, 'YYYY-MM-DD') + 1
 GROUP BY tipo
 ORDER BY tipo DESC;

-- -----------------------------------------------------------------------------
-- 2. Pareamento por chave do documento (emitente + número + destino).
--    O período filtra só a SAÍDA; a entrada é procurada em qualquer data, senão
--    a entrada do mês seguinte vira "faltante" e a investigação erra a causa.
--    Tolerância de valor configurável (centavos de arredondamento).
-- Esperado: 5001 OK; 5002 SAIDA SEM ENTRADA; 5003 VALOR/QTD DIVERGENTE;
--           5004 ENTRADA EM OUTRO PERIODO; 5005 SAIDA SEM ENTRADA
-- -----------------------------------------------------------------------------
VARIABLE tolerancia NUMBER
EXEC :tolerancia := 0.05

WITH s AS (SELECT * FROM tmp_pb05_documentos
            WHERE tipo = 'S'
              AND data_documento >= TO_DATE(:inicio, 'YYYY-MM-DD')
              AND data_documento <  TO_DATE(:fim, 'YYYY-MM-DD') + 1),
     e AS (SELECT * FROM tmp_pb05_documentos WHERE tipo = 'E')
SELECT s.empresa_emitente || '-' || s.numero AS chave,
       s.valor AS valor_saida, e.valor AS valor_entrada,
       s.quantidade AS qtd_saida, e.quantidade AS qtd_entrada,
       TO_CHAR(e.data_documento, 'DD/MM/YY') AS data_entrada,
       CASE WHEN e.id_documento IS NULL THEN 'SAIDA SEM ENTRADA'
            WHEN ABS(s.valor - e.valor) > :tolerancia OR s.quantidade <> e.quantidade
                 THEN 'VALOR/QTD DIVERGENTE'
            WHEN e.data_documento >= TO_DATE(:fim, 'YYYY-MM-DD') + 1 THEN 'ENTRADA EM OUTRO PERIODO'
            ELSE 'OK' END AS situacao
  FROM s
  LEFT JOIN e
    ON e.empresa_emitente = s.empresa_emitente
   AND e.numero           = s.numero
   AND e.empresa          = s.empresa_destino
 ORDER BY s.numero;

-- -----------------------------------------------------------------------------
-- 3. O lado inverso: entradas sem saída correspondente.
-- Esperado: 1-5050 ENTRADA SEM SAIDA
-- -----------------------------------------------------------------------------
SELECT e.empresa_emitente || '-' || e.numero AS chave, e.valor, e.data_documento,
       'ENTRADA SEM SAIDA' AS situacao
  FROM tmp_pb05_documentos e
 WHERE e.tipo = 'E'
   AND NOT EXISTS (SELECT 1 FROM tmp_pb05_documentos s
                    WHERE s.tipo = 'S'
                      AND s.empresa_emitente = e.empresa_emitente
                      AND s.numero           = e.numero
                      AND s.empresa_destino  = e.empresa);

-- -----------------------------------------------------------------------------
-- 4. Candidatos a par para as sobras: mesma empresa, mesmo valor, data próxima.
--    Não prova nada sozinho; aponta onde olhar (número digitado errado).
-- Esperado: saída 5005 × entrada 5050, mesmo valor, 1 dia
-- -----------------------------------------------------------------------------
SELECT s.numero AS saida, e.numero AS entrada, s.valor,
       e.data_documento - s.data_documento AS dias
  FROM tmp_pb05_documentos s
  JOIN tmp_pb05_documentos e
    ON e.tipo = 'E' AND s.tipo = 'S'
   AND e.empresa = s.empresa_destino
   AND e.valor = s.valor
   AND e.data_documento BETWEEN s.data_documento AND s.data_documento + 5
 WHERE NOT EXISTS (SELECT 1 FROM tmp_pb05_documentos x
                    WHERE x.tipo = 'E' AND x.numero = s.numero AND x.empresa_emitente = s.empresa_emitente)
   AND NOT EXISTS (SELECT 1 FROM tmp_pb05_documentos y
                    WHERE y.tipo = 'S' AND y.numero = e.numero AND y.empresa_emitente = e.empresa_emitente);

-- -----------------------------------------------------------------------------
-- Limpeza
-- -----------------------------------------------------------------------------
DROP TABLE tmp_pb05_documentos PURGE;
