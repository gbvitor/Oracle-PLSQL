# Produtividade: o ambiente de quem investiga banco todo dia

## O que é

Produtividade com banco não é digitar mais rápido. É **chegar à evidência certa com menos passos e menos risco**: saber em que banco você está, ter à mão as consultas de investigação, gerar saída que se anexa a um chamado, e não refazer amanhã o que foi descoberto hoje.

## 1. Saber sempre onde está

- Prompt do SQL*Plus/SQLcl com usuário e banco ([login.sql](../12-sqlplus-sqlcl/09-login-sql.md)): `SET SQLPROMPT "_USER'@'_CONNECT_IDENTIFIER> "`.
- Na IDE: conexão de produção colorida e read-only ([DataGrip](02-datagrip.md#configurar-a-conexão)).
- Na primeira linha de um script de correção, confira o alvo e pare se estiver errado:

```sql
WHENEVER SQLERROR EXIT FAILURE ROLLBACK
BEGIN
    IF SYS_CONTEXT('USERENV', 'CON_NAME') <> 'FREEPDB1' THEN
        RAISE_APPLICATION_ERROR(-20000, 'Banco errado: ' || SYS_CONTEXT('USERENV', 'CON_NAME'));
    END IF;
END;
/
```

## 2. Consultas de investigação à mão

Não reescreva de memória a consulta de "quem está bloqueando" no meio de um incidente. Tenha:

| Onde guardar | Como chamar |
|---|---|
| Scripts do [kit de diagnóstico](../kit/README.md) numa pasta do `SQLPATH`/`ORACLE_PATH` | `@02-objetos-invalidos` de qualquer diretório ([executar scripts](../12-sqlplus-sqlcl/02-executar-scripts.md)) |
| Alias do SQLcl | `bloqueios` vira um comando ([SQLcl avançado](03-sqlcl-avancado.md#alias-e-history)) |
| Live templates da IDE | `qobj` + Tab ([DataGrip](02-datagrip.md#live-templates-para-oracle)) |

## 3. Evidência que se anexa

Investigação boa termina com algo que outra pessoa consegue conferir: o SQL, a saída, a data, o banco. `SPOOL` com nome contendo data ([spool](../12-sqlplus-sqlcl/06-spool.md)) e `SET SQLFORMAT csv` resolvem. Print de tela da IDE não resolve: não dá para refazer, buscar nem comparar.

Modelo mínimo de cabeçalho de uma coleta:

```sql
SPOOL evidencia_chamado_1234.txt
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS banco, USER AS usuario,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS quando
  FROM dual;
-- ... consultas da investigação ...
SPOOL OFF
```

## 4. Não redescobrir

- O que foi descoberto sobre a semântica de um sistema ("o status 'F' é faturado", "essa coluna foi reaproveitada") vale mais que a consulta. Registre num lugar pesquisável, com data e fonte (o código que grava, a pessoa que confirmou).
- **Este repositório como consulta:** comece pelo [índice por problema](../indices/por-problema.md) ou pelos [playbooks](../playbooks/README.md); para achar um trecho por palavra, a busca local [22-ia-aplicada/rag](../22-ia-aplicada/rag/README.md) devolve a seção exata:

```bash
python3 22-ia-aplicada/rag/buscar.py "ORA-04091 trigger"
```

## 5. Formatação sem briga

Combine o formatador uma vez (IDE ou `FORMAT` do SQLcl), aplique em código **novo** e no trecho alterado. Reformatar legado inteiro só num commit dedicado ([Git no dia a dia](05-git-no-dia-a-dia.md)).

## Armadilhas

- Atalho que executa "tudo" na IDE com o cursor no lugar errado. Selecione o trecho antes.
- `login.sql` com `ALTER SESSION` que muda comportamento (NLS, `CURSOR_SHARING`): o script funciona na sua máquina e não na do colega ([parâmetros e NLS](../13-administracao/11-parametros-e-nls.md)).
- Histórico do cliente guardando comandos com senha ou dado sensível: `-nohistory` no SQLcl, e não digite senha em linha de comando.

## Veja também

- [login.sql e glogin.sql](../12-sqlplus-sqlcl/09-login-sql.md)
- [Kit de diagnóstico](../kit/README.md)
- [Índice por problema](../indices/por-problema.md)
- [Trilhas de aprendizado](../indices/trilhas.md)
- [IA aplicada](../22-ia-aplicada/README.md)
