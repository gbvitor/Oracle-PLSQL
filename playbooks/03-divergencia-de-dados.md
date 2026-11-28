# Playbook 03 — Divergência entre tela, relatório e tabela

Dois números que deveriam ser iguais não são: o total de vendas da tela não bate com o relatório gerencial, o saldo do financeiro difere do contábil, o painel de BI mostra outro faturamento. Quase sempre os dois lados estão "certos" para a pergunta que cada um responde; a divergência está nos filtros, joins e arredondamentos que cada caminho aplica sem dizer. Este playbook reconcilia os dois caminhos e decompõe a diferença até cada linha ter uma causa.

Script: [03-divergencia-de-dados.sql](03-divergencia-de-dados.sql).

## Sintoma típico

- "O relatório dá R$ 117.348,03 e a tela dá R$ 122.815,43 para o mesmo período."
- A diferença muda conforme o período escolhido, ou aparece só em alguns meses.
- A diferença é de centavos (arredondamento) ou de valores redondos (linhas inteiras faltando).
- Exportação para planilha "não bate" com o sistema.

## Perguntas iniciais

1. Qual é exatamente o **SQL de cada lado**? Tela, relatório (JasperReports, BI) e planilha têm uma consulta por trás; consiga o texto (código do relatório, `V$SQL` pelo `MODULE`, log da ferramenta).
2. Qual é a **definição de negócio** da medida? "Vendas" inclui cancelados? Pedidos em aberto? Frete? Devoluções? Por data de emissão, de faturamento ou de entrega?
3. A diferença é de **contagem** (linhas a mais ou a menos) ou de **valor** (mesmas linhas, valores diferentes)?
4. Os dois lados leem o **mesmo momento** dos dados? Relatório gerado de madrugada contra tela consultada agora; réplica atrasada; materialized view não atualizada.

## Hipóteses comuns

| Hipótese | Como provar | Como descartar |
|---|---|---|
| Filtro implícito de status (cancelado, devolvido, rascunho) | Decomposição por status: um status só de um lado | Mesmos status, mesmas contagens |
| `INNER JOIN` com FK que aceita nulo descarta linhas | Linhas faltantes têm a FK nula; `USER_TAB_COLUMNS.NULLABLE = 'Y'` | FK `NOT NULL` ou join externo nos dois lados |
| Join que multiplica linhas (1:N não previsto) | Contagem por chave de um lado > 1; total inflado por múltiplos exatos | Chave única no lado "1" |
| Data com hora e `BETWEEN` com `DATE` | Linhas faltantes estão no último dia, com hora > 00:00 | Coluna sem hora, ou filtro `>= início AND < fim + 1` |
| Data de referência diferente (emissão × faturamento × entrega) | Linhas na fronteira do período mudam de lado | Mesma coluna de data nos dois SQL |
| Arredondamento por linha × no total | Diferença de centavos distribuída por muitas linhas | Mesma regra de arredondamento ([playbook 11](11-calculo-divergente.md)) |
| Empresa, filial, moeda ou unidade diferentes | Decomposição por empresa/filial | Filtro idêntico |
| Momento da leitura diferente (MV, réplica, cache, carga) | Refazer as duas leituras no mesmo instante; `LAST_REFRESH_DATE` da MV | Diferença persiste lendo tudo ao mesmo tempo |

## Coleta de evidências

O método tem quatro passos, todos de leitura.

### 1. Medir os dois lados com o SQL de cada um

No laboratório, os dois caminhos viraram views temporárias (`tmp_pb03_relatorio` e `tmp_pb03_tela`), cada uma com o filtro de data que o seu lado usa. Isso é o que se faz na vida real: copiar o SQL de cada lado **sem "consertar" nada** e medir.

```
CAMINHO    PEDIDOS      TOTAL
RELATORIO       20  117348,03
TELA            24  122815,43
```

A primeira informação já está aí: diferença de 4 linhas. Não é (só) arredondamento.

### 2. Decompor por dimensão até a diferença se concentrar

Agrupe os dois lados pela mesma dimensão e junte com `FULL OUTER JOIN` (linha que só existe de um lado também precisa aparecer):

```
STATUS    PED_RELATORIO PED_TELA TOT_RELATORIO TOT_TELA DIFERENCA
ABERTO                2        3          2412     5562      3150
CANCELADO                      1                   1798      1798
ENTREGUE             15       17      93856,81 94376,21     519,4
FATURADO              3        3      21079,22 21079,22         0
```

`CANCELADO` só de um lado é filtro de status. Mas `ABERTO` e `ENTREGUE` também diferem, então há outra causa. Repita com a próxima dimensão (mês, empresa, vendedor, tipo de documento) até a diferença cair em poucas linhas. A ordem que costuma render: status → período → empresa/filial → tipo de operação → cliente/produto.

