-- =============================================================================
-- Tópico : AI Vector Search — tipo VECTOR, VECTOR_DISTANCE, índice vetorial
-- Seção  : 22-ia-aplicada
-- Versão : [23ai+]. No 19c e no 21c o script para logo no começo (ORA-20000, de propósito).
-- Requer : schema de exemplo (00-ambiente); CREATE TABLE
-- Teste  : automatico
-- Validado: 26ai Free 23.26.4 (executa tudo) e 21c XE 21.3 (para na guarda) em 2026-11-29
--
-- Os vetores aqui têm 3 dimensões, escritos à mão, para o resultado ser conferível de cabeça.
-- Na vida real vêm de um modelo de embeddings (centenas ou milhares de dimensões), gerados
-- fora do banco (Python, serviço de IA) ou dentro dele com um modelo ONNX carregado.
-- Eixos inventados: [estoque, financeiro, fiscal].
-- =============================================================================

SET SERVEROUTPUT ON
SET LINESIZE 160
COLUMN titulo FORMAT A40

-- Guarda de versão: em banco anterior ao 23ai, encerra o script aqui.
-- Esperado no 19c/21c: ORA-20000: exige Oracle 23ai ou superior
WHENEVER SQLERROR EXIT SUCCESS
BEGIN
    $IF DBMS_DB_VERSION.VERSION < 23 $THEN
        RAISE_APPLICATION_ERROR(-20000, 'exige Oracle 23ai ou superior');
    $ELSE
        NULL;
    $END
END;
/
WHENEVER SQLERROR CONTINUE

-- 1. Tabela com coluna VECTOR(dimensões, formato).
CREATE TABLE tmp_artigos (
    id      NUMBER        CONSTRAINT pk_tmp_artigos PRIMARY KEY,
    titulo  VARCHAR2(80)  NOT NULL,
    emb     VECTOR(3, FLOAT32)
);

-- O literal de vetor é texto no formato '[x, y, z]'; TO_VECTOR converte explicitamente.
INSERT INTO tmp_artigos VALUES (1, 'Saldo de estoque negativo',         TO_VECTOR('[0.95, 0.05, 0.00]'));
INSERT INTO tmp_artigos VALUES (2, 'Divergencia entre kardex e saldo',  TO_VECTOR('[0.90, 0.10, 0.05]'));
INSERT INTO tmp_artigos VALUES (3, 'Titulo financeiro duplicado',       TO_VECTOR('[0.05, 0.95, 0.05]'));
INSERT INTO tmp_artigos VALUES (4, 'Nota fiscal rejeitada',             TO_VECTOR('[0.00, 0.20, 0.95]'));
INSERT INTO tmp_artigos VALUES (5, 'Custo medio de estoque e CMV',      TO_VECTOR('[0.60, 0.70, 0.10]'));
COMMIT;

-- 2. Busca exata: os 3 mais parecidos com "estoque não bate" (pergunta já vetorizada).
-- Esperado: 1 e 2 empatados (distância 0,0008 arredondada), depois 5 (0,2879).
-- Empate: acrescente uma segunda chave ao ORDER BY (id) se a ordem precisar ser estável.
SELECT id, titulo,
       ROUND(VECTOR_DISTANCE(emb, TO_VECTOR('[0.92, 0.08, 0.02]'), COSINE), 4) AS distancia
  FROM tmp_artigos
 ORDER BY VECTOR_DISTANCE(emb, TO_VECTOR('[0.92, 0.08, 0.02]'), COSINE)
 FETCH FIRST 3 ROWS ONLY;

-- Outras métricas: EUCLIDEAN, DOT, MANHATTAN. A métrica precisa ser a mesma usada para
-- treinar/escolher o modelo de embeddings; misturar dá ranking sem sentido.
-- Esperado: id 2 (0,0412). Com a métrica euclidiana o primeiro colocado muda: cosseno mede
-- direção, euclidiana mede direção e magnitude.
SELECT id, titulo,
       ROUND(VECTOR_DISTANCE(emb, TO_VECTOR('[0.92, 0.08, 0.02]'), EUCLIDEAN), 4) AS distancia
  FROM tmp_artigos
 ORDER BY 3
 FETCH FIRST 1 ROWS ONLY;

-- 3. Busca híbrida: filtro relacional comum + similaridade (o ponto forte de ter o vetor
-- no mesmo banco dos dados).
-- Esperado: só o id 4 (único sem "estoque" no título, entre os mais próximos de fiscal).
SELECT id, titulo
  FROM tmp_artigos
 WHERE titulo NOT LIKE '%stoque%'
 ORDER BY VECTOR_DISTANCE(emb, TO_VECTOR('[0.00, 0.10, 0.99]'), COSINE)
 FETCH FIRST 1 ROWS ONLY;

-- 4. Índice vetorial IVF (NEIGHBOR PARTITIONS): fica em disco, não exige VECTOR_MEMORY_SIZE.
-- O índice HNSW (INMEMORY NEIGHBOR GRAPH) fica na memória (vector pool) e exige o parâmetro
-- VECTOR_MEMORY_SIZE > 0, ajuste de DBA.
CREATE VECTOR INDEX tmp_ix_artigos_emb ON tmp_artigos (emb)
    ORGANIZATION NEIGHBOR PARTITIONS
    DISTANCE COSINE
    WITH TARGET ACCURACY 95;

-- Busca aproximada: APPROX permite ao otimizador usar o índice (resultado pode diferir da exata
-- em bases grandes; com 5 linhas, é igual).
-- Esperado: 1, 2, 5 (sem garantia de ordem entre 1 e 2)
SELECT id, titulo
  FROM tmp_artigos
 ORDER BY VECTOR_DISTANCE(emb, TO_VECTOR('[0.92, 0.08, 0.02]'), COSINE)
 FETCH APPROX FIRST 3 ROWS ONLY;

-- 5. Dimensão errada é recusada.
-- Esperado: ORA-51803 (dimensões do vetor não conferem com a coluna)
INSERT INTO tmp_artigos VALUES (9, 'Vetor com 2 dimensoes', TO_VECTOR('[0.5, 0.5]'));
ROLLBACK;

-- Limpeza.
DROP TABLE tmp_artigos PURGE;
