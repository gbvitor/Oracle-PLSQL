# Oracle SQL e PL/SQL — central de referência

Base de estudo, consulta e resolução de problemas sobre Oracle Database: SQL, PL/SQL, dicionário de dados, performance, administração, conectividade, integrações com outras linguagens, automação, engenharia de software de banco, ferramentas e IA aplicada. Em português do Brasil, com os termos originais em inglês preservados e explicados.

- **Oracle 19c é a referência documental, não uma versão homologada.** Recursos que exigem RU específica ou versão posterior recebem marca própria. Consulte a [matriz de compatibilidade](referencias/06-compatibilidade-oracle.md).
- **Exemplos executáveis e evidências.** O schema fictício ([00-ambiente](00-ambiente/README.md)) e o [executor automático](testes/README.md) sustentam testes em Oracle real. Scripts manuais e recursos incompatíveis não equivalem a execução funcional aprovada. As versões e limites efetivamente testados constam dos relatórios.
- **Evidência explícita.** Afirmações não triviais vêm marcadas como **Documentado**, **Testado**, **Recomendação** ou **Depende do contexto**.

## Por onde entrar

| Você quer... | Vá para |
|---|---|
| **Estudar** um assunto do zero, em ordem | [Trilhas de aprendizado](indices/trilhas.md) |
| **Resolver** um problema agora (erro, lentidão, dado que não bate) | [Índice por problema](indices/por-problema.md) · [Playbooks de investigação](playbooks/README.md) |
| **Rodar** um diagnóstico pronto | [Kit de diagnóstico](kit/README.md) (scripts SQL e a ferramenta `oradiag`) |
| **Consultar** sintaxe, máscara, erro ou termo | [Folha de SQL](referencias/01-folha-sql.md) · [folha de PL/SQL](referencias/02-folha-plsql.md) · [erros ORA-](referencias/04-erros-ora.md) · [glossário bilíngue](referencias/05-glossario.md) |
| **Procurar** qualquer coisa | [Catálogo A–Z](indices/catalogo.md) (Ctrl+F) |

## Mapa do conteúdo

**Linguagem e banco** — estudo em ordem

| Seção | Conteúdo |
|---|---|
| [00 — Ambiente](00-ambiente/README.md) | Laboratório (FreeSQL, container, `docker compose`), usuário de estudo, schema e dados de exemplo |
| [01 — Fundamentos](01-fundamentos/README.md) | Modelo relacional, tipos de dados, NULL, DUAL, pseudocolunas, ordem lógica de execução |
| [02 — Cláusulas](02-clausulas/README.md) | SELECT, WHERE, GROUP BY, HAVING, ORDER BY, FETCH, WITH, CONNECT BY, PIVOT, FOR UPDATE, flashback query, MATCH_RECOGNIZE |
| [03 — Expressões e condições](03-expressoes-e-condicoes/README.md) | Operadores, CASE, DECODE, lógica de três valores, IN, BETWEEN, LIKE, EXISTS, datas, REGEXP_LIKE |
| [04 — Funções](04-funcoes/README.md) | Texto, número, data, conversão, NULL, agregação, analíticas, expressões regulares, JSON |
| [05 — Consultas](05-consultas/README.md) | Joins, subqueries, conjuntos, top-N por grupo, duplicidades, gaps and islands, LATERAL |
| [06 — DML e transações](06-dml-e-transacoes/README.md) | INSERT, UPDATE, DELETE, MERGE, transações, consistência de leitura, locks, isolamento, DML error logging |
| [07 — DDL e objetos](07-ddl-e-objetos/README.md) | Tabelas, constraints, índices, views, materialized views, sequences, particionamento, DBMS_METADATA |
| [08 — PL/SQL: fundamentos](08-plsql-fundamentos/README.md) | Blocos, tipos, SELECT INTO, controle, cursores, exceções, records |
| [09 — PL/SQL: avançado](09-plsql-avancado/README.md) | Procedures, functions, packages, triggers, coleções, BULK, SQL dinâmico, transação autônoma, AUTHID, dependências, utPLSQL |
| [10 — Dicionário de dados](10-dicionario-de-dados/README.md) | USER_/ALL_/DBA_, V$, roteiro de descoberta de schema desconhecido |
| [11 — Performance](11-performance/README.md) | Plano de execução, DBMS_XPLAN, estatísticas, índices, bind variables, hints |
| [12 — SQL*Plus e SQLcl](12-sqlplus-sqlcl/README.md) | Conexão, scripts, variáveis, formatação, spool, controle de erro |
| [13 — Administração](13-administracao/README.md) | Arquitetura, multitenant, usuários, privilégios, sessões, locks, scheduler, flashback, Data Pump, NLS, auditoria |
| [14 — Outros SGBDs](14-sgbds/README.md) | Conceitos gerais e equivalências com PostgreSQL, SQL Server e MySQL |
| [15 — Casos de uso](15-casos-de-uso/README.md) | Soluções completas para problemas recorrentes |
| [16 — Mini-projetos](16-mini-projetos/README.md) | Estoque, biblioteca, faturamento, log e auditoria, API com utPLSQL |

