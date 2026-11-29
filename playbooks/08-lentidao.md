# Playbook 08 — Consulta ou processo lento

"Está lento" não é diagnóstico. Lento quanto, desde quando, para quem, em qual passo? A regra deste playbook: **medir antes de mexer**, mexer em uma coisa de cada vez, medir de novo. Índice criado "por via das dúvidas" e hint copiado de fórum resolvem por acaso e quebram outra coisa depois.

Script: [08-lentidao.sql](08-lentidao.sql). Base técnica: [seção 11 — Performance](../11-performance/README.md).

## Sintoma típico

- Relatório (JasperReports, BI, planilha) que levava segundos e agora leva minutos.
- Tela que trava ao abrir para um cliente específico e é rápida para os outros.
- Job noturno que não termina antes do expediente.
- Processo lento sem nenhuma consulta lenta: milhares de consultas rápidas (N+1).
- "Em homologação é rápido."

## Perguntas iniciais

1. **Qual** SQL? Sem o texto (ou o `SQL_ID`), não há investigação. Fontes: `V$SQL` pelo `MODULE`/`ACTION` da aplicação, `V$SESSION.SQL_ID` enquanto roda, log da ferramenta, código do relatório.
2. **Quanto** demora e **quanto deveria** demorar? Tempo, linhas devolvidas, execuções.
3. Sempre foi lento ou **ficou**? Se ficou: o que mudou — volume, estatísticas, plano, parâmetro, versão, índice removido.
4. Lento para **todos os valores** ou para alguns? (Distribuição torta e bind peeking.)
5. O tempo está **no banco** ou fora dele (rede, aplicação montando relatório, fetch linha a linha)?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Conversão implícita na coluna desliga o índice | `Predicate Information` com `TO_NUMBER("COLUNA")`/`INTERNAL_FUNCTION` | Predicado `access("COLUNA"=...)` |
| Função na coluna (`TRUNC(data)`, `UPPER(nome)`) | Predicado com a função sobre a coluna | Faixa (`>= AND <`) ou índice baseado em função |
| Estatística desatualizada: E-Rows muito diferente de A-Rows | `ALLSTATS LAST`; `LAST_ANALYZED` antigo | Estimado e real na mesma ordem de grandeza |
| Plano mudou (bind peeking, estatística nova) | Mais de um `PLAN_HASH_VALUE` para o `SQL_ID` em `V$SQL` | Um plano só |
| N+1: muitas execuções de um SQL simples | `V$SQL` com `EXECUTIONS` alto e ~1 linha por execução | Poucas execuções |
| Espera por trava, não por trabalho | `V$SESSION.EVENT` = `enq: TX - row lock contention` | Sessão em CPU/I/O ([playbook 09](09-sessoes-e-bloqueios.md)) |
| Linha a linha em PL/SQL (sem BULK) | Laço com SQL dentro; muitas trocas de contexto | `BULK COLLECT`/`FORALL` ou SQL único ([SQL lento em PL/SQL](../11-performance/09-sql-lento-em-plsql.md)) |
| Fetch pequeno no cliente | Muitos *round-trips*; tempo fora do banco | `fetchSize`/`arraysize` adequado |

## Coleta de evidências

### 1. Medir

`V$SQL` dá, por cursor, `EXECUTIONS`, `ELAPSED_TIME`, `BUFFER_GETS`, `ROWS_PROCESSED`. **Buffers por execução** é a medida mais estável para comparar antes e depois: tempo varia com cache e carga; buffers, quase nada.

```
SQL_ID        EXECUTIONS BUFFERS_POR_EXEC TEXTO
g4nhpnv5xxuch          1              486 ... WHERE codigo_ext = 512345
1unbq57fw0n78          1                4 ... WHERE codigo_ext = '512345'
```

### 2. Plano real, não estimado

`EXPLAIN PLAN` mostra o que o otimizador **faria**; `DBMS_XPLAN.DISPLAY_CURSOR(sql_id, child, 'ALLSTATS LAST')` mostra o que ele **fez**, com linhas e buffers reais por passo (exige o hint `gather_plan_statistics` ou `STATISTICS_LEVEL = ALL` na sessão). Olhe três coisas:

- **E-Rows × A-Rows**: diferença de ordens de grandeza é estimativa errada; o resto do plano foi escolhido em cima dela ([estatísticas](../11-performance/05-estatisticas.md)).
- **Onde estão os Buffers**: o passo que concentra a leitura é o alvo.
- **Predicate Information**: `filter(TO_NUMBER("CODIGO_EXT")=512345)` explica sozinho o `TABLE ACCESS FULL` do exemplo — a coluna é texto, o literal é número, o Oracle converte a coluna ([conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md), [quando o índice é usado](../11-performance/06-quando-o-indice-e-usado.md)).

