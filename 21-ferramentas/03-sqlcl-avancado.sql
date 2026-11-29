-- =============================================================================
-- Tópico : SQLcl além do SQL*Plus — ALIAS com bind, DDL sem armazenamento, FORMAT, LB
-- Seção  : 21-ferramentas
-- Versão : SQLcl (não roda no SQL*Plus: os comandos próprios dão SP2-0734)
-- Requer : schema de exemplo (00-ambiente)
-- Teste  : manual — comandos do SQLcl; rode com: sql -S -noupdates usuario@banco @03-sqlcl-avancado.sql
-- Validado: SQLcl 26.3.1 + Oracle 21c XE 21.3 (2026-11-29)
-- =============================================================================

-- 1. Alias com parâmetro: :1 recebe o primeiro argumento.
ALIAS pedidos_cliente=SELECT id_pedido, data_pedido, status FROM pedidos WHERE id_cliente = :1 ORDER BY id_pedido;
-- Esperado: os pedidos do cliente 1
pedidos_cliente 1
ALIAS DROP pedidos_cliente

-- 2. DDL sem cláusulas de armazenamento, para versionar.
SET DDL STORAGE OFF
SET DDL SEGMENT_ATTRIBUTES OFF
-- Esperado: CREATE TABLE com colunas e constraints, sem STORAGE, PCTFREE nem TABLESPACE
DDL departamentos
SET DDL STORAGE ON
SET DDL SEGMENT_ATTRIBUTES ON

-- 3. Formatar o buffer: a última instrução é reescrita no padrão do formatador.
select id_cliente,nome from clientes where uf='SP' and ativo='S' order by 2;
FORMAT BUFFER
-- Esperado: a instrução quebrada em linhas, palavras-chave em maiúsculas

-- 4. Liquibase embutido.
-- Esperado: Liquibase version: 4.x (a versão depende do SQLcl)
LB VERSION
