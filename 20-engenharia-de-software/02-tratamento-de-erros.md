# Arquitetura de tratamento de erros

[Exceções](../08-plsql-fundamentos/09-excecoes.md), [RAISE e SQLERRM](../08-plsql-fundamentos/10-raise-e-sqlerrm.md), [propagação](../08-plsql-fundamentos/11-escopo-e-propagacao.md) e [backtrace](../09-plsql-avancado/13-rastreamento-de-erro.md) explicam o mecanismo. Este tópico trata da **política**: num sistema com dezenas de packages, quem captura, quem traduz, quem registra e o que o usuário vê.

## Três perguntas, três lugares

| Pergunta | Onde responder | Como |
|---|---|---|
| **O que este erro significa aqui?** | Na camada onde ele nasce com significado: quase sempre a [camada de dados](01-arquitetura-de-codigo.md) | Capturar a exceção **específica** (`NO_DATA_FOUND`, `DUP_VAL_ON_INDEX`) e relançar como erro de domínio: "pedido não encontrado" |
| **O que eu faço com ele?** | Em lugar nenhum no meio. O meio deixa passar | Sem `EXCEPTION` nas camadas intermediárias, salvo quando há ação real (desfazer até um savepoint, tentar alternativa) |
| **Quem precisa saber?** | Na **borda**: o ponto de entrada chamado por tela, job, API ou integração | O único `WHEN OTHERS`: registra o inesperado e devolve ao chamador uma mensagem adequada |

```mermaid
flowchart LR
    D["Dados<br/>NO_DATA_FOUND → ORA-20401<br/>(traduz)"] --> M["Regra / serviço<br/>sem handler<br/>(deixa passar)"]
    M --> B{"Borda<br/>WHEN OTHERS"}
    B -->|"-20400..-20499<br/>erro de negócio"| U1["RAISE<br/>mensagem vai ao usuário"]
    B -->|"qualquer outro<br/>inesperado"| L["registra pilha + backtrace<br/>(transação autônoma)"]
    L --> U2["ORA-20999<br/>'Informe a ocorrência N'"]
```

## Catálogo de códigos

`RAISE_APPLICATION_ERROR` aceita códigos de **-20000 a -20999**. Mil números para o sistema inteiro, inclusive para produtos de terceiros instalados no mesmo banco. Sem catálogo, o mesmo código acaba significando duas coisas.

| Prática | Motivo |
|---|---|
| Uma package de erros por sistema (ou por módulo), com constantes e exceções nomeadas (`PRAGMA EXCEPTION_INIT`) | O código vira nome: `WHEN tmp_erros.e_pedido_inexistente` em vez de `WHEN OTHERS THEN IF SQLCODE = -20401` |
| **Faixas** por natureza | `-20400..-20499` negócio (mensagem segura para o usuário), `-20999` interno. A borda decide o tratamento pela faixa, sem conhecer cada código |
| Faixas por módulo quando o sistema é grande | Estoque `-201xx`, faturamento `-202xx`... Evita colisão entre equipes |
| Texto montado num lugar só (`levantar(codigo, contexto)`) | Mensagem consistente; tradução para outro idioma num ponto |
| Documentar o catálogo junto do código (comentário na spec ou tabela de erros) | É contrato com quem chama: a tela e a integração reagem a esses números |

Em ERPs e produtos de mercado, verifique antes quais faixas o produto já usa (`SELECT ... FROM all_source WHERE text LIKE '%RAISE_APPLICATION_ERROR%-20%'` dá uma ideia), para a customização não colidir com o produto.

## Mensagem para o usuário × diagnóstico

São públicos diferentes e não podem ser a mesma string:

