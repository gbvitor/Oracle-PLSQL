# oradiag — snapshot, comparação e documentação de schemas

Ferramenta de linha de comando em Python que lê o **dicionário de dados** de um schema Oracle e responde três perguntas do dia a dia:

| Subcomando | Pergunta | Conecta no banco? |
|---|---|---|
| `snapshot` | Como este schema está **agora**? (grava um JSON determinístico) | Sim, só leitura |
| `diff` | O que é diferente entre dois snapshots? (teste × produção, antes × depois da implantação) | Não |
| `doc` | Como documentar este schema para quem chega? (Markdown por tabela + diagrama Mermaid) | Não |

O snapshot é a única etapa que toca o banco. Depois dele, `diff` e `doc` trabalham sobre arquivos, o que permite capturar em produção (com um usuário de leitura) e analisar em outro lugar, versionar os snapshots no Git e comparar capturas de meses diferentes.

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

- `--schema` captura outro schema que não o do usuário conectado (exige enxergar os objetos dele nas visões `ALL_`: grant nos objetos, ou privilégios `ANY` de objeto como `SELECT ANY TABLE` e `EXECUTE ANY PROCEDURE`). `SELECT ANY DICTIONARY` **não basta**: libera as `DBA_` e `V$`, mas não amplia as `ALL_`. **Testado** (21c XE, 2026-11-29): um usuário com `SELECT ANY DICTIONARY` viu 25 objetos de outro schema em `DBA_OBJECTS` e **0** em `ALL_OBJECTS` e `ALL_SOURCE`. Sem esses privilégios o snapshot sai incompleto; compare a contagem com `DBA_OBJECTS` antes de confiar.
- `--com-fonte` inclui o fonte PL/SQL no JSON. Sem ele, o código entra só como hash SHA-256 e número de linhas: o `diff` aponta **que** mudou, mas não **o quê**. Views sempre vão com o texto.
- `--falhar-se-diferente` (no `diff`) devolve código de saída 1 quando há diferença: serve como verificação em pipeline de CI/CD ("o schema de homologação está igual ao esperado?").

## Formato do snapshot e normalização

A partir do oradiag 0.2.0 (formato 2), defaults e expressões preservam os espaços internos; fontes e views preservam espaços e quebras de linha, inclusive em literais. Isso evita ocultar diferenças semânticas. Diferenças meramente de formatação podem aparecer: prefira revisá-las a ocultar uma alteração real. Continua a remoção intencional do prefixo de schema na primeira linha do fonte.

Snapshots de formatos diferentes não são comparáveis. Capturas antigas (formato 1) podem ser lidas para análise histórica, com aviso, mas não são aceitas como gate de homologação com `--falhar-se-diferente`. Recapture ambos os ambientes antes de homologar. A cobertura do dicionário continua limitada às visões descritas abaixo; igualdade do snapshot não comprova igualdade integral do schema.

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

**Privilégios:** `CREATE SESSION` e enxergar os objetos do schema. Para o próprio schema não precisa de mais nada. Para outro schema, a ferramenta lê as visões `ALL_`, que só mostram objetos com grant ou privilégio `ANY` de objeto — `SELECT ANY DICTIONARY` e `SELECT_CATALOG_ROLE` não bastam (ver `--schema` acima). Ler as `DBA_` quando houver acesso é melhoria pendente. A ferramenta só executa `SELECT`.

## Limitações (o que não é comparado)

- **Dados.** Para isso, ver [15-casos-de-uso/12-comparar-tabelas.md](../../15-casos-de-uso/12-comparar-tabelas.md).
- **Parâmetros do banco, NLS, tablespaces, cotas, perfis, usuários e roles** (só os grants recebidos pelo schema).
- **Objetos de outros schemas**, mesmo que o código dependa deles; capture os dois schemas.
- **Armazenamento físico** (tablespace, `PCTFREE`, compressão, particionamento detalhado: só o indicador `particionada`), materialized views além do status do objeto, jobs do scheduler, database links, filas AQ, objetos Java.
- **Ordem física das colunas** é comparada (`posicao`): uma coluna adicionada no meio por recriação da tabela aparece como diferença.
- **Código wrapped** é comparado pelo texto ofuscado: mesma origem, wraps diferentes podem divergir.
- Views com mais de alguns MB de texto e LONG muito grandes não foram testados.
- O diagrama Mermaid usa o tipo sem tamanho (`VARCHAR2`, não `VARCHAR2(60)`), por limitação de sintaxe do `erDiagram`. A sintaxe gerada **não foi validada num renderizador** nesta versão; o GitHub renderiza blocos `mermaid` em Markdown.
- Testado em Oracle 21c XE (21.3) e 26ai Free (23.26.4). **19c não testado**; as visões e colunas usadas existem desde o 12.2 (`SEARCH_CONDITION_VC` em `ALL_CONSTRAINTS` é a mais recente).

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
