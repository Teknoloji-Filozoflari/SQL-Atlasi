#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

string[] okunan = ["LK2600418", "LK2602268", "YANLIS-01", "LK2602305"];

using var baglanti = new OracleConnection("User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1");
baglanti.Open();
using var islem = baglanti.BeginTransaction();

using var komut = baglanti.CreateCommand();
komut.BindByName = true;
komut.CommandText = """
    INSERT INTO odev_61_okutma (takip_no, gonderi_id)
    SELECT :takip_no, (SELECT gonderi_id FROM gonderi WHERE takip_no = :takip_no) FROM dual
    """;
var takipNo = komut.Parameters.Add("takip_no", OracleDbType.Varchar2);

foreach (string no in okunan)
{
    takipNo.Value = no;
    komut.ExecuteNonQuery();
}
islem.Commit();
Console.WriteLine($"{okunan.Length} okutma kaydedildi");
