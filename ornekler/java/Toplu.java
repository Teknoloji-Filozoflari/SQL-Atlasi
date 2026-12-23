import java.sql.*;

public class Toplu {
    public static void main(String[] args) throws SQLException {
        var adres = "jdbc:oracle:thin:@//localhost:1521/FREEPDB1";

        try (var baglanti = DriverManager.getConnection(adres, "ogren", "ogren");
             var komut = baglanti.prepareStatement("INSERT INTO okutma (okutma_id, barkod) VALUES (?, ?)")) {
            baglanti.createStatement().execute("TRUNCATE TABLE okutma");   // ikinci kez çalıştırabilmek için
            baglanti.setAutoCommit(false);

            for (int n = 1; n <= 5000; n++) {
                komut.setInt(1, n);
                komut.setString(2, "BRK%05d".formatted(n));
                komut.addBatch();                      // henüz bir şey gitmedi
            }
            int eklenen = komut.executeBatch().length;  // 5000 satır, tek gidiş
            baglanti.commit();

            System.out.println(eklenen + " satır eklendi");
        }
    }
}
