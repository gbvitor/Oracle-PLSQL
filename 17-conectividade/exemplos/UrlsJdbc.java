/*
 * UrlsJdbc.java — os formatos de URL do JDBC thin, lado a lado.
 *
 * Uso (Java 11+, executa o fonte direto, sem compilar à parte):
 *   export ORA_USER=estudo ORA_PASSWORD='Estudo#2026' ORA_HOSTPORTA=localhost:1521 ORA_SERVICO=FREEPDB1
 *   java -cp ojdbc11.jar UrlsJdbc.java
 *
 * ojdbc11.jar: Maven Central (com.oracle.database.jdbc:ojdbc11) ou a pasta lib/ do SQLcl.
 *
 * Resultado obtido com ojdbc11 23.26.2 contra Oracle 21c XE (serviço XEPDB1, SID XE):
 *   OK   @//host:porta/servico
 *   OK   @host:porta/servico
 *   OK   @tcp://host:porta/servico?connect_timeout=5      (Easy Connect Plus)
 *   OK   @(DESCRIPTION=...)                                (descritor completo)
 *   ERRO @host:porta:SID  -> ORA-01017 (o SID leva ao CDB$ROOT, onde o usuário do PDB não existe)
 *   ERRO serviço inexistente -> ORA-12514
 * Ver ../02-metodos-de-nomeacao.md.
 */
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

public class UrlsJdbc {
    public static void main(String[] args) {
        String usuario = System.getenv("ORA_USER");
        String senha = System.getenv("ORA_PASSWORD");
        String hp = System.getenv().getOrDefault("ORA_HOSTPORTA", "localhost:1521");
        String servico = System.getenv().getOrDefault("ORA_SERVICO", "FREEPDB1");
        String sid = System.getenv().getOrDefault("ORA_SID", "FREE");
        String host = hp.split(":")[0];
        String porta = hp.split(":")[1];

        String[] urls = {
            "jdbc:oracle:thin:@//" + hp + "/" + servico,
            "jdbc:oracle:thin:@" + hp + "/" + servico,
            "jdbc:oracle:thin:@tcp://" + hp + "/" + servico + "?connect_timeout=5",
            "jdbc:oracle:thin:@(DESCRIPTION=(ADDRESS=(PROTOCOL=TCP)(HOST=" + host + ")(PORT=" + porta
                + "))(CONNECT_DATA=(SERVICE_NAME=" + servico + ")))",
            "jdbc:oracle:thin:@" + hp + ":" + sid,                     // [legado] SID
            "jdbc:oracle:thin:@//" + hp + "/SERVICO_QUE_NAO_EXISTE"
        };
        for (String url : urls) {
            try (Connection c = DriverManager.getConnection(url, usuario, senha);
                 Statement s = c.createStatement();
                 ResultSet r = s.executeQuery("SELECT SYS_CONTEXT('USERENV','SERVICE_NAME') FROM dual")) {
                r.next();
                System.out.println("OK   " + url + "  -> servico " + r.getString(1));
            } catch (SQLException e) {
                System.out.println("ERRO " + url + "  -> " + e.getMessage().split("\n")[0]);
            }
        }
    }
}
