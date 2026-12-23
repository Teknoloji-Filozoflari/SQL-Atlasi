#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";
using var baglanti = new OracleConnection(adres);
baglanti.Open();

decimal once = Gidis();   // aşağıda 1 çıkarıyoruz: ölçümün kendisi de bir gidiş
var adlar = new List<string>();
foreach (var kurye in Oku("SELECT DISTINCT kurye_id FROM gonderi WHERE kurye_id IS NOT NULL"))
    adlar.AddRange(Oku("SELECT ad FROM calisan WHERE calisan_id = :id", kurye));
Console.WriteLine($"Döngüyle:  {adlar.Count} kurye, {Gidis() - once - 1} gidiş dönüş");

once = Gidis();
adlar = Oku("SELECT ad FROM calisan WHERE calisan_id IN (SELECT kurye_id FROM gonderi)");
Console.WriteLine($"Tek sorgu: {adlar.Count} kurye, {Gidis() - once - 1} gidiş dönüş");

List<string> Oku(string sql, string? id = null)
{
    using var komut = new OracleCommand(sql, baglanti);
    if (id != null) komut.Parameters.Add("id", int.Parse(id));
    using var satir = komut.ExecuteReader();
    var liste = new List<string>();
    while (satir.Read()) liste.Add(satir.GetValue(0).ToString()!);
    return liste;
}

decimal Gidis() => decimal.Parse(Oku("""
    SELECT m.value FROM v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
    WHERE  n.name = 'SQL*Net roundtrips to/from client'
    """)[0]);
