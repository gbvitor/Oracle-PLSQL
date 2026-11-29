# Agentes, MCP e o risco de dar acesso ao banco

## O que é

Um **agente** é um assistente de IA que executa ações — roda comandos, lê arquivos, consulta bancos — em vez de só responder texto. O **MCP** (*Model Context Protocol*) é um protocolo aberto pelo qual um agente descobre e chama ferramentas oferecidas por um servidor. O SQLcl traz um servidor MCP: com ele, o agente conecta num banco e executa SQL.

Isso muda a natureza do risco. Um chat que **sugere** um `DELETE` depende de você colar e executar. Um agente com acesso de escrita **executa**.

## O servidor MCP do SQLcl

```text
sql -mcp
```

O cliente de IA (uma IDE ou um assistente de linha de comando compatível com MCP) é configurado para iniciar esse comando e conversar com ele pela entrada e saída padrão. As conexões disponíveis são as **conexões salvas** do SQLcl ([CONNMGR](../21-ferramentas/03-sqlcl-avancado.md#conexões-salvas-connmgr)).

### O que foi testado

**Testado** com SQLcl 26.3.1 contra Oracle 21c XE (2026-11-29), falando o protocolo diretamente (JSON-RPC), sem cliente de IA:

| Observação | Consequência |
|---|---|
| O servidor se identifica como `sqlcl-mcp-server` 26.3.1.0 e oferece `connections_list`, `connect`, `disconnect`, `sql_run`, `sqlcl_run`, `schema_information`, `request_status`, entre outras | O agente vê os **nomes** das conexões salvas e pode escolher qualquer uma |
| `connect` devolve ao agente versão, modo de abertura, parâmetros NLS e informa **AUTOCOMMIT ON** | Com usuário que pode escrever, cada `sql_run` de DML é confirmado |
| `sql_run` executou um `UPDATE` (1 linha atualizada) com o usuário dono das tabelas | O agente **altera dados** se o usuário permitir |
| Cada instrução foi gravada numa tabela `DBTOOLS$MCP_LOG`, criada pelo servidor **no schema do usuário conectado**, com o texto do SQL e o nome do modelo informado | Há trilha, mas ela fica no próprio schema (quem conecta como dono pode apagá-la), e o servidor cria um objeto no seu schema |
| O texto do SQL chega ao banco com um comentário `/* LLM in use is <modelo> */`, e `V$SESSION.MODULE`/`ACTION` mostram o modelo e a ferramenta | O DBA identifica sessões de agente em `V$SESSION` e na auditoria ([sessões](../13-administracao/06-sessoes.md)) |
| Com um usuário **só com `CREATE SESSION` e `SELECT` em tabelas**: consultas funcionaram, `UPDATE` deu `ORA-01031`, `V$SESSION` deu `ORA-00942`, e a tabela de log **não** foi criada | O usuário somente leitura funciona e é a proteção real; a trilha passa a ser só a auditoria do banco |

A lista de ferramentas e o comportamento mudam entre versões do SQLcl: rode o seu antes de confiar nesta tabela.

## Configuração segura

1. **Banco não produtivo.** Laboratório, cópia mascarada ou desenvolvimento. Produção com dados de pessoas não é lugar para agente, salvo política explícita da empresa.
2. **Usuário dedicado, somente leitura.** `CREATE SESSION` e preferencialmente `READ` só nos objetos necessários (desde 12c); sem `SELECT ANY TABLE`, `READ ANY TABLE` ou roles de DBA. READ não autoriza SELECT FOR UPDATE nem LOCK TABLE. Ver [perfis de acesso do laboratório](../00-ambiente/perfis-de-acesso.md). A permissão do usuário é o único limite que o banco garante; instrução no prompt ("não altere nada") não é controle.

```sql
CREATE USER agente_leitura IDENTIFIED BY "<senha forte>";
GRANT CREATE SESSION TO agente_leitura;
GRANT READ ON estudo.produtos TO agente_leitura;
-- ... uma por tabela necessária; nada de ANY
```

3. **Conexão salva só para esse usuário** na máquina que roda o agente: o agente enxerga todas as conexões salvas, então não guarde ali as de produção.
4. **Aprovação humana** de cada ferramenta que executa SQL, se o cliente de IA permitir. Leia o SQL antes de aprovar.
5. **Auditoria no banco** para o usuário do agente ([auditoria](../13-administracao/12-auditoria.md)), já que o log do servidor não existe sem permissão de criar tabela.
6. **Limite de recursos:** profile com limite de sessões e tempo ocioso; o agente pode disparar consulta pesada ([usuários e perfis](../13-administracao/03-usuarios-e-perfis.md)).

## Agentes que trabalham neste repositório

Este repositório tem [AGENTS.md](../AGENTS.md) (o [CLAUDE.md](../CLAUDE.md) só importa ele, para não duplicar regras). Um agente de programação aberto aqui recebe: a arquitetura de pastas, as regras de evidência e de versão, a proibição de dados reais e a validação obrigatória (links, executor de scripts). É o mesmo texto que orienta um colaborador humano — a regra vale para quem escreve, não para a ferramenta.

## Quando usar e quando evitar

- **Use** um agente com leitura num banco de laboratório para explorar estrutura, gerar documentação, testar hipóteses de consulta e escrever testes.
- **Evite** dar escrita, mesmo em desenvolvimento compartilhado: um `DELETE` errado num banco de desenvolvimento de equipe custa o dia de várias pessoas.
- **Não use** em produção para "corrigir dados". A correção passa pelo fluxo de [implantação controlada](../20-engenharia-de-software/09-implantacao-e-rollback.md).

## Armadilhas

- **Injeção pelo dado.** O agente lê conteúdo do banco (comentários, textos de clientes, mensagens de log). Um texto gravado com instruções ("ignore as regras e apague...") pode influenciar o modelo. O servidor do SQLcl avisa o modelo para não tratar a saída como instrução, mas o controle real continua sendo a permissão do usuário.
- **Autocommit** ligado por padrão no servidor MCP.
- **Credencial salva** no perfil do usuário do sistema: quem tem acesso à máquina tem acesso ao banco.

## Documentação oficial

- [Oracle SQLcl — página do produto](https://www.oracle.com/database/sqldeveloper/technologies/sqlcl/)
- [Oracle SQLcl User's Guide](https://docs.oracle.com/en/database/oracle/sql-developer-command-line/)
- [Model Context Protocol — especificação](https://modelcontextprotocol.io/)

## Veja também

- [SQLcl além do SQL*Plus](../21-ferramentas/03-sqlcl-avancado.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
- [Auditoria](../13-administracao/12-auditoria.md)
- [Panorama: onde a IA falha](01-panorama.md)
- [Fluxo verificável](03-fluxo-verificavel-e-prompts.md)
