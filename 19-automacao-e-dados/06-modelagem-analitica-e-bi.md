# Modelagem analítica e BI

## Para quem

Quem precisa entregar dados do Oracle para Power BI, Metabase, Tableau, Superset, Looker Studio, uma planilha ou um painel caseiro — e quer que os números batam com o sistema e continuem batendo depois da próxima mudança de estrutura. Conceitos de OLTP × OLAP e data warehouse estão em [14/04](../14-sgbds/04-oltp-olap-e-data-warehouse.md); aqui, a aplicação.

## Star schema em uma página

```mermaid
erDiagram
    DIM_TEMPO   ||--o{ FATO_VENDAS : "quando"
    DIM_PRODUTO ||--o{ FATO_VENDAS : "o que"
    DIM_CLIENTE ||--o{ FATO_VENDAS : "para quem"
    FATO_VENDAS {
        NUMBER id_tempo FK
        NUMBER id_produto FK
        NUMBER id_cliente FK
        NUMBER quantidade
        NUMBER valor_bruto
        NUMBER valor_liquido
    }
```

| Peça | Regra | No script |
|---|---|---|
| **Grão** da fato | A primeira decisão: o que uma linha representa. Tudo o que se soma tem que existir nesse nível | Um item de pedido |
| **Fato** | Medidas numéricas aditivas + chaves das dimensões | Quantidade, valor bruto, valor líquido |
| **Dimensões** | Atributos para agrupar e filtrar, **achatados** (sem auto-relacionamento) | Tempo gerado por dia; produto com a árvore de categorias em colunas (`CONNECT_BY_ROOT`); cliente |
| **Dimensão tempo gerada** | Um dia por linha, inclusive dias sem venda | Dia sem venda aparece com zero, não some do gráfico |

O script [06-modelagem-analitica-e-bi.sql](06-modelagem-analitica-e-bi.sql) monta o modelo sobre o schema de exemplo, cria a view de consumo, calcula totais e mantém uma materialized view de painel.

**Depende do contexto**: num ERP com poucos milhões de linhas, muitas vezes não é preciso um data warehouse separado — views de consumo bem desenhadas sobre o banco transacional (ou sobre uma réplica de leitura) resolvem. O star schema físico se justifica quando as consultas analíticas pesam no OLTP, quando o histórico precisa ser preservado (dimensão que muda no tempo) ou quando há várias origens.

## A view de consumo é o contrato

A ferramenta de BI aponta para **views**, nunca para as tabelas do sistema:

- **Nomes de negócio**: `valor_liquido`, `data_venda`, `categoria_grupo`. `snake_case` sem aspas funciona em qualquer ferramenta; nomes com espaço e acento (`"Valor Líquido"`) exigem aspas em todo SQL e quebram em algumas ferramentas — o rótulo bonito fica na camada de apresentação do BI.
- **Regras embutidas**: pedido cancelado fora, valor líquido já calculado. O usuário do painel não precisa saber que existe `pct_desconto`.
- **Comentários no dicionário** (`COMMENT ON COLUMN`): definição de cada medida, lida pelo DataGrip e por várias ferramentas de catálogo.
- **Estabilidade**: a estrutura por baixo pode mudar (nova tabela, coluna renomeada) e a view absorve; o painel não quebra. Mudança incompatível vira uma view nova (`vw_bi_vendas_v2`), não uma alteração silenciosa.
- **Privilégio mínimo**: o usuário do BI recebe `SELECT` nas views, não nas tabelas ([privilégios](../13-administracao/04-privilegios-e-roles.md)).

## Totais: calcule no banco

```sql
SELECT CASE GROUPING_ID(ano, categoria_grupo)
            WHEN 0 THEN 'detalhe' WHEN 1 THEN 'subtotal ano' WHEN 3 THEN 'total geral' END AS nivel,
       ano, categoria_grupo, SUM(valor_liquido), COUNT(DISTINCT numero_pedido) AS pedidos
  FROM vw_bi_vendas
 GROUP BY ROLLUP (ano, categoria_grupo);
```

Sintaxe de `ROLLUP`, `CUBE`, `GROUPING SETS` e `GROUPING_ID` em [GROUP BY](../02-clausulas/04-group-by.md). Duas medidas que **não se somam**, ambas com números do teste (**Testado**, 21c e 26ai):

