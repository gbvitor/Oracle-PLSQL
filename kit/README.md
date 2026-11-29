# Kit de diagnóstico

Ferramentas prontas para usar no trabalho, não aulas. Cada script responde uma pergunta concreta que aparece ao investigar, manter ou implantar alterações num banco Oracle — principalmente num sistema que você não construiu.

- **[sql/](sql/)** — 16 scripts de consulta ao dicionário de dados e às visões dinâmicas. **Somente leitura**: nenhum altera dados ou estrutura (o único que executa SQL dinâmico, `15-buscar-valor.sql`, só faz consultas SELECT limitadas por ROWNUM e orçamento de colunas).
- **[oradiag/](oradiag/README.md)** — ferramenta Python que tira um snapshot do schema em JSON, compara dois snapshots (teste × produção, antes × depois) e gera documentação Markdown com diagrama, extrai DDL e verifica estados estruturais.

A explicação de cada visão do dicionário está na seção [10 — Dicionário de dados](../10-dicionario-de-dados/README.md); o método de investigação que usa estes scripts, nos [playbooks](../playbooks/README.md).

## Pergunta → script

| Pergunta | Script |
|---|---|
| O que existe neste schema? O que mudou nos últimos dias, ou na última implantação? | [01-inventario-objetos.sql](sql/01-inventario-objetos.sql) |
| O que está inválido e qual é o erro? Há índice inutilizável, constraint ou trigger desligado? | [02-objetos-invalidos.sql](sql/02-objetos-invalidos.sql) |
| Se eu alterar este objeto, o que quebra? Do que ele depende? Quem o chama por SQL dinâmico? | [03-arvore-dependencias.sql](sql/03-arvore-dependencias.sql) |
| O que dispara quando gravo nesta tabela, e em que ordem? | [04-mapa-triggers.sql](sql/04-mapa-triggers.sql) |
| Quais FKs não têm índice (bloqueio e lentidão em DELETE no pai)? | [05-fks-sem-indice.sql](sql/05-fks-sem-indice.sql) |
| Quais tabelas não têm chave primária? | [06-tabelas-sem-pk.sql](sql/06-tabelas-sem-pk.sql) |
| Em que tabela/coluna fica esta informação (pelo nome ou comentário)? | [07-buscar-colunas.sql](sql/07-buscar-colunas.sql) |
| Quem grava nesta coluna? Quem chama esta procedure? Onde está esta mensagem? | [08-buscar-texto-no-codigo.sql](sql/08-buscar-texto-no-codigo.sql) |
| Como são os dados desta tabela (nulos, distintos, mínimo, máximo)? | [09-perfil-de-colunas.sql](sql/09-perfil-de-colunas.sql) |
| Este job rodou? Falhou? Com que erro? Está ficando mais lento? | [10-jobs-e-falhas.sql](sql/10-jobs-e-falhas.sql) |
| Quem está travando quem? Em qual linha? Há transação aberta esquecida? | [11-sessoes-e-bloqueios.sql](sql/11-sessoes-e-bloqueios.sql) |
| O que este usuário pode fazer, e por qual caminho (direto ou role)? Quem acessa meus objetos? | [12-privilegios-de-usuario.sql](sql/12-privilegios-de-usuario.sql) |
| Quais SQLs mais consomem? Quais repetem sem bind variable? Quais mudaram de plano? | [13-sql-mais-caros.sql](sql/13-sql-mais-caros.sql) |
| Onde está o espaço? Quanto ocupa cada tabela com seus índices e LOBs? | [14-espaco-por-segmento.sql](sql/14-espaco-por-segmento.sql) |
| Em que tabela está gravado este valor (um número de documento, um código)? | [15-buscar-valor.sql](sql/15-buscar-valor.sql) |
| Tudo sobre uma tabela antes de mexer nela | [16-ficha-de-tabela.sql](sql/16-ficha-de-tabela.sql) |
| Teste e produção estão iguais? O que a implantação mudou de fato? | [oradiag diff](oradiag/README.md) |
| Preciso documentar um schema para quem chega (ou para dar contexto a uma IA) | [oradiag doc](oradiag/README.md) |

