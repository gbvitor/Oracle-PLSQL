# Panorama honesto: onde a IA ajuda e onde falha em SQL e PL/SQL

## O que é

Modelos de linguagem (LLMs) escrevem SQL plausível muito rápido. **Plausível** é a palavra: o texto tem a forma certa, mas o modelo não conhece o seu banco, os seus dados nem as regras do seu negócio, a não ser pelo que você contar. Este tópico separa as tarefas em que a IA economiza tempo de verdade das tarefas em que ela produz erro com cara de acerto.

## Onde ajuda

| Tarefa | Por que funciona | Cuidado |
|---|---|---|
| Rascunho de consulta a partir de uma descrição **e do schema** | Junção, agregação e analíticas são padrões bem conhecidos | Sem o schema real, inventa nomes de coluna ([contexto](02-contexto-de-schema.md)) |
| Explicar um plano de execução (`DBMS_XPLAN`) | Leitura de operações e cardinalidades é padronizada | Precisa do plano **real** com `ALLSTATS LAST`, não do estimado ([lendo um plano](../11-performance/04-lendo-um-plano.md)) |
| Explicar código legado | Lê um package de 3 mil linhas e resume em minutos | Resume o que o código faz, não o que deveria fazer |
| Gerar testes (utPLSQL) e casos de borda | Lista NULL, zero, vazio, limite, duplicidade melhor que pressa humana | Os valores esperados quem confirma é você ([testes](../20-engenharia-de-software/05-testes.md)) |
| Documentação de tabelas e rotinas | Texto a partir de DDL e comentários | Só descreve o que está declarado |
| Revisão de código contra uma lista | Acha `WHEN OTHERS THEN NULL`, SQL dinâmico concatenado, commit em loop | Use a lista de [antipadrões](../20-engenharia-de-software/06-antipadroes.md) como critério explícito |
| Tradução entre dialetos | `TOP`→`FETCH FIRST`, `ISNULL`→`NVL`, `LIMIT`→`FETCH` | Diferenças semânticas (string vazia = NULL no Oracle) passam despercebidas ([outros SGBDs](../14-sgbds/README.md)) |
| Ler uma pilha de erro ORA- | Mensagens são públicas e bem documentadas | A causa no **seu** caso exige olhar os dados ([erros ORA-](../referencias/04-erros-ora.md)) |

## Onde falha (e como cada falha aparece)

| Falha | Como aparece | Defesa |
|---|---|---|
| **Funções e opções inventadas** | `DBMS_UTILITY.ALGUMA_COISA` que não existe; parâmetro de `DBMS_STATS` com nome errado | Conferir na documentação ou compilar num banco de teste |
| **Colunas presumidas** | `WHERE cliente.status = 'A'` numa tabela sem `status` | Dar o schema real; compilar antes de ler o resto |
| **Versão errada** | Sintaxe do 23ai (`IF NOT EXISTS`, `BOOLEAN` em SQL, `SELECT` sem `FROM`) para um 19c | Dizer a versão no pedido; testar no 19c |
| **Semântica do negócio** | Soma valor bruto quando o relatório pede líquido; conta pedido cancelado | Só quem conhece a operação valida ([roteiro de descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)) |
| **Performance não medida** | "Este índice vai acelerar" sem plano nem volume | Medir antes e depois ([performance](../11-performance/README.md)) |
| **Correção de dados "óbvia"** | `UPDATE` sem a investigação da causa, que volta a quebrar amanhã | [Playbooks](../playbooks/README.md): causa provada antes da correção |
| **Confiança uniforme** | O texto errado soa tão seguro quanto o certo | Tratar toda saída como hipótese |

## Quando usar e quando evitar

- **Use** para ir mais rápido no que você consegue **conferir**: rascunho, explicação, lista de casos de teste, revisão contra critérios.
- **Evite** delegar o que você não consegue verificar: conclusão sobre causa de divergência de dados, decisão de corrigir produção, afirmação sobre licença ou comportamento de versão.
- **Recomendação:** a regra prática é a mesma de qualquer colega novo e muito rápido: o trabalho dele entra depois de revisado e testado, nunca direto em produção. O fluxo está em [03 — fluxo verificável](03-fluxo-verificavel-e-prompts.md).

## Armadilhas

- **Mandar dado real para um serviço externo.** Consulta com resultado de clientes, plano com valores de bind, log com documento: tudo isso é dado. Veja o que nunca enviar em [02](02-contexto-de-schema.md#o-que-nunca-enviar).
- **Aceitar o SQL porque "rodou".** Rodar sem erro não quer dizer resultado certo: compare com um resultado conhecido.
- **Pedir "otimize esta consulta" sem plano real.** A resposta será genérica.

## Veja também

- [Contexto de schema para o modelo](02-contexto-de-schema.md)
- [Fluxo verificável e prompts-modelo](03-fluxo-verificavel-e-prompts.md)
- [Agentes, MCP e riscos](04-agentes-e-mcp.md)
- [Antipadrões](../20-engenharia-de-software/06-antipadroes.md)
- [Glossário bilíngue](../referencias/05-glossario.md)
