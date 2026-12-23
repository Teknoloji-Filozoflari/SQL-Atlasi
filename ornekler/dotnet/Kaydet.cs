#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";
using var baglanti = new OracleConnection(adres);
baglanti.Open();

using var islem = baglanti.BeginTransaction();
try
{
    Calistir("UPDATE gonderi SET durum = 'TESLIM', teslim_tarihi = SYSDATE WHERE gonderi_id = 1048");
    Console.WriteLine($"1. adım tamam, durum: {Durum()}");

    // 99 numaralı şube yok, bu satır hata verecek
    Calistir("INSERT INTO hareket VALUES (9001, 1048, 99, 'TESLIM', SYSDATE)");
    islem.Commit();
}
catch (OracleException hata)
{
    islem.Rollback();
    Console.WriteLine($"2. adım hata verdi, numarası {hata.Number}");
}
Console.WriteLine($"Sonunda durum: {Durum()}");

void Calistir(string sql)
{
    using var komut = new OracleCommand(sql, baglanti);
    komut.ExecuteNonQuery();
}

object Durum()
{
    using var komut = new OracleCommand("SELECT durum FROM gonderi WHERE gonderi_id = 1048", baglanti);
    return komut.ExecuteScalar();
}
