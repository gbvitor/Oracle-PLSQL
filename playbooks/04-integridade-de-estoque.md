# Playbook 04 — Integridade de estoque e movimentações

Estoque é o lugar onde o mesmo fato vive em dois lugares: no **saldo** (uma linha por produto e local, lida pelas telas) e nos **movimentos** (o histórico que deveria explicar o saldo). Quando os dois discordam, o usuário vê saldo que não existe, venda bloqueada sem motivo ou inventário que nunca fecha. Este playbook prova a divergência, localiza o momento em que ela nasceu e corrige com backup e plano de retorno.

Script: [04-integridade-de-estoque.sql](04-integridade-de-estoque.sql) — monta um estoque com cinco defeitos plantados e acha cada um. Laboratório completo do mesmo desenho: [mini-projeto 01 — Controle de estoque](../16-mini-projetos/01-estoque/README.md).

## Sintoma típico

- "O sistema diz que tem 15 unidades e na prateleira tem 10."
- Saldo negativo em produto que não permite negativo, ou bloqueio de venda com saldo "positivo".
- Disponível (saldo − reservas) negativo ou muito abaixo do físico.
- Inventário ajustado na semana passada e já divergente de novo.
- Kardex (extrato do produto) com saldo final diferente do saldo da tela.

## Perguntas iniciais

1. Qual é a **fonte da verdade** no sistema: os movimentos (e o saldo é derivado) ou o saldo (e os movimentos são só log)? Em quase todo ERP são os movimentos; confirme.
2. Quem grava o saldo: uma rotina única, triggers nos movimentos, várias rotinas? ([playbook 01](01-estrutura-desconhecida.md), parte 3)
3. A divergência é de **um** produto/local ou generalizada? Desde quando?
4. Há reservas, empenhos, pedidos em separação ou lotes que entram na conta do disponível?
5. Houve carga, importação, cancelamento em massa ou reprocessamento recente?

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Saldo gravado diverge da soma dos movimentos | Consulta 1: `FULL OUTER JOIN` saldo × soma | Nenhuma linha divergente |
| Caminho que grava movimento sem atualizar saldo (ou o contrário) | Divergência = exatamente um movimento; data do movimento coincide com rotina nova/importação | Soma confere |
| Concorrência: duas sessões leram o mesmo saldo e gravaram por cima (*lost update*) | Divergência aparece em produtos de alto giro, em horários de pico; rotina lê saldo sem `FOR UPDATE` | Rotina trava a linha do saldo ([estoque, decisões](../16-mini-projetos/01-estoque/README.md)) |
| Saídas lançadas antes da entrada (negativo intermediário) | Kardex recalculado com `SUM() OVER` mostra saldo < 0 em algum ponto | Saldo acumulado nunca negativo |
| Ordem de movimentos no mesmo dia não determinística | Dois movimentos com a mesma data e kardex diferente conforme o desempate | Desempate estável (id, hora) |
| Movimento sem documento de origem (ajuste manual, carga) | Consulta 4 | Todo movimento tem origem |
| Reserva presa (pedido entregue/cancelado ainda reservando) | Consulta 5: reserva ativa + pedido em status final | Reservas só de pedidos em aberto |
| Unidade de medida ou fator de conversão errado | Divergência em múltiplos exatos (12, 1000) | Mesma unidade em toda a cadeia |
| Cancelamento que não estornou o movimento | Documento cancelado com movimento sem estorno correspondente | Todo cancelado tem par de estorno |

## Coleta de evidências

1. **Saldo × movimentos, nos dois sentidos.** O `FULL OUTER JOIN` acha três situações diferentes, cada uma com causa e correção próprias:

   ```
   ID_PRODUTO ID_DEPOSITO SALDO_GRAVADO SALDO_MOVIMENTOS SITUACAO
            1           1            15               10 DIVERGENTE
            3           2             7                  SALDO SEM MOVIMENTO
            4           1                             12 MOVIMENTO SEM SALDO
   ```

2. **Kardex recalculado.** O saldo depois de cada movimento, com `SUM(sinal * quantidade) OVER (PARTITION BY produto, local ORDER BY data, id ROWS UNBOUNDED PRECEDING)`. Dois detalhes decidem se o kardex é confiável:
   - **Desempate no `ORDER BY`.** Sem `id_movimento`, dois movimentos no mesmo dia empatam e o saldo intermediário muda de uma execução para outra.
   - **`ROWS` em vez do padrão `RANGE`.** Com `RANGE` (o padrão quando há `ORDER BY`), linhas empatadas recebem o mesmo acumulado ([janelas analíticas](../04-funcoes/09-analiticas-janelas.md)).
