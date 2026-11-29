# Catálogo de antipadrões em SQL e PL/SQL

Um antipadrão é uma solução que parece razoável, funciona no teste e cobra o preço depois: em produção, com volume, com concorrência, ou no dia da manutenção. Cada item abaixo traz o **sintoma** que leva a ele no código existente, **por que** é ruim, a **alternativa**, e a **exceção** em que ele é aceitável. Nenhum é proibido em absoluto.

Quatro deles são medidos em [06-antipadroes.sql](06-antipadroes.sql) (**Testado** em 21c XE e 26ai Free).

## Transação e erro

| Antipadrão | Por que é ruim | Alternativa | Exceção legítima |
|---|---|---|---|
| **`COMMIT` dentro de procedure de nível baixo** | Quem chama perde a atomicidade: não consegue desfazer o que já foi confirmado. Duas rotinas "atômicas" chamadas em sequência viram meia operação em caso de erro | `COMMIT` só na borda (serviço, job, tela) e opcional por parâmetro ([arquitetura](01-arquitetura-de-codigo.md)) | Log e auditoria em [transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md) |
| **`COMMIT` a cada linha num laço** | Num laço na **aplicação**, cada `COMMIT` espera a gravação do redo (evento `log file sync`); dentro de PL/SQL, a otimização de commit adia essa espera, e o custo vem mais do trabalho extra e da perda de atomicidade. No script, o laço com `COMMIT` por linha foi o que mais leu e, na maioria das rodadas, o mais lento. Abre também a porta para ORA-01555 se o cursor do laço continua aberto ([fetch across commit](../15-casos-de-uso/11-processamento-em-lote.md)) | Um `COMMIT` no fim, ou a cada lote grande (milhares) com ponto de reinício | Lote muito longo em que o undo não comporta uma transação única: commit por lote, com controle de onde parou |
| **`WHEN OTHERS THEN NULL`** | Esconde o erro **e deixa o trabalho pela metade pendente**: no script, o bloco "termina bem" e 49 de 100 linhas ficam alteradas na transação, esperando o próximo `COMMIT` de qualquer um | Tratar a exceção específica; ou registrar e relançar na borda ([tratamento de erros](02-tratamento-de-erros.md)). O compilador avisa: PLW-06009 | Ignorar um código **específico** e esperado (`IF SQLCODE != -942 THEN RAISE`) |
| **Log de erro com `INSERT` comum** | Some com o rollback da chamada que falhou | Transação autônoma | — |
| **Exceção usada para controle de fluxo normal** | `SELECT INTO` + `WHEN NO_DATA_FOUND` como `IF` em laço de milhões de linhas: caro e ilegível | Junção externa, `MAX()` que devolve `NULL`, cursor | Um registro, onde "não achou" é exceção de verdade |

## Desempenho

| Antipadrão | Por que é ruim | Alternativa | Exceção legítima |
|---|---|---|---|
| **Linha a linha (*slow by slow*)**: cursor + `UPDATE`/`INSERT` por linha | Uma troca de contexto PL/SQL↔SQL por linha; se o laço está na **aplicação**, uma ida e volta de rede por linha, o que multiplica o custo por 10–1000. No script, o laço leu de 3 a 100 vezes mais blocos que o `UPDATE` único | Um comando de conjunto (`UPDATE`, `MERGE`, `INSERT ... SELECT`); se precisa de lógica por linha, [BULK COLLECT / FORALL](../09-plsql-avancado/08-bulk-collect-forall.md) | Regra por linha impossível de expressar em SQL, volume pequeno, ou necessidade de isolar erro por linha (mesmo aí, `FORALL ... SAVE EXCEPTIONS` ou [DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md)) |
| **`SELECT COUNT(*)` para saber se existe** | Conta todas as linhas que casam; no script, 195 leituras contra 3 do `EXISTS`, numa tabela pequena. Cresce com a tabela | `EXISTS`, ou `... AND ROWNUM = 1` | Quando a quantidade é de fato necessária |
| **Função sobre coluna indexada**: `TRUNC(data) = d`, `UPPER(nome) = x`, `NVL(col, 'X') = 'X'` | O índice comum guarda a coluna, não a expressão: no script, `TRUNC` gera `TABLE ACCESS FULL`; a faixa equivalente, `INDEX RANGE SCAN` | Reescrever como faixa (`data >= d AND data < d + 1`); ou índice baseado em função ([índices](../07-ddl-e-objetos/04-indices.md), [quando o índice é usado](../11-performance/06-quando-o-indice-e-usado.md)) | Tabela pequena, ou consulta que leria boa parte da tabela de qualquer jeito |
| **Conversão implícita na coluna**: `coluna_texto = 123` | Vira `TO_NUMBER(coluna) = 123`: sem índice e ORA-01722 na primeira linha com letra | Comparar com o tipo da coluna (`= '123'`). PLW-07204 avisa em PL/SQL | — |
| **Function PL/SQL no `WHERE` ou no `SELECT` de consulta grande** sem necessidade | Troca de contexto por linha; a function não entra no plano; lê dados com consistência por chamada, não por consulta | Expressão SQL, join, `WITH FUNCTION` `[12c+]`, `PRAGMA UDF`, ou `RESULT_CACHE` ([functions](../09-plsql-avancado/02-functions.md)) | Regra complexa reutilizada, volume moderado, function `DETERMINISTIC` com poucos valores distintos |
| **SQL dinâmico concatenado** | Um hard parse por valor (enche a shared pool) e [injeção de SQL](../09-plsql-avancado/09-sql-dinamico.md) | Bind variables (`USING`); `DBMS_ASSERT` para nomes de objeto | Nomes de objeto (não dá bind), validados |
| **`SELECT *` em código** | Coluna nova muda o resultado, quebra `INSERT ... SELECT *` e leva dados desnecessários pela rede | Lista explícita de colunas | Consulta ad hoc; `%ROWTYPE` de cursor sobre a mesma tabela |

