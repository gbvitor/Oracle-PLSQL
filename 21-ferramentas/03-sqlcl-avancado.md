# SQLcl além do SQL*Plus

## O que é

O básico do SQLcl (formatos de saída, `DDL`, `INFO`, `HISTORY`, `ALIAS`, `LOAD`/`UNLOAD`) está em [12/10 — SQLcl](../12-sqlplus-sqlcl/10-sqlcl.md). Este tópico cobre o que aparece no uso diário avançado e nas versões recentes: conexões salvas, execução não interativa, formatação de código, extensões em JavaScript, Liquibase e Projects, e o servidor MCP para assistentes de IA.

Tudo marcado **Testado** foi executado com o **SQLcl 26.3.1** (Java 21) contra Oracle 21c XE em 2026-11-29. Os comandos do script [03-sqlcl-avancado.sql](03-sqlcl-avancado.sql) só existem no SQLcl.

## Versões

O SQLcl tem numeração por ano e trimestre (24.x, 25.x, 26.x), independente da versão do banco, e conecta em bancos antigos. Ele avisa quando há versão nova (desligue com `-noupdates` em scripts). Recursos mudam rápido entre versões: confira o que a sua tem antes de montar um processo em cima.

## Conexões salvas (CONNMGR)

```text
SQL> CONN -save lab21 -savepwd estudo/"Estudo#2026"@localhost:1521/XEPDB1
SQL> CONNMGR LIST
SQL> CONNMGR SHOW lab21
SQL> CONN -name lab21
$ sql -name lab21
```

- **Testado:** cada conexão salva vira uma pasta em `~/.dbtools/connections` (perfil do usuário do sistema operacional), com um `dbtools.properties` (nome, usuário, string de conexão) e, com `-savepwd`, a senha num `credentials.sso` (formato de wallet de login automático: qualquer processo daquele usuário do sistema consegue usá-la).
- O nome salvo é o que o servidor MCP usa (abaixo) e o que evita senha na linha de comando de scripts.
- **Recomendação:** não salve senha de produção numa máquina compartilhada; sem `-savepwd`, o SQLcl pede a senha ao conectar.

## Execução não interativa

| Forma | Uso |
|---|---|
| `sql -S usuario@banco @script.sql` | Script, silencioso. O padrão para automação |
| `sql -name lab21 -e "comando" -e "outro"` | Comandos curtos na inicialização, depois sai. Não combina com `@script` nem com stdin (**Testado**, ajuda do 26.3) |
| `sql -L ...` | Não pergunta a senha de novo se o login falhar: script falha em vez de travar esperando |
| `sql -noupdates` | Não consulta o site de atualizações |
| `sql -R 4` | Modo restrito: desliga os comandos que mexem em arquivo (bom para expor o cliente a terceiros) |

- O código de saída é controlado por `WHENEVER SQLERROR EXIT` e `EXIT n`, igual ao SQL*Plus ([controle de erro](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)).
- **Testado:** em 26.3, `HELP` sem argumento abre um **paginador interativo**. Num script ou pipeline isso trava a execução; use `HELP <comando>` interativamente e nunca `HELP` em script.
- Não ponha senha em `-e` nem na linha de comando: aparece no histórico do shell e na lista de processos.

## FORMAT: padronizar o código

```text
SQL> FORMAT FILE entrada.sql saida.sql
SQL> FORMAT BUFFER
```

**Testado:** `select id_cliente,nome from clientes where uf='SP' and ativo='S' order by 2;` vira

```sql
SELECT
    id_cliente,
    nome
FROM
    clientes
WHERE
        uf = 'SP'
    AND ativo = 'S'
ORDER BY
    2;
```

Útil para padronizar antes de revisar. Mesma armadilha do formatador da IDE: reformatar arquivo legado inteiro produz um diff que esconde a mudança real ([Git no dia a dia](05-git-no-dia-a-dia.md)).

## INFO+ e DDL: o que esperar

- **Testado:** `INFO+ tabela` mostra colunas com `LOW_VALUE`, `HIGH_VALUE`, `NUM_DISTINCT` e `HISTOGRAM` vindos das **estatísticas**: em tabela nunca analisada, essas colunas e `LAST ANALYZED` vêm vazias. Vazio não quer dizer "sem dados" ([estatísticas](../11-performance/05-estatisticas.md)).
- `DDL tabela` usa o `DBMS_METADATA` do banco; a saída inclui cláusulas de armazenamento (`STORAGE`, `TABLESPACE`, `PCTFREE`). Para versionar, desligue-as: `SET DDL STORAGE OFF` e `SET DDL SEGMENT_ATTRIBUTES OFF` (**Testado**: o `CREATE TABLE` sai só com colunas e constraints), ou use o `DBMS_METADATA` diretamente ([comentários e DBMS_METADATA](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)).
- **Testado (SQLcl 26.3 contra 21c XE):** a saída de `DDL tabela` trouxe, além do DDL, um `INSERT /*+ APPEND NESTED_TABLE_SET_REFS */ ... FROM "DONO"."TABELA"@ KU$` — instrução interna do `DBMS_METADATA`, que não é DDL e não deve ser reexecutada. **Revise sempre o DDL gerado antes de versionar ou aplicar.**

