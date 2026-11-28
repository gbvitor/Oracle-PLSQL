# Playbook 07 — Erro em procedure, trigger ou job

Uma rotina PL/SQL falha: na tela do usuário, no log da integração, no histórico de um job noturno. A mensagem diz **o que** aconteceu e a pilha diz **onde**; quase nunca diz **com qual dado**. Este playbook vai da mensagem à linha de dado que provoca o erro, reproduz sem efeito colateral e corrige o mínimo.

Script: [07-erro-procedure-trigger-job.sql](07-erro-procedure-trigger-job.sql).

## Sintoma típico

- `ORA-01476`, `ORA-01403`, `ORA-01422`, `ORA-06502`, `ORA-20xxx` numa tela ou numa integração, com várias linhas `ORA-06512`.
- Job que "parou de rodar" ou roda e não faz nada.
- Erro que acontece só com **alguns** registros, ou só em **lote**, ou só à noite.
- "Funcionou ontem": mudou o dado, o código, o privilégio ou o volume.

## Perguntas iniciais

1. Qual é a **mensagem completa**, com todas as linhas `ORA-06512`? Captura de tela cortada perde a pilha; peça o texto.
2. O erro é **sempre** ou **intermitente**? Intermitente quase sempre é dado específico, concorrência ou volume.
3. O que mudou: código (`LAST_DDL_TIME`, [playbook 02](02-objeto-dependencias-versao.md)), dado (registro novo com valor inesperado), ambiente (privilégio, parâmetro, versão)?
4. A rotina grava? Então a reprodução precisa terminar em `ROLLBACK`.
5. Há tratamento `WHEN OTHERS` que engole o erro e devolve outra coisa? (O erro real pode ter acontecido antes do que aparece.)

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Dado específico (zero, nulo, texto não numérico, data inválida) | Rodar a rotina item a item registrando o parâmetro que falha | Falha para qualquer parâmetro |
| `SELECT INTO` sem linha (`ORA-01403`) ou com várias (`ORA-01422`) | Rodar o `SELECT` com os parâmetros do caso | Uma linha exata ([SELECT INTO](../08-plsql-fundamentos/03-select-into.md)) |
| Tamanho de variável (`ORA-06502`) | Valor maior que o `VARCHAR2(n)`/`NUMBER(p)` da variável | Tipos ancorados com `%TYPE` |
| Tabela mutante (`ORA-04091`), só em lote | Falha com `INSERT ... SELECT`/`UPDATE` de várias linhas, funciona com uma | Trigger sem consulta à própria tabela ([tabela mutante](../09-plsql-avancado/05-tabela-mutante.md)) |
| Objeto inválido ou estado de package descartado (`ORA-04068`, `ORA-06508`) | `USER_OBJECTS.STATUS`; deploy recente | Tudo `VALID`, sem deploy |
| Privilégio via role dentro de rotina definer (`ORA-00942`/`ORA-01031` só na procedure) | Mesmo SQL funciona solto e falha na procedure | Grant direto ([AUTHID](../09-plsql-avancado/14-authid.md)) |
| Job sem rodar: desabilitado, janela, falhas consecutivas, `job_queue_processes` | `USER_SCHEDULER_JOBS` (`ENABLED`, `STATE`, `FAILURE_COUNT`) | Execuções recentes `SUCCEEDED` |
| Erro mascarado por `WHEN OTHERS THEN NULL` | Ler o fonte; nada no log apesar do efeito ausente | Tratamento relança com `RAISE` |

## Coleta de evidências

### 1. Ler a pilha

```
ORA-01476: o divisor é igual a zero
ORA-06512: em "LAB.TMP_PB07_CALCULO", line 4     ← onde o erro nasceu (MEDIO)
ORA-06512: em "LAB.TMP_PB07_CALCULO", line 12    ← quem chamou (PRECO_MEDIO_PEDIDO)
ORA-06512: em "LAB.TMP_PB07_CALCULO", line 19    ← quem chamou esse (TODOS)
ORA-06512: em line 1                             ← o bloco que o usuário rodou
```

A primeira linha é o erro; cada `ORA-06512` é uma chamada, **de dentro para fora**. O número é a linha do **corpo** da package (`USER_SOURCE` com `TYPE = 'PACKAGE BODY'`). **Testado** (21c e 26ai): uma mesma linha pode aparecer duas vezes (cursor `FOR` e chamada); a ordem é o que importa. Detalhes em [rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md).

### 2. Achar o dado

A pilha leva à linha de código; o dado vem de rodar a rotina **por unidade** (pedido, item, documento) com um tratamento que imprime o parâmetro e o backtrace. No exemplo, só o pedido 1013 falha, e a consulta direta acha o item com quantidade zero. É o padrão que o log de produção deveria seguir: **todo erro registrado com os parâmetros de entrada** ([log e auditoria](../16-mini-projetos/04-log-e-auditoria/README.md)).

