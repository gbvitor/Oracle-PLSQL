# Playbook 06 — Duplicidades e registros órfãos

Duplicidade e órfão são os dois lados da mesma falha: a integridade que o banco não garante, porque a constraint não existe (não foi declarada, foi desabilitada, a chave é "de negócio" e não técnica) ou porque o dado entrou por um caminho que a contornou. Este playbook define a chave, mede o problema, avalia o impacto antes de tocar em qualquer linha e corrige com backup.

Script: [06-duplicidades-e-orfaos.sql](06-duplicidades-e-orfaos.sql). Técnicas de base: [duplicidades](../05-consultas/08-duplicidades.md), [anti-join](../15-casos-de-uso/05-anti-join.md).

## Sintoma típico

- O mesmo cliente cadastrado duas vezes ("PAPELARIA CENTRAL LTDA" e "Papelaria Central Ltda", CNPJ com e sem máscara).
- Relatório com totais dobrados depois de um join (duplicidade na tabela do lado "1").
- Tela que quebra ao abrir um registro: o pai que ela procura não existe (órfão).
- Integração que "importou de novo" um lote inteiro.

## Perguntas iniciais

1. Qual é a **chave de negócio** que deveria ser única? Documento, código + empresa, número + série + emitente. A chave técnica (id da sequence) nunca duplica; o problema está sempre na de negócio.
2. A chave precisa de **normalização** antes de comparar? (Máscara, espaço, caixa, acento, zeros à esquerda.)
3. Quais **tabelas filhas** apontam para a tabela duplicada? (FKs declaradas em `ALL_CONSTRAINTS`; não declaradas, por nome e por dado.)
4. Qual registro **sobrevive** e por quê? (Mais antigo, mais completo, mais usado, o ativo.) A regra é do negócio, não do SQL.
5. Duplicado "idêntico" pode ser legítimo? (Dois pedidos iguais no mesmo dia podem ser duas compras.)

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Chave de negócio sem `UNIQUE` | `ALL_CONSTRAINTS`/`ALL_INDEXES` sem unicidade na chave | Índice único existe e está `VALID`/`ENABLED` |
| `UNIQUE` existe, mas o texto difere (máscara, espaço, caixa) | Agrupar pela chave **normalizada** acha grupos | Nenhum grupo após normalizar |
| Reprocessamento de carga/integração | Duplicados com data de criação idêntica ou em lote | Duplicados espalhados no tempo |
| Corrida entre duas sessões (verificar-e-inserir sem trava) | Duplicados com segundos de diferença | Unicidade garantida por constraint |
| Órfão por exclusão do pai sem FK | Filho com FK nula ou apontando para id inexistente | `NOT EXISTS` vazio |
| Órfão por carga fora de ordem ou integração parcial | Ids órfãos em sequência, mesma data | Órfãos isolados |
| FK declarada mas desabilitada ou `NOVALIDATE` | `ALL_CONSTRAINTS.STATUS`/`VALIDATED` | `ENABLED` e `VALIDATED` ([estados de constraint](../07-ddl-e-objetos/03-estados-de-constraint.md)) |

## Coleta de evidências

1. **Agrupar pela chave normalizada.** No exemplo, a `UNIQUE` de documento não impediu nada, porque `10.000.000/0001-01` e `10000000000101` são textos diferentes. `REGEXP_REPLACE(documento, '[^0-9]')` revela os grupos.
2. **Isolar o sobrevivente** com `ROW_NUMBER() OVER (PARTITION BY chave ORDER BY regra)` e mostrar, para cada linha, `MANTER`/`ELIMINAR` e o id do sobrevivente (`FIRST_VALUE`). Revise esta lista com quem conhece o cadastro antes de seguir.
3. **Medir o impacto**: quantas linhas filhas apontam para cada duplicado, em **cada** tabela filha. Num ERP, um cliente pode estar em pedidos, notas, financeiro, contratos, logs: dezenas de tabelas. Use o mapa de FKs ([constraints no dicionário](../10-dicionario-de-dados/03-constraints-e-chaves.md)) e, para FKs não declaradas, a busca do passo 5.
4. **Órfãos** com `NOT EXISTS` (não `NOT IN`: um `NULL` na subconsulta faz `NOT IN` devolver nada — [IN e NOT IN](../03-expressoes-e-condicoes/09-in-not-in.md)).
5. **FK não declarada**: colunas com nome de chave (`ID_%`, `COD%`, `CD_%`) fora de PK e FK. São candidatas; a confirmação é o teste de órfãos sobre cada uma.

