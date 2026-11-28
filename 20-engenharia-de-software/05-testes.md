# Testes em banco de dados

Código de banco é o mais difícil de testar e o que mais precisa: regra de negócio, cálculo de dinheiro e de estoque, relatório que alguém usa para decidir. [utPLSQL](../09-plsql-avancado/17-utplsql.md) é o framework; este tópico trata do que testar, de como tornar o teste **determinístico** e de técnicas que funcionam com ou sem framework.

## A pirâmide, adaptada

| Nível | Testa | Dados | Velocidade | Quantos |
|---|---|---|---|---|
| **Unitário** | Uma regra pura: `dias_em_atraso(venc, hoje)`, `credito_disponivel(limite, exposicao)` | Nenhum: só parâmetros | Milissegundos | Muitos, com os casos de borda |
| **Integração** | Uma operação com SQL real: aprovar pedido, baixar estoque, a view do relatório | Conjunto pequeno e conhecido, preparado no teste ou na carga | Segundos | Um por caminho importante |
| **Aceite** | O caso de uso de ponta a ponta, como o usuário o descreve | Carga de exemplo completa | Segundos a minutos | Poucos, legíveis por quem pediu |

A [arquitetura em camadas](01-arquitetura-de-codigo.md) é o que torna a base da pirâmide possível: uma regra que recebe valores por parâmetro se testa com `SELECT f(...) FROM dual`; uma regra enterrada num `UPDATE` de 200 linhas só se testa montando o banco inteiro.

## Determinismo: o teste tem de dar o mesmo resultado amanhã

| Fonte de variação | Solução |
|---|---|
| `SYSDATE` / `SYSTIMESTAMP` dentro da regra | **Relógio injetado**: parâmetro `p_hoje DEFAULT SYSDATE`. Produção não passa nada; o teste passa uma data fixa |
| Dados de produção que mudam | Dados de teste próprios, com ids fixos, criados pelo teste ou pela carga do ambiente |
| Ordem sem `ORDER BY` | Compare **conjuntos**, não sequências (MINUS), ou ordene explicitamente |
| Sequence | Não afirme o valor do id gerado; afirme a existência e os atributos da linha |
| NLS da sessão (`NLS_DATE_FORMAT`, separador decimal) | Compare números com números e datas com datas, nunca o texto formatado; ou fixe o NLS na chamada |
| Dados de outros testes | Cada teste deixa o banco como encontrou (ROLLBACK, savepoint, ou limpeza explícita) |

## Técnicas

### Isolamento por transação

Teste de integração que altera dados roda dentro de um `SAVEPOINT` e termina com `ROLLBACK TO` (ou `ROLLBACK`). O utPLSQL faz isso automaticamente (`--%rollback(auto)`). Limite: código que faz `COMMIT` (ou DDL, que faz `COMMIT` implícito) quebra o isolamento. É mais um motivo para o `COMMIT` morar só na borda e ser opcional ([arquitetura de código](01-arquitetura-de-codigo.md), parâmetro `p_confirmar`).

### Teste de relatório por conjunto

Para um SQL de relatório, monte o **conjunto esperado** (calculado à mão, numa planilha, ou validado com quem usa o relatório) e compare com o obtido nos **dois sentidos**:

```sql
SELECT COUNT(*) FROM (
    (SELECT ... FROM relatorio MINUS SELECT ... FROM esperado)   -- sobrou
    UNION ALL
    (SELECT ... FROM esperado MINUS SELECT ... FROM relatorio)   -- faltou
);  -- tem de ser 0
```

Um sentido só deixa passar metade dos erros: se o obtido tem tudo o que se esperava e uma linha a mais (um join que duplica, um filtro que não pegou), `esperado MINUS obtido` dá zero (**Testado**, passo 3 do script). O mesmo padrão serve para [comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md) e para validar uma correção de dados antes e depois.

Cuidado: `MINUS` elimina duplicatas. Se a duplicidade é justamente o erro possível, compare também `COUNT(*)` dos dois lados, ou agrupe com `COUNT(*)` antes do `MINUS`.

