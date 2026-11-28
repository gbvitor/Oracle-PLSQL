# Arquitetura de código PL/SQL: camadas, módulos e contratos

Código PL/SQL de produção raramente falha por sintaxe. Falha porque ninguém sabe **onde** uma regra está, porque uma mudança pequena invalida metade do schema, ou porque três procedures diferentes gravam a mesma tabela de três jeitos. Arquitetura, aqui, é decidir onde cada coisa mora e quem pode chamar quem.

Este tópico parte do que [packages](../09-plsql-avancado/03-packages.md) e [dependências](../09-plsql-avancado/15-dependencias.md) já explicam e trata de como organizar várias packages num sistema.

## Camadas

Uma divisão que funciona bem na maioria dos sistemas:

```mermaid
flowchart TD
    A[Chamadores: aplicação, tela do ERP, job, API REST, relatório] --> S
    S["Serviço / caso de uso<br/>orquestra, controla a transação<br/>ex.: svc_aprovacao.aprovar"] --> R
    S --> D
    R["Regra de negócio<br/>decide, calcula, valida<br/>sem DML, sem COMMIT"]
    D["API de dados<br/>única camada com DML<br/>nas tabelas do módulo"] --> T[(Tabelas)]
    S --> I["Integração<br/>HTTP, filas, arquivos<br/>isolada do resto"]
```

| Camada | Responsabilidade | Não faz |
|---|---|---|
| **Serviço** (caso de uso) | Uma rotina pública por operação de negócio (`aprovar`, `cancelar`, `faturar`). Chama as outras camadas, decide `COMMIT`/`ROLLBACK`, trava o que precisa travar | Cálculo de regra; SQL de DML direto |
| **Regra de negócio** | Cálculos e validações. Idealmente funções **puras**: recebem valores, devolvem resultado | DML; `COMMIT`; consultar tabela quando o valor pode vir por parâmetro |
| **API de dados** | Leitura e gravação das tabelas do módulo, com a regra de gravação única (normalização, valores derivados, auditoria) | Decidir se a operação é permitida pelo negócio |
| **Integração** | Conversa com o mundo de fora: HTTP, fila, arquivo, outro banco | Regra de negócio; ficar no meio de uma transação longa esperando rede |

O que a divisão compra:

- **Uma regra, um lugar.** O valor líquido do pedido é calculado em `api_pedidos.valor_pedido` e em nenhum outro lugar. Quando a regra muda, muda uma vez.
- **Teste sem banco cheio.** Uma regra pura (`credito_disponivel(limite, exposicao)`) é testada com `SELECT rn.credito_disponivel(5000, 4000) FROM dual`. Sem preparar cliente, pedido, item.
- **Transação previsível.** Se só o serviço faz `COMMIT`, quem lê o código sabe onde a unidade de trabalho termina. Procedure de nível baixo que faz `COMMIT` é um dos [antipadrões](06-antipadroes.md) mais caros: quebra a atomicidade de quem a chamou.
- **Análise de impacto pelo dicionário.** Com a regra "só `api_*` depende de tabela", uma consulta em `USER_DEPENDENCIES` mostra quem a viola (passo 5 do script).

**Recomendação**: comece com essa divisão, mas sem dogma. Num módulo de três rotinas, três packages são burocracia; uma package com seções bem separadas resolve. A separação vale quando o módulo cresce ou quando várias telas, jobs e integrações chamam a mesma regra.

### E a "API de tabela" (TAPI)?

Gerar uma package por tabela com `ins`, `upd`, `del`, `get` (o padrão TAPI) é comum e tem fãs e críticos:

| A favor | Contra |
|---|---|
| Um ponto único de gravação por tabela (auditoria, normalização) | Empurra a lógica para o chamador, que passa a fazer N chamadas linha a linha em vez de um SQL |
| Fácil de gerar automaticamente | Esconde o SQL, e o SQL é o que o Oracle sabe otimizar |
| | Uma operação de negócio que toca 4 tabelas vira 4 APIs + cola |

