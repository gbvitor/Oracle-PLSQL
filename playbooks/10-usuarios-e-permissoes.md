# Playbook 10 — Auditoria de usuários e permissões

Duas perguntas que aparecem juntas: "**quem pode** fazer isto?" (antes do incidente, numa revisão de acesso) e "**quem fez** isto?" (depois). A primeira o dicionário responde inteira. A segunda depende do que estava ligado antes do fato — e é preciso saber dizer, com precisão, o que não dá para descobrir.

Script: [10-usuarios-e-permissoes.sql](10-usuarios-e-permissoes.sql). Base: [privilégios no dicionário](../10-dicionario-de-dados/08-privilegios.md), [privilégios e roles](../13-administracao/04-privilegios-e-roles.md), [auditoria](../13-administracao/12-auditoria.md).

## Sintoma típico

- Revisão periódica de acessos (exigência de auditoria interna, LGPD, SOX).
- "Como esse usuário conseguiu apagar a tabela?"
- Usuário de integração com privilégio demais; usuário de quem saiu da empresa ainda ativo.
- "Quem alterou o limite de crédito do cliente ontem?" — sem trilha de auditoria configurada.
- Procedure funciona para um usuário e dá `ORA-00942`/`ORA-01031` para outro.

## Perguntas iniciais

1. O privilégio que interessa é de **sistema** (`CREATE TABLE`, `DELETE ANY TABLE`), de **objeto** (`UPDATE ON clientes`) ou de **role**?
2. Há grants para `PUBLIC`? Valem para todo usuário, atual e futuro.
3. O acesso acontece por SQL direto (roles valem) ou dentro de procedure `AUTHID DEFINER` (roles **não** valem, vale o privilégio do dono — [AUTHID](../09-plsql-avancado/14-authid.md))?
4. A aplicação conecta com um usuário único compartilhado? Então "quem" no banco é sempre o mesmo, e a identidade real está na aplicação (`CLIENT_IDENTIFIER`, tabelas de log do sistema).
5. Que auditoria estava ligada **antes** do fato? Unified Auditing (políticas em `AUDIT_UNIFIED_POLICIES`), auditoria tradicional, triggers de log, log do ERP.

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Privilégio chega por role aninhada | Árvore de `DBA_ROLE_PRIVS` a partir do usuário | Só grants diretos |
| Privilégio `ANY` (`SELECT ANY TABLE`, `DELETE ANY TABLE`) | `DBA_SYS_PRIVS` direto e nas roles da árvore | Nenhum `% ANY %` |
| Grant para `PUBLIC` | `DBA_TAB_PRIVS WHERE grantee = 'PUBLIC'` nos objetos do sistema | Nenhum |
| `WITH GRANT OPTION`/`ADMIN OPTION` repassando acesso | `GRANTABLE = 'YES'`, `ADMIN_OPTION = 'YES'` | Ninguém pode repassar |
| Usuário compartilhado | Mesmo `USERNAME` em sessões de máquinas/pessoas diferentes | Um usuário por pessoa/aplicação |
| Conta sem uso | `DBA_USERS.LAST_LOGIN` antigo ou nulo | Login recente |

## Coleta de evidências: quem pode

1. **Árvore de roles** do usuário (`CONNECT BY` em `DBA_ROLE_PRIVS`). Privilégio que "ninguém deu" costuma estar duas roles abaixo.
2. **Privilégios de sistema efetivos**, diretos e de cada role da árvore, com origem e alerta para `ANY`/administração. `SELECT ANY DICTIONARY` do usuário de estudo aparece marcado: é amplo, e foi dado de propósito para o laboratório.
3. **Privilégios de objeto** concedidos nos objetos do schema, com `PUBLIC` primeiro.
4. **Contas**: `ACCOUNT_STATUS`, `PROFILE`, `LAST_LOGIN` `[12c+]`, `EXPIRY_DATE`, filtrando `ORACLE_MAINTAINED = 'N'`. Conta aberta sem login há meses é a primeira candidata a bloqueio ([usuários e perfis](../13-administracao/03-usuarios-e-perfis.md)).

Lembre que o dicionário mostra o **estado atual**. "Quem tinha acesso em março" só se responde com histórico guardado (auditoria de `GRANT`/`REVOKE` ou fotos periódicas destas consultas).

## Coleta de evidências: quem fez (sem auditoria ligada)

