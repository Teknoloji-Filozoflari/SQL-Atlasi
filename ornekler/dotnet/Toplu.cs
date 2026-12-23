#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";
using var baglanti = new OracleConnection(adres);
baglanti.Open();
new OracleCommand("TRUNCATE TABLE okutma", baglanti).ExecuteNonQuery();   // ikinci kez çalıştırabilmek için

int[] noLar = Enumerable.Range(1, 5000).ToArray();
string[] barkodlar = noLar.Select(n => $"BRK{n:00000}").ToArray();

using var islem = baglanti.BeginTransaction();
using var komut = baglanti.CreateCommand();
komut.BindByName = true;
komut.CommandText = "INSERT INTO okutma (okutma_id, barkod) VALUES (:id, :barkod)";
komut.ArrayBindCount = noLar.Length;                       // 5000 satır, tek gidiş
komut.Parameters.Add("id", OracleDbType.Int32).Value = noLar;
komut.Parameters.Add("barkod", OracleDbType.Varchar2).Value = barkodlar;
int eklenen = komut.ExecuteNonQuery();
islem.Commit();

Console.WriteLine($"{eklenen} satır eklendi");