### 3. Descer até a linha e dar causa a cada uma

Pareando por chave (pedido), o script lista as linhas que só a tela tem e **todas** as causas que se aplicam a cada uma:

```
ID_PEDIDO STATUS    MOMENTO         VALOR CAUSA
     1005 ENTREGUE  11/03/25 21:12  139,7 sem vendedor (INNER JOIN)
     1007 CANCELADO 14/04/25 15:25   1798 cancelado
     1012 ENTREGUE  21/08/25 22:05  379,7 sem vendedor (INNER JOIN)
     1024 ABERTO    30/10/26 20:30   3150 sem vendedor (INNER JOIN); hora no ultimo dia (BETWEEN)
```

O pedido 1024 tem **duas** causas: consertar só uma delas não fecha a conta, e quem testar só aquele pedido vai achar que a correção não funcionou. Faça também o caminho inverso (linhas que só o relatório tem, ou mesmo pedido com valor diferente).

### 4. Fechar a conta

A soma do que foi explicado precisa ser igual à diferença total. Resíduo diferente de zero significa causa não achada; não encerre a investigação com resíduo.

```
DIFERENCA EXPLICADO_PELAS_LINHAS RESIDUO
   5467,4                 5467,4       0
```

## Árvore de decisão

```mermaid
flowchart TD
    A[Dois números diferentes] --> B[Obter o SQL real de cada lado]
    B --> C[Medir: contagem e total de cada lado]
    C --> D{Contagens iguais?}
    D -->|não| E[Decompor por dimensão com FULL OUTER JOIN]
    D -->|sim| F[Mesmas linhas, valor diferente: comparar por chave]
    E --> G{Diferença concentrada em poucas linhas?}
    G -->|não| E
    G -->|sim| H[Classificar causa de cada linha]
    F --> I[Arredondamento? fórmula? momento da leitura?]
    H --> J{Resíduo = 0?}
    I --> J
    J -->|não| E
    J -->|sim| K[Decidir com o negócio qual definição é a certa]
```

## Correção mínima e segura

Reconciliação raramente termina em `UPDATE`. O dado costuma estar certo; o que diverge é a **definição**. A correção é:

1. Escrever a definição de negócio da medida (o que entra, o que sai, qual data, qual arredondamento) e validá-la com quem usa o número.
2. Corrigir o SQL do lado errado. No exemplo: `LEFT JOIN` para vendedor opcional, filtro `data_pedido >= :inicio AND data_pedido < :fim + 1`, e exclusão de cancelados explícita **nos dois lados** se a definição for essa.
3. Rodar a reconciliação de novo: diferença zero, ou diferença igual exatamente ao que a definição manda excluir.

Se a causa for dado errado (pedido sem empresa, status inválido), siga o [playbook 06](06-duplicidades-e-orfaos.md) ou o [04](04-integridade-de-estoque.md) para corrigir com backup e plano de retorno.

## Validação

- Reconciliação com resíduo zero em **vários** períodos, não só no que gerou a reclamação (inclua um fim de mês com movimento à noite).
- Os casos de borda conhecidos (venda sem vendedor, cancelado, último dia) conferidos um a um.
- O número novo explicado para quem reclamou, com a lista das linhas que mudaram de lado.

## Como evitar a recorrência

- **Uma fonte da verdade por medida:** uma view (ou função) com a definição oficial, usada pela tela, pelo relatório e pelo BI. Duas cópias do SQL divergem com o tempo.
- Teste de reconciliação automatizado: um job que compara os dois caminhos todo dia e avisa quando a diferença sair do esperado ([automação](../19-automacao-e-dados/README.md)).
- Padrão de filtro de data com `>=` e `<`, nunca `BETWEEN` em coluna com hora ([BETWEEN](../03-expressoes-e-condicoes/10-between.md)).
- Revisão de código que pergunte, em todo `INNER JOIN`: "a FK pode ser nula?"

## Veja também

- [Outer join](../05-consultas/02-outer-join.md) e [inner join](../05-consultas/01-inner-join.md)
- [BETWEEN e datas com hora](../03-expressoes-e-condicoes/10-between.md)
- [Datas e intervalos](../03-expressoes-e-condicoes/04-datas-e-intervalos.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
- [Operadores de conjunto (MINUS)](../05-consultas/06-operadores-de-conjunto.md)
- [Playbook 11 — Cálculo acumulado ou regra divergente](11-calculo-divergente.md)
- [Playbook 05 — Operações entre empresas](05-operacoes-entre-empresas.md)
