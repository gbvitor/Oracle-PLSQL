# Diagnóstico de falhas de conexão

Erro de conexão se resolve **localizando a etapa** que falhou ([01](01-caminho-de-uma-conexao.md)): nome, rede, listener, serviço, processo, autenticação ou sessão já estabelecida. O código do erro quase sempre diz a etapa; o texto engana (ORA-01017 parece "senha errada" e muitas vezes é "banco errado").

## Árvore de decisão

```mermaid
flowchart TD
    A["Falha ao conectar"] --> B{"Código do erro"}
    B -->|"ORA-12154 / ORA-12262"| N["Nome não resolveu"]
    N --> N1["Alias existe no tnsnames.ora que o cliente lê? tnsping ALIAS mostra o arquivo"]
    N --> N2["Host resolve no DNS? nslookup host"]
    B -->|"ORA-12541 / ORA-12543 / ORA-12170"| R["Não chegou ao listener"]
    R --> R1["12541: nada escutando na porta - listener parado, porta errada, container sem porta publicada"]
    R --> R2["12170 / 12543: sem rota ou firewall descartando - testar porta com nc ou Test-NetConnection"]
    B -->|"ORA-12514 / ORA-12505"| S["Listener não conhece o serviço / SID"]
    S --> S1["lsnrctl services no servidor; PDB aberto? nome com domínio? trocar SID por SERVICE_NAME"]
    B -->|"ORA-12519 / ORA-12520 / ORA-00020 / ORA-00018"| P["Sem processo ou sessão disponível"]
    P --> P1["V$RESOURCE_LIMIT: processes e sessions; pool vazando? DRCP parado em :pooled?"]
    B -->|"ORA-01017 / ORA-28000 / ORA-28001 / ORA-01045 / ORA-28040"| U["Autenticação"]
    U --> U1["01017: senha, caixa da senha, ou CDB em vez de PDB; 28000: bloqueada; 28001: expirada; 01045: sem CREATE SESSION; 28040: driver antigo"]
    B -->|"ORA-03113 / ORA-03135 durante o uso"| D["Conexão perdida"]
    D --> D1["Alert log: processo morreu? Firewall cortou conexão ociosa? EXPIRE_TIME e validação no pool"]
```

## Tabela de erros

| Erro | Etapa | Causa típica | Verificação |
|---|---|---|---|
| ORA-12154 | Nome | Alias não encontrado; `TNS_ADMIN` errado; no cliente 21c, também host que não resolve (**testado**) | `tnsping ALIAS`; `echo $TNS_ADMIN` |
| ORA-12262 | Nome | Host não resolve (mensagem nova, cliente 23ai/26ai, **testado**) | `nslookup host` |
| ORA-12545 | Nome / rede | Host ou objeto inexistente; sintaxe `host:porta:SID` fora do JDBC (**testado**) | Conferir a string |
| ORA-12541 | Rede | Nada escutando: listener parado, porta errada (**testado**) | `lsnrctl status`; `nc -vz host 1521` |
| ORA-12170 | Rede | Timeout: firewall descarta pacotes, IP sem rota | `nc -vz -w 5 host 1521`; rota e firewall |
| ORA-12543 | Rede | Host inalcançável | Rede, VPN |
| ORA-12514 | Serviço | Serviço não registrado: nome errado, PDB fechado, `LOCAL_LISTENER` errado (**testado**) | `lsnrctl services`; `V$ACTIVE_SERVICES` |
| ORA-12505 | Serviço | SID desconhecido do listener | Usar `SERVICE_NAME` |
| ORA-12519 / ORA-12520 | Processo | Sem *handler*: limite de `PROCESSES` atingido; DRCP parado com `:pooled` (**testado**: DPY-6000 no python-oracledb) | `V$RESOURCE_LIMIT`; `DBA_CPOOL_INFO` |
| ORA-00020 / ORA-00018 | Processo / sessão | Máximo de processos / sessões | `V$RESOURCE_LIMIT`; quem ocupa (script, passo 4) |
| ORA-01017 | Autenticação | Senha errada (sensível a maiúsculas), usuário inexistente, **serviço do CDB em vez do PDB** (**testado**) | Conferir `SERVICE_NAME`; `DBA_USERS` |
| ORA-28000 | Autenticação | Conta bloqueada (tentativas erradas, `FAILED_LOGIN_ATTEMPTS`) (**testado**) | `DBA_USERS.ACCOUNT_STATUS`, `LOCK_DATE` |
| ORA-28001 | Autenticação | Senha expirada; sem terminal para trocar, o SQL*Plus terminou em ORA-00988 (**testado**) | `DBA_USERS.EXPIRY_DATE`; trocar a senha |
| ORA-01045 | Autenticação | Usuário sem `CREATE SESSION` (**testado**) | `DBA_SYS_PRIVS` |
| ORA-28040 | Autenticação | Driver antigo demais para o protocolo de senha exigido | Atualizar o driver ([04](04-sqlnet-e-seguranca-de-rede.md)) |
| ORA-12638 | Autenticação | `NTS` no Windows sem domínio | `SQLNET.AUTHENTICATION_SERVICES = (NONE)` no cliente |
| DPY-3001 | Rede | Servidor exige criptografia nativa e o cliente é python-oracledb thin (**testado**) | Thick mode ou TLS |
| ORA-03113 / ORA-03135 | Sessão | Processo servidor morreu (ver alert log), firewall cortou conexão ociosa, rede | Alert log; `SQLNET.EXPIRE_TIME`; validação no pool |

