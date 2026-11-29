# Carga de arquivos: external tables e SQL*Loader

## O problema

Chegam arquivos — CSV de um parceiro, extrato de outro sistema, planilha exportada — e o conteúdo precisa virar linhas em tabela, com as linhas ruins separadas e explicadas. As duas ferramentas nativas do Oracle resolvem isso de lados diferentes da rede.

| | External table (`ORACLE_LOADER`) | SQL*Loader (`sqlldr`) |
|---|---|---|
| Onde está o arquivo | **Servidor do banco**, numa pasta apontada por um `DIRECTORY` | **Máquina do cliente** que roda o `sqlldr` |
| Como se usa | `SELECT` sobre a tabela externa; carga com `INSERT ... SELECT` ou `MERGE` | Programa de linha de comando com um *control file* |
| Transformação | Em SQL, depois da leitura (a lista de campos não aceita expressão SQL) | Expressão SQL por coluna no control file |
| Rejeitadas | Bad file, log file, discard file no `DIRECTORY` | Bad, log e discard na máquina do cliente |
| Privilégio | `READ` (e `WRITE` para os arquivos de log) no `DIRECTORY`, criado por DBA | Só `INSERT` na tabela |
| Bom para | Carga dentro de um job do banco; ELT com SQL; inspeção de arquivo sem carregar | Arquivo que está numa estação ou servidor de aplicação; carga direta de grande volume a partir de fora |

Uma terceira via, cada vez mais comum, é a aplicação ler o arquivo e gravar com array DML ([integrações](../18-integracoes/01-principios.md)). Escolha pela localização do arquivo e por quem orquestra o processo.

## DIRECTORY

```sql
-- DBA
CREATE OR REPLACE DIRECTORY dir_carga AS '/u01/app/carga';
GRANT READ, WRITE ON DIRECTORY dir_carga TO app_carga;
```

O `DIRECTORY` é só um apontamento: o banco não cria a pasta nem confere se ela existe no `CREATE`. Quem lê e grava é o processo do sistema operacional do banco (usuário `oracle`), com as permissões dele. Em RAC, a pasta precisa estar visível em todos os nós. O laboratório usa `/tmp` ([00-preparar-dba.sql](00-preparar-dba.sql)); em servidor real, uma pasta dedicada.

## External table: tipada ou crua

O script [03-carga-de-arquivos.sql](03-carga-de-arquivos.sql) lê o mesmo arquivo das duas formas.

**Tipada** — colunas `NUMBER` e `DATE`, o driver converte e manda para o bad file o que não converte. Simples quando o arquivo é confiável e no formato do banco.

**Crua** — todas as colunas `VARCHAR2`; o driver só separa campos. A validação vem depois, em SQL:

```sql
SELECT codigo,
       CASE
           -- VALIDATE_CONVERSION [12.2+]
           WHEN VALIDATE_CONVERSION(preco_txt AS NUMBER, '999999D99',
                                    'NLS_NUMERIC_CHARACTERS = '',.''') = 0 THEN 'preco invalido'
           WHEN VALIDATE_CONVERSION(vigencia_txt AS DATE, 'DD/MM/YYYY') = 0 THEN 'data invalida'
       END AS problema
  FROM tmp_ext_precos_txt;
```

**Recomendação**: crua, para arquivos de origem externa. O motivo de cada rejeição fica numa coluna consultável (e não num log de texto no servidor), a máscara e o NLS ficam explícitos na chamada, e a mesma consulta alimenta a staging e o relatório de rejeitadas ([padrões de ETL](04-padroes-etl-elt.md)).

### O que o teste mostrou

- **NLS da sessão ignorado** (**Testado**, 21c e 26ai): com a sessão em vírgula decimal (`NLS_NUMERIC_CHARACTERS = ',.'`), a tabela tipada rejeitou **todas** as linhas com `4599,90`, com ORA-01722 no log. O comportamento observado é compatível com o driver usando as configurações do banco (padrão americano, ponto decimal), e não as da sessão; não localizei a frase exata na documentação. Consequência: uma external table que "funciona no meu teste" pode depender de como o arquivo foi gerado. A versão crua elimina a dúvida.
- **Expressão SQL na lista de campos** — `preco CHAR(20) "TO_NUMBER(:preco, ...)"` — é sintaxe do SQL*Loader; na external table dá KUP-01005 (erro de sintaxe dos parâmetros de acesso). Transforme no `SELECT`.
- **O log acumula, o bad file é reescrito**: duas consultas seguidas deixaram 10 mensagens no log e 5 linhas no bad file. Limpe ou mude o nome do log por execução.
- O erro de leitura só aparece **na consulta**, não no `CREATE TABLE`: a definição é guardada sem abrir o arquivo.
- A mensagem do ORA-01722 no 26ai diz qual valor e qual coluna; no 21c, só "número inválido".

### Recursos que ajudam na operação

