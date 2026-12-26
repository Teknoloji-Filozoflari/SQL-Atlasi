---
no: 26
ad: Transaction ve kilit
kisim: 4
ozet: BEGIN TRANSACTION, COMMIT ve ROLLBACK, iki kişinin aynı satıra dokunması, geri alınabilen DROP TABLE.
---
Bir havale düşün: bir hesaptan para çıkar, ötekine girer. İki ayrı `UPDATE`. Birincisi çalışıp ikincisi patlarsa para kaybolur. **Transaction**, "bunların ya hepsi olsun ya hiçbiri" demektir.

SQL Server'da her komut kendi başına bir transaction'dır: çalışır ve o anda kalıcı olur. Birkaç komutu birbirine bağlamak için `BEGIN TRANSACTION` dersin. Şunlardan biriyle biter:

- `COMMIT`: hepsi kalıcı olur, herkes görür.
- `ROLLBACK`: hepsi geri alınır.

`TRANSACTION` kelimesini unutma. T-SQL'de tek başına `BEGIN`, transaction açmaz, `END` ile kapanan bir komut grubunu başlatır.

> [!bilgi] DBeaver'da nerede?
> Araç çubuğundaki **Auto** yazısı "her komut kendi başına" demek. Bu bölümde **Auto**'da kal ve `BEGIN TRANSACTION`'ı kendin yaz. Hiç unutmak istemiyorsan **Rollback**'in sağındaki simgeye basıp **Manual commit**'e geçersin: transaction'ı DBeaver açar, işin bitince **Commit** ya da **Rollback** düğmesine basarsın. İkinci oturumu denemek için aynı veritabanına ikinci bir bağlantı kaydı aç.

## İki kişi aynı anda bakarsa

Sen değiştirdin ama `COMMIT` etmedin. Başkası ne görür? Aşağıdaki sorgular iki ayrı oturumda çalıştı:

```sql ad="Sen"
BEGIN TRANSACTION;

UPDATE tarife
SET    fiyat = 999
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql ad="Sen"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql oturum=2 hata ad="Aynı anda iş arkadaşın"
SET LOCK_TIMEOUT 2000;

SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

İş arkadaşın yalnızca **bakmak** istedi ve bekledi. `SET LOCK_TIMEOUT 2000` "en çok iki saniye bekle" dediği için hata aldı. Onu yazmasaydı ekranı sen bitirene kadar donardı.

SQL Server'ın kurulduğu gibi davranışı budur: **okuyan, yazanı bekler.** Oracle ve PostgreSQL'de öyle değildir, orada iş arkadaşın beklemeden eski fiyatı görürdü.

Kilit yalnızca o satırdadır. Başka satırı okumak serbest:

```sql oturum=2 ad="Başka satır"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 6;
```

> [!is] "Uygulama dondu"
> DBeaver'da `BEGIN TRANSACTION` ile bir `UPDATE` çalıştırıp öğle yemeğine çıktın. O satıra bakmak isteyen **herkes** bekliyor. SQL Server'da açık unutulan transaction en pahalı alışkanlıktır: aç, değiştir, bak, hemen bitir.

### NOLOCK: beklemeden okumak

İş yerindeki sorgularda tablo adlarının yanında `WITH (NOLOCK)` göreceksin. "Kilide bakma, ne varsa oku" demek:

```sql oturum=2 ad="İş arkadaşın beklemiyor"
SELECT hizmet, desi_alt, fiyat
FROM   tarife WITH (NOLOCK)
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

Beklemedi ama 999 gördü. O fiyat **hiç var olmayacak**, birazdan geri alacağız:

```sql ad="Sen"
ROLLBACK;
```

> [!dikkat] NOLOCK hızlandırıcı değil
> Geri alınmış bir değeri okuyabilirsin. Dahası, okurken satırlar yer değiştirirse aynı satırı iki kere sayabilir ya da atlayabilirsin. Kabaca bir sayıya bakarken olur. Para toplayan raporda olmaz.

Doğru çözüm veritabanının bir ayarıdır. Yönetici `ALTER DATABASE ... SET READ_COMMITTED_SNAPSHOT ON` derse SQL Server de değişen satırın eski halini saklar ve okuyan beklemeden onu görür. Azure SQL'de bu ayar açık gelir, kendi kurduğun sunucuda kapalı. İş yerindekini şöyle öğrenirsin:

```sql
SELECT name, is_read_committed_snapshot_on
FROM   sys.databases
WHERE  name = DB_NAME();
```

## Aynı satıra iki kişi yazarsa

Yazan yazanı her ayarda bekler. Bir satırı okuyup birazdan değiştireceksen onu baştan ayırt: `WITH (UPDLOCK)` "bu satırı değiştireceğim, bana tut" demektir.