O texto das mensagens muda com a versão do cliente e com o idioma (`NLS_LANG`); o código não. Mais erros em [Erros ORA- comuns](../referencias/04-erros-ora.md).

## Roteiro passo a passo

1. **Reproduza fora da aplicação**, com a mesma string: SQL*Plus, SQLcl ou [exemplos/testar_conexao.py](exemplos/testar_conexao.py), que testa DNS, porta, listener, autenticação e mostra a sessão obtida. Se funciona fora e não dentro, o problema é a configuração da aplicação (string, pool, driver).
2. **Nome**: `tnsping ALIAS` mostra o arquivo lido e o descritor resolvido; `nslookup host`.
3. **Porta**: `nc -vz host 1521` (Linux/macOS) ou `Test-NetConnection host -Port 1521` (PowerShell). Recusada = nada escutando; sem resposta = firewall ou rota.
4. **Listener e serviço** (no servidor): `lsnrctl status`, `lsnrctl services`. O serviço aparece? `READY`?
5. **Banco** (com outra conexão que funciona): o [script](09-diagnostico-de-conexao.sql) mostra serviços ativos, situação da conta, limites de processos e sessões, quem ocupa as sessões, local do alert log e parâmetros de rede.
6. **Logs**: alert log do banco (ORA-00020, processos que morreram), log do listener (`diag/tnslsnr/<host>/listener/alert/log.xml` — conexões recusadas e o motivo). Trace do cliente (`TRACE_LEVEL_CLIENT` no `sqlnet.ora`) é o último recurso: gera muito volume.

**Recomendação**: anote cada passo e o resultado. "Funciona no meu computador e não no servidor" quase sempre é diferença de `TNS_ADMIN`, DNS, firewall ou versão do driver — e a anotação mostra qual.

## Veja também

- [O caminho de uma conexão](01-caminho-de-uma-conexao.md)
- [Métodos de nomeação](02-metodos-de-nomeacao.md)
- [Listener e serviços](03-listener-e-servicos.md)
- [Usuários, perfis e senhas](../13-administracao/03-usuarios-e-perfis.md)
- [Playbook: sessões e bloqueios](../playbooks/09-sessoes-e-bloqueios.md)
- [Erros ORA- comuns](../referencias/04-erros-ora.md)

## Documentação oficial

- [Net Services Administrator's Guide — Testing Connections / Troubleshooting Oracle Net Services](https://docs.oracle.com/en/database/oracle/oracle-database/19/netag/troubleshooting-oracle-net-services.html)
- [Database Error Messages 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/errmg/index.html)
- [Net Services Reference — Listener Control Utility](https://docs.oracle.com/en/database/oracle/oracle-database/19/netrf/listener-control-utility.html)
