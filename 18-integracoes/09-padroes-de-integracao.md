# Padrões de arquitetura de integração

Como dois sistemas trocam informação sem perder, duplicar ou travar dados. Os padrões abaixo aparecem em qualquer ERP integrado a e-commerce, transportadora, banco, BI ou sistema fiscal.

Script: [09-outbox-e-fila.sql](09-outbox-e-fila.sql) — outbox com consumidor `SKIP LOCKED`, retentativa com espera crescente e destino idempotente. **Testado** em 21c XE e 26ai Free.

## Síncrono ou assíncrono

| | Síncrono (chamada direta, espera a resposta) | Assíncrono (evento, fila, tabela intermediária) |
|---|---|---|
| Quando | Preciso da resposta para continuar (cotação de frete na tela, validação de crédito) | Só preciso que o outro lado fique sabendo (pedido faturado, estoque mudou) |
| Acoplamento | Se o outro sistema cai, eu caio junto | Cada lado segue; o atraso é absorvido pela fila |
| Consistência | Imediata, mas sem atomicidade entre os sistemas | Eventual; exige idempotência e reprocessamento |
| Risco no Oracle | Transação com locks esperando a rede ([tópico 07](07-http-de-dentro-do-banco.md)) | Fila crescendo sem ninguém ver; eventos fora de ordem |

**Recomendação**: assíncrono por padrão para notificar; síncrono só quando a resposta é necessária agora e a chamada tem timeout curto.

## Outbox: o evento faz parte da transação

Problema: o pedido é faturado e o sistema de logística precisa saber. Se a aplicação grava no banco e depois chama a API, uma falha entre os dois passos perde o aviso; se chama a API antes, avisa um faturamento que pode ser desfeito.

Solução: gravar o evento numa tabela (`outbox`) **na mesma transação** da mudança. Ou as duas coisas acontecem, ou nenhuma. Um consumidor separado lê a outbox e entrega.

```mermaid
sequenceDiagram
    participant App as Transação de negócio
    participant DB as Oracle
    participant J as Consumidor (job ou serviço)
    participant D as Destino
    App->>DB: UPDATE pedidos + INSERT outbox
    App->>DB: COMMIT (atômico)
    loop a cada N segundos
        J->>DB: SELECT ... FOR UPDATE SKIP LOCKED (lote)
        J->>D: entrega (HTTP, fila, arquivo)
        alt sucesso
            J->>DB: marca ENVIADO
        else falha
            J->>DB: tentativas+1, próxima em 2^n min
        end
        J->>DB: COMMIT
    end
```

O que o script comprova:

1. **Produtor idempotente**: `UNIQUE (tipo, chave)` + `DUP_VAL_ON_INDEX` ignorado — publicar o mesmo fato duas vezes gera um evento.
2. **Destino fora do ar**: os 2 eventos ficam `PENDENTE`, `tentativas = 1`, `proxima_em` no futuro e `ultimo_erro = ORA-20010`. Depois de 5 tentativas, `ERRO` — e alguém precisa ser avisado (monitorar a contagem de `ERRO` e a idade do pendente mais antigo).
3. **Destino de volta**: `processar` trata 2; a segunda chamada trata 0.
4. **Reentrega** (o consumidor caiu depois de entregar e antes de marcar): o evento volta a `PENDENTE`, é entregue de novo e o destino continua com 2 linhas, porque a **entrada** dele (`inbox`) tem a chave da mensagem como PK.

Decisões do desenho:

- **`FOR UPDATE SKIP LOCKED`** permite vários consumidores em paralelo sem pegar o mesmo evento e sem esperar uns pelos outros. O limite do lote vai no `FETCH ... LIMIT`, não em `ROWNUM` ([FOR UPDATE](../02-clausulas/11-for-update.md)).
- **Savepoint por evento**: a falha de um evento não desfaz os outros do lote.
- **Entrega "pelo menos uma vez"**: sem transação distribuída, sempre existe a janela entre entregar e marcar. A garantia de "uma vez só" vem da **idempotência do destino**, não do remetente.
- **Ordem**: com paralelismo e retentativa, eventos podem chegar fora de ordem. Se a ordem importa por entidade (todos os eventos do pedido 1022), particione por chave ou leve a versão/sequência no payload e deixe o destino descartar o que for mais velho.
- **Limpeza**: outbox cresce para sempre; um job apaga (ou particiona e descarta) os `ENVIADO` antigos.
- **Quem consome**: um job `DBMS_SCHEDULER` que chama `processar` ([19 — Automação e dados](../19-automacao-e-dados/README.md)) ou um serviço externo (Python/Java) que faz o mesmo `SELECT ... SKIP LOCKED` e a entrega HTTP fora do banco — a segunda opção tira a rede da sessão do banco.

