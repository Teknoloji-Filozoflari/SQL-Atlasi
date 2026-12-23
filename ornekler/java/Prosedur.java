import java.sql.*;

public class Prosedur {
    public static void main(String[] args) throws SQLException {
        var adres = "jdbc:oracle:thin:@//localhost:1521/FREEPDB1";

        try (var baglanti = DriverManager.getConnection(adres, "ogren", "ogren");
             var komut = baglanti.prepareCall("{call bekleyen_kargolar(?, ?, ?)}")) {
            komut.setInt(1, 4);
            komut.registerOutParameter(2, Types.VARCHAR);
            komut.registerOutParameter(3, Types.REF_CURSOR);
            komut.execute();

            System.out.println("Şube: " + komut.getString(2));
            try (var satir = komut.getObject(3, ResultSet.class)) {
                while (satir.next())
                    System.out.println(satir.getString("takip_no") + "  " + satir.getString("durum"));
            }
        }
    }
}
