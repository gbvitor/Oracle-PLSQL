# Playbook 02 — Objeto, dependências, triggers e versão implantada

"Está no repositório" e "está no banco" são afirmações diferentes. Quando um comportamento não bate com o código que você lê, a primeira pergunta é: **qual código está realmente rodando?** Este playbook levanta a ficha do objeto, quem depende dele, que triggers existem na tabela e em que ordem disparam, e compara o fonte implantado com uma referência.

Script: [02-objeto-dependencias-versao.sql](02-objeto-dependencias-versao.sql).

## Sintoma típico

- "Corrigi a procedure ontem e o erro continua."
- "O valor da coluna muda sozinho depois do UPDATE." (trigger que ninguém lembrava)
- "Funciona em homologação e não em produção." (versões diferentes do mesmo objeto)
- "Depois do deploy, metade das telas dá ORA-04068 / ORA-06508." (invalidação em cascata, estado de package)
- Objeto `INVALID` no meio da madrugada, sem ninguém ter mexido nele.

## Perguntas iniciais

1. O objeto está `VALID`? Quando foi o último DDL (`LAST_DDL_TIME`)?
2. Estou olhando o **mesmo schema** que a aplicação usa? (Sinônimo apontando para outro dono é causa clássica.)
3. Quais triggers existem na tabela, quais estão habilitados, e a ordem entre eles está declarada?
4. O fonte no banco é idêntico ao do repositório? Se não, desde quando?
5. Quem depende deste objeto (o que vai invalidar se eu mexer nele)?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| A correção não foi aplicada (ou foi em outro schema/ambiente) | Impressão digital do fonte difere da referência; `LAST_DDL_TIME` anterior à correção | Impressão igual à do repositório |
| A aplicação usa outro objeto com o mesmo nome | `ALL_SYNONYMS` e `ALL_OBJECTS` por nome em todos os donos | Um só objeto com o nome, no schema esperado |
| Um trigger altera o valor | `USER_TRIGGERS` da tabela, com status e evento | Nenhum trigger habilitado para o evento |
| Dois triggers do mesmo tipo dependem de ordem | Dois `BEFORE EACH ROW` sem linha em `USER_TRIGGER_ORDERING` | Ordem declarada com `FOLLOWS`/`PRECEDES`, ou triggers independentes |
| Objeto inválido por mudança em dependência | `USER_OBJECTS.STATUS` + árvore de `USER_DEPENDENCIES` | Tudo `VALID` |
| Recompilação falha | `USER_ERRORS` com linha e motivo | `USER_ERRORS` vazio após `ALTER ... COMPILE` |
| Estado de package descartado após recompilação | ORA-04068 nas sessões que já usavam a package | Package sem variáveis globais, ou sessões novas ([packages](../09-plsql-avancado/03-packages.md)) |

## Coleta de evidências

### 1. Ficha do objeto

`USER_OBJECTS` / `ALL_OBJECTS` dão `STATUS`, `CREATED` e `LAST_DDL_TIME`. Cuidado com a leitura de `LAST_DDL_TIME`: ele muda com `CREATE OR REPLACE`, mas também com `ALTER ... COMPILE`, `GRANT` e `REVOKE`. Data recente não prova que o código mudou; data antiga prova que **não** mudou desde então. A coluna `TIMESTAMP` (texto) muda só quando a especificação muda, e é a que o Oracle usa para decidir dependências.

### 2. Quem depende do objeto

A árvore a partir de `USER_DEPENDENCIES` mostra o que pode quebrar. No script, o trigger com `FOLLOWS` aparece duas vezes: debaixo da tabela e debaixo do trigger que ele segue. **Testado** (21c e 26ai): `FOLLOWS` cria dependência entre triggers (aparece em `USER_DEPENDENCIES`), então mexer no primeiro afeta o segundo.

Para dependências entre schemas, use `ALL_DEPENDENCIES` (ou `DBA_DEPENDENCIES`) filtrando `REFERENCED_OWNER`. SQL dinâmico não gera dependência: o que monta o nome da tabela em tempo de execução é invisível aqui ([playbook 01](01-estrutura-desconhecida.md), parte 3).

### 3. Triggers e ordem de disparo

```
TRIGGER_NAME           TRIGGER_TYPE     TRIGGERING_EVENT  STATUS
TMP_PB02_TRG_BLOQUEIO  BEFORE STATEMENT DELETE            DISABLED
TMP_PB02_TRG_DATA      BEFORE EACH ROW  UPDATE            ENABLED
TMP_PB02_TRG_TETO      BEFORE EACH ROW  UPDATE            ENABLED
```

- Trigger `DISABLED` existe, aparece em `DBMS_METADATA.GET_DDL` e não dispara. Um script de carga que desabilita e "esquece" de habilitar é causa frequente de regra que parou de valer.
- Dois triggers com o mesmo momento e nível, sem `FOLLOWS`/`PRECEDES`, têm ordem **não garantida** (**Documentado**: [PL/SQL Language Reference — Order in Which Triggers Fire](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/plsql-triggers.html)). Se um depende do resultado do outro, declare a ordem ou junte os dois.
- Triggers de outras tabelas também agem sobre esta (um trigger em `itens` que atualiza `pedidos`). Procure em `ALL_SOURCE` o nome da tabela dentro de corpos de trigger.

### 4. Qual versão está implantada

O script calcula uma impressão digital do fonte:

```sql
SELECT name, COUNT(*) AS linhas, SUM(ORA_HASH(line || '|' || text)) AS impressao
  FROM user_source WHERE name = :nome GROUP BY name;
```

Rodada em dois bancos (teste e produção) ou comparada com o valor calculado na instalação, diz em um número se o código é o mesmo. **Testado**: o mesmo fonte deu o mesmo número em 21c e 26ai. Limitações: espaço em branco e caixa contam como diferença; o conjunto de caracteres dos bancos precisa ser o mesmo para texto acentuado; não é hash criptográfico (serve para detectar diferença, não para auditoria formal).

Com uma foto anterior do fonte (tabela, arquivo exportado, outro ambiente via DB link), a comparação linha a linha mostra o que mudou:

```
LINHA SITUACAO TEXTO_ANTES                          TEXTO_AGORA
    4 ALTERADA SET preco_unitario = ROUND(...       SET preco_unitario = TRUNC(...
```

Para comparar com o arquivo do repositório, extraia o fonte implantado com `DBMS_METADATA.GET_DDL` ou com o comando `DDL` do SQLcl e use `diff`/Git ([comentários e DBMS_METADATA](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)). Pacotes inteiros de comparação entre ambientes estão no [playbook 12](12-teste-producao-implantacao.md).

### 5. Invalidação e recompilação

`ALTER TABLE ... MODIFY` numa coluna usada invalidou view, procedure e dois triggers. **Testado** (21c e 26ai): o trigger `TRG_BLOQUEIO`, que nem usa a coluna, também ficou `INVALID`, e o `TRG_DATA`, que usa outra coluna da mesma tabela, ficou `VALID`. A regra fina de invalidação é interna do Oracle; não deduza, **consulte** `USER_OBJECTS` depois de cada DDL.

Objeto inválido se recompila sozinho no próximo uso, e isso tem custo: a primeira chamada depois do deploy paga a compilação e pode esbarrar em trava de biblioteca (`library cache pin`) se outra sessão estiver executando o objeto. Recompile logo após o deploy com `DBMS_UTILITY.COMPILE_SCHEMA(schema, compile_all => FALSE)` ou `UTL_RECOMP` (este exige DBA) e confira que nada ficou inválido ([dependências e recompilação](../09-plsql-avancado/15-dependencias.md)).

Quando a recompilação falha, `USER_ERRORS` dá linha, posição e mensagem. No SQL*Plus, `SHOW ERRORS PROCEDURE nome` faz o mesmo.

## Árvore de decisão

```mermaid
flowchart TD
    A[Comportamento não bate com o código] --> B{Objeto VALID?}
    B -->|não| C[USER_ERRORS / recompilar / ver dependência que mudou]
    B -->|sim| D{Mesmo schema que a aplicação usa?}
    D -->|não sei| E[ALL_SYNONYMS e ALL_OBJECTS pelo nome]
    D -->|sim| F{Fonte igual à referência?}
    F -->|não| G[Diff linha a linha; descobrir quem aplicou e quando]
    F -->|sim| H{Triggers na tabela?}
    H -->|sim| I[Status, evento, ordem; triggers de outras tabelas]
    H -->|não| J[O problema está no dado ou no chamador: playbooks 03 e 07]
    E --> F
```

## Correção mínima e segura

- **Código divergente:** não "corrija produção" com outro ajuste manual. Decida qual versão é a certa, coloque-a no repositório e implante pelo processo normal ([playbook 12](12-teste-producao-implantacao.md)). Antes, guarde o fonte atual (`DBMS_METADATA.GET_DDL` num arquivo): é o seu plano de retorno.
- **Trigger desabilitado por engano:** `ALTER TRIGGER ... ENABLE`, mas antes verifique o que entrou na tabela enquanto ele estava desligado; a regra não valeu para essas linhas.
- **Ordem de triggers:** declare `FOLLOWS` ou junte os dois num só (ou num compound trigger). Recriar trigger exige janela: durante o `CREATE OR REPLACE`, gravações na tabela esperam.
- **Objetos inválidos:** recompile e confira; se não recompila, o erro em `USER_ERRORS` é o diagnóstico.

## Validação

- Impressão digital igual à da referência em todos os ambientes que deveriam ter a mesma versão.
- Nenhum objeto inválido no schema após a mudança.
- O comportamento original reproduzido de novo (em teste) agora dá o resultado certo.

## Como evitar a recorrência

- Todo objeto de banco versionado em Git e implantado só por script ([engenharia de software](../20-engenharia-de-software/README.md)).
- Gravar, no fim de cada implantação, a impressão digital de cada objeto alterado; um job noturno compara e avisa quando produção diverge.
- Trigger de DDL (`AFTER DDL ON SCHEMA`) gravando quem alterou o quê, quando a política permitir ([triggers de sistema](../09-plsql-avancado/06-triggers-instead-of-e-sistema.md)).

## Veja também

- [Triggers DML: ordem de disparo](../09-plsql-avancado/04-triggers.md)
- [Dependências, invalidação e recompilação](../09-plsql-avancado/15-dependencias.md)
- [Dicionário: objetos e código](../10-dicionario-de-dados/05-objetos-e-codigo.md)
- [Dicionário: triggers](../10-dicionario-de-dados/07-triggers.md)
- [Dicionário: dependências](../10-dicionario-de-dados/06-dependencias.md)
- [Playbook 07 — Erro em procedure, trigger ou job](07-erro-procedure-trigger-job.md)
- [Playbook 12 — Teste × produção e implantação controlada](12-teste-producao-implantacao.md)
