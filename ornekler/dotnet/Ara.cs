#:package Oracle.ManagedDataAccess.Core@23.26.401
using Oracle.ManagedDataAccess.Client;

var adres = "User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1";
using var baglanti = new OracleConnection(adres);
baglanti.Open();

string kutuyaYazilan = "x' OR '1' = '1";

// Yanlış: kullanıcının yazdığı, SQL'in parçası oluyor
using var kotu = baglanti.CreateCommand();
kotu.CommandText = "SELECT COUNT(*) FROM musteri WHERE ad = '" + kutuyaYazilan + "'";
Console.WriteLine($"Birleştirerek: {kotu.ExecuteScalar()} müşteri");

// Doğru: kullanıcının yazdığı yalnızca bir değer
using var iyi = baglanti.CreateCommand();
iyi.BindByName = true;
iyi.CommandText = "SELECT COUNT(*) FROM musteri WHERE ad = :ad";
iyi.Parameters.Add("ad", kutuyaYazilan);
Console.WriteLine($"Parametreyle: {iyi.ExecuteScalar()} müşteri");
