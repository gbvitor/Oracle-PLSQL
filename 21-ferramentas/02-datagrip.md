# DataGrip (e Database Tools do IntelliJ) com Oracle

## O que é

DataGrip é a IDE de banco de dados da JetBrains. O mesmo motor existe como plugin **Database Tools and SQL** nas IDEs pagas da JetBrains (IntelliJ IDEA Ultimate e outras): tudo deste tópico vale para os dois. Conecta ao Oracle por **JDBC** (driver thin da Oracle, baixado pela própria IDE), então não precisa de Instant Client.

Este tópico é sobre o que muda quando o banco é Oracle e sobre os ajustes que evitam acidentes. Nomes de menus e opções mudam entre versões da IDE: o que estiver marcado com **verificar na versão** existe, mas pode estar em outro lugar ou com outro nome na sua.

## Configurar a conexão

| Item | Recomendação |
|---|---|
| Driver | O "Oracle" padrão (thin). Atualize quando a IDE oferecer |
| Tipo de conexão | `Service Name` com o serviço do PDB (`FREEPDB1`, `XEPDB1`); `SID` só em banco antigo ([listener e serviços](../17-conectividade/03-listener-e-servicos.md)) |
| URL alternativa | `jdbc:oracle:thin:@//localhost:1521/FREEPDB1` (formato EZConnect) ou um alias TNS com `TNS_ADMIN` apontado ([nomeação](../17-conectividade/02-metodos-de-nomeacao.md)) |
| Senha | Guardar no cofre da IDE, nunca em arquivo do projeto |
| **Read-only** | Ligue na conexão de **produção**: a IDE passa a recusar instruções de alteração |
| **Cor** | Dê uma cor à conexão de produção (vermelho): editor e abas ficam tingidos |
| Schemas | Marque só os schemas que você usa (abaixo) |

## Introspecção: por que a árvore demora em banco grande

Introspecção é a leitura do dicionário de dados que a IDE faz para montar a árvore de objetos, o autocompletar e a navegação. Num ERP com dezenas de milhares de objetos e centenas de schemas, ler tudo leva minutos e pesa no banco.

- **Escolha os schemas.** Nas propriedades da conexão, aba de schemas: marque o schema da aplicação e os que você consulta. Os outros não são lidos. É a maior economia.
- **Níveis de introspecção** (**verificar na versão**): para Oracle, a IDE permite escolher quanto ler por schema, do mais leve (só nomes de objetos) ao mais completo (incluindo o fonte do código). Para um schema enorme que você só consulta, nível leve; para o schema em que você desenvolve PL/SQL, completo (sem o fonte, "ir para definição" e busca no código não funcionam).
- **Atualize sob demanda** (*Refresh*) depois de um deploy, em vez de deixar a IDE reler tudo em intervalos curtos.
- O usuário precisa enxergar os objetos: introspecção usa as visões `ALL_*` (o que você tem privilégio de ver). Com `SELECT_CATALOG_ROLE`, a IDE pode usar visões `DBA_*` e ficar mais rápida (**Depende do contexto**: da versão da IDE e dos privilégios).

## Console, sessão e transação

- **Modo de transação.** Na barra do console há o seletor de transação: **Auto** (cada instrução confirmada na hora) ou **Manual** (você confirma com *Commit* ou desfaz com *Rollback*). O padrão costuma ser **Auto**. **Recomendação:** use **Manual** em qualquer conexão onde você altera dados que importam. Em Manual, a IDE avisa ao fechar com transação pendente.
- **Transação pendente segura lock.** Em modo Manual, um `UPDATE` sem commit mantém as linhas travadas para todo o sistema até você confirmar ou desfazer ([locks](../06-dml-e-transacoes/08-locks.md), [playbook de bloqueios](../playbooks/09-sessoes-e-bloqueios.md)). Não deixe o console aberto com transação pendente e vá almoçar.
- **Sessões.** Cada console pode ter a própria sessão de banco, ou compartilhar uma (**verificar na versão**: opção de sessão única por conexão). Consequência prática: o que você alterou num console sem commit pode não aparecer em outro.
- **Identificação.** A IDE se identifica no `V$SESSION.PROGRAM`/`MODULE`; útil para o DBA saber de onde vem uma sessão ([sessões](../13-administracao/06-sessoes.md)).

## Executar: instrução, seleção, script

- **Executar** (Ctrl+Enter, no padrão da IDE) roda a instrução sob o cursor, ou o trecho selecionado. Se houver ambiguidade, a IDE pergunta qual instrução.
- **Script com PL/SQL:** a IDE reconhece blocos `BEGIN ... END;` e `CREATE ... PROCEDURE` terminados por `/` em linha própria, como o SQL*Plus. Para rodar um arquivo inteiro, use a execução de arquivo, não "executar" com tudo selecionado.
- **Comandos de SQL*Plus** (`SET`, `COLUMN`, `SPOOL`, `@arquivo`, `DEFINE`) não são SQL: a IDE não os entende ou entende só alguns. Script de deploy vai para SQL*Plus/SQLcl ([escolha de ferramenta](01-escolha-de-ferramenta.md)).
- **`DBMS_OUTPUT`:** precisa ser habilitado no console (botão ou opção de saída do servidor, **verificar na versão**); sem isso, o `PUT_LINE` roda e nada aparece.
- **Plano de execução:** a ação *Explain Plan* mostra o plano **estimado**. Para o plano **real** use `DBMS_XPLAN.DISPLAY_CURSOR` no próprio console ([display cursor](../11-performance/03-display-cursor.md)).

## Parâmetros e binds

