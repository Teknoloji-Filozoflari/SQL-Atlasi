#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";

Console.WriteLine($"Havuzla:  {OturumSay(adres)} oturum");
Console.WriteLine($"Havuzsuz: {OturumSay(adres + "; Pooling=false")} oturum");

// 20 istek art arda gelsin, her biri bağlantı açıp kapatsın
int OturumSay(string adres)
{
    var oturumlar = new HashSet<string>();
    for (int istek = 0; istek < 20; istek++)
    {
        using var baglanti = new OracleConnection(adres);
        baglanti.Open();
        using var komut = new OracleCommand("SELECT DBMS_SESSION.UNIQUE_SESSION_ID FROM dual", baglanti);
        oturumlar.Add((string)komut.ExecuteScalar());
    }
    return oturumlar.Count;
}