## ALIAS e HISTORY

```text
SQL> ALIAS ativos_uf=SELECT uf, COUNT(*) qtd FROM clientes WHERE ativo = 'S' GROUP BY uf ORDER BY uf;
SQL> ativos_uf
```

**Testado:** o alias vira um comando, e aceita parâmetros: em `ALIAS pedidos_cliente=SELECT ... WHERE id_cliente = :1;`, o comando `pedidos_cliente 1` passa `1` para o `:1` como bind ([script](03-sqlcl-avancado.sql)). Alias ficam salvos entre sessões; há subcomandos para gravar e carregar alias de arquivo (`ALIAS SAVE`/`ALIAS LOAD`, **verificar na versão**), o que permite versionar os da equipe. Bom lugar para as consultas de investigação do [kit](../kit/README.md).

`HISTORY` funciona na sessão interativa; em execução por script (`-S @arquivo`) não registrou nada no teste. Desligue com `-nohistory` quando os comandos tiverem dado sensível.

## SCRIPT: extensões em JavaScript

O comando `SCRIPT` executa JavaScript com acesso à sessão (o objeto `ctx` escreve na saída; `util` executa SQL). Desde o Java 15 o motor Nashorn não vem mais no JDK, e o SQLcl passou a depender de um JDK com motor JavaScript.

**Testado (SQLcl 26.3, OpenJDK 21):** `SCRIPT` responde `JavaScript engine not found. GraalVM with Nodejs/Javascript support is required.` Conclusão prática: só use `SCRIPT` se a equipe padronizar o GraalVM; para automação, um script Python com `python-oracledb` é mais portátil ([integrações](../18-integracoes/README.md)).

## Liquibase e Projects

- **Testado:** o 26.3 traz o Liquibase embutido (`LB VERSION` → Liquibase 4.33.0, extensão 26.3.1.0) e o comando `PROJECT` (sem subcomando, responde pedindo um: `project [TAB]` lista as opções).
- Como estruturar um repositório de objetos e um fluxo de migração com esses comandos está em [versionamento](../20-engenharia-de-software/07-versionamento.md) e [CI/CD](../20-engenharia-de-software/08-ci-cd.md). Não repita aqui: os subcomandos mudam entre versões; consulte `HELP PROJECT` e `LB HELP` na sua.

## Servidor MCP

`sql -mcp` transforma o SQLcl num servidor MCP (*Model Context Protocol*): um assistente de IA compatível passa a listar as conexões salvas, conectar e executar SQL por ele.

**Testado (26.3.1):** o servidor se identifica como `sqlcl-mcp-server` e oferece, entre outras, as ferramentas `connections_list`, `connect`, `disconnect`, `sql_run`, `sqlcl_run` e `schema_information`. Detalhes, riscos e a configuração segura (usuário somente leitura, banco de laboratório) estão em [22/04 — Agentes e MCP](../22-ia-aplicada/04-agentes-e-mcp.md).

## Armadilhas

- `HELP` em script trava no paginador (26.x).
- `SCRIPT` sem GraalVM não funciona.
- Comandos próprios do SQLcl dão `SP2-0734` no SQL*Plus: script de deploy que precisa rodar nos dois não pode usá-los ([10-sqlcl](../12-sqlplus-sqlcl/10-sqlcl.md)).
- Conexões salvas com senha ficam no perfil do usuário do sistema: proteja a máquina como protegeria o arquivo de senhas.

## Documentação oficial

- [Oracle SQLcl — página do produto e download](https://www.oracle.com/database/sqldeveloper/technologies/sqlcl/)
- [Oracle SQLcl User's Guide](https://docs.oracle.com/en/database/oracle/sql-developer-command-line/)

## Veja também

- [12/10 — SQLcl: o básico](../12-sqlplus-sqlcl/10-sqlcl.md)
- [Escolha de ferramenta](01-escolha-de-ferramenta.md)
- [Agentes e MCP](../22-ia-aplicada/04-agentes-e-mcp.md)
- [Versionamento de objetos](../20-engenharia-de-software/07-versionamento.md)
- [CI/CD](../20-engenharia-de-software/08-ci-cd.md)