```sql ad="Sen"
BEGIN TRANSACTION;

SELECT fiyat
FROM   tarife WITH (UPDLOCK)
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql oturum=2 hata ad="İş arkadaşın aynı satırı istiyor"
SELECT fiyat
FROM   tarife WITH (UPDLOCK, NOWAIT)
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql ad="Sen"
ROLLBACK;
```

`NOWAIT` "kilitliyse hiç bekletme, hata ver" demek. `READPAST` ise kilitli satırları atlayıp kalanları verir, birden çok programın aynı iş listesini paylaşması bununla olur.

| Durum | Ne olur? |
|---|---|
| Ben değiştirdim, sen aynı satırı okuyorsun | Beklersin. `READ_COMMITTED_SNAPSHOT` açıksa eski hali görürsün |
| Ben değiştirdim, sen aynı satırı değiştiriyorsun | Ben bitirene kadar beklersin |
| Ben A'yı tutup B'yi, sen B'yi tutup A'yı bekliyorsun | **Deadlock.** SQL Server birkaç saniyede fark eder, birimizin transaction'ını 1205 numaralı hatayla geri alır |

## Hata çıkınca ne olur?

İşte SQL Server'ın en sinsi yeri. Transaction içinde bir komut hata verirse yalnızca **o komut** geri alınır, gerisi çalışmaya devam eder:

```sql
BEGIN TRANSACTION;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';
```

```sql hata
INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('STANDART', 0, 5, 100);
```

```sql
SELECT @@TRANCOUNT AS acik_transaction, MIN(fiyat) AS fiyat
FROM   tarife
WHERE  hizmet = 'STANDART';
```

Transaction hâlâ açık (`@@TRANCOUNT` 1), zam da duruyor. Şu an `COMMIT` desen **yarım iş** kalıcı olur. Havalede bunun adı kayıp para.

```sql
ROLLBACK;
```

"Bir hata çıkarsa hepsi geri alınsın" demek için iki yol var. Kısa olanı bir ayar, `XACT_ABORT`:

```sql hata
SET XACT_ABORT ON;

BEGIN TRANSACTION;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';

INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('STANDART', 0, 5, 100);
```

```sql
SELECT @@TRANCOUNT AS acik_transaction, MIN(fiyat) AS fiyat
FROM   tarife
WHERE  hizmet = 'STANDART';

SET XACT_ABORT OFF;
```

Bu kez transaction kapandı, zam gitti. Ayar yalnızca senin bağlantında geçerli.

Uzun olanı `TRY ... CATCH`. Hatayı yakalar, ne yapılacağını sen yazarsın. İş yerindeki prosedürlerde hep bu kalıbı görürsün:

```sql
BEGIN TRY
  BEGIN TRANSACTION;

  UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';

  INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
  VALUES ('STANDART', 0, 5, 100);

  COMMIT;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;

  SELECT ERROR_NUMBER() AS numara, ERROR_MESSAGE() AS mesaj;
END CATCH;
```

`INSERT` hata verince `COMMIT`'e hiç gelinmedi, `CATCH`'e atlandı. Hatayı yutmak istemiyorsan `CATCH`'in sonuna `THROW;` koyarsın, aynı hata dışarı da çıkar.

## Yarı yoldan dönmek: SAVE TRANSACTION

```sql
BEGIN TRANSACTION;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';

SAVE TRANSACTION zam_yapildi;

DELETE FROM tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TRANSACTION zam_yapildi;

SELECT hizmet, COUNT(*) AS satir, MIN(fiyat) AS en_ucuz
FROM   tarife
GROUP  BY hizmet
ORDER  BY hizmet;
```

Silme geri alındı, zam duruyor. Transaction hâlâ açık, sonunda yine `COMMIT` ya da `ROLLBACK` demen gerekir.

```sql
ROLLBACK;
```

> [!dikkat] İç içe BEGIN TRANSACTION
> İkinci bir `BEGIN TRANSACTION` yeni bir transaction açmaz, yalnızca sayacı (`@@TRANCOUNT`) 2 yapar. İçerideki `COMMIT` sayacı 1'e indirir, hiçbir şeyi kalıcı yapmaz. Adsız `ROLLBACK` ise en dıştakine kadar **hepsini** geri alır.

## Rapor boyunca aynı veriyi görmek: yalıtım düzeyi

İki sorgu arasında veri değişebilir:

```sql ad="Sen: raporun ilk sorgusu"
BEGIN TRANSACTION;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: raporun ikinci sorgusu"
SELECT SUM(fiyat) AS toplam FROM tarife;

COMMIT;
```

