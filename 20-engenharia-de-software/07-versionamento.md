# Versionamento de objetos de banco em Git

Em muitos sistemas, a "versão oficial" de uma procedure é a que está compilada em produção, e a história dela está na memória de quem a alterou. Versionar o banco é inverter isso: o **repositório** é a fonte da verdade, e o banco é o resultado de aplicar o repositório.

## Duas abordagens

| | Migrações versionadas (*migration-based*) | Estado desejado (*state-based*) |
|---|---|---|
| O repositório guarda | Uma sequência de scripts de mudança: `V001__cria_clientes.sql`, `V002__add_email.sql` | O DDL de cada objeto como ele deve ficar: `tables/clientes.sql` |
| Para implantar | Aplicam-se, em ordem, as migrações ainda não aplicadas (uma tabela no banco registra quais) | Uma ferramenta compara o estado desejado com o banco e gera o `ALTER` |
| Bom para | **Tabelas e dados**: a ordem e a forma da mudança importam (renomear coluna não é "apagar e criar") | **Código** (packages, views, triggers): `CREATE OR REPLACE` já é idempotente |
| Ferramentas | Flyway, Liquibase | SQLcl Projects (gera migrações Liquibase a partir da diferença), ferramentas de comparação de schema |

**Recomendação**: os dois juntos, que é o que a maioria das equipes maduras faz. Tabelas evoluem por migração revisada à mão (o `ALTER` de uma tabela com 50 milhões de linhas é uma decisão, não um diff automático); código vive como um arquivo por objeto e é reaplicado com `CREATE OR REPLACE`.

## Estrutura de repositório

Um arquivo por objeto, pasta por tipo, nomes em minúsculas:

```
db/
├── src/                     estado desejado (fonte da verdade do código)
│   ├── tables/clientes.sql
│   ├── indexes/ix_pedidos_data.sql
│   ├── ref_constraints/fk_pedidos_cliente.sql
│   ├── views/vw_vendas_mes.sql
│   ├── package_specs/fat_svc.pks      (ou packages/fat_svc.pks + .pkb)
│   ├── package_bodies/fat_svc.pkb
│   └── triggers/trg_pedidos_aud.sql
├── migrations/              mudanças de estrutura e dados, em ordem
│   ├── V2026.11.01.1__clientes_add_email.sql
│   └── V2026.11.01.2__backfill_email.sql
├── tests/                   utPLSQL ou testes de aceite
└── deploy/                  roteiro de implantação, verificações (ver 09)
```

| Decisão | Por quê |
|---|---|
| Um objeto por arquivo | Diff e histórico por objeto (`git log -- db/src/package_bodies/fat_svc.pkb`), conflito de merge raro |
| Spec e body separados | Mudar só o body é a mudança barata ([arquitetura](01-arquitetura-de-codigo.md)); o diff mostra isso |
| FKs separadas das tabelas | Instala todas as tabelas, depois todas as FKs: a ordem deixa de importar |
| DDL sem schema, storage e tablespace | O mesmo arquivo instala em desenvolvimento, homologação e produção |
| Extensões `.pks`/`.pkb` (opcional) | Ferramentas (SQL Developer, DataGrip, linters) reconhecem; `.sql` também serve |

## Extrair o que já existe (DBMS_METADATA)

Para começar a versionar um sistema que só existe no banco, extraia o DDL. [07-versionamento.sql](07-versionamento.sql) faz isso com `DBMS_METADATA`, um arquivo por objeto, pasta por tipo:

```
SQL> @07-versionamento.sql ./db/src
== Arquivos gerados
indexes: 8
ref_constraints: 8
tables: 7
```

O que o script faz e por quê:

- `SET_TRANSFORM_PARAM` desliga `SEGMENT_ATTRIBUTES` e `STORAGE` (mudam por ambiente), liga `SQLTERMINATOR`, desliga `EMIT_SCHEMA` (o DDL sai sem `"ESTUDO".`) e separa as FKs (`REF_CONSTRAINTS => FALSE` na tabela; elas saem como `REF_CONSTRAINT`).
- Gera um script com um `SPOOL` por objeto e o executa: técnica clássica do SQL*Plus, que funciona em qualquer versão e sem instalar nada.
- Índices de PK e UK não saem em arquivo próprio: vêm com a tabela.

**Testado** em 21c XE e 26ai Free. O DDL extraído é verboso (`ENABLE`, aspas, `USING INDEX`): bom para comparar ambientes, ruim para ler. Depois da extração inicial, o arquivo do repositório passa a ser editado à mão e formatado pela equipe; não reextraia por cima.

## SQLcl Projects

O SQLcl (a partir do 24.3) traz o comando `project`, que organiza exatamente esse fluxo e gera migrações Liquibase. **Testado** com SQLcl 26.3 contra o 21c XE:

```
SQL> project init -name demo -schemas LAB_S20     -- cria .dbtools/ e a estrutura
SQL> !git add -A; git commit -m init
SQL> project export                                -- src/database/<schema>/<tipo>/<objeto>.sql
     ... altera o banco (procedure nova, coluna nova) em uma branch ...
SQL> project export
SQL> !git commit -am "feature x"
SQL> project stage                                 -- compara a branch com a principal
```

