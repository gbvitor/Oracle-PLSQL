# Comparação de schemas

- **A:** LAB_KIT @ xepdb1 (Oracle Database 21c Express Edition Release 21.0.0.0.0 - Production Version 21.3.0.0.0), capturado em 2026-11-28T22:05:47+00:00
- **B:** LAB_KIT2 @ xepdb1 (Oracle Database 21c Express Edition Release 21.0.0.0.0 - Production Version 21.3.0.0.0), capturado em 2026-11-28T22:05:48+00:00

## Resumo

| Categoria | Só em A | Só em B | Diferentes | Iguais |
|---|---|---|---|---|
| Tabelas | 0 | 0 | 3 | 4 |
| Views | 0 | 0 | 0 | 0 |
| Código PL/SQL | 0 | 0 | 1 | 1 |
| Triggers | 0 | 0 | 0 | 0 |
| Sequences | 0 | 0 | 0 | 0 |
| Sinônimos | 0 | 0 | 0 | 0 |
| Status de objetos | 1 | 0 | 0 | 26 |
| Grants concedidos | 0 | 0 | 0 | 1 |
| Grants recebidos | 0 | 0 | 0 | 12 |

## Tabelas

### `CLIENTES`

| O quê | A | B |
|---|---|---|
| Coluna `TELEFONE` | — | existe |

### `PEDIDOS`

| O quê | A | B |
|---|---|---|
| Índice `IX_PEDIDOS_DATA` | existe | — |

### `PRODUTOS`

| O quê | A | B |
|---|---|---|
| `NOME`.tipo | VARCHAR2(100) | VARCHAR2(150) |


## Código PL/SQL

### `PACKAGE BODY PKG_VENDAS`

| Atributo | A | B |
|---|---|---|
| linhas | 8 | 10 |

```diff
--- A
+++ B
@@ -3,5 +3,7 @@
         v NUMBER;
     BEGIN
-        SELECT SUM(quantidade * preco_unitario) INTO v FROM itens_pedido WHERE id_pedido = p_id_pedido;
+        -- considera o desconto do item
+        SELECT SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2))
+          INTO v FROM itens_pedido WHERE id_pedido = p_id_pedido;
         RETURN v;
     END total_pedido;
```


## Status de objetos

**Só em A:** `INDEX IX_PEDIDOS_DATA`

