# oradiag — snapshot, comparação e documentação de schemas

Ferramenta de linha de comando em Python que lê o **dicionário de dados** de um schema Oracle e responde perguntas do dia a dia:

| Subcomando | Pergunta | Conecta no banco? |
|---|---|---|
| `snapshot` | Como este schema está **agora**? (grava um JSON determinístico) | Sim, só leitura |
| `diff` | O que é diferente entre dois snapshots? (teste × produção, antes × depois da implantação) | Não |
| `doc` | Como documentar este schema para quem chega? (Markdown por tabela + diagrama Mermaid) | Não |
| `ddl` | Qual DDL o Oracle retorna para um objeto específico? | Sim, só leitura |
| `checar` | Quais estados de atenção constam no snapshot? | Não |

Os comandos snapshot e ddl consultam o banco, sem executar DDL. Depois dele, `diff` e `doc` trabalham sobre arquivos, o que permite capturar em produção (com um usuário de leitura) e analisar em outro lugar, versionar os snapshots no Git e comparar capturas de meses diferentes.

## Instalação

Requer Python 3.10+ e o driver [python-oracledb](https://python-oracledb.readthedocs.io/) em modo *thin* (sem Oracle Client instalado).

```bash
cd kit/oradiag
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
```

Para rodar os testes: `pip install -r requirements-dev.txt`.

## Uso

A conexão vem de variáveis de ambiente (ou `--usuario` / `--dsn`). Sem `ORA_PASSWORD`, a senha é pedida no terminal. **Não grave a senha em arquivo** nem a passe na linha de comando (fica no histórico do shell).

```bash
export ORA_USER=estudo
export ORA_DSN=localhost:1521/FREEPDB1
python -m oradiag snapshot -o estudo.json
```

```bash
python -m oradiag snapshot --schema VENDAS --com-fonte -o vendas-hml.json
```

```bash
python -m oradiag diff vendas-hml.json vendas-prod.json -o diferencas.md
```

```bash
python -m oradiag doc vendas-prod.json -o docs/vendas
```

- `--schema` seleciona o schema no container conectado. `--dicionario auto` (padrão) sonda acesso às visões necessárias; se todas as DBA_ estiverem acessíveis, usa DBA. Caso falte acesso, usa ALL e registra as views inacessíveis. `--dicionario dba` exige acesso a todas; `--dicionario all` força a coleta limitada, sem sondagem DBA inicial. A ferramenta não concede privilégios nem altera objetos.
- Em DBA, verifica a existência do schema; em ALL, uma ausência pode significar falta de visibilidade, e não inexistência. O JSON registra a cobertura e se os grants recebidos foram coletados. A Oracle distingue a abrangência de ALL_ e DBA_ ([referência 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/about-static-data-dictionary-views.html)). Não conceda privilégios amplos só para obter um relatório verde.
- `--com-fonte` inclui o fonte PL/SQL no JSON. Sem ele, o código entra só como hash SHA-256 e número de linhas: o `diff` aponta **que** mudou, mas não **o quê**. Views sempre vão com o texto.
- `--falhar-se-diferente` (no `diff`): código 0 para igualdade dos metadados coletados com cobertura DBA comprovada, 1 para diferenças, 2 para cobertura insuficiente, formato incompatível ou legado. Não certifica igualdade integral do schema.

## Checagem local (0.7.0)

```bash
python -m oradiag checar estudo.json -o checagem.md
python -m oradiag checar estudo.json --json --falhar-se-erros
```

Regras iniciais: OBJ-001 (objeto INVALID) e IDX-001 (índice UNUSABLE) são erros; CON-001/002 (constraint desabilitada/não validada) e TRG-001 (trigger desabilitado) são avisos, pois podem ser intencionais; TAB-001 (PK não encontrada na captura) é informativo. N/A de índice particionado não é tratado como UNUSABLE; partições não são auditadas por esta regra. Não são inferidos problemas por nome de objeto ou ausência de dados coletados.

Sem flag, o comando gera relatório e retorna 0 mesmo quando encontra problemas (2 para entrada inválida). Com `--falhar-se-erros`, retorna 2 para evidência insuficiente, 1 para erros constatados com cobertura suficiente e 0 caso contrário. Avisos e informações não bloqueiam por padrão. A ferramenta usa o JSON local, não conecta ao banco, não executa SQL e não corrige nada. O formato permanece 4, com a cobertura da versão 0.6.0 necessária ao gate. Isso não é uma certificação de saúde do banco; não examina dados, performance, partições ou licenças. Testes da versão 0.7.0 aguardam CI.

## Formato do snapshot e normalização

A partir do oradiag 0.2.0 (formato 2), defaults e expressões preservam os espaços internos; fontes e views preservam espaços e quebras de linha, inclusive em literais. Isso evita ocultar diferenças semânticas. Diferenças meramente de formatação podem aparecer: prefira revisá-las a ocultar uma alteração real. Continua a remoção intencional do prefixo de schema na primeira linha do fonte.

Snapshots de formatos diferentes não são comparáveis. Capturas antigas (formato 1) podem ser lidas para análise histórica, com aviso, mas não são aceitas como gate de homologação com `--falhar-se-diferente`. Recapture ambos os ambientes antes de homologar. Capturas formato 2 anteriores ao oradiag 0.3.0 não registram a nova cobertura; podem ser lidas, mas não servem como gate. Recapture ambos. Igualdade do snapshot não comprova igualdade integral do schema.

## Fidelidade estrutural (formato 3)

O oradiag 0.4.0 acrescenta semântica BYTE/CHAR, capacidade em bytes, colunas invisíveis de usuário, DEFAULT ON NULL, atributos de identity, condições CHECK via LONG, chave e colunas pai de FK, DEFERRED/RELY e atributos de disparo de triggers. O nome da sequence interna de identity e nomes de constraints pai gerados não são usados como identidade semântica. Opções de identity são registradas como retornadas pelo dicionário (podem exigir revisão manual após alterações de sequence). Referências ou atributos não resolvidos bloqueiam o gate. Formatos 1 e 2 continuam disponíveis para leitura histórica entre capturas do mesmo formato, mas a versão 0.5.0 passou a exigir formato 4. Novas consultas e testes aguardam execução no CI; DDL integral, consistência de captura e dependências permanecem pendentes.

Referência Oracle 19c: [ALL_TAB_COLS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TAB_COLS.html), [ALL_TAB_IDENTITY_COLS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TAB_IDENTITY_COLS.html), [ALL_CONSTRAINTS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_CONSTRAINTS.html), [ALL_TRIGGERS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TRIGGERS.html).

## Dependências, ordenação e DDL (formato 4)

O oradiag 0.5.0 registra dependências estáticas das visões ALL_DEPENDENCIES/DBA_DEPENDENCIES e as relações FOLLOWS/PRECEDES das visões ALL_TRIGGER_ORDERING/DBA_TRIGGER_ORDERING. SQL dinâmico pode não aparecer; a ordenação declarada não representa uma ordem global garantida de disparo. Triggers simples usam TRIGGER_TYPE para o momento de disparo; compostos usam indicadores de seções. Os indicadores brutos permanecem registrados. O CI anterior confirmou que BEFORE_ROW não estava marcado no trigger simples criado pelo teste; não basta usar os indicadores de seções para todos os tipos.

```bash
python -m oradiag ddl --tipo TABLE --nome CLIENTES -o clientes.sql
python -m oradiag ddl --tipo PACKAGE_BODY --schema VENDAS --nome PKG_VENDAS -o pacote.sql
```

O comando ddl chama GET_DDL com parâmetros de ligação, lê o CLOB retornado sem normalização e não executa o texto. Informe nomes exatamente como aparecem no dicionário (incluindo maiúsculas/minúsculas); o schema omitido é o usuário da sessão. O arquivo de saída deve ser novo. O DDL representa o objeto consultado conforme as transformações padrão do Oracle; não constitui um pacote de implantação com dependências, grants, rollback ou ordem de execução. Acesso a objetos de terceiros depende das permissões específicas do DBMS_METADATA; não conceda privilégios amplos apenas para contornar erro de acesso. Não publique DDL de ambientes empresariais em repositório público.

Fontes oficiais: [ALL_TRIGGER_ORDERING](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TRIGGER_ORDERING.html), [ALL_DEPENDENCIES](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_DEPENDENCIES.html), [DBMS_METADATA](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_METADATA.html).

O gate exige formato 4 e cobertura correspondente. Formatos anteriores são apenas históricos; recapture ambos os lados. A versão 0.5.0 foi validada no CI #25 em 21c XE (41 unitários e 4 integrações). A extração é pontual, não compara DDL automaticamente.

## Estabilidade temporal (0.6.0)

A captura registra a impressão digital do inventário de objetos antes e depois das consultas, usando IDs, nomes, tipos, status, edição e LAST_DDL_TIME. Registra horários UTC e contagens; se os marcos divergirem, o relatório alerta e o gate retorna 2. Capturas anteriores sem esta evidência não servem mais como gate, embora o formato estrutural 4 permaneça comparável.

Isso é uma sondagem, não uma garantia de consistência transacional: alterações e reversões entre os marcos, DDL dentro da mesma resolução de segundos de LAST_DDL_TIME, mudanças de privilégios/objetos externos e outras alterações invisíveis ao inventário podem escapar. Faça capturas em janela controlada sem DDL concorrente. A ferramenta não inicia nem encerra transações do chamador. A captura de metadados continua somente SELECT. Teste com DDL de outra sessão aprovado no CI #26 em 21c XE.

Referência oficial: [ALL_OBJECTS 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_OBJECTS.html) e [consistência de leitura](https://docs.oracle.com/en/database/oracle/oracle-database/19/cncpt/data-concurrency-and-consistency.html).

## Exemplo real

Executado em 2026-11-28 no Oracle 21c XE: dois usuários com o schema de exemplo do repositório ([00-ambiente](../../00-ambiente/README.md)) e o mesmo package; no segundo (`LAB_KIT2`), três mudanças de estrutura e uma de código. Trecho do relatório gerado (completo em [exemplos/diff-lab_kit-x-lab_kit2.md](exemplos/diff-lab_kit-x-lab_kit2.md)):

```markdown
| Categoria | Só em A | Só em B | Diferentes | Iguais |
|---|---|---|---|---|
| Tabelas | 0 | 0 | 3 | 4 |
| Código PL/SQL | 0 | 0 | 1 | 1 |
| Status de objetos | 1 | 0 | 0 | 26 |

### `CLIENTES`
| Coluna `TELEFONE` | — | existe |

### `PEDIDOS`
| Índice `IX_PEDIDOS_DATA` | existe | — |

### `PRODUTOS`
| `NOME`.tipo | VARCHAR2(100) | VARCHAR2(150) |

### `PACKAGE BODY PKG_VENDAS`
-        SELECT SUM(quantidade * preco_unitario) INTO v FROM itens_pedido WHERE id_pedido = p_id_pedido;
+        -- considera o desconto do item
+        SELECT SUM(ROUND(quantidade * preco_unitario * (1 - pct_desconto / 100), 2))
+          INTO v FROM itens_pedido WHERE id_pedido = p_id_pedido;
```

Na mesma bateria (**testado**):

- Duas capturas seguidas do mesmo schema → `Nenhuma diferença` (o JSON é determinístico; data da captura e estatísticas ficam fora da comparação).
- O schema de exemplo instalado no 21c XE e no 26ai Free → `Nenhuma diferença`: nomes gerados pelo sistema (`SYS_C...`) não geram falso positivo, porque constraints e índices de nome gerado são identificados pela assinatura (tipo + colunas + condição), não pelo nome.

A documentação gerada para o schema de exemplo está em [exemplos/doc-schema-exemplo](exemplos/doc-schema-exemplo/README.md).

## O que o snapshot lê

Em modo DBA, as consultas abaixo usam as visões DBA_ equivalentes; em ALL, as originais. Em ambos, grants recebidos são consultados nas DBA_ quando acessíveis.

| Parte do JSON | Visões | Observação |
|---|---|---|
| `tabelas` (colunas, constraints, índices, comentários) | `ALL_TABLES`, `ALL_TAB_COLS`, `ALL_TAB_COMMENTS`, `ALL_COL_COMMENTS`, `ALL_CONSTRAINTS`, `ALL_CONS_COLUMNS`, `ALL_INDEXES`, `ALL_IND_COLUMNS`, `ALL_IND_EXPRESSIONS` | `NOT NULL` gerado vira atributo da coluna, não constraint |
| `views` | `ALL_VIEWS` (texto completo, coluna LONG) | |
| `codigo` | `ALL_SOURCE` | Primeira linha sem o prefixo de schema (`PACKAGE vendas.pkg` = `PACKAGE pkg`) |
| `triggers` | `ALL_TRIGGERS` | O corpo está em `codigo` (`TRIGGER nome`) |
| `sequencias` | `ALL_SEQUENCES` | Sem `LAST_NUMBER` (muda o tempo todo); sem as sequences de identity (`ISEQ$$_`) |
| `sinonimos` | `ALL_SYNONYMS` | |
| `objetos` | `ALL_OBJECTS` | Status `VALID`/`INVALID` de cada objeto |
| `grants_concedidos` | `ALL_TAB_PRIVS` | |
| `grants_recebidos` | `DBA_TAB_PRIVS`, `DBA_SYS_PRIVS`, `DBA_ROLE_PRIVS` | Sem acesso às DBA_, fica vazio e o JSON registra um aviso |
| `estatisticas` | `ALL_TABLES.NUM_ROWS`, `LAST_ANALYZED` | Só para o `doc`; o `diff` ignora |

**Privilégios:** conexão e leitura das views necessárias, com menor privilégio possível. O [perfil opcional de diagnóstico](../../00-ambiente/perfis-de-acesso.md) demonstra os grants explícitos das views DBA exigidas, sem SELECT ANY DICTIONARY. A abrangência é de todo o PDB; não é isolamento por schema. O acesso a GET_DDL de outros usuários segue regras próprias. A coleta ALL não prova completude nem mesmo quando o próprio schema é capturado, pois existem metadados externos e grants não necessariamente acessíveis. O modo DBA abrange as categorias implementadas, não todos os aspectos do banco. Para grants recebidos, ausência de acesso é registrada separadamente de uma lista vazia. A ferramenta só executa consultas SELECT.

## Limitações (o que não é comparado)

- **Dados.** Para isso, ver [15-casos-de-uso/12-comparar-tabelas.md](../../15-casos-de-uso/12-comparar-tabelas.md).
- **Parâmetros do banco, NLS, tablespaces, cotas, perfis, usuários e roles** (só os grants recebidos pelo schema).
- **Objetos de outros schemas**, mesmo que o código dependa deles; capture os dois schemas.
- **Armazenamento físico** (tablespace, `PCTFREE`, compressão, particionamento detalhado: só o indicador `particionada`), materialized views além do status do objeto, jobs do scheduler, database links, filas AQ, objetos Java.
- **Ordem física das colunas** é comparada (`posicao`): uma coluna adicionada no meio por recriação da tabela aparece como diferença.
- **Código wrapped** é comparado pelo texto ofuscado: mesma origem, wraps diferentes podem divergir.
- Views com mais de alguns MB de texto e LONG muito grandes não foram testados.
- O diagrama Mermaid usa o tipo sem tamanho (`VARCHAR2`, não `VARCHAR2(60)`), por limitação de sintaxe do `erDiagram`. A sintaxe gerada **não foi validada num renderizador** nesta versão; o GitHub renderiza blocos `mermaid` em Markdown.
- A versão original foi testada em Oracle 21c XE (21.3) e 26ai Free (23.26.4). A versão 0.6.0 e os perfis de diagnóstico foram validados no CI #26 e #27 em 21c XE. A nova matriz inclui 26ai Free, ainda pendente de execução. **19c não testado**; confirme a disponibilidade de colunas e visões na RU instalada. Veja [compatibilidade](../../referencias/06-compatibilidade-oracle.md).

## Cenários de uso

- **Teste × produção.** Antes de implantar, `diff` entre o snapshot de homologação e o de produção mostra exatamente o que o pacote de implantação precisa conter — e o que existe em produção e ninguém sabe de onde veio. Ver [playbooks](../../playbooks/README.md).
- **Auditoria de implantação.** Snapshot antes e depois: o diff é o registro do que mudou de fato, para anexar à mudança e para conferir contra o roteiro planejado.
- **Detectar mudança não autorizada.** Snapshot diário versionado no Git (com `--com-fonte`), **em repositório privado e de acesso restrito** — o JSON traz código-fonte, grants e estrutura; `git log -p` vira o histórico de alterações do schema.
- **Onboarding em sistema desconhecido.** `doc` gera em segundos um mapa navegável (tabelas, chaves, quem referencia quem, triggers) para começar a investigação — sempre como hipótese a confirmar nos dados (ver [10-dicionario-de-dados/10-roteiro-de-descoberta.md](../../10-dicionario-de-dados/10-roteiro-de-descoberta.md)).
- **Contexto para IA.** O Markdown do `doc` (ou o JSON) é contexto compacto e factual para um assistente de IA escrever SQL sobre o schema sem inventar nome de coluna. Envie só o que for necessário e nunca estrutura confidencial para serviço externo sem autorização.

## Testes

```bash
pip install -r requirements-dev.txt
python -m pytest tests
```

- Testes unitários (normalização, diff, documentação) rodam sem banco, sobre um snapshot fictício em `tests/conftest.py`.
- `tests/test_integracao.py` só roda com `ORA_DSN`, `ORA_USER` e `ORA_PASSWORD` definidos, apontando para um schema com o schema de exemplo instalado; sem eles, é pulado.

O teste de fidelidade que cria e remove objetos exclusivos exige também `ORA_TESTE_DDL=1`, exclusivamente em laboratório descartável; nunca habilite em produção.

Resultado em 2026-11-28: 13 testes unitários aprovados; integração aprovada no 21c XE e no 26ai Free.

## Estrutura

```
oradiag/
├── cli.py          argparse e conexão
├── snapshot.py     consultas ao dicionário
├── normalizar.py   normalização de fonte e hash
├── diff.py         comparação e relatório Markdown
└── doc.py          documentação e diagrama
```

## Veja também

- [Kit de diagnóstico (scripts SQL)](../README.md)
- [Dicionário de dados](../../10-dicionario-de-dados/README.md)
- [DBMS_METADATA e comentários](../../07-ddl-e-objetos/12-comentarios-e-dbms-metadata.md)
- [Dependências](../../10-dicionario-de-dados/06-dependencias.md)
- O `snapshot` e o `doc` servem como contexto de schema para assistentes de IA, sem enviar dados: [contexto de schema](../../22-ia-aplicada/02-contexto-de-schema.md).
