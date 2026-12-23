import java.sql.*;

public class Kaydet {
    public static void main(String[] args) throws SQLException {
        var adres = "jdbc:oracle:thin:@//localhost:1521/FREEPDB1";

        try (var baglanti = DriverManager.getConnection(adres, "ogren", "ogren");
             var komut = baglanti.createStatement()) {

            baglanti.setAutoCommit(false);   // yazmazsan her komut kendi kendine COMMIT olur
            try {
                komut.executeUpdate("UPDATE gonderi SET durum = 'TESLIM', teslim_tarihi = SYSDATE WHERE gonderi_id = 1048");
                System.out.println("1. adım tamam, durum: " + durum(komut));

                // 99 numaralı şube yok, bu satır hata verecek
                komut.executeUpdate("INSERT INTO hareket VALUES (9001, 1048, 99, 'TESLIM', SYSDATE)");
                baglanti.commit();
            } catch (SQLException hata) {
                baglanti.rollback();
                System.out.println("2. adım hata verdi, numarası " + hata.getErrorCode());
            }
            System.out.println("Sonunda durum: " + durum(komut));
        }
    }

    static String durum(Statement komut) throws SQLException {
        try (var satir = komut.executeQuery("SELECT durum FROM gonderi WHERE gonderi_id = 1048")) {
            satir.next();
            return satir.getString(1);
        }
    }
}
