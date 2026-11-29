# C# (ODP.NET), PowerShell e Shell

Três caminhos comuns em ambiente corporativo: aplicação .NET, automação no Windows e scripts no servidor Linux.

| Arquivo | Linguagem | Situação |
|---|---|---|
| [csharp/Program.cs](csharp/Program.cs) + [Integracao.csproj](csharp/Integracao.csproj) | C# com ODP.NET Managed Driver | **Não executado** (o laboratório não tem SDK .NET); revisado contra a API |
| [powershell/consultar-pedidos.ps1](powershell/consultar-pedidos.ps1) | PowerShell 7 com a DLL do ODP.NET | **Não executado** (sem PowerShell no laboratório) |
| [shell/exportar-pedidos.sh](shell/exportar-pedidos.sh) | Bash com SQL*Plus ou SQLcl | **Testado** com SQL*Plus 21c (no container) e SQLcl 26.3.1, contra 21c XE e 26ai Free |

## C# com ODP.NET

`Oracle.ManagedDataAccess.Core` (NuGet) é o driver 100% gerenciado para .NET (Core/5+): sem Oracle Client. `Oracle.ManagedDataAccess` é o equivalente para .NET Framework; o "unmanaged" (`Oracle.DataAccess`) depende do Oracle Client e só se justifica por recurso específico.

Pontos que o exemplo mostra:

- **`BindByName = true`.** O padrão do ODP.NET é bind **por posição**: a ordem em que os parâmetros são adicionados manda, não o nome. Com dois parâmetros fora de ordem, os valores trocam de lugar sem erro nenhum. É a armadilha número um de quem vem do SQL Server.
- **Transação**: sem `BeginTransaction()`, cada comando é confirmado sozinho (autocommit).
- **REF CURSOR** como `OracleDbType.RefCursor` de saída: depois do `ExecuteNonQuery()`, o valor do parâmetro é um `OracleRefCursor`, lido com `GetDataReader()` e fechado com `using`.
- **Array binding** (`ArrayBindCount` + arrays nos parâmetros): N linhas em uma execução, o equivalente a `executemany`/`addBatch`.
- **Erro** por `OracleException.Number` (`catch ... when (e.Number == 20001)`).
- **Pool** ligado por padrão na string de conexão (`Pooling=true`, `Min Pool Size`, `Max Pool Size`); `Dispose()`/`using` devolve ao pool.
- `ModuleName` e `ClientId` na conexão para aparecer em `V$SESSION`.

## PowerShell

PowerShell não tem driver Oracle próprio: carrega a DLL do ODP.NET com `Add-Type -Path` e usa as mesmas classes do C#. O script valida o parâmetro com `ValidatePattern` antes de qualquer acesso, usa bind, preenche um `DataTable` (que vira `Export-Csv` numa linha) e devolve código de saída 1 com o `ORA-` formatado em caso de erro.

Alternativa sem .NET: chamar `sqlplus`/`sql` como no Shell abaixo — mais simples de implantar, pior para tratar resultado estruturado.

## Shell com SQL*Plus ou SQLcl

[exportar-pedidos.sh](shell/exportar-pedidos.sh) exporta pedidos de um status em CSV. **Testado**:

```text
$ ./exportar-pedidos.sh ABERTO
"ID_PEDIDO","DATA_PEDIDO","STATUS","VALOR"
1022,"2026-09-29T16:10:00","ABERTO",1513
...
$ ORA_PASSWORD=errada ./exportar-pedidos.sh ABERTO      → código de saída 249
$ ORA_USER=system ... ./exportar-pedidos.sh ABERTO      → código de saída 174 (ORA-00942)
$ ./exportar-pedidos.sh "X';DROP"                        → código de saída 2 (recusado antes do banco)
```

O que cada detalhe resolve:

| Detalhe | Por quê |
|---|---|
| `sqlplus -S -L /nolog` + `CONNECT` dentro do heredoc | Senha fora da linha de comando (que aparece no `ps` para qualquer usuário da máquina) |
| `-L` | Uma tentativa de login. Sem ele, senha errada faz o SQL*Plus pedir usuário de novo e o script fica parado esperando teclado |
| `WHENEVER SQLERROR EXIT SQL.SQLCODE` | Erro de SQL vira código de saída ≠ 0; sem ele, o script "dá certo" com erro na saída |
| `WHENEVER OSERROR EXIT 9` | Erro de sistema operacional (spool sem permissão etc.) também |
| `VARIABLE` + `EXEC :status := ...` | O valor entra como bind; o texto do SQL não muda |
| Validação com regex antes | Mesmo com bind, o valor passa pelo texto do heredoc; só o formato esperado entra |
| `EXIT 0` explícito | Saída limpa e previsível (o `EXIT` padrão faz commit — `EXITCOMMIT ON`) |

Armadilhas **testadas**:

- **Código de saída tem 8 bits no Unix.** `SQL.SQLCODE` de `ORA-01017` saiu como **249** (1017 % 256) e `ORA-00942` como **174** (942 % 256). Um código múltiplo de 256 sairia como **0**, parecendo sucesso: `ORA-01536`, `ORA-04096`... Use o código só como "falhou"; o diagnóstico está na saída. Para garantir ≠ 0, `WHENEVER SQLERROR EXIT FAILURE`.
- **CSV no SQLcl**: o SQLcl 26.3.1 **ignorou** `SET MARKUP CSV ON` (manteve o formato de colunas); `SET SQLFORMAT CSV` funcionou. No SQL*Plus é o contrário (`SET MARKUP CSV ON` `[12.2+]`; `SQLFORMAT` não existe). O script escolhe pelo nome do executável.
- **Erros `SP2-`** (comando do próprio SQL*Plus) **não** disparam `WHENEVER SQLERROR`.

Mais sobre o cliente: [12 — SQL*Plus e SQLcl](../12-sqlplus-sqlcl/README.md), em especial [WHENEVER SQLERROR](../12-sqlplus-sqlcl/07-whenever-sqlerror.md) e [spool](../12-sqlplus-sqlcl/06-spool.md).

## Veja também

- [Princípios de integração](01-principios.md)
- [Exportar CSV (caso de uso)](../15-casos-de-uso/10-exportar-csv.md)
- [19 — Automação e dados](../19-automacao-e-dados/README.md) — quando o agendamento deve ficar no banco e não no cron
- [17 — Conectividade](../17-conectividade/README.md)

## Documentação oficial

- [Oracle Data Provider for .NET Developer's Guide 19c](https://docs.oracle.com/en/database/oracle/oracle-database/19/odpnt/index.html)
- [SQL*Plus User's Guide and Reference 19c — WHENEVER SQLERROR](https://docs.oracle.com/en/database/oracle/oracle-database/19/sqpug/WHENEVER-SQLERROR.html)
- [SQLcl — documentação](https://docs.oracle.com/en/database/oracle/sql-developer-command-line/)
