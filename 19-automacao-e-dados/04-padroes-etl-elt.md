# Padrões de ETL e ELT no Oracle

## ETL ou ELT

- **ETL** (*extract, transform, load*): os dados saem da origem, são transformados numa ferramenta à parte (Informatica, Pentaho, SSIS, um script Python) e só então gravados no destino.
- **ELT** (*extract, load, transform*): os dados chegam crus numa área de staging **dentro do banco** e a transformação é feita em SQL, onde o volume está.

Com Oracle como destino, ELT costuma ganhar: SQL *set-based* (um comando para o lote inteiro) é ordens de grandeza mais rápido que linha a linha, e a lógica fica versionável junto com o schema. ETL externo faz sentido quando a transformação exige o que SQL não faz bem (chamar APIs, bibliotecas de parsing, aprendizado de máquina) ou quando o destino não é Oracle. A base conceitual está em [OLTP, OLAP e data warehouse](../14-sgbds/04-oltp-olap-e-data-warehouse.md).

## O pipeline

```mermaid
flowchart LR
    O[(Origem)] -->|"marca d'água"| X[Extrair + validar<br/>INSERT FIRST]
    X -->|válidas| S[(Staging<br/>por lote)]
    X -->|motivo| R[(Rejeitadas<br/>por lote)]
    S --> M[Carregar<br/>MERGE idempotente]
    M --> D[(Destino)]
    M --> C{Reconciliar<br/>contagem e soma}
    C -->|confere| K[Avançar marca<br/>COMMIT]
    C -->|diverge| E[ROLLBACK<br/>lote = ERRO]
    K --> L[(Lote = OK)]
```

O script [04-padroes-etl-elt.sql](04-padroes-etl-elt.sql) implementa exatamente isso num package de cem linhas, sobre o schema de exemplo, e mostra três execuções: a primeira carga, uma execução sem novidades e um reprocessamento.

## As peças e por que existem

