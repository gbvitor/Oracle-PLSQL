# Relatórios: JasperReports e afins

## O princípio

Num relatório — JasperReports, Oracle Reports/BI Publisher, Crystal, um relatório de ERP — o **SQL é o contrato**: ele decide quais linhas entram, como os valores são calculados e quanto o banco trabalha. O layout só apresenta. Por isso o SQL do relatório merece o mesmo cuidado de qualquer código: versionado, testado fora da ferramenta, revisado.

O contexto mais comum: relatórios JasperReports (arquivos `.jrxml`) embutidos num ERP sobre Oracle, com parâmetros digitados pelo usuário. Os pontos abaixo valem para qualquer ferramenta que fale JDBC.

## Parâmetros: bind ou texto

No JasperReports há duas formas de usar um parâmetro na consulta (**Documentado** na documentação do JasperReports; não executado nesta sessão — não há JasperReports no laboratório):

| Sintaxe | O que a ferramenta faz | Uso |
|---|---|---|
| `$P{DATA_INICIO}` | Vira um **bind** (`?`) de um `PreparedStatement` JDBC | **Padrão para valores**: seguro contra injeção, plano reaproveitado |
| `$P!{ORDEM}` | **Substitui o texto** antes de enviar a consulta | Só para pedaços de SQL que não podem ser bind (nome de coluna no `ORDER BY`) e **nunca** com valor digitado livremente — é injeção de SQL ([SQL dinâmico](../09-plsql-avancado/09-sql-dinamico.md)) |
| `$X{IN, c.uf, LISTA_UF}` | Gera `c.uf IN (?, ?, ...)` com um bind por elemento de uma coleção | Filtro de múltipla escolha |

Se `$P!{}` for inevitável, o valor precisa vir de uma lista fechada (o parâmetro aceita só `"nome"` ou `"valor"`, validado na própria ferramenta ou mapeado por um `CASE` no SQL).

**Filtro opcional** sem SQL dinâmico:

```sql
AND ($P{UF} IS NULL OR c.uf = $P{UF})
```

Simples e seguro. O custo: o otimizador gera um plano que serve para os dois casos, às vezes pior que o ideal para cada um. Em consulta pesada com vários filtros opcionais, avalie construir o SQL na ferramenta com binds, ou uma function que devolve `SYS_REFCURSOR` montado com binds ([REF CURSOR](../09-plsql-avancado/10-ref-cursor.md)).

## Datas

- **Faixa semiaberta**: `data >= :inicio AND data < :fim + 1`. A coluna `DATE` do Oracle tem hora; `BETWEEN :inicio AND :fim` com `:fim` sem hora perde o último dia depois de 00:00 (**Testado**: o pedido de 11/03 às 21:12 some com `BETWEEN DATE '2025-03-11' AND DATE '2025-03-11'`).
- **Tipo do bind**: parâmetro `java.util.Date` ou `java.sql.Timestamp` costuma chegar ao Oracle como `TIMESTAMP`. Comparado a uma coluna `DATE`, o Oracle converte a **coluna**: o predicado vira `INTERNAL_FUNCTION("DATA_PEDIDO") >= ...` e o índice da data deixa de servir para a faixa (**Testado** com `EXPLAIN PLAN`, 21c e 26ai, [07-relatorios.sql](07-relatorios.sql)). Correções: declarar o parâmetro como `java.sql.Date` quando a coluna é `DATE` e a hora não importa, ou converter o **bind** na consulta (`CAST($P{DATA_INICIO} AS DATE)`), nunca a coluna. O mesmo vale para qualquer aplicação JDBC ([Java e JDBC](../18-integracoes/03-java-jdbc.md)).
- **Fuso**: `SYSDATE` é a hora do sistema operacional do servidor do banco; a JVM da ferramenta tem o fuso dela; o usuário, o dele. "Vendas de hoje" calculado com `SYSDATE` num servidor em UTC começa às 21h do dia anterior no horário de Brasília. Decida qual relógio vale e use-o explicitamente ([datas e intervalos](../03-expressoes-e-condicoes/04-datas-e-intervalos.md)).

## Performance

| Sintoma | Causa comum | Correção |
|---|---|---|
| Relatório lento com muitos grupos | A ferramenta recebe milhares de linhas para somar no layout | Agregar no SQL (`GROUP BY`, `ROLLUP`) e mandar só o que é exibido ([modelagem analítica](06-modelagem-analitica-e-bi.md)) |
| Lento só com subrelatório | Subrelatório roda **uma consulta por linha** do principal (N+1): 500 pedidos = 501 consultas | Trazer os detalhes na consulta principal (join, `LISTAGG`, `KEEP (DENSE_RANK ...)`) ou numa única consulta do subrelatório com todos os pedidos |
| Lento em produção, rápido no teste | Volume, estatísticas, bind TIMESTAMP, filtro opcional | Plano real com `DBMS_XPLAN.DISPLAY_CURSOR` ([display cursor](../11-performance/03-display-cursor.md)) e o [playbook de lentidão](../playbooks/08-lentidao.md) |
| Total do rodapé diferente do sistema | Soma de valores já arredondados, contagem distinta somada, cancelados incluídos | Calcular os totais no banco, no mesmo nível da regra |

A parte 3 do script mostra o padrão "detalhe sem subrelatório": quantidade de itens, item mais caro e lista de produtos por pedido numa consulta só.

## Testar o SQL fora da ferramenta

1. Copie a consulta do `.jrxml` (ou da tela do ERP) para o SQL*Plus, SQLcl ou DataGrip.
2. Troque cada `$P{X}` por um bind `:x` e declare os valores (`VARIABLE` no SQL*Plus; o DataGrip pergunta os binds ao executar).
3. Confira o resultado com uma consulta de referência independente (o total do mês por outra rota).
4. Veja o plano com os binds reais.
5. Guarde a consulta e os valores de teste no repositório junto do `.jrxml`: a próxima alteração tem com o que comparar.

## Onde colocar a lógica

**Recomendação**: regra de negócio (o que é "venda líquida", o que entra no relatório) numa **view** ou function do banco, consumida pelo relatório e por outros consumidores. Fórmula só de apresentação (formatar, concatenar rótulo) na ferramenta. Lógica de negócio espalhada em expressões do layout — `$F{VALOR} * (1 - $F{DESC}/100)` — não é testável, não é reaproveitável e diverge da próxima tela que calcular o mesmo valor ([playbook de cálculo divergente](../playbooks/11-calculo-divergente.md)).

## Documentação oficial

- [SQL Tuning Guide — Data Type Conversion and Implicit Conversion](https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/index.html)
- [JDBC Developer's Guide — Datetime Data Types](https://docs.oracle.com/en/database/oracle/oracle-database/19/jjdbc/index.html)
- Documentação do JasperReports Library, capítulo de consultas e parâmetros (sintaxes `$P{}`, `$P!{}`, `$X{}`)

## Veja também

- [Modelagem analítica e BI](06-modelagem-analitica-e-bi.md)
- [Automação de relatórios e exportações](08-automacao-de-relatorios.md)
- [Bind variables](../11-performance/07-bind-variables.md)
- [Conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md)
- [Quando o índice é usado](../11-performance/06-quando-o-indice-e-usado.md)
- [Playbook 08 — lentidão](../playbooks/08-lentidao.md)