### 3. Reproduzir sem efeito

`SAVEPOINT` → chamada com os mesmos parâmetros → `ROLLBACK TO`. Em ambiente de teste com cópia dos dados, sempre. Em produção, só para rotina de leitura, ou com autorização e certeza de que ela não faz `COMMIT` nem chama nada autônomo (transação autônoma e `COMMIT` interno não respeitam o seu `ROLLBACK` — [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md)).

### 4. Job: a evidência está no histórico

Ninguém vê a tela de um job. `USER_SCHEDULER_JOB_RUN_DETAILS` guarda status, `ERROR#` e, desde o 12.2, a coluna `ERRORS` com a pilha; `USER_SCHEDULER_JOBS` mostra `ENABLED`, `STATE`, `RUN_COUNT`, `FAILURE_COUNT` e a próxima execução. Job com `max_failures` atingido é desabilitado sozinho e para de aparecer como problema ([DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md)).

### 5. Lote: DML error logging

Carga de milhares de linhas que falha "em algum lugar": `DBMS_ERRLOG.CREATE_ERROR_LOG` + `LOG ERRORS INTO ... REJECT LIMIT UNLIMITED` grava as linhas rejeitadas com o código e a mensagem, e o resto entra. Serve para **achar** a linha ruim; manter em produção exige rotina que leia e trate a tabela de erros, senão os rejeitados somem em silêncio ([DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md)). Para coleções em PL/SQL, o equivalente é `FORALL ... SAVE EXCEPTIONS` ([BULK e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md)).

## Árvore de decisão

```mermaid
flowchart TD
    A[Erro reportado] --> B[Obter mensagem e pilha completas]
    B --> C{Objeto VALID e sem deploy recente?}
    C -->|não| D[Playbook 02: versão, invalidação, ORA-04068]
    C -->|sim| E{Falha para todos os parâmetros?}
    E -->|sim| F[Erro de código, privilégio ou ambiente]
    E -->|não| G[Rodar por unidade com log de parâmetro]
    G --> H[Dado específico: corrigir dado ou tratar o caso]
    F --> I{Só em lote?}
    I -->|sim| J[Tabela mutante, volume, concorrência]
    I -->|não| K{Só na procedure, solto funciona?}
    K -->|sim| L[Privilégio via role / AUTHID]
    K -->|não| M[Ler o código na linha da pilha]
```

## Correção mínima e segura

- **Dado inválido**: corrija o dado (com backup, como nos playbooks [04](04-integridade-de-estoque.md) e [06](06-duplicidades-e-orfaos.md)) **e** impeça que ele volte (constraint, validação na entrada). Tratar só no código esconde o problema para a próxima rotina.
- **Caso não previsto pelo código**: trate o caso explicitamente (`NULLIF`, `NO_DATA_FOUND` com decisão de negócio), nunca com `WHEN OTHERS THEN NULL`.
- **Job desabilitado**: corrija a causa, depois `DBMS_SCHEDULER.ENABLE` e verifique a próxima execução; avalie se as execuções perdidas precisam ser recuperadas.
- Toda alteração de código passa pelo fluxo de implantação ([playbook 12](12-teste-producao-implantacao.md)).

## Validação

- O caso que falhava roda; um caso que funcionava continua funcionando (teste de regressão — de preferência automatizado, [utPLSQL](../09-plsql-avancado/17-utplsql.md)).
- Job: próxima execução `SUCCEEDED` no histórico.
- Nenhum erro novo no log nas execuções seguintes.

## Como evitar a recorrência

- Log de erro com parâmetros e `FORMAT_ERROR_BACKTRACE`, gravado em transação autônoma, em toda rotina de entrada ([mini-projeto de log](../16-mini-projetos/04-log-e-auditoria/README.md)).
- Monitoramento de jobs: falhas, jobs desabilitados, jobs que não rodam há mais que o esperado ([automação](../19-automacao-e-dados/README.md)).
- Constraints no banco para as regras de dado que o código assume.
- Revisão de código que proíba `WHEN OTHERS` sem `RAISE` ([engenharia de software](../20-engenharia-de-software/README.md)).

## Veja também

- [Exceções](../08-plsql-fundamentos/09-excecoes.md) e [RAISE e SQLERRM](../08-plsql-fundamentos/10-raise-e-sqlerrm.md)
- [Escopo e propagação de exceções](../08-plsql-fundamentos/11-escopo-e-propagacao.md)
- [Rastreamento de erro](../09-plsql-avancado/13-rastreamento-de-erro.md)
- [DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md)
- [DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md)
- [Erros ORA- mais comuns](../referencias/04-erros-ora.md)
- [Playbook 02 — Objeto e versão implantada](02-objeto-dependencias-versao.md)
