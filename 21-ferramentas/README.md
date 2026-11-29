# 21 — Ferramentas e produtividade

Para quem já escreve SQL e PL/SQL e quer escolher a ferramenta certa para cada tarefa, configurar a IDE sem riscar a produção, aproveitar o que o SQLcl moderno oferece e usar Git no trabalho diário com banco.

Pré-requisitos: [12 — SQL*Plus e SQLcl](../12-sqlplus-sqlcl/README.md) (os comandos básicos não são repetidos aqui). Estrutura de repositório, migrações e pipeline ficam em [20 — Engenharia de software](../20-engenharia-de-software/README.md).

O que está marcado **Testado** foi executado com SQLcl 26.3.1 contra Oracle 21c XE em 2026-11-29. Comportamento de IDEs gráficas (DataGrip, SQL Developer) foi revisado, não executado; o que depende da versão está marcado **verificar na versão**.

| # | Tópico | Conteúdo |
|---|---|---|
| 01 | [Escolha de ferramenta](01-escolha-de-ferramenta.md) | SQL*Plus, SQLcl, SQL Developer, VS Code, DataGrip, DBeaver, Toad: tarefa × ferramenta, autocommit de cada uma |
| 02 | [DataGrip com Oracle](02-datagrip.md) | Conexão read-only e colorida, introspecção em banco grande, modo de transação, binds, live templates, comparação, editor de dados |
| 03 | [SQLcl além do SQL*Plus](03-sqlcl-avancado.md) · [sql](03-sqlcl-avancado.sql) | Conexões salvas, execução não interativa, FORMAT, INFO+, ALIAS com parâmetro, SCRIPT (exige GraalVM), Liquibase, Projects, servidor MCP |
| 04 | [SQL Developer e VS Code](04-sql-developer-e-vscode.md) | Debugger e seus privilégios, SQL Monitor e licença, Data Modeler, debugger × instrumentação |
| 05 | [Git no dia a dia](05-git-no-dia-a-dia.md) · [hook](modelos/pre-commit) · [diff](modelos/gitattributes-plsql) | Fluxo de correção, o que não versionar, hook contra senha, diff de PL/SQL por rotina, `git log -L` |
| 06 | [Produtividade](06-produtividade.md) | Saber onde está, consultas à mão, evidência anexável, não redescobrir |

Continua em [22 — IA aplicada](../22-ia-aplicada/README.md).
