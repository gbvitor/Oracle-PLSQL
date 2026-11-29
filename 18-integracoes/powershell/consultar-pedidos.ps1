<#
  Consulta pedidos via ODP.NET a partir do PowerShell 7+.
  Validado: não executado — o laboratório não tem PowerShell nem .NET.

  Pré-requisito: a DLL Oracle.ManagedDataAccess.dll do pacote NuGet Oracle.ManagedDataAccess.Core
  (ou a do ODAC) num caminho conhecido. Credenciais por variável de ambiente.

    $env:ORA_USER='estudo'; $env:ORA_PASSWORD='...'; $env:ORA_DSN='localhost:1521/FREEPDB1'
    ./consultar-pedidos.ps1 -Status ABERTO -Dll ./Oracle.ManagedDataAccess.dll
#>
param(
    [Parameter(Mandatory)] [ValidatePattern('^[A-Z]{1,12}$')] [string] $Status,
    [Parameter(Mandatory)] [string] $Dll
)
$ErrorActionPreference = 'Stop'
Add-Type -Path $Dll

$cs = "User Id=$($env:ORA_USER);Password=$($env:ORA_PASSWORD);Data Source=$($env:ORA_DSN)"
$conn = [Oracle.ManagedDataAccess.Client.OracleConnection]::new($cs)
try {
    $conn.Open()
    $cmd = $conn.CreateCommand()
    $cmd.BindByName = $true
    $cmd.CommandText = 'SELECT id_pedido, data_pedido, status FROM pedidos WHERE status = :status ORDER BY id_pedido'
    [void]$cmd.Parameters.Add('status', [Oracle.ManagedDataAccess.Client.OracleDbType]::Varchar2)
    $cmd.Parameters['status'].Value = $Status

    $tabela = [System.Data.DataTable]::new()
    $adapter = [Oracle.ManagedDataAccess.Client.OracleDataAdapter]::new($cmd)
    [void]$adapter.Fill($tabela)
    $tabela | Format-Table -AutoSize          # ou: $tabela | Export-Csv pedidos.csv -NoTypeInformation
}
catch [Oracle.ManagedDataAccess.Client.OracleException] {
    Write-Error "ORA-$('{0:D5}' -f $_.Exception.Number): $($_.Exception.Message)"
    exit 1
}
finally {
    $conn.Dispose()
}
