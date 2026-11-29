# Exemplos de conexão fora do SQL*Plus

Programas pequenos que exercitam os tópicos da seção com drivers reais. A conexão vem sempre de variáveis de ambiente; nenhum arquivo guarda senha.

```bash
export ORA_USER=estudo
export ORA_PASSWORD='Estudo#2026'
export ORA_DSN=localhost:1521/FREEPDB1
```

| Arquivo | Linguagem | O que mostra | Tópico |
|---|---|---|---|
| [testar_conexao.py](testar_conexao.py) | Python | Diagnóstico passo a passo: DNS, porta, listener/serviço, autenticação, sessão obtida (serviço, container, driver, criptografia) | [09](../09-diagnostico-de-conexao.md) |
| [pool_estado_residual.py](pool_estado_residual.py) | Python | O que sobrevive à devolução da conexão ao pool (NLS, identificador) e o que não sobrevive (transação) | [06](../06-connection-pools.md) |
| [UrlsJdbc.java](UrlsJdbc.java) | Java | Os formatos de URL do JDBC thin e o que acontece com o SID num banco multitenant | [02](../02-metodos-de-nomeacao.md) |

## Python

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt
.venv/bin/python testar_conexao.py "$ORA_DSN"
.venv/bin/python pool_estado_residual.py
```

O python-oracledb roda em modo **thin** por padrão: não precisa de Instant Client.

## Java

Precisa de Java 11 ou superior e do `ojdbc11.jar` (Maven Central, `com.oracle.database.jdbc:ojdbc11`, ou a pasta `lib/` do SQLcl, que já traz o driver):

```bash
export ORA_HOSTPORTA=localhost:1521 ORA_SERVICO=FREEPDB1 ORA_SID=FREE
java -cp ojdbc11.jar UrlsJdbc.java
```

## Validação

Executados em 2026-11-28 contra Oracle 21c XE 21.3 e Oracle AI Database 26ai Free 23.26.4, com python-oracledb 26.2.0 (thin) e ojdbc11 23.26.2. Os resultados obtidos estão no comentário de cada arquivo.
