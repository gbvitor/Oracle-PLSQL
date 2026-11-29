package lab;

import java.math.BigDecimal;
import java.sql.BatchUpdateException;
import java.sql.CallableStatement;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.sql.Types;
import java.util.Arrays;

import oracle.ucp.jdbc.PoolDataSource;
import oracle.ucp.jdbc.PoolDataSourceFactory;

/**
 * Integração Java × Oracle com JDBC. Cada método mostra um padrão; o main executa
 * todos e confere os resultados (falha com exceção se algo divergir).
 *
 * Conexão por variáveis de ambiente: ORA_USER, ORA_PASSWORD, ORA_DSN (Easy Connect,
 * ex.: localhost:1521/FREEPDB1). Nunca senha no código.
 */
public final class Exemplos {

    private Exemplos() {
    }

    static String env(String nome) {
        String v = System.getenv(nome);
        if (v == null || v.isBlank()) {
            throw new IllegalStateException("defina a variável de ambiente " + nome);
        }
        return v;
    }

    static String url() {
        return "jdbc:oracle:thin:@" + env("ORA_DSN");
    }

    static Connection conectar() throws SQLException {
        Connection conn = DriverManager.getConnection(url(), env("ORA_USER"), env("ORA_PASSWORD"));
        // O padrão do JDBC é autocommit LIGADO: cada comando vira uma transação.
        // Para qualquer operação com mais de um comando, desligue e controle você.
        conn.setAutoCommit(false);
        // Aparece em V$SESSION.MODULE / CLIENT_IDENTIFIER (equivale a DBMS_APPLICATION_INFO).
        conn.setClientInfo("OCSID.MODULE", "lab-integracao-java");
        conn.setClientInfo("OCSID.CLIENTID", System.getProperty("user.name", "desconhecido"));
        return conn;
    }