| | Usuário | Suporte / desenvolvedor |
|---|---|---|
| Precisa de | O que aconteceu em termos do negócio e o que fazer | Código original, linha, pilha, parâmetros, momento, sessão |
| Exemplo | "Crédito insuficiente: disponível 0, pedido 100" | `ORA-01476` em `TMP_CALCULAR_RATEIO` linha 9, `p_id=1001 p_partes=0` |
| Para erro inesperado | "Erro interno. Informe ao suporte a ocorrência 1." | Tudo acima, gravado na ocorrência 1 |

O número da ocorrência liga os dois mundos sem vazar detalhe interno (nome de tabela, SQL, estrutura) para a tela, o que também é uma questão de **segurança**: mensagem de erro detalhada é um mapa do sistema para quem quer atacá-lo.

## RAISE, RAISE_APPLICATION_ERROR e a pilha

| Forma | Pilha que o chamador recebe | Quando |
|---|---|---|
| `RAISE;` | O mesmo erro, com a pilha original | Relançar sem mudar nada (o handler só registrou ou limpou recurso) |
| `RAISE_APPLICATION_ERROR(n, msg)` | **Só** o erro novo | Traduzir: a causa técnica não interessa a quem recebe |
| `RAISE_APPLICATION_ERROR(n, msg, TRUE)` ou `keeperrorstack => TRUE` | O erro novo **em cima** do original | Acrescentar contexto sem perder a causa |

O terceiro parâmetro se chama `KEEPERRORSTACK` (declarado em `DBMS_STANDARD`; confira em `ALL_ARGUMENTS`). O nome `keep_errors`, comum em artigos, não existe: `keep_errors => TRUE` falha com PLS-00306. Na dúvida, passe por posição (**Testado** em 21c e 26ai).

Leia o backtrace **antes** de qualquer outra operação no handler, e no primeiro handler que pegar o erro: o script grava `SQLCODE`, `FORMAT_ERROR_STACK` e `FORMAT_ERROR_BACKTRACE` na declaração da function autônoma de registro, e o log mostra a linha 9 de `TMP_CALCULAR_RATEIO`, onde a divisão por zero aconteceu, embora o erro tenha sido capturado duas chamadas acima.

## A transação depois do erro

O tratamento de erro decide também o que fica gravado:

- Erro que **sobe sem tratamento** até o cliente: o Oracle desfaz o que a chamada fez (atomicidade da chamada; ver [propagação](../08-plsql-fundamentos/11-escopo-e-propagacao.md)).
- Erro **tratado** sem `RAISE`: nada é desfeito. O trabalho pela metade fica pendente e o próximo `COMMIT` de alguém o grava.
- Log comum (`INSERT` sem autonomia) some junto com o rollback da chamada. Por isso o registro é [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md).

Por isso `WHEN OTHERS THEN NULL` é tão perigoso: além de esconder o erro, **deixa dado parcial** na transação.

## WHEN OTHERS: onde é legítimo

| Situação | Legítimo? |
|---|---|
| Borda que registra e relança/traduz | Sim. É o padrão deste tópico |
| Liberar recurso (fechar cursor, `UTL_FILE.FCLOSE`) e relançar | Sim |
| Processamento em lote que registra a linha ruim e **continua**, com contagem de erros e limite | Sim, se o erro fica registrado e o resultado final informa quantas falharam. Considere [`SAVE EXCEPTIONS`](../09-plsql-avancado/08-bulk-collect-forall.md) ou [DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md) |
| "Para não dar erro na tela" | Não |
| Ignorar `DROP` de objeto inexistente em script de instalação | Aceitável, mas capture **o código** (`IF SQLCODE != -942 THEN RAISE`); no 23ai, `DROP ... IF EXISTS` |

O compilador ajuda: com `PLSQL_WARNINGS = 'ENABLE:ALL'`, um `WHEN OTHERS` que não termina em `RAISE` ou `RAISE_APPLICATION_ERROR` gera **PLW-06009**. Com `'ERROR:06009'`, o aviso vira erro (PLS-06009) e o objeto fica `INVALID`: um pipeline de CI que compila com essa configuração barra o antipadrão automaticamente ([CI/CD](08-ci-cd.md)). **Testado** em 21c e 26ai; os dois emitem também PLW-05018 (unidade sem `AUTHID` explícito), que vale atender ou desligar seletivamente (`'DISABLE:05018'`).

