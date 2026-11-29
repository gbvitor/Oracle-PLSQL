# IA dentro do banco: AI Vector Search `[23ai+]` e Select AI

## O que é

**Busca vetorial** encontra itens por **semelhança de significado** em vez de igualdade de texto. Um modelo de *embeddings* transforma cada texto (ou imagem) num vetor de números; textos parecidos viram vetores próximos; a consulta é "os N vetores mais próximos deste". É a base de RAG (*retrieval-augmented generation*): achar os trechos certos para entregar a um LLM.

No Oracle, isso é o **AI Vector Search**, a partir do **23ai**: tipo de dado `VECTOR`, função `VECTOR_DISTANCE` e índices vetoriais, no mesmo banco e na mesma transação dos dados relacionais. **No 19c e no 21c não existe.**

## Sintaxe

```sql
CREATE TABLE artigos (
    id     NUMBER PRIMARY KEY,
    titulo VARCHAR2(200),
    emb    VECTOR(768, FLOAT32)        -- dimensões e formato; VECTOR sem argumentos aceita qualquer
);

SELECT id, titulo
  FROM artigos
 ORDER BY VECTOR_DISTANCE(emb, :vetor_da_pergunta, COSINE)
 FETCH FIRST 5 ROWS ONLY;                -- exata

-- ... FETCH APPROX FIRST 5 ROWS ONLY    -- aproximada, pode usar índice vetorial

CREATE VECTOR INDEX ix_artigos_emb ON artigos (emb)
    ORGANIZATION NEIGHBOR PARTITIONS     -- IVF, em disco
    DISTANCE COSINE
    WITH TARGET ACCURACY 95;
```

| Elemento | Opções |
|---|---|
| Métrica (`VECTOR_DISTANCE`) | `COSINE`, `EUCLIDEAN`, `DOT`, `MANHATTAN`, entre outras |
| Índice IVF | `ORGANIZATION NEIGHBOR PARTITIONS`: em disco, não exige memória dedicada |
| Índice HNSW | `ORGANIZATION INMEMORY NEIGHBOR GRAPH`: em memória (*vector pool*), exige o parâmetro `VECTOR_MEMORY_SIZE` > 0 |

## Exemplo executável

[05-busca-vetorial.sql](05-busca-vetorial.sql) usa vetores de **3 dimensões** escritos à mão (eixos inventados: estoque, financeiro, fiscal), para o resultado ser conferível de cabeça: busca exata por cosseno e euclidiana, busca híbrida (filtro relacional + similaridade), índice IVF com `FETCH APPROX` e o erro de dimensão.

**Testado** no 26ai Free 23.26.4 (2026-11-29). Resultados que ensinam:

- Cosseno e euclidiana **elegeram primeiros colocados diferentes** para a mesma pergunta (cosseno mede direção; euclidiana, direção e magnitude). A métrica tem que ser a recomendada pelo modelo de embeddings usado.
- Dois artigos empataram (0,0008): sem segunda chave no `ORDER BY`, a ordem entre eles não é garantida.
- Vetor com 2 dimensões numa coluna `VECTOR(3, ...)`: `ORA-51803`.
- No 21c XE, a guarda de versão no início para o script com `ORA-20000` (de propósito).

## De onde vêm os vetores

O banco guarda e compara; alguém precisa **gerar** os vetores, com o mesmo modelo para os documentos e para as perguntas:

- **Fora do banco:** Python ou outra linguagem chama um modelo de embeddings (local ou serviço) e grava o vetor com `python-oracledb` ([integrações](../18-integracoes/README.md)).
- **Dentro do banco:** o 23ai permite carregar um modelo no formato ONNX e gerar o vetor em SQL (`VECTOR_EMBEDDING`, pacote `DBMS_VECTOR`). **Não testado aqui**: exige o arquivo do modelo e privilégios para carregá-lo; consulte o guia oficial.

## Select AI

**Select AI** (pacote `DBMS_CLOUD_AI`) traduz uma pergunta em linguagem natural para SQL usando um LLM externo configurado num perfil. Está disponível no **Autonomous Database** (serviço de nuvem da Oracle). **Não testado aqui** e não disponível no 19c nem no Free local usado no laboratório. Se for usar, as regras dos tópicos anteriores continuam valendo: o SQL gerado precisa ser conferido, e os metadados do schema são enviados ao provedor do LLM.

## Quando usar e quando evitar

- **Use** quando a pergunta é por significado: base de conhecimento, chamados parecidos, busca em descrições livres, RAG sobre documentos da empresa — com a vantagem de filtrar por dados relacionais (empresa, data, permissão) na mesma consulta.
- **Evite** quando a pergunta é exata: código, documento, intervalo de datas. Índice B-tree e `LIKE`/Oracle Text resolvem melhor e de forma explicável.
- **Depende do contexto:** para poucos milhares de documentos, busca lexical (como a [busca BM25 deste repositório](06-repositorio-como-base-de-conhecimento.md)) pode bastar; vetores compensam quando sinônimos e paráfrases importam.

## Armadilhas

- **Aproximada é aproximada:** `FETCH APPROX` com índice pode devolver resultado diferente da busca exata em volume grande; `TARGET ACCURACY` controla o compromisso.
- **Trocar o modelo de embeddings invalida todos os vetores**: são incomparáveis entre modelos. Planeje a regeração.
- **Licença e versão:** confirme no *Licensing Information User Manual* da sua versão; não presuma.

## Versão

`[23ai+]`. Inclui o 26ai (release 23.26). Não existe no 19c nem no 21c.

## Documentação oficial

- [Oracle AI Vector Search User's Guide (23ai)](https://docs.oracle.com/en/database/oracle/oracle-database/23/vecse/)
- [SQL Language Reference 23ai — VECTOR_DISTANCE](https://docs.oracle.com/en/database/oracle/oracle-database/23/sqlrf/vector_distance.html)
- [Autonomous Database — Select AI](https://docs.oracle.com/en/cloud/paas/autonomous-database/serverless/adbsb/sql-generation-ai-autonomous.html)

## Veja também

- [Repositório como base de conhecimento (BM25)](06-repositorio-como-base-de-conhecimento.md)
- [Panorama](01-panorama.md)
- [FETCH e OFFSET](../02-clausulas/07-fetch-offset.md)
- [Índices](../07-ddl-e-objetos/04-indices.md)
- [Outros SGBDs](../14-sgbds/README.md)
