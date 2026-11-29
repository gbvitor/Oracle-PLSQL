# Fluxo verificável e prompts-modelo

## O que é

Usar IA em banco com segurança é uma questão de **processo**, não de prompt mágico. A IA entra como geradora de hipóteses e rascunhos; a evidência vem do banco; a decisão é sua. É o mesmo método dos [playbooks](../playbooks/README.md): descobrir, medir, formular hipótese, testar, validar, concluir.

## O fluxo

```mermaid
flowchart TD
    A[Pergunta + contexto de schema<br/>sem dados reais] --> B[IA propõe SQL / hipótese / código]
    B --> C[Conferir no dicionário:<br/>tabelas, colunas, tipos existem?]
    C -->|não| A
    C -->|sim| D[Executar em desenvolvimento/teste]
    D --> E{Resultado confere com<br/>um valor conhecido?}
    E -->|não| A
    E -->|sim| F[Medir: plano real, volume, tempo]
    F --> G[Revisão humana + checklist]
    G --> H[Script versionado →<br/>implantação controlada]
```

Três pontos inegociáveis:

1. **Compilar/executar antes de ler com atenção.** Coluna ou função inventada aparece no primeiro erro (`ORA-00904`, `PLS-00302`) e economiza a leitura do resto.
2. **Comparar com um resultado conhecido.** Uma soma que você já sabe (um pedido, um mês fechado) valida a consulta melhor que qualquer explicação.
3. **Produção só por script versionado** ([implantação e rollback](../20-engenharia-de-software/09-implantacao-e-rollback.md)).

## Checklist de revisão de SQL gerado por IA

- [ ] Todas as tabelas e colunas existem (compilou/rodou em teste).
- [ ] Sintaxe válida na **versão de produção** (19c?): sem `IF NOT EXISTS`, `BOOLEAN` em SQL, `SELECT` sem `FROM`, outros `[23ai+]`.
- [ ] Junções completas: toda tabela do `FROM` ligada pela chave inteira (chave composta com todas as colunas). Linhas multiplicadas é o erro silencioso mais comum ([joins](../05-consultas/01-inner-join.md)).
- [ ] `NULL` tratado: `NOT IN` com subconsulta que pode ter nulo, `COUNT(coluna)` × `COUNT(*)`, comparação com nulo ([lógica e NULL](../03-expressoes-e-condicoes/08-logica-e-null.md)).
- [ ] Filtros de negócio presentes: cancelados, inativos, empresa/filial, período.
- [ ] Sem conversão implícita em coluna indexada (`WHERE coluna_texto = 123`) ([conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md)).
- [ ] Binds, não literais concatenados; nenhum SQL dinâmico montado com entrada externa ([SQL dinâmico](../09-plsql-avancado/09-sql-dinamico.md)).
- [ ] PL/SQL: sem `WHEN OTHERS THEN NULL`, sem `COMMIT` dentro de loop ou de rotina chamada por outra, exceção com contexto ([tratamento de erros](../20-engenharia-de-software/02-tratamento-de-erros.md)).
- [ ] DML: `WHERE` confere com a intenção, número de linhas afetadas conhecido **antes**, `ROLLBACK` possível.
- [ ] Resultado comparado com um valor conhecido.
- [ ] Performance medida com plano real se a tabela é grande.

## Prompts-modelo

Copie, substitua o que está entre `<>`. Todos pressupõem que o contexto enviado **não** tem dados reais.

### Investigar um erro ORA-

```text
Banco: Oracle <19c>. Erro completo, com a pilha:
<cole a pilha ORA-/ORA-06512 inteira>
Código da rotina citada na primeira linha ORA-06512 (linhas <n> a <m>):
<cole o trecho>
Estrutura das tabelas envolvidas: <contexto de schema>

1. Explique a causa provável do erro nesta linha, citando a documentação do código ORA.
2. Liste as hipóteses em ordem de probabilidade e, para cada uma, uma consulta SOMENTE
   LEITURA que eu possa rodar para confirmar ou descartar.
3. Não proponha correção de dados antes de a causa estar confirmada.
```

### Revisar um package

```text
Revise o package abaixo (Oracle <19c>) contra estes critérios, citando a linha de cada achado:
exceções engolidas; COMMIT/ROLLBACK em rotina de baixo nível; SQL dinâmico com concatenação;
SELECT INTO sem tratar NO_DATA_FOUND/TOO_MANY_ROWS quando esperado; laço linha a linha que
poderia ser SQL único ou BULK; estado de package que quebra com ORA-04068; falta de
instrumentação. Classifique cada achado como bug, risco ou estilo. Não reescreva o package
inteiro; mostre só o trecho corrigido de cada achado.
<código>
```

### Gerar testes utPLSQL

```text
Para a function abaixo (Oracle <19c>, utPLSQL 3), gere uma suite com:
casos normais, NULL em cada parâmetro, limites (zero, negativo, máximo), e o caso de erro
esperado (--%throws). Cada teste prepara os próprios dados e não depende de dados existentes.
Liste, separado, os casos em que você NÃO sabe o resultado esperado — eu vou responder.
<especificação + corpo + estrutura das tabelas>
```

(Base: [utPLSQL](../09-plsql-avancado/17-utplsql.md), [mini-projeto 05](../16-mini-projetos/05-api-com-utplsql/README.md).)

### Explicar um plano de execução

```text
Plano REAL (DBMS_XPLAN.DISPLAY_CURSOR com 'ALLSTATS LAST') de uma consulta em Oracle <19c>:
<plano>
Consulta: <SQL com binds, sem valores reais>
Estatísticas: <NUM_ROWS e índices das tabelas>
1. Onde E-Rows e A-Rows divergem mais de 10 vezes? O que isso indica?
2. Qual operação consome mais tempo/buffers?
3. Que hipóteses de melhoria você testaria primeiro, e como eu meço cada uma?
Não sugira hint antes de explicar a causa da escolha atual do otimizador.
```

(Base: [lendo um plano](../11-performance/04-lendo-um-plano.md), [display cursor](../11-performance/03-display-cursor.md).)

### Documentar uma tabela

```text
A partir desta estrutura (colunas, tipos, chaves, CHECKs, comentários e as regras confirmadas
abaixo), escreva a documentação da tabela <nome> para a equipe: propósito, significado de cada
coluna, valores possíveis, como se liga às outras, cuidados ao consultar. Marque como
"A CONFIRMAR" tudo que você deduziu do nome e não está nas regras confirmadas.
<contexto de schema> <regras confirmadas>
```

O pedido de marcar "A CONFIRMAR" é o que separa documentação útil de ficção bem escrita.

## Armadilhas

- **Prompt sem versão:** a resposta mistura sintaxe de 12c, 19c e 23ai.
- **Pedir a correção junto com o diagnóstico:** o modelo pula para o `UPDATE`. Peça primeiro as consultas de confirmação.
- **Iterar no chat em vez de no banco:** cinco versões do SQL discutidas sem nenhuma executada. Execute a cada versão.

## Veja também

- [Panorama](01-panorama.md)
- [Contexto de schema](02-contexto-de-schema.md)
- [Playbooks de investigação](../playbooks/README.md)
- [Testes](../20-engenharia-de-software/05-testes.md)
- [Antipadrões](../20-engenharia-de-software/06-antipadroes.md)
