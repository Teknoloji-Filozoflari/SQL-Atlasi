import java.sql.*;

public class Ara {
    public static void main(String[] args) throws SQLException {
        var adres = "jdbc:oracle:thin:@//localhost:1521/FREEPDB1";
        var kutuyaYazilan = "x' OR '1' = '1";

        try (var baglanti = DriverManager.getConnection(adres, "ogren", "ogren")) {

            // Yanlış: kullanıcının yazdığı, SQL'in parçası oluyor
            try (var komut = baglanti.createStatement();
                 var sonuc = komut.executeQuery("SELECT COUNT(*) FROM musteri WHERE ad = '" + kutuyaYazilan + "'")) {
                sonuc.next();
                System.out.println("Birleştirerek: " + sonuc.getInt(1) + " müşteri");
            }

            // Doğru: kullanıcının yazdığı yalnızca bir değer
            try (var komut = baglanti.prepareStatement("SELECT COUNT(*) FROM musteri WHERE ad = ?")) {
                komut.setString(1, kutuyaYazilan);
                try (var sonuc = komut.executeQuery()) {
                    sonuc.next();
                    System.out.println("Parametreyle: " + sonuc.getInt(1) + " müşteri");
                }
            }
        }
    }
}