## Armadilha: function em SQL e NO_DATA_FOUND

Uma function chamada **dentro de um SQL** que deixa escapar `NO_DATA_FOUND` não gera erro: o SQL interpreta como "sem valor" e a coluna sai `NULL`. **Testado**: `SELECT tmp_status_ingenuo(9999) FROM dual` devolve uma linha com `NULL`, sem erro. Num relatório, isso vira linha com campo em branco e ninguém descobre por quê.

Defesas:

- Traduzir `NO_DATA_FOUND` para um erro de aplicação (`-20401`) dentro da function, como em `tmp_status_pedido`; aí o SQL falha como deveria.
- Ou decidir explicitamente que "não achou" é `NULL` (`WHEN NO_DATA_FOUND THEN RETURN NULL`), e documentar. O problema não é devolver `NULL`; é devolver `NULL` sem ninguém ter decidido isso.

## Exemplo executável

[02-tratamento-de-erros.sql](02-tratamento-de-erros.sql):

1. Package `tmp_erros` com constantes, exceções nomeadas, faixas e `levantar`.
2. Function autônoma de registro que guarda código, pilha e backtrace e devolve o número da ocorrência.
3. Camada de dados que traduz `NO_DATA_FOUND`; camada do meio sem handler; borda com o único `WHEN OTHERS`.
4. Os três desfechos: sucesso, erro de negócio (ORA-20401, ORA-20402) com a mensagem original, erro inesperado (ORA-01476) virando "ocorrência 1" com o diagnóstico completo no log.
5. O terceiro parâmetro de `RAISE_APPLICATION_ERROR` empilhando ORA-20998 sobre ORA-01476.
6. A armadilha da function em SQL.
7. PLW-06009 como aviso e como erro.

## Armadilhas

- **Registrar em todas as camadas**: o mesmo erro aparece cinco vezes no log, cada uma com um backtrace mais curto. Registre uma vez, na borda (ou no primeiro handler, se ele não relançar).
- **`SQLERRM` truncado**: tem até 512 bytes; `FORMAT_ERROR_STACK`, até 2000. Para diagnóstico, guarde os dois do `DBMS_UTILITY`.
- **Erro dentro do handler**: se o registro do log falhar (tablespace cheio), o erro original se perde. Decida se o log pode derrubar o processo ([mini-projeto de log](../16-mini-projetos/04-log-e-auditoria/README.md) discute a escolha).
- **Código de erro reaproveitado** para outra situação "porque estava livre": quebra quem trata o código antigo.
- **Mensagem com dado sensível** (documento, valor de salário) indo para a tela ou para um log que muita gente lê.

## Documentação oficial

- [PL/SQL Language Reference — PL/SQL Error Handling](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-error-handling.html)
- [PL/SQL Language Reference — Compile-Time Warnings](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-error-handling.html)
- [PL/SQL Packages and Types Reference — DBMS_UTILITY](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_UTILITY.html)
- [Database Reference — PLSQL_WARNINGS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/PLSQL_WARNINGS.html)

## Veja também

- [Exceções: pré-definidas, nomeadas, de aplicação](../08-plsql-fundamentos/09-excecoes.md)
- [Rastreamento de erro: backtrace e UTL_CALL_STACK](../09-plsql-avancado/13-rastreamento-de-erro.md)
- [Transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md)
- [Instrumentação e observabilidade](03-instrumentacao.md)
- [Antipadrões](06-antipadroes.md)
- [Erros ORA- mais comuns](../referencias/04-erros-ora.md)
- [Mini-projeto: log e auditoria](../16-mini-projetos/04-log-e-auditoria/README.md)
