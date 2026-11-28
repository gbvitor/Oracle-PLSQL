-- =============================================================================
-- Tópico : JSON e XML na fronteira — gerar payload de saída, validar e consumir
--          payload de entrada, XML para integração legada
-- Seção  : 18-integracoes
-- Versão : 19c (JSON_SERIALIZE exige 19c+)
-- Requer : schema de exemplo (00-ambiente)
-- Teste  : automatico
-- Validado: 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28)
-- =============================================================================

SET LONG 20000
SET LONGCHUNKSIZE 20000
SET LINESIZE 200
SET PAGESIZE 200

-- -----------------------------------------------------------------------------
-- 1. Saída: um documento por pedido, com os itens num array.
--    RETURNING CLOB evita o limite de 4000 bytes do VARCHAR2 padrão.
--    Datas em ISO 8601 com TO_CHAR explícito: o contrato não depende de NLS.
-- -----------------------------------------------------------------------------
-- Esperado: documento do pedido 1001 com "itens" contendo 3 objetos
SELECT JSON_SERIALIZE(
         JSON_OBJECT(
           'pedido'  VALUE p.id_pedido,
           'data'    VALUE TO_CHAR(p.data_pedido, 'YYYY-MM-DD"T"HH24:MI:SS'),
           'status'  VALUE p.status,
           'cliente' VALUE JSON_OBJECT('id' VALUE c.id_cliente, 'nome' VALUE c.nome, 'uf' VALUE c.uf),
           'itens'   VALUE (SELECT JSON_ARRAYAGG(
                                     JSON_OBJECT('item'       VALUE i.nr_item,
                                                 'produto'    VALUE i.id_produto,
                                                 'quantidade' VALUE i.quantidade,
                                                 'preco'      VALUE i.preco_unitario,
                                                 'desconto'   VALUE i.pct_desconto)
                                     ORDER BY i.nr_item RETURNING CLOB)
                              FROM itens_pedido i
                             WHERE i.id_pedido = p.id_pedido)
           RETURNING CLOB)
         RETURNING CLOB PRETTY) AS payload
  FROM pedidos p
  JOIN clientes c ON c.id_cliente = p.id_cliente
 WHERE p.id_pedido = 1001;

-- -----------------------------------------------------------------------------
-- 2. Entrada: o payload chega como texto. Primeiro valide, depois extraia.
-- -----------------------------------------------------------------------------
CREATE TABLE tmp_entrada (
    id_mensagem  VARCHAR2(40) CONSTRAINT pk_tmp_entrada PRIMARY KEY,
    payload      CLOB         CONSTRAINT ck_tmp_entrada_json CHECK (payload IS JSON)
);

INSERT INTO tmp_entrada VALUES ('msg-001',
  '{"pedidoExterno":"PX-77","cliente":{"documento":"11222333000181"},
    "itens":[{"sku":"1","qtd":2,"preco":39.9},{"sku":"5","qtd":1.5,"preco":12}]}');

-- Esperado: ORA-02290 (o CHECK IS JSON recusa texto que não é JSON)
INSERT INTO tmp_entrada VALUES ('msg-002', '{"pedidoExterno": "PX-78", itens: }');

-- Esperado: 2 linhas, uma por item, com o cabeçalho repetido
SELECT e.id_mensagem, j.pedido_externo, j.documento, j.sku, j.qtd, j.preco
  FROM tmp_entrada e,
       JSON_TABLE(e.payload, '$'
         COLUMNS (pedido_externo VARCHAR2(20) PATH '$.pedidoExterno',
                  documento      VARCHAR2(14) PATH '$.cliente.documento',
                  NESTED PATH '$.itens[*]'
                    COLUMNS (sku   NUMBER PATH '$.sku',
                             qtd   NUMBER PATH '$.qtd',
                             preco NUMBER PATH '$.preco'))) j
 ORDER BY j.sku;

-- Campo obrigatório ausente: o padrão (NULL ON ERROR / NULL ON EMPTY) devolve NULL
-- em silêncio. Na fronteira, prefira falhar alto.
-- Esperado: NULL (o campo "vendedor" não existe)
SELECT JSON_VALUE(payload, '$.vendedor') AS vendedor FROM tmp_entrada;

-- Esperado: ORA-40462 (JSON_VALUE avaliado sem valor)
SELECT JSON_VALUE(payload, '$.vendedor' ERROR ON EMPTY) AS vendedor FROM tmp_entrada;

-- Tipo errado: "qtd" como texto não numérico.
UPDATE tmp_entrada
   SET payload = REPLACE(payload, '"qtd":2', '"qtd":"duas"')
 WHERE id_mensagem = 'msg-001';

-- Esperado: qtd NULL no item 1 (erro de conversão engolido pelo NULL ON ERROR padrão)
SELECT j.sku, j.qtd
  FROM tmp_entrada e,
       JSON_TABLE(e.payload, '$.itens[*]' COLUMNS (sku NUMBER PATH '$.sku', qtd NUMBER PATH '$.qtd')) j
 ORDER BY j.sku;

-- Esperado: ORA-01722 (com ERROR ON ERROR a conversão falha alto)
SELECT j.sku, j.qtd
  FROM tmp_entrada e,
       JSON_TABLE(e.payload, '$.itens[*]' ERROR ON ERROR
                  COLUMNS (sku NUMBER PATH '$.sku', qtd NUMBER PATH '$.qtd')) j;

ROLLBACK;
DROP TABLE tmp_entrada PURGE;

-- -----------------------------------------------------------------------------
-- 3. XML para integração legada (SOAP, NF-e, arquivos de parceiros antigos).
-- -----------------------------------------------------------------------------
-- Gerar: um elemento por pedido do cliente 1.
-- Esperado: <pedidos><pedido id="1001">...</pedido>... (4 pedidos)
SELECT XMLSERIALIZE(CONTENT
         XMLELEMENT("pedidos",
           XMLAGG(
             XMLELEMENT("pedido",
               XMLATTRIBUTES(p.id_pedido AS "id"),
               XMLFOREST(TO_CHAR(p.data_pedido, 'YYYY-MM-DD') AS "data", p.status AS "status"))
             ORDER BY p.id_pedido))
         AS CLOB INDENT) AS xml
  FROM pedidos p
 WHERE p.id_cliente = 1;

-- Consumir: XMLTABLE transforma o documento em linhas, como o JSON_TABLE.
-- O eixo pai ('../@numero') não é aceito no XMLTABLE (ORA-19110): para levar o
-- dado do pai às linhas filhas, encadeie dois XMLTABLE.
-- Esperado: 2 linhas (PX-77 item 1 e item 2)
SELECT p.pedido, i.item, i.sku, i.qtd
  FROM XMLTABLE('/remessa/pedido'
         PASSING XMLTYPE(
           '<remessa><pedido numero="PX-77">'
        || '<item seq="1"><sku>1</sku><qtd>2</qtd></item>'
        || '<item seq="2"><sku>5</sku><qtd>1.5</qtd></item>'
        || '</pedido></remessa>')
         COLUMNS pedido VARCHAR2(20) PATH '@numero',
                 itens  XMLTYPE      PATH 'item') p,
       XMLTABLE('/item' PASSING p.itens
         COLUMNS item NUMBER PATH '@seq',
                 sku  NUMBER PATH 'sku',
                 qtd  NUMBER PATH 'qtd') i
 ORDER BY i.item;
