# Instrumentação e observabilidade

Um processo PL/SQL sem instrumentação, quando fica lento ou falha às 3 da manhã, deixa uma pergunta sem resposta: **o que ele estava fazendo?** Instrumentar é fazer o código contar, enquanto roda, em que etapa está, quanto já fez e quanto cada etapa custou, de um jeito que o DBA e você consigam ler sem mexer no código.

O [log de execução](../16-mini-projetos/04-log-e-auditoria/README.md) responde "o que aconteceu"; este tópico acrescenta "o que está acontecendo agora" e "quanto custou".

## Os quatro sinais

| Sinal | Mecanismo | Quem lê | Onde |
|---|---|---|---|
| **Quem/o quê** está rodando | `DBMS_APPLICATION_INFO.SET_MODULE` / `SET_ACTION` | DBA, monitoramento, AWR/ASH | `V$SESSION.MODULE/ACTION`, `V$SQL.MODULE`, relatórios de desempenho |
| **Qual execução** (correlação) | `SET_CLIENT_INFO`, ou `DBMS_SESSION.SET_IDENTIFIER` | Você, ao cruzar sessão, log e métrica | `V$SESSION.CLIENT_INFO`, `CLIENT_IDENTIFIER`, `SYS_CONTEXT('USERENV', ...)` |
| **Quanto falta** | `DBMS_APPLICATION_INFO.SET_SESSION_LONGOPS` | Quem está esperando o processo | `V$SESSION_LONGOPS` (`SOFAR`, `TOTALWORK`, `TIME_REMAINING`) |
| **Quanto custou** | Tabela de métricas por etapa: tempo, linhas, leituras lógicas | Você, comparando execuções ao longo do tempo | Tabela própria |

```mermaid
sequenceDiagram
    participant P as Processo
    participant S as V$SESSION / V$SQL
    participant L as V$SESSION_LONGOPS
    participant M as Tabela de métricas
    P->>S: SET_MODULE('CARGA', 'inicio'), CLIENT_INFO('exec=42')
    P->>S: SET_ACTION('ler_pedidos')
    loop a cada lote
        P->>L: SET_SESSION_LONGOPS(sofar, totalwork)
    end
    P->>M: etapa, segundos, linhas, leituras (autônomo)
    P->>S: SET_MODULE(NULL, NULL) ao terminar
```

## Módulo e ação

- `MODULE` identifica o processo (`CARGA_PRECOS`, `FATURAMENTO_LOTE`); `ACTION`, a etapa (`ler_arquivo`, `gravar_lote_12`). Até 48 e 32 bytes, respectivamente (**Documentado**, *DBMS_APPLICATION_INFO*).
- O SQL executado com o módulo ligado fica marcado em `V$SQL.MODULE` e `ACTION` (o valor do momento do primeiro parse do cursor). O script mostra o `UPDATE` da etapa `marcar_revisados` e o `SELECT` executado 24 vezes na etapa `ler_pedidos`, cada um com sua ação. Assim, o DBA que vê um SQL caro descobre de qual processo e etapa ele veio sem procurar no código.
- ASH e AWR agregam por módulo e ação, mas exigem o **Diagnostics Pack** (licença da Enterprise Edition). `V$SESSION` e `V$SQL` não.
- Ações muito finas (uma por linha processada) custam: cada chamada é uma ida ao servidor se vier da aplicação. Uma por etapa ou por lote é o bastante.

## Correlação: um id por execução

Gere um id no início (sequence) e coloque-o em todo lugar: `CLIENT_INFO` da sessão, cada linha de log, cada linha de métrica, a mensagem de erro que vai para o usuário ([tratamento de erros](02-tratamento-de-erros.md)). Com isso, "o job de ontem às 3h falhou" vira `WHERE id_execucao = 1234` em todas as tabelas.

Quando a chamada vem de fora (API REST, aplicação web), propague o id da requisição: a aplicação chama `DBMS_SESSION.SET_IDENTIFIER(id_requisicao)` ou `SET_CLIENT_INFO` ao pegar a conexão do pool. Drivers modernos (JDBC, python-oracledb, node-oracledb) têm atributos de conexão para módulo, ação, client info e client identifier que vão junto com a próxima chamada, sem ida extra ao servidor.

`CLIENT_IDENTIFIER` tem um papel a mais: identificar o **usuário da aplicação** quando todos entram no banco com o mesmo usuário técnico. Ele aparece em `V$SESSION`, na auditoria unificada e em `SYS_CONTEXT('USERENV', 'CLIENT_IDENTIFIER')`, onde triggers de [auditoria](../15-casos-de-uso/06-auditoria-com-trigger.md) podem lê-lo.

## Progresso em V$SESSION_LONGOPS

O Oracle já publica ali operações longas próprias (full scan grande, ordenação, Data Pump). `SET_SESSION_LONGOPS` permite publicar as suas, com `SOFAR`, `TOTALWORK` e `UNITS`; o banco calcula `TIME_REMAINING` pela taxa até o momento.

