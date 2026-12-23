import java.sql.*;
import java.util.List;

public class Odev61_3 {
    public static void main(String[] args) throws SQLException {
        var okunan = List.of("LK2600418", "LK2602268", "YANLIS-01", "LK2602305");

        try (var baglanti = DriverManager.getConnection("jdbc:oracle:thin:@//localhost:1521/FREEPDB1", "ogren", "ogren");
             var komut = baglanti.prepareStatement("""
                 INSERT INTO odev_61_okutma (takip_no, gonderi_id)
                 SELECT ?, (SELECT gonderi_id FROM gonderi WHERE takip_no = ?) FROM dual
                 """)) {
            baglanti.setAutoCommit(false);
            for (var no : okunan) {
                komut.setString(1, no);
                komut.setString(2, no);
                komut.executeUpdate();
            }
            baglanti.commit();
            System.out.println(okunan.size() + " okutma kaydedildi");
        }
    }
}
