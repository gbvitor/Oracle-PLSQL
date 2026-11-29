# Chamar serviços HTTP de dentro do banco

O banco pode ser **cliente** HTTP: `UTL_HTTP` (nativo), `HTTPURITYPE` (leitura simples) e `APEX_WEB_SERVICE` (se o APEX estiver instalado). Útil para consultar um serviço de CEP, avisar um sistema, buscar cotação. Também é uma das decisões que mais causam incidente — leia a seção "Antes de usar" até o fim.

Script: [07-http-de-dentro-do-banco.sql](07-http-de-dentro-do-banco.sql). **Testado** em 21c XE e 26ai Free contra um servidor de eco em Python no host do Docker. Marcado como `manual` no executor de testes porque precisa do serviço e da ACL.

## 1. ACL: sem ela, nada sai `[11g+]`

Toda conexão de rede a partir de PL/SQL (`UTL_HTTP`, `UTL_TCP`, `UTL_SMTP`) passa por uma lista de controle de acesso. Sem permissão: **Testado** `ORA-29273: HTTP request failed` com `ORA-24247: network access denied by access control list (ACL)` na pilha.

O DBA libera host, faixa de portas e privilégio para o usuário:

```sql
BEGIN
    DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
        host       => 'api.exemplo.com',
        lower_port => 443,
        upper_port => 443,
        ace        => xs$ace_type(privilege_list => xs$name_list('http'),
                                  principal_name => 'APP_INTEGRACAO',
                                  principal_type => xs_acl.ptype_db));
END;
/
```

- `'http'` libera só HTTP; `'connect'` libera qualquer conexão TCP ao host (mais amplo).
- `host` aceita curinga (`'*.exemplo.com'`) — **Recomendação**: libere o host exato.
- Consultar: `DBA_HOST_ACES` (DBA) e `USER_HOST_ACES` (o próprio usuário). Remover: `REMOVE_HOST_ACE`.
- `APPEND_HOST_ACE` é a API do 12c+; código antigo usa `CREATE_ACL`/`ADD_PRIVILEGE`/`ASSIGN_ACL`, ainda funcionais mas obsoletos.

## 2. HTTPS: wallet

Para `https://`, o banco precisa confiar no certificado do servidor: os certificados raiz/intermediários da cadeia ficam num **Oracle wallet** no servidor do banco, informado com `UTL_HTTP.SET_WALLET('file:/caminho/wallet', senha)` ou por parâmetro da chamada. A criação do wallet (`orapki`) e o caminho são tarefa de DBA ([17 — Conectividade](../17-conectividade/README.md) trata de wallets). **Não executado** no laboratório (só HTTP). Erro típico sem wallet: `ORA-29024: Certificate validation failure`.

## 3. Chamada completa

O bloco 2.2 do script mostra o padrão: `SET_TRANSFER_TIMEOUT`, `BEGIN_REQUEST` com método, `SET_HEADER` (`Content-Type`, `Content-Length` em **bytes**), `WRITE_TEXT`, `GET_RESPONSE`, leitura com `READ_LINE` até `END_OF_BODY`, e `END_RESPONSE` também no caminho de erro. **Testado**: `POST` com o JSON do pedido 1001 → `status 201` e o corpo ecoado.

Pontos que o script comprova:

| Comportamento | Resultado |
|---|---|
| `UTL_HTTP.REQUEST(url)` | **Documentado**: devolve só os primeiros 2.000 bytes do corpo e não mostra o status — serve para teste |
| Serviço responde 503 | **Testado**: não é exceção: `status_code = 503`; o código precisa verificar |
| Serviço lento com `SET_TRANSFER_TIMEOUT(2)` | **Testado**: `ORA-29273` com `ORA-29276: transfer timeout` em ~2 s |
| `GET_RESPONSE(BEGIN_REQUEST(...))` direto | **Testado**: não compila: o parâmetro é `IN OUT` (`PLS-00363`); use variável |
| Resposta não fechada em erro | **Documentado** (não reproduzido no laboratório): a sessão tem limite de requisições abertas; depois de algumas falhas, `ORA-29270: too many open HTTP requests` (por isso o `END_RESPONSE` no `EXCEPTION`) |

## Antes de usar: os riscos

1. **Transação aberta esperando a rede.** Se a chamada está no meio de uma transação com linhas travadas, cada segundo de latência do serviço é um segundo de bloqueio para quem precisa daquelas linhas. Um serviço lento derruba o sistema inteiro pelos locks.
2. **Sem atomicidade.** `ROLLBACK` não desfaz a chamada HTTP. Se a transação falha depois do `POST`, o outro sistema recebeu um aviso de algo que não aconteceu.
3. **Trigger chamando HTTP**: as duas coisas acima, multiplicadas pelo número de linhas, e invisíveis para quem faz o `UPDATE`.
4. **Retentativa** dentro da sessão do usuário prolonga o problema; sem idempotência no destino, duplica o efeito.
5. **Rede do servidor do banco**: firewall, proxy (`UTL_HTTP.SET_PROXY`), DNS — normalmente o servidor de banco não deveria sair para a internet, e liberar isso é decisão de segurança.

**Recomendação**: use HTTP síncrono no banco só para leitura rápida, fora de transação com travas, com timeout curto e tratamento de status. Para **avisar** outro sistema de algo que aconteceu no banco, use o [padrão outbox](09-padroes-de-integracao.md): grave o evento na mesma transação e deixe um job (ou um processo fora do banco) entregar, com retentativa e idempotência.

## APEX_WEB_SERVICE

Se o APEX estiver instalado, `APEX_WEB_SERVICE.MAKE_REST_REQUEST` encapsula `UTL_HTTP` (cabeçalhos, corpo em CLOB, status em `APEX_WEB_SERVICE.G_STATUS_CODE`). Usa a mesma ACL e o mesmo wallet — para o usuário do APEX (`APEX_xxxxxx`), não só para o seu. **Não executado** (APEX não instalado no laboratório).

## Veja também

- [Padrões de integração](09-padroes-de-integracao.md)
- [Quando não usar PL/SQL](10-quando-nao-usar-plsql.md) — HTTP é um dos casos clássicos
- [Transação autônoma](../09-plsql-avancado/12-transacao-autonoma.md) — e por que ela não resolve o problema 2
- [Locks](../06-dml-e-transacoes/08-locks.md) · [Locks e bloqueios (administração)](../13-administracao/07-locks-e-bloqueios.md)
- [Privilégios e roles](../13-administracao/04-privilegios-e-roles.md)

## Documentação oficial

- [PL/SQL Packages and Types Reference 19c — UTL_HTTP](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/UTL_HTTP.html)
- [PL/SQL Packages and Types Reference 19c — DBMS_NETWORK_ACL_ADMIN](https://docs.oracle.com/en/database/oracle/oracle-database/19/arpls/DBMS_NETWORK_ACL_ADMIN.html)
- [Database Security Guide 19c — Managing Fine-Grained Access to External Network Services](https://docs.oracle.com/en/database/oracle/oracle-database/19/dbseg/managing-fine-grained-access-in-pl-sql-packages-and-types.html)