**Recomendação**: prefira APIs por **operação de negócio** (`registrar_pagamento`, `transferir_saldo`), com SQL de conjunto por dentro, a APIs por tabela. TAPI faz sentido como camada de proteção quando muitos sistemas externos gravam a mesma tabela e não há como impor outra disciplina. É a ideia que Bryn Llewellyn e Toon Koppelaars, da Oracle, divulgam como *SmartDB* ou *Thick Database*: o banco expõe operações, não tabelas.

## A package como unidade de módulo

| Princípio | Na prática |
|---|---|
| **Coesão** | Tudo numa package muda pelo mesmo motivo. `pkg_util` com 80 rotinas sem relação é o contrário |
| **Spec pequena e estável** | Na especificação, só o que outro módulo precisa. Constantes, tipos e rotinas auxiliares que só o body usa ficam no body |
| **Spec é contrato** | Mudar a spec invalida todos os dependentes (passo 6 do script). Acrescentar uma rotina no fim normalmente não invalida; mudar uma assinatura usada, sim |
| **Parâmetro novo com `DEFAULT`** | Evolui a assinatura sem quebrar os chamadores existentes |
| **Sobrecarga com parcimônia** | Duas versões da mesma operação para tipos diferentes, sim; dez variações de uma rotina, não |
| **Sem estado, se puder** | Package com variável no nível da package perde o estado com ORA-04068 quando é recompilada com sessões ativas ([packages](../09-plsql-avancado/03-packages.md)). Com pool de conexões, o estado ainda vaza de um usuário da aplicação para o próximo que pegar a mesma sessão |

Estado em package não é proibido: cache de parâmetros lidos uma vez por sessão e nível de log por sessão ([mini-projeto de log](../16-mini-projetos/04-log-e-auditoria/README.md)) são usos legítimos. O critério é: **o que acontece se o estado sumir no meio do dia?** Se a resposta for "recarrega sozinho", tudo bem.

### Estado que sobrevive à recompilação

Para cache que não deve ser perdido nem gerar ORA-04068:

- Contexto de aplicação (`CREATE CONTEXT ... USING pkg`, lido com `SYS_CONTEXT`): não pertence à package, então recompilar não o descarta.
- Tabela de parâmetros com `RESULT_CACHE` na function de leitura ([functions](../09-plsql-avancado/02-functions.md)).
- `PRAGMA SERIALLY_REUSABLE` quando o estado só precisa durar uma chamada.

## Tipos objeto: quando (raramente)

PL/SQL tem tipos objeto com métodos e herança (`CREATE TYPE ... AS OBJECT`, `UNDER`). Em sistemas transacionais, quase sempre perdem para package + record:

- Tipo usado em tabela não pode ser alterado livremente (`ALTER TYPE ... CASCADE`, dependências pesadas).
- Ferramentas, drivers e relatórios lidam mal com colunas de tipo objeto.
- A maior parte dos ganhos de orientação a objeto (encapsulamento, interface estável) a package já dá.

Onde valem: tipos de **coleção** em SQL (`CREATE TYPE t_ids AS TABLE OF NUMBER`) para passar listas ([coleções](../09-plsql-avancado/07-colecoes.md)); tipos de retorno de [pipelined](../09-plsql-avancado/11-pipelined.md); modelagem de um domínio genuinamente polimórfico, o que é raro.

## Nomenclatura

O repositório usa prefixos de variável (`v_`, `p_`, `c_`; ver [CONVENCOES](../CONVENCOES.md)). Para objetos, o que importa é ser **previsível**:

| Elemento | Padrão sugerido | Por quê |
|---|---|---|
| Prefixo de módulo | `est_`, `fat_`, `bib_` | Agrupa no dicionário (`WHERE object_name LIKE 'FAT\_%'`), evita colisão entre módulos |
| Camada no nome | `fat_svc_`, `fat_rn_`, `fat_api_` | Permite verificar a regra de camada por consulta |
| Rotina | verbo + objeto: `aprovar_pedido`, `calcular_juros` | Lê como frase: `fat_svc.aprovar_pedido(...)` |
| Function booleana | `tem_`/`pode_`/`esta_`: `pode_cancelar` | O nome diz que a resposta é sim/não |
| Exceções e códigos | catálogo central (tópico [02](02-tratamento-de-erros.md)) | Código de erro sem catálogo vira número mágico repetido |

