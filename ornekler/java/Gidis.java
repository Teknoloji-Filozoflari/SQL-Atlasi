import java.sql.*;
import java.util.*;

public class Gidis {
    static Connection baglanti;

    public static void main(String[] args) throws SQLException {
        baglanti = DriverManager.getConnection("jdbc:oracle:thin:@//localhost:1521/FREEPDB1", "ogren", "ogren");

        var once = gidis();   // aşağıda 1 çıkarıyoruz: ölçümün kendisi de bir gidiş
        var adlar = new ArrayList<String>();
        for (var kurye : oku("SELECT DISTINCT kurye_id FROM gonderi WHERE kurye_id IS NOT NULL"))
            adlar.addAll(oku("SELECT ad FROM calisan WHERE calisan_id = ?", kurye));
        System.out.printf("Döngüyle:  %d kurye, %d gidiş dönüş%n", adlar.size(), gidis() - once - 1);

        once = gidis();
        var hepsi = oku("SELECT ad FROM calisan WHERE calisan_id IN (SELECT kurye_id FROM gonderi)");
        System.out.printf("Tek sorgu: %d kurye, %d gidiş dönüş%n", hepsi.size(), gidis() - once - 1);

        baglanti.close();
    }

    static List<String> oku(String sql, String... deger) throws SQLException {
        try (var komut = baglanti.prepareStatement(sql)) {
            if (deger.length > 0) komut.setInt(1, Integer.parseInt(deger[0]));
            var liste = new ArrayList<String>();
            try (var satir = komut.executeQuery()) {
                while (satir.next()) liste.add(satir.getString(1));
            }
            return liste;
        }
    }

    static long gidis() throws SQLException {
        return Long.parseLong(oku("""
            SELECT m.value FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
            WHERE  n.name = 'SQL*Net roundtrips to/from client'
            """).get(0));
    }
}
