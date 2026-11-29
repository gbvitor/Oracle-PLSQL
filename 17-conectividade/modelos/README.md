# Modelos de configuração do Oracle Net

Arquivos de exemplo com valores **fictícios** (domínio `example.com`, serviços inventados). Copie, ajuste e nunca versione o arquivo real de um ambiente com senha, host interno ou wallet: o [.gitignore](../../.gitignore) do repositório ignora `tnsnames.ora`, `sqlnet.ora` e `wallet/` em qualquer pasta — por isso os modelos têm o sufixo `.exemplo.ora`.

| Arquivo | Para quê | Explicação |
|---|---|---|
| [tnsnames.exemplo.ora](tnsnames.exemplo.ora) | Aliases: um host, failover, serviço de relatórios, DRCP, TLS, SID (legado) | [02 — Métodos de nomeação](../02-metodos-de-nomeacao.md) |
| [sqlnet-cliente.exemplo.ora](sqlnet-cliente.exemplo.ora) | Ordem de nomeação, timeouts, criptografia pedida pelo cliente, wallet | [04 — sqlnet.ora e segurança](../04-sqlnet-e-seguranca-de-rede.md) |
| [sqlnet-servidor.exemplo.ora](sqlnet-servidor.exemplo.ora) | Keepalive, timeout de autenticação, criptografia exigida, lista de máquinas | [04 — sqlnet.ora e segurança](../04-sqlnet-e-seguranca-de-rede.md) |

Os nomes são didáticos: no uso real os arquivos se chamam sempre `tnsnames.ora` e `sqlnet.ora`.