Ao executar uma instrução com `:nome`, a IDE pergunta o valor de cada parâmetro e envia como **bind variable** de verdade:

```sql
SELECT id_pedido, data_pedido, status
  FROM pedidos
 WHERE id_cliente = :p_cliente
   AND data_pedido >= :p_desde;
```

- É o jeito certo de testar a consulta que a aplicação vai rodar (mesmo plano, sem literal) ([bind variables](../11-performance/07-bind-variables.md)).
- Cuidado com o tipo: data digitada como texto vira conversão implícita pelo `NLS_DATE_FORMAT` da sessão. Prefira `TO_DATE(:p_desde, 'YYYY-MM-DD')` ([conversão implícita](../03-expressoes-e-condicoes/06-conversao-implicita.md)).
- `&variavel` é sintaxe do SQL*Plus, não bind; a IDE pode tratar como parâmetro ou ignorar, conforme a configuração de padrões de parâmetro.

## Live templates para Oracle

Em *Settings › Editor › Live Templates*, grupo SQL, crie abreviações para o que você digita toda semana. Exemplos úteis (o texto entre `$` vira campo a preencher):

| Abreviação | Expande para |
|---|---|
| `qobj` | `SELECT owner, object_name, object_type, status, last_ddl_time FROM all_objects WHERE object_name LIKE UPPER('%$NOME$%') ORDER BY 1, 2;` |
| `qsrc` | `SELECT owner, name, type, line, text FROM all_source WHERE UPPER(text) LIKE UPPER('%$TEXTO$%') ORDER BY 1, 2, 3, 4;` |
| `qdep` | `SELECT owner, name, type FROM all_dependencies WHERE referenced_name = UPPER('$OBJETO$') ORDER BY 1, 3, 2;` |
| `xplan` | `SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST'));` |
| `trg` | `SELECT trigger_name, triggering_event, timing, status FROM all_triggers WHERE table_name = UPPER('$TABELA$');` |

As consultas completas, com explicação, estão em [10 — Dicionário de dados](../10-dicionario-de-dados/README.md) e no [kit de diagnóstico](../kit/README.md).

## Comparar schemas

Selecionar dois objetos ou dois schemas (inclusive de conexões diferentes, como homologação e produção) e usar a comparação de estrutura mostra diferenças de colunas, índices, constraints e código lado a lado. Bom para uma conferência visual antes de um deploy.

Limites: é interativo, não deixa registro e depende da introspecção completa dos dois lados. Para comparação versionável ou automática em pipeline, use [`oradiag diff`](../kit/oradiag/README.md) e o [roteiro de comparação de ambientes](../20-engenharia-de-software/10-comparacao-de-ambientes-e-checklist.md).

## Editor de dados

A grade de resultados é editável: dá para mudar célula, inserir e apagar linha.

- As alterações ficam pendentes até serem **enviadas** (*Submit*). Com transação em **Auto**, enviar já é `COMMIT`.
- A IDE monta o `UPDATE ... WHERE` pela chave primária; em tabela sem PK, usa as colunas disponíveis ou `ROWID`, e o risco de alterar a linha errada aumenta.
- Triggers da tabela disparam normalmente: "só mudei um campo" pode ter efeito em outras tabelas ([triggers](../09-plsql-avancado/04-triggers.md)).
- **Recomendação:** em ambiente compartilhado, nunca corrija dado pela grade. Escreva o `UPDATE` com `WHERE` explícito, confira o número de linhas, guarde o script ([playbook de implantação controlada](../playbooks/README.md)).

## Exportação

A IDE exporta resultado e tabelas para CSV, JSON, Excel, `INSERT`s SQL e outros formatos, e importa CSV. Para volumes grandes, ou para algo que vai se repetir, prefira [SQLcl `UNLOAD`/`LOAD`](../12-sqlplus-sqlcl/10-sqlcl.md), [SPOOL](../12-sqlplus-sqlcl/06-spool.md) ou [Data Pump](../13-administracao/10-data-pump.md): repetível e sem depender de alguém clicar.

## Armadilhas

- **Produção sem read-only e sem cor:** a conexão de produção parece igual à de teste. É a causa mais comum de "rodei no banco errado".
- **Autocommit ligado** no console de alteração.
- **"O objeto não aparece":** schema não marcado na introspecção, árvore desatualizada (falta *Refresh*) ou falta de privilégio — o Oracle não diz qual ([ORA-00942](../referencias/04-erros-ora.md)).
- **Formatador reescrevendo código legado:** formatar um package inteiro gera um diff gigante que esconde a mudança real. Formate só o trecho que você alterou, ou combine com a equipe formatar uma vez, num commit separado ([Git no dia a dia](05-git-no-dia-a-dia.md)).
- **Código editado na árvore e compilado direto no banco** fica fora do Git. O fonte de verdade é o arquivo versionado ([versionamento](../20-engenharia-de-software/07-versionamento.md)).

## Documentação oficial

- [DataGrip — documentação](https://www.jetbrains.com/help/datagrip/)
- [DataGrip — Oracle](https://www.jetbrains.com/help/datagrip/oracle.html)
- [IntelliJ IDEA — Database Tools and SQL](https://www.jetbrains.com/help/idea/relational-databases.html)

## Veja também

- [Escolha de ferramenta](01-escolha-de-ferramenta.md)
- [Produtividade no dia a dia](06-produtividade.md)
- [Roteiro de descoberta de schema](../10-dicionario-de-dados/10-roteiro-de-descoberta.md)
- [Bind variables](../11-performance/07-bind-variables.md)
- [Comparação de ambientes](../20-engenharia-de-software/10-comparacao-de-ambientes-e-checklist.md)
