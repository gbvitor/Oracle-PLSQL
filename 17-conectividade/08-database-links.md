# Database links

Um **database link** é um objeto que permite a uma sessão acessar objetos de **outro banco** como se fossem locais: `SELECT * FROM clientes@lnk_erp`. Por baixo, a sessão local abre uma sessão no banco remoto, por Oracle Net, com as regras de nomeação de [02](02-metodos-de-nomeacao.md).

## Tipos

| Tipo | Criação | Conecta no remoto como | Uso |
|---|---|---|---|
| **Usuário fixo** | `CREATE DATABASE LINK lnk CONNECT TO leitor IDENTIFIED BY "..." USING 'ALIAS'` | Sempre o usuário informado | O mais comum: usuário remoto dedicado, só leitura |
| **Usuário conectado** | `CREATE DATABASE LINK lnk USING 'ALIAS'` | O mesmo usuário (e senha) de quem usa o link | Mesmos usuários nos dois bancos |
| **Usuário atual** | `CONNECT TO CURRENT_USER` | O usuário "atual" (dono da rotina, em rotina definer) | Exige usuários globais (Enterprise User Security) |
| Público | `CREATE PUBLIC DATABASE LINK ...` | Conforme o tipo acima | Visível para **todos** os usuários do banco |

Privilégios: `CREATE DATABASE LINK` (privado) e `CREATE PUBLIC DATABASE LINK`. O usuário de estudo de [00-ambiente](../00-ambiente/README.md) precisa do primeiro para o [script](08-database-links.sql).

## O que o script demonstra (testado em 21c e 26ai)

O script cria um link de **loopback** — para o próprio PDB, pelo listener — e mostra:

1. Uso direto: `COUNT(*)` em `clientes@link` e `SESSION_USER` do lado remoto.
2. **Consulta remota abre transação local**: depois de um simples `SELECT` pelo link, `DBMS_TRANSACTION.LOCAL_TRANSACTION_ID` deixa de ser nulo. Por isso `ALTER SESSION CLOSE DATABASE LINK` falha com **ORA-02080** até um `COMMIT` ou `ROLLBACK`. Em processo longo que só lê por link, isso também segura recursos do lado remoto.
3. Transação distribuída: `UPDATE` remoto e local entram na mesma transação; o `COMMIT` usa *two-phase commit* automaticamente.
4. Erros: objeto inexistente no remoto (**ORA-00942 + ORA-02063**, que indica de qual link veio o erro) e link inexistente (**ORA-02019**).

LOB pelo link: selecionar, copiar (`CREATE TABLE ... AS SELECT`, `INSERT ... SELECT`) e ler em `SELECT INTO` uma coluna CLOB de tabela remota funcionou nos dois bancos. Já `SELECT TO_CLOB('x') FROM dual@link` deu **ORA-22992** no 21c e funcionou no 26ai. Em versões mais antigas, ORA-22992 aparece em mais situações; teste o caso concreto na sua versão.

## Transação distribuída e two-phase commit

- O banco onde o `COMMIT` foi emitido coordena; os outros preparam e confirmam.
- Se a rede cair entre o *prepare* e o *commit*, a transação fica **in-doubt**: linhas travadas e ORA-01591 para quem tentar alterá-las. Normalmente o processo RECO resolve sozinho quando a rede volta; casos presos aparecem em `DBA_2PC_PENDING` e são resolvidos pelo DBA (`COMMIT FORCE` / `ROLLBACK FORCE`).
- DDL não funciona pelo link; para executar algo no remoto, chame uma procedure remota: `BEGIN pkg_x.rotina@lnk(...); END;`.

## Performance

- **O otimizador local decide** o que vai para o remoto. Num join entre tabela local pequena e remota grande, pode trazer a tabela remota inteira pela rede. O hint `DRIVING_SITE(alias)` pede que a consulta seja executada no site daquela tabela ([hints](../11-performance/08-hints.md)).
- Plano com `REMOTE` mostra o SQL enviado ao outro banco (`DBMS_XPLAN`, coluna *Remote SQL Information*).
- **Laço linha a linha por link** é o antipadrão mais caro: cada iteração é uma ida e volta na rede. Prefira `INSERT INTO local SELECT ... FROM remota@lnk` numa instrução só.
- Para cópia periódica de muito volume, compare com materialized view com refresh ([07/06](../07-ddl-e-objetos/06-materialized-views.md)), Data Pump com `NETWORK_LINK` ([13/10](../13-administracao/10-data-pump.md)) ou replicação dedicada.

## Segurança

- A senha do link fixo fica guardada no dicionário de forma **ofuscada** (não aparece em `DBA_DB_LINKS`, mas trate como credencial recuperável por quem acessa o dicionário interno ou um export) e **qualquer um que use o link age como aquele usuário remoto**. Conceda ao usuário remoto só o necessário — de preferência só leitura nas tabelas necessárias.
- Link **público** é visível por todos os usuários do banco local. Evite.
- **Link de homologação para produção** é risco real: um `UPDATE` de teste com `@lnk_prd` altera produção. Se precisar comparar ambientes ([comparar tabelas](../15-casos-de-uso/12-comparar-tabelas.md)), use um usuário remoto que só tem `SELECT`.
- Inventário: `DBA_DB_LINKS` (todos os links do banco), `V$DBLINK` (abertos na sessão). Quem usa links que apontam **para** este banco aparece no remoto como uma sessão comum, com `PROGRAM` do processo do banco de origem.

## Quando usar e quando evitar

| Use | Evite |
|---|---|
| Consultas eventuais e comparações entre bancos | Integração de alta frequência entre sistemas (acoplamento forte: se o remoto para, o local quebra) |
| Carga de volume moderado com `INSERT ... SELECT` | Laços linha a linha |
| Migração pontual | Escrita em produção a partir de outros ambientes |

Para integração contínua entre sistemas, ver [padrões de integração](../18-integracoes/09-padroes-de-integracao.md).

## Armadilhas

- **`GLOBAL_NAMES = TRUE`**: o nome do link tem de ser igual ao nome global do banco remoto; senão, ORA-02085.
- **Link de usuário conectado** precisa que a senha do usuário seja a mesma nos dois bancos; trocar a senha num lado quebra o link.
- **Link que funciona para um usuário e não para outro**: é privado (do dono) ou o `USING` usa um alias que não existe no `tnsnames.ora` **do servidor** de banco — o link resolve o nome no servidor, não na máquina de quem consulta.

## Veja também

- [Comparar tabelas entre ambientes](../15-casos-de-uso/12-comparar-tabelas.md)
- [Carga incremental com MERGE](../15-casos-de-uso/07-carga-incremental-merge.md)
- [Transações](../06-dml-e-transacoes/06-transacoes.md)
- [Dependências entre objetos](../10-dicionario-de-dados/06-dependencias.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)

## Documentação oficial

- [SQL Language Reference — CREATE DATABASE LINK](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-DATABASE-LINK.html)
- [Database Administrator's Guide — Distributed Database Management](https://docs.oracle.com/en/database/oracle/oracle-database/19/admin/distributed-database-management.html)
- [Database Administrator's Guide — Managing Distributed Transactions](https://docs.oracle.com/en/database/oracle/oracle-database/19/admin/managing-distributed-transactions.html)
