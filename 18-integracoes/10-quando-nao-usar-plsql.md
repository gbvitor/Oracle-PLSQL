# Onde colocar a lógica: PL/SQL ou aplicação

Não existe resposta universal, e as duas escolas têm argumentos sérios. Este tópico apresenta os dois lados e um critério de decisão por tipo de lógica.

## As duas escolas

**Banco "grosso"** (*thick database*, SmartDB): o banco guarda dados **e** as regras que os protegem. A aplicação chama uma API em PL/SQL (packages); nunca faz `INSERT` direto nas tabelas.

- A favor: a regra vale para **todos** os caminhos (tela, importação, integração, script de correção); menos round-trips ([princípios](01-principios.md)); transação e travas controladas num lugar só; o código fica perto dos dados que lê; PL/SQL é estável há décadas e sobrevive a trocas de framework.
- Contra: menos gente sabe PL/SQL do que Java/Python/TypeScript; ferramentas de teste, revisão e CI menos difundidas; escalar CPU do banco custa caro (licença por core); portabilidade para outro SGBD quase nula.

**Banco "fino"**: o banco guarda dados e constraints; a regra fica na aplicação (ORM, camada de serviço).

- A favor: uma linguagem só no time; ecossistema de bibliotecas, testes e observabilidade; escala horizontal barata de servidores de aplicação; independência do fornecedor do banco.
- Contra: cada novo caminho de escrita (outro serviço, importação, correção manual) precisa reimplementar ou contornar a regra; N+1 e transações espalhadas são o defeito mais comum; a integridade depende de disciplina.

**Recomendação**: na prática, a maioria dos sistemas maduros é híbrida. O que a escolha precisa é ser **deliberada e documentada** por tipo de lógica, não decidida em cada tela.

## Critério por tipo de lógica

| Lógica | Lugar recomendado | Por quê |
|---|---|---|
| Integridade estrutural: obrigatoriedade, unicidade, domínio, referência | **Constraint declarativa** (`NOT NULL`, `CHECK`, `UNIQUE`, `FK`) | Vale sempre, é verificada pelo otimizador, custa pouco; nem PL/SQL nem aplicação substituem ([constraints](../07-ddl-e-objetos/02-constraints.md)) |
| Regra que envolve várias linhas/tabelas e precisa valer para todos os caminhos (saldo não negativo, limite de crédito) | PL/SQL (package de API) com trava adequada | Concorrência: a verificação e a gravação precisam estar na mesma transação, com `SELECT ... FOR UPDATE` ([mini-projeto de estoque](../16-mini-projetos/01-estoque/README.md)) |
| Processamento em massa sobre dados que já estão no banco (fechamento, recálculo, carga) | SQL puro; PL/SQL com `BULK`/`FORALL` quando SQL não basta | Trafegar milhões de linhas para a aplicação e de volta é o pior caso de round-trip |
| Orquestração entre sistemas, chamadas HTTP, filas externas | Aplicação | Rede dentro da transação do banco segura travas e não tem rollback ([tópico 07](07-http-de-dentro-do-banco.md)) |
| Parsing de formatos complexos (PDF, Excel, imagens, XML assinado) | Aplicação | Bibliotecas maduras; PL/SQL faria na mão e mal |
| CPU intensiva sem acesso a dados (criptografia pesada, cálculo científico, IA) | Aplicação | CPU do banco é a mais cara da arquitetura |
| Regra de apresentação e fluxo de tela | Aplicação | Muda com a interface, não com o dado |
| Validação de formato de entrada (e-mail, CPF) | Os dois: aplicação para a experiência do usuário, banco (CHECK ou API) como garantia | Defesa em profundidade |
| Auditoria de quem mudou o quê | Banco (trigger, auditoria unificada) | Pega também quem acessa por fora da aplicação ([auditoria](../13-administracao/12-auditoria.md)) |
| Relatório analítico | SQL (views, materialized views) consumido pela ferramenta de BI | O banco agrega melhor e mais perto dos dados |

## Sinais de que a lógica está no lugar errado

No banco, mas deveria estar fora:

- Package chamando `UTL_HTTP` dentro de trigger.
- Montagem de HTML, e-mail formatado ou planilha em PL/SQL com centenas de linhas de concatenação.
- Laço PL/SQL linha a linha fazendo o que um `UPDATE` com join faria ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)).
- Lógica que só uma tela usa e muda a cada release da interface.

Fora, mas deveria estar no banco:

- O mesmo cálculo (preço com desconto, saldo) implementado em três serviços, com três resultados diferentes.
- "Verifica se existe; se não, insere" na aplicação, sem constraint `UNIQUE` — duplica sob concorrência.
- Laço na aplicação com um `SELECT` por item (N+1).
- Importação ou correção via script que "pula" as regras porque elas só existem no código da tela.

## Num ERP com customização

Em ERPs que permitem customizar em PL/SQL (triggers, procedures) **e** em scripts Java/BeanShell, a mesma decisão aparece em escala menor:

- Regra que precisa valer para qualquer origem de dados (tela, importação, integração) → banco.
- Regra de uma tela ou ação específica, com mensagem para o usuário → script da ação.
- Trigger em tabela do próprio ERP: verifique antes o que já existe (`ALL_TRIGGERS`, ordem de disparo, tabela mutante) e o que acontece numa atualização de versão do produto ([triggers](../09-plsql-avancado/04-triggers.md), [roteiro de descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)).
- Nunca `COMMIT` dentro de trigger ou de rotina chamada no meio de uma transação do ERP ([Java/JDBC](03-java-jdbc.md)).

## Perguntas para decidir

1. Quantos caminhos diferentes gravam este dado hoje? E daqui a dois anos?
2. A regra depende de outras linhas que podem mudar ao mesmo tempo (concorrência)?
3. Quanto dado precisa trafegar para executar a regra fora do banco?
4. A regra precisa de algo que só existe fora (rede, biblioteca, arquivo)?
5. Quem vai manter isto, e em que linguagem esse time testa e revisa código?
6. Como isto vai ser testado automaticamente? ([20 — Engenharia de software](../20-engenharia-de-software/README.md))

Se 1 e 2 pesam, o banco ganha. Se 4 e 5 pesam, a aplicação ganha. Se 3 pesa, quase sempre o banco.

## Veja também

- [Princípios de integração](01-principios.md)
- [Padrões de integração](09-padroes-de-integracao.md)
- [Packages](../09-plsql-avancado/03-packages.md)
- [API com utPLSQL (mini-projeto)](../16-mini-projetos/05-api-com-utplsql/README.md)
- [Comparação com outros SGBDs — linguagem procedural](../14-sgbds/09-linguagem-procedural.md)
