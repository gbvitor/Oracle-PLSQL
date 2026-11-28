# Playbook 12 — Comparar teste × produção e implantar com controle

"Em homologação funciona" quer dizer que os dois ambientes são diferentes em alguma coisa: estrutura, código, dados de referência, privilégios, parâmetros ou volume. Este playbook acha a diferença e, em seguida, leva a mudança para produção de forma que um erro no meio não deixe o ambiente pela metade, e que exista um caminho de volta testado.

Script: [12-teste-producao-implantacao.sql](12-teste-producao-implantacao.sql). Contexto de processo: [engenharia de software](../20-engenharia-de-software/README.md).

## Sintoma típico

- Rotina que funciona em teste e falha em produção (ou o contrário).
- Relatório com resultado diferente nos dois ambientes para os "mesmos" dados.
- Implantação que deu erro no meio: metade dos objetos novos, metade antigos.
- Ninguém sabe exatamente o que precisa ser levado para produção.

## Perguntas iniciais

1. O que pode diferir? Use a lista: **estrutura** (colunas, tipos, constraints, índices), **código** (fonte, status), **dados de referência** (parâmetros, domínios, cadastros de configuração), **privilégios** e sinônimos, **parâmetros** de sessão/instância (NLS!), **versão** do banco, **volume** e estatísticas.
2. A homologação é cópia de produção de quando?
3. A mudança tem script versionado, ou foi feita "na mão" em teste?
4. O que acontece se o script falhar na metade? Existe retorno escrito?
5. A mudança exige parada? Trava tabela grande? Invalida objetos usados por sessões ativas?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Coluna/tipo/tamanho diferente | `ALL_TAB_COLUMNS` dos dois lados com `FULL OUTER JOIN` (passo 1) | Nenhuma diferença |
| Código diferente | Impressão digital do fonte ([playbook 02](02-objeto-dependencias-versao.md)) | Impressões iguais |
| Dados de referência diferentes | `MINUS` nos dois sentidos (passo 2) | Vazio nos dois sentidos |
| Índice ou constraint faltando | `ALL_INDEXES`/`ALL_CONSTRAINTS` comparados | Iguais |
| Privilégio/sinônimo diferente | `ALL_TAB_PRIVS`, `ALL_SYNONYMS` comparados | Iguais |
| NLS diferente (formato de data, separador decimal) | `NLS_SESSION_PARAMETERS` nas duas conexões | Iguais ([parâmetros e NLS](../13-administracao/11-parametros-e-nls.md)) |
| Volume e plano diferentes | Mesmo SQL com planos diferentes; `NUM_ROWS` muito distinto | Planos iguais ([playbook 08](08-lentidao.md)) |
| Versão/patch diferente | `V$VERSION`, `DBA_REGISTRY_SQLPATCH` | Mesma versão |

## Coleta de evidências

**Estrutura.** O passo 1 compara as colunas de uma tabela nos dois ambientes; para o schema inteiro, a mesma consulta agrupada por tabela, sobre `ALL_TAB_COLUMNS` com `OWNER` de cada lado — ou entre bancos via DB link ([database links](../17-conectividade/README.md)) ou via fotos exportadas e comparadas fora do banco ([kit](../kit/README.md)).

**Dados de referência.** `MINUS` nos dois sentidos, sempre. Um sentido só esconde metade das diferenças:

```
LADO       CHAVE            VALOR
SO EM HML  DIAS_VENCIMENTO  28
SO EM PRD  DIAS_VENCIMENTO  30
SO EM HML  SEGMENTO_PADRAO  VAREJO
```

Parâmetro diferente entre ambientes explica muito "funciona lá e não aqui", e quase ninguém olha.

## Implantação controlada

O script de implantação segue sete passos:

