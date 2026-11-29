<!-- Arquivo GERADO por manutencao/gerar_glossario.py a partir de referencias/glossario/*.toml. Não edite à mão. -->

# Glossário bilíngue

Termos como aparecem na documentação oficial (em inglês), com a tradução usada no Brasil, o significado técnico, onde o termo aparece e o que não confundir. Quando a tradução literal atrapalha, o termo em inglês é mantido — é ele que se encontra em mensagens, ferramentas e fóruns.

269 termos · [por letra](#por-letra) · [por categoria](#por-categoria) · [siglas](#siglas) · [armadilhas de tradução](#armadilhas-de-tradução)

Para acrescentar ou corrigir: edite `referencias/glossario/*.toml` e rode `python3 manutencao/gerar_glossario.py`.

## Por categoria

- **Arquitetura:** [Background process](#background-process) · [Block](#block) · [Buffer cache](#buffer-cache) · [CDB / PDB](#cdb--pdb) · [Data dictionary](#data-dictionary) · [Database](#database) · [Datafile](#datafile) · [Dynamic performance view](#dynamic-performance-view) · [Instance](#instance) · [Library cache](#library-cache) · [PGA](#pga) · [Redo / undo](#redo--undo) · [Schema](#schema) · [Segment / extent](#segment--extent) · [SGA](#sga) · [Shared pool](#shared-pool) · [Tablespace](#tablespace)
- **SQL:** [Analytic function](#analytic-function) · [Character set](#character-set) · [Clause](#clause) · [Constraint](#constraint) · [Correlated subquery](#correlated-subquery) · [CTE](#cte) · [DDL / DML / DCL / TCL](#ddl--dml--dcl--tcl) · [DUAL](#dual) · [Foreign key](#foreign-key) · [Format model](#format-model) · [Global temporary table](#global-temporary-table) · [Hierarchical query](#hierarchical-query) · [Identity column](#identity-column) · [Implicit conversion](#implicit-conversion) · [Inline view](#inline-view) · [Join](#join) · [Lateral / APPLY](#lateral--apply) · [MERGE](#merge) · [Natural key / surrogate key](#natural-key--surrogate-key) · [NLS](#nls) · [NULL](#null) · [Pagination](#pagination) · [Predicate](#predicate) · [Primary key](#primary-key) · [Pseudocolumn](#pseudocolumn) · [ROWID](#rowid) · [Semi-join / anti-join](#semi-join--anti-join) · [Sequence](#sequence) · [Statement](#statement) · [Subquery](#subquery) · [Synonym](#synonym) · [Three-valued logic](#three-valued-logic) · [Top-N query](#top-n-query) · [Unique key](#unique-key) · [View](#view) · [Virtual column](#virtual-column) · [Window frame](#window-frame)
- **PL/SQL:** [Anchored declaration](#anchored-declaration) · [Anonymous block](#anonymous-block) · [Autonomous transaction](#autonomous-transaction) · [Bulk binding](#bulk-binding) · [BULK COLLECT / FORALL](#bulk-collect--forall) · [Collection](#collection) · [Compound trigger](#compound-trigger) · [Conditional compilation](#conditional-compilation) · [Cursor](#cursor) · [Dependency](#dependency) · [DETERMINISTIC](#deterministic) · [Dynamic SQL](#dynamic-sql) · [Error stack / backtrace](#error-stack--backtrace) · [Exception](#exception) · [Invalid object](#invalid-object) · [Mutating table](#mutating-table) · [Package](#package) · [Package state](#package-state) · [Pipelined function](#pipelined-function) · [PRAGMA](#pragma) · [Record](#record) · [REF CURSOR](#ref-cursor) · [Stored procedure](#stored-procedure) · [Trigger](#trigger)
- **Transação e concorrência:** [ACID](#acid) · [Blocking session](#blocking-session) · [DDL_LOCK_TIMEOUT](#ddllocktimeout) · [Deadlock](#deadlock) · [Enqueue](#enqueue) · [Fetch across commit](#fetch-across-commit) · [Final blocking session](#final-blocking-session) · [Implicit commit](#implicit-commit) · [In-doubt transaction](#in-doubt-transaction) · [Isolation level](#isolation-level) · [Lock](#lock) · [Lost update](#lost-update) · [MVCC](#mvcc) · [Pessimistic / optimistic locking](#pessimistic--optimistic-locking) · [Read consistency](#read-consistency) · [Savepoint](#savepoint) · [SCN](#scn) · [SELECT FOR UPDATE](#select-for-update) · [Snapshot too old](#snapshot-too-old) · [Statement-level rollback](#statement-level-rollback) · [Transaction](#transaction) · [Two-phase commit](#two-phase-commit)
- **Performance:** [Access predicate / filter predicate](#access-predicate--filter-predicate) · [Adaptive cursor sharing](#adaptive-cursor-sharing) · [AWR / ASH](#awr--ash) · [Bind peeking](#bind-peeking) · [Bind variable](#bind-variable) · [Cardinality](#cardinality) · [Context switch](#context-switch) · [Cursor sharing](#cursor-sharing) · [DRIVING_SITE](#drivingsite) · [Execution plan](#execution-plan) · [Force matching signature](#force-matching-signature) · [Full table scan](#full-table-scan) · [Function-based index](#function-based-index) · [Hard parse / soft parse](#hard-parse--soft-parse) · [Hierarchical profiler](#hierarchical-profiler) · [High water mark](#high-water-mark) · [Hint](#hint) · [Histogram](#histogram) · [Index](#index) · [Join method](#join-method) · [Latch](#latch) · [Library cache pin](#library-cache-pin) · [Logical read](#logical-read) · [Optimizer](#optimizer) · [Parallel execution](#parallel-execution) · [Partition pruning](#partition-pruning) · [Result cache](#result-cache) · [Row source](#row-source) · [Selectivity](#selectivity) · [SQL Monitor](#sql-monitor) · [SQL plan baseline](#sql-plan-baseline) · [Statistics](#statistics) · [Unusable index](#unusable-index) · [Wait event](#wait-event)
- **Segurança:** [Access Control List (network ACL)](#access-control-list-network-acl) · [Application context](#application-context) · [Common user](#common-user) · [Fine-grained auditing](#fine-grained-auditing) · [Invoker rights / definer rights](#invoker-rights--definer-rights) · [Least privilege](#least-privilege) · [Native Network Encryption](#native-network-encryption) · [Object privilege](#object-privilege) · [Profile](#profile) · [Proxy user](#proxy-user) · [Read-only diagnostic user](#read-only-diagnostic-user) · [Role](#role) · [Schema-only account](#schema-only-account) · [SQL injection](#sql-injection) · [System privilege](#system-privilege) · [Transparent Data Encryption](#transparent-data-encryption) · [Unified auditing](#unified-auditing) · [User](#user) · [Virtual Private Database](#virtual-private-database)
- **Rede e conexão:** [Client identifier](#client-identifier) · [Connect descriptor](#connect-descriptor) · [Connection](#connection) · [Connection leak](#connection-leak) · [Connection pool](#connection-pool) · [Connection storm](#connection-storm) · [Database link](#database-link) · [Dead connection detection](#dead-connection-detection) · [Dedicated server / shared server](#dedicated-server--shared-server) · [DRCP](#drcp) · [Dynamic service registration](#dynamic-service-registration) · [Easy Connect](#easy-connect) · [Easy Connect Plus](#easy-connect-plus) · [End-to-end metrics](#end-to-end-metrics) · [Listener](#listener) · [Naming method](#naming-method) · [Net service name](#net-service-name) · [Oracle Net](#oracle-net) · [Service](#service) · [Session](#session) · [TLS / TCPS](#tls--tcps) · [TNS_ADMIN](#tnsadmin) · [Wallet](#wallet)
- **Integração:** [Advanced Queuing](#advanced-queuing) · [Array DML](#array-dml) · [At-least-once delivery](#at-least-once-delivery) · [Autocommit](#autocommit) · [AutoREST](#autorest) · [Bind by name / by position](#bind-by-name--by-position) · [Change Data Capture](#change-data-capture) · [Fetch size](#fetch-size) · [Idempotency](#idempotency) · [Inbox](#inbox) · [Instant Client](#instant-client) · [JSON](#json) · [N+1](#n1) · [ORDS](#ords) · [Outbox pattern](#outbox-pattern) · [REST API](#rest-api) · [Round-trip](#round-trip) · [Thin / thick driver](#thin--thick-driver) · [Webhook](#webhook)
- **Dados, ETL e analítico:** [Atomic refresh](#atomic-refresh) · [Bad file / discard file](#bad-file--discard-file) · [Business key](#business-key) · [Chunk](#chunk) · [Control file (SQL*Loader)](#control-file-sqlloader) · [Data warehouse](#data-warehouse) · [Direct-path insert](#direct-path-insert) · [DML error logging](#dml-error-logging) · [Duplicate](#duplicate) · [ETL / ELT](#etl--elt) · [Exchange partition](#exchange-partition) · [External table](#external-table) · [Fact / dimension](#fact--dimension) · [Grain](#grain) · [Intercompany transaction](#intercompany-transaction) · [Kardex](#kardex) · [Materialized view](#materialized-view) · [Non-additive measure](#non-additive-measure) · [OLTP / OLAP](#oltp--olap) · [Orphan record](#orphan-record) · [Partitioning](#partitioning) · [Reconciliation](#reconciliation) · [Residual](#residual) · [SQL*Loader](#sqlloader) · [Staging table](#staging-table) · [Star schema](#star-schema) · [Vector search](#vector-search) · [Watermark](#watermark)
- **Administração:** [Archivelog](#archivelog) · [Data Pump](#data-pump) · [Directory object](#directory-object) · [Flashback](#flashback) · [Flashback Version Query](#flashback-version-query) · [Job chain](#job-chain) · [Job class](#job-class) · [Long Term Release](#long-term-release) · [Program (Scheduler)](#program-scheduler) · [Recycle bin](#recycle-bin) · [Release Update](#release-update) · [RMAN](#rman) · [Scheduler job](#scheduler-job)
- **Ferramentas:** [Git hook (pre-commit)](#git-hook-pre-commit) · [Introspection](#introspection) · [Live template](#live-template) · [MCP](#mcp) · [Named connection (CONNMGR)](#named-connection-connmgr) · [RAG](#rag) · [Schema diff](#schema-diff) · [Snapshot (of a schema)](#snapshot-of-a-schema) · [SQL*Plus / SQLcl](#sqlplus--sqlcl) · [System-generated name](#system-generated-name)
- **Engenharia de software:** [Antipattern](#antipattern) · [Changeset](#changeset) · [Continuous integration](#continuous-integration) · [Edition-Based Redefinition](#edition-based-redefinition) · [Expand and contract](#expand-and-contract) · [Injected clock](#injected-clock) · [Instrumentation](#instrumentation) · [Migration](#migration) · [Migration-based / state-based](#migration-based--state-based) · [Precondition check](#precondition-check) · [Quality gate](#quality-gate) · [Rollback script](#rollback-script) · [Row-by-row processing](#row-by-row-processing) · [Source fingerprint](#source-fingerprint) · [TAPI (Table API)](#tapi-table-api) · [Thick database / SmartDB](#thick-database--smartdb) · [utPLSQL](#utplsql)

## Siglas

| Sigla | Significado | Termo |
|---|---|---|
| Access Control List | ACL | [Access Control List (network ACL)](#access-control-list-network-acl) |
| ACID | Atomicity, Consistency, Isolation, Durability | [ACID](#acid) |
| Adaptive cursor sharing | ACS | [Adaptive cursor sharing](#adaptive-cursor-sharing) |
| Advanced Queuing | AQ / TxEventQ | [Advanced Queuing](#advanced-queuing) |
| AWR / ASH | Automatic Workload Repository / Active Session History | [AWR / ASH](#awr--ash) |
| CDB / PDB | Container Database / Pluggable Database | [CDB / PDB](#cdb--pdb) |
| Change Data Capture | CDC | [Change Data Capture](#change-data-capture) |
| Continuous integration | CI / CI/CD | [Continuous integration](#continuous-integration) |
| CTE | Common Table Expression | [CTE](#cte) |
| Data warehouse | DW | [Data warehouse](#data-warehouse) |
| DDL / DML / DCL / TCL | Data Definition / Data Manipulation / Data Control / Transaction Control Language | [DDL / DML / DCL / TCL](#ddl--dml--dcl--tcl) |
| Dead connection detection | DCD | [Dead connection detection](#dead-connection-detection) |
| DRCP | Database Resident Connection Pooling | [DRCP](#drcp) |
| Easy Connect Plus | EZCONNECT | [Easy Connect Plus](#easy-connect-plus) |
| Edition-Based Redefinition | EBR | [Edition-Based Redefinition](#edition-based-redefinition) |
| ETL / ELT | Extract, Transform, Load | [ETL / ELT](#etl--elt) |
| Fine-grained auditing | FGA | [Fine-grained auditing](#fine-grained-auditing) |
| Foreign key | FK | [Foreign key](#foreign-key) |
| Global temporary table | GTT | [Global temporary table](#global-temporary-table) |
| High water mark | HWM | [High water mark](#high-water-mark) |
| JSON | JavaScript Object Notation | [JSON](#json) |
| Materialized view | MV | [Materialized view](#materialized-view) |
| MCP | Model Context Protocol | [MCP](#mcp) |
| MVCC | Multiversion Concurrency Control | [MVCC](#mvcc) |
| Native Network Encryption | NNE | [Native Network Encryption](#native-network-encryption) |
| NLS | National Language Support | [NLS](#nls) |
| OLTP / OLAP | Online Transaction Processing / Online Analytical Processing | [OLTP / OLAP](#oltp--olap) |
| Optimizer | CBO — Cost-Based Optimizer | [Optimizer](#optimizer) |
| ORDS | Oracle REST Data Services | [ORDS](#ords) |
| PGA | Program Global Area | [PGA](#pga) |
| Primary key | PK | [Primary key](#primary-key) |
| RAG | Retrieval-Augmented Generation | [RAG](#rag) |
| Release Update | RU | [Release Update](#release-update) |
| RMAN | Recovery Manager | [RMAN](#rman) |
| SCN | System Change Number | [SCN](#scn) |
| SGA | System Global Area | [SGA](#sga) |
| Transparent Data Encryption | TDE | [Transparent Data Encryption](#transparent-data-encryption) |
| Two-phase commit | 2PC | [Two-phase commit](#two-phase-commit) |
| Unique key | UK | [Unique key](#unique-key) |
| Virtual Private Database | VPD | [Virtual Private Database](#virtual-private-database) |

## Armadilhas de tradução

| Em inglês | Não é | É | Por quê |
|---|---|---|---|
| actual (A-Rows, actual rows) | atual | real, efetivo | No DBMS_XPLAN, A-Rows são as linhas que a operação REALMENTE devolveu; E-Rows, as estimadas. 'Actual' nunca é 'atual' (current). |
| eventually | eventualmente | por fim, mais cedo ou mais tarde | 'The session eventually times out' = a sessão acaba expirando, não 'talvez expire'. |
| deprecated × desupported | tratar como sinônimos | descontinuado (ainda funciona) × sem suporte (pode ter sido removido) | Deprecated: ainda funciona, mas não deve ser usado em código novo. Desupported: a Oracle não corrige mais e pode remover — caso de non-CDB após o 19c e de DBMS_JOB como mecanismo principal. |
| statement | declaração | instrução, comando | 'SQL statement' é uma instrução SQL. 'Declaration' é que é declaração (de variável, na seção DECLARE). |
| schema | esquema (desenho do banco) | conjunto de objetos de um usuário | No Oracle, schema é praticamente o usuário dono dos objetos; o 'desenho' do banco é o 'data model'. |
| instance | instância = banco | processos e memória que abrem o banco | 'Database' são os arquivos; 'instance' é o que roda. Em RAC, várias instâncias abrem um banco. |
| session × connection | sinônimos | estado do usuário × canal físico | Com pool, uma conexão física atende muitas requisições; a sessão no banco carrega estado (transação, variáveis de package, NLS) que pode vazar entre usos. |
| commit | comprometer | confirmar (a transação) | Usa-se o próprio termo: 'fazer commit', 'commitar'. |
| rollback × roll forward | ambos 'desfazer' | desfazer (undo) × reaplicar (redo, na recuperação) | Na recuperação de instância, o Oracle primeiro reaplica o redo (roll forward) e depois desfaz o não confirmado (rollback). |
| bind | ligar, amarrar (sem sentido técnico) | vincular um valor a um marcador do SQL | 'Bind variable' = variável de ligação; 'bind peeking' = o otimizador espiar o valor vinculado. |
| parse | analisar (genérico) | compilar o SQL (validar e gerar plano) | Hard parse é a compilação completa com geração de plano; soft parse reaproveita o cursor existente. |
| invalid (objeto) | objeto com defeito | precisa ser recompilado | INVALID pode ser só consequência de mudança em dependência; recompila sozinho no próximo uso se o código estiver correto. |
| release × version | sinônimos | release (19c) × Release Update aplicado (19.24) | Dois bancos 19c podem se comportar diferente por estarem em RUs diferentes. |
| grant | garantir | conceder (privilégio) | GRANT concede, REVOKE revoga. |
| trigger (mensagens em português) | procurar 'trigger' na mensagem traduzida | a mensagem em português usa 'gatilho' | ORA-04091 em português: 'a tabela X é mutante; talvez o gatilho/função não possa localizá-la'. Busque pelo número do erro, não pelo texto. |
| constraint | constrangimento, obrigação | restrição (de integridade) | Mensagem: 'restrição exclusiva (X) violada' = unique constraint violated. |

## Por letra

[A](#a) · [B](#b) · [C](#c) · [D](#d) · [E](#e) · [F](#f) · [G](#g) · [H](#h) · [I](#i) · [J](#j) · [K](#k) · [L](#l) · [M](#m) · [N](#n) · [O](#o) · [P](#p) · [Q](#q) · [R](#r) · [S](#s) · [T](#t) · [U](#u) · [V](#v) · [W](#w)

### A

#### Access Control List (network ACL)

**PT:** lista de controle de acesso de rede · **Sigla:** ACL · **Categoria:** Segurança  
Permissão por host, porta e usuário para PL/SQL abrir conexões de rede (UTL_HTTP, UTL_TCP, UTL_SMTP).

- *Onde aparece:* Sem ela: ORA-24247. Concedida com DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE.

- *Relacionados:* [Wallet](#wallet)

- *No repositório:* [18-integracoes/07-http-de-dentro-do-banco](../18-integracoes/07-http-de-dentro-do-banco.md)

#### Access predicate / filter predicate

**PT:** predicado de acesso / de filtro · **Categoria:** Performance  
Acesso: condição usada para chegar às linhas (ex.: limites do range scan). Filtro: condição aplicada depois de ler as linhas.

- *Relacionados:* [Predicate](#predicate) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md)

#### ACID

**PT:** ACID · **Sigla:** Atomicity, Consistency, Isolation, Durability · **Categoria:** Transação e concorrência  
Garantias de uma transação: atomicidade (tudo ou nada), consistência (regras respeitadas), isolamento (transações não se atrapalham), durabilidade (confirmado não se perde).

- *Relacionados:* [Transaction](#transaction) · [Isolation level](#isolation-level)

- *No repositório:* [14-sgbds/02-acid-e-concorrencia](../14-sgbds/02-acid-e-concorrencia.md)

#### Adaptive cursor sharing

**PT:** compartilhamento adaptativo de cursor · **Sigla:** ACS · **Categoria:** Performance  
Recurso [11g+] que cria cursores filhos com planos diferentes quando percebe que valores de bind diferentes pedem planos diferentes (IS_BIND_SENSITIVE / IS_BIND_AWARE em V$SQL).

- *Relacionados:* [Bind peeking](#bind-peeking) · [Cursor sharing](#cursor-sharing)

- *No repositório:* [11-performance/07-bind-variables](../11-performance/07-bind-variables.md)

#### Advanced Queuing

**PT:** filas avançadas · **Sigla:** AQ / TxEventQ · **Categoria:** Integração  
Filas de mensagens transacionais dentro do banco (DBMS_AQ, DBMS_AQADM). Transactional Event Queues (TxEventQ) é a evolução de alto desempenho.

- *Relacionados:* [Outbox pattern](#outbox-pattern)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Agent

**PT:** agente · **Categoria:** ia  
Assistente de IA que executa ações (comandos, consultas, edição de arquivos) por meio de ferramentas, em vez de só responder.

- *Onde aparece:* Servidor MCP do SQLcl, agentes de programação lendo AGENTS.md.

- *Não confundir:* Um chat sugere; um agente executa. O limite real é a permissão do usuário do banco.

- *Relacionados:* [MCP](#mcp) · [LLM (Large Language Model)](#llm-large-language-model)

- *No repositório:* [22-ia-aplicada/04-agentes-e-mcp](../22-ia-aplicada/04-agentes-e-mcp.md)

#### Analytic function

**PT:** função analítica (função de janela) · **Categoria:** SQL  
Função calculada sobre uma janela de linhas relacionadas à linha atual sem agrupá-las: ROW_NUMBER, RANK, LAG, SUM() OVER.

- *Onde aparece:* OVER (PARTITION BY ... ORDER BY ... ROWS/RANGE ...). Outros bancos chamam de 'window function'.

- *Não confundir:* Função de agregação (reduz as linhas a uma por grupo).

- *Relacionados:* [Window frame](#window-frame) · [Top-N query](#top-n-query)

- *No repositório:* [04-funcoes/07-analiticas-ranking](../04-funcoes/07-analiticas-ranking.md) · [04-funcoes/08-analiticas-lag-lead](../04-funcoes/08-analiticas-lag-lead.md) · [04-funcoes/09-analiticas-janelas](../04-funcoes/09-analiticas-janelas.md)

#### Anchored declaration

**PT:** declaração ancorada · **Categoria:** PL/SQL  
Tipo herdado de uma coluna ou variável: %TYPE (escalar), %ROWTYPE (linha). A variável acompanha a coluna se ela mudar.

- *Exemplo:* `v_preco produtos.preco_unitario%TYPE;`

- *Relacionados:* [Record](#record)

- *No repositório:* [08-plsql-fundamentos/02-variaveis-e-tipos](../08-plsql-fundamentos/02-variaveis-e-tipos.md)

#### Anonymous block

**PT:** bloco anônimo · **Categoria:** PL/SQL  
Trecho PL/SQL DECLARE ... BEGIN ... EXCEPTION ... END; sem nome, compilado e executado uma vez, não guardado no banco.

- *Relacionados:* [Stored procedure](#stored-procedure) · [Package](#package)

- *No repositório:* [08-plsql-fundamentos/01-bloco-anonimo](../08-plsql-fundamentos/01-bloco-anonimo.md)

#### Antipattern

**PT:** antipadrão · **Categoria:** Engenharia de software  
Solução recorrente que parece boa e causa problema: WHEN OTHERS THEN NULL, COMMIT em loop, SQL concatenado, linha a linha onde caberia um SQL.

- *Relacionados:* [Row-by-row processing](#row-by-row-processing) · [SQL injection](#sql-injection)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Application context

**PT:** contexto de aplicação · **Categoria:** Segurança  
Conjunto de atributos de sessão (CREATE CONTEXT, DBMS_SESSION.SET_CONTEXT, lidos por SYS_CONTEXT) usado em VPD, auditoria e instrumentação. USERENV é o contexto nativo.

- *Exemplo:* `SYS_CONTEXT('USERENV', 'SESSION_USER')`

- *Relacionados:* [Virtual Private Database](#virtual-private-database) · [Session](#session)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Archivelog

**PT:** modo de arquivamento de redo · **Categoria:** Administração  
Modo em que cada online redo log preenchido é copiado (arquivado) antes de ser reutilizado; requisito para backup online e recuperação até um ponto no tempo.

- *Onde aparece:* ARCHIVE LOG LIST, V$DATABASE.LOG_MODE, RMAN.

- *Relacionados:* [Redo / undo](#redo--undo) · [RMAN](#rman)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Array DML

**PT:** DML em lote (por array) · **Categoria:** Integração  
Enviar muitas linhas de uma vez numa só execução: executeBatch no JDBC, executemany no python-oracledb, FORALL em PL/SQL.

- *Relacionados:* [Round-trip](#round-trip) · [Bulk binding](#bulk-binding)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### At-least-once delivery

**PT:** entrega pelo menos uma vez · **Categoria:** Integração  
Garantia de que a mensagem chega, possivelmente repetida; a não duplicação depende da idempotência do destino.

- *Onde aparece:* O normal sem transação distribuída.

- *Relacionados:* [Outbox pattern](#outbox-pattern)

- *No repositório:* [18-integracoes/09-padroes-de-integracao](../18-integracoes/09-padroes-de-integracao.md)

#### Atomic refresh

**PT:** atualização atômica · **Categoria:** Dados, ETL e analítico  
Modo de refresh de materialized view em uma transação (DELETE + INSERT); leitores continuam vendo os dados anteriores durante o refresh.

- *Onde aparece:* MV de painel.

- *Relacionados:* [Materialized view](#materialized-view)

- *No repositório:* [19-automacao-e-dados/06-modelagem-analitica-e-bi](../19-automacao-e-dados/06-modelagem-analitica-e-bi.md)

#### Autocommit

**PT:** confirmação automática · **Categoria:** Integração  
Modo do cliente que confirma após cada instrução. Ligado por padrão no JDBC e em várias ferramentas gráficas; desligado no SQL*Plus e no python-oracledb.

- *Onde aparece:* Risco: operação em várias instruções confirmada pela metade.

- *Relacionados:* [Transaction](#transaction)

- *No repositório:* [18-integracoes](../18-integracoes/README.md) · [21-ferramentas](../21-ferramentas/README.md)

#### Autonomous transaction

**PT:** transação autônoma · **Categoria:** PL/SQL  
Rotina com PRAGMA AUTONOMOUS_TRANSACTION roda numa transação independente; confirma sem confirmar a chamadora. Uso legítimo: log de erro.

- *Onde aparece:* ORA-06519 se terminar com transação pendente.

- *Não confundir:* Não serve para 'contornar' tabela mutante: lê dados confirmados, não os da transação em curso.

- *Relacionados:* [Transaction](#transaction) · [Mutating table](#mutating-table)

- *No repositório:* [09-plsql-avancado/12-transacao-autonoma](../09-plsql-avancado/12-transacao-autonoma.md) · [16-mini-projetos/04-log-e-auditoria](../16-mini-projetos/04-log-e-auditoria/README.md)

#### AutoREST

**PT:** AutoREST · **Categoria:** Integração  
Recurso do ORDS que gera endpoints CRUD para uma tabela ou view habilitada.

- *Onde aparece:* Bom para protótipo; acopla o contrato ao desenho físico.

- *Relacionados:* [ORDS](#ords)

- *No repositório:* [18-integracoes/08-ords](../18-integracoes/08-ords.md)

#### AWR / ASH

**PT:** repositório automático de carga / histórico de sessões ativas · **Sigla:** Automatic Workload Repository / Active Session History · **Categoria:** Performance  
AWR: fotos periódicas das estatísticas de desempenho. ASH: amostra por segundo das sessões ativas. Ambos exigem licença do Diagnostics Pack (Enterprise Edition), mesmo consultando as visões DBA_HIST_ e V$ACTIVE_SESSION_HISTORY.

- *Onde aparece:* Alternativa sem licença: Statspack e as visões V$ básicas.

- *Relacionados:* [Wait event](#wait-event) · [Dynamic performance view](#dynamic-performance-view)

- *No repositório:* [11-performance/10-ferramentas](../11-performance/10-ferramentas.md)


### B

#### Background process

**PT:** processo de fundo · **Categoria:** Arquitetura  
Processos da instância que não atendem um cliente: DBWn (grava blocos), LGWR (grava redo), CKPT, SMON, PMON, LREG (registra serviços no listener), CJQ0/Jnnn (jobs).

- *Onde aparece:* V$BGPROCESS, alert log.

- *Não confundir:* Processo servidor (server process): atende uma sessão de cliente.

- *Relacionados:* [Instance](#instance) · [Listener](#listener) · [Dedicated server / shared server](#dedicated-server--shared-server)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Bad file / discard file

**PT:** arquivo de rejeitadas / arquivo de descartadas · **Categoria:** Dados, ETL e analítico  
Arquivos com as linhas que falharam na conversão (bad) e as que não atenderam à condição WHEN (discard).

- *Onde aparece:* SQL*Loader e external tables.

- *Relacionados:* [SQL*Loader](#sqlloader) · [External table](#external-table)

- *No repositório:* [19-automacao-e-dados/03-carga-de-arquivos](../19-automacao-e-dados/03-carga-de-arquivos.md)

#### Bind by name / by position

**PT:** bind por nome / por posição · **Categoria:** Integração  
Associação dos valores aos marcadores do SQL pelo nome ou pela ordem.

- *Onde aparece:* ODP.NET usa posição por padrão (BindByName = false): ordem errada troca valores sem erro.

- *Relacionados:* [Bind variable](#bind-variable)

- *No repositório:* [18-integracoes/05-csharp-powershell-shell](../18-integracoes/05-csharp-powershell-shell.md)

#### Bind peeking

**PT:** espiada nos binds · **Categoria:** Performance  
No hard parse, o otimizador olha o valor do bind para estimar a seletividade; o plano fica para as próximas execuções. Com dados desbalanceados, o primeiro valor decide o plano de todos. Adaptive cursor sharing [11g+] mitiga.

- *Relacionados:* [Bind variable](#bind-variable) · [Histogram](#histogram) · [Adaptive cursor sharing](#adaptive-cursor-sharing)

- *No repositório:* [11-performance/07-bind-variables](../11-performance/07-bind-variables.md)

#### Bind variable

**PT:** variável de ligação · **Categoria:** Performance  
Valor passado à parte do texto do SQL (:v, ?). Permite reaproveitar o cursor e impede injeção de SQL.

- *Onde aparece:* JDBC PreparedStatement ('?'), python-oracledb (':nome'), SQL*Plus VARIABLE, $P{} no JasperReports.

- *Exemplo:* `SELECT nome FROM clientes WHERE id_cliente = :id`

- *Relacionados:* [Hard parse / soft parse](#hard-parse--soft-parse) · [SQL injection](#sql-injection) · [Bind peeking](#bind-peeking)

- *No repositório:* [11-performance/07-bind-variables](../11-performance/07-bind-variables.md) · [12-sqlplus-sqlcl/04-bind-variables](../12-sqlplus-sqlcl/04-bind-variables.md)

#### Block

**PT:** bloco · **Categoria:** Arquitetura  
Menor unidade de leitura e gravação do banco (tipicamente 8 KB). Extents são conjuntos de blocos; segmentos, conjuntos de extents.

- *Onde aparece:* DB_BLOCK_SIZE, 'consistent gets' contam blocos.

- *Relacionados:* [Segment / extent](#segment--extent) · [Tablespace](#tablespace) · [Buffer cache](#buffer-cache)

- *No repositório:* [13-administracao/05-tablespaces-e-cotas](../13-administracao/05-tablespaces-e-cotas.md)

#### Blocking session

**PT:** sessão bloqueadora · **Categoria:** Transação e concorrência  
Sessão que segura o lock que outra espera. Frequentemente uma transação esquecida aberta numa ferramenta.

- *Onde aparece:* V$SESSION.BLOCKING_SESSION, FINAL_BLOCKING_SESSION.

- *Relacionados:* [Lock](#lock) · [Deadlock](#deadlock)

- *No repositório:* [13-administracao/07-locks-e-bloqueios](../13-administracao/07-locks-e-bloqueios.md) · [playbooks/09-sessoes-e-bloqueios](../playbooks/09-sessoes-e-bloqueios.md)

#### BM25

**PT:** BM25 (sem tradução) · **Categoria:** ia  
Fórmula clássica de pontuação de busca lexical: pesa a frequência do termo no trecho e a raridade dele no conjunto, normalizando pelo tamanho.

- *Onde aparece:* Busca local do repositório (22-ia-aplicada/rag).

- *Relacionados:* [RAG](#rag) · [Chunk](#chunk)

- *No repositório:* [22-ia-aplicada/06-repositorio-como-base-de-conhecimento](../22-ia-aplicada/06-repositorio-como-base-de-conhecimento.md)

#### Buffer cache

**PT:** cache de buffers · **Categoria:** Arquitetura  
Parte da SGA com cópias dos blocos de dados lidos do disco; leitura lógica (buffer get) é ler daqui.

- *Onde aparece:* 'consistent gets', 'db block gets', 'physical reads' nas estatísticas de um SQL.

- *Relacionados:* [Logical read](#logical-read) · [SGA](#sga) · [Block](#block)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Bulk binding

**PT:** vinculação em lote · **Categoria:** PL/SQL  
Termo da documentação para enviar ou receber coleções inteiras numa chamada SQL (FORALL e BULK COLLECT). No cliente, o equivalente é array DML/executemany.

- *Relacionados:* [BULK COLLECT / FORALL](#bulk-collect--forall) · [Array DML](#array-dml)

- *No repositório:* [09-plsql-avancado/08-bulk-collect-forall](../09-plsql-avancado/08-bulk-collect-forall.md)

#### BULK COLLECT / FORALL

**PT:** coleta em lote / FORALL · **Categoria:** PL/SQL  
Leitura (BULK COLLECT, com LIMIT) e escrita (FORALL) em lote entre PL/SQL e SQL, reduzindo trocas de contexto.

- *Onde aparece:* SAVE EXCEPTIONS e SQL%BULK_EXCEPTIONS; ORA-24381.

- *Relacionados:* [Context switch](#context-switch) · [Collection](#collection) · [Bulk binding](#bulk-binding)

- *No repositório:* [09-plsql-avancado/08-bulk-collect-forall](../09-plsql-avancado/08-bulk-collect-forall.md)

#### Business key

**PT:** chave de negócio · **Categoria:** Dados, ETL e analítico  
Atributo(s) que identificam o registro para o negócio (CNPJ, número + série), em oposição à chave técnica gerada por sequence.

- *Onde aparece:* Detecção de duplicidade; deve ter constraint única sobre o valor normalizado.

- *No repositório:* [playbooks/06-duplicidades-e-orfaos](../playbooks/06-duplicidades-e-orfaos.md)


### C

#### Cardinality

**PT:** cardinalidade · **Categoria:** Performance  
No plano: número de linhas que uma operação devolve (estimado em E-Rows, real em A-Rows). Em modelagem: quantos de um lado se relacionam com o outro (1:N).

- *Onde aparece:* Erro de estimativa de cardinalidade é a causa mais comum de plano ruim.

- *Relacionados:* [Selectivity](#selectivity) · [Statistics](#statistics) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md) · [11-performance/05-estatisticas](../11-performance/05-estatisticas.md)

#### CDB / PDB

**PT:** banco contêiner / banco plugável · **Sigla:** Container Database / Pluggable Database · **Categoria:** Arquitetura · **Versão:** 12c+  
Arquitetura multitenant [12c+]: um CDB contém o root (CDB$ROOT), o seed (PDB$SEED) e os PDBs. A aplicação conecta no PDB pelo serviço dele.

- *Onde aparece:* No 19c, o non-CDB ainda é suportado mas descontinuado; a partir do 21c só existe CDB. Serviços FREEPDB1/XEPDB1 nos ambientes gratuitos.

- *Não confundir:* Instância (uma por CDB, não por PDB).

- *Relacionados:* [Service](#service) · [Common user](#common-user) · [Instance](#instance)

- *No repositório:* [13-administracao/02-multitenant](../13-administracao/02-multitenant.md)

#### Change Data Capture

**PT:** captura de dados alterados · **Sigla:** CDC · **Categoria:** Integração  
Detectar e propagar as mudanças de uma base: por coluna de data/versão, por trigger, por log (LogMiner, GoldenGate — este com licença própria).

- *Relacionados:* [Watermark](#watermark) · [Outbox pattern](#outbox-pattern)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Changeset

**PT:** changeset (conjunto de mudança) · **Categoria:** Engenharia de software  
Unidade de mudança do Liquibase, com autor e id, registrada em DATABASECHANGELOG

- *Onde aparece:* Gerado pelo 'project stage' do SQLcl

- *No repositório:* [20-engenharia-de-software/07-versionamento](../20-engenharia-de-software/07-versionamento.md)

#### Character set

**PT:** conjunto de caracteres · **Categoria:** SQL  
Codificação do banco (AL32UTF8 é o padrão moderno) e do cliente. Com semântica BYTE, um caractere acentuado ocupa 2 bytes em AL32UTF8.

- *Onde aparece:* ORA-12899 com texto acentuado; NLS_CHARACTERSET em NLS_DATABASE_PARAMETERS; VARCHAR2(n CHAR).

- *Relacionados:* [NLS](#nls)

- *No repositório:* [01-fundamentos/03-tipos-de-dados](../01-fundamentos/03-tipos-de-dados.md) · [00-ambiente](../00-ambiente/README.md)

#### Chunk

**PT:** pedaço (fatia) · **Categoria:** Dados, ETL e analítico  
Faixa de linhas processada numa transação própria pelo DBMS_PARALLEL_EXECUTE.

- *Onde aparece:* Atualização de grande volume com retomada.

- *No repositório:* [19-automacao-e-dados/05-processamento-paralelo](../19-automacao-e-dados/05-processamento-paralelo.md)

#### Chunk / chunking

**PT:** trecho / fatiamento · **Categoria:** ia  
Divisão de documentos em trechos menores para indexar e recuperar; aqui, um trecho por seção ##.

- *Onde aparece:* RAG, busca vetorial e lexical.

- *Relacionados:* [RAG](#rag) · [BM25](#bm25) · [Embedding](#embedding)

- *No repositório:* [22-ia-aplicada/06-repositorio-como-base-de-conhecimento](../22-ia-aplicada/06-repositorio-como-base-de-conhecimento.md)

#### Clause

**PT:** cláusula · **Categoria:** SQL  
Parte de uma instrução SQL introduzida por palavra-chave: SELECT, FROM, WHERE, GROUP BY, HAVING, ORDER BY.

- *Relacionados:* [Statement](#statement) · [Predicate](#predicate)

- *No repositório:* [02-clausulas](../02-clausulas/README.md)

#### Client identifier

**PT:** identificador do cliente · **Categoria:** Rede e conexão  
Texto definido pela aplicação (DBMS_SESSION.SET_IDENTIFIER) dizendo qual usuário final está por trás da sessão.

- *Onde aparece:* Aparece em V$SESSION.CLIENT_IDENTIFIER e na auditoria unificada; sobrevive à devolução ao pool.

- *No repositório:* [17-conectividade/07-identidade-e-instrumentacao](../17-conectividade/07-identidade-e-instrumentacao.md)

#### Collection

**PT:** coleção · **Categoria:** PL/SQL  
Variável com vários elementos: associative array (INDEX BY), nested table, varray.

- *Relacionados:* [BULK COLLECT / FORALL](#bulk-collect--forall) · [Record](#record)

- *No repositório:* [09-plsql-avancado/07-colecoes](../09-plsql-avancado/07-colecoes.md)

#### Common user

**PT:** usuário comum · **Categoria:** Segurança  
Usuário criado no CDB$ROOT que existe em todos os PDBs; o nome exige prefixo C## (configurável). Usuário local existe só no seu PDB.

- *Relacionados:* [CDB / PDB](#cdb--pdb) · [User](#user)

- *No repositório:* [13-administracao/02-multitenant](../13-administracao/02-multitenant.md)

#### Compound trigger

**PT:** gatilho composto · **Categoria:** PL/SQL  
Trigger [11g+] com seções BEFORE/AFTER STATEMENT e BEFORE/AFTER EACH ROW num só objeto, com variáveis compartilhadas durante a instrução. Solução padrão para tabela mutante.

- *Relacionados:* [Mutating table](#mutating-table) · [Trigger](#trigger)

- *No repositório:* [09-plsql-avancado/05-tabela-mutante](../09-plsql-avancado/05-tabela-mutante.md)

#### Conditional compilation

**PT:** compilação condicional · **Categoria:** PL/SQL  
Diretivas $IF/$THEN/$END avaliadas na compilação, com flags (PLSQL_CCFLAGS) e constantes como DBMS_DB_VERSION.VERSION; permite código por versão ou instrumentação desligável.

- *Relacionados:* [PRAGMA](#pragma)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Connect descriptor

**PT:** descritor de conexão · **Categoria:** Rede e conexão  
Texto (DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=..)(PORT=..))(CONNECT_DATA=(SERVICE_NAME=..))) que diz onde e a que serviço conectar.

- *Relacionados:* [Net service name](#net-service-name) · [Easy Connect](#easy-connect)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Connection

**PT:** conexão · **Categoria:** Rede e conexão  
Canal de comunicação entre o cliente e o processo servidor do banco, estabelecido via listener.

- *Relacionados:* [Session](#session) · [Listener](#listener) · [Connection pool](#connection-pool)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Connection leak

**PT:** vazamento de conexão · **Categoria:** Rede e conexão  
Conexão emprestada do pool e nunca devolvida; esgota o pool e acumula sessões ociosas no banco.

- *Onde aparece:* Prevenção: try-with-resources / with; detector de vazamento do pool.

- *Relacionados:* [Connection pool](#connection-pool)

- *No repositório:* [17-conectividade/06-connection-pools](../17-conectividade/06-connection-pools.md)

#### Connection pool

**PT:** pool de conexões · **Categoria:** Rede e conexão  
Conjunto de conexões abertas reaproveitadas pela aplicação, evitando o custo de conectar a cada requisição. Exemplos: UCP, HikariCP, pool do python-oracledb e do node-oracledb.

- *Onde aparece:* Risco: estado de sessão (transação aberta, NLS, variáveis de package) vazando entre usos.

- *Relacionados:* [Session](#session) · [DRCP](#drcp) · [Package state](#package-state)

- *No repositório:* [17-conectividade](../17-conectividade/README.md) · [18-integracoes](../18-integracoes/README.md)

#### Connection storm

**PT:** tempestade de conexões · **Categoria:** Rede e conexão  
Rajada de logins simultâneos, típica de pools que crescem sob carga, que sobrecarrega o banco no pior momento.

- *Onde aparece:* Motivo para configurar o pool com mínimo igual ao máximo.

- *Relacionados:* [Connection pool](#connection-pool)

- *No repositório:* [17-conectividade/06-connection-pools](../17-conectividade/06-connection-pools.md)

#### Constraint

**PT:** restrição · **Categoria:** SQL  
Regra declarada na tabela e garantida pelo banco: NOT NULL, CHECK, UNIQUE, PRIMARY KEY, FOREIGN KEY.

- *Onde aparece:* Mensagens: 'unique constraint (X) violated' (ORA-00001), 'integrity constraint violated - parent key not found' (ORA-02291). Estados: ENABLE/DISABLE, VALIDATE/NOVALIDATE, DEFERRABLE.

- *Relacionados:* [Primary key](#primary-key) · [Foreign key](#foreign-key)

- *No repositório:* [07-ddl-e-objetos/02-constraints](../07-ddl-e-objetos/02-constraints.md) · [07-ddl-e-objetos/03-estados-de-constraint](../07-ddl-e-objetos/03-estados-de-constraint.md)

#### Context switch

**PT:** troca de contexto · **Categoria:** Performance  
Passagem de controle entre o motor PL/SQL e o motor SQL. Cada SQL dentro de laço linha a linha paga uma; lote e SQL único reduzem.

- *Relacionados:* [BULK COLLECT / FORALL](#bulk-collect--forall) · [Row-by-row processing](#row-by-row-processing)

- *No repositório:* [09-plsql-avancado/08-bulk-collect-forall](../09-plsql-avancado/08-bulk-collect-forall.md) · [11-performance/09-sql-lento-em-plsql](../11-performance/09-sql-lento-em-plsql.md)

#### Continuous integration

**PT:** integração contínua · **Sigla:** CI / CI/CD · **Categoria:** Engenharia de software  
Validar automaticamente cada alteração (compilar, testar, checar) num ambiente limpo; CD estende até a entrega/implantação.

- *Relacionados:* [Migration](#migration) · [utPLSQL](#utplsql)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md) · [testes](../testes/README.md)

#### Control file (SQL*Loader)

**PT:** arquivo de controle · **Categoria:** Dados, ETL e analítico  
Arquivo que descreve para o SQL*Loader o formato dos dados e o destino. Não confundir com o control file do banco.

- *Onde aparece:* sqlldr.

- *Relacionados:* [SQL*Loader](#sqlloader)

- *No repositório:* [19-automacao-e-dados/03-carga-de-arquivos](../19-automacao-e-dados/03-carga-de-arquivos.md)

#### Correlated subquery

**PT:** subconsulta correlacionada · **Categoria:** SQL  
Subconsulta que referencia colunas da consulta externa; conceitualmente executada por linha (o otimizador pode transformá-la em join).

- *Relacionados:* [Subquery](#subquery) · [Semi-join / anti-join](#semi-join--anti-join)

- *No repositório:* [05-consultas/05-subqueries](../05-consultas/05-subqueries.md)

#### CTE

**PT:** expressão de tabela comum · **Sigla:** Common Table Expression · **Categoria:** SQL  
Subconsulta nomeada na cláusula WITH; a documentação Oracle chama de 'subquery factoring'. Recursiva quando referencia a si mesma.

- *Exemplo:* `WITH ativos AS (SELECT ...) SELECT ... FROM ativos`

- *Relacionados:* [Inline view](#inline-view) · [Hierarchical query](#hierarchical-query)

- *No repositório:* [02-clausulas/08-with](../02-clausulas/08-with.md)

#### Cursor

**PT:** cursor · **Categoria:** PL/SQL  
No servidor, a área com um SQL compilado em execução e a posição de leitura. Em PL/SQL: implícito (SELECT INTO, DML), explícito (CURSOR c IS ...) ou de laço.

- *Onde aparece:* SQL%ROWCOUNT, %FOUND, %NOTFOUND, %ISOPEN; ORA-01000 (máximo de cursores abertos excedido).

- *Não confundir:* Cursor compartilhado (child cursor) do library cache, que guarda o plano.

- *Relacionados:* [REF CURSOR](#ref-cursor) · [Library cache](#library-cache)

- *No repositório:* [08-plsql-fundamentos/06-cursores-implicitos](../08-plsql-fundamentos/06-cursores-implicitos.md) · [08-plsql-fundamentos/07-cursores-explicitos](../08-plsql-fundamentos/07-cursores-explicitos.md) · [08-plsql-fundamentos/08-cursor-for-loop](../08-plsql-fundamentos/08-cursor-for-loop.md)

#### Cursor sharing

**PT:** compartilhamento de cursor · **Categoria:** Performance  
Reaproveitamento de um cursor por execuções do mesmo texto. O parâmetro CURSOR_SHARING=FORCE troca literais por binds como paliativo para aplicações sem bind.

- *Relacionados:* [Hard parse / soft parse](#hard-parse--soft-parse) · [Bind variable](#bind-variable)

- *No repositório:* [11-performance/07-bind-variables](../11-performance/07-bind-variables.md)


### D

#### Data dictionary

**PT:** dicionário de dados · **Categoria:** Arquitetura  
Tabelas e visões do próprio banco que descrevem os objetos: USER_ (seus), ALL_ (que você acessa), DBA_ (todos), CDB_ (todos os PDBs) e as dinâmicas V$/GV$.

- *Onde aparece:* A fonte de verdade sobre o que existe no banco, inclusive em sistemas sem documentação.

- *Exemplo:* `SELECT table_name FROM all_tables WHERE owner = 'VENDAS'`

- *Relacionados:* [Dynamic performance view](#dynamic-performance-view) · [Schema](#schema)

- *No repositório:* [10-dicionario-de-dados](../10-dicionario-de-dados/README.md) · [10-dicionario-de-dados/10-roteiro-de-descoberta](../10-dicionario-de-dados/10-roteiro-de-descoberta.md) · [playbooks/01-estrutura-desconhecida](../playbooks/01-estrutura-desconhecida.md)

#### Data Pump

**PT:** Data Pump (exportação lógica) · **Categoria:** Administração  
Exportação e importação lógicas executadas no servidor (expdp/impdp, DBMS_DATAPUMP), gravando em um DIRECTORY.

- *Onde aparece:* REMAP_SCHEMA, CONTENT=METADATA_ONLY, ORA-39001/ORA-39087 por diretório inválido.

- *Relacionados:* [Directory object](#directory-object) · [RMAN](#rman)

- *No repositório:* [13-administracao/10-data-pump](../13-administracao/10-data-pump.md)

#### Data warehouse

**PT:** armazém de dados · **Sigla:** DW · **Categoria:** Dados, ETL e analítico  
Base analítica integrada, histórica e orientada a assunto, alimentada por cargas a partir dos sistemas transacionais.

- *Relacionados:* [OLTP / OLAP](#oltp--olap) · [Star schema](#star-schema) · [ETL / ELT](#etl--elt)

- *No repositório:* [14-sgbds/04-oltp-olap-e-data-warehouse](../14-sgbds/04-oltp-olap-e-data-warehouse.md)

#### Database

**PT:** banco de dados · **Categoria:** Arquitetura  
Os arquivos físicos: datafiles, control files e online redo logs. No multitenant, a palavra também designa cada PDB.

- *Onde aparece:* V$DATABASE; 'open the database'.

- *Não confundir:* Instance (memória e processos) e schema (objetos de um usuário).

- *Relacionados:* [Instance](#instance) · [Datafile](#datafile) · [CDB / PDB](#cdb--pdb)

- *No repositório:* [01-fundamentos/02-instancia-banco-schema](../01-fundamentos/02-instancia-banco-schema.md)

#### Database link

**PT:** link de banco de dados · **Categoria:** Rede e conexão  
Objeto que permite a um banco consultar ou alterar outro (tabela@link). Pode ter usuário fixo, ser de usuário conectado ou público; transações em vários bancos usam two-phase commit.

- *Onde aparece:* ORA-02019 (link não encontrado), ORA-02063 (erro vindo do remoto).

- *Relacionados:* [Two-phase commit](#two-phase-commit)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Datafile

**PT:** arquivo de dados · **Categoria:** Arquitetura  
Arquivo físico do sistema operacional (ou ASM) que pertence a uma tablespace.

- *Onde aparece:* DBA_DATA_FILES, AUTOEXTEND.

- *Relacionados:* [Tablespace](#tablespace) · [Database](#database)

- *No repositório:* [13-administracao/05-tablespaces-e-cotas](../13-administracao/05-tablespaces-e-cotas.md)

#### DDL / DML / DCL / TCL

**PT:** linguagens de definição / manipulação / controle / transação · **Sigla:** Data Definition / Data Manipulation / Data Control / Transaction Control Language · **Categoria:** SQL  
Categorias de comando: DDL (CREATE, ALTER, DROP, TRUNCATE), DML (SELECT, INSERT, UPDATE, DELETE, MERGE), DCL (GRANT, REVOKE), TCL (COMMIT, ROLLBACK, SAVEPOINT).

- *Onde aparece:* No Oracle, toda DDL faz commit implícito antes e depois.

- *Relacionados:* [Implicit commit](#implicit-commit)

- *No repositório:* [01-fundamentos/10-categorias-de-comando](../01-fundamentos/10-categorias-de-comando.md)

#### DDL_LOCK_TIMEOUT

**PT:** tempo de espera de trava para DDL · **Categoria:** Transação e concorrência  
Parâmetro de sessão [11g+]: segundos que uma DDL espera por trava antes de falhar com ORA-00054

- *Onde aparece:* ALTER TABLE em tabela movimentada durante implantação

- *No repositório:* [20-engenharia-de-software/09-implantacao-e-rollback](../20-engenharia-de-software/09-implantacao-e-rollback.md)

#### Dead connection detection

**PT:** detecção de conexão morta · **Sigla:** DCD · **Categoria:** Rede e conexão  
Sondagem periódica das conexões (SQLNET.EXPIRE_TIME) para descobrir clientes mortos e manter viva conexão ociosa diante de firewall.

- *Onde aparece:* Remédio para ORA-03113/ORA-03135 após longos períodos ociosos.

- *Relacionados:* [Connection pool](#connection-pool)

- *No repositório:* [17-conectividade/04-sqlnet-e-seguranca-de-rede](../17-conectividade/04-sqlnet-e-seguranca-de-rede.md)

#### Deadlock

**PT:** impasse · **Categoria:** Transação e concorrência  
Duas sessões esperando uma pela outra. O Oracle detecta, desfaz a INSTRUÇÃO de uma (ORA-00060) e grava trace; a transação dela continua aberta.

- *Onde aparece:* Evitar travando recursos sempre na mesma ordem.

- *Relacionados:* [Lock](#lock) · [Blocking session](#blocking-session)

- *No repositório:* [06-dml-e-transacoes/08-locks](../06-dml-e-transacoes/08-locks.md) · [16-mini-projetos/01-estoque](../16-mini-projetos/01-estoque/README.md)

#### Dedicated server / shared server

**PT:** servidor dedicado / compartilhado · **Categoria:** Rede e conexão  
Dedicated: um processo servidor por sessão (o padrão). Shared server: poucos processos atendem muitas sessões via dispatchers.

- *Relacionados:* [DRCP](#drcp) · [Session](#session)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Dependency

**PT:** dependência · **Categoria:** PL/SQL  
Relação entre objetos registrada em USER_DEPENDENCIES; alterar um objeto invalida os dependentes, recompilados na próxima chamada (ou por UTL_RECOMP).

- *Onde aparece:* Status INVALID em USER_OBJECTS; ORA-04063, ORA-06508.

- *Relacionados:* [Package](#package) · [Invalid object](#invalid-object)

- *No repositório:* [09-plsql-avancado/15-dependencias](../09-plsql-avancado/15-dependencias.md) · [10-dicionario-de-dados/06-dependencias](../10-dicionario-de-dados/06-dependencias.md)

#### DETERMINISTIC

**PT:** determinística · **Categoria:** PL/SQL  
Declara que a function devolve sempre o mesmo resultado para a mesma entrada; exigido para usar a function em índice baseado em função. O Oracle confia na declaração e não a verifica.

- *Relacionados:* [Function-based index](#function-based-index) · [Result cache](#result-cache)

- *No repositório:* [09-plsql-avancado/02-functions](../09-plsql-avancado/02-functions.md)

#### Direct-path insert

**PT:** inserção em caminho direto · **Categoria:** Dados, ETL e analítico  
INSERT /*+ APPEND */ (ou SQL*Loader DIRECT) que grava blocos novos acima da HWM sem passar pelo buffer cache; trava a tabela até o commit e a sessão não lê a tabela antes dele (ORA-12838).

