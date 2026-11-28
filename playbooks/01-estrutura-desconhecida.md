# Playbook 01 — Estrutura desconhecida

Você precisa mexer num sistema que não conhece: um ERP, um legado, a base de um fornecedor. Há uma tela, um relatório ou um nome de campo, e nenhuma documentação confiável. Este playbook transforma "não sei onde isso fica" em uma lista curta de tabelas, colunas e rotinas, com evidência para cada uma.

Script: [01-estrutura-desconhecida.sql](01-estrutura-desconhecida.sql). Base: [roteiro de descoberta de schema](../10-dicionario-de-dados/10-roteiro-de-descoberta.md).

## Sintoma típico

- "O campo *Observação de entrega* da tela de pedidos: em que tabela ele fica?"
- "Preciso de um relatório com o vendedor do pedido, mas não sei qual coluna é."
- "Alguém está gravando nesta tabela de log e ninguém sabe quem."
- Nomes de tabela e coluna em siglas (`CODPARC`, `VLRDESC`, `DTNEG`), sem FK declarada, centenas de tabelas.

## Perguntas iniciais

1. Qual **valor concreto** eu vejo na tela? Um nome, um número de documento, um código. Valor é a pista mais forte que existe.
2. Em qual **schema** o sistema grava? (`ALL_USERS`, o usuário de conexão da aplicação, sinônimos públicos.)
3. Posso fazer **varredura** neste banco agora? Produção em horário de pico não é lugar para ler todas as colunas de todas as tabelas.
4. A tela pode estar mostrando um **valor calculado** (view, função, concatenação) que não existe gravado em lugar nenhum?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| O valor está gravado literalmente numa coluna de texto | Busca de valor (parte 1 do script) devolve `ACHADO tabela.coluna` | Busca completa sem achado, em todas as tabelas não puladas |
| O valor é calculado ou formatado pela tela (máscara, concatenação, tradução de código) | Buscar uma **parte** do valor, ou o código cru (`'F'` em vez de "Faturado") | Valor achado literalmente |
| O campo existe com outro nome (sigla, outro idioma) | Busca por comentário de coluna (parte 2) ou pelo conteúdo | Coluna achada pelo nome |
| O dado vem de outra base (DB link, integração) | `ALL_SYNONYMS` e `ALL_DB_LINKS`; views que usam `@` | Tabela achada no schema local |
| Quem grava a tabela é código PL/SQL | `ALL_DEPENDENCIES` e busca em `ALL_SOURCE` (parte 3) | Nenhuma referência no código do banco |
| Quem grava é código de fora (aplicação, BeanShell, ETL, relatório) | Texto do SQL em `V$SQL` com `MODULE` da aplicação (parte 3c) | Nada em `V$SQL` não prova ausência (o cursor pode ter saído da memória) |

## Coleta de evidências

### 1. Achar a tabela pelo valor visto na tela

O script varre as colunas de texto do schema (e as numéricas, se o valor for número) e imprime onde o valor aparece:

```
ACHADO CLIENTES.NOME
18 colunas varridas
```

As três proteções do bloco não são enfeite:

- **Nomes pelo `DBMS_ASSERT.ENQUOTE_NAME`.** Os nomes vêm do dicionário, mas tabela com nome estranho (minúsculas, espaço) quebra o SQL montado sem aspas, e o hábito protege quando o nome vier de outra fonte ([SQL dinâmico e injeção](../09-plsql-avancado/09-sql-dinamico.md)).
- **Valor como bind.** Nunca concatenado.
- **Limite por volume.** Tabelas acima de `:limite_linhas` (pela estatística `NUM_ROWS`) são puladas e listadas. Em produção, comece com limite baixo, olhe o que foi pulado e decida tabela a tabela. Cada coluna testada é uma leitura completa quando não há índice; 500 tabelas × 30 colunas é uma madrugada inteira de I/O.

**Recomendação:** rode a varredura num ambiente de teste com cópia recente dos dados. O resultado (tabela e coluna) vale para produção; a carga da varredura, não.

Variações úteis:

- Buscar o valor **exato** em vez de "contém" quando ele for curto (`'S'`, `'1'` aparecem em toda parte).
- Buscar um **número de documento** recém-criado: só aparece nas tabelas daquele processo, o que mapeia o fluxo inteiro (cabeçalho, itens, financeiro, log).
- Antes e depois: grave um registro pela tela com um valor improvável (`ZZTESTE123`) e procure. É a forma mais rápida de descobrir **todas** as tabelas que uma operação toca.

### 2. Achar colunas pelo nome ou pelo comentário