Em sistema existente, **a convenção da casa vence** a deste repositório. Um ERP com 20 anos de objetos com prefixos próprios de produto e de customização não vai mudar; código novo seguindo o padrão local é mais legível que código novo "certo" e destoante.

## Exemplo executável

[01-arquitetura-de-codigo.sql](01-arquitetura-de-codigo.sql) monta o caso de uso "aprovar pedido" em três packages:

1. `tmp_api_pedidos` — leitura com `FOR UPDATE`, valor líquido, exposição de crédito, mudança de status.
2. `tmp_rn_credito` — regra pura de crédito e validação com `RAISE_APPLICATION_ERROR(-20301, ...)`.
3. `tmp_svc_aprovacao` — orquestra; `COMMIT` opcional (`p_confirmar`) para lote e teste.

Depois, verifica pelo dicionário que só a camada de dados depende de tabelas e que trocar só o body da regra mantém tudo `VALID`, enquanto mudar a spec invalida o serviço (PLS-00306 na recompilação). **Testado** em 21c XE e 26ai Free.

## Quando a arquitetura em camadas não compensa

- Script de correção pontual, carga única, relatório: SQL direto é mais claro.
- Processamento em massa: a camada de dados linha a linha mata o desempenho. A operação de massa é um SQL de conjunto (`INSERT ... SELECT`, `MERGE`) dentro da camada de dados, exposto como **uma** rotina (`api_estoque.recalcular_saldos(p_data)`), não um laço sobre `api_estoque.atualizar(id)`.
- Regra que é melhor expressa como constraint: `CHECK`, `UNIQUE`, FK. Constraint declarada vale para qualquer caminho de gravação, inclusive os que ninguém previu.

## Armadilhas

- **`COMMIT` escondido** em rotina de nível baixo: o chamador acha que pode desfazer e não pode.
- **Regra duplicada** na tela (BeanShell, Java, JavaScript) e no banco, com uma das duas desatualizada. Se a regra precisa valer para todos os caminhos de gravação, ela mora no banco; a tela pode repetir a validação para dar resposta rápida ao usuário, mas não é a fonte da verdade.
- **Dependência circular** entre packages: compila (as specs se resolvem), mas qualquer mudança de spec invalida as duas e a ordem de deploy fica frágil. Extraia o que é comum para uma terceira package.
- **Package gigante**: recompilar o body de uma package de 15 mil linhas trava (library cache pin) enquanto qualquer sessão estiver executando qualquer rotina dela. Módulos menores reduzem a janela de deploy ([implantação](09-implantacao-e-rollback.md)).
- **SQL dinâmico** não aparece em `USER_DEPENDENCIES`: a verificação de camada pelo dicionário não enxerga `EXECUTE IMMEDIATE 'UPDATE pedidos ...'`. Complemente com busca em `USER_SOURCE`.

## Documentação oficial

- [PL/SQL Language Reference — PL/SQL Packages](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-packages.html)
- [Database Development Guide 19c (capítulo "Coding PL/SQL Subprograms and Packages")](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/index.html)
- [Database Development Guide — Schema Object Dependency](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/schema-object-dependency.html)
- [Database Security Guide 19c (capítulo "Using Application Contexts to Retrieve User Information")](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/index.html)

## Veja também

- [Packages: estado, ORA-04068, overloading](../09-plsql-avancado/03-packages.md)
- [Dependências e invalidação](../09-plsql-avancado/15-dependencias.md)
- [Arquitetura de tratamento de erros](02-tratamento-de-erros.md)
- [Antipadrões](06-antipadroes.md)
- [Mini-projeto: API em PL/SQL com utPLSQL](../16-mini-projetos/05-api-com-utplsql/README.md)
- [Transações: COMMIT, ROLLBACK, SAVEPOINT](../06-dml-e-transacoes/06-transacoes.md)