### Orçamento de trabalho (regressão de desempenho)

Medir tempo em teste automático é instável. Leituras lógicas (`session logical reads` em `V$MYSTAT`, diferença antes/depois) variam pouco entre execuções com os mesmos dados e saltam quando o **plano muda**. Um teste "esta consulta lê menos de N blocos" pega a regressão de um índice removido ou de uma estatística ruim antes de produção. O limite é calibrado medindo, com folga; o script usa um limite folgado só como ilustração. **Depende do contexto**: só vale com volume representativo e estatísticas coletadas ([estatísticas](../11-performance/05-estatisticas.md)).

### Casos que todo teste de regra deveria ter

- Limites: igual, uma unidade antes, uma depois (vence hoje / ontem / amanhã).
- `NULL` em cada parâmetro, com o comportamento **decidido** e documentado.
- Valor zero, negativo, muito grande; arredondamento (centavo que sobra na última parcela).
- Texto com acento, espaço no fim, caixa diferente.
- O erro esperado: o teste passa se a exceção certa for levantada (`--%throws(-20301)` no utPLSQL).

## Testes sem framework × utPLSQL

| | Bloco com `conferir` (este tópico, [mini-projetos](../16-mini-projetos/README.md)) | utPLSQL |
|---|---|---|
| Instalação | Nenhuma | Schema do framework no banco (DBA) |
| Comparar cursores/coleções | Manual (MINUS) | Nativo, com diff na falha |
| Relatório para CI (JUnit, Sonar) | Contar `FALHOU` na saída | Nativo |
| Cobertura | Não | Sim |
| Quando | Banco onde não se pode instalar nada; testes de aceite legíveis | Projeto com CI e equipe |

Os dois convivem: o [mini-projeto 05](../16-mini-projetos/05-api-com-utplsql/README.md) tem os dois para o mesmo código.

## Exemplo executável

[05-testes.sql](05-testes.sql): função com relógio injetado e 5 testes unitários (limites e `NULL`); teste de relatório por conjunto; teste de integração isolado por savepoint; orçamento de leituras lógicas; a demonstração de por que o `MINUS` precisa dos dois sentidos. Saída: `9 de 9 testes passaram` (**Testado** em 21c XE e 26ai Free).

## Armadilhas

- **Teste que nunca falha**: afirmar `IS NOT NULL` onde deveria afirmar o valor; `NVL(p_ok, FALSE)` esquecido, e um `NULL` vira "passou". Veja o teste falhar uma vez (mude o esperado) antes de confiar nele.
- **Esperado calculado pelo próprio código testado**: o teste repete o bug. O esperado vem de fora (conta à mão, especificação, relatório antigo validado).
- **Teste dependente de dado de produção** copiado para homologação: passa hoje, falha quando alguém atualiza a cópia.
- **Rodar teste em produção**: mesmo com `ROLLBACK`, segura travas e gera carga. Banco efêmero ou de testes ([CI/CD](08-ci-cd.md)).
- **Mock demais**: em banco, o SQL real é o que se quer testar. Substitua só o que é externo (HTTP, arquivo, relógio).

## Documentação oficial

- [utPLSQL — documentação](https://www.utplsql.org/utPLSQL/latest/)
- [PL/SQL Language Reference — Transaction Processing (SAVEPOINT)](https://docs.oracle.com/en/database/oracle/oracle-database/19/lnpls/static-sql.html)
- [SQL Language Reference — UNION, INTERSECT, MINUS](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/The-UNION-ALL-INTERSECT-MINUS-Operators.html)

## Veja também

- [Testes unitários com utPLSQL](../09-plsql-avancado/17-utplsql.md)
- [Mini-projeto: API em PL/SQL com utPLSQL](../16-mini-projetos/05-api-com-utplsql/README.md)
- [Comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)
- [CI/CD para banco](08-ci-cd.md)
- [Arquitetura de código](01-arquitetura-de-codigo.md)
- [Playbook: cálculo divergente](../playbooks/11-calculo-divergente.md)