| Recurso | Versão | Para |
|---|---|---|
| `EXTERNAL MODIFY (LOCATION ('arquivo_20261128.csv'))` | `[12.2+]` | Trocar o arquivo (ou diretório, ou limite de rejeição) só naquela consulta, sem `ALTER TABLE` |
| Inline external table: `SELECT ... FROM EXTERNAL ((colunas) TYPE ORACLE_LOADER ...)` | `[18c+]` | Inspecionar um arquivo sem criar tabela |
| `PREPROCESSOR` | | Rodar um programa (descompactar, converter) antes da leitura. Exige `EXECUTE` no diretório do programa; risco de segurança: o DBA controla |
| `ORACLE_DATAPUMP` | | External table que **grava** um arquivo binário (só lido por outro Oracle) |

## SQL*Loader

O roteiro completo, com arquivo, control file e resultado observado, está em [sqlldr/](sqlldr/README.md). O control file:

```
OPTIONS (SKIP=1, ERRORS=100)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE 'precos.csv'
BADFILE 'precos.bad'
DISCARDFILE 'precos.dsc'
APPEND
INTO TABLE tmp_stg_precos
WHEN (codigo != '0')
FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
( codigo,
  descricao,
  preco    "TO_NUMBER(:preco, '999999D99', 'NLS_NUMERIC_CHARACTERS='',.''')",
  vigencia DATE "DD/MM/YYYY",
  carregado_em SYSDATE
)
```

| Item | Papel |
|---|---|
| `SKIP=1` | Pula o cabeçalho |
| `ERRORS=100` | Aborta depois de 100 rejeitadas (padrão 50). Para "nunca abortar", um número alto; para "nenhum erro aceito", 0 |
| `CHARACTERSET` | Codificação do **arquivo**. Sem ela, vale o `NLS_LANG` do cliente: origem comum de acentos trocados |
| `APPEND` / `INSERT` / `TRUNCATE` / `REPLACE` | Acrescentar / exigir tabela vazia / truncar antes / apagar com `DELETE` antes |
| `WHEN` | Linhas que não atendem vão para o **discard** file (não são erro) |
| `TRAILING NULLCOLS` | Campos finais ausentes viram NULL em vez de rejeitar a linha |
| `direct=true` (linha de comando) | Carga direta: grava blocos acima da marca d'água, muito mais rápido; ignora triggers, trava a tabela, exige cuidado com índices e constraints |

**Código de saída** (**Testado**): 2 quando há rejeição, 0 quando carrega tudo, 1 em falha, 3 em erro fatal. Script de automação ([Shell e PowerShell](../18-integracoes/05-csharp-powershell-shell.md)) deve testar esse código.

**Express mode** `[12c+]`: `sqlldr usuario TABLE=tabela` sem control file, para CSV simples com colunas na ordem da tabela. Não testado aqui.

## Armadilhas

- **Arquivo no lugar errado**: external table procura no servidor; `sqlldr` no cliente. "O arquivo existe e o Oracle diz que não" — é quase sempre isso (ORA-29913 + KUP-04040).
- **Recarga duplicada**: nem a external table nem o `sqlldr` com `APPEND` sabem o que já foi carregado (**Testado**: duas execuções do `sqlldr`, linhas em dobro). Controle de lote e `MERGE` resolvem ([04](04-padroes-etl-elt.md)).
- **Data e número pelo NLS**: sempre máscara explícita; números com separador decimal definido na chamada.
- **Quebra de linha dentro de campo** (texto com Enter entre aspas): `RECORDS DELIMITED BY NEWLINE` quebra o registro no meio. O arquivo precisa vir sem isso ou com outro delimitador de registro.
- **BOM do UTF-8** no início do arquivo pode grudar no primeiro campo do cabeçalho (ou da primeira linha, sem `SKIP`).
- **`REJECT LIMIT UNLIMITED` sem olhar o bad file** é carga que "dá certo" perdendo linhas. Reconcilie a contagem do arquivo com a carregada ([playbook de divergência](../playbooks/03-divergencia-de-dados.md)).

## Documentação oficial

- [Database Utilities — External Tables](https://docs.oracle.com/en/database/oracle/oracle-database/19/sutil/oracle-external-tables-concepts.html)
- [Database Utilities — The ORACLE_LOADER Access Driver](https://docs.oracle.com/en/database/oracle/oracle-database/19/sutil/oracle_loader-access-driver.html)
- [Database Utilities — SQL*Loader](https://docs.oracle.com/en/database/oracle/oracle-database/19/sutil/oracle-sql-loader.html)
- [SQL Language Reference — CREATE DIRECTORY](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqlrf/CREATE-DIRECTORY.html)

## Veja também

- [Padrões de ETL e ELT](04-padroes-etl-elt.md)
- [Texto delimitado em SQL](../15-casos-de-uso/13-texto-delimitado.md)
- [DML error logging](../06-dml-e-transacoes/10-dml-error-logging.md)
- [Máscaras de formato](../referencias/03-mascaras-de-formato.md)
- [Funções de conversão](../04-funcoes/04-conversao.md)
- [Exportação para CSV](../15-casos-de-uso/10-exportar-csv.md) — o caminho inverso
