#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";

using var baglanti = new OracleConnection(adres);
baglanti.Open();

using var komut = baglanti.CreateCommand();
komut.BindByName = true;
komut.CommandText = """
    SELECT ad, kayit_tarihi, telefon
    FROM   musteri
    WHERE  sehir = :sehir
    ORDER BY ad
    """;
komut.Parameters.Add("sehir", "İzmir");

using var satir = komut.ExecuteReader();
while (satir.Read())
{
    string ad = satir.GetString(0);
    DateTime kayit = satir.GetDateTime(1);
    string telefon = satir.IsDBNull(2) ? "telefon yok" : satir.GetString(2);
    Console.WriteLine($"{ad}, {kayit:yyyy-MM-dd}, {telefon}");
}
