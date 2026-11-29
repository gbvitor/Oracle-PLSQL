# Trilhas de aprendizado

Sequências de leitura por objetivo. Cada trilha supõe o laboratório pronto ([00-ambiente](../00-ambiente/README.md)) e indica o que fazer, não só o que ler: rode o `.sql` de cada tópico e confira os `-- Esperado:`.

```mermaid
flowchart LR
    A[Base SQL] --> B[PL/SQL]
    A --> D[Dados e BI]
    B --> C[Investigação em sistemas]
    B --> E[Integração e automação]
    A --> F[Performance]
    B --> F
    C --> G[Engenharia e implantação]
    E --> G
    F --> C
```

## 1. Base SQL (do zero ao uso diário)

Para quem começa ou vem de outro banco. Meta: escrever consultas corretas, entender NULL e saber ler um resultado com desconfiança.

1. [Modelo relacional](../01-fundamentos/01-modelo-relacional.md), [tipos de dados](../01-fundamentos/03-tipos-de-dados.md), [NULL](../01-fundamentos/04-null.md), [ordem lógica do SELECT](../01-fundamentos/09-ordem-logica-do-select.md)
2. Cláusulas: [WHERE](../02-clausulas/03-where.md), [GROUP BY](../02-clausulas/04-group-by.md), [HAVING](../02-clausulas/05-having.md), [ORDER BY](../02-clausulas/06-order-by.md), [FETCH](../02-clausulas/07-fetch-offset.md), [WITH](../02-clausulas/08-with.md)
3. Armadilhas de condição: [lógica e NULL](../03-expressoes-e-condicoes/08-logica-e-null.md), [IN e NOT IN](../03-expressoes-e-condicoes/09-in-not-in.md), [conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md), [datas e intervalos](../03-expressoes-e-condicoes/04-datas-e-intervalos.md)
4. Funções: [conversão](../04-funcoes/04-conversao.md), [tratamento de NULL](../04-funcoes/05-tratamento-de-null.md), [agregação](../04-funcoes/06-agregacao.md), [analíticas](../04-funcoes/07-analiticas-ranking.md)
5. Junções: [inner](../05-consultas/01-inner-join.md), [outer](../05-consultas/02-outer-join.md), [subqueries](../05-consultas/05-subqueries.md), [operadores de conjunto](../05-consultas/06-operadores-de-conjunto.md)
6. Alterar dados com segurança: [transações](../06-dml-e-transacoes/06-transacoes.md), [UPDATE](../06-dml-e-transacoes/03-update.md), [MERGE](../06-dml-e-transacoes/05-merge.md)
7. Consulta rápida: [folha de SQL](../referencias/01-folha-sql.md), [máscaras de formato](../referencias/03-mascaras-de-formato.md)

## 2. PL/SQL profissional

Meta: escrever packages que outros conseguem manter, com erro tratado e testes.

1. [Bloco](../08-plsql-fundamentos/01-bloco-anonimo.md), [variáveis e tipos](../08-plsql-fundamentos/02-variaveis-e-tipos.md), [SELECT INTO](../08-plsql-fundamentos/03-select-into.md), [cursores](../08-plsql-fundamentos/08-cursor-for-loop.md)
2. Erros: [exceções](../08-plsql-fundamentos/09-excecoes.md), [RAISE e SQLERRM](../08-plsql-fundamentos/10-raise-e-sqlerrm.md), [propagação](../08-plsql-fundamentos/11-escopo-e-propagacao.md), [rastreamento](../09-plsql-avancado/13-rastreamento-de-erro.md)
3. Unidades: [procedures](../09-plsql-avancado/01-procedures.md), [functions](../09-plsql-avancado/02-functions.md), [packages](../09-plsql-avancado/03-packages.md)
4. Triggers com critério: [triggers](../09-plsql-avancado/04-triggers.md), [tabela mutante](../09-plsql-avancado/05-tabela-mutante.md), [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md)
5. Volume: [coleções](../09-plsql-avancado/07-colecoes.md), [BULK COLLECT e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md), [SQL lento em PL/SQL](../11-performance/09-sql-lento-em-plsql.md)
6. Segurança: [SQL dinâmico e injeção](../09-plsql-avancado/09-sql-dinamico.md), [AUTHID](../09-plsql-avancado/14-authid.md)
7. Projeto: [engenharia de software com banco](../20-engenharia-de-software/README.md), [utPLSQL](../09-plsql-avancado/17-utplsql.md), [mini-projetos](../16-mini-projetos/README.md) na ordem 01 → 05