## Árvore de decisão

```mermaid
flowchart TD
    A[Suspeita de duplicidade] --> B[Definir chave de negócio e normalização]
    B --> C{Grupos com mais de uma linha?}
    C -->|não| D[Não é duplicidade: join multiplicando? playbook 03]
    C -->|sim| E{Duplicado é legítimo?}
    E -->|sim| F[Documentar; ajustar a chave]
    E -->|não| G[Regra do sobrevivente com o negócio]
    G --> H[Impacto em todas as tabelas filhas]
    H --> I[Backup + remapear filhos + remover duplicados]
    I --> J[Validar: sem duplicados, sem órfãos novos]
    J --> K[Criar a constraint que faltava]
```

## Correção mínima e segura

A ordem do script:

1. **Mapa** `id_antigo → id_novo` numa tabela (é o registro do que foi feito e a base do retorno).
2. **Backup** das linhas de cada tabela que vai mudar.
3. **Remapear os filhos** para o sobrevivente, em todas as tabelas filhas.
4. **Remover os duplicados** (ou inativá-los, se o sistema precisar do histórico).
5. **Validar** antes do `COMMIT`: zero grupos duplicados e nenhum órfão **novo**.
6. `COMMIT` e guardar mapa e backups pelo tempo que a política exigir.

Órfãos não se apagam por reflexo: um órfão pode ser o único rastro de um pai apagado por engano. Coloque-os numa pendência, investigue a origem (data, usuário, rotina) e decida caso a caso.

Volume grande: remapear e excluir em lotes com `COMMIT` intermediário só se a operação for **reiniciável** (o mapa permite saber o que falta) — ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)).

## Validação

- Agrupamento pela chave normalizada sem grupos.
- Contagem de filhos do sobrevivente = soma das contagens anteriores.
- Telas e relatórios do cliente conferidos para um ou dois casos.

## Como evitar a recorrência

- **Constraint** na chave de negócio, sobre o valor normalizado: coluna virtual + índice único, ou índice único baseado em função ([colunas virtuais](../07-ddl-e-objetos/09-colunas-virtuais-e-default.md), [índices](../07-ddl-e-objetos/04-indices.md)).
- Normalizar na entrada (API/package de gravação), não só na consulta.
- FKs declaradas, com índice na coluna filha. Quando o sistema de terceiros não permitir, um job de conferência de órfãos.
- Carga idempotente: `MERGE` pela chave de negócio em vez de `INSERT` cego ([carga incremental](../15-casos-de-uso/07-carga-incremental-merge.md)).

## Veja também

- [Duplicidades](../05-consultas/08-duplicidades.md)
- [Anti-join](../15-casos-de-uso/05-anti-join.md)
- [Constraints](../07-ddl-e-objetos/02-constraints.md) e [estados de constraint](../07-ddl-e-objetos/03-estados-de-constraint.md)
- [Constraints e chaves no dicionário](../10-dicionario-de-dados/03-constraints-e-chaves.md)
- [CPF e CNPJ](../15-casos-de-uso/09-cpf-cnpj.md)
- [Playbook 01 — Estrutura desconhecida](01-estrutura-desconhecida.md)
- [Playbook 05 — Operações entre empresas](05-operacoes-entre-empresas.md)