| Peça | O que faz | Sem ela |
|---|---|---|
| **Tabela de controle** (marca d'água) | Guarda até onde já se carregou; trava a linha (`FOR UPDATE`) durante a execução | Carga completa todo dia, ou duas execuções simultâneas carregando o mesmo intervalo |
| **Tabela de lote** | Uma linha por execução: início, fim, situação, contagens, somas, mensagem; gravada em transação autônoma | "Rodou ontem?" e "quantas linhas entraram?" sem resposta; falha sem registro |
| **Staging por lote** | Cópia crua do que foi lido, com `id_lote` | Impossível auditar o que a origem mandou; reconciliação sem base |
| **Rejeitadas com motivo** | Linha inválida não para a carga e fica explicada | Ou a carga para inteira, ou a linha some em silêncio |
| **`MERGE` pela chave natural** | Insere o novo, atualiza só o que mudou | Reprocessar duplica |
| **Reconciliação** | Contagem e soma da staging = destino, senão `ROLLBACK` | Carga "OK" com dado faltando |
| **Linhagem** (`id_lote` no destino) | Diz qual lote gravou cada linha por último | Investigar um valor errado vira arqueologia |

### Extração com validação numa passada

```sql
INSERT FIRST
    WHEN motivo IS NOT NULL THEN INTO tmp_rej_vendas (...) VALUES (...)
    ELSE                         INTO tmp_stg_vendas (...) VALUES (...)
SELECT o.*,
       CASE WHEN pr.id_produto IS NULL THEN 'produto inexistente'
            WHEN o.quantidade <= 0      THEN 'quantidade nao positiva' END AS motivo
  FROM origem o
  LEFT JOIN produtos pr ON pr.id_produto = o.id_produto
 WHERE o.data_pedido > :marca;
```

Um comando, uma leitura da origem, cada linha num dos dois destinos ([INSERT ALL e FIRST](../06-dml-e-transacoes/02-insert-all-first.md)). As regras de validação ficam legíveis num `CASE`, e a ordem dos `WHEN` define qual motivo aparece quando há mais de um.

### Idempotência

Rodar de novo o mesmo intervalo deve dar o mesmo destino. Três técnicas, da mais simples à mais geral:

| Técnica | Quando |
|---|---|
| **Apagar e regravar** o intervalo (`DELETE WHERE data BETWEEN ...` + `INSERT`) | Destino particionado por data, ou intervalo pequeno |
| **`MERGE` pela chave natural** com condição de mudança | Caso geral ([carga incremental com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md)) |
| **Troca de partição** | Grande volume, carga por período fechado |

**Testado** (21c e 26ai): voltar a marca para o início e rodar de novo leu as 18 linhas, gravou 0 e a fato continuou com 16 linhas e o mesmo total.

### Reconciliação

A pergunta é "o destino tem o que a origem mandou?", e a resposta precisa de números, não de "não deu erro":

- **Contagem** de linhas e **soma** de uma medida (valor) entre staging e destino, pela chave.
- Entre a origem real e a staging, quando possível (outro banco, arquivo): contagem do arquivo, total de controle enviado pelo parceiro.
- Divergência = `RAISE_APPLICATION_ERROR` + `ROLLBACK` + lote em `ERRO`. Carga parcial silenciosa é pior que carga que falha.

O roteiro para investigar uma divergência que já aconteceu é o [playbook 03](../playbooks/03-divergencia-de-dados.md).

### A marca d'água

A marca avança para o **maior valor carregado**, não para `SYSDATE`: o que for alterado na origem durante a carga entra na próxima. No script, as duas linhas rejeitadas (de novembro) voltam em toda execução, porque a marca para em 30/10, a última data **carregada**. É uma decisão: rejeição recorrente fica visível até alguém corrigir a origem. A alternativa — avançar a marca também sobre as rejeitadas — esconde o problema depois do primeiro dia.

Limitações conhecidas (detalhadas em [carga incremental com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md)): exclusões na origem não aparecem, e a coluna de data precisa ser confiável (preenchida por trigger ou aplicação em toda alteração, sem atraso de commit).

## Carga direta e volume

| Recurso | Ganho | Custo / restrição |
|---|---|---|
| `INSERT /*+ APPEND */ ... SELECT` | Grava acima da marca d'água, sem passar pelo buffer cache; com `NOLOGGING`, redo mínimo | Trava a tabela até o `COMMIT`; até o 21c a própria sessão não lê a tabela antes do commit (ORA-12838); triggers e FKs ativas convertem em carga convencional ([INSERT](../06-dml-e-transacoes/01-insert.md)) |
| `NOLOGGING` | Menos redo | Dado não recuperável por backup/standby até o próximo backup: decisão de DBA |
| Índices desligados durante a carga (`UNUSABLE` + `REBUILD`) | Carga muito mais rápida em tabela grande | Consultas sem índice no meio-tempo; índice único não pode ficar `UNUSABLE` se houver DML |
| `DML error logging` | Linha ruim não derruba o comando | Não registra violação de chave única em carga direta ([LOG ERRORS](../06-dml-e-transacoes/10-dml-error-logging.md)) |
| Troca de partição (`EXCHANGE PARTITION`) | Carga de um período entra em segundos, por dicionário | Exige **Partitioning** (Enterprise Edition, opção paga; incluída no XE e no Free) — em SE, ORA-00439 |

**Testado**: no 26ai, a consulta à tabela logo após o `INSERT /*+ APPEND */`, antes do commit, devolveu as 16 linhas; no 21c, ORA-12838. A restrição foi relaxada no 23ai. Código que precisa rodar no 19c não pode contar com isso.

### Troca de partição

```sql
ALTER TABLE fato_vendas EXCHANGE PARTITION p_2026_10 WITH TABLE carga_2026_10;
```

A tabela de carga, com a mesma estrutura, é preparada e validada com calma; a troca só reescreve o dicionário. A partição passa a conter os dados da tabela de carga, e a tabela de carga passa a conter o que estava na partição (o que permite desfazer trocando de novo). `WITHOUT VALIDATION` pula a conferência de que todas as linhas cabem na partição: mais rápido, e perigoso se a carga tiver uma linha fora do mês. Índices locais precisam existir iguais na tabela de carga (`INCLUDING INDEXES`). Visão geral em [particionamento](../07-ddl-e-objetos/11-particionamento.md).

## Quando não fazer no banco

**Depende do contexto**. Transformar fora tem vantagem quando: a origem é uma API paginada, a transformação usa bibliotecas que o PL/SQL não tem, o destino não é Oracle, ou a equipe de dados já opera outra plataforma. Critérios em [quando não usar PL/SQL](../18-integracoes/10-quando-nao-usar-plsql.md). Mesmo nesses casos, a staging com lote, a reconciliação e o `MERGE` idempotente continuam sendo o jeito certo de **chegar** ao Oracle.

## Armadilhas

- **Commit no meio sem retomada**: commit por bloco exige saber o que já foi feito ([processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)). O pipeline do script é uma transação só, adequada a lotes que cabem no undo.
- **Staging sem limpeza** cresce para sempre. Política de retenção por lote (apagar lotes OK com mais de N dias), ou staging particionada por data.
- **Validação só por tipo**: o arquivo pode estar bem formado e errado (pedido duplicado, cliente de outra empresa, valor com sinal trocado). Regras de negócio entram no `CASE` de validação.
- **`MERGE` com chave repetida na origem**: ORA-30926. Validar unicidade na staging antes ([MERGE](../06-dml-e-transacoes/05-merge.md)).
- **Job concorrente**: o `FOR UPDATE` na tabela de controle serializa execuções do mesmo processo. Sem ele, duas execuções leem a mesma marca.

## Documentação oficial

- [Data Warehousing Guide — Loading and Transformation](https://docs.oracle.com/en/database/oracle/oracle-database/19/dwhsg/loading-transformation.html)
- [SQL Language Reference — INSERT (multitable)](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/INSERT.html)
- [SQL Language Reference — MERGE](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/MERGE.html)
- [VLDB and Partitioning Guide — Exchanging Partitions](https://docs.oracle.com/en/database/oracle/oracle-database/19/vldbg/maintenance-partition-tables-indexes.html)
- [Database Licensing Information User Manual](https://docs.oracle.com/en/database/oracle/oracle-database/19/dblic/index.html) — o que cada edição inclui

## Veja também

- [Carga de arquivos](03-carga-de-arquivos.md) — de onde a staging costuma vir
- [DBMS_SCHEDULER em produção](01-scheduler-em-producao.md) e [cadeias](02-cadeias-e-dependencias.md) — como o pipeline é disparado
- [Processamento paralelo](05-processamento-paralelo.md)
- [Padrões de integração (outbox, fila)](../18-integracoes/09-padroes-de-integracao.md)
- [Playbook 03 — divergência de dados](../playbooks/03-divergencia-de-dados.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