## 3. Investigação e manutenção de sistemas (ERP e afins)

Para quem mantém sistema que não escreveu. Meta: descobrir, medir e provar antes de alterar.

1. Método: [playbooks — o ciclo de investigação](../playbooks/README.md) e o [modelo de registro](../playbooks/modelo-registro.md)
2. Descobrir: [dicionário de dados](../10-dicionario-de-dados/README.md), [roteiro de descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md), [playbook 01](../playbooks/01-estrutura-desconhecida.md), [playbook 02](../playbooks/02-objeto-dependencias-versao.md)
3. Dados que não batem: [playbook 03 — divergência](../playbooks/03-divergencia-de-dados.md), [04 — estoque](../playbooks/04-integridade-de-estoque.md), [05 — entre empresas](../playbooks/05-operacoes-entre-empresas.md), [06 — duplicidades e órfãos](../playbooks/06-duplicidades-e-orfaos.md), [11 — cálculo divergente](../playbooks/11-calculo-divergente.md)
4. Falhas: [playbook 07 — erro em procedure/trigger/job](../playbooks/07-erro-procedure-trigger-job.md), [erros ORA-](../referencias/04-erros-ora.md), [playbook 09 — bloqueios](../playbooks/09-sessoes-e-bloqueios.md)
5. Ferramentas prontas: [kit de diagnóstico](../kit/README.md) e [oradiag](../kit/oradiag/README.md)
6. Alterar com controle: [playbook 12 — teste × produção e implantação](../playbooks/12-teste-producao-implantacao.md)

## 4. Performance

1. [Como o Oracle executa](../11-performance/01-como-o-oracle-executa.md) → [plano estimado](../11-performance/02-explain-plan.md) → [plano real](../11-performance/03-display-cursor.md) → [ler um plano](../11-performance/04-lendo-um-plano.md)
2. [Estatísticas](../11-performance/05-estatisticas.md), [quando o índice é usado](../11-performance/06-quando-o-indice-e-usado.md), [bind variables](../11-performance/07-bind-variables.md), [hints](../11-performance/08-hints.md)
3. Na prática: [playbook 08 — lentidão](../playbooks/08-lentidao.md), [SQL mais caros](../kit/sql/13-sql-mais-caros.sql)

## 5. Integração e automação

1. [Conectividade e sessões](../17-conectividade/README.md): como o cliente chega ao banco, drivers, pools
2. [Integrações](../18-integracoes/README.md): Python, Java, Node.js, Shell, JSON, HTTP, padrões de integração, quando não usar PL/SQL
3. [Automação e dados](../19-automacao-e-dados/README.md): scheduler em produção, cargas, ETL/ELT, BI e relatórios
4. [Ferramentas](../21-ferramentas/README.md) e [IA aplicada](../22-ia-aplicada/README.md)

## 6. Administração para desenvolvedores

[Arquitetura](../13-administracao/01-arquitetura.md), [multitenant](../13-administracao/02-multitenant.md), [usuários](../13-administracao/03-usuarios-e-perfis.md), [privilégios e roles](../13-administracao/04-privilegios-e-roles.md), [sessões](../13-administracao/06-sessoes.md), [locks](../13-administracao/07-locks-e-bloqueios.md), [scheduler](../13-administracao/08-dbms-scheduler.md), [flashback](../13-administracao/09-flashback.md), [NLS](../13-administracao/11-parametros-e-nls.md), [auditoria](../13-administracao/12-auditoria.md)

## 7. Vindo de outro banco

[Outros SGBDs](../14-sgbds/README.md): conceitos, funções equivalentes, paginação e autoincremento, string vazia é NULL, transação e DDL.

## Veja também

- [Índice por problema](por-problema.md) · [catálogo A–Z](catalogo.md) · [glossário](../referencias/05-glossario.md)