- **Contagem distinta**: em 2025, "Escritório" teve 8 pedidos e "Informática" 11, mas o ano teve **15** pedidos, não 19 — o mesmo pedido tem itens dos dois grupos. Ferramenta que soma os subtotais da tabela dinâmica erra; o subtotal tem que ser calculado sobre o detalhe (o `ROLLUP` faz isso).
- **Média**: ticket médio de 2025 = 5.687,62 (soma ÷ pedidos). A média dos tickets mensais dá 6.267,09. Dois números legítimos para perguntas diferentes; o painel precisa dizer qual mostra. Entregue soma e contagem, e deixe a média ser calculada no nível pedido.

Regra prática: a fato entrega medidas **aditivas** (somas, contagens simples); razões, médias e contagens distintas são calculadas no nível em que são exibidas.

## Materialized view para painel

Painel que agrega o histórico inteiro a cada abertura pesa no banco e demora. Uma MV com o resumo, atualizada depois da carga, resolve ([materialized views](../07-ddl-e-objetos/06-materialized-views.md)):

| Decisão | Opção | Consequência |
|---|---|---|
| Quando atualizar | Último passo da carga ([cadeia](02-cadeias-e-dependencias.md)) | Painel nunca mostra meia carga |
| | Horário fixo | Pode atualizar antes da carga terminar |
| `atomic_refresh => TRUE` (padrão) | `DELETE` + `INSERT` numa transação | Quem consulta durante o refresh vê o dado anterior; mais undo e redo |
| `atomic_refresh => FALSE` | `TRUNCATE` + carga direta | Mais rápido; **painel vazio** durante o refresh |
| `COMPLETE` × `FAST` | Recalcula tudo × aplica só as mudanças (exige MV log) | Fast compensa em volume grande com poucas mudanças |

**Testado**: depois de uma inserção na fato, `USER_MVIEWS.STALENESS` passou de `FRESH` para `NEEDS_COMPILE` (21c e 26ai) e voltou a `FRESH` com o refresh. Monitore essa coluna: um painel `STALE` há dias é carga que parou.

## Boas práticas com ferramentas de BI

- **Modo de importação × consulta direta** (Power BI: *Import* × *DirectQuery*; outras ferramentas têm equivalentes): importação copia os dados num horário e não pesa no banco depois; consulta direta gera SQL a cada clique, muitas vezes ineficiente. Para Oracle transacional, importação agendada depois da carga costuma ser mais segura.
- **Usuário próprio** para o BI, com perfil de recursos e `SELECT` só nas views. Facilita achar as sessões dele em `V$SESSION` ([sessões](../13-administracao/06-sessoes.md)) e limitar estrago.
- **Datas**: a coluna `DATE` do Oracle tem hora. Filtro "até 31/12" na ferramenta pode virar `<= 31/12 00:00` e perder o último dia — entregue também a data truncada (`data_venda` na dimensão tempo).
- **Números**: entregue `NUMBER` como número, não texto formatado; formatação é da ferramenta.
- **Teste de regressão**: uma consulta de referência (total do mês por categoria) comparada com o painel a cada mudança de modelo.

## Documentação oficial

- [Data Warehousing Guide](https://docs.oracle.com/en/database/oracle/oracle-database/19/dwhsg/index.html)
- [Data Warehousing Guide — SQL for Aggregation in Data Warehouses](https://docs.oracle.com/en/database/oracle/oracle-database/19/dwhsg/sql-aggregation-data-warehouses.html)
- [PL/SQL Packages and Types Reference — DBMS_MVIEW](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_MVIEW.html)

## Veja também

- [GROUP BY, ROLLUP, CUBE e GROUPING SETS](../02-clausulas/04-group-by.md)
- [Funções de agregação](../04-funcoes/06-agregacao.md) e [analíticas de janela](../04-funcoes/09-analiticas-janelas.md)
- [Acumulado mensal](../15-casos-de-uso/02-acumulado-mensal.md) e [curva ABC](../15-casos-de-uso/04-curva-abc.md)
- [Calendário](../15-casos-de-uso/08-calendario.md) — a dimensão tempo
- [Relatórios (JasperReports e afins)](07-relatorios.md)
- [Views](../07-ddl-e-objetos/05-views.md) e [comentários no dicionário](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)