**Ecossistema** — conectar, integrar, automatizar, construir

| Seção | Conteúdo |
|---|---|
| [17 — Conectividade e sessões](17-conectividade/README.md) | Oracle Net, Easy Connect, tnsnames, listener, serviços, drivers, pools, database links, diagnóstico de conexão |
| [18 — Integrações](18-integracoes/README.md) | Python, Java, Node.js/TypeScript, C#, Shell; JSON e XML; HTTP a partir do banco; ORDS; padrões de integração; quando não usar PL/SQL |
| [19 — Automação e dados](19-automacao-e-dados/README.md) | Scheduler em produção, cadeias, cargas de arquivo, ETL/ELT, paralelismo, modelagem analítica, relatórios |
| [20 — Engenharia de software](20-engenharia-de-software/README.md) | Arquitetura de código, erros, instrumentação, debugging, testes, antipadrões, Git, CI/CD, implantação e rollback |
| [21 — Ferramentas](21-ferramentas/README.md) | Escolha de ferramenta, DataGrip, SQLcl avançado, SQL Developer, Git, produtividade |
| [22 — IA aplicada](22-ia-aplicada/README.md) | Onde a IA ajuda e onde erra, contexto de schema, fluxo verificável, agentes e MCP, busca vetorial |

**Trabalho e consulta**

| Pasta | Conteúdo |
|---|---|
| [Playbooks](playbooks/README.md) | Investigação por sintoma: estrutura desconhecida, dependências e versão, divergência de dados, estoque, operações entre empresas, duplicidades, erros, lentidão, bloqueios, permissões, cálculos, implantação |
| [Kit](kit/README.md) | Scripts de diagnóstico somente leitura e o `oradiag` (snapshot, diff, documentação de schema, DDL e checagem estrutural) |
| [Referências](referencias/README.md) | Folhas de consulta, máscaras de formato, erros ORA-, glossário bilíngue |
| [Índices](indices/README.md) | Trilhas, índice por problema, catálogo A–Z e `catalogo.json` |

## Versões

| Marca | Significado |
|---|---|
| (nenhuma) | 19c como alvo documental; confirme RU, edição e evidência de execução |
| `[19.7+]` / `[19.28+]` | Recurso exige a RU indicada no 19c; não implica suporte em todas as releases intermediárias |
| `[21c+]` / `[23ai+]` | Exige 21c / 23ai ou superior (o 26ai é a release 23.26) |
| `[legado]` | Sintaxe antiga, para ler código existente |

O laboratório automatizado utiliza Oracle XE 21c e Oracle AI Database Free 26ai (release 23.26). Há imagens oficiais Oracle Database 19c Enterprise Edition no Oracle Container Registry, sujeitas aos termos aplicáveis; não são uma edição Free/XE equivalente ao laboratório atual. Não há execução comprovada em 19c. O CI em versões posteriores não certifica compatibilidade retroativa.

## Estado da validação

Referência de CI funcional com contagens verificadas: [execução #35](https://github.com/gbvitor/Oracle-PLSQL/actions/runs/46294364636), commit `8bb1eed`, Oracle 21c XE e 26ai Free. Cada banco avaliou 245 unidades SQL (229 automáticas e 16 manuais), sem falhas; 30 testes unitários do executor, 58 unitários do oradiag e 17 integrações em cada banco. Validações funcionais #36–38 também aprovadas. A contagem não significa execução de toda funcionalidade (há guardas de versão). A evolução e os limites estão no [changelog](CHANGELOG.md). O 19c permanece alvo documental.

## Contribuir e manter

- Convenções de tópico, script e nomenclatura: [CONVENCOES.md](CONVENCOES.md)
- Regras para contribuições humanas e de agentes de IA: [AGENTS.md](AGENTS.md)
- Estado da evolução, decisões e próximos passos: [CONTINUIDADE.md](CONTINUIDADE.md)
- Validação: [testes/README.md](testes/README.md); verificadores em `manutencao/` (links, referências, glossário, catálogo); CI em `.github/workflows/validacao.yml`

## Licença

Os scripts e o código estão sob a licença [MIT](LICENSE). Os textos (`.md`) estão sob a [Creative Commons Atribuição 4.0 Internacional (CC BY 4.0)](https://creativecommons.org/licenses/by/4.0/deed.pt-br): podem ser copiados e adaptados, inclusive para uso comercial, desde que o autor seja citado.

A distribuição contém fontes próprias e manifestos; não incorpora binários Oracle. Obtenha os drivers pelos canais oficiais e observe seus termos de licença, independentes das licenças deste projeto. Consulte a [política de segurança](.github/SECURITY.md). Oracle 19c permanece alvo documental até homologação efetiva.

Repositório público: todos os dados são fictícios; nenhum exemplo usa estrutura, nome de tabela ou dado de sistema real de empresa.
