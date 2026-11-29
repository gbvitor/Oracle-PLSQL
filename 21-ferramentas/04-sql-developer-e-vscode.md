# SQL Developer e a extensão para VS Code

## O que é

**SQL Developer** é a IDE gratuita da Oracle, em Java, focada em Oracle. A **extensão SQL Developer para VS Code** leva conexões, planilhas SQL e navegação de objetos para dentro do VS Code. A Oracle tem apresentado a extensão como a direção principal das ferramentas de desenvolvimento; a IDE desktop continua disponível (**Depende do contexto**: confira os anúncios atuais na página do produto antes de padronizar uma equipe).

Não vale a pena listar menus aqui (mudam a cada versão). Vale saber **quais recursos justificam abrir o SQL Developer** mesmo para quem usa outra IDE no dia a dia.

## Recursos que fazem diferença

| Recurso | Para que | Requisitos |
|---|---|---|
| **Debugger PL/SQL** | Passo a passo, breakpoints, inspeção de variáveis numa procedure | Privilégios `DEBUG CONNECT SESSION` e `DEBUG` no objeto (ou `DEBUG ANY PROCEDURE`); compilar a unidade para depuração; em versões recentes, a depuração usa o protocolo JDWP e pode exigir ACL de rede para o banco abrir a conexão de volta para a máquina do desenvolvedor (**Documentado**, *Database PL/SQL Packages* — `DBMS_DEBUG_JDWP`) |
| **Real Time SQL Monitoring** | Ver, durante a execução, em que passo do plano um SQL longo está e quanto tempo cada um consumiu | **Tuning Pack** (licença do Enterprise Edition). Sem a licença, não use, nem pela IDE ([ferramentas de performance](../11-performance/10-ferramentas.md)) |
| **Relatórios prontos** | Sessões, locks, objetos inválidos, espaço, jobs | Os de ASH/AWR exigem **Diagnostics Pack** |
| **Data Modeler** | Diagrama ER a partir do banco (engenharia reversa), modelo lógico e físico, DDL | Gratuito |
| **Database Diff / Copy** | Comparar ou copiar objetos entre conexões | Gratuito; para comparação versionável use [`oradiag`](../kit/oradiag/README.md) |
| **Unit Test** | Repositório de testes de PL/SQL da própria ferramenta | Prefira utPLSQL, que roda em CI ([testes](../20-engenharia-de-software/05-testes.md)) |
| **Formatador e templates** | Padronizar código | Mesma armadilha de qualquer formatador ([Git](05-git-no-dia-a-dia.md)) |

## Debugger ou instrumentação?

O debugger é ótimo para entender **uma** execução de uma rotina que você controla, num banco de desenvolvimento. Não serve para o problema que só acontece em produção, sob carga, às 3h da manhã, numa sessão de job. Para esse caso, a resposta é instrumentação: log com contexto, `DBMS_APPLICATION_INFO`, backtrace ([instrumentação](../20-engenharia-de-software/03-instrumentacao.md), [debugging](../20-engenharia-de-software/04-debugging.md)).

**Recomendação:** nunca dê `DEBUG ANY PROCEDURE` em produção; e lembre que compilar para depuração (`PLSQL_OPTIMIZE_LEVEL` baixo / `DEBUG`) muda o código gerado: não deixe unidades compiladas assim em produção.

## Armadilhas

- **Licença por clique.** Telas de "Performance Hub", ASH, AWR e SQL Monitor aparecem para qualquer usuário com privilégio, mas usar exige licença. O banco registra o uso de recursos em `DBA_FEATURE_USAGE_STATISTICS`.
- **Autocommit:** na IDE desktop vem desligado por padrão (**verificar na versão**); ao fechar com transação pendente, ela pergunta se confirma. Responda lendo a pergunta.
- **Versão do JDK:** o SQL Developer desktop é sensível à versão do Java; use o pacote que já inclui o JDK quando houver.

## Documentação oficial

- [Oracle SQL Developer — página do produto](https://www.oracle.com/database/sqldeveloper/)
- [Oracle SQL Developer User's Guide](https://docs.oracle.com/en/database/oracle/sql-developer/)
- [Oracle SQL Developer Data Modeler](https://www.oracle.com/database/sqldeveloper/technologies/sql-data-modeler/)
- [Database PL/SQL Packages and Types Reference — DBMS_DEBUG_JDWP](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_DEBUG_JDWP.html)

## Veja também

- [Escolha de ferramenta](01-escolha-de-ferramenta.md)
- [Debugging em PL/SQL](../20-engenharia-de-software/04-debugging.md)
- [Ferramentas de performance e licenças](../11-performance/10-ferramentas.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