## Como usar

Os parâmetros são **variáveis de ligação** com valor padrão no topo do script (`:dono` = usuário conectado, na maioria). Para analisar outro schema ou outra tabela, troque a linha `EXEC`:

```sql
VARIABLE dono VARCHAR2(128)
EXEC :dono := 'VENDAS'
```

| Ferramenta | Como rodar |
|---|---|
| SQL*Plus / SQLcl | `@kit/sql/16-ficha-de-tabela.sql` (ajuste o `EXEC` antes) |
| DataGrip | Pule as linhas `VARIABLE` e `EXEC`; rode cada consulta com Ctrl+Enter — a IDE pede o valor de cada `:parâmetro` (vazio = padrão, porque as consultas usam `NVL(UPPER(:dono), USER)`). Os blocos PL/SQL (09 e 15) rodam selecionando o bloco inteiro; ative a aba de saída do `DBMS_OUTPUT`. |
| SQL Developer | Execute como script (F5); ele entende `VARIABLE`/`EXEC`. Ou rode a consulta (Ctrl+Enter) e preencha os binds na janela. |

`COLUMN` e `SET` aparecem só para formatar a saída no SQL*Plus; as IDEs ignoram ou avisam, sem efeito no resultado.

## Privilégios

| Nível | O que funciona |
|---|---|
| Só `CREATE SESSION` e acesso aos objetos | Scripts baseados em `ALL_` (01 a 09, 15, 16) enxergam o próprio schema e o que você tem permissão de acessar |
| `SELECT_CATALOG_ROLE` ou `SELECT ANY DICTIONARY` | `V$` (11, 13) e `DBA_` (12, 14). **Não** amplia as visões `ALL_`: para inspecionar outro schema nos scripts baseados em `ALL_`, é preciso grant nos objetos ou privilégios `ANY` de objeto (testado no 21c: `ALL_OBJECTS` 0 × `DBA_OBJECTS` 25). O usuário de estudo do repositório tem os dois |

Em produção, solicite uma conta dedicada com grants explícitos apenas nas visões e objetos autorizados. SELECT_CATALOG_ROLE é amplo, não é privilégio mínimo obrigatório. V$SQLAREA pode expor SQL de outros usuários e dados sensíveis. Ver [perfis de acesso](../00-ambiente/perfis-de-acesso.md).

## Cuidados

- **Somente leitura não é custo zero.** `09` com `:medir = 'S'` lê tabelas inteiras; `15` limita linhas por coluna e número de colunas, mas não limita I/O, CPU ou tempo. Prefira ambiente não produtivo e escopo explícito. `03` sobre `ALL_DEPENDENCIES` pode demorar em bancos com dezenas de milhares de objetos.
- **O dicionário mostra a estrutura, não o significado.** Nome de coluna e comentário são pistas; a semântica se confirma olhando os dados e o código que grava (`08`).
- **V$ é memória, não histórico.** `11` e `13` mostram o agora; o que já saiu da memória só está no AWR/ASH (Diagnostics Pack, licença à parte).
- Em RAC, troque `V$` por `GV$` e acrescente `INST_ID` nos scripts 11 e 13.

## Índices de apoio a FKs

O kit 05 classifica as FKs visíveis em vez de gerar automaticamente CREATE INDEX. Um candidato convencional confirmado é B-tree NORMAL, visível, não particionado, VALID, com as colunas da FK nas primeiras N posições em qualquer ordem. Índices invisíveis, particionados, de função e outros tipos exigem revisão; isso não afirma que são inúteis. Partições/subpartições UNUSABLE visíveis são contadas por índice. FKs desabilitadas e colunas não medidas recebem estados próprios. Uma FK com pai invisível permanece no relatório. `:somente_alertas = 'N'` lista também os candidatos convencionais. A ausência de candidato nas visões ALL_ não prova ausência de índice; confirme com dicionário autorizado. A classificação não testa locks, planos ou custo de DML. Não crie índices sem avaliar a carga e o licenciamento de recursos aplicáveis.