- *Relacionados:* [High water mark](#high-water-mark) · [Staging table](#staging-table)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Directory object

**PT:** objeto diretório · **Categoria:** Administração  
Objeto (CREATE DIRECTORY) que aponta para uma pasta do SERVIDOR do banco, com privilégios READ/WRITE; usado por UTL_FILE, external tables e Data Pump.

- *Não confundir:* Não é pasta da máquina do cliente.

- *Relacionados:* [External table](#external-table) · [Data Pump](#data-pump)

- *No repositório:* [15-casos-de-uso/10-exportar-csv](../15-casos-de-uso/10-exportar-csv.md) · [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### DML error logging

**PT:** registro de erros de DML · **Categoria:** Dados, ETL e analítico  
Cláusula LOG ERRORS INTO tabela que desvia as linhas com erro para uma tabela (criada por DBMS_ERRLOG) em vez de falhar a instrução inteira.

- *Relacionados:* [Staging table](#staging-table) · [Bulk binding](#bulk-binding)

- *No repositório:* [06-dml-e-transacoes/10-dml-error-logging](../06-dml-e-transacoes/10-dml-error-logging.md)

#### DRCP

**PT:** pool de conexões residente no banco · **Sigla:** Database Resident Connection Pooling · **Categoria:** Rede e conexão  
Pool de processos servidores mantido pelo próprio banco e compartilhado entre clientes, útil para muitas aplicações sem pool próprio (PHP, scripts).

- *Relacionados:* [Connection pool](#connection-pool) · [Dedicated server / shared server](#dedicated-server--shared-server)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### DRIVING_SITE

**PT:** DRIVING_SITE (hint de site executor) · **Categoria:** Performance  
Hint que pede para a consulta distribuída ser executada no banco da tabela indicada, evitando trazer a tabela grande pela rede.

- *Onde aparece:* Join entre tabela local pequena e remota grande via database link.

- *Relacionados:* [Database link](#database-link) · [Hint](#hint)

- *No repositório:* [17-conectividade/08-database-links](../17-conectividade/08-database-links.md)

#### DUAL

**PT:** DUAL · **Categoria:** SQL  
Tabela de uma linha e uma coluna do SYS, usada para SELECT de expressão. Desde o 23ai, SELECT sem FROM é aceito.

- *Relacionados:* [Pseudocolumn](#pseudocolumn)

- *No repositório:* [01-fundamentos/05-dual](../01-fundamentos/05-dual.md)

#### Duplicate

**PT:** duplicidade · **Categoria:** Dados, ETL e analítico  
Duas ou mais linhas representando a mesma entidade pela chave de negócio. Detecta-se com GROUP BY ... HAVING COUNT(*) > 1 ou ROW_NUMBER particionado.

- *Relacionados:* [Natural key / surrogate key](#natural-key--surrogate-key) · [Orphan record](#orphan-record)

- *No repositório:* [05-consultas/08-duplicidades](../05-consultas/08-duplicidades.md) · [playbooks/06-duplicidades-e-orfaos](../playbooks/06-duplicidades-e-orfaos.md)

#### Dynamic performance view

**PT:** visão dinâmica de desempenho · **Categoria:** Arquitetura  
Visões V$ (e GV$ em RAC) que mostram o estado corrente da instância: sessões, SQL em cache, esperas, travas. Não são persistentes.

- *Onde aparece:* V$SESSION, V$SQL, V$LOCK. Exigem SELECT_CATALOG_ROLE ou SELECT ANY DICTIONARY.

- *Não confundir:* AWR guarda histórico (e exige licença do Diagnostics Pack); V$ é o agora.

- *Relacionados:* [Data dictionary](#data-dictionary) · [AWR / ASH](#awr--ash)

- *No repositório:* [10-dicionario-de-dados/09-visoes-v](../10-dicionario-de-dados/09-visoes-v.md)

#### Dynamic service registration

**PT:** registro dinâmico de serviços · **Categoria:** Rede e conexão  
Anúncio automático dos serviços da instância ao listener, feito pelo processo LREG (12c+; antes, PMON).

- *Onde aparece:* Serviço registrado aparece como READY em lsnrctl status; registro estático aparece como UNKNOWN.

- *Relacionados:* [Listener](#listener)

- *No repositório:* [17-conectividade/03-listener-e-servicos](../17-conectividade/03-listener-e-servicos.md)

#### Dynamic SQL

**PT:** SQL dinâmico · **Categoria:** PL/SQL  
SQL montado em tempo de execução: EXECUTE IMMEDIATE, OPEN ... FOR texto, DBMS_SQL. Use bind para valores e DBMS_ASSERT para nomes.

- *Onde aparece:* Risco de injeção de SQL quando valores são concatenados.

- *Relacionados:* [SQL injection](#sql-injection) · [Bind variable](#bind-variable)

- *No repositório:* [09-plsql-avancado/09-sql-dinamico](../09-plsql-avancado/09-sql-dinamico.md)


### E

#### Easy Connect

**PT:** Easy Connect (EZConnect) · **Categoria:** Rede e conexão  
Sintaxe de conexão sem tnsnames.ora: host:porta/serviço. Easy Connect Plus [19c] acrescenta protocolo, vários hosts e parâmetros (?param=valor).

- *Exemplo:* `sqlplus estudo@//localhost:1521/FREEPDB1`

- *Relacionados:* [Net service name](#net-service-name) · [Connect descriptor](#connect-descriptor)

- *No repositório:* [17-conectividade](../17-conectividade/README.md) · [12-sqlplus-sqlcl/01-conexao](../12-sqlplus-sqlcl/01-conexao.md)

#### Easy Connect Plus

**PT:** Easy Connect Plus · **Sigla:** EZCONNECT · **Categoria:** Rede e conexão  
Sintaxe de conexão na própria string, sem tnsnames.ora; no 19c ganhou protocolo, vários hosts e parâmetros ?chave=valor.

- *Onde aparece:* tcp://host1,host2:1521/servico?connect_timeout=10&retry_count=3

- *Relacionados:* [Naming method](#naming-method)

- *No repositório:* [17-conectividade/02-metodos-de-nomeacao](../17-conectividade/02-metodos-de-nomeacao.md)

#### Edition-Based Redefinition

**PT:** redefinição baseada em edições · **Sigla:** EBR · **Categoria:** Engenharia de software  
Mecanismo [11gR2+] para ter versões de código PL/SQL e views convivendo (edições), permitindo implantar sem parar a aplicação.

- *Relacionados:* [Dependency](#dependency)

- *No repositório:* [09-plsql-avancado/15-dependencias](../09-plsql-avancado/15-dependencias.md) · [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Embedding

**PT:** embedding, vetor de representação · **Categoria:** ia  
Vetor de números que um modelo gera a partir de um texto ou imagem; conteúdos de significado parecido geram vetores próximos.

- *Onde aparece:* AI Vector Search [23ai+], RAG, coluna VECTOR.

- *Não confundir:* Os vetores de modelos diferentes não são comparáveis entre si.

- *Relacionados:* [Vector search](#vector-search) · [RAG](#rag) · [LLM (Large Language Model)](#llm-large-language-model)

- *No repositório:* [22-ia-aplicada/05-busca-vetorial](../22-ia-aplicada/05-busca-vetorial.md)

#### End-to-end metrics

**PT:** métricas de ponta a ponta · **Categoria:** Rede e conexão  
Campos MODULE, ACTION, CLIENT_INFO e CLIENT_IDENTIFIER enviados pelo driver junto com a próxima chamada.

- *Onde aparece:* JDBC: setClientInfo com chaves OCSID.*; python-oracledb: conn.module, conn.action...

- *Relacionados:* [Client identifier](#client-identifier)

- *No repositório:* [17-conectividade/07-identidade-e-instrumentacao](../17-conectividade/07-identidade-e-instrumentacao.md)

#### Enqueue

**PT:** enfileiramento (trava com fila) · **Categoria:** Transação e concorrência  
Mecanismo de trava com fila de espera; aparece nos eventos de espera como 'enq: TX - ...', 'enq: TM - contention'.

- *Não confundir:* Latch/mutex: travas leves de memória, sem fila, para estruturas internas.

- *Relacionados:* [Lock](#lock) · [Wait event](#wait-event) · [Latch](#latch)

- *No repositório:* [13-administracao/07-locks-e-bloqueios](../13-administracao/07-locks-e-bloqueios.md)

#### Error stack / backtrace

**PT:** pilha de erros / rastro de chamadas · **Categoria:** PL/SQL  
Stack: a lista de erros encadeados (FORMAT_ERROR_STACK). Backtrace: as linhas por onde o erro passou até ser tratado (FORMAT_ERROR_BACKTRACE). Call stack: quem chamou quem agora (FORMAT_CALL_STACK, UTL_CALL_STACK [12c+]).

- *Onde aparece:* Linhas ORA-06512: at "DONO.OBJETO", line N.

- *Relacionados:* [Exception](#exception)

- *No repositório:* [09-plsql-avancado/13-rastreamento-de-erro](../09-plsql-avancado/13-rastreamento-de-erro.md) · [playbooks/07-erro-procedure-trigger-job](../playbooks/07-erro-procedure-trigger-job.md)

#### ETL / ELT

**PT:** extrair, transformar, carregar / extrair, carregar, transformar · **Sigla:** Extract, Transform, Load · **Categoria:** Dados, ETL e analítico  
ETL: transformar fora do banco de destino e carregar pronto. ELT: carregar bruto (staging) e transformar com SQL dentro do banco.

- *Relacionados:* [Staging table](#staging-table) · [Watermark](#watermark) · [Idempotency](#idempotency)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md) · [15-casos-de-uso/07-carga-incremental-merge](../15-casos-de-uso/07-carga-incremental-merge.md)

#### Exception

**PT:** exceção · **Categoria:** PL/SQL  
Erro em PL/SQL: pré-definida (NO_DATA_FOUND, TOO_MANY_ROWS, DUP_VAL_ON_INDEX), associada a um código com PRAGMA EXCEPTION_INIT, ou de aplicação via RAISE_APPLICATION_ERROR (-20000 a -20999).

- *Onde aparece:* WHEN OTHERS sem RAISE esconde erro (aviso PLW-06009).

- *Relacionados:* [Error stack / backtrace](#error-stack--backtrace) · [Statement-level rollback](#statement-level-rollback)

- *No repositório:* [08-plsql-fundamentos/09-excecoes](../08-plsql-fundamentos/09-excecoes.md) · [08-plsql-fundamentos/10-raise-e-sqlerrm](../08-plsql-fundamentos/10-raise-e-sqlerrm.md) · [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Exchange partition

**PT:** troca de partição · **Categoria:** Dados, ETL e analítico  
ALTER TABLE ... EXCHANGE PARTITION troca, só no dicionário, o segmento de uma partição pelo de uma tabela comum: carga de um período inteiro quase instantânea.

- *Relacionados:* [Partitioning](#partitioning) · [Staging table](#staging-table)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Execution plan

**PT:** plano de execução · **Categoria:** Performance  
Árvore de operações (row sources) que executa um SQL: acessos, joins, ordenações. EXPLAIN PLAN mostra o estimado; DBMS_XPLAN.DISPLAY_CURSOR, o usado.

- *Onde aparece:* Colunas E-Rows (estimadas) e A-Rows (reais) com ALLSTATS LAST.

- *Relacionados:* [Optimizer](#optimizer) · [Row source](#row-source) · [Cardinality](#cardinality)

- *No repositório:* [11-performance/02-explain-plan](../11-performance/02-explain-plan.md) · [11-performance/03-display-cursor](../11-performance/03-display-cursor.md) · [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md)

#### Expand and contract

**PT:** expandir e contrair · **Categoria:** Engenharia de software  
Mudança de estrutura em duas implantações: cria a nova ao lado da antiga, migra os leitores, só depois remove a antiga

- *Onde aparece:* Torna reversível uma mudança que sozinha não teria rollback (DROP COLUMN, troca de tipo)

- *No repositório:* [20-engenharia-de-software/09-implantacao-e-rollback](../20-engenharia-de-software/09-implantacao-e-rollback.md)

#### External table

**PT:** tabela externa · **Categoria:** Dados, ETL e analítico  
Tabela somente leitura cujos dados estão num arquivo do servidor (ORGANIZATION EXTERNAL, driver ORACLE_LOADER ou ORACLE_DATAPUMP), consultável com SQL.

- *Relacionados:* [Directory object](#directory-object) · [SQL*Loader](#sqlloader)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)


### F

#### Fact / dimension

**PT:** fato / dimensão · **Categoria:** Dados, ETL e analítico  
Fato: tabela de medidas de eventos (vendas, movimentos). Dimensão: tabela de contexto para filtrar e agrupar.

- *Relacionados:* [Star schema](#star-schema) · [Grain](#grain)

- *No repositório:* [14-sgbds/04-oltp-olap-e-data-warehouse](../14-sgbds/04-oltp-olap-e-data-warehouse.md)

#### Fetch across commit

**PT:** fetch através de commit · **Categoria:** Transação e concorrência  
COMMIT dentro do laço de um cursor ainda aberto; aumenta o risco de ORA-01555 e quebra a atomicidade do processo.

- *Relacionados:* [Snapshot too old](#snapshot-too-old) · [Cursor](#cursor)

- *No repositório:* [15-casos-de-uso/11-processamento-em-lote](../15-casos-de-uso/11-processamento-em-lote.md)

#### Fetch size

**PT:** tamanho do lote de leitura · **Categoria:** Integração  
Quantas linhas o driver traz por round-trip (arraysize no SQL*Plus e python-oracledb, setFetchSize no JDBC — padrão 10 no JDBC Oracle).

- *Relacionados:* [Round-trip](#round-trip)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Final blocking session

**PT:** sessão bloqueadora final (topo da cadeia) · **Categoria:** Transação e concorrência  
Coluna FINAL_BLOCKING_SESSION de V$SESSION: a sessão no topo de uma cadeia de espera, a que não espera ninguém e segura o recurso.

- *Onde aparece:* Diagnóstico de bloqueio em cadeia; é ela que precisa de COMMIT/ROLLBACK ou ser encerrada.

- *Relacionados:* [Lock](#lock) · [Blocking session](#blocking-session)

- *No repositório:* [kit/sql/11-sessoes-e-bloqueios.sql](../kit/sql/11-sessoes-e-bloqueios.sql)

#### Fine-grained auditing

**PT:** auditoria de granularidade fina · **Sigla:** FGA · **Categoria:** Segurança  
Auditoria condicionada a colunas e condições (DBMS_FGA.ADD_POLICY): registrar só quem leu o salário, por exemplo.

- *Relacionados:* [Unified auditing](#unified-auditing)

- *No repositório:* [13-administracao/12-auditoria](../13-administracao/12-auditoria.md)

#### Flashback

**PT:** flashback (volta no tempo) · **Categoria:** Administração  
Família de recursos que usam undo (ou logs de flashback) para ver ou restaurar estado anterior: AS OF TIMESTAMP/SCN, VERSIONS BETWEEN, FLASHBACK TABLE, FLASHBACK DROP (lixeira), FLASHBACK DATABASE.

- *Onde aparece:* ORA-01466 (definição da tabela mudou), ORA-08180/ORA-01555 (undo não existe mais).

- *Relacionados:* [Redo / undo](#redo--undo) · [SCN](#scn) · [Recycle bin](#recycle-bin)

- *No repositório:* [02-clausulas/13-sample-e-flashback-query](../02-clausulas/13-sample-e-flashback-query.md) · [13-administracao/09-flashback](../13-administracao/09-flashback.md)

#### Flashback Version Query

**PT:** consulta de versões (flashback) · **Categoria:** Administração  
SELECT ... VERSIONS BETWEEN que devolve as versões de uma linha ainda presentes no undo, com operação, instante e XID.

- *Onde aparece:* Descobrir o que e quando mudou sem auditoria ligada; não informa o usuário.

- *No repositório:* [playbooks/10-usuarios-e-permissoes](../playbooks/10-usuarios-e-permissoes.md)

#### Force matching signature

**PT:** assinatura com literais normalizados · **Categoria:** Performance  
Coluna de V$SQL/V$SQLAREA que identifica SQLs iguais a menos dos literais; muitos cursores com a mesma assinatura indicam falta de bind variable.

- *Onde aparece:* Diagnóstico de excesso de hard parse.

- *Relacionados:* [Bind variable](#bind-variable)

- *No repositório:* [kit/sql/13-sql-mais-caros.sql](../kit/sql/13-sql-mais-caros.sql)

#### Foreign key

**PT:** chave estrangeira · **Sigla:** FK · **Categoria:** SQL  
Restrição que exige que o valor exista na chave da tabela pai. O Oracle NÃO cria índice na coluna da FK; sem ele, DML no pai trava a filha inteira e o join fica caro.

- *Onde aparece:* ORA-02291 (pai não existe), ORA-02292 (filho existe); ON DELETE CASCADE / SET NULL.

- *Relacionados:* [Constraint](#constraint) · [Primary key](#primary-key) · [Orphan record](#orphan-record)

- *No repositório:* [07-ddl-e-objetos/02-constraints](../07-ddl-e-objetos/02-constraints.md) · [10-dicionario-de-dados/03-constraints-e-chaves](../10-dicionario-de-dados/03-constraints-e-chaves.md)

#### Format model

**PT:** máscara de formato · **Categoria:** SQL  
Texto que descreve o formato em TO_CHAR, TO_DATE e TO_NUMBER: 'DD/MM/YYYY HH24:MI', 'FM999G990D00'.

- *Onde aparece:* A documentação usa 'format model'; ferramentas falam em 'format mask'.

- *Relacionados:* [NLS](#nls) · [Implicit conversion](#implicit-conversion)

- *No repositório:* [referencias/03-mascaras-de-formato](../referencias/03-mascaras-de-formato.md) · [04-funcoes/04-conversao](../04-funcoes/04-conversao.md)

#### Full table scan

**PT:** varredura completa da tabela · **Categoria:** Performance  
Leitura de todos os blocos da tabela até a HWM, em leituras multibloco. Não é sempre ruim: para uma fração grande das linhas é mais barato que índice.

- *Onde aparece:* TABLE ACCESS FULL no plano.

- *Relacionados:* [Index](#index) · [High water mark](#high-water-mark)

- *No repositório:* [11-performance/06-quando-o-indice-e-usado](../11-performance/06-quando-o-indice-e-usado.md)

#### Function-based index

**PT:** índice baseado em função · **Categoria:** Performance  
Índice sobre uma expressão, usado quando o WHERE tem a mesma expressão: UPPER(nome), TRUNC(data). Também a base do 'índice único parcial' com CASE.

- *Relacionados:* [Index](#index) · [Virtual column](#virtual-column)

- *No repositório:* [07-ddl-e-objetos/04-indices](../07-ddl-e-objetos/04-indices.md)


### G

#### Git hook (pre-commit)

**PT:** gancho do Git (pré-commit) · **Categoria:** Ferramentas  
Script que o Git roda antes de registrar um commit e que pode bloqueá-lo; local de cada clone, pulável com --no-verify.

- *Onde aparece:* Impedir senha e IP em scripts de banco.

- *No repositório:* [21-ferramentas/05-git-no-dia-a-dia](../21-ferramentas/05-git-no-dia-a-dia.md)

#### Global temporary table

**PT:** tabela temporária global · **Sigla:** GTT · **Categoria:** SQL  
Tabela de estrutura permanente com dados privados por sessão (ON COMMIT PRESERVE ROWS) ou por transação (DELETE ROWS). Private temporary table [18c+] é efêmera também na estrutura.

- *Relacionados:* [Staging table](#staging-table)

- *No repositório:* [07-ddl-e-objetos/10-tabelas-temporarias](../07-ddl-e-objetos/10-tabelas-temporarias.md)

#### Grain

**PT:** grão · **Categoria:** Dados, ETL e analítico  
O que uma linha da tabela fato representa (um item de pedido, um pedido, um dia por produto). Misturar grãos gera totais duplicados.

- *Relacionados:* [Fact / dimension](#fact--dimension)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)


### H

#### Hallucination

**PT:** alucinação · **Categoria:** ia  
Saída de um LLM que parece correta mas é inventada: função, parâmetro, coluna ou referência que não existe.

- *Onde aparece:* SQL gerado por IA; defesa: compilar em teste e conferir na documentação.

- *Relacionados:* [LLM (Large Language Model)](#llm-large-language-model)

- *No repositório:* [22-ia-aplicada/01-panorama](../22-ia-aplicada/01-panorama.md) · [22-ia-aplicada/03-fluxo-verificavel-e-prompts](../22-ia-aplicada/03-fluxo-verificavel-e-prompts.md)

#### Hard parse / soft parse

**PT:** análise completa / reaproveitada · **Categoria:** Performance  
Hard parse: compilar o SQL e gerar plano do zero (caro, serializa recursos da shared pool). Soft parse: achar o cursor já compilado no library cache.

- *Onde aparece:* SQL com literais diferentes a cada execução força hard parse.

- *Relacionados:* [Bind variable](#bind-variable) · [Library cache](#library-cache) · [Cursor sharing](#cursor-sharing)

- *No repositório:* [11-performance/01-como-o-oracle-executa](../11-performance/01-como-o-oracle-executa.md) · [11-performance/07-bind-variables](../11-performance/07-bind-variables.md)

#### Hierarchical profiler

**PT:** profiler hierárquico · **Categoria:** Performance  
DBMS_HPROF: mede tempo por subprograma e por SQL, com árvore de chamadas; em tabelas desde o 18c

- *Onde aparece:* Achar onde o tempo vai num processo PL/SQL; exige EXECUTE concedido por SYS

- *No repositório:* [20-engenharia-de-software/04-debugging](../20-engenharia-de-software/04-debugging.md)

#### Hierarchical query

**PT:** consulta hierárquica · **Categoria:** SQL  
Consulta que percorre relação pai-filho: CONNECT BY (sintaxe Oracle) ou WITH recursivo (padrão SQL).

- *Onde aparece:* LEVEL, SYS_CONNECT_BY_PATH, CONNECT_BY_ISLEAF, NOCYCLE; ORA-01436 em ciclo.

- *Relacionados:* [CTE](#cte) · [Pseudocolumn](#pseudocolumn)

- *No repositório:* [02-clausulas/09-connect-by](../02-clausulas/09-connect-by.md) · [02-clausulas/08-with](../02-clausulas/08-with.md)

#### High water mark

**PT:** marca d'água alta · **Sigla:** HWM · **Categoria:** Performance  
Limite até onde o segmento já teve blocos formatados. Full scan lê até ela, mesmo que as linhas tenham sido apagadas.

- *Onde aparece:* DELETE não baixa a HWM; TRUNCATE e ALTER TABLE ... SHRINK SPACE / MOVE baixam.

- *Relacionados:* [Full table scan](#full-table-scan) · [Segment / extent](#segment--extent)

- *No repositório:* [06-dml-e-transacoes/04-delete-truncate](../06-dml-e-transacoes/04-delete-truncate.md)

#### Hint

**PT:** dica (hint) · **Categoria:** Performance  
Comentário /*+ ... */ que orienta o otimizador (INDEX, LEADING, USE_NL, PARALLEL, GATHER_PLAN_STATISTICS). Ignorado em silêncio se a sintaxe estiver errada.

- *Não confundir:* Correção definitiva: estatística certa, índice certo ou SQL Plan Baseline costumam ser melhores que hint espalhado no código.

- *Relacionados:* [Optimizer](#optimizer) · [SQL plan baseline](#sql-plan-baseline)

- *No repositório:* [11-performance/08-hints](../11-performance/08-hints.md)

#### Histogram

**PT:** histograma · **Categoria:** Performance  
Estatística da distribuição dos valores de uma coluna, para dados desbalanceados (frequency, top-frequency, hybrid, height-balanced).

- *Relacionados:* [Statistics](#statistics) · [Bind peeking](#bind-peeking)

- *No repositório:* [11-performance/05-estatisticas](../11-performance/05-estatisticas.md)


### I

#### Idempotency

**PT:** idempotência · **Categoria:** Integração  
Propriedade de uma operação que pode ser repetida sem efeito adicional. Essencial em carga reprocessável, retentativa de integração e implantação.

- *Exemplo:* `MERGE em vez de INSERT; chave de deduplicação na mensagem recebida.`

- *Relacionados:* [MERGE](#merge) · [Outbox pattern](#outbox-pattern) · [Watermark](#watermark)

- *No repositório:* [15-casos-de-uso/07-carga-incremental-merge](../15-casos-de-uso/07-carga-incremental-merge.md) · [18-integracoes](../18-integracoes/README.md)

#### Identity column

**PT:** coluna identity · **Categoria:** SQL · **Versão:** 12c+  
Coluna numerada automaticamente [12c+]: GENERATED ALWAYS | BY DEFAULT [ON NULL] AS IDENTITY. Usa uma sequence interna (ISEQ$$_...).

- *Relacionados:* [Sequence](#sequence)

- *No repositório:* [07-ddl-e-objetos/07-sequences-e-identity](../07-ddl-e-objetos/07-sequences-e-identity.md)

#### Implicit commit

**PT:** commit implícito · **Categoria:** Transação e concorrência  
COMMIT feito pelo Oracle antes e depois de toda DDL (e de alguns comandos como GRANT). Também ao sair normalmente do SQL*Plus (EXITCOMMIT ON, o padrão).

- *Relacionados:* [DDL / DML / DCL / TCL](#ddl--dml--dcl--tcl) · [Transaction](#transaction)

- *No repositório:* [06-dml-e-transacoes/06-transacoes](../06-dml-e-transacoes/06-transacoes.md) · [14-sgbds/10-transacoes-e-ddl](../14-sgbds/10-transacoes-e-ddl.md)

#### Implicit conversion

**PT:** conversão implícita · **Categoria:** SQL  
Conversão de tipo feita pelo Oracle sem pedido, ao comparar ou atribuir tipos diferentes. Comparar coluna texto com número converte a COLUNA, impedindo o índice e gerando ORA-01722 com dado não numérico.

- *Onde aparece:* Plano mostra 'filter(TO_NUMBER("DOCUMENTO")=123)'.

- *Relacionados:* [Predicate](#predicate) · [Index](#index)

- *No repositório:* [03-expressoes-e-condicoes/06-conversao-implicita](../03-expressoes-e-condicoes/06-conversao-implicita.md) · [11-performance/06-quando-o-indice-e-usado](../11-performance/06-quando-o-indice-e-usado.md)

#### In-doubt transaction

**PT:** transação em dúvida · **Categoria:** Transação e concorrência  
Transação distribuída que preparou mas não recebeu a decisão final por falha de rede ou banco.

- *Onde aparece:* Linhas ficam travadas (ORA-01591); o RECO resolve ao reconectar ou o DBA força.

- *Relacionados:* [Two-phase commit](#two-phase-commit)

- *No repositório:* [17-conectividade/08-database-links](../17-conectividade/08-database-links.md)

#### Inbox

**PT:** tabela de entrada · **Categoria:** Integração  
Tabela onde mensagens recebidas são gravadas brutas, com a chave da mensagem única, antes do processamento.

- *Onde aparece:* Torna o consumidor idempotente e permite reprocessar.

- *Relacionados:* [Outbox pattern](#outbox-pattern) · [Webhook](#webhook)

- *No repositório:* [18-integracoes/09-padroes-de-integracao](../18-integracoes/09-padroes-de-integracao.md)

#### Index

**PT:** índice · **Categoria:** Performance  
Estrutura auxiliar ordenada que localiza linhas sem ler a tabela inteira: B-tree (padrão), bitmap, baseado em função, composto, único.

- *Onde aparece:* INDEX RANGE SCAN, INDEX UNIQUE SCAN, INDEX FAST FULL SCAN no plano; USER_INDEXES, USER_IND_COLUMNS.

- *Não confundir:* Ter índice não garante usá-lo: o otimizador escolhe pelo custo.

- *Relacionados:* [Function-based index](#function-based-index) · [Full table scan](#full-table-scan) · [Selectivity](#selectivity)

- *No repositório:* [07-ddl-e-objetos/04-indices](../07-ddl-e-objetos/04-indices.md) · [11-performance/06-quando-o-indice-e-usado](../11-performance/06-quando-o-indice-e-usado.md)

#### Injected clock

**PT:** relógio injetado · **Categoria:** Engenharia de software  
Parâmetro de data com DEFAULT SYSDATE: produção não passa nada, o teste passa uma data fixa

- *Onde aparece:* Testes determinísticos de regras que dependem da data

- *Relacionados:* [utPLSQL](#utplsql)

- *No repositório:* [20-engenharia-de-software/05-testes](../20-engenharia-de-software/05-testes.md)

#### Inline view

**PT:** view em linha · **Categoria:** SQL  
Subconsulta no FROM, tratada como tabela durante a consulta.

- *Relacionados:* [Subquery](#subquery) · [CTE](#cte) · [Lateral / APPLY](#lateral--apply)

- *No repositório:* [05-consultas/05-subqueries](../05-consultas/05-subqueries.md)

#### Instance

**PT:** instância · **Categoria:** Arquitetura  
Conjunto de processos de fundo e memória (SGA) que dá acesso a um banco. Sobe e desce; o banco são os arquivos que ficam.

- *Onde aparece:* STARTUP/SHUTDOWN, V$INSTANCE, RAC (várias instâncias para um banco).

- *Não confundir:* Database: os arquivos em disco. Em RAC há várias instâncias para um só banco.

- *Relacionados:* [Database](#database) · [SGA](#sga) · [Background process](#background-process)

- *No repositório:* [01-fundamentos/02-instancia-banco-schema](../01-fundamentos/02-instancia-banco-schema.md) · [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Instant Client

**PT:** Instant Client · **Categoria:** Integração  
Distribuição leve e gratuita das bibliotecas cliente Oracle (OCI) e ferramentas (sqlplus, sqlldr, expdp), sem instalação completa.

- *Relacionados:* [Thin / thick driver](#thin--thick-driver)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Instrumentation

**PT:** instrumentação · **Categoria:** Engenharia de software  
Código que registra o que o programa está fazendo (módulo e ação da sessão, log com nível, tempos), para diagnosticar sem depurar.

- *Relacionados:* [Session](#session) · [Error stack / backtrace](#error-stack--backtrace)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md) · [16-mini-projetos/04-log-e-auditoria](../16-mini-projetos/04-log-e-auditoria/README.md)

#### Intercompany transaction

**PT:** operação entre empresas · **Categoria:** Dados, ETL e analítico  
Operação entre empresas ou filiais do mesmo grupo: a saída de uma deve ter a entrada correspondente na outra, com mesmo valor e quantidade.

- *Relacionados:* [Reconciliation](#reconciliation)

- *No repositório:* [playbooks/05-operacoes-entre-empresas](../playbooks/05-operacoes-entre-empresas.md)

#### Introspection

**PT:** introspecção · **Categoria:** Ferramentas  
Leitura do dicionário de dados que IDEs como DataGrip fazem para conhecer objetos e oferecer autocompletar; em bancos grandes, o nível de introspecção afeta tempo e carga.

- *Relacionados:* [Data dictionary](#data-dictionary)

- *No repositório:* [21-ferramentas](../21-ferramentas/README.md)

#### Invalid object

**PT:** objeto inválido · **Categoria:** PL/SQL  
Objeto com STATUS = 'INVALID' em ALL_OBJECTS: algo de que ele depende mudou ou a compilação falhou. Pode se recompilar sozinho no próximo uso, ou falhar com o erro de compilação.

- *Relacionados:* [Dependency](#dependency)

- *No repositório:* [09-plsql-avancado/15-dependencias](../09-plsql-avancado/15-dependencias.md) · [kit](../kit/README.md)

#### Invoker rights / definer rights

**PT:** direitos de quem chama / direitos do dono · **Categoria:** Segurança  
AUTHID DEFINER (padrão): a rotina roda com os privilégios do dono, sem roles. AUTHID CURRENT_USER: com os de quem chama, com roles ativas.

- *Onde aparece:* ORA-00942/ORA-01031 dentro de procedure que funciona como SQL avulso: privilégio veio por role.

- *Relacionados:* [Role](#role) · [Object privilege](#object-privilege)

- *No repositório:* [09-plsql-avancado/14-authid](../09-plsql-avancado/14-authid.md)

#### Isolation level

**PT:** nível de isolamento · **Categoria:** Transação e concorrência  
Quanto uma transação enxerga das outras. O Oracle oferece READ COMMITTED (padrão, consistência por instrução) e SERIALIZABLE (por transação; ORA-08177 em conflito).

- *Não confundir:* Não há READ UNCOMMITTED (leitura suja) no Oracle.

- *Relacionados:* [Read consistency](#read-consistency) · [ACID](#acid)

- *No repositório:* [06-dml-e-transacoes/09-isolamento](../06-dml-e-transacoes/09-isolamento.md)


### J

#### Job chain

**PT:** cadeia de jobs · **Categoria:** Administração  
Conjunto de passos do DBMS_SCHEDULER com regras de dependência (passo B quando A terminar com sucesso).

- *Relacionados:* [Scheduler job](#scheduler-job)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Job class

**PT:** classe de job · **Categoria:** Administração  
Agrupamento de jobs com nível de log, retenção de histórico e grupo de consumo do Resource Manager em comum. Criada com MANAGE SCHEDULER.

- *Onde aparece:* Padronizar log e limitar recursos dos jobs de carga.

- *No repositório:* [19-automacao-e-dados/01-scheduler-em-producao](../19-automacao-e-dados/01-scheduler-em-producao.md)

#### Join

**PT:** junção · **Categoria:** SQL  
Combinação de linhas de duas fontes por uma condição: inner, left/right/full outer, cross, self, semi e anti.

- *Onde aparece:* 'join method' no plano: NESTED LOOPS, HASH JOIN, MERGE JOIN.

- *Relacionados:* [Semi-join / anti-join](#semi-join--anti-join) · [Join method](#join-method)

- *No repositório:* [05-consultas/01-inner-join](../05-consultas/01-inner-join.md) · [05-consultas/02-outer-join](../05-consultas/02-outer-join.md)

#### Join method

**PT:** método de junção · **Categoria:** Performance  
Como o plano junta duas fontes: NESTED LOOPS (bom para poucas linhas com índice), HASH JOIN (grandes volumes por igualdade), MERGE JOIN (dados ordenados).

- *Relacionados:* [Join](#join) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md)

#### JSON

**PT:** JSON · **Sigla:** JavaScript Object Notation · **Categoria:** Integração  
Formato de dados textual. No Oracle: IS JSON, JSON_VALUE, JSON_QUERY, JSON_TABLE, JSON_OBJECT, JSON_ARRAYAGG; tipo JSON nativo [21c+].

- *Relacionados:* [REST API](#rest-api)

- *No repositório:* [04-funcoes/11-json](../04-funcoes/11-json.md) · [18-integracoes](../18-integracoes/README.md)


### K

#### Kardex

**PT:** kardex (ficha de estoque) · **Categoria:** Dados, ETL e analítico  
Histórico de movimentos de estoque de um item com o saldo depois de cada um; na prática, SUM(quantidade) OVER (ORDER BY data, id).

- *Relacionados:* [Analytic function](#analytic-function) · [Reconciliation](#reconciliation)

- *No repositório:* [16-mini-projetos/01-estoque](../16-mini-projetos/01-estoque/README.md) · [playbooks/04-integridade-de-estoque](../playbooks/04-integridade-de-estoque.md)


### L

#### Latch

**PT:** latch (trava leve) · **Categoria:** Performance  
Trava interna de curtíssima duração que protege estruturas de memória (ex.: cache buffers chains). Contenção indica problema de concorrência ou de SQL.

- *Relacionados:* [Enqueue](#enqueue) · [Wait event](#wait-event)

- *No repositório:* [11-performance/10-ferramentas](../11-performance/10-ferramentas.md)

#### Lateral / APPLY

**PT:** junção lateral · **Categoria:** SQL · **Versão:** 12c+  
Inline view que pode referenciar tabelas anteriores do FROM, avaliada por linha: LATERAL, CROSS APPLY, OUTER APPLY [12c+].

- *Relacionados:* [Inline view](#inline-view) · [Top-N query](#top-n-query)

- *No repositório:* [05-consultas/10-lateral-apply](../05-consultas/10-lateral-apply.md)

#### Least privilege

**PT:** privilégio mínimo · **Categoria:** Segurança  
Princípio de dar a cada usuário só o necessário: aplicação com EXECUTE em packages, não DML direto nas tabelas; ferramentas de leitura com usuário só-leitura.

- *Relacionados:* [Object privilege](#object-privilege) · [Schema-only account](#schema-only-account)

- *No repositório:* [13-administracao/04-privilegios-e-roles](../13-administracao/04-privilegios-e-roles.md) · [playbooks/10-usuarios-e-permissoes](../playbooks/10-usuarios-e-permissoes.md)

#### Library cache

**PT:** cache de biblioteca · **Categoria:** Arquitetura  
Parte da shared pool onde ficam os cursores compartilhados (texto, plano) e as unidades PL/SQL compiladas.

- *Onde aparece:* Esperas 'library cache lock/pin' ao recompilar package em uso (ORA-04021 por timeout).

- *Relacionados:* [Shared pool](#shared-pool) · [Cursor](#cursor) · [Hard parse / soft parse](#hard-parse--soft-parse)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md) · [09-plsql-avancado/15-dependencias](../09-plsql-avancado/15-dependencias.md)

#### Library cache pin

**PT:** pin de library cache · **Categoria:** Performance  
Trava que protege um objeto PL/SQL em execução; recompilá-lo espera as sessões que o executam (ORA-04021 se esgotar)

- *Onde aparece:* CREATE OR REPLACE de package em uso em produção

- *No repositório:* [20-engenharia-de-software/09-implantacao-e-rollback](../20-engenharia-de-software/09-implantacao-e-rollback.md)

#### Listener

**PT:** listener (ouvinte) · **Categoria:** Rede e conexão  
Processo (tnslsnr) que recebe pedidos de conexão numa porta (1521 por padrão) e os entrega à instância que registrou o serviço pedido.

- *Onde aparece:* lsnrctl status/services; ORA-12541 (sem listener), ORA-12514 (listener não conhece o serviço).

- *Relacionados:* [Service](#service) · [Connect descriptor](#connect-descriptor)

- *No repositório:* [17-conectividade](../17-conectividade/README.md) · [12-sqlplus-sqlcl/01-conexao](../12-sqlplus-sqlcl/01-conexao.md)

#### Live template

**PT:** modelo de código (template) · **Categoria:** Ferramentas  
Abreviação da IDE JetBrains que se expande num trecho de código com campos a preencher.

- *Onde aparece:* DataGrip: consultas de investigação ao dicionário.

- *Relacionados:* [Introspection](#introspection)

- *No repositório:* [21-ferramentas/02-datagrip](../21-ferramentas/02-datagrip.md)

#### LLM (Large Language Model)

**PT:** modelo de linguagem de grande porte · **Categoria:** ia  
Modelo de IA que gera texto (inclusive SQL e código) prevendo a continuação mais provável.

- *Onde aparece:* Assistentes de código, Select AI, agentes.

- *Não confundir:* Texto plausível não é texto verificado: o modelo não conhece o seu banco.

- *Relacionados:* [Hallucination](#hallucination) · [Agent](#agent) · [MCP](#mcp)

- *No repositório:* [22-ia-aplicada/01-panorama](../22-ia-aplicada/01-panorama.md)

#### Lock

**PT:** trava, bloqueio · **Categoria:** Transação e concorrência  
Reserva de recurso até o fim da transação: TX (linha) e TM (tabela, em modos). Linhas são travadas na própria linha, sem escalonamento para tabela.

- *Onde aparece:* V$LOCK, V$SESSION.BLOCKING_SESSION; evento 'enq: TX - row lock contention'.

- *Relacionados:* [Enqueue](#enqueue) · [Deadlock](#deadlock) · [Blocking session](#blocking-session)

- *No repositório:* [06-dml-e-transacoes/08-locks](../06-dml-e-transacoes/08-locks.md) · [13-administracao/07-locks-e-bloqueios](../13-administracao/07-locks-e-bloqueios.md)

#### Logical read

**PT:** leitura lógica · **Categoria:** Performance  
Leitura de bloco a partir do buffer cache ('consistent gets' + 'db block gets', ou Buffers no ALLSTATS). Medida de trabalho mais estável que o tempo.

- *Não confundir:* Physical read: o bloco precisou vir do disco.

- *Relacionados:* [Buffer cache](#buffer-cache) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/03-display-cursor](../11-performance/03-display-cursor.md)

#### Long Term Release

**PT:** release de suporte longo · **Categoria:** Administração  
Release com janela de suporte estendida (19c; também 23ai/26ai). 21c foi Innovation Release, com suporte curto.

- *Onde aparece:* Planejamento de versão; por isso o 19c é a referência deste repositório.

- *Relacionados:* [Release Update](#release-update)

- *No repositório:* [README](../README.md)

#### Lost update

**PT:** atualização perdida · **Categoria:** Transação e concorrência  
Uma gravação sobrescreve outra feita entre a leitura e a escrita, sem perceber.

- *Relacionados:* [Pessimistic / optimistic locking](#pessimistic--optimistic-locking)

- *No repositório:* [16-mini-projetos/05-api-com-utplsql](../16-mini-projetos/05-api-com-utplsql/README.md)


### M

#### Materialized view

**PT:** visão materializada · **Sigla:** MV · **Categoria:** Dados, ETL e analítico  
View com o resultado armazenado, atualizada sob demanda, por agendamento ou ao confirmar; refresh COMPLETE ou FAST (com materialized view log).

- *Onde aparece:* DBMS_MVIEW.REFRESH, USER_MVIEWS; query rewrite.

- *Relacionados:* [View](#view) · [Star schema](#star-schema)

- *No repositório:* [07-ddl-e-objetos/06-materialized-views](../07-ddl-e-objetos/06-materialized-views.md)

#### MCP

**PT:** protocolo de contexto de modelo · **Sigla:** Model Context Protocol · **Categoria:** Ferramentas  
Protocolo aberto que conecta assistentes de IA a ferramentas e fontes de dados. O SQLcl oferece um servidor MCP para que um assistente execute SQL num banco.

- *Relacionados:* [SQL*Plus / SQLcl](#sqlplus--sqlcl)

- *No repositório:* [22-ia-aplicada](../22-ia-aplicada/README.md)

#### MERGE

**PT:** MERGE (upsert) · **Categoria:** SQL  
Insere ou atualiza (e opcionalmente apaga) conforme a linha exista na tabela de destino, numa só instrução.

- *Onde aparece:* ORA-30926 quando a origem tem chave repetida.

- *Relacionados:* [Idempotency](#idempotency) · [Staging table](#staging-table)

- *No repositório:* [06-dml-e-transacoes/05-merge](../06-dml-e-transacoes/05-merge.md) · [15-casos-de-uso/07-carga-incremental-merge](../15-casos-de-uso/07-carga-incremental-merge.md)

#### Migration

**PT:** migração (de schema) · **Categoria:** Engenharia de software  
Script versionado que leva o banco de uma versão do schema à seguinte, aplicado em ordem e registrado (Flyway, Liquibase, SQLcl Projects).

- *Não confundir:* Migração de plataforma/versão do banco (upgrade).

- *Relacionados:* [Idempotency](#idempotency) · [Rollback script](#rollback-script)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Migration-based / state-based

**PT:** migrações versionadas / estado desejado · **Categoria:** Engenharia de software  
Versionar o banco como sequência de scripts de mudança, ou como o DDL final de cada objeto comparado com o banco

- *Onde aparece:* Flyway e Liquibase (migrações); SQLcl Projects gera migrações a partir do estado

- *No repositório:* [20-engenharia-de-software/07-versionamento](../20-engenharia-de-software/07-versionamento.md)

#### Mutating table

**PT:** tabela mutante · **Categoria:** PL/SQL  
Tabela sendo alterada pela instrução que disparou um trigger de linha; o trigger não pode consultá-la nem alterá-la (ORA-04091).

- *Relacionados:* [Trigger](#trigger) · [Compound trigger](#compound-trigger)

- *No repositório:* [09-plsql-avancado/05-tabela-mutante](../09-plsql-avancado/05-tabela-mutante.md)

#### MVCC

**PT:** controle de concorrência multiversão · **Sigla:** Multiversion Concurrency Control · **Categoria:** Transação e concorrência  
Modelo em que a leitura vê uma versão anterior consistente em vez de esperar a escrita. O Oracle implementa com undo.

- *Relacionados:* [Read consistency](#read-consistency)

- *No repositório:* [14-sgbds/02-acid-e-concorrencia](../14-sgbds/02-acid-e-concorrencia.md)


### N

#### N+1

**PT:** problema N+1 · **Categoria:** Integração  
Uma consulta para obter N linhas seguida de uma consulta por linha.

- *Onde aparece:* Comum em ORMs e scripts de ERP disparados por item; resolve-se com join ou leitura em lote.

- *Relacionados:* [Round-trip](#round-trip)

- *No repositório:* [18-integracoes/01-principios](../18-integracoes/01-principios.md)

#### Named connection (CONNMGR)

**PT:** conexão salva · **Categoria:** Ferramentas  
Conexão do SQLcl gravada com nome (CONN -save), opcionalmente com a senha num credentials.sso no perfil do usuário.

- *Onde aparece:* sql -name, servidor MCP do SQLcl.

- *Não confundir:* Senha salva = qualquer processo daquele usuário do sistema conecta.

- *Relacionados:* [SQL*Plus / SQLcl](#sqlplus--sqlcl) · [MCP](#mcp) · [Wallet](#wallet)

- *No repositório:* [21-ferramentas/03-sqlcl-avancado](../21-ferramentas/03-sqlcl-avancado.md)

#### Naming method

**PT:** método de nomeação · **Categoria:** Rede e conexão  
Forma de traduzir o identificador de conexão em endereço e serviço: Easy Connect, local naming (tnsnames.ora), diretório (LDAP).

- *Onde aparece:* Ordem definida por NAMES.DIRECTORY_PATH no sqlnet.ora.

- *Relacionados:* [Easy Connect Plus](#easy-connect-plus) · [TNS_ADMIN](#tnsadmin)

- *No repositório:* [17-conectividade/02-metodos-de-nomeacao](../17-conectividade/02-metodos-de-nomeacao.md)

#### Native Network Encryption

**PT:** criptografia nativa de rede · **Sigla:** NNE · **Categoria:** Segurança  
Criptografia e checksum do tráfego Oracle Net configurados no sqlnet.ora (SQLNET.ENCRYPTION_*), sem certificados.

- *Onde aparece:* Incluída em todas as edições; python-oracledb thin não suporta (DPY-3001).

- *No repositório:* [17-conectividade/04-sqlnet-e-seguranca-de-rede](../17-conectividade/04-sqlnet-e-seguranca-de-rede.md)

#### Natural key / surrogate key

**PT:** chave natural / chave substituta · **Categoria:** SQL  
Natural: vem do negócio (CPF, código do produto). Substituta: número sem significado gerado pelo sistema (sequence/identity).

- *Não confundir:* Usar chave substituta não dispensa UNIQUE na chave de negócio — sem ela, aparecem duplicidades.

- *Relacionados:* [Primary key](#primary-key) · [Sequence](#sequence) · [Duplicate](#duplicate)

- *No repositório:* [07-ddl-e-objetos/07-sequences-e-identity](../07-ddl-e-objetos/07-sequences-e-identity.md) · [05-consultas/08-duplicidades](../05-consultas/08-duplicidades.md)

#### Net service name

**PT:** nome de serviço de rede (alias TNS) · **Categoria:** Rede e conexão  
Apelido definido no tnsnames.ora (ou LDAP) que resolve para um connect descriptor. É o 'TNS' que se usa em sqlplus usuario@ALIAS.

- *Onde aparece:* ORA-12154 quando o alias não é encontrado; TNS_ADMIN aponta a pasta do tnsnames.ora.

- *Relacionados:* [Connect descriptor](#connect-descriptor) · [Easy Connect](#easy-connect)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### NLS

**PT:** suporte a idioma nacional · **Sigla:** National Language Support · **Categoria:** SQL  
Parâmetros de idioma e território da sessão: NLS_DATE_FORMAT, NLS_NUMERIC_CHARACTERS, NLS_SORT, NLS_LANGUAGE. Vêm do cliente e mudam o resultado de conversões implícitas.

- *Onde aparece:* NLS_LANG no cliente; NLS_SESSION_PARAMETERS; relatórios que mudam de formato entre ferramentas.

- *Relacionados:* [Format model](#format-model) · [Character set](#character-set)

- *No repositório:* [13-administracao/11-parametros-e-nls](../13-administracao/11-parametros-e-nls.md)

#### Non-additive measure

**PT:** medida não aditiva · **Categoria:** Dados, ETL e analítico  
Medida que não pode ser somada entre grupos para obter o total: contagem distinta, média, percentual.

- *Onde aparece:* Subtotais em BI e relatórios.

- *Relacionados:* [Star schema](#star-schema)

- *No repositório:* [19-automacao-e-dados/06-modelagem-analitica-e-bi](../19-automacao-e-dados/06-modelagem-analitica-e-bi.md)

#### NULL

**PT:** nulo · **Categoria:** SQL  
Ausência de valor. Qualquer comparação com NULL é desconhecida. No Oracle, string vazia '' é tratada como NULL.

- *Onde aparece:* IS NULL, NVL, COALESCE; ORA-01400 ao inserir NULL em coluna NOT NULL.

- *Não confundir:* Zero ou espaço. Em PostgreSQL/SQL Server, '' é diferente de NULL.

- *Relacionados:* [Three-valued logic](#three-valued-logic)

- *No repositório:* [01-fundamentos/04-null](../01-fundamentos/04-null.md) · [04-funcoes/05-tratamento-de-null](../04-funcoes/05-tratamento-de-null.md) · [14-sgbds/08-dual-concatenacao-string-vazia](../14-sgbds/08-dual-concatenacao-string-vazia.md)


### O

#### Object privilege

**PT:** privilégio de objeto · **Categoria:** Segurança  
Permissão sobre um objeto específico: SELECT, INSERT, UPDATE, DELETE, EXECUTE, REFERENCES. Também READ [12c+], que permite consultar sem travar (sem SELECT ... FOR UPDATE).

- *Relacionados:* [System privilege](#system-privilege) · [Role](#role)

- *No repositório:* [13-administracao/04-privilegios-e-roles](../13-administracao/04-privilegios-e-roles.md)

#### OLTP / OLAP

**PT:** processamento transacional / analítico · **Sigla:** Online Transaction Processing / Online Analytical Processing · **Categoria:** Dados, ETL e analítico  
OLTP: muitas operações pequenas e concorrentes (o ERP). OLAP: consultas grandes sobre histórico (o BI).

- *Relacionados:* [Star schema](#star-schema) · [Data warehouse](#data-warehouse)

- *No repositório:* [14-sgbds/04-oltp-olap-e-data-warehouse](../14-sgbds/04-oltp-olap-e-data-warehouse.md)

#### Optimizer

**PT:** otimizador · **Sigla:** CBO — Cost-Based Optimizer · **Categoria:** Performance  
Componente que escolhe o plano de execução estimando o custo das alternativas a partir das estatísticas. O RBO (por regras) não é mais suportado.

- *Relacionados:* [Execution plan](#execution-plan) · [Statistics](#statistics) · [Cardinality](#cardinality)

- *No repositório:* [11-performance/01-como-o-oracle-executa](../11-performance/01-como-o-oracle-executa.md)

#### Oracle Net

**PT:** Oracle Net (camada de rede do Oracle) · **Categoria:** Rede e conexão  
Software de rede que transporta conexões entre cliente e banco: nomeação, listener, protocolo, criptografia.

- *Onde aparece:* Configurado por tnsnames.ora, sqlnet.ora e listener.ora.

- *Relacionados:* [Listener](#listener)

- *No repositório:* [17-conectividade/01-caminho-de-uma-conexao](../17-conectividade/01-caminho-de-uma-conexao.md)

#### ORDS

**PT:** Oracle REST Data Services · **Sigla:** Oracle REST Data Services · **Categoria:** Integração  
Servidor (Java) que publica tabelas, consultas e PL/SQL como APIs REST/JSON, com OAuth2; também hospeda o APEX e o Database Actions.

- *Relacionados:* [REST API](#rest-api)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Orphan record

**PT:** registro órfão · **Categoria:** Dados, ETL e analítico  
Linha filha cujo pai não existe, possível quando a FK não foi declarada, foi desabilitada ou criada NOVALIDATE.

- *Exemplo:* `SELECT ... FROM itens i WHERE NOT EXISTS (SELECT 1 FROM pedidos p WHERE p.id = i.id_pedido)`

- *Relacionados:* [Foreign key](#foreign-key) · [Semi-join / anti-join](#semi-join--anti-join) · [Duplicate](#duplicate)

- *No repositório:* [playbooks/06-duplicidades-e-orfaos](../playbooks/06-duplicidades-e-orfaos.md) · [15-casos-de-uso/05-anti-join](../15-casos-de-uso/05-anti-join.md)

#### Outbox pattern

**PT:** padrão de tabela de saída (outbox) · **Categoria:** Integração  
Gravar o evento a enviar numa tabela, na MESMA transação da mudança de negócio; um processo separado lê e envia. Evita enviar algo que depois sofre rollback, e vice-versa.

- *Relacionados:* [Idempotency](#idempotency) · [Webhook](#webhook) · [Advanced Queuing](#advanced-queuing)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)


### P

#### Package

**PT:** pacote · **Categoria:** PL/SQL  
Unidade PL/SQL com especificação (interface pública) e corpo (implementação). Tem estado por sessão; mudar o corpo não invalida quem usa a especificação.

- *Onde aparece:* ORA-04068 (estado do package descartado), ORA-04061.

- *Relacionados:* [Package state](#package-state) · [Stored procedure](#stored-procedure) · [Dependency](#dependency)

- *No repositório:* [09-plsql-avancado/03-packages](../09-plsql-avancado/03-packages.md) · [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### Package state

**PT:** estado do pacote · **Categoria:** PL/SQL  
Variáveis globais de package, que vivem durante a sessão. Recompilar o package descarta o estado e a próxima chamada recebe ORA-04068. PRAGMA SERIALLY_REUSABLE limita o estado à chamada.

- *Onde aparece:* Problema clássico com connection pool: estado de um usuário vazando para outro.

- *Relacionados:* [Package](#package) · [Connection pool](#connection-pool)

- *No repositório:* [09-plsql-avancado/03-packages](../09-plsql-avancado/03-packages.md)

#### Pagination

**PT:** paginação · **Categoria:** SQL  
Devolver o resultado em páginas: OFFSET ... FETCH (simples, piora nas páginas altas) ou por chave/keyset (WHERE chave > última vista).

- *Relacionados:* [Top-N query](#top-n-query)

- *No repositório:* [02-clausulas/07-fetch-offset](../02-clausulas/07-fetch-offset.md) · [14-sgbds/07-top-n-paginacao-autoincremento](../14-sgbds/07-top-n-paginacao-autoincremento.md)

#### Parallel execution

**PT:** execução paralela · **Categoria:** Performance  
Divisão de um SQL entre processos escravos (PX). Parallel query e parallel DML exigem Enterprise Edition; DBMS_PARALLEL_EXECUTE divide trabalho em blocos executados por jobs.

- *Relacionados:* [Direct-path insert](#direct-path-insert)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Partition pruning

**PT:** poda de partições · **Categoria:** Performance  
O otimizador lê só as partições que o predicado pode atingir (PARTITION RANGE SINGLE/ITERATOR no plano).

- *Relacionados:* [Partitioning](#partitioning)

- *No repositório:* [07-ddl-e-objetos/11-particionamento](../07-ddl-e-objetos/11-particionamento.md)

#### Partitioning

**PT:** particionamento · **Categoria:** Dados, ETL e analítico  
Divisão de uma tabela ou índice em partes por faixa, lista ou hash, transparente para a consulta; permite partition pruning e manutenção por partição. No 19c é opção paga do Enterprise Edition; não existe no Standard Edition 2. As edições gratuitas (XE, Free) incluem o recurso.

- *Onde aparece:* PARTITION BY RANGE ... INTERVAL; 'PARTITION RANGE SINGLE' no plano.

- *Relacionados:* [Partition pruning](#partition-pruning) · [Exchange partition](#exchange-partition)

- *No repositório:* [07-ddl-e-objetos/11-particionamento](../07-ddl-e-objetos/11-particionamento.md)

#### Pessimistic / optimistic locking

**PT:** concorrência pessimista / otimista · **Categoria:** Transação e concorrência  
Pessimista: travar ao ler (FOR UPDATE). Otimista: não travar e, ao gravar, conferir por versão/hash que ninguém alterou no meio.

- *Relacionados:* [SELECT FOR UPDATE](#select-for-update) · [Lost update](#lost-update)

- *No repositório:* [16-mini-projetos/05-api-com-utplsql](../16-mini-projetos/05-api-com-utplsql/README.md)

#### PGA

**PT:** área global de programa · **Sigla:** Program Global Area · **Categoria:** Arquitetura  
Memória privada de cada processo servidor: áreas de ordenação e hash, variáveis de sessão, coleções PL/SQL.

- *Onde aparece:* PGA_AGGREGATE_TARGET, PGA_AGGREGATE_LIMIT; ORA-04036 quando o limite é excedido; coleções grandes em BULK COLLECT sem LIMIT.

- *Não confundir:* SGA (compartilhada).

- *Relacionados:* [SGA](#sga) · [BULK COLLECT / FORALL](#bulk-collect--forall)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md) · [09-plsql-avancado/08-bulk-collect-forall](../09-plsql-avancado/08-bulk-collect-forall.md)

#### Pipelined function

**PT:** função em pipeline · **Categoria:** PL/SQL  
Function de tabela que devolve linhas à medida que as produz (PIPE ROW), consumida com SELECT ... FROM TABLE(f(...)).

- *Relacionados:* [REF CURSOR](#ref-cursor) · [Collection](#collection)

- *No repositório:* [09-plsql-avancado/11-pipelined](../09-plsql-avancado/11-pipelined.md)

#### PRAGMA

**PT:** pragma (diretiva de compilação) · **Categoria:** PL/SQL  
Instrução ao compilador: AUTONOMOUS_TRANSACTION, EXCEPTION_INIT, SERIALLY_REUSABLE, UDF [12c+], DEPRECATE [12.2+], INLINE.

- *Relacionados:* [Autonomous transaction](#autonomous-transaction) · [Exception](#exception)

- *No repositório:* [09-plsql-avancado](../09-plsql-avancado/README.md)

#### Precondition check

**PT:** verificação de pré-condição · **Categoria:** Engenharia de software  
Teste no início de um script de implantação que confirma o estado esperado do ambiente e aborta antes de alterar algo.

- *Onde aparece:* Implantação controlada com WHENEVER SQLERROR EXIT.

- *No repositório:* [playbooks/12-teste-producao-implantacao](../playbooks/12-teste-producao-implantacao.md)

#### Predicate

**PT:** predicado, condição · **Categoria:** SQL  
Expressão que resulta em verdadeiro, falso ou desconhecido, usada em WHERE, ON, HAVING e CHECK.

- *Onde aparece:* Na seção 'Predicate Information' do DBMS_XPLAN: access (usado para chegar às linhas) e filter (aplicado depois).

- *Relacionados:* [Access predicate / filter predicate](#access-predicate--filter-predicate) · [Three-valued logic](#three-valued-logic)

- *No repositório:* [02-clausulas/03-where](../02-clausulas/03-where.md) · [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md)

#### Primary key

**PT:** chave primária · **Sigla:** PK · **Categoria:** SQL  
Coluna(s) que identificam a linha: única e não nula. Uma por tabela; o Oracle cria (ou usa) um índice para garanti-la.

- *Relacionados:* [Constraint](#constraint) · [Unique key](#unique-key) · [Natural key / surrogate key](#natural-key--surrogate-key)

- *No repositório:* [07-ddl-e-objetos/02-constraints](../07-ddl-e-objetos/02-constraints.md)

#### Profile

**PT:** perfil · **Categoria:** Segurança  
Conjunto de limites de senha (PASSWORD_LIFE_TIME, FAILED_LOGIN_ATTEMPTS) e de recurso atribuído a usuários.

- *Onde aparece:* ORA-28000 (conta bloqueada), ORA-28001 (senha expirada), ORA-28002 (vai expirar).

- *Relacionados:* [User](#user)

- *No repositório:* [13-administracao/03-usuarios-e-perfis](../13-administracao/03-usuarios-e-perfis.md)

#### Program (Scheduler)

**PT:** programa do agendador · **Categoria:** Administração  
Objeto do DBMS_SCHEDULER que define o que executar e quais argumentos aceita, reaproveitável por vários jobs.

- *Onde aparece:* Separar o que roda (program) de quando roda (schedule).

- *Relacionados:* [Job class](#job-class)

- *No repositório:* [19-automacao-e-dados/01-scheduler-em-producao](../19-automacao-e-dados/01-scheduler-em-producao.md)

#### Proxy user

**PT:** usuário proxy · **Categoria:** Segurança  
Conexão em que um usuário autentica e assume a identidade de outro (ALTER USER app GRANT CONNECT THROUGH pessoa), rastreável na auditoria; sintaxe de conexão pessoa[app].

- *Relacionados:* [Schema-only account](#schema-only-account) · [Unified auditing](#unified-auditing)

- *No repositório:* [13-administracao/03-usuarios-e-perfis](../13-administracao/03-usuarios-e-perfis.md)

#### Pseudocolumn

**PT:** pseudocoluna · **Categoria:** SQL  
Valor que se comporta como coluna sem estar na tabela: ROWNUM, ROWID, LEVEL, ORA_ROWSCN, sequence.NEXTVAL.

- *Relacionados:* [ROWID](#rowid) · [Hierarchical query](#hierarchical-query)

- *No repositório:* [01-fundamentos/06-pseudocolunas](../01-fundamentos/06-pseudocolunas.md)


### Q

#### Quality gate

**PT:** portão de qualidade · **Categoria:** Engenharia de software  
Etapa automática do pipeline que reprova a mudança se um critério falhar (objeto inválido, aviso tratado como erro)

- *Onde aparece:* CI de banco: COMPILE_SCHEMA com PLSQL_WARNINGS e saída com código de erro

- *No repositório:* [20-engenharia-de-software/08-ci-cd](../20-engenharia-de-software/08-ci-cd.md)


### R

#### RAG

**PT:** geração aumentada por recuperação · **Sigla:** Retrieval-Augmented Generation · **Categoria:** Ferramentas  
Técnica em que o assistente de IA primeiro recupera trechos relevantes de uma base (como este repositório) e responde com base neles.

- *Relacionados:* [Vector search](#vector-search)

- *No repositório:* [22-ia-aplicada](../22-ia-aplicada/README.md)

#### Read consistency

**PT:** consistência de leitura · **Categoria:** Transação e concorrência  
Cada consulta vê os dados como estavam no início dela (nível instrução), montando versões antigas a partir do undo; leitores não bloqueiam escritores nem o contrário.

- *Relacionados:* [Redo / undo](#redo--undo) · [SCN](#scn) · [MVCC](#mvcc) · [Snapshot too old](#snapshot-too-old)

- *No repositório:* [06-dml-e-transacoes/07-consistencia-de-leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md)

#### Read-only diagnostic user

**PT:** usuário de leitura para diagnóstico · **Categoria:** Segurança  
Usuário sem objetos próprios, com CREATE SESSION e SELECT ANY DICTIONARY (ou SELECT_CATALOG_ROLE), usado para investigar sem risco de alterar dados.

- *Onde aparece:* Diagnóstico em produção no lugar do dono da aplicação.

- *No repositório:* [kit](../kit/README.md)

#### Reconciliation

**PT:** reconciliação (conciliação) · **Categoria:** Dados, ETL e analítico  
Comparar a mesma medida por dois caminhos (origem × destino, tela × relatório, saldo × soma dos movimentos) e decompor a diferença até isolar as linhas.

- *Relacionados:* [Duplicate](#duplicate) · [Orphan record](#orphan-record)

- *No repositório:* [playbooks/03-divergencia-de-dados](../playbooks/03-divergencia-de-dados.md) · [15-casos-de-uso/12-comparar-tabelas](../15-casos-de-uso/12-comparar-tabelas.md)

#### Record

**PT:** registro · **Categoria:** PL/SQL  
Variável composta por campos: %ROWTYPE, de cursor ou TYPE ... IS RECORD.

- *Relacionados:* [Anchored declaration](#anchored-declaration) · [Collection](#collection)

- *No repositório:* [08-plsql-fundamentos/12-records](../08-plsql-fundamentos/12-records.md)

#### Recycle bin

**PT:** lixeira · **Categoria:** Administração  
Onde vão as tabelas removidas com DROP TABLE (sem PURGE), com nomes BIN$...; recuperáveis com FLASHBACK TABLE ... TO BEFORE DROP.

- *Relacionados:* [Flashback](#flashback)

- *No repositório:* [13-administracao/09-flashback](../13-administracao/09-flashback.md)

#### Redo / undo

**PT:** redo / undo · **Categoria:** Arquitetura  
Redo: registro das mudanças para refazê-las numa recuperação. Undo: imagem anterior dos dados, para desfazer (ROLLBACK) e para leitura consistente.

- *Onde aparece:* Online redo log, archived log, undo tablespace, UNDO_RETENTION, ORA-01555.

- *Não confundir:* Undo não é backup: é sobrescrito; flashback depende de ele ainda existir.

- *Relacionados:* [Read consistency](#read-consistency) · [Snapshot too old](#snapshot-too-old) · [Flashback](#flashback) · [Archivelog](#archivelog)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md) · [06-dml-e-transacoes/07-consistencia-de-leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md)

#### REF CURSOR

**PT:** variável de cursor · **Categoria:** PL/SQL  
Ponteiro para um cursor aberto; permite devolver um conjunto de linhas para outra rotina ou para a aplicação (JDBC, Python, Node).

- *Onde aparece:* SYS_REFCURSOR; 'OracleTypes.CURSOR' no JDBC.

- *Relacionados:* [Cursor](#cursor) · [Pipelined function](#pipelined-function)

- *No repositório:* [09-plsql-avancado/10-ref-cursor](../09-plsql-avancado/10-ref-cursor.md) · [18-integracoes](../18-integracoes/README.md)

#### Release Update

**PT:** atualização de release · **Sigla:** RU · **Categoria:** Administração  
Pacote trimestral de correções de uma release (ex.: 19.24). Substituiu os PSUs. O número depois do ponto em 19.x indica o RU aplicado.

- *Onde aparece:* V$VERSION.BANNER_FULL, 'opatch lspatches'. 19c é Long Term Release.

- *Não confundir:* Release (19c, 21c, 23ai) × RU (19.24): mesma release, correções diferentes. Comportamento pode variar entre RUs.

- *Relacionados:* [Long Term Release](#long-term-release)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Residual

**PT:** resíduo · **Categoria:** Dados, ETL e analítico  
Parte da diferença entre dois totais que nenhuma causa encontrada explica; investigação só termina com resíduo zero.

- *Onde aparece:* Reconciliação de valores.

- *Relacionados:* [Reconciliation](#reconciliation)

- *No repositório:* [playbooks/03-divergencia-de-dados](../playbooks/03-divergencia-de-dados.md)

#### REST API

**PT:** API REST · **Categoria:** Integração  
Interface HTTP orientada a recursos (GET, POST, PUT, DELETE) que troca normalmente JSON.

- *Relacionados:* [ORDS](#ords) · [Webhook](#webhook) · [Idempotency](#idempotency)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Result cache

**PT:** cache de resultado · **Categoria:** Performance  
Guarda o resultado de function (RESULT_CACHE) ou de consulta (/*+ RESULT_CACHE */) na SGA, invalidado quando as tabelas mudam.

- *Relacionados:* [DETERMINISTIC](#deterministic)

- *No repositório:* [09-plsql-avancado/02-functions](../09-plsql-avancado/02-functions.md)

#### RMAN

**PT:** gerenciador de recuperação · **Sigla:** Recovery Manager · **Categoria:** Administração  
Ferramenta oficial de backup e recuperação física (blocos dos datafiles, archived logs).

- *Não confundir:* Data Pump: exportação lógica (objetos e linhas), não substitui backup físico.

- *Relacionados:* [Data Pump](#data-pump) · [Archivelog](#archivelog)

- *No repositório:* [13-administracao/10-data-pump](../13-administracao/10-data-pump.md)

#### Role

**PT:** papel (role) · **Categoria:** Segurança  
Conjunto nomeado de privilégios concedido como um só. Roles não valem dentro de PL/SQL de definer rights nem em views de outro schema.

- *Relacionados:* [System privilege](#system-privilege) · [Invoker rights / definer rights](#invoker-rights--definer-rights)

- *No repositório:* [13-administracao/04-privilegios-e-roles](../13-administracao/04-privilegios-e-roles.md)

#### Rollback script

**PT:** script de retorno · **Categoria:** Engenharia de software  
Procedimento preparado ANTES da implantação para voltar ao estado anterior: fonte anterior dos objetos, backup das linhas afetadas, ordem de execução.

- *Não confundir:* ROLLBACK (comando de transação) não desfaz DDL nem o que já foi confirmado.

- *Relacionados:* [Migration](#migration) · [Flashback](#flashback)

- *No repositório:* [20-engenharia-de-software](../20-engenharia-de-software/README.md) · [playbooks/12-teste-producao-implantacao](../playbooks/12-teste-producao-implantacao.md)

#### Round-trip

**PT:** ida e volta (round-trip) · **Categoria:** Integração  
Uma troca de mensagens entre cliente e servidor. Em integração, número de round-trips costuma pesar mais que o custo do SQL; reduz-se com array fetch, array DML e chamadas em lote.

- *Relacionados:* [Array DML](#array-dml) · [Fetch size](#fetch-size)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Row source

**PT:** fonte de linhas · **Categoria:** Performance  
Cada operação do plano, que recebe linhas dos filhos e devolve linhas ao pai.

- *Relacionados:* [Execution plan](#execution-plan)

- *No repositório:* [11-performance/04-lendo-um-plano](../11-performance/04-lendo-um-plano.md)

#### Row-by-row processing

**PT:** processamento linha a linha · **Categoria:** Engenharia de software  
Laço que lê e grava uma linha por vez onde uma instrução SQL resolveria o conjunto. Apelidado de 'slow-by-slow'.

- *Relacionados:* [Context switch](#context-switch) · [BULK COLLECT / FORALL](#bulk-collect--forall)

- *No repositório:* [11-performance/09-sql-lento-em-plsql](../11-performance/09-sql-lento-em-plsql.md) · [20-engenharia-de-software](../20-engenharia-de-software/README.md)

#### ROWID

**PT:** ROWID (endereço da linha) · **Categoria:** SQL  
Pseudocoluna com o endereço físico da linha (objeto, arquivo, bloco, posição). Acesso por ROWID é o mais rápido possível.

- *Onde aparece:* Planos: 'TABLE ACCESS BY INDEX ROWID'. Muda com MOVE, exportação/importação, partição com row movement.

- *Não confundir:* Não é chave: não guardar ROWID como referência permanente.

- *Relacionados:* [Pseudocolumn](#pseudocolumn) · [Index](#index)

- *No repositório:* [01-fundamentos/06-pseudocolunas](../01-fundamentos/06-pseudocolunas.md)


### S

#### Savepoint

**PT:** ponto de salvamento · **Categoria:** Transação e concorrência  
Marca dentro da transação; ROLLBACK TO SAVEPOINT desfaz só o que veio depois dela, sem encerrar a transação.

- *Relacionados:* [Transaction](#transaction) · [Statement-level rollback](#statement-level-rollback)

- *No repositório:* [06-dml-e-transacoes/06-transacoes](../06-dml-e-transacoes/06-transacoes.md)

#### Scheduler job

**PT:** job do agendador · **Categoria:** Administração  
Tarefa agendada pelo DBMS_SCHEDULER: programa (o quê), agenda (quando), job (a combinação), com histórico em USER_SCHEDULER_JOB_RUN_DETAILS. DBMS_JOB é o mecanismo legado.

- *Onde aparece:* Job falha em silêncio se ninguém olha o histórico.

- *Relacionados:* [Job chain](#job-chain) · [Idempotency](#idempotency)

- *No repositório:* [13-administracao/08-dbms-scheduler](../13-administracao/08-dbms-scheduler.md) · [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Schema

**PT:** schema (esquema) · **Categoria:** Arquitetura  
Conjunto de objetos pertencentes a um usuário. No Oracle, usuário e schema têm o mesmo nome e nascem juntos.

- *Onde aparece:* ALL_OBJECTS.OWNER, 'schema object', ALTER SESSION SET CURRENT_SCHEMA.

- *Não confundir:* Em PostgreSQL e SQL Server, schema é um namespace independente do usuário. 'Schema-only account' [18c+] é usuário sem senha, só dono de objetos.

- *Exemplo:* `SELECT * FROM vendas.pedidos  -- schema VENDAS, tabela PEDIDOS`

- *Relacionados:* [User](#user) · [Schema-only account](#schema-only-account) · [Synonym](#synonym)

- *No repositório:* [01-fundamentos/02-instancia-banco-schema](../01-fundamentos/02-instancia-banco-schema.md) · [14-sgbds/11-dicionario-de-dados](../14-sgbds/11-dicionario-de-dados.md)

#### Schema diff

**PT:** comparação de schemas · **Categoria:** Ferramentas  
Relatório das diferenças de estrutura entre dois schemas (ou dois momentos do mesmo schema): o que só existe em um, o que existe nos dois com definição diferente.

- *Onde aparece:* Antes de implantar (o que o pacote precisa levar) e depois (o que mudou de fato).

- *No repositório:* [kit/oradiag](../kit/oradiag/README.md)

#### Schema-only account

**PT:** conta somente schema · **Categoria:** Segurança · **Versão:** 18c+  
Usuário sem senha (NO AUTHENTICATION) [18c+]: dono dos objetos da aplicação, sem login direto; o acesso é por proxy ou por outros usuários com privilégio.

- *Relacionados:* [Schema](#schema) · [Proxy user](#proxy-user) · [Least privilege](#least-privilege)

- *No repositório:* [13-administracao/03-usuarios-e-perfis](../13-administracao/03-usuarios-e-perfis.md)

#### SCN

**PT:** número de mudança do sistema · **Sigla:** System Change Number · **Categoria:** Transação e concorrência  
Relógio lógico do banco, incrementado a cada commit; marca a versão dos dados para leitura consistente e flashback.

- *Onde aparece:* DBMS_FLASHBACK.GET_SYSTEM_CHANGE_NUMBER, V$DATABASE.CURRENT_SCN, ORA_ROWSCN.

- *Relacionados:* [Read consistency](#read-consistency) · [Flashback](#flashback)

- *No repositório:* [02-clausulas/13-sample-e-flashback-query](../02-clausulas/13-sample-e-flashback-query.md)

#### Segment / extent

**PT:** segmento / extensão · **Categoria:** Arquitetura  
Segmento: o armazenamento de um objeto (tabela, índice, partição). Extent: bloco contíguo de espaço alocado ao segmento.

- *Onde aparece:* DBA_SEGMENTS, USER_SEGMENTS, USER_EXTENTS; 'deferred segment creation' (tabela vazia sem segmento).

- *Relacionados:* [Block](#block) · [Tablespace](#tablespace) · [High water mark](#high-water-mark)

- *No repositório:* [13-administracao/05-tablespaces-e-cotas](../13-administracao/05-tablespaces-e-cotas.md)

#### SELECT FOR UPDATE

**PT:** SELECT com trava · **Categoria:** Transação e concorrência  
Trava as linhas lidas até o fim da transação; NOWAIT falha na hora (ORA-00054), WAIT n espera n segundos, SKIP LOCKED pula as travadas (fila de trabalho).

- *Relacionados:* [Lock](#lock) · [Pessimistic / optimistic locking](#pessimistic--optimistic-locking)

- *No repositório:* [02-clausulas/11-for-update](../02-clausulas/11-for-update.md)

#### Selectivity

**PT:** seletividade · **Categoria:** Performance  
Fração das linhas que um predicado deixa passar (0 a 1). Cardinalidade estimada = linhas da tabela × seletividade.

- *Relacionados:* [Cardinality](#cardinality) · [Histogram](#histogram)

- *No repositório:* [11-performance/05-estatisticas](../11-performance/05-estatisticas.md)

#### Semi-join / anti-join

**PT:** semijunção / antijunção · **Categoria:** SQL  
Semi-join: devolve linhas da esquerda que TÊM correspondente (EXISTS, IN), sem multiplicar. Anti-join: as que NÃO têm (NOT EXISTS).

- *Onde aparece:* Planos: 'HASH JOIN SEMI', 'NESTED LOOPS ANTI'.

- *Relacionados:* [Join](#join) · [Three-valued logic](#three-valued-logic)

- *No repositório:* [03-expressoes-e-condicoes/12-exists](../03-expressoes-e-condicoes/12-exists.md) · [15-casos-de-uso/05-anti-join](../15-casos-de-uso/05-anti-join.md)

#### Sequence

**PT:** sequência · **Categoria:** SQL  
Gerador de números únicos independente de transação. Valores não usados (rollback, cache perdido no restart) viram buracos — sequence não serve para numeração sem falhas.

- *Onde aparece:* NEXTVAL, CURRVAL, CACHE/NOCACHE, ORDER (RAC).

- *Relacionados:* [Identity column](#identity-column) · [Natural key / surrogate key](#natural-key--surrogate-key)

- *No repositório:* [07-ddl-e-objetos/07-sequences-e-identity](../07-ddl-e-objetos/07-sequences-e-identity.md) · [16-mini-projetos/03-faturamento](../16-mini-projetos/03-faturamento/README.md)

#### Service

**PT:** serviço · **Categoria:** Rede e conexão  
Nome lógico pelo qual clientes conectam (SERVICE_NAME), registrado pela instância no listener. Cada PDB tem um serviço padrão; serviços de aplicação separam cargas.

- *Não confundir:* SID: identifica a instância, forma antiga de conexão; não enxerga PDBs.

- *Relacionados:* [Listener](#listener) · [CDB / PDB](#cdb--pdb)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Session

**PT:** sessão · **Categoria:** Rede e conexão  
Estado de um usuário conectado no banco: identidade, transação, variáveis de package, NLS. Identificada por SID e SERIAL# em V$SESSION.

- *Não confundir:* Connection (conexão): o canal físico. Uma conexão pode ter mais de uma sessão; com pool, sessões são reaproveitadas por usuários diferentes da aplicação.

- *Relacionados:* [Connection](#connection) · [Connection pool](#connection-pool) · [Package state](#package-state)

- *No repositório:* [13-administracao/06-sessoes](../13-administracao/06-sessoes.md) · [17-conectividade](../17-conectividade/README.md)

#### SGA

**PT:** área global do sistema · **Sigla:** System Global Area · **Categoria:** Arquitetura  
Memória compartilhada da instância: buffer cache, shared pool, redo log buffer, large pool e outras.

- *Onde aparece:* V$SGA, V$SGASTAT, parâmetro SGA_TARGET.

- *Não confundir:* PGA: memória privada de cada processo servidor.

- *Relacionados:* [PGA](#pga) · [Buffer cache](#buffer-cache) · [Shared pool](#shared-pool)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Shared pool

**PT:** pool compartilhado · **Categoria:** Arquitetura  
Parte da SGA com o library cache (SQL e PL/SQL compilados) e o dicionário em cache.

- *Onde aparece:* ORA-04031 (falta de memória compartilhada), hard parse excessivo.

- *Relacionados:* [Library cache](#library-cache) · [Hard parse / soft parse](#hard-parse--soft-parse) · [SGA](#sga)

- *No repositório:* [13-administracao/01-arquitetura](../13-administracao/01-arquitetura.md)

#### Snapshot (of a schema)

**PT:** retrato do schema · **Categoria:** Ferramentas  
Captura em arquivo (JSON) da estrutura de um schema num momento: tabelas, colunas, constraints, índices, código, grants e status, lida do dicionário de dados.

- *Onde aparece:* Comparar teste e produção, auditar implantação, versionar o schema no Git.

- *Relacionados:* [Schema diff](#schema-diff)

- *No repositório:* [kit/oradiag](../kit/oradiag/README.md)

#### Snapshot too old

**PT:** instantâneo antigo demais · **Categoria:** Transação e concorrência  
ORA-01555: a consulta precisou de undo já sobrescrito para montar a versão consistente. Típico em consulta longa ou fetch across commit.

- *Relacionados:* [Read consistency](#read-consistency) · [Fetch across commit](#fetch-across-commit) · [Redo / undo](#redo--undo)

- *No repositório:* [06-dml-e-transacoes/07-consistencia-de-leitura](../06-dml-e-transacoes/07-consistencia-de-leitura.md) · [15-casos-de-uso/11-processamento-em-lote](../15-casos-de-uso/11-processamento-em-lote.md)

#### Source fingerprint

**PT:** impressão digital do fonte · **Categoria:** Engenharia de software  
Número calculado sobre o texto do código (no repositório: soma de ORA_HASH por linha de USER_SOURCE) que identifica a versão implantada.

- *Onde aparece:* Comparar código entre ambientes e com o repositório.

- *No repositório:* [playbooks/02-objeto-dependencias-versao](../playbooks/02-objeto-dependencias-versao.md)

#### SQL injection

**PT:** injeção de SQL · **Categoria:** Segurança  
Texto vindo do usuário concatenado no SQL e executado como comando. Prevenção: bind variables; para identificadores, DBMS_ASSERT e lista permitida.

- *Relacionados:* [Dynamic SQL](#dynamic-sql) · [Bind variable](#bind-variable)

- *No repositório:* [09-plsql-avancado/09-sql-dinamico](../09-plsql-avancado/09-sql-dinamico.md)

#### SQL Monitor

**PT:** monitoramento de SQL em tempo real · **Categoria:** Performance  
Relatório de execução em andamento ou recente de SQL longo ou paralelo (DBMS_SQL_MONITOR, V$SQL_MONITOR). Exige Tuning Pack.

- *Relacionados:* [AWR / ASH](#awr--ash) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/10-ferramentas](../11-performance/10-ferramentas.md)

#### SQL plan baseline

**PT:** linha de base de plano · **Categoria:** Performance  
Conjunto de planos aceitos para um SQL (SQL Plan Management); o otimizador só usa planos aceitos, evitando regressão. Disponível no EE sem pack adicional; SQL Profile exige Tuning Pack.

- *Relacionados:* [Hint](#hint) · [Execution plan](#execution-plan)

- *No repositório:* [11-performance/10-ferramentas](../11-performance/10-ferramentas.md)

#### SQL*Loader

**PT:** SQL*Loader · **Categoria:** Dados, ETL e analítico  
Utilitário cliente (sqlldr) que carrega arquivos texto em tabelas a partir de um control file, com arquivos bad (rejeitados) e discard (descartados).

- *Relacionados:* [External table](#external-table) · [Direct-path insert](#direct-path-insert)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### SQL*Plus / SQLcl

**PT:** SQL*Plus / SQLcl · **Categoria:** Ferramentas  
Clientes de linha de comando da Oracle: SQL*Plus (clássico, vem com o banco e o Instant Client) e SQLcl (Java, compatível com os comandos do SQL*Plus e com muitos extras).

- *Relacionados:* [Instant Client](#instant-client)

- *No repositório:* [12-sqlplus-sqlcl](../12-sqlplus-sqlcl/README.md) · [21-ferramentas](../21-ferramentas/README.md)

#### Staging table

**PT:** tabela de preparação (staging) · **Categoria:** Dados, ETL e analítico  
Tabela intermediária que recebe a carga bruta antes de validar e aplicar no destino.

- *Relacionados:* [ETL / ELT](#etl--elt) · [DML error logging](#dml-error-logging)

- *No repositório:* [15-casos-de-uso/07-carga-incremental-merge](../15-casos-de-uso/07-carga-incremental-merge.md) · [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Star schema

**PT:** modelo estrela · **Categoria:** Dados, ETL e analítico  
Modelo analítico com uma tabela fato (medidas, no grão definido) ligada a tabelas dimensão (tempo, produto, cliente).

- *Relacionados:* [Fact / dimension](#fact--dimension) · [Grain](#grain)

- *No repositório:* [14-sgbds/04-oltp-olap-e-data-warehouse](../14-sgbds/04-oltp-olap-e-data-warehouse.md) · [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Statement

**PT:** instrução, comando · **Categoria:** SQL  
Um comando SQL completo (SELECT, INSERT, CREATE...). Em PL/SQL, também cada instrução procedural.

- *Onde aparece:* 'SQL statement', 'statement-level trigger', 'statement-level rollback'.

- *Não confundir:* Clause (cláusula: parte de uma instrução, como WHERE).

- *Relacionados:* [Clause](#clause) · [Statement-level rollback](#statement-level-rollback)

- *No repositório:* [01-fundamentos/10-categorias-de-comando](../01-fundamentos/10-categorias-de-comando.md)

#### Statement-level rollback

**PT:** rollback em nível de instrução · **Categoria:** Transação e concorrência  
Quando uma instrução falha, o Oracle desfaz só ela; o que a transação fez antes continua pendente. Em PL/SQL, exceção não tratada que sai para o cliente desfaz o bloco inteiro.

- *Não confundir:* Rollback da transação (desfaz tudo desde o último commit).

- *Relacionados:* [Transaction](#transaction) · [Savepoint](#savepoint)

- *No repositório:* [06-dml-e-transacoes/06-transacoes](../06-dml-e-transacoes/06-transacoes.md) · [08-plsql-fundamentos/11-escopo-e-propagacao](../08-plsql-fundamentos/11-escopo-e-propagacao.md)

#### Statistics

**PT:** estatísticas · **Categoria:** Performance  
Medidas que o otimizador usa: linhas e blocos da tabela, valores distintos e nulos por coluna, histogramas, fator de agrupamento dos índices. Coletadas com DBMS_STATS e pelo job automático.

- *Onde aparece:* LAST_ANALYZED, STALE_STATS em USER_TAB_STATISTICS.

- *Relacionados:* [Histogram](#histogram) · [Optimizer](#optimizer)

- *No repositório:* [11-performance/05-estatisticas](../11-performance/05-estatisticas.md)

#### Stored procedure

**PT:** procedimento armazenado · **Categoria:** PL/SQL  
Rotina PL/SQL com nome guardada no banco: PROCEDURE (executa ação) ou FUNCTION (devolve valor). Em produção, quase sempre dentro de package.

- *Relacionados:* [Package](#package) · [Anonymous block](#anonymous-block) · [Invoker rights / definer rights](#invoker-rights--definer-rights)

- *No repositório:* [09-plsql-avancado/01-procedures](../09-plsql-avancado/01-procedures.md) · [09-plsql-avancado/02-functions](../09-plsql-avancado/02-functions.md)

#### Subquery

**PT:** subconsulta · **Categoria:** SQL  
Consulta dentro de outra: escalar (um valor), de linha, de tabela (inline view) ou correlacionada (referencia a de fora).

- *Relacionados:* [Correlated subquery](#correlated-subquery) · [Inline view](#inline-view) · [CTE](#cte)

- *No repositório:* [05-consultas/05-subqueries](../05-consultas/05-subqueries.md) · [03-expressoes-e-condicoes/05-subquery-escalar](../03-expressoes-e-condicoes/05-subquery-escalar.md)

#### Synonym

**PT:** sinônimo · **Categoria:** SQL  
Nome alternativo para um objeto, privado (do schema) ou público. Não concede privilégio.

- *Onde aparece:* Resolução de nomes: objeto do próprio schema, sinônimo privado, sinônimo público.

- *Relacionados:* [Schema](#schema) · [Object privilege](#object-privilege)

- *No repositório:* [07-ddl-e-objetos/08-synonyms](../07-ddl-e-objetos/08-synonyms.md)

#### System privilege

**PT:** privilégio de sistema · **Categoria:** Segurança  
Permissão para uma ação no banco ou em qualquer objeto de um tipo: CREATE TABLE, CREATE SESSION, SELECT ANY TABLE. Os 'ANY' são poderosos e devem ser raros.

- *Relacionados:* [Object privilege](#object-privilege) · [Role](#role) · [Least privilege](#least-privilege)

- *No repositório:* [13-administracao/04-privilegios-e-roles](../13-administracao/04-privilegios-e-roles.md) · [10-dicionario-de-dados/08-privilegios](../10-dicionario-de-dados/08-privilegios.md)

#### System-generated name

**PT:** nome gerado pelo sistema · **Categoria:** Ferramentas  
Nome que o Oracle atribui a constraint, índice ou segmento LOB criado sem nome explícito (SYS_C0012345, SYS_LOB...). Muda de um ambiente para outro.

- *Onde aparece:* Falso positivo em comparação de schemas; por isso o oradiag identifica esses objetos pela assinatura (tipo + colunas).

- *Relacionados:* [Constraint](#constraint) · [Schema diff](#schema-diff)

- *No repositório:* [kit/oradiag](../kit/oradiag/README.md)


### T

#### Tablespace

**PT:** tablespace · **Categoria:** Arquitetura  
Unidade lógica de armazenamento formada por um ou mais datafiles; cada segmento pertence a uma tablespace.

- *Onde aparece:* DEFAULT TABLESPACE do usuário, QUOTA, ORA-01950 (sem cota), ORA-01653/01654 (sem espaço).

- *Relacionados:* [Datafile](#datafile) · [Segment / extent](#segment--extent)

- *No repositório:* [13-administracao/05-tablespaces-e-cotas](../13-administracao/05-tablespaces-e-cotas.md)

#### TAPI (Table API)

**PT:** API de tabela · **Categoria:** Engenharia de software  
Package gerada por tabela com ins/upd/del/get

- *Onde aparece:* Comparada com APIs por operação de negócio (SmartDB / Thick Database)

- *No repositório:* [20-engenharia-de-software/01-arquitetura-de-codigo](../20-engenharia-de-software/01-arquitetura-de-codigo.md)

#### Thick database / SmartDB

**PT:** banco "grosso" · **Categoria:** Engenharia de software  
Abordagem em que as regras de negócio ficam no banco, expostas por uma API em PL/SQL, e a aplicação não acessa tabelas diretamente.

- *Onde aparece:* Contraposta ao banco 'fino' com lógica na aplicação.

- *Relacionados:* [Package](#package)

- *No repositório:* [18-integracoes/10-quando-nao-usar-plsql](../18-integracoes/10-quando-nao-usar-plsql.md)

#### Thin / thick driver

**PT:** driver fino / espesso · **Categoria:** Integração  
Thin: implementado na própria linguagem, sem Oracle Client (JDBC thin, python-oracledb e node-oracledb no modo padrão). Thick: usa as bibliotecas do Oracle Client/Instant Client e habilita recursos extras.

- *Relacionados:* [Instant Client](#instant-client)

- *No repositório:* [17-conectividade](../17-conectividade/README.md) · [18-integracoes](../18-integracoes/README.md)

#### Three-valued logic

**PT:** lógica de três valores · **Categoria:** SQL  
Em SQL, uma condição pode ser TRUE, FALSE ou UNKNOWN; comparação com NULL dá UNKNOWN, e WHERE só deixa passar TRUE.

- *Onde aparece:* Causa de NOT IN que não devolve nada quando a lista tem NULL.

- *Exemplo:* `WHERE x NOT IN (1, NULL)  -- nunca é TRUE`

- *Relacionados:* [NULL](#null) · [Predicate](#predicate)

- *No repositório:* [03-expressoes-e-condicoes/08-logica-e-null](../03-expressoes-e-condicoes/08-logica-e-null.md) · [03-expressoes-e-condicoes/09-in-not-in](../03-expressoes-e-condicoes/09-in-not-in.md)

#### TLS / TCPS

**PT:** TLS / TCP com TLS · **Categoria:** Rede e conexão  
Criptografia do tráfego Oracle Net com certificados (PROTOCOL=TCPS, porta típica 2484), configurada no sqlnet.ora/listener.ora e em wallets.

- *Não confundir:* Native network encryption (SQLNET.ENCRYPTION_SERVER): criptografia nativa do Oracle Net, sem certificados.

- *Relacionados:* [Wallet](#wallet) · [Listener](#listener)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### TNS_ADMIN

**PT:** TNS_ADMIN (pasta de configuração do Oracle Net) · **Categoria:** Rede e conexão  
Variável de ambiente com a pasta onde o cliente procura tnsnames.ora e sqlnet.ora.

- *Onde aparece:* Erro ORA-12154 muitas vezes é TNS_ADMIN apontando para outra pasta.

- *No repositório:* [17-conectividade/02-metodos-de-nomeacao](../17-conectividade/02-metodos-de-nomeacao.md)

#### Top-N query

**PT:** consulta top-N · **Categoria:** SQL  
As N primeiras linhas por um critério, no geral (FETCH FIRST [12c+]) ou por grupo (ROW_NUMBER particionado).

- *Relacionados:* [Analytic function](#analytic-function) · [Pagination](#pagination)

- *No repositório:* [02-clausulas/07-fetch-offset](../02-clausulas/07-fetch-offset.md) · [05-consultas/07-ultimo-e-top-n-por-grupo](../05-consultas/07-ultimo-e-top-n-por-grupo.md)

#### Transaction

**PT:** transação · **Categoria:** Transação e concorrência  
Unidade de trabalho que termina inteira confirmada (COMMIT) ou desfeita (ROLLBACK). No Oracle começa implicitamente na primeira DML.

- *Onde aparece:* V$TRANSACTION; ferramentas gráficas com transação aberta esquecida segurando locks.

- *Relacionados:* [ACID](#acid) · [Savepoint](#savepoint) · [Implicit commit](#implicit-commit) · [Autonomous transaction](#autonomous-transaction)

- *No repositório:* [06-dml-e-transacoes/06-transacoes](../06-dml-e-transacoes/06-transacoes.md)

#### Transparent Data Encryption

**PT:** criptografia transparente de dados · **Sigla:** TDE · **Categoria:** Segurança  
Criptografia de colunas ou tablespaces em disco, transparente para a aplicação, com chaves num keystore (wallet). Parte do Advanced Security (licença).

- *Relacionados:* [Wallet](#wallet)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Trigger

**PT:** gatilho · **Categoria:** PL/SQL  
Código executado automaticamente num evento: DML (BEFORE/AFTER, por linha ou por instrução), INSTEAD OF (views), DDL, sistema (LOGON, SERVERERROR). A mensagem em português do Oracle usa 'gatilho'.

- *Onde aparece:* ORA-04091 (tabela mutante), ORA-04088 (erro durante execução do gatilho), ORA-04098 (gatilho inválido).

- *Relacionados:* [Mutating table](#mutating-table) · [Compound trigger](#compound-trigger) · [Autonomous transaction](#autonomous-transaction)

- *No repositório:* [09-plsql-avancado/04-triggers](../09-plsql-avancado/04-triggers.md) · [09-plsql-avancado/06-triggers-instead-of-e-sistema](../09-plsql-avancado/06-triggers-instead-of-e-sistema.md) · [10-dicionario-de-dados/07-triggers](../10-dicionario-de-dados/07-triggers.md)

#### Two-phase commit

**PT:** confirmação em duas fases · **Sigla:** 2PC · **Categoria:** Transação e concorrência  
Protocolo que garante que uma transação distribuída confirme em todos os bancos ou em nenhum. Falha no meio deixa transação 'in-doubt' (DBA_2PC_PENDING).

- *Relacionados:* [Database link](#database-link) · [Transaction](#transaction)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)


### U

#### Unified auditing

**PT:** auditoria unificada · **Categoria:** Segurança  
Auditoria por políticas (CREATE AUDIT POLICY ... ; AUDIT POLICY ...) com trilha única em UNIFIED_AUDIT_TRAIL [12c+]. Substitui a auditoria tradicional (AUDIT_TRAIL).

- *Relacionados:* [Fine-grained auditing](#fine-grained-auditing) · [Proxy user](#proxy-user)

- *No repositório:* [13-administracao/12-auditoria](../13-administracao/12-auditoria.md)

#### Unique key

**PT:** chave única · **Sigla:** UK · **Categoria:** SQL  
Restrição que impede repetição; ao contrário da PK, aceita NULL (linhas com todas as colunas NULL não conflitam).

- *Relacionados:* [Primary key](#primary-key) · [Constraint](#constraint)

- *No repositório:* [07-ddl-e-objetos/02-constraints](../07-ddl-e-objetos/02-constraints.md)

#### Unusable index

**PT:** índice inutilizável · **Categoria:** Performance  
Índice com STATUS = UNUSABLE: o otimizador deixa de usá-lo e DML pode falhar (ORA-01502) até um REBUILD.

- *Onde aparece:* Depois de ALTER TABLE ... MOVE sem UPDATE INDEXES, carga direta ou manutenção de partição.

- *No repositório:* [kit/sql/02-objetos-invalidos.sql](../kit/sql/02-objetos-invalidos.sql)

#### User

**PT:** usuário · **Categoria:** Segurança  
Conta que conecta e/ou é dona de objetos (schema). Comum (C##, em todos os PDBs) ou local (em um PDB).

- *Onde aparece:* DBA_USERS.ACCOUNT_STATUS: OPEN, LOCKED, EXPIRED, EXPIRED(GRACE).

- *Relacionados:* [Schema](#schema) · [Profile](#profile) · [Common user](#common-user)

- *No repositório:* [13-administracao/03-usuarios-e-perfis](../13-administracao/03-usuarios-e-perfis.md)

#### utPLSQL

**PT:** utPLSQL · **Categoria:** Engenharia de software  
Framework livre de testes unitários para PL/SQL, com anotações (--%suite, --%test), expectativas (ut.expect) e relatórios para CI.

- *Relacionados:* [Continuous integration](#continuous-integration)

- *No repositório:* [09-plsql-avancado/17-utplsql](../09-plsql-avancado/17-utplsql.md) · [16-mini-projetos/05-api-com-utplsql](../16-mini-projetos/05-api-com-utplsql/README.md)


### V

#### Vector search

**PT:** busca vetorial · **Categoria:** Dados, ETL e analítico · **Versão:** 23ai+  
Busca por similaridade entre vetores numéricos (embeddings). No Oracle [23ai+]: tipo VECTOR, função VECTOR_DISTANCE e índices vetoriais (AI Vector Search).

- *Relacionados:* [MCP](#mcp)

- *No repositório:* [22-ia-aplicada](../22-ia-aplicada/README.md)

#### View

**PT:** visão (view) · **Categoria:** SQL  
Consulta armazenada com nome, usada como tabela. Não guarda dados (salvo a materialized view).

- *Onde aparece:* WITH CHECK OPTION, WITH READ ONLY, view atualizável, INSTEAD OF trigger.

- *Relacionados:* [Materialized view](#materialized-view) · [Inline view](#inline-view)

- *No repositório:* [07-ddl-e-objetos/05-views](../07-ddl-e-objetos/05-views.md)

#### Virtual column

**PT:** coluna virtual · **Categoria:** SQL  
Coluna definida por expressão (GENERATED ALWAYS AS (...) VIRTUAL), sem armazenamento; pode ser indexada e ter estatística.

- *Relacionados:* [Function-based index](#function-based-index)

- *No repositório:* [07-ddl-e-objetos/09-colunas-virtuais-e-default](../07-ddl-e-objetos/09-colunas-virtuais-e-default.md)

#### Virtual Private Database

**PT:** banco de dados privado virtual · **Sigla:** VPD · **Categoria:** Segurança  
Política (DBMS_RLS) que acrescenta automaticamente um predicado às consultas de uma tabela, filtrando linhas por usuário ou contexto. Enterprise Edition.

- *Relacionados:* [Application context](#application-context)

- *No repositório:* [13-administracao/04-privilegios-e-roles](../13-administracao/04-privilegios-e-roles.md)


### W

#### Wait event

**PT:** evento de espera · **Categoria:** Performance  
O que uma sessão está esperando quando não está em CPU: I/O ('db file sequential read'), trava ('enq: TX - row lock contention'), rede ('SQL*Net message from client'), commit ('log file sync').

- *Onde aparece:* V$SESSION.EVENT, V$SESSION_WAIT, V$SYSTEM_EVENT.

- *Relacionados:* [Enqueue](#enqueue) · [AWR / ASH](#awr--ash)

- *No repositório:* [13-administracao/06-sessoes](../13-administracao/06-sessoes.md) · [11-performance/10-ferramentas](../11-performance/10-ferramentas.md)

#### Wallet

**PT:** carteira (wallet) · **Categoria:** Rede e conexão  
Arquivo protegido (cwallet.sso, ewallet.p12) com certificados e/ou credenciais, usado para TLS, conexão sem senha em script (Secure External Password Store) e TDE.

- *Onde aparece:* Nunca versionar no Git.

- *Relacionados:* [TLS / TCPS](#tls--tcps) · [Transparent Data Encryption](#transparent-data-encryption)

- *No repositório:* [17-conectividade](../17-conectividade/README.md)

#### Watermark

**PT:** marca de corte (watermark) · **Categoria:** Dados, ETL e analítico  
Valor (data, id, SCN) até onde a última carga incremental foi; a próxima lê só o que veio depois.

- *Não confundir:* High water mark (espaço do segmento).

- *Relacionados:* [ETL / ELT](#etl--elt) · [Change Data Capture](#change-data-capture)

- *No repositório:* [19-automacao-e-dados](../19-automacao-e-dados/README.md)

#### Webhook

**PT:** webhook · **Categoria:** Integração  
Chamada HTTP que um sistema faz para outro quando um evento acontece (o inverso de consultar periodicamente).

- *Relacionados:* [REST API](#rest-api) · [Outbox pattern](#outbox-pattern) · [Idempotency](#idempotency)

- *No repositório:* [18-integracoes](../18-integracoes/README.md)

#### Window frame

**PT:** quadro da janela · **Categoria:** SQL  
Subconjunto da partição usado por uma função analítica: ROWS BETWEEN ... ou RANGE BETWEEN .... Com ORDER BY e sem frame explícito, o padrão é RANGE UNBOUNDED PRECEDING até a linha atual (inclui empates).

- *Onde aparece:* Causa de acumulados 'pulando' em empates de data.

- *Relacionados:* [Analytic function](#analytic-function)

- *No repositório:* [04-funcoes/09-analiticas-janelas](../04-funcoes/09-analiticas-janelas.md) · [15-casos-de-uso/02-acumulado-mensal](../15-casos-de-uso/02-acumulado-mensal.md)
