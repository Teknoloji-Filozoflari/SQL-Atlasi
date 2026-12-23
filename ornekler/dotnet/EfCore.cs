#:package Oracle.EntityFrameworkCore@10.23.26400
#:package System.Security.Cryptography.Pkcs@10.0.16
#:property PublishAot=false
using System.ComponentModel.DataAnnotations;
using System.ComponentModel.DataAnnotations.Schema;
using Microsoft.EntityFrameworkCore;

using var vt = new Leylek();

var sorgu = vt.Kargolar
    .Where(k => k.CikisSubeId == 4 && k.Durum != "TESLIM" && k.Durum != "IADE")
    .OrderBy(k => k.TakipNo)
    .Select(k => new { k.TakipNo, Gonderen = k.Gonderen.Ad });

Console.WriteLine(sorgu.ToQueryString());   // EF Core'un yazdığı SQL
Console.WriteLine();
foreach (var k in sorgu)
    Console.WriteLine($"{k.TakipNo}  {k.Gonderen}");

class Leylek : DbContext
{
    public DbSet<Kargo> Kargolar => Set<Kargo>();

    protected override void OnConfiguring(DbContextOptionsBuilder ayar) =>
        ayar.UseOracle("User Id=ogren; Password=ogren; Data Source=localhost:1521/FREEPDB1");
}

[Table("GONDERI")]
class Kargo
{
    [Key, Column("GONDERI_ID")] public int Id { get; set; }
    [Column("TAKIP_NO")] public string TakipNo { get; set; } = "";
    [Column("DURUM")] public string Durum { get; set; } = "";
    [Column("CIKIS_SUBE_ID")] public int CikisSubeId { get; set; }
    [Column("GONDEREN_ID")] public int GonderenId { get; set; }
    public Musteri Gonderen { get; set; } = null!;
}

[Table("MUSTERI")]
class Musteri
{
    [Key, Column("MUSTERI_ID")] public int Id { get; set; }
    [Column("AD")] public string Ad { get; set; } = "";
}