Referências: [ALL_INDEXES](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_INDEXES.html), [ALL_IND_PARTITIONS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_IND_PARTITIONS.html), [ALL_IND_SUBPARTITIONS](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_IND_SUBPARTITIONS.html), [Data Concurrency and Consistency](https://docs.oracle.com/en/database/oracle/oracle-database/19/cncpt/data-concurrency-and-consistency.html). CI #31: consulta SQL executada nos dois bancos, dois testes falharam por chave incorreta no código Python; correção pelo nome FK aguarda reexecução.

## Busca de valor: limites e interpretação

O script 15 começa em CLIENTES, com 10000 linhas por consulta e 20 colunas. Para pesquisar o schema visível inteiro, deixe :tabela nula e autorize :todas = 'S'. O limite usa ROWNUM antes da agregação, não NUM_ROWS (estatística do otimizador). Se mais linhas forem observadas, a coluna é declarada não medida e nenhum total parcial é apresentado como resultado exato. A busca CONTEM é literal (INSTR), não interpreta % e _ como curingas; IGUAL remove espaços finais de CHAR/NCHAR. Não inclui tabelas temporárias, externas, tipos não suportados ou objetos invisíveis à conta. Use nomes exatos do dicionário para dono e tabela.

COBERTURA CANDIDATAS_VISIVEIS_MEDIDAS significa somente que todas as colunas candidatas visíveis foram medidas dentro dos limites, não que o schema inteiro foi auditado. COBERTURA PARCIAL_OU_NAO_MEDIDA indica omissões, erro ou ausência de candidatas. Cada consulta tem sua própria consistência de leitura. O limite lógico não garante custo físico nem tempo máximo e pode perder a vantagem de índices na busca exata. Em tabelas grandes, prefira consultas específicas sobre colunas confirmadas.

Referências: [ROWNUM](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/ROWNUM-Pseudocolumn.html), [ALL_TABLES](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/ALL_TABLES.html). Os sete testes de integração do kit 15 foram aprovados no CI #30 nos dois bancos.

## Validação

Todos os scripts foram executados em 2026-11-28 pelo [executor de testes](../testes/executar_sql.py) no Oracle 21c XE (21.3) e no Oracle AI Database 26ai Free (23.26.4), como usuário com `SELECT_CATALOG_ROLE` e `SELECT ANY DICTIONARY` sobre o schema de exemplo, sem erro e sem deixar objetos. Os resultados foram conferidos contra o schema de exemplo (por exemplo, `15` encontra `CLIENTES.DOCUMENTO`; os scripts originais `05` e `06` voltaram vazios porque o schema de exemplo indexa as FKs e tem PK em todas as tabelas). À parte, no 21c, foram provocados e conferidos: procedure inválida (aparece no `02` com as linhas de erro), job do scheduler com falha (o `10` mostra `FAILED`, `ERROR# = 20042` e a mensagem), job legado criado por `DBMS_JOB` (aparece como `DBMS_JOB$_1`), medição de colunas no `09` e a comparação de `CHAR(10)` com bind `VARCHAR2` descrita no `15`. Bloqueio entre sessões **não** foi provocado: as consultas do `11` rodaram, mas devolveram vazio. **19c não testado** diretamente; todos os recursos usados existem desde o 12.2.

Dois erros encontrados na validação e corrigidos, que valem como lição:

- `V$SQLSTATS` não tem `PARSING_SCHEMA_NAME` (ORA-00904); o `13` usa `V$SQLAREA`.
- Variável `BOOLEAN` de PL/SQL dentro de um comando SQL é rejeitada no 21c (ORA-06550 com ORA-00920; vale também para o 19c) e aceita no 23ai — exatamente o tipo de diferença que passa despercebida quando se testa só na versão nova. O `15` usa flags `VARCHAR2`.

## Veja também

- [Roteiro de descoberta de um schema desconhecido](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)
- [Diagnóstico de bloqueio](../13-administracao/07-locks-e-bloqueios.md)
- [DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md)
- [Ferramentas de performance](../11-performance/10-ferramentas.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)
- [Duplicidades](../05-consultas/08-duplicidades.md)
