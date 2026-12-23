import java.sql.*;

public class Oku {
    public static void main(String[] args) throws SQLException {
        var adres = "jdbc:oracle:thin:@//localhost:1521/FREEPDB1";

        try (var baglanti = DriverManager.getConnection(adres, "ogren", "ogren");
             var komut = baglanti.prepareStatement("""
                 SELECT ad, kayit_tarihi, telefon
                 FROM   musteri
                 WHERE  sehir = ?
                 ORDER BY ad
                 """)) {
            komut.setString(1, "İzmir");

            try (var satir = komut.executeQuery()) {
                while (satir.next()) {
                    var telefon = satir.getString("telefon");
                    System.out.println(satir.getString("ad") + ", " + satir.getDate("kayit_tarihi")
                            + ", " + (telefon == null ? "telefon yok" : telefon));
                }
            }
        }
    }
}