Detalhes que o script mostra:

- A primeira chamada usa `rindex => DBMS_APPLICATION_INFO.SET_SESSION_LONGOPS_NOHINT`; as seguintes devolvem o `rindex` e o `slno` recebidos.
- **Testado**: no 26ai, as chamadas atualizaram a mesma linha, como a documentação descreve; no **21c XE 21.3**, cada chamada criou uma linha nova. Consultar a linha de maior `SOFAR` (ou a mais recente) funciona nos dois.
- Publicar a cada lote, não a cada linha.

## Métricas por etapa

Tempo sozinho engana (depende da carga do servidor naquele momento). Junto dele, guarde:

| Métrica | Fonte | Por quê |
|---|---|---|
| Linhas processadas | `SQL%ROWCOUNT`, contadores | Distingue "ficou lento" de "veio o dobro de dados" |
| Leituras lógicas | `V$MYSTAT`, estatística `session logical reads` (diferença entre início e fim) | Medida de trabalho mais estável que o tempo; um salto indica plano que mudou ([performance](../11-performance/README.md)) |
| Tempo | `SYSTIMESTAMP` no início e no fim | O que o usuário sente |

Gravadas em **transação autônoma**, as métricas sobrevivem ao `ROLLBACK` do processo, como o script mostra. Com algumas semanas de histórico, uma consulta simples (média e desvio por etapa) diz se a execução de hoje está fora do normal, sem ferramenta paga.

Ler `V$MYSTAT` de dentro de uma package exige privilégio **direto** (`SELECT ANY DICTIONARY` ou `GRANT SELECT ON v_$mystat`), não por role: rotinas `AUTHID DEFINER` ignoram roles ([AUTHID](../09-plsql-avancado/14-authid.md)). O usuário de estudo de [00-ambiente](../00-ambiente/README.md) recebe o direto.

## Pool de conexões: limpe ao terminar

Módulo, ação, client info e client identifier ficam na **sessão**. Com pool, a sessão é reaproveitada pela próxima requisição, que herda as marcas da anterior e "aparece" como um processo que já acabou. O processo instrumentado termina com `SET_MODULE(NULL, NULL)`, `SET_CLIENT_INFO(NULL)`, `DBMS_SESSION.CLEAR_IDENTIFIER`, inclusive no caminho de erro. Pacotes com estado têm o mesmo problema ([arquitetura de código](01-arquitetura-de-codigo.md)).

## Exemplo executável

[03-instrumentacao.sql](03-instrumentacao.sql) cria `tmp_instr` (iniciar, etapa, fim_etapa, progresso, finalizar), roda um processo de duas etapas e mostra o que aparece em `V$SESSION`, `V$SESSION_LONGOPS`, `V$SQL` e na tabela de métricas, antes e depois do `ROLLBACK`. **Testado** em 21c XE e 26ai Free.

## Armadilhas

- **Function privada em SQL**: uma function declarada só no body não pode ser chamada dentro de um comando SQL da própria package (PLS-00231). Calcule antes em PL/SQL e passe a variável (o script faz isso em `gravar`).
- **Instrumentação que derruba o processo**: falha ao gravar a métrica não deve parar o faturamento. Decida, e trate dentro do `gravar`.
- **Excesso de log em DEBUG** ligado em produção e esquecido: o log vira o maior consumidor de I/O. Nível por sessão, desligado por padrão.
- **`DBMS_OUTPUT` como instrumentação**: só aparece no fim, só para quem executou, e some em job ([debugging](04-debugging.md)).
- **Dado sensível no contexto** do log (CPF, valores) vira vazamento num lugar que muita gente lê.

## Documentação oficial

- [PL/SQL Packages and Types Reference — DBMS_APPLICATION_INFO](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_APPLICATION_INFO.html)
- [PL/SQL Packages and Types Reference — DBMS_SESSION](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_SESSION.html)
- [Database Reference — V$SESSION](https://docs.oracle.com/en/database/oracle/oracle-database/19/refrn/V-SESSION.html)
- [SQL Tuning Guide — Performing Application Tracing](https://docs.oracle.com/en/database/oracle/oracle-database/19/tgsql/performing-application-tracing.html)

## Veja também

- [Mini-projeto: log e auditoria genéricos](../16-mini-projetos/04-log-e-auditoria/README.md)
- [Sessões: quem está conectado e o que está fazendo](../13-administracao/06-sessoes.md)
- [Pacotes nativos: DBMS_APPLICATION_INFO](../09-plsql-avancado/16-pacotes-nativos.md)
- [Visões V$](../10-dicionario-de-dados/09-visoes-v.md)
- [Arquitetura de tratamento de erros](02-tratamento-de-erros.md)
- [Debugging](04-debugging.md)