3. **Primeiro momento negativo.** Agrupar o kardex por produto/local e pegar o primeiro movimento com saldo < 0 diz **quando** e **com qual documento** o problema nasceu. É a pergunta que leva à causa (a rotina que rodou naquele dia).
4. **Movimentos sem origem.** Movimento sem documento não é necessariamente erro (ajuste de inventário), mas é sempre o primeiro suspeito.
5. **Reservas presas.** Reserva ativa de pedido entregue, faturado, cancelado ou inexistente. É a causa mais comum de "disponível negativo com saldo positivo".
6. **Disponível negativo.** Saldo − reservas ativas < 0 junta os dois problemas.

Em produção, rode primeiro para **um** produto (o da reclamação), depois para o depósito, depois para tudo, de preferência em horário de baixo uso: a soma de todos os movimentos é uma leitura completa da maior tabela do estoque.

## Árvore de decisão

```mermaid
flowchart TD
    A[Saldo não bate] --> B{Saldo = soma dos movimentos?}
    B -->|não| C[Kardex recalculado: quando divergiu?]
    C --> D{Divergência = um movimento?}
    D -->|sim| E[Rotina que gravou o movimento sem atualizar saldo]
    D -->|não, acumulada| F[Concorrência ou rotina que grava saldo direto]
    B -->|sim| G{Físico diferente do sistema?}
    G -->|sim| H[Movimento faltando: entrada não lançada, cancelamento sem estorno, unidade]
    G -->|não| I{Disponível errado?}
    I -->|sim| J[Reservas presas ou empenhos]
    I -->|não| K[Tela calcula diferente: playbook 03]
```

## Correção mínima e segura

A correção do script segue a ordem que vale para qualquer correção de dado:

1. **Backup das linhas que vão mudar** (`CREATE TABLE ... AS SELECT`), com data. É o plano de retorno.
2. **Corrigir a partir da fonte de verdade** (os movimentos), num único `MERGE`: atualiza divergentes, insere faltantes e zera o saldo sem movimento. Zerar em vez de apagar é decisão de negócio: a tela pode esperar a linha.
3. **Validar antes do `COMMIT`**: a consulta de divergência precisa voltar vazia.
4. `COMMIT`.
5. **Retorno testado**: o script restaura o backup e confere que o estado original voltou. Teste o retorno em homologação antes de precisar dele em produção.

Corrigir o saldo **não corrige a causa**. Se a rotina que gerou a divergência continuar rodando, o problema volta. Ajuste de saldo deveria ser, sempre que o sistema permitir, um **movimento de ajuste** documentado, e não um `UPDATE` no saldo: o kardex continua explicando o saldo.

Reservas presas: liberar (mudar status) em vez de apagar, guardando quem e quando. Antes, confirme com a operação que o pedido realmente não vai mais separar.

Em sistema de terceiros (ERP), correção direta em tabela pode violar suporte e regras internas; prefira a rotina oficial de recálculo do próprio sistema quando ela existir, e use este playbook para provar a necessidade.

## Validação

- Consulta 1 vazia para os produtos corrigidos.
- Kardex sem saldo negativo onde o negócio não permite.
- Contagem física de uma amostra dos produtos corrigidos.
- A mesma verificação rodando de novo depois de alguns dias: se a divergência voltou, a causa continua ativa.

## Como evitar a recorrência

- Um único caminho grava movimento e saldo, na mesma transação, com a linha do saldo travada (`SELECT ... FOR UPDATE`) ou com `UPDATE ... SET quantidade = quantidade + :delta` ([locks](../06-dml-e-transacoes/08-locks.md)).
- `CHECK (quantidade >= 0)` no saldo quando o negócio não aceita negativo: a última barreira ([constraints](../07-ddl-e-objetos/02-constraints.md)).
- Job diário de conferência saldo × movimentos, com alerta e histórico ([automação](../19-automacao-e-dados/README.md)).
- Liberação automática de reservas de pedidos em status final.

## Veja também

- [Mini-projeto 01 — Controle de estoque](../16-mini-projetos/01-estoque/README.md)
- [Funções analíticas: janelas, ROWS × RANGE](../04-funcoes/09-analiticas-janelas.md)
- [MERGE](../06-dml-e-transacoes/05-merge.md)
- [Locks e concorrência](../06-dml-e-transacoes/08-locks.md)
- [FOR UPDATE](../02-clausulas/11-for-update.md)
- [Playbook 05 — Operações entre empresas](05-operacoes-entre-empresas.md)
- [Playbook 11 — Cálculo acumulado divergente](11-calculo-divergente.md)