O que ainda pode existir, do mais recente ao mais duradouro:

| Fonte | Responde | Limite |
|---|---|---|
| `ORA_ROWSCN` | Quando (aproximado) foi o último commit no **bloco** da linha | Por bloco, não por linha (salvo tabela com `ROWDEPENDENCIES`); não diz quem |
| Flashback Version Query (`VERSIONS BETWEEN`) | Valores anteriores, operação, instante e `XID` da transação | Só enquanto o undo guardar (`UNDO_RETENTION`, sem garantia); não diz quem |
| `FLASHBACK_TRANSACTION_QUERY` pelo `XID` | Usuário do banco e SQL de desfazer | Exige `SELECT ANY TRANSACTION` e supplemental logging ativo **antes** |
| LogMiner sobre redo/archive | Toda alteração, com usuário, sessão, SQL | Exige archivelog guardado, conhecimento de DBA e tempo |
| `V$SQL` / histórico da aplicação | O texto do SQL e o módulo, se ainda na memória | Volátil |
| Logs da aplicação/ERP | O usuário real da aplicação | Depende do sistema |

**Testado** (21c e 26ai): `VERSIONS BETWEEN SCN MINVALUE AND MAXVALUE` mostra as versões de uma linha de `CLIENTES` com operação e `XID`; numa tabela criada segundos antes, não mostra nada, e o filtro por tempo dá `ORA-01466`. Investigue em tabela real, não em cópia recém-criada.

A resposta honesta, muitas vezes, é: "sabemos **quando** e **o que** mudou; **quem**, o banco não registrou". Registre isso e corrija a causa (próxima seção).

## Árvore de decisão

```mermaid
flowchart TD
    A[Pergunta de acesso] --> B{Quem PODE ou quem FEZ?}
    B -->|pode| C[Árvore de roles + sys privs + obj privs + PUBLIC]
    C --> D[Classificar: necessário, excessivo, órfão]
    B -->|fez| E{Auditoria unificada ou trigger de log ligada antes?}
    E -->|sim| F[Consultar a trilha]
    E -->|não| G{Dentro da retenção do undo?}
    G -->|sim| H[VERSIONS BETWEEN: o que e quando; XID]
    G -->|não| I{Archivelog disponível?}
    I -->|sim| J[LogMiner com DBA]
    I -->|não| K[Logs da aplicação; registrar o limite]
    H --> K
```

## Correção mínima e segura

- **Revogar** é mudança de produção: pode parar uma integração que dependia do acesso. Antes, descubra quem usa (sessões do usuário, `V$SQL` por `PARSING_SCHEMA_NAME`, auditoria do privilégio por um período).
- Troque privilégio `ANY` por grants de objeto específicos; troque grant a `PUBLIC` por role dedicada.
- Conta sem uso: **bloquear** (`ACCOUNT LOCK`) antes de apagar; apagar remove os objetos dela com `CASCADE`.
- Usuários de pessoas que saíram: bloquear no mesmo dia.

## Validação

- Refazer as consultas: o privilégio sumiu da árvore efetiva.
- A integração/aplicação que usava o acesso continua funcionando (ou foi migrada antes).

## Como evitar a recorrência

- Menor privilégio: usuário dono dos objetos ≠ usuário da aplicação ≠ usuário de pessoas; a aplicação recebe só os grants de objeto necessários.
- **Unified Auditing** `[12c+]` com políticas para DDL, `GRANT`/`REVOKE`, logins e operações em tabelas sensíveis, ligada **antes** de precisar ([auditoria](../13-administracao/12-auditoria.md)).
- `CLIENT_IDENTIFIER` preenchido pela aplicação com o usuário real, para que auditoria e `V$SESSION` digam quem é a pessoa por trás do usuário compartilhado ([conectividade](../17-conectividade/README.md)).
- Revisão de acessos periódica com estas consultas, guardando o resultado (a foto vira histórico).

## Veja também

- [Privilégios no dicionário](../10-dicionario-de-dados/08-privilegios.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
- [Usuários e perfis](../13-administracao/03-usuarios-e-perfis.md)
- [Auditoria](../13-administracao/12-auditoria.md)
- [Flashback](../13-administracao/09-flashback.md)
- [Flashback query](../02-clausulas/13-sample-e-flashback-query.md)
- [AUTHID DEFINER e CURRENT_USER](../09-plsql-avancado/14-authid.md)