### 3. N+1: lento sem consulta lenta

Um relatório que busca o cabeçalho e, para cada linha, faz outra consulta. Cada consulta leva 1 ms; 600 delas, mais as idas e voltas de rede, levam segundos. A assinatura em `V$SQL`: o mesmo SQL simples com `EXECUTIONS` alto e `ROWS_PROCESSED / EXECUTIONS ≈ 1`.

```
SQL_ID        EXECUTIONS ROWS_POR_EXEC TEXTO
gavctkdtczchn        600             1 SELECT VALOR FROM TMP_PB08_DOCUMENTOS WHERE ID_DOC...
```

A correção é uma consulta só, com join e agregação. Em relatórios (subrelatórios do JasperReports, por exemplo), o mesmo padrão aparece como um subrelatório executado por linha do relatório principal.

### 4. Histórico (quando existe licença)

AWR, ASH e os relatórios `awrrpt`/`ashrpt` respondem "o que mudou desde ontem" com histórico de planos e esperas. **Exigem o Oracle Diagnostics Pack** (Enterprise Edition); consultar `DBA_HIST_*` ou `V$ACTIVE_SESSION_HISTORY` sem a licença é violação de contrato, mesmo que a visão responda ([ferramentas de performance](../11-performance/10-ferramentas.md)). Sem licença: `V$SQL` (enquanto o cursor estiver na memória), Statspack e as suas próprias medições guardadas.

## Árvore de decisão

```mermaid
flowchart TD
    A[Processo lento] --> B{Sei qual SQL?}
    B -->|não| C[V$SESSION durante a execução; V$SQL por MODULE]
    C --> B
    B -->|sim| D{Muitas execuções de SQL simples?}
    D -->|sim| E[N+1 / linha a linha: reescrever como conjunto]
    D -->|não| F{Sessão esperando trava?}
    F -->|sim| G[Playbook 09]
    F -->|não| H[Plano real ALLSTATS LAST]
    H --> I{E-Rows ≈ A-Rows?}
    I -->|não| J[Estatísticas, histograma, bind peeking]
    I -->|sim| K{Predicado com função/conversão na coluna?}
    K -->|sim| L[Corrigir o tipo ou a expressão]
    K -->|não| M[Acesso e join adequados ao volume? índice, ordem]
```

## Correção mínima e segura

- Corrija **a causa** que o plano mostrou, uma de cada vez: tipo do literal, expressão sobre a coluna, estatística, consulta única no lugar do laço.
- Índice novo é DDL em produção: custa espaço, deixa toda gravação na tabela mais lenta e pode mudar o plano de **outras** consultas. Crie com evidência e meça as outras consultas da tabela ([índices](../07-ddl-e-objetos/04-indices.md)).
- Hint é último recurso e documentado no código com o motivo ([hints](../11-performance/08-hints.md)). Para estabilizar um plano sem mudar código, SQL Plan Baselines (Enterprise Edition; a evolução automática e os SQL Profiles exigem Tuning Pack; pedem cuidado e conhecimento de DBA).
- Coleta de estatística em produção no meio do dia muda planos de tudo que usa a tabela; prefira a janela de manutenção, sabendo que o `no_invalidate` padrão (`AUTO_INVALIDATE`) só **adia** a troca de plano por algumas horas, de forma imprevisível — não a evita. Para controle, janela de manutenção, ou `LOCK_STATS` e `no_invalidate => FALSE` de forma consciente.

## Validação

- Buffers por execução e tempo medidos de novo, com os **mesmos** valores de parâmetro e com valores extremos (o cliente que tem 80% dos dados).
- O plano novo conferido com `ALLSTATS LAST`.
- As outras consultas da tabela não pioraram (se houve índice novo).

## Como evitar a recorrência

- Aplicação instrumentada com `MODULE`/`ACTION` (`DBMS_APPLICATION_INFO` ou atributos do driver): acha-se o SQL de cada tela em segundos ([conectividade](../17-conectividade/README.md)).
- Linha de base de buffers por execução dos SQL críticos, guardada e comparada.
- Revisão de SQL com a pergunta "este literal tem o tipo da coluna?" e "este laço podia ser um SQL?".

## Veja também

- [Como o Oracle executa](../11-performance/01-como-o-oracle-executa.md)
- [DISPLAY_CURSOR](../11-performance/03-display-cursor.md) e [lendo um plano](../11-performance/04-lendo-um-plano.md)
- [Bind variables](../11-performance/07-bind-variables.md)
- [SQL lento em PL/SQL](../11-performance/09-sql-lento-em-plsql.md)
- [BULK COLLECT e FORALL](../09-plsql-avancado/08-bulk-collect-forall.md)
- [Playbook 09 — Sessões e bloqueios](09-sessoes-e-bloqueios.md)
- [Kit de diagnóstico](../kit/README.md)
