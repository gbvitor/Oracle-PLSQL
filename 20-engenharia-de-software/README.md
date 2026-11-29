# 20 — Engenharia de software com banco de dados

As seções [08](../08-plsql-fundamentos/README.md) e [09](../09-plsql-avancado/README.md) ensinam a linguagem. Esta trata do que separa um conjunto de procedures de um **sistema que dá para manter**: onde cada coisa mora, como os erros viajam, como o código conta o que está fazendo, como se testa, versiona, implanta e volta atrás.

Para quem desenvolve ou mantém código PL/SQL em produção (ERP, sistema interno, integrações) e já domina a sintaxe. Os scripts rodam sobre o [schema de exemplo](../00-ambiente/README.md), usam objetos `tmp_` e deixam o schema como encontraram.

| # | Tópico | Conteúdo | Script |
|---|---|---|---|
| 01 | [Arquitetura de código](01-arquitetura-de-codigo.md) | Camadas (serviço, regra, dados, integração), package como módulo, spec estável, estado, TAPI × API por operação, tipos objeto, nomenclatura, verificação de camada pelo dicionário | [sql](01-arquitetura-de-codigo.sql) |
| 02 | [Tratamento de erros](02-tratamento-de-erros.md) | Traduzir, deixar passar, registrar na borda; catálogo de códigos por faixa; mensagem ao usuário × diagnóstico; `KEEPERRORSTACK`; `NO_DATA_FOUND` em function chamada por SQL; PLW-06009 como erro | [sql](02-tratamento-de-erros.sql) |
| 03 | [Instrumentação e observabilidade](03-instrumentacao.md) | Módulo e ação, id de execução, `V$SESSION_LONGOPS`, métricas por etapa com leituras lógicas, `CLIENT_IDENTIFIER`, limpeza com pool | [sql](03-instrumentacao.sql) |
| 04 | [Debugging](04-debugging.md) | Método; avisos de compilação; compilação condicional e `DBMS_DB_VERSION`; limites do `DBMS_OUTPUT`; debugger; profiler `DBMS_HPROF` | [sql](04-debugging.sql) · [hprof](04-profiler-hprof.sql) |
| 05 | [Testes](05-testes.md) | Pirâmide para banco, determinismo e relógio injetado, isolamento por savepoint, teste de relatório com `MINUS` nos dois sentidos, orçamento de leituras lógicas | [sql](05-testes.sql) |
| 06 | [Catálogo de antipadrões](06-antipadroes.md) | Transação, erro, desempenho, modelagem e código: sintoma, por quê, alternativa, exceção legítima; quatro deles medidos | [sql](06-antipadroes.sql) |
| 07 | [Versionamento em Git](07-versionamento.md) | Migrações × estado desejado, estrutura de repositório, extração com `DBMS_METADATA`, SQLcl Projects (testado), Flyway e Liquibase, idempotência | [sql](07-versionamento.sql) |
| 08 | [CI/CD](08-ci-cd.md) | Banco efêmero em container, portão de qualidade (inválidos, PLS-06009, código de saída), lint, entrega por ambientes | [portão](08-portao-de-qualidade.sql) · [workflow](modelos/ci-banco.yml) |
| 09 | [Implantação controlada e rollback](09-implantacao-e-rollback.md) | Checklist prévio (sessões, travas, dependentes), `DDL_LOCK_TIMEOUT`, foto do código e rollback a partir dela, cópia de dados, expandir e contrair, EBR | [sql](09-implantacao-e-rollback.sql) · [roteiro](modelos/implantar.sql) |
| 10 | [Comparação entre ambientes e checklist de revisão](10-comparacao-de-ambientes-e-checklist.md) | O que diverge entre teste e produção; inventário com assinatura sem privilégio extra; checklist para pull request | [sql](10-comparacao-de-ambientes.sql) |

## Ordem sugerida

01 → 02 → 03 formam a base (onde o código mora, como falha, como se observa). 05 e 06 aplicam a base. 07 → 08 → 09 → 10 são o ciclo de vida: versionar, integrar, implantar, conferir.

## Fatos verificados no laboratório

Executados em Oracle 21c XE 21.3 e 26ai Free 23.26.4 (2026-11-28); alguns contrariam o que se lê por aí:

- O terceiro parâmetro de `RAISE_APPLICATION_ERROR` se chama `KEEPERRORSTACK`; `keep_errors =>` dá PLS-00306.
- Function que deixa escapar `NO_DATA_FOUND` dentro de um SQL devolve `NULL`, sem erro.
- Function **privada** de package não pode ser chamada dentro de um comando SQL da própria package (PLS-00231).
- `SET_SESSION_LONGOPS` atualizou a mesma linha no 26ai e criou linhas novas no 21c XE.
- `DBMS_HPROF` e `DBMS_CRYPTO` não estão liberados para usuário comum, e o grant precisa vir de SYS (SYSTEM recebe ORA-00942).
- `DBMS_DB_VERSION.VERSION` vale 23 no 26ai.
- `DBMS_UTILITY.COMPILE_SCHEMA(..., reuse_settings => FALSE)` aplica o `PLSQL_WARNINGS` da sessão; com `'ERROR:06009'`, `WHEN OTHERS THEN NULL` vira erro de compilação.
- SQLcl 26.3 `project stage` gera `ALTER TABLE ... ADD` a partir da diferença no Git.

## Pré-requisitos

[Packages](../09-plsql-avancado/03-packages.md), [exceções](../08-plsql-fundamentos/09-excecoes.md), [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md), [dependências](../09-plsql-avancado/15-dependencias.md), [SQL*Plus](../12-sqlplus-sqlcl/README.md). Os [mini-projetos](../16-mini-projetos/README.md) aplicam estas práticas em sistemas pequenos completos; os [playbooks](../playbooks/README.md) as usam em investigação.

Continua em [21 — Ferramentas](../21-ferramentas/README.md).
