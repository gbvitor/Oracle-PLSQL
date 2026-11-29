# Automação de relatórios e exportações

## O problema

Todo mês alguém roda a mesma consulta, exporta para planilha e manda por e-mail. Automatizar parece simples, mas obriga a responder: **onde** o arquivo é gerado, **quem** dispara, **como** ele sai do servidor, e **como se sabe** que deu certo. As formas de gerar CSV (SQL*Plus, SQLcl, function que devolve CLOB, `UTL_FILE`) e as regras de um CSV correto estão em [Exportação para CSV](../15-casos-de-uso/10-exportar-csv.md); aqui, a automação em volta.

## Dentro ou fora do banco

| Critério | Dentro (job + `UTL_FILE`) | Fora (script agendado com SQLcl, SQL*Plus ou Python) |
|---|---|---|
| Arquivo fica em | Servidor do banco, num `DIRECTORY` | Onde o script roda |
| Agendamento | `DBMS_SCHEDULER` (tópico [01](01-scheduler-em-producao.md)) | cron, Agendador de Tarefas, orquestrador, CI |
| Depende de | DBA para `DIRECTORY`; acesso ao sistema de arquivos do servidor para buscar o arquivo | Cliente Oracle e credencial na máquina do script |
| Enviar e-mail / subir para SFTP / chamar API | Possível (`UTL_SMTP`, `UTL_HTTP`), com ACL de rede e configuração do DBA | Natural: bibliotecas prontas |
| Formatos ricos (Excel, PDF) | Difícil | Natural (bibliotecas, ferramenta de relatório) |
| Bom quando | O arquivo é consumido por outro processo no mesmo servidor/rede do banco; o DBA opera tudo | Equipe de aplicação opera; o destino é fora do banco |

**Recomendação**: geração no banco só quando o consumidor do arquivo está perto do banco (outro sistema lê a pasta). Para e-mail, planilha formatada e envio externo, um script fora do banco — o exemplo em Shell com SQL*Plus está em [18-integracoes/shell](../18-integracoes/shell/README.md), e as integrações em Python, Java e Node em [18-integracoes](../18-integracoes/README.md).

## Padrões que valem nos dois casos

| Padrão | Por quê | No script |
|---|---|---|
| **Nome previsível** com o período (`vendas_202503.csv`) | Quem busca sabe o nome; reprocessar o mês substitui o mesmo arquivo | `tmp_vendas_YYYYMM.csv` |
| **Gravar em nome temporário e renomear** no fim | O consumidor nunca lê um arquivo pela metade | `.tmp` + `UTL_FILE.FRENAME(..., overwrite => TRUE)` |
| **Idempotência** pela data de referência | Rodar de novo o mesmo mês dá o mesmo arquivo | Parâmetro `p_data_ref` |
| **Formato fixado na chamada** | Não depende do NLS da sessão do job | `TO_CHAR(valor, 'FM9999999990D00', 'NLS_NUMERIC_CHARACTERS = '',.''')` |
| **Conferência** | "O job rodou" não é "o arquivo está certo" | `FGETATTR` (existe, tamanho) e contagem de linhas registrada no `OUTPUT` do job |
| **Falha visível** | Arquivo ausente é melhor que arquivo errado | `RAISE` no `WHEN OTHERS`; o `.tmp` incompleto fica para investigar |

**Testado** (21c e 26ai, [08-automacao-de-relatorios.sql](08-automacao-de-relatorios.sql)): o job terminou `SUCCEEDED` com "2 pedidos" no `OUTPUT`; o arquivo final existia com 129 bytes, o `.tmp` não; a segunda execução para o mesmo mês substituiu o arquivo.

## E-mail a partir do banco

| Pacote | Situação | Exige |
|---|---|---|
| `UTL_SMTP` | Instalado por padrão; conversa SMTP de baixo nível (você monta cabeçalho, anexo em MIME) | ACL de rede (`DBMS_NETWORK_ACL_ADMIN`), servidor SMTP acessível; TLS com wallet |
| `UTL_MAIL` | **Não** vem instalado por padrão; API simples (`UTL_MAIL.SEND`, `SEND_ATTACH_VARCHAR2`) | Instalação pelo DBA (`utlmail.sql`, `prvtmail.plb`), parâmetro `SMTP_OUT_SERVER`, ACL |
| `DBMS_SCHEDULER.ADD_JOB_EMAIL_NOTIFICATION` | Notificação de eventos de job | Atributo `email_server` do agendador, ACL |

Não executado nesta sessão (o laboratório não tem servidor SMTP). ACLs de rede e chamadas HTTP de dentro do banco estão em [HTTP de dentro do banco](../18-integracoes/07-http-de-dentro-do-banco.md). **Depende do contexto**: em muitas empresas, o banco de produção não tem saída para a rede por política de segurança — o que decide a favor do script externo.

## Armadilhas

- **Arquivo "sumiu"**: `UTL_FILE` grava no **servidor**, não na máquina de quem chamou. Em RAC, no nó onde o job rodou, se a pasta não for compartilhada.
- **Permissão do sistema operacional**: o arquivo é criado pelo usuário `oracle` do servidor, com a `umask` dele; o processo que vai ler pode não ter permissão.
- **Credencial em script externo**: nunca senha no arquivo do script. Wallet (Secure External Password Store), variável de ambiente do agendador ou cofre de segredos ([conectividade](../17-conectividade/README.md)).
- **Relatório agendado que ninguém lê**: arquivo gerado há meses para uma pasta que ninguém abre. Registre quem consome cada exportação e revise a lista.
- **Linha de 32767 bytes**: limite do `UTL_FILE.PUT_LINE` (com `max_linesize` = 32767 no `FOPEN`); o padrão é 1024 e dá `ORA-29285` em linha longa.

## Documentação oficial

- [PL/SQL Packages and Types Reference — UTL_FILE](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/UTL_FILE.html)
- [PL/SQL Packages and Types Reference — UTL_SMTP](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/UTL_SMTP.html)
- [PL/SQL Packages and Types Reference — UTL_MAIL](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/UTL_MAIL.html)
- [Database Security Guide — Managing Fine-Grained Access to External Network Services](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/managing-fine-grained-access-in-pl-sql-packages-and-types.html)

## Veja também

- [Exportação para CSV](../15-casos-de-uso/10-exportar-csv.md)
- [Shell e PowerShell com SQL*Plus](../18-integracoes/05-csharp-powershell-shell.md)
- [SPOOL](../12-sqlplus-sqlcl/06-spool.md) e [SQLcl](../12-sqlplus-sqlcl/10-sqlcl.md)
- [Relatórios](07-relatorios.md)
- [DBMS_SCHEDULER em produção](01-scheduler-em-producao.md)
- [Pacotes nativos (UTL_FILE)](../09-plsql-avancado/16-pacotes-nativos.md)
