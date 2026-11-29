# Comparação entre ambientes e checklist de revisão

"Em teste funciona, em produção não" quase sempre tem uma diferença concreta por trás: uma versão de objeto, um índice, um grant, um parâmetro NLS, um dado de configuração. Este tópico mostra **o que comparar** e **como comparar sem ferramenta paga**; termina com o checklist de revisão de código, que é a comparação entre o que foi escrito e o que deveria ter sido.

## O que comparar

| Camada | Diverge por | Onde olhar |
|---|---|---|
| **Código** (packages, procedures, views, triggers) | Correção direta em produção; implantação parcial (só spec ou só body); flag de depuração esquecida | `USER_SOURCE` / `ALL_SOURCE`, `USER_OBJECTS.STATUS` e `LAST_DDL_TIME`, `USER_PLSQL_OBJECT_SETTINGS` |
| **Estrutura** (tabelas, colunas, índices, constraints) | Índice criado "para resolver" em um ambiente; coluna aumentada; constraint desabilitada | `USER_TAB_COLUMNS`, `USER_INDEXES`/`USER_IND_COLUMNS`, `USER_CONSTRAINTS` (inclusive `STATUS` e `VALIDATED`) |
| **Privilégios** | Grant manual em homologação; role diferente; privilégio por role que não vale em rotina armazenada | `USER_TAB_PRIVS_MADE`/`_RECD`, `USER_SYS_PRIVS`, `USER_ROLE_PRIVS` ([permissões](../playbooks/10-usuarios-e-permissoes.md)) |
| **Parâmetros e NLS** | Charset, `NLS_LENGTH_SEMANTICS`, `NLS_SORT`/`NLS_COMP`, `OPTIMIZER_*` | `NLS_DATABASE_PARAMETERS`, `NLS_SESSION_PARAMETERS`, `V$PARAMETER` (DBA) |
| **Estatísticas** | Coletadas em épocas diferentes, com volumes diferentes: planos diferentes | `USER_TAB_STATISTICS` (`NUM_ROWS`, `LAST_ANALYZED`) ([estatísticas](../11-performance/05-estatisticas.md)) |
| **Dados de configuração** | Tabela de parâmetros, status, regras de tributação, usuários do sistema | `MINUS` nos dois sentidos ([comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)) |
| **Volume e distribuição** | Homologação com 1% dos dados: o plano que funciona lá não é o de produção | Contagens, histogramas |
| **Versão e patch do banco** | Release Update diferente: correção de bug ou comportamento novo | `V$VERSION`, `DBA_REGISTRY_SQLPATCH` (DBA) |

## Como comparar: inventário com assinatura

Comparar o fonte linha a linha de centenas de objetos é lento. A técnica de [10-comparacao-de-ambientes.sql](10-comparacao-de-ambientes.sql) é em dois passos:

1. **Inventário**: uma linha por objeto com uma **assinatura** do conteúdo. Para código, a soma de `ORA_HASH(linha || texto)` de `USER_SOURCE`, mais contagem de linhas e tamanho; para tabela, o mesmo sobre a definição das colunas; para índice, sobre as colunas indexadas. Tudo reduzido com `STANDARD_HASH` `[12c+]` a 16 caracteres.
2. **Comparação**: `FULL OUTER JOIN` das duas fotos. Classifica cada diferença como `ALTERADO`, `SÓ PROD`, `SÓ TESTE` ou `STATUS`. Só para os alterados se faz o diff linha a linha (`MINUS` nos dois sentidos sobre `USER_SOURCE`).

**Testado** em 21c XE e 26ai Free: a correção feita "direto em produção" numa function, o índice criado só lá, a coluna aumentada e a procedure removida aparecem cada um com a classificação certa, e o diff mostra a linha alterada.

Decisões e limites:

- Sem `DBMS_CRYPTO`: ele exige `GRANT EXECUTE` feito por SYS (**Testado**: um usuário comum recebe PLS-00201). `ORA_HASH` tem 32 bits; a chance de uma alteração passar despercebida existe, mas é desprezível para **detectar divergência**. Para prova de integridade (auditoria, segurança), use `DBMS_CRYPTO.HASH` sobre o DDL completo.
- `LAST_DDL_TIME` sozinho não serve: muda com recompilação e grant, sem mudança de conteúdo; e dois ambientes com o mesmo código têm datas diferentes.
- A assinatura de código depende do texto exato: espaços, caixa e comentários contam. Isso é desejável (é outra versão), mas significa que reformatar gera "diferença".
- Para levar a foto de um ambiente a outro: `CREATE TABLE inv_prod AS SELECT * FROM vw_inventario@link_prod` (DB link: ver [conectividade](../17-conectividade/README.md)), exportação para CSV, ou a ferramenta [oradiag](../kit/oradiag/README.md), que faz snapshot e diff de schema em Python, gerando relatório.

O roteiro de investigação para o caso "funciona em teste, falha em produção" está no [playbook 12](../playbooks/12-teste-producao-implantacao.md).

## Checklist de revisão de código