O `stage` gerou, em `dist/releases/next/changes/feature-x/`, um changeset Liquibase por objeto alterado. Para a tabela, **um `ALTER TABLE ... ADD`** calculado a partir da diferença no Git, não um `CREATE` novo:

```sql
-- liquibase formatted sql
-- changeset LAB_S20:1795904807444 stripComments:false logicalFilePath:feature-x/lab_s20/tables/clientes.sql
alter table lab_s20.clientes add (
    tmp_obs varchar2(30)
)
/
```

Os subcomandos disponíveis no SQLcl 26.3 (`help project`): `init`, `export`, `config`, `dml-diff`, `gen-artifact`, `deploy`, `release`, `verify`, `stage`. `release` fecha uma versão; `gen-artifact` empacota um zip implantável com `deploy`. **Não testados aqui**: `release`, `gen-artifact` e `deploy`; o fluxo completo está na documentação do SQLcl.

Pontos de atenção (**Testado**): o `export` incluiu os grants que o schema **recebeu** de SYS (pasta `src/database/sys/object_grants/`), que normalmente não pertencem ao projeto: revise os filtros em `.dbtools/filters/` antes do primeiro commit. O `stage` usa o nome da branch na estrutura de `dist/`.

## Flyway e Liquibase em uma frase cada

- **Flyway**: scripts SQL numerados (`V1__descricao.sql`), aplicados em ordem, registrados na tabela `flyway_schema_history`. Simples, SQL puro.
- **Liquibase**: changesets (SQL formatado, XML, YAML) com autor e id, registrados em `DATABASECHANGELOG`; suporta *preconditions* e rollback declarado. O SQLcl embute o Liquibase (comando `lb`) e o usa no `project`.

Ambos exigem disciplina: **migração aplicada não se edita**. Corrigir é criar a próxima.

## Scripts idempotentes

Script que pode rodar duas vezes sem erro nem efeito duplicado reduz o risco de toda implantação:

| Objeto | Idempotente com |
|---|---|
| Código (package, view, trigger, type sem dependentes) | `CREATE OR REPLACE` |
| Tabela, índice, sequence | Bloco que consulta `USER_TABLES`/`USER_INDEXES` antes; nas linhas 23ai/26ai e 19c RU 19.28 em diante, `CREATE TABLE IF NOT EXISTS` (não verifica a estrutura existente) |
| Coluna nova | Consultar `USER_TAB_COLUMNS` antes do `ALTER` |
| Dado de configuração | `MERGE` ([carga incremental](../15-casos-de-uso/07-carga-incremental-merge.md)) |
| Grant | Repetir `GRANT` não dá erro |

## Revisão de código

Com o banco no Git, a revisão acontece no pull request, como em qualquer código. O que olhar está no [checklist de revisão](10-comparacao-de-ambientes-e-checklist.md#checklist-de-revisão-de-código). O diff de um arquivo por objeto é o que torna a revisão possível: revisar "o script de 3 mil linhas da implantação" não é revisão.

## Armadilhas

- **Repositório e banco divergem** porque alguém corrigiu direto em produção. A [comparação entre ambientes](10-comparacao-de-ambientes-e-checklist.md) (e o [oradiag](../kit/oradiag/README.md)) detecta; a regra "toda mudança passa pelo Git" previne.
- **Extrair de produção por cima do repositório** a cada implantação: apaga formatação, comentários de revisão e a própria ideia de fonte da verdade.
- **Senhas e nomes de servidor** em scripts de migração ou de conexão: variáveis de ambiente, nunca no repositório (o `.gitignore` deste repositório já exclui `tnsnames.ora`, wallets e `.env`).
- **Objetos de terceiros** (ERP, produto) no mesmo schema: versione só o que é seu (filtro por prefixo de customização), ou o diff vira ruído a cada atualização do produto.
- **Dados de referência esquecidos**: tabela de parâmetros, status, tipos. São parte do sistema e precisam de migração como a estrutura.

## Documentação oficial

- [PL/SQL Packages and Types Reference — DBMS_METADATA](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_METADATA.html)
- [Oracle SQLcl — documentação (Database Application CI/CD, comando project)](https://docs.oracle.com/en/database/oracle/sql-developer-command-line/)
- [Liquibase — documentação](https://docs.liquibase.com/)
- [Flyway — documentação](https://documentation.red-gate.com/flyway)

## Veja também

- [Comentários e DBMS_METADATA](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)
- [CI/CD para banco](08-ci-cd.md)
- [Implantação controlada e rollback](09-implantacao-e-rollback.md)
- [Comparação entre ambientes](10-comparacao-de-ambientes-e-checklist.md)
- [Kit: oradiag (snapshot e diff de schema)](../kit/oradiag/README.md)
- [SQLcl](../12-sqlplus-sqlcl/10-sqlcl.md)
- Diff de PL/SQL por rotina, `git log -L :rotina:arquivo` e hook de pré-commit contra senha: [Git no dia a dia](../21-ferramentas/05-git-no-dia-a-dia.md).