Aynı rapor, iki ayrı toplam. Bunu istemiyorsan "bütün transaction boyunca şu anki hali göster" dersin. Adı `SNAPSHOT` ve veritabanında bir kere izin verilmesi gerekir:

```sql
ALTER DATABASE atlas SET ALLOW_SNAPSHOT_ISOLATION ON;
```

```sql ad="Sen"
SET TRANSACTION ISOLATION LEVEL SNAPSHOT;

BEGIN TRANSACTION;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat - 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: toplam değişmedi"
SELECT SUM(fiyat) AS toplam FROM tarife;
```

İş arkadaşın da beklemedi. Ama sen artık eski bir hale bakıyorsun. O halin üstüne yazmaya kalkarsan SQL Server izin vermez, yoksa onun değişikliğini farkında olmadan ezerdin:

```sql hata ad="Sen"
UPDATE tarife SET fiyat = fiyat * 2 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

Bu hata transaction'ı da kapattı. Düzeyi eski haline getirelim:

```sql ad="Sen"
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
```

```sql
ALTER DATABASE atlas SET ALLOW_SNAPSHOT_ISOLATION OFF;
```

| Düzey | Ne sağlar? | Bedeli |
|---|---|---|
| `READ UNCOMMITTED` | Hiçbir şey. `NOLOCK` ile aynı | Olmayan veriyi okursun |
| `READ COMMITTED`, varsayılan | Yalnızca kalıcı veriyi okursun | İki sorgu arasında veri değişebilir |
| `REPEATABLE READ` | Okuduğun satırlar değişmez | Sen bitirene kadar onları kimse değiştiremez |
| `SERIALIZABLE` | Araya yeni satır da giremez | Daha çok kilit, daha çok bekleme |
| `SNAPSHOT` | Her şey başladığın andaki gibi görünür | Kimse beklemez, yazarken çakışırsan hata alırsın |

## Tablo kurmak ve silmek de geri alınır

Oracle'da `CREATE`, `ALTER`, `DROP`, `TRUNCATE` çalışmadan önce kendiliğinden `COMMIT` yapar. SQL Server'da yapmaz. Bunlar da transaction'ın parçasıdır:

```sql
SELECT * INTO tarife_kopya FROM tarife;
```

```sql
BEGIN TRANSACTION;

ALTER TABLE tarife_kopya ADD not_metni nvarchar(100);

TRUNCATE TABLE tarife_kopya;

DROP TABLE tarife_kopya;

ROLLBACK;

SELECT COUNT(*) AS satir FROM tarife_kopya;
```

Üç komut da olmamış gibi. Bu, tablo değiştiren betikleri çok rahatlatır: başına `SET XACT_ABORT ON` ve `BEGIN TRANSACTION`, sonuna `COMMIT` koyarsın. Ortada bir hata çıkarsa veritabanı yarım kalmaz.

> [!dikkat] Hepsi değil
> `CREATE DATABASE`, `ALTER DATABASE` ve `BACKUP` transaction içinde çalışmaz. Bir de unutma: `DROP TABLE` tabloyu sen bitirene kadar kilitler, onu okumak isteyenler bekler.

## Yanlışlıkla sildiysen

Oracle'daki `AS OF TIMESTAMP` (tablonun on dakika önceki hali) ve çöp kutusu SQL Server'da **yok**. `COMMIT` edilmiş bir silmeyi SQL ile geri getiremezsin, yol yedekten geçer. Bir tablonun geçmişini baştan saklamak istersen onu **temporal table** olarak kurarsın: SQL Server eski satırları yanındaki bir tabloda tutar ve `FOR SYSTEM_TIME AS OF` ile geriye bakarsın. Kurmadıysan sonradan işe yaramaz.

Bu yüzden elle veri silerken sıra hep aynıdır:

```sql
BEGIN TRANSACTION;

DELETE FROM tarife_kopya
WHERE  hizmet = 'STANDART';

SELECT hizmet, COUNT(*) AS kalan
FROM   tarife_kopya
GROUP  BY hizmet
ORDER  BY hizmet;