Lista objetiva para colar no pull request. Nem todo item se aplica a toda mudança; o revisor marca o que verificou. Cada item aponta para o tópico que explica o porquê.

### Correção

- [ ] O código faz o que o pedido descreve, inclusive nos casos de borda (`NULL`, zero, limite, lista vazia).
- [ ] Junções têm todas as condições; nenhum `DISTINCT` escondendo linha duplicada ([antipadrões](06-antipadroes.md)).
- [ ] Comparações usam o tipo da coluna (sem conversão implícita; `PLW-07204` limpo) ([conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md)).
- [ ] `NOT IN` com subconsulta que pode ter `NULL` foi trocado por `NOT EXISTS` ([IN e NOT IN](../03-expressoes-e-condicoes/09-in-not-in.md)).
- [ ] Datas: faixa `>= d AND < d + 1` em vez de `TRUNC(coluna)`; sem depender de `NLS_DATE_FORMAT`.
- [ ] Arredondamento de valores monetários definido (onde, com que regra, quem fica com o centavo).

### Transação e erro

- [ ] `COMMIT` só na borda; nenhuma rotina de nível baixo confirma a transação do chamador ([arquitetura](01-arquitetura-de-codigo.md)).
- [ ] Nenhum `WHEN OTHERS` sem `RAISE`/`RAISE_APPLICATION_ERROR` (`PLW-06009` limpo) ([tratamento de erros](02-tratamento-de-erros.md)).
- [ ] Erros de negócio usam o catálogo de códigos; mensagem ao usuário sem detalhe interno.
- [ ] Concorrência considerada: duas sessões executando ao mesmo tempo (trava com `FOR UPDATE`, ordem de travamento, [lost update](../16-mini-projetos/05-api-com-utplsql/README.md)).
- [ ] Transação autônoma só para log/auditoria, com `COMMIT` próprio.

### Desempenho

- [ ] Processamento em conjunto, não linha a linha; se em laço, com `BULK COLLECT LIMIT`/`FORALL` ([bulk](../09-plsql-avancado/08-bulk-collect-forall.md)).
- [ ] Bind variables em SQL dinâmico; nada de valor concatenado ([SQL dinâmico](../09-plsql-avancado/09-sql-dinamico.md)).
- [ ] Consultas novas sobre tabelas grandes com plano verificado (`DBMS_XPLAN`) e índice adequado ([performance](../11-performance/README.md)).
- [ ] FK nova com índice na coluna filha.
- [ ] Sem function PL/SQL desnecessária em `WHERE` de consulta grande.

### Segurança

- [ ] Nenhuma senha, token, nome de servidor ou dado pessoal no código ou no script.
- [ ] Nomes de objeto em SQL dinâmico validados (`DBMS_ASSERT`).
- [ ] `AUTHID` escolhido conscientemente; grants mínimos ([AUTHID](../09-plsql-avancado/14-authid.md), [privilégios](../13-administracao/04-privilegios-e-roles.md)).
- [ ] Log e mensagens não expõem dado sensível.

### Manutenção

- [ ] Nomes seguem a convenção do projeto; prefixo do módulo.
- [ ] Spec mudou só o necessário; parâmetros novos com `DEFAULT` para não quebrar chamadores.
- [ ] Sem código comentado, sem número mágico.
- [ ] Instrumentação: módulo/ação e log nos processos longos ([instrumentação](03-instrumentacao.md)).
- [ ] `COMMENT ON` em tabela e coluna novas.

### Implantação

- [ ] Script idempotente ou com verificação; roda duas vezes sem estrago ([versionamento](07-versionamento.md)).
- [ ] Plano de rollback escrito; cópia de dados antes de correção em massa ([implantação](09-implantacao-e-rollback.md)).
- [ ] Impacto em objetos dependentes avaliado; recompilação sem inválidos (portão do [CI](08-ci-cd.md)).
- [ ] DDL em tabela grande ou muito usada com horário e `DDL_LOCK_TIMEOUT` definidos.
- [ ] Testes novos ou atualizados cobrem a mudança; o teste falha sem a correção ([testes](05-testes.md)).

## Documentação oficial

- [SQL Language Reference — ORA_HASH](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/ORA_HASH.html)
- [SQL Language Reference — STANDARD_HASH](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/STANDARD_HASH.html)
- [PL/SQL Packages and Types Reference — DBMS_CRYPTO](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_CRYPTO.html)
- [Database Reference — Static Data Dictionary Views](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/about-static-data-dictionary-views.html)
- [Trivadis/Salvisberg — PL/SQL & SQL Coding Guidelines](https://trivadis.github.io/plsql-and-sql-coding-guidelines/)

## Veja também

- [Playbook: teste × produção e implantação controlada](../playbooks/12-teste-producao-implantacao.md)
- [Kit: oradiag — snapshot e diff de schema](../kit/oradiag/README.md)
- [Implantação controlada e rollback](09-implantacao-e-rollback.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
- [Roteiro de descoberta de schema](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)
- [Antipadrões](06-antipadroes.md)
