# Escolha de ferramenta: qual cliente para qual tarefa

## O que é

Não existe "a" ferramenta Oracle. Cada cliente resolve bem um conjunto de tarefas e mal outro. Quem trabalha com banco todo dia costuma usar **dois**: uma IDE gráfica para explorar e escrever, e um cliente de linha de comando para tudo que precisa ser repetível (deploy, script agendado, coleta de evidência).

## As opções

| Ferramenta | Tipo | Custo | Conecta por | Ponto forte |
|---|---|---|---|---|
| SQL*Plus | Linha de comando | Gratuito (vem com o banco e o Instant Client) | OCI (Instant Client) | Está em todo servidor; referência de comportamento de script |
| SQLcl | Linha de comando | Gratuito (só precisa de Java) | JDBC thin | SQL*Plus com histórico, autocompletar, DDL, CSV/JSON, Liquibase, servidor MCP |
| SQL Developer | IDE gráfica (Java) | Gratuito | JDBC | Debugger PL/SQL, Data Modeler, relatórios, recursos de DBA prontos |
| SQL Developer para VS Code | Extensão | Gratuito | JDBC | Oracle dentro do editor que você já usa para Python/Java/JS |
| DataGrip / Database Tools do IntelliJ | IDE gráfica, multibanco | Pago (JetBrains) | JDBC | Editor e navegação de código excelentes, refatoração, comparação, multibanco |
| DBeaver Community | IDE gráfica, multibanco | Gratuito (há edição paga) | JDBC | Multibanco sem custo, exportação de dados |
| Toad for Oracle | IDE gráfica | Pago (Quest) | OCI | Muito usado em equipes de DBA/sustentação; muitos assistentes prontos |

## Tarefa × ferramenta

| Tarefa | Melhor escolha | Por quê |
|---|---|---|
| Explorar schema desconhecido, navegar por dependências | DataGrip, SQL Developer | Árvore de objetos, "find usages", ir para definição |
| Escrever e refatorar package grande | DataGrip | Editor, navegação e renomear com segurança |
| Depurar PL/SQL passo a passo | SQL Developer | Debugger maduro ([04](04-sql-developer-e-vscode.md)) |
| Script de deploy, tarefa agendada, pipeline de CI | SQLcl ou SQL*Plus | Repetível, versionável, código de saída ([07-whenever-sqlerror](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)) |
| Coleta de evidência para um chamado | SQL*Plus/SQLcl com `SPOOL` | Saída em arquivo, com data, que pode ser anexada ([06-spool](../12-sqlplus-sqlcl/06-spool.md)) |
| Gerar DDL ou `INSERT`s de poucas linhas | SQLcl (`DDL`, `SET SQLFORMAT insert`) | Um comando ([10-sqlcl](../12-sqlplus-sqlcl/10-sqlcl.md)) |
| Exportar resultado para planilha | DataGrip, DBeaver, SQLcl `csv` | Todos resolvem; SQLcl é o único automatizável |
| Comparar schemas de dois ambientes | DataGrip (compare), SQL Developer (Database Diff), [`oradiag`](../kit/oradiag/README.md) | `oradiag` gera relatório versionável e roda em CI |
| Modelagem (diagrama ER) | SQL Developer Data Modeler | Gratuito e completo |
| Ligar um assistente de IA a um banco de laboratório | SQLcl (`sql -mcp`) | Servidor MCP oficial ([22/04](../22-ia-aplicada/04-agentes-e-mcp.md)) |
| Servidor sem interface gráfica | SQL*Plus | É o que está instalado |

## Quando usar e quando evitar

- **Recomendação:** padronize na equipe **um** cliente de linha de comando para scripts de implantação. Script que funciona "na minha IDE" e falha no SQL*Plus é a origem clássica de deploy quebrado: a IDE aceita sintaxe que o SQL*Plus não aceita (bloco PL/SQL sem `/` no fim, `&` em comentário, comando próprio da ferramenta).
- Use a IDE para **desenvolver** e a linha de comando para **executar em ambiente compartilhado**. A IDE é ótima para explorar, ruim como trilha de auditoria.
- Evite editar dados de produção pela grade de resultados de qualquer IDE: não deixa script, não passa por revisão e, com autocommit ligado, não tem volta ([DataGrip, editor de dados](02-datagrip.md#editor-de-dados)).

## Armadilhas

- **Autocommit.** O padrão varia: SQL*Plus e SQLcl **não** fazem commit sozinhos (mas fazem ao sair, se `EXITCOMMIT ON`, que é o padrão); DataGrip e DBeaver vêm em modo automático; o servidor MCP do SQLcl conecta com `AUTOCOMMIT ON` (**Testado**, SQLcl 26.3). Confira antes do primeiro `UPDATE`.
- **Formato de data diferente na tela.** Cada cliente aplica o próprio `NLS_DATE_FORMAT`. "No DataGrip aparece a hora e no SQL*Plus não" é configuração do cliente, não diferença no dado.
- **Mesma conta, sessões diferentes.** Duas abas ou consoles podem ser duas sessões: o que uma alterou sem `COMMIT` a outra não vê ([consistência de leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md)).

## Veja também

- [DataGrip com Oracle](02-datagrip.md)
- [SQLcl além do SQL*Plus](03-sqlcl-avancado.md)
- [12 — SQL*Plus e SQLcl](../12-sqlplus-sqlcl/README.md)
- [Drivers e conexões](../17-conectividade/README.md)
- [Versionamento de objetos](../20-engenharia-de-software/07-versionamento.md)