1. **`WHENEVER SQLERROR EXIT FAILURE ROLLBACK`** no início: o primeiro erro encerra o script. O padrão do SQL*Plus é continuar, e continuar depois de um erro é como se chega a ambiente pela metade ([WHENEVER SQLERROR](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)).
2. **Pré-condição**: o ambiente está no estado esperado? Coluna que já existe, versão de objeto diferente da esperada, ambiente errado (confira `SYS_CONTEXT('USERENV', 'DB_NAME')`/`CON_NAME`) — pare com `RAISE_APPLICATION_ERROR` antes de mudar qualquer coisa.
3. **Foto antes**: estrutura (`DBMS_METADATA.GET_DDL` dos objetos tocados) e dados que serão alterados.
4. **A mudança**, na ordem de dependência: tabelas, depois código, depois dados, depois grants.
5. **Verificação depois**: o mesmo teste da comparação, agora precisando voltar vazio; objetos inválidos no schema; contagens esperadas.
6. **Recompilação** e conferência de objetos inválidos ([dependências](../09-plsql-avancado/15-dependencias.md)).
7. **Registro**: o que foi implantado, quando, por quem, com o log (`SPOOL`) anexado.

**DDL não se desfaz com `ROLLBACK`** (cada DDL faz commit implícito — [transações](../06-dml-e-transacoes/06-transacoes.md)). O retorno é **outro script**, escrito e testado em homologação **antes** da implantação. E retorno nem sempre é simétrico: no exemplo, voltar `NOME` de 150 para 100 caracteres falha se alguém gravou um nome maior nesse meio-tempo. Por isso a pergunta "como volto?" precisa ser respondida antes, não depois.

Opções que reduzem risco quando a mudança é grande:

- **Mudança expansiva antes da contrativa**: acrescentar coluna nova e passar a usá-la; remover a antiga só numa implantação posterior.
- **Edition-Based Redefinition** para trocar código PL/SQL com sessões ativas ([dependências e EBR](../09-plsql-avancado/15-dependencias.md)).
- `DDL_LOCK_TIMEOUT` para a DDL esperar alguns segundos pela tabela ocupada em vez de falhar com `ORA-00054` ([locks e bloqueios](../13-administracao/07-locks-e-bloqueios.md)).

## Árvore de decisão

```mermaid
flowchart TD
    A[Funciona em HML, não em PRD] --> B[Comparar estrutura]
    B --> C[Comparar código: impressão digital]
    C --> D[Comparar dados de referência: MINUS 2 sentidos]
    D --> E[Comparar privilégios, sinônimos, NLS, versão]
    E --> F{Diferença achada?}
    F -->|não| G[Volume e plano: playbook 08]
    F -->|sim| H[Script de implantação versionado]
    H --> I[Retorno escrito e testado em HML]
    I --> J[Implantar: pré-condição, foto, mudança, verificação]
    J --> K{Verificação OK?}
    K -->|não| L[Executar o retorno]
    K -->|sim| M[Registrar]
```

## Validação

- Comparação estrutura/código/referência vazia depois da implantação.
- Nenhum objeto inválido.
- O caso que motivou a mudança testado em produção (com dado real, de forma segura).
- Log da implantação guardado.

## Como evitar a recorrência

- Toda mudança de banco num script versionado, aplicada primeiro em homologação **pelo mesmo script** que vai para produção. Ferramentas de migração (Liquibase, Flyway, SQLcl Projects) registram o que já foi aplicado em cada ambiente ([engenharia de software](../20-engenharia-de-software/README.md)).
- Comparação automática dos ambientes (estrutura e código) agendada, com relatório de diferenças.
- Homologação atualizada a partir de produção com frequência conhecida, com dados sensíveis mascarados.

## Veja também

- [WHENEVER SQLERROR](../12-sqlplus-sqlcl/07-whenever-sqlerror.md)
- [Executar scripts e SPOOL](../12-sqlplus-sqlcl/02-executar-scripts.md)
- [DBMS_METADATA](../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
- [Transações e DDL em outros SGBDs](../14-sgbds/10-transacoes-e-ddl.md)
- [Playbook 02 — Versão implantada](02-objeto-dependencias-versao.md)
- [Engenharia de software](../20-engenharia-de-software/README.md)
