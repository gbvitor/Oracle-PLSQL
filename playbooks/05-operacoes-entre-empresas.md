# Playbook 05 — Operações entre empresas e filiais

Em grupo com várias empresas ou filiais no mesmo sistema, uma transferência gera **dois** registros: a saída na empresa que envia e a entrada na que recebe. No fechamento, a soma das saídas intercompany precisa bater com a soma das entradas (e com as contas de eliminação na consolidação). Quando não bate, é preciso parear documento por documento.

Script: [05-operacoes-entre-empresas.sql](05-operacoes-entre-empresas.sql).

## Sintoma típico

- "Transferências da matriz para a filial: R$ 5.050 de saída e R$ 2.330 de entrada em setembro."
- Estoque "em trânsito" que nunca zera.
- Consolidação contábil com saldo residual nas contas entre empresas.
- Mesma nota aparecendo duas vezes na entrada, ou entrada com valor diferente da saída.

## Perguntas iniciais

1. Qual é a **chave** que liga os dois lados? Número do documento do emitente + série + emitente + destinatário; chave de acesso da NF-e; id de transferência gravado nos dois. Sem chave confiável, o pareamento vira aproximação.
2. A entrada é gerada **automaticamente** a partir da saída (mesma transação, job, integração) ou **digitada**? Digitação traz erro de número; integração traz atraso e falha silenciosa.
3. O período do fechamento é por data de **saída** ou de **entrada**? Documento emitido no último dia e recebido no seguinte cai em meses diferentes.
4. Os dois lados usam a mesma unidade, o mesmo preço de transferência e a mesma regra de impostos?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Entrada não registrada (integração falhou, nota não escriturada) | Saída sem entrada em **qualquer** data | Par encontrado |
| Entrada no período seguinte | Par encontrado com data de entrada após o fim do período | Datas no mesmo período |
| Valor ou quantidade divergente (preço de transferência, imposto, unidade) | Par encontrado com diferença acima da tolerância | Diferença dentro da tolerância |
| Número digitado errado | Entrada sem saída + saída sem entrada com mesmo valor e data próxima | Sobras sem candidato |
| Entrada duplicada | Mesma chave com mais de uma entrada | `COUNT(*) = 1` por chave |
| Documento cancelado de um lado só | Status cancelado na saída e entrada ativa (ou o contrário) | Status coerentes |

## Coleta de evidências

1. **Totais de cada lado no período**: a divergência como o fechamento a vê.
2. **Pareamento pela chave**, filtrando o período **só na saída** e procurando a entrada em qualquer data. Se o filtro de período for aplicado nos dois lados, a entrada do mês seguinte aparece como "faltante" e a causa fica errada. O resultado classifica cada saída:

   ```
   CHAVE   VALOR_SAIDA VALOR_ENTRADA SITUACAO
   1-5001         1000          1000 OK
   1-5002         2500               SAIDA SEM ENTRADA
   1-5003          800           880 VALOR/QTD DIVERGENTE
   1-5004          300           300 ENTRADA EM OUTRO PERIODO
   1-5005          450               SAIDA SEM ENTRADA
   ```

3. **O lado inverso**: entradas sem saída. Sempre os dois sentidos ([anti-join](../15-casos-de-uso/05-anti-join.md)).
4. **Candidatos a par para as sobras**: mesma empresa, mesmo valor, data próxima. No exemplo, a saída 5005 e a entrada 5050 têm o mesmo valor e um dia de diferença: forte indício de número digitado errado. Indício, não prova: confirme no documento.

Tolerância de valor é parâmetro explícito (`:tolerancia`). Comparar dinheiro com igualdade exata entre dois sistemas que arredondam diferente gera falso alarme; tolerância grande demais esconde erro real.

## Árvore de decisão

```mermaid
flowchart TD
    A[Saídas ≠ entradas no período] --> B[Parear por chave, período só na saída]
    B --> C{Saída sem par em qualquer data?}
    C -->|sim| D{Há entrada sem saída de mesmo valor e data próxima?}
    D -->|sim| E[Erro de digitação da chave: corrigir o documento]
    D -->|não| F[Entrada não registrada: integração ou escrituração]
    C -->|não| G{Par com valor/qtd diferente?}
    G -->|sim| H[Preço de transferência, imposto ou unidade]
    G -->|não| I{Entrada em outro período?}
    I -->|sim| J[Diferença temporal: trânsito, não erro]
    I -->|não| K[Conferir duplicidades e cancelamentos]
```

## Correção mínima e segura

- **Diferença temporal** (trânsito) não se corrige: documenta-se. O fechamento precisa de uma conta ou relatório de "em trânsito" que explique a diferença.
- **Entrada faltante**: gerar a entrada pelo processo normal do sistema (reprocessar a integração, escriturar a nota), nunca inserindo linha direto na tabela.
- **Chave errada**: corrigir pelo processo do sistema (cancelar e relançar, ou a rotina de correção prevista). Correção direta em tabela de documento fiscal tem implicação legal e de auditoria.
- **Valor divergente**: decidir qual lado está certo com a área fiscal/contábil antes de qualquer ajuste.

## Validação

- Pareamento com todas as saídas `OK` ou explicadas (trânsito documentado).
- Nenhuma entrada sem saída.
- Totais do período conferidos com o fechamento contábil.

## Como evitar a recorrência

- Entrada gerada a partir da saída, com a chave copiada (nunca redigitada), e um id de transferência comum gravado nos dois documentos.
- Constraint única na chave da entrada (emitente + número + série + destinatário) para impedir duplicidade.
- Relatório diário de pareamento com as sobras de cada lado; integração que falha precisa deixar rastro ([integrações](../18-integracoes/README.md), [automação](../19-automacao-e-dados/README.md)).

## Veja também

- [Anti-join: o que existe de um lado e não do outro](../15-casos-de-uso/05-anti-join.md)
- [Outer join](../05-consultas/02-outer-join.md)
- [EXISTS e NOT EXISTS](../03-expressoes-e-condicoes/12-exists.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
- [Playbook 03 — Divergência de dados](03-divergencia-de-dados.md)
- [Playbook 04 — Integridade de estoque](04-integridade-de-estoque.md)
- [Playbook 06 — Duplicidades e órfãos](06-duplicidades-e-orfaos.md)
