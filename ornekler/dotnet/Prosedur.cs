#:package Oracle.ManagedDataAccess.Core@23.26.401
using System.Data;
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";
using var baglanti = new OracleConnection(adres);
baglanti.Open();

using var komut = new OracleCommand("bekleyen_kargolar", baglanti);
komut.CommandType = CommandType.StoredProcedure;
komut.BindByName = true;
komut.Parameters.Add("p_sube_id", OracleDbType.Int32).Value = 4;
komut.Parameters.Add("p_sube", OracleDbType.Varchar2, 40).Direction = ParameterDirection.Output;
komut.Parameters.Add("p_liste", OracleDbType.RefCursor).Direction = ParameterDirection.Output;

using var satir = komut.ExecuteReader();   // açık gelen cursor'ı okur
Console.WriteLine($"Şube: {komut.Parameters["p_sube"].Value}");
while (satir.Read())
    Console.WriteLine($"{satir["takip_no"]}  {satir["durum"]}");
