# JSON e XML na fronteira: contrato de saída e validação de entrada

As funções JSON estão em [04 — Funções / JSON](../04-funcoes/11-json.md). Aqui o foco é o uso em **integração**: montar o payload que sai, validar e desmontar o que chega, e o XML que ainda domina integrações legadas (SOAP, documentos fiscais, arquivos de parceiros).

Script: [06-json-e-xml-na-fronteira.sql](06-json-e-xml-na-fronteira.sql). **Testado** em 21c XE e 26ai Free.

## Saída: o banco monta o documento

Um `SELECT` com `JSON_OBJECT` aninhado e `JSON_ARRAYAGG` gera o documento inteiro do pedido (cabeçalho, cliente, itens) numa única ida ao banco. Comparado a buscar linhas e montar o JSON na aplicação: menos round-trips e menos código de mapeamento — o custo é acoplar o formato do contrato ao SQL.

Regras de contrato:

- **`RETURNING CLOB`** em cada nível que pode passar de 4.000 bytes (inclusive no `JSON_ARRAYAGG`); senão, erro ou truncamento quando o pedido crescer.
- **Datas com `TO_CHAR` explícito** em ISO 8601 (`'YYYY-MM-DD"T"HH24:MI:SS'`), em vez de depender da conversão padrão. Se o destino exige fuso, envie em UTC ou com offset (`TIMESTAMP WITH TIME ZONE` + `TZH:TZM`).
- **Números** saem sem zeros à direita (`29.90` → `29.9`) — o destino deve tratar como número, não como texto formatado.
- **Nulos**: `JSON_OBJECT` mantém a chave com `null` (`NULL ON NULL`); `ABSENT ON NULL` omite. Combine com o destino qual dos dois o contrato espera.
- `JSON_SERIALIZE(... PRETTY)` `[19c+]` é para leitura humana (log, depuração); em produção, mande compacto.

## Entrada: valide antes, extraia depois

1. **Guarde a mensagem bruta** numa tabela de entrada com chave da mensagem (`id_mensagem` como PK): permite reprocessar, auditar e ignorar reentregas (idempotência — [tópico 09](09-padroes-de-integracao.md)).
2. **`CHECK (payload IS JSON)`** recusa texto inválido na porta. **Testado**: `ORA-02290`.
3. **`JSON_TABLE` com `NESTED PATH`** transforma cabeçalho e itens em linhas para o `INSERT ... SELECT` ou `MERGE` na tabela definitiva.

### O silêncio padrão é o maior risco

`JSON_VALUE` e `JSON_TABLE` têm `NULL ON ERROR` e `NULL ON EMPTY` como padrão. **Testado**:

| Situação | Padrão | Com a cláusula de erro |
|---|---|---|
| Campo obrigatório ausente (`$.vendedor`) | `NULL`, sem aviso | `ERROR ON EMPTY` → `ORA-40462` |
| Tipo errado (`"qtd": "duas"` em coluna `NUMBER`) | `NULL` naquela linha, as outras seguem | `ERROR ON ERROR` → `ORA-01722` |

Numa integração, um `NULL` silencioso vira pedido com quantidade vazia ou cliente não identificado lá na frente. **Recomendação**: na camada de entrada, use `ERROR ON ERROR` (e `ERROR ON EMPTY` nos obrigatórios) para falhar alto e mandar a mensagem para a fila de erros; reserve o padrão silencioso para leitura exploratória.

## XML

Mesmo modelo: `XMLELEMENT`, `XMLATTRIBUTES`, `XMLFOREST` e `XMLAGG` geram; `XMLTABLE` transforma em linhas; `XMLSERIALIZE(... INDENT)` formata.

**Testado**: em `XMLTABLE`, o eixo pai (`PATH '../@numero'`) deu `ORA-19110: unsupported XQuery expression` nas duas versões. Para levar um dado do elemento pai às linhas dos filhos, encadeie dois `XMLTABLE`: o primeiro devolve o pai e o fragmento dos filhos como `XMLTYPE`, o segundo percorre o fragmento (padrão no script).

Armadilhas de XML:

- **Namespaces**: documentos com `xmlns` (SOAP, documentos fiscais) exigem `XMLNAMESPACES(...)` no `XMLTABLE`; sem isso, os caminhos não encontram nada e o resultado vem vazio, sem erro.
- **Validação por XSD** existe (`XMLSchema` registrado no XML DB), mas é pesada para administrar; muitas integrações validam na aplicação.
- **Documento grande**: `XMLTYPE` de vários MB consome PGA; processe em lote e meça.

## Quando gerar no banco e quando na aplicação

| No banco (SQL/JSON) | Na aplicação |
|---|---|
| Documento é projeção direta das tabelas | Documento combina várias fontes (banco + APIs) |
| Muitos consumidores do mesmo formato (view ou ORDS) | Formato muda com frequência, versionado com o código do serviço |
| Volume alto: evita trafegar linhas para montar fora | Regras de formatação complexas, assinatura digital, criptografia |

## Veja também

- [JSON — funções](../04-funcoes/11-json.md)
- [Padrões de integração](09-padroes-de-integracao.md) — outbox, tabela de entrada, idempotência
- [ORDS](08-ords.md) — expor o JSON como REST sem escrever servidor
- [Texto delimitado (caso de uso)](../15-casos-de-uso/13-texto-delimitado.md)
- [Carga incremental com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md)

## Documentação oficial

- [JSON Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/adjsn/index.html)
- [XML DB Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/adxdb/index.html)
- [SQL Language Reference 19c — JSON_TABLE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/JSON_TABLE.html)