ROLLBACK;
```

Sil, bak, sonuç beklediğin gibiyse `COMMIT`, değilse `ROLLBACK`. Daha da emin olmak istersen silmeden önce satırları kenara al: `SELECT * INTO yedek FROM ... WHERE ...`.

```tahmin
`BEGIN TRANSACTION` dedin, üç satır `INSERT` ettin, sonra `CREATE TABLE deneme (...)` çalıştırdın, sonra `ROLLBACK` dedin. Ne kaldı?
- Üç satır duruyor, tablo da duruyor
- Satırlar geri alındı, tablo duruyor
* İkisi de geri alındı
> SQL Server'da `CREATE TABLE` da transaction'ın parçasıdır. Aynı şeyi Oracle'da yapsaydın hem satırlar hem tablo kalırdı, çünkü `CREATE` önce kendiliğinden `COMMIT` yapar.
```

```alistirma 26.1 Yalnızca silmeyi geri al
`deneme_tarife` üzerinde sırayla: bir transaction aç, bütün `HIZLI` fiyatları 20 artır, `on_silme` adında bir kayıt noktası koy, bütün `AYNI_GUN` satırlarını sil, o noktaya dön, `COMMIT` et. DBeaver'da hepsini seçip birlikte çalıştır (Alt+X).
tur: VERI
ipucu: Nokta zamdan **sonra**, silmeden **önce** konmalı. Oraya dönünce yalnızca sonrası geri alınır.
ipucu: `SAVE TRANSACTION on_silme;` ve dönmek için `ROLLBACK TRANSACTION on_silme;`
hazirlik:
DROP TABLE IF EXISTS deneme_tarife;
SELECT * INTO deneme_tarife FROM tarife;
baslangic:
BEGIN TRANSACTION;

UPDATE deneme_tarife SET ;

SAVE TRANSACTION ;
cozum:
BEGIN TRANSACTION;

UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

SAVE TRANSACTION on_silme;

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TRANSACTION on_silme;

COMMIT;
test:
esit('AYNI_GUN satırları duruyor mu', (SELECT COUNT(*) FROM deneme_tarife WHERE hizmet = 'AYNI_GUN'), 2);
esit('Fiyatı 20 artmış HIZLI satır', (SELECT COUNT(*) FROM deneme_tarife d JOIN tarife t ON t.hizmet = d.hizmet AND t.desi_alt = d.desi_alt WHERE d.fiyat = t.fiyat + 20), 4);
dogru('Değişiklik COMMIT edilmemiş', CAST(SESSION_CONTEXT(N'kontrol_acik') AS int) = 0);
yanlis: Noktaya dönmek yerine her şey geri alınmış, zam da gitmiş.
BEGIN TRANSACTION;

UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK;
```

```alistirma 26.2 Ya ikisi ya hiçbiri
`deneme_sube2` tablosunda iki iş var. Önce 21 numaralı `Lara` şubesini ekle ve kalıcı yap. Sonra **ayrı** bir transaction'da 22 numaralı `Side` ile 4 numaralı `Moda`'yı birlikte ekle. 4 numara zaten dolu, `Moda` hata verecek: o zaman `Side` da girmesin. Hatayı `TRY ... CATCH` ile yakala.
tur: VERI
ipucu: SQL Server'da bir `INSERT`'in hatası öncekini geri almaz. Bunu `CATCH` içinde senin yapman gerekir.
ipucu: `BEGIN TRY`, `BEGIN TRANSACTION`, iki `INSERT`, `COMMIT`, `END TRY`, `BEGIN CATCH`, `ROLLBACK`, `END CATCH`. `Lara` bunların hepsinden önce, tek başına.
hazirlik:
DROP TABLE IF EXISTS deneme_sube2;
CREATE TABLE deneme_sube2 (sube_id int PRIMARY KEY, ad nvarchar(40) NOT NULL);
INSERT INTO deneme_sube2 SELECT sube_id, ad FROM sube WHERE sube_id <= 10;
baslangic:
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');
cozum:
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN TRY
  BEGIN TRANSACTION;

  INSERT INTO deneme_sube2 VALUES (22, 'Side');

  INSERT INTO deneme_sube2 VALUES (4, 'Moda');

  COMMIT;
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
END CATCH;
aciklama: Aynı sonucu başa `SET XACT_ABORT ON;` yazarak da alırsın. O zaman hata ekrana da çıkar, `TRY ... CATCH` ise onu yakalayıp susturdu. İş yerinde `CATCH`'in sonuna `THROW;` koy ki hata gizlenmesin.
test:
esit('21 numaralı Lara eklenmiş mi', (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 21 AND ad = 'Lara'), 1);
esit('22 numaralı Side girmemeli', (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 22), 0);
esit('4 numaranın adı değişmemeli', (SELECT COUNT(*) FROM deneme_sube2 d JOIN sube s ON s.sube_id = d.sube_id AND s.ad = d.ad WHERE d.sube_id = 4), 1);
dogru('Değişiklik COMMIT edilmemiş', CAST(SESSION_CONTEXT(N'kontrol_acik') AS int) = 0);
yanlis: `Moda` hata verdi ama `Side` girdi. Transaction açmak yetmez, hata çıkınca onu geri alman da gerekir.
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN TRANSACTION;

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

COMMIT;
```
