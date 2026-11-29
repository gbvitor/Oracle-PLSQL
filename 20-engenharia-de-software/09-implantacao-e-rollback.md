# Implantação controlada e rollback

A implantação é o momento em que o código testado encontra o banco de produção: dados reais, sessões ativas, travas, horário. A maioria dos incidentes de implantação não vem de código errado, e sim de **condições do ambiente** que o teste não tinha: uma package em uso, uma tabela grande travada, um objeto que alguém alterou direto em produção, um grant que só existia em homologação.

Controle, aqui, é: saber o que vai mudar, provar que o ambiente está pronto, ter o caminho de volta **antes** de começar, e verificar depois.

## O roteiro

```mermaid
flowchart TD
    A[Pacote aprovado no CI<br/>e testado em homologação] --> B[Plano de rollback<br/>escrito e testado]
    B --> C[Janela e comunicação]
    C --> D[Verificações prévias]
    D -->|algo errado| X[Adiar]
    D --> E[Foto do código<br/>cópia dos dados afetados]
    E --> F[Mudanças<br/>WHENEVER SQLERROR EXIT]
    F -->|erro| R[Rollback]
    F --> G[Verificações posteriores]
    G -->|falhou| R
    G --> H[Registro da versão<br/>e encerramento]
```

## Antes: checklist

| Verificação | Por quê | Como |
|---|---|---|
| **Banco e usuário certos** | O erro mais caro é o mais simples: rodar o script de produção em homologação, ou o contrário | `SYS_CONTEXT('USERENV', 'CON_NAME')`, `SESSION_USER` impressos no início; pausa ou comparação automática |
| **Inválidos existentes** | Separar o que já estava quebrado do que a implantação quebrar | `USER_OBJECTS WHERE status = 'INVALID'` antes e depois |
| **Dependentes** | O que vai ficar inválido e ser recompilado (ou falhar) | `USER_DEPENDENCIES`/`ALL_DEPENDENCIES`, mais busca textual para SQL dinâmico ([dependências](../09-plsql-avancado/15-dependencias.md)) |
| **Sessões executando o objeto** | `CREATE OR REPLACE` de package em uso espera (library cache pin) e quem chega depois espera atrás dele: um "travamento geral" de minutos. Sessões com estado da package recebem ORA-04068 depois | `V$ACCESS` (objeto em uso por sessão); `V$SESSION` por módulo |
| **Travas na tabela** | `ALTER TABLE` precisa de trava exclusiva: com transação aberta na tabela, falha com ORA-00054, ou espera até `DDL_LOCK_TIMEOUT` | `V$LOCKED_OBJECT`; `ALTER SESSION SET DDL_LOCK_TIMEOUT = n` `[11g+]` |
| **Privilégios** | Grant que existe em homologação e não em produção; privilégio por role que não vale em `AUTHID DEFINER` | Comparar `USER_TAB_PRIVS`/`USER_SYS_PRIVS` entre ambientes ([comparação](10-comparacao-de-ambientes-e-checklist.md)) |
| **Divergência produção × repositório** | Alguém corrigiu direto em produção; o pacote vai apagar a correção | Inventário com hash do código ([comparação](10-comparacao-de-ambientes-e-checklist.md), [oradiag](../kit/oradiag/README.md)) |
| **Espaço e undo** | `UPDATE` de milhões de linhas precisa de undo; índice novo, de espaço temporário | Estimar; dividir em lotes ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)) |

Erros típicos quando um desses itens é esquecido:

| Erro | Situação |
|---|---|
| ORA-04021 | Tempo esgotado esperando trava de biblioteca: a package estava em uso |
| ORA-04068 | Estado da package descartado: sessões ativas tinham estado da versão anterior |
| ORA-04061 / ORA-04065 | Estado inválido ou unidade não executada: o objeto ficou inválido ou foi alterado no meio |
| ORA-00054 | Recurso ocupado: DDL em tabela com transação aberta, sem `DDL_LOCK_TIMEOUT` |
| ORA-01031 | Privilégio insuficiente: grant que só existia no outro ambiente |

## Durante: o script de implantação

[modelos/implantar.sql](modelos/implantar.sql) é um esqueleto:

- `SPOOL` de tudo para um log com o nome da implantação.
- Banco, usuário e horário impressos no início, com pausa para conferir.
- `WHENEVER SQLERROR EXIT FAILURE ROLLBACK` antes das mudanças: o primeiro erro para tudo, em vez de seguir executando por cima de um estado inconsistente.
- `DDL_LOCK_TIMEOUT` para DDL em tabela esperar alguns segundos por trava.
- Verificações posteriores e registro da versão instalada.

Lembre que **DDL faz `COMMIT` implícito**: `WHENEVER SQLERROR ... ROLLBACK` desfaz só o DML pendente desde a última DDL. Uma implantação que mistura `ALTER TABLE` e `UPDATE` não é atômica; por isso o rollback precisa ser planejado, não confiado à transação.

## O caminho de volta

### Código

O código anterior é recuperável se for guardado **antes**:

- Do repositório: a versão anterior está no Git (tag da implantação anterior). É a fonte preferida, se o repositório é de fato a fonte da verdade ([versionamento](07-versionamento.md)).
- Do próprio banco: [09-implantacao-e-rollback.sql](09-implantacao-e-rollback.sql) guarda `DBMS_METADATA.GET_DDL` de cada objeto do pacote numa tabela (`tmp_bkp_fonte` no exemplo), implanta uma versão nova e **restaura a anterior com `EXECUTE IMMEDIATE` do CLOB guardado**. **Testado** em 21c XE e 26ai Free: a função volta a `ROUND` (v1), o resultado volta de 9,85 para 9,86. Isso cobre exatamente o caso "produção tinha uma correção que não estava no Git".

### Dados

| Recurso | Cobre | Limite |
|---|---|---|
| Cópia das linhas afetadas antes (`CREATE TABLE bkp_... AS SELECT`) | Qualquer correção em massa; restaura com `MERGE` (no script, 29 itens) | Espaço; lembrar de apagar a cópia depois de um prazo |
| [Flashback query / table](../13-administracao/09-flashback.md) | Erro percebido logo depois | Depende do undo disponível (`UNDO_RETENTION`, não garantido); `FLASHBACK TABLE` exige `ROW MOVEMENT` e privilégio |
| Restore point garantido + `FLASHBACK DATABASE` | Implantação grande, volta o banco inteiro | DBA; **Enterprise Edition**; exige Flashback Database configurado (sem ele, o retorno é backup/RMAN ou cópia prévia das linhas); derruba o banco para voltar e **desfaz tudo**, inclusive o que os usuários fizeram no meio |
| Backup (RMAN, Data Pump) | Desastre | Lento; última opção |

**Recomendação**: para correção de dados, sempre a cópia das linhas afetadas, mesmo com flashback disponível. Ela é barata, explícita, e funciona dias depois. O [playbook de implantação](../playbooks/12-teste-producao-implantacao.md) traz o roteiro de investigação e registro.

### Rollback que não é possível

Algumas mudanças não voltam sozinhas: `DROP COLUMN`, `TRUNCATE`, mudança de tipo com perda, migração de dados que sobrescreve. Para essas, o padrão é **expandir e contrair**: implantar primeiro a estrutura nova ao lado da antiga (coluna nova, preenchida em paralelo), migrar os leitores, e só numa implantação **posterior** remover a antiga. Cada passo tem volta.

## Edition-Based Redefinition (EBR)

EBR `[11gR2+]` permite instalar a versão nova do código **ao lado** da antiga, em outra *edition*; sessões novas usam a nova e sessões antigas continuam na velha, sem ORA-04068 nem parada. Para tabelas, *editioning views* e *crossedition triggers* mantêm as duas versões da estrutura coerentes durante a transição.

| Vale quando | Não vale quando |
|---|---|
| Sistema 24×7 sem janela de manutenção | Há janela de manutenção aceitável |
| Muitas implantações de PL/SQL com usuários conectados | O schema não foi preparado (usuário editionable, editioning views) e prepará-lo é um projeto em si |
| Equipe disposta a manter a disciplina | Produto de terceiros no mesmo schema que não suporta EBR |

**Depende do contexto**: EBR é poderosa e pouco usada, porque preparar um schema existente dá trabalho. Para a maioria dos sistemas, janela curta + packages pequenas e sem estado + `DDL_LOCK_TIMEOUT` resolvem. Não foi testada neste repositório.

## Janela e comunicação

- Avise quem usa (tela, integração, jobs), com início e fim previstos.
- Pare os jobs que usam os objetos alterados (`DBMS_SCHEDULER.DISABLE`) e reative no fim ([scheduler](../13-administracao/08-dbms-scheduler.md)).
- Tenha um responsável que **decide** o rollback, com critério combinado antes ("se a verificação X falhar, volta").
- Registre o que foi feito, o log e o resultado ([modelo de registro](../playbooks/modelo-registro.md)).

## Armadilhas

- Rodar o pacote **duas vezes** sem querer: por isso scripts idempotentes ([versionamento](07-versionamento.md)).
- Rollback escrito na hora do problema, sob pressão: escreva e teste em homologação antes.
- Implantar só o body e esquecer a spec (ou o contrário): compare o pacote com o inventário depois.
- Recompilar com o banco cheio "só porque é rápido": é rápido quando ninguém está usando.
- Esquecer o `COMMIT` dos dados de configuração; ou dar `COMMIT` em tudo e perder o ponto de volta.

## Documentação oficial

- [Database Development Guide — Using Edition-Based Redefinition](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/editions.html)
- [Database Development Guide — Using Oracle Flashback Technology](https://docs.oracle.com/en/database/oracle/oracle-database/19/adfns/flashback.html)
- [Database Reference — DDL_LOCK_TIMEOUT](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/DDL_LOCK_TIMEOUT.html)
- [SQL*Plus — WHENEVER SQLERROR](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/WHENEVER-SQLERROR.html)
- [PL/SQL Packages and Types Reference — DBMS_METADATA](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_METADATA.html)

## Veja também

- [Playbook: teste × produção e implantação](../playbooks/12-teste-producao-implantacao.md)
- [Comparação entre ambientes](10-comparacao-de-ambientes-e-checklist.md)
- [CI/CD](08-ci-cd.md)
- [Dependências e recompilação](../09-plsql-avancado/15-dependencias.md)
- [Locks e bloqueios](../13-administracao/07-locks-e-bloqueios.md)
- [Flashback](../13-administracao/09-flashback.md)