## Modelagem e regra

| Antipadrão | Por que é ruim | Alternativa | Exceção legítima |
|---|---|---|---|
| **Regra de negócio complexa em trigger** | Invisível para quem lê a procedure; dispara em carga em massa; [tabela mutante](../09-plsql-avancado/05-tabela-mutante.md); ordem de disparo frágil | Regra na API/serviço; constraint declarativa quando possível | Auditoria, valor derivado simples, garantia que precisa valer para **qualquer** caminho de gravação, inclusive os que não passam pela API |
| **Sequence com expectativa de "sem buraco"** | Sequence tem cache, rollback não devolve número, reinício perde o cache: buracos são **normais** | Numeração sem buraco com tabela de controle e trava ([faturamento](../16-mini-projetos/03-faturamento/README.md)); aceitar buraco onde a lei não exige | Documento fiscal ou legal que exige sequência contínua |
| **`DISTINCT` para "consertar" linha repetida** | Esconde join errado (falta uma condição, relação 1:N não prevista). Valores somados **antes** do `DISTINCT` continuam multiplicados | Corrigir o join; agregar a tabela N antes de juntar ([duplicidades](../05-consultas/08-duplicidades.md)) | Quando "valores distintos" é de fato a pergunta |
| **FK não declarada "por desempenho"** | Órfãos inevitáveis; o otimizador perde informação (join elimination); análise de impacto às cegas | Declarar a FK e indexar a coluna | Cargas de staging, tabelas de terceiros que não se pode alterar ([playbook de órfãos](../playbooks/06-duplicidades-e-orfaos.md)) |
| **FK sem índice** | `DELETE`/`UPDATE` da chave no pai trava a tabela filha inteira | Índice na coluna da FK ([constraints e chaves](../10-dicionario-de-dados/03-constraints-e-chaves.md)) | Pai que nunca tem chave alterada nem linha apagada |
| **Coluna que muda de significado** ("o campo `obs2` agora guarda o código do vendedor") | Dicionário mente; relatórios antigos erram em silêncio | Coluna nova com nome e tipo certos; comentário em `COMMENT ON COLUMN` | — |
| **Data em `VARCHAR2`**, número em texto | Ordenação errada, validação impossível, conversão implícita | Tipo certo | Integração que recebe texto: converter na entrada, guardar tipado |
| **EAV** (entidade-atributo-valor) para tudo | Toda consulta vira pivot; sem tipos, sem constraints | Colunas; JSON validado (`IS JSON`) para o que é de fato variável | Atributos realmente configuráveis pelo usuário final |

## Código

| Antipadrão | Por que é ruim | Alternativa |
|---|---|---|
| Package "util" com tudo | Sem coesão; qualquer mudança invalida todo mundo que a usa | Packages por assunto ([arquitetura](01-arquitetura-de-codigo.md)) |
| Número mágico (`-20017`, `'F'`, `3`) espalhado | Ninguém sabe o que significa nem onde mais aparece | Constantes nomeadas num lugar só; catálogo de erros |
| Código comentado "para o caso de precisar" | Ruído, e o Git já guarda o histórico | Apagar ([versionamento](07-versionamento.md)) |
| Copiar a regra para a tela (BeanShell, Java, JavaScript) **e** para o banco | Duas versões, uma delas desatualizada | Uma fonte da verdade; a tela pode chamar a regra do banco |
| Mesma consulta copiada em cinco relatórios | Correção feita em um, os outros quatro continuam errados | View ou function de tabela com a regra |

## Como usar este catálogo

- Em **revisão de código**: o [checklist](10-comparacao-de-ambientes-e-checklist.md#checklist-de-revisão-de-código) referencia estes itens.
- Em **código legado**: priorize pelo dano. `WHEN OTHERS THEN NULL` e `COMMIT` escondido causam erro de dado; linha a linha causa lentidão. Os primeiros vêm antes.
- Antes de "corrigir" um antipadrão em sistema existente, **meça** (o script mostra como) e confirme que a correção não muda o resultado. Trocar um laço por um `MERGE` sem teste de [conjunto esperado](05-testes.md) é trocar lentidão por erro.

## Veja também

- [Arquitetura de código](01-arquitetura-de-codigo.md)
- [Tratamento de erros](02-tratamento-de-erros.md)
- [SQL lento dentro de PL/SQL](../11-performance/09-sql-lento-em-plsql.md)
- [Bind variables](../11-performance/07-bind-variables.md)
- [Processamento em lote](../15-casos-de-uso/11-processamento-em-lote.md)
- [Playbook: lentidão](../playbooks/08-lentidao.md)