Nome em sigla esconde a palavra do negócio; o comentário, quando existe, costuma tê-la. No schema de exemplo, procurar `VEND` traz `FUNCIONARIOS.PCT_COMISSAO` **só pelo comentário** ("comissao sobre vendas"): a coluna não tem a palavra no nome.

Muitos ERPs guardam o próprio dicionário em tabelas da aplicação (descrição de campo, rótulo da tela, tabela de opções). Quando existir, é a melhor fonte de semântica; procure tabelas com nomes como `%CAMPO%`, `%DICION%`, `%TABELA%` e colunas como `DESCRCAMPO`, `NOMECAMPO`.

### 3. Achar o código que grava numa tabela

Três fontes, cada uma com um ponto cego:

| Fonte | Mostra | Não mostra |
|---|---|---|
| `ALL_DEPENDENCIES` | Procedures, triggers, views e packages que **referenciam** a tabela | Se lê ou grava; SQL dinâmico; código fora do banco |
| `ALL_SOURCE` com `REGEXP_LIKE` | Linhas com `INSERT INTO`/`UPDATE`/`DELETE FROM`/`MERGE INTO` + tabela, inclusive dentro de texto de SQL dinâmico | Nome montado em tempo de execução (`'insert into ' \|\| v_tabela`); código fora do banco; dá falso positivo em comentário |
| `V$SQL` | O texto que **foi executado** recentemente, por qualquer cliente, com `MODULE` | O que não rodou desde que o cursor saiu da shared pool |

No script, a procedure com `EXECUTE IMMEDIATE` não aparece em `ALL_DEPENDENCIES`, mas aparece na busca de fonte e em `V$SQL`. O `INSERT` feito direto pelo SQL*Plus só aparece em `V$SQL`, com `MODULE = SQL*Plus`. Uma aplicação Java ou um script BeanShell de ERP aparece do mesmo jeito, com o module que o driver ou a aplicação informar ([identidade da sessão](../09-plsql-avancado/16-pacotes-nativos.md)).

Não esqueça os triggers da tabela: quem grava pode ser o efeito colateral de outra gravação ([investigar objeto e triggers](02-objeto-dependencias-versao.md)).

## Árvore de decisão

```mermaid
flowchart TD
    A[Tenho um valor visto na tela?] -->|sim| B[Busca de valor no schema da aplicação]
    A -->|não, só o nome do campo| C[Busca por nome e comentário de coluna]
    B -->|achado| D[Confirmar: SELECT na linha, comparar com a tela]
    B -->|nada| E{Valor pode ser calculado ou formatado?}
    E -->|sim| F[Buscar parte do valor ou o código cru]
    E -->|não| G[Procurar views, sinônimos e DB links]
    C -->|achado| D
    C -->|nada| H[Gravar valor improvável pela tela e buscar]
    F --> D
    G --> D
    H --> D
    D --> I[Quem grava? dependências + fonte + V$SQL]
    I --> J[Registrar tabela, coluna, semântica e evidência]
```

## Correção mínima e segura

Este playbook não corrige nada; ele produz conhecimento. O "produto" é o registro: tabela, coluna, significado provável, evidência e grau de certeza ([modelo de registro](modelo-registro.md)). Trate cada achado como **hipótese** até confirmar com dado real e com quem usa o sistema: o mesmo valor pode estar em cinco tabelas, e só uma é a origem.

## Validação

- O valor achado bate com a tela para **vários** registros, não só para o que você procurou?
- Alterar o dado pela tela (em teste) muda a coluna achada?
- A semântica foi confirmada por alguém da operação ou pelo código que grava?

## Como evitar a recorrência

- Registrar cada descoberta num lugar pesquisável (este repositório, uma wiki): a próxima pessoa não refaz a varredura.
- Propor `COMMENT ON COLUMN` nas tabelas próprias (customizações). O dicionário passa a responder a pergunta ([comentários e DBMS_METADATA](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)).
- Instrumentar o código próprio com `DBMS_APPLICATION_INFO`: o `MODULE` em `V$SQL` diz de onde veio cada comando.

## Veja também

- [Roteiro de descoberta de schema](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)
- [Tabelas e colunas no dicionário](../10-dicionario-de-dados/02-tabelas-e-colunas.md)
- [Objetos e código no dicionário](../10-dicionario-de-dados/05-objetos-e-codigo.md)
- [Dependências no dicionário](../10-dicionario-de-dados/06-dependencias.md)
- [SQL dinâmico: binds, injeção, DBMS_ASSERT](../09-plsql-avancado/09-sql-dinamico.md)
- [Playbook 02 — Objeto, dependências e versão implantada](02-objeto-dependencias-versao.md)
- [Playbook 06 — Duplicidades e órfãos](06-duplicidades-e-orfaos.md) (FK não declarada)
- [Kit de diagnóstico](../kit/README.md)