    // --- 1. PreparedStatement com bind ------------------------------------------
    static int contarPedidos(Connection conn, String status) throws SQLException {
        String sql = "SELECT COUNT(*) FROM pedidos WHERE status = ?";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, status);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getInt(1);
            }
        }
    }

    // --- 2. Function PL/SQL ----------------------------------------------------
    static BigDecimal valorPedido(Connection conn, long idPedido) throws SQLException {
        try (CallableStatement cs = conn.prepareCall("{? = call int_api_pedidos.valor_pedido(?)}")) {
            cs.registerOutParameter(1, Types.NUMERIC);
            cs.setLong(2, idPedido);
            cs.execute();
            return cs.getBigDecimal(1);    // BigDecimal para dinheiro, nunca double
        }
    }

    // --- 3. Procedure com OUT NUMBER e OUT SYS_REFCURSOR -------------------------
    static long[] pedidosDoCliente(Connection conn, long idCliente) throws SQLException {
        try (CallableStatement cs = conn.prepareCall("{call int_api_pedidos.pedidos_do_cliente(?, ?, ?)}")) {
            cs.setLong(1, idCliente);
            cs.registerOutParameter(2, Types.NUMERIC);
            // Types.REF_CURSOR é o padrão JDBC 4.2; código antigo usa oracle.jdbc.OracleTypes.CURSOR.
            cs.registerOutParameter(3, Types.REF_CURSOR);
            cs.execute();
            int qtd = cs.getInt(2);
            long[] ids = new long[qtd];
            // Quem lê o REF CURSOR fecha o ResultSet (try-with-resources).
            try (ResultSet rs = cs.getObject(3, ResultSet.class)) {
                int i = 0;
                while (rs.next()) {
                    ids[i++] = rs.getLong("ID_PEDIDO");
                }
            }
            return ids;
        }
    }

    // --- 4. Erro de negócio pelo código ORA --------------------------------------
    static int codigoDoErro(Connection conn, long idCliente) {
        try {
            pedidosDoCliente(conn, idCliente);
            return 0;
        } catch (SQLException e) {
            // getErrorCode() devolve o número ORA sem sinal: 20001 para ORA-20001.
            return e.getErrorCode();
        }
    }

    // --- 5. Lote: addBatch / executeBatch -------------------------------------------
    static int[] cargaEmLote(Connection conn, Object[][] linhas) throws SQLException {
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO tmp_int_lote (id, descricao) VALUES (?, ?)")) {
            for (Object[] l : linhas) {
                ps.setObject(1, l[0]);
                ps.setObject(2, l[1]);
                ps.addBatch();
            }
            return ps.executeBatch();
        }
    }

    static long roundtrips(Connection conn) throws SQLException {
        String sql = "SELECT s.value FROM v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#"
                + " WHERE n.name = 'SQL*Net roundtrips to/from client'";
        try (Statement st = conn.createStatement(); ResultSet rs = st.executeQuery(sql)) {
            rs.next();
            return rs.getLong(1);
        }
    }

    static long roundtripsDoFetch(Connection conn, int fetchSize) throws SQLException {
        long antes = roundtrips(conn);
        try (PreparedStatement ps = conn.prepareStatement("SELECT level FROM dual CONNECT BY level <= 5000")) {
            ps.setFetchSize(fetchSize);    // padrão do driver Oracle: 10 linhas por round-trip
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    rs.getInt(1);
                }
            }
        }
        return roundtrips(conn) - antes - 1;
    }

    static void verificar(boolean ok, String descricao) {
        System.out.println((ok ? "OK      " : "FALHOU  ") + descricao);
        if (!ok) {
            throw new AssertionError(descricao);
        }
    }

    public static void main(String[] args) throws Exception {
        try (Connection conn = conectar()) {
            verificar(contarPedidos(conn, "ABERTO") == 3, "1 três pedidos ABERTO");
            verificar(valorPedido(conn, 1001).compareTo(new BigDecimal("1045.5")) == 0,
                    "2 valor do pedido 1001 = 1045.5 (BigDecimal)");
            verificar(Arrays.equals(pedidosDoCliente(conn, 1), new long[] {1022, 1015, 1006, 1001}),
                    "3 REF CURSOR com os 4 pedidos do cliente 1, do mais recente");
            verificar(codigoDoErro(conn, 999) == 20001, "4 cliente inexistente = ORA-20001");

            try (Statement st = conn.createStatement()) {
                st.execute("CREATE TABLE tmp_int_lote (id NUMBER PRIMARY KEY, descricao VARCHAR2(10) NOT NULL)");
            }
            try {
                Object[][] boas = new Object[500][];
                for (int i = 0; i < 500; i++) {
                    boas[i] = new Object[] {i + 1, "d" + (i + 1)};
                }
                long antes = roundtrips(conn);
                int[] contagens = cargaEmLote(conn, boas);
                long rt = roundtrips(conn) - antes - 1;
                System.out.println("        executeBatch(500): round-trips = " + rt);
                verificar(contagens.length == 500 && rt <= 3, "5 lote de 500 linhas em poucos round-trips");

                // Lote com erro no meio: JDBC levanta BatchUpdateException.
                Object[][] ruins = {{1001, "ok"}, {1002, "ok"}, {1, "duplicada"}, {1003, "ok"}};
                try {
                    cargaEmLote(conn, ruins);
                    verificar(false, "6 lote com PK repetida deveria falhar");
                } catch (BatchUpdateException e) {
                    System.out.println("        BatchUpdateException ORA-" + e.getErrorCode()
                            + ", updateCounts=" + Arrays.toString(e.getUpdateCounts()));
                    verificar(e.getErrorCode() == 1, "6 lote com PK repetida: ORA-00001");
                }
                try (Statement st = conn.createStatement();
                     ResultSet rs = st.executeQuery("SELECT COUNT(*) FROM tmp_int_lote WHERE id > 1000")) {
                    rs.next();
                    System.out.println("        linhas do lote ruim que ficaram (antes do rollback): " + rs.getInt(1));
                }
                conn.rollback();
            } finally {
                try (Statement st = conn.createStatement()) {
                    st.execute("DROP TABLE tmp_int_lote PURGE");
                }
            }

            long rt10 = roundtripsDoFetch(conn, 10);
            long rt1000 = roundtripsDoFetch(conn, 1000);
            System.out.println("        fetch de 5000 linhas: fetchSize 10 = " + rt10 + " round-trips; 1000 = " + rt1000);
            verificar(rt10 > 10 * rt1000, "7 fetchSize maior reduz round-trips");
        }

        // --- Pool de conexões (UCP) -------------------------------------------------
        PoolDataSource pool = PoolDataSourceFactory.getPoolDataSource();
        pool.setConnectionFactoryClassName("oracle.jdbc.pool.OracleDataSource");
        pool.setURL(url());
        pool.setUser(env("ORA_USER"));
        pool.setPassword(env("ORA_PASSWORD"));
        pool.setInitialPoolSize(1);
        pool.setMaxPoolSize(4);
        try (Connection c = pool.getConnection()) {
            // close() em conexão de pool DEVOLVE ao pool; não fecha a sessão no banco.
            verificar(c.isValid(2), "8 conexão emprestada do pool UCP");
        }
    }
}