## Tabela de entrada (inbox) e webhooks recebidos

O espelho da outbox: o que chega de fora (webhook, arquivo, mensagem) é gravado **bruto**, com a chave da mensagem como PK, e respondido rápido (HTTP 200/202). O processamento — validação, `JSON_TABLE`, `MERGE` — roda depois, num job, com status por mensagem (`RECEBIDA`, `PROCESSADA`, `REJEITADA` + motivo). Ganhos: reentrega do parceiro não duplica efeito; erro de regra não perde a mensagem; dá para reprocessar depois de corrigir o código. Quem recebe o HTTP pode ser o [ORDS](08-ords.md) ou um serviço da aplicação. Validação de entrada: [JSON e XML na fronteira](06-json-e-xml-na-fronteira.md).

## Fila nativa: Advanced Queuing e Transactional Event Queues

O Oracle tem fila transacional própria: **Advanced Queuing (AQ)** — `DBMS_AQADM` para criar (`CREATE_QUEUE_TABLE`, `CREATE_QUEUE`, `START_QUEUE`), `DBMS_AQ.ENQUEUE`/`DEQUEUE` para usar. Enfileirar faz parte da transação (como a outbox), o `DEQUEUE` pode esperar mensagem sem polling, há retentativa e fila de exceção nativas, e clientes JMS/Java, Python e Node conseguem consumir. As filas particionadas para alto volume (*sharded queues* no 19c) passaram a se chamar **Transactional Event Queues (TxEventQ)** no 21c, com API Kafka-compatível nas versões mais novas. Disponível nas edições do banco sem licença extra para o uso básico — confira o guia de licenciamento para recursos avançados (propagação, integração com Kafka).

AQ × outbox em tabela: AQ dá espera sem polling, retentativa e propagação prontas; a outbox é uma tabela comum que qualquer pessoa consulta, versiona, monitora e entende. **Depende do contexto**: muitos consumidores e volume alto favorecem AQ/TxEventQ; integração simples com poucos eventos por minuto costuma ficar mais clara com outbox. **Não executado** no laboratório (exige `AQ_ADMINISTRATOR_ROLE` ou `EXECUTE` em `DBMS_AQADM`).

## Captura de mudanças (CDC)

Quando não dá para mexer na aplicação de origem (ERP fechado), as mudanças podem ser capturadas do banco:

| Técnica | Como | Custo / risco |
|---|---|---|
| Trigger gravando em tabela de log | Trigger `AFTER` em cada tabela | Simples; acrescenta custo a cada DML e é invisível para quem mantém a origem ([auditoria com trigger](../15-casos-de-uso/06-auditoria-com-trigger.md)) |
| Coluna de data de alteração + consulta incremental | `WHERE alterado_em > :ultima_carga` | Barato; perde exclusões e alterações que não atualizam a coluna; cuidado com transações longas commitadas depois da marca |
| `ORA_ROWSCN` | Pseudocoluna com o SCN aproximado da última mudança do bloco (ou da linha, com `ROWDEPENDENCIES`) | Sem tocar na origem; granularidade de bloco por padrão |
| LogMiner (`DBMS_LOGMNR`) | Lê os redo logs | Exige supplemental logging; feito para análise, não para replicação contínua |
| Oracle GoldenGate / ferramentas de CDC de terceiros | Leem o redo continuamente | **Licença** à parte (GoldenGate); robusto para replicação e streaming |

Comparação de tabelas para conferir o resultado de qualquer integração: [comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md).

## Reprocessamento e observabilidade

Toda integração assíncrona precisa responder, a qualquer momento:

- Quantos eventos estão pendentes e qual a idade do mais antigo?
- Quantos estão em erro, com qual mensagem?
- Como reprocessar um evento (ou um intervalo) depois de corrigir a causa?

Isso é uma consulta na outbox/inbox — se a integração não tem tabela de controle, não tem resposta. Investigação de falha em job: [playbooks](../playbooks/README.md).

## Veja também

- [FOR UPDATE, NOWAIT, SKIP LOCKED](../02-clausulas/11-for-update.md)
- [Processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)
- [Carga incremental com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md)
- [Log e auditoria genéricos (mini-projeto)](../16-mini-projetos/04-log-e-auditoria/README.md)
- [DBMS_SCHEDULER](../13-administracao/08-dbms-scheduler.md)
- [HTTP de dentro do banco](07-http-de-dentro-do-banco.md)

## Documentação oficial

- [Database Advanced Queuing User's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/adque/index.html)
- [PL/SQL Packages and Types Reference 19c — DBMS_AQ](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_AQ.html)
- [Database Utilities 19c — LogMiner](https://docs.oracle.com/en/database/oracle/oracle-database/19/sutil/oracle-logminer-utility.html)
