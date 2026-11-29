# Playbook 11 — Cálculo acumulado ou regra de negócio divergente

A comissão do vendedor difere da planilha do gerente em centavos. O acumulado do ano no painel não bate com a soma dos meses do relatório. O preço com desconto calculado pelo sistema não é o que o comercial esperava. Nesses casos os dados estão iguais nos dois lados; o que difere é a **regra**: onde arredondar, em que ordem aplicar descontos, como tratar empates numa janela, qual é a data de corte. Este playbook refaz o cálculo em SQL, etapa por etapa, até a regra que diverge ficar visível.

Script: [11-calculo-divergente.sql](11-calculo-divergente.sql).

## Sintoma típico

- Diferença pequena e "estranha" (R$ 0,01, R$ 0,02) que se acumula ao longo do mês.
- Acumulado que bate no fim do período e diverge nos dias intermediários.
- Valor igual para várias linhas seguidas num acumulado (empate na ordenação).
- Resultado que muda de uma execução para outra sem ninguém alterar dados.
- Fechamento "até o dia 28" que não inclui pedidos do próprio dia 28.

## Perguntas iniciais

1. Qual é a **fórmula oficial**, por escrito? Se não existe, a investigação começa por escrevê-la com quem é dono da regra.
2. Em que ponto se **arredonda**: em cada item, em cada documento, só no total? Com quantas casas, e com `ROUND` ou `TRUNC`?
3. Descontos, acréscimos e impostos são aplicados **em cascata** (um sobre o resultado do outro) ou **somados**? Em que ordem?
4. O acumulado é ordenado por quê? Essa ordem tem **desempate**?
5. A data de corte inclui o dia inteiro? A coluna tem hora?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Arredondamento por linha × no total | Calcular as duas formas lado a lado (consulta 2) | Diferença zero nas duas formas |
| `ROUND` × `TRUNC`, casas diferentes | Refazer com a outra função | Mesmo resultado |
| Descontos em cascata × somados | Consulta 3: 10% + 5% dá 14,5% ou 15% | Um desconto só |
| Janela com `RANGE` padrão em ordenação com empate | Mesmo acumulado repetido em linhas empatadas (consulta 4) | Ordenação única ou `ROWS` explícito |
| Ordem não determinística (`ORDER BY` sem chave única) | Resultado muda entre execuções; `ROW_NUMBER` diferente | `ORDER BY` termina em chave única |
| Data de corte com `<=` em coluna com hora | Contagem com `<= dia` × `< dia + 1` (consulta 5) | Coluna sem hora |
| Divisão por zero tratada de formas diferentes (`NULL` × 0) | Linhas com divisor zero contadas num lado só | Nenhum divisor zero |
| Agregação de percentuais (média de médias) | Média ponderada × média simples dão números diferentes | Mesma ponderação |
| Mudança de regra no meio do período | Acumulado mês a mês recalculado diverge a partir de um mês (consulta 6) | Divergência desde o primeiro mês |

## Coleta de evidências

1. **Uma coluna por etapa.** Bruto, desconto, líquido exato, líquido arredondado, percentual, comissão do item. Ponha o resultado ao lado da planilha de quem reclamou e compare **coluna a coluna**; a primeira coluna que difere é a etapa com a regra divergente.
2. **As duas formas de arredondar, lado a lado.** No schema de exemplo, a comissão arredondada por item e a arredondada no total diferem em 1 ou 2 centavos para 4 dos 5 vendedores (**Testado**). Nenhuma das duas está "errada"; só uma é a regra.
3. **Ordem dos descontos.** `1000 × 0,90 × 0,95 = 855` (cascata, 14,5% efetivo) contra `1000 × 0,85 = 850` (somados).
4. **Empates na janela.** `SUM() OVER (ORDER BY id_pedido)` sem `ROWS` usa o padrão `RANGE UNBOUNDED PRECEDING AND CURRENT ROW`: os três itens do pedido 1001 recebem o mesmo acumulado, 1045,5. Com `ORDER BY id_pedido, nr_item ROWS UNBOUNDED PRECEDING`, o acumulado cresce item a item. **Documentado**: [SQL Language Reference — Analytic Functions (windowing clause)](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/Analytic-Functions.html); detalhes em [janelas analíticas](../04-funcoes/09-analiticas-janelas.md).
5. **Data de corte.** `data_pedido <= DATE '2025-03-28'` exclui o pedido de 28/03 às 11:00; `< DATE '2025-03-28' + 1` inclui.
6. **Mês a mês.** Recalcular o acumulado mensal do zero e comparar com o valor que o sistema gravou ou exibe: a primeira linha diferente aponta o mês em que a regra ou o dado mudou ([acumulado mensal](../15-casos-de-uso/02-acumulado-mensal.md)).

## Árvore de decisão

```mermaid
flowchart TD
    A[Cálculo diverge] --> B[Escrever a fórmula oficial]
    B --> C[Refazer em SQL com colunas intermediárias]
    C --> D{Primeira coluna que difere?}
    D -->|líquido/valor| E[Arredondamento, ordem de descontos, casas]
    D -->|acumulado| F{Linhas empatadas com mesmo valor?}
    F -->|sim| G[RANGE padrão: usar ROWS e desempate]
    F -->|não| H{Diverge a partir de uma data?}
    H -->|sim| I[Data de corte, hora, mudança de regra]
    H -->|não| J[Ordem não determinística, filtro diferente: playbook 03]
    E --> K[Decidir a regra com o dono do negócio]
    G --> K
    I --> K
```

## Correção mínima e segura

- A correção é **na regra**, num lugar só: uma function ou view com a fórmula oficial, usada por todos os caminhos (tela, relatório, integração). Duas implementações da mesma regra divergem com o tempo.
- Valores **já pagos ou faturados** com a regra antiga não se recalculam em silêncio: a diferença é tratada como ajuste, com decisão do negócio e registro.
- Toda janela analítica de acumulado com `ROWS` explícito e `ORDER BY` terminando em chave única.

## Validação

- A planilha de referência e o SQL batem em **todas** as colunas, para um conjunto de casos que inclui os de borda: desconto zero, desconto máximo, empate de data, último dia do período, valor com terceira casa decimal 5.
- Teste automatizado da function da regra com esses casos ([utPLSQL](../09-plsql-avancado/17-utplsql.md), [engenharia de software](../20-engenharia-de-software/README.md)).

## Como evitar a recorrência

- Regra de cálculo escrita (documento ou comentário na function) com exemplo numérico: "pedido de 3 itens de R$ 33,335 → comissão R$ X".
- Casos de teste derivados de reclamações reais viram testes permanentes.
- Revisão de código com a pergunta: "esta janela tem `ROWS` e desempate?"

## Veja também

- [Funções numéricas: ROUND, TRUNC](../04-funcoes/02-numericas.md)
- [Analíticas: janelas](../04-funcoes/09-analiticas-janelas.md) e [ranking](../04-funcoes/07-analiticas-ranking.md)
- [Acumulado mensal](../15-casos-de-uso/02-acumulado-mensal.md)
- [Ranking com empate](../15-casos-de-uso/03-ranking-com-empate.md)
- [Mini-projeto 03 — Faturamento (parcelas com arredondamento na última)](../16-mini-projetos/03-faturamento/README.md)
- [Playbook 03 — Divergência de dados](03-divergencia-de-dados.md)
