// Integração C# × Oracle com ODP.NET Managed Driver (Oracle.ManagedDataAccess.Core).
// Validado: não executado — o laboratório não tem SDK .NET. Revisado contra a API do ODP.NET;
// confira os resultados com os valores conferidos em Python/Java/Node (README da seção).
using System.Data;
using Oracle.ManagedDataAccess.Client;

static string Env(string n) => Environment.GetEnvironmentVariable(n)
    ?? throw new InvalidOperationException($"defina {n}");

var connString = $"User Id={Env("ORA_USER")};Password={Env("ORA_PASSWORD")};Data Source={Env("ORA_DSN")};"
               + "Pooling=true;Min Pool Size=1;Max Pool Size=4";   // pool é LIGADO por padrão no ODP.NET

using var conn = new OracleConnection(connString);
conn.Open();
conn.ModuleName = "lab-integracao-csharp";      // V$SESSION.MODULE
conn.ClientId = Environment.UserName;           // V$SESSION.CLIENT_IDENTIFIER

// 1. Bind por NOME exige BindByName = true. O padrão do ODP.NET é bind por POSIÇÃO:
//    com dois parâmetros adicionados fora de ordem, os valores trocam de lugar sem erro.
using (var cmd = new OracleCommand("SELECT COUNT(*) FROM pedidos WHERE status = :status", conn))
{
    cmd.BindByName = true;
    cmd.Parameters.Add("status", OracleDbType.Varchar2).Value = "ABERTO";
    Console.WriteLine($"1. pedidos ABERTO: {cmd.ExecuteScalar()}");                 // esperado 3
}

// 2 e 3. Procedure com OUT NUMBER e OUT SYS_REFCURSOR, dentro de transação explícita.
using (var tx = conn.BeginTransaction())
using (var cmd = new OracleCommand("int_api_pedidos.pedidos_do_cliente", conn))
{
    cmd.CommandType = CommandType.StoredProcedure;
    cmd.BindByName = true;
    cmd.Parameters.Add("p_id_cliente", OracleDbType.Int32).Value = 1;
    cmd.Parameters.Add("p_qtd", OracleDbType.Decimal).Direction = ParameterDirection.Output;
    cmd.Parameters.Add("p_pedidos", OracleDbType.RefCursor).Direction = ParameterDirection.Output;
    try
    {
        cmd.ExecuteNonQuery();
        Console.WriteLine($"2. cliente 1: {cmd.Parameters["p_qtd"].Value} pedidos");  // esperado 4
        // O parâmetro de saída é um OracleRefCursor; quem lê fecha (using).
        using var refCursor = (Oracle.ManagedDataAccess.Types.OracleRefCursor)cmd.Parameters["p_pedidos"].Value;
        using var reader = refCursor.GetDataReader();
        while (reader.Read())
            Console.WriteLine($"   {reader.GetDecimal(0)} {reader.GetString(2)} {reader.GetDecimal(3)}");
        tx.Commit();
    }
    catch (OracleException e) when (e.Number == 20001)   // decide pelo número, não pelo texto
    {
        tx.Rollback();
        Console.WriteLine("cliente inexistente");
    }
}

// 4. Array binding: N linhas numa execução (equivale a executemany / addBatch).
using (var cmd = new OracleCommand("CREATE TABLE tmp_int_lote (id NUMBER PRIMARY KEY, descricao VARCHAR2(10))", conn))
    cmd.ExecuteNonQuery();
try
{
    using var tx = conn.BeginTransaction();
    using var cmd = new OracleCommand("INSERT INTO tmp_int_lote VALUES (:id, :descricao)", conn);
    cmd.BindByName = true;
    cmd.ArrayBindCount = 3;
    cmd.Parameters.Add("id", OracleDbType.Int32).Value = new[] { 1, 2, 3 };
    cmd.Parameters.Add("descricao", OracleDbType.Varchar2).Value = new[] { "um", "dois", "tres" };
    Console.WriteLine($"4. linhas inseridas em lote: {cmd.ExecuteNonQuery()}");    // esperado 3
    tx.Rollback();
}
finally
{
    using var drop = new OracleCommand("DROP TABLE tmp_int_lote PURGE", conn);
    drop.ExecuteNonQuery();
}
