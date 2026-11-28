/**
 * Integração Node.js/TypeScript × Oracle com node-oracledb (modo thin, sem Instant Client).
 *
 *   npm install
 *   export ORA_USER=estudo ORA_PASSWORD='...' ORA_DSN=localhost:1521/FREEPDB1
 *   npm run exemplos
 *
 * Requer o schema de exemplo e 18-integracoes/00-preparar.sql. Cada bloco confere o
 * resultado e o processo termina com código 1 se algo divergir.
 */
import oracledb from "oracledb";

function env(nome: string): string {
  const v = process.env[nome];
  if (!v) throw new Error(`defina a variável de ambiente ${nome}`);
  return v;
}

const config: oracledb.ConnectionAttributes = {
  user: env("ORA_USER"),
  password: env("ORA_PASSWORD"),
  connectString: env("ORA_DSN"),
};

let falhas = 0;
function verificar(ok: boolean, descricao: string): void {
  console.log(`${ok ? "OK    " : "FALHOU"}  ${descricao}`);
  if (!ok) falhas++;
}

async function roundtrips(conn: oracledb.Connection): Promise<number> {
  const r = await conn.execute<[number]>(
    `SELECT s.value FROM v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#
      WHERE n.name = 'SQL*Net roundtrips to/from client'`);
  return Number(r.rows![0][0]);
}

async function main(): Promise<void> {
  const conn = await oracledb.getConnection(config);
  try {
    // Identificação em V$SESSION.
    conn.module = "lab-integracao-node";
    conn.clientId = process.env.USER ?? "desconhecido";
    verificar(oracledb.autoCommit === false, "0 autoCommit desligado por padrão");

    // 1. Consulta com bind nomeado e linhas como objeto.
    const r1 = await conn.execute<{ ID_PEDIDO: number; STATUS: string }>(
      `SELECT id_pedido, status FROM pedidos WHERE status = :status ORDER BY id_pedido`,
      { status: "ABERTO" },
      { outFormat: oracledb.OUT_FORMAT_OBJECT });
    verificar(r1.rows!.length === 3 && r1.rows![0].ID_PEDIDO === 1022, "1 três pedidos ABERTO, o primeiro é 1022");

    // 2. Function PL/SQL; o valor monetário volta como texto para não virar float.
    const r2 = await conn.execute<{ ret: string }>(
      `BEGIN :ret := int_api_pedidos.valor_pedido(:id); END;`,
      { ret: { dir: oracledb.BIND_OUT, type: oracledb.STRING, maxSize: 40 }, id: 1001 });
    verificar(r2.outBinds!.ret === "1045.5", `2 valor do pedido 1001 = ${r2.outBinds!.ret}`);

    // 3. Procedure com OUT NUMBER e OUT SYS_REFCURSOR. Quem lê, fecha.
    const r3 = await conn.execute<{ qtd: number; cur: oracledb.ResultSet<[number]> }>(
      `BEGIN int_api_pedidos.pedidos_do_cliente(:id, :qtd, :cur); END;`,
      { id: 1,
        qtd: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER },
        cur: { dir: oracledb.BIND_OUT, type: oracledb.CURSOR } });
    const rs = r3.outBinds!.cur;
    const ids: number[] = [];
    try {
      let linha;
      while ((linha = await rs.getRow())) ids.push(linha[0]);
    } finally {
      await rs.close();
    }
    verificar(r3.outBinds!.qtd === 4 && ids.join() === "1022,1015,1006,1001", `3 REF CURSOR: ${ids.join()}`);

    // 4. Erro de negócio pelo número, não pelo texto.
    try {
      await conn.execute(`BEGIN int_api_pedidos.pedidos_do_cliente(999, :q, :c); END;`,
        { q: { dir: oracledb.BIND_OUT, type: oracledb.NUMBER },
          c: { dir: oracledb.BIND_OUT, type: oracledb.CURSOR } });
      verificar(false, "4 cliente 999 deveria falhar");
    } catch (e) {
      const err = e as { errorNum?: number; code?: string };
      verificar(err.errorNum === 20001, `4 cliente inexistente = ${err.code}`);
    }

    // 5. executeMany com batchErrors: as válidas entram, as inválidas voltam com a posição.
    await conn.execute(`CREATE TABLE tmp_int_lote (id NUMBER PRIMARY KEY, descricao VARCHAR2(10) NOT NULL)`);
    try {
      const linhas = [[1, "um"], [2, "dois"], [2, "repetido"], [3, "texto longo demais"], [4, "quatro"]];
      const antes = await roundtrips(conn);
      const r5 = await conn.executeMany(`INSERT INTO tmp_int_lote VALUES (:1, :2)`, linhas, {
        batchErrors: true,
        bindDefs: [{ type: oracledb.NUMBER }, { type: oracledb.STRING, maxSize: 100 }],
      });
      const rt = (await roundtrips(conn)) - antes - 1;
      // Testado no node-oracledb 26.0.0 (thin): cada item de batchErrors trouxe offset e
      // message, mas errorNum e code vieram undefined. Extrair da mensagem funciona nos dois modos.
      const codigo = (b: Error) => b.message.match(/ORA-\d{5}/)?.[0] ?? "desconhecido";
      const erros = (r5.batchErrors ?? []).map((b) => `${b.offset}:${codigo(b)}`).sort();
      verificar(r5.rowsAffected === 3 && erros.join() === "2:ORA-00001,3:ORA-12899",
        `5 executeMany: 3 inseridas, erros ${erros.join()}, ${rt} round-trip(s)`);
      await conn.rollback();
    } finally {
      await conn.execute(`DROP TABLE tmp_int_lote PURGE`);
    }

    // 6. fetchArraySize: linhas por round-trip ao ler.
    const medir = async (tamanho: number) => {
      const antes = await roundtrips(conn);
      const r = await conn.execute(`SELECT level FROM dual CONNECT BY level <= 5000`, [],
        { fetchArraySize: tamanho, prefetchRows: tamanho });
      if (r.rows!.length !== 5000) throw new Error("contagem errada");
      return (await roundtrips(conn)) - antes - 1;
    };
    const rt10 = await medir(10);
    const rt1000 = await medir(1000);
    verificar(rt10 > 10 * rt1000, `6 5000 linhas: fetchArraySize 10 = ${rt10} round-trips; 1000 = ${rt1000}`);
  } finally {
    await conn.close();
  }

  // 7. Pool: getConnection empresta, close devolve.
  const pool = await oracledb.createPool({ ...config, poolMin: 1, poolMax: 4, poolIncrement: 1 });
  const c = await pool.getConnection();
  verificar(c.oracleServerVersion > 0, `7 conexão do pool, servidor ${c.oracleServerVersionString}`);
  await c.close();
  await pool.close(0);

  if (falhas > 0) process.exitCode = 1;
}

main().catch((e) => {
  console.error(e);
  process.exitCode = 1;
});
