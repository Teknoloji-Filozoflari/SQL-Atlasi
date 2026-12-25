---
no: 26
ad: Transaction ve kilit
kisim: 4
ozet: BEGIN, COMMIT ve ROLLBACK, iki kişinin aynı satıra dokunması, geri alınabilen DROP TABLE.
---
Bir havale düşün: bir hesaptan para çıkar, ötekine girer. İki ayrı `UPDATE`. Birincisi çalışıp ikincisi patlarsa para kaybolur. **Transaction**, "bunların ya hepsi olsun ya hiçbiri" demektir.

PostgreSQL'de her komut kendi başına bir transaction'dır: çalışır ve o anda kalıcı olur. Birkaç komutu birbirine bağlamak için `BEGIN` dersin. Şunlardan biriyle biter:

- `COMMIT`: hepsi kalıcı olur, herkes görür.
- `ROLLBACK`: hepsi geri alınır.

Oracle'da `BEGIN` yazılmaz, ilk değişiklik transaction'ı kendiliğinden açar ve sen `COMMIT` diyene kadar bekler. PostgreSQL'e yeni geçen birinin en büyük sürprizi budur: `BEGIN` demeden yaptığın `DELETE`'in geri dönüşü yoktur.

> [!bilgi] DBeaver'da nerede?
> Araç çubuğundaki **Auto** yazısı "her komut kendi başına" demek. Bu bölümde **Auto**'da kal ve `BEGIN`'i kendin yaz. Hiç unutmak istemiyorsan **Rollback**'in sağındaki simgeye basıp **Manual commit**'e geçersin: DBeaver `BEGIN`'i ilk komutta senin yerine yollar, işin bitince **Commit** ya da **Rollback** düğmesine basarsın. İkinci oturumu denemek için aynı veritabanına ikinci bir bağlantı kaydı aç.

## İki kişi aynı anda bakarsa

Sen değiştirdin ama `COMMIT` etmedin. Başkası ne görür? Aşağıdaki sorgular iki ayrı oturumda çalıştı:

```sql ad="Sen"
BEGIN;

UPDATE tarife
SET    fiyat = 999
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql ad="Sen"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql oturum=2 ad="Aynı anda iş arkadaşın"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

İş arkadaşın **eski** fiyatı görür. Beklemez, yarım kalmış değişikliğini de görmez. PostgreSQL'in temel sözü budur: **okuyan yazanı, yazan okuyanı beklemez.** Bunu, `UPDATE`'te satırın üstüne yazmayıp **yeni bir kopyasını** ekleyerek yapar. Eski kopya, ona bakan kimse kalmayınca `VACUUM` denen temizlikte silinir.

> [!is] "Bende var, uygulamada yok"
> DBeaver'da `INSERT` yaptın, `SELECT` ile görüyorsun ama uygulama görmüyor. Neredeyse her zaman sebep aynıdır: `BEGIN` ile (ya da **Manual commit**'te) başlayıp `COMMIT` etmemişsindir.

## Aynı satıra iki kişi yazarsa

Okumak beklemez ama **aynı satırı değiştirmek** bekler. Sen `COMMIT` ya da `ROLLBACK` diyene kadar o satır kilitlidir:

```sql oturum=2 hata ad="İş arkadaşın aynı satırı istiyor"
SELECT fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0
FOR UPDATE NOWAIT;
```

`FOR UPDATE` "bu satırı değiştireceğim, bana kilitle" demek. `NOWAIT` "kilitliyse bekletme, hata ver". `NOWAIT` yazmasaydı iş arkadaşının ekranı sen bitirene kadar donardı. `SKIP LOCKED` ise kilitli satırları atlayıp kalanları verir, birden çok programın aynı işi paylaşması bununla olur. "En çok beş saniye bekle" demek için önce `SET lock_timeout = '5s'` yazarsın.

Kilit yalnızca o satırdadır. Aynı tablonun başka satırına dokunmak serbest:

```sql oturum=2 ad="Başka satır"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 6
FOR UPDATE NOWAIT;
```

```sql ad="Sen"
ROLLBACK;
```

| Durum | Ne olur? |
|---|---|
| Ben değiştirdim, sen okuyorsun | Eski hali görürsün, beklemezsin |
| Ben değiştirdim, sen aynı satırı değiştiriyorsun | Ben bitirene kadar beklersin |
| Ben A'yı tutup B'yi, sen B'yi tutup A'yı bekliyorsun | **Deadlock.** PostgreSQL bir saniye sonra fark eder, birimizin transaction'ını "deadlock detected" ile iptal eder |

## Hata çıkınca her şey durur

PostgreSQL'in Oracle'dan en çok ayrıldığı yer burası. `BEGIN` ile açtığın transaction'da **bir** komut hata verirse gerisi de çalışmaz:

```sql
BEGIN;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';
```

```sql hata
INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('STANDART', 0, 5, 100);
```

O satır zaten vardı, hata beklenen bir hata. Ama şimdi en masum sorgu bile geçmiyor:

```sql hata
SELECT COUNT(*) FROM tarife;
```

Tek çıkış `ROLLBACK`. `COMMIT` yazsan da PostgreSQL onu `ROLLBACK` sayar, baştaki zam da gider:

```sql
COMMIT;

SELECT fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

> [!is] "current transaction is aborted"
> Bu mesajı görünce yazdığın sorguda hata arama. Sorun **daha önceki** bir komutta. `ROLLBACK` de, yukarı çık, ilk hatayı bul.

Oracle yalnızca hatalı komutu geri alır, önceki değişiklikler bekler. PostgreSQL'de aynısını istersen riskli komuttan önce bir **savepoint** koyarsın.

## Yarı yoldan dönmek: SAVEPOINT

```sql
BEGIN;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';

SAVEPOINT zam_yapildi;

DELETE FROM tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TO zam_yapildi;

SELECT hizmet, COUNT(*) AS satir, MIN(fiyat) AS en_ucuz
FROM   tarife
GROUP  BY hizmet
ORDER  BY hizmet;
```

Silme geri alındı, zam duruyor. `ROLLBACK TO`, hata yüzünden durmuş bir transaction'ı da kaldığı yerden çalışır hale getirir. Transaction hâlâ açık, sonunda yine `COMMIT` ya da `ROLLBACK` demen gerekir.

```sql
ROLLBACK;
```

## Rapor boyunca aynı veriyi görmek: yalıtım düzeyi

Tek bir `SELECT` her zaman tutarlıdır: başladığı andaki hali okur, sürerken başkasının `COMMIT`'i onu etkilemez. Ama **iki** sorgu arasında veri değişebilir:

```sql ad="Sen: raporun ilk sorgusu"
BEGIN;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: raporun ikinci sorgusu"
SELECT SUM(fiyat) AS toplam FROM tarife;

COMMIT;
```

Aynı rapor, iki ayrı toplam. Bunu istemiyorsan raporun başında "bütün transaction boyunca şu anki hali göster" dersin:

```sql ad="Sen"
BEGIN ISOLATION LEVEL REPEATABLE READ;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat - 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: toplam değişmedi"
SELECT SUM(fiyat) AS toplam FROM tarife;
```

Artık eski bir hale bakıyorsun. O halin üstüne yazmaya kalkarsan PostgreSQL izin vermez, yoksa iş arkadaşının değişikliğini farkında olmadan ezerdin:

```sql hata ad="Sen"
UPDATE tarife SET fiyat = fiyat * 2 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen"
ROLLBACK;
```

| Düzey | Sorgu hangi hali görür? | Ne zaman? |
|---|---|---|
| `READ COMMITTED`, varsayılan | Her komut, **kendi başladığı** andaki hali | Gündelik iş |
| `REPEATABLE READ` | Bütün komutlar, transaction'ın **ilk sorgusundaki** hali | Birkaç sorgudan oluşan rapor. Sonuna `READ ONLY` ekleyebilirsin |
| `SERIALIZABLE` | Aynısı. Ayrıca sonuç, herkes sırayla çalışmış gibi olur | Okuyup karar verip yazan iş. `could not serialize access` gelirse `ROLLBACK` yapıp baştan denersin |

Oracle'ın `SERIALIZABLE` dediği, PostgreSQL'in `REPEATABLE READ`'ine denk gelir. PostgreSQL'in `SERIALIZABLE`'ı daha sıkıdır.

> [!bilgi] SQL Server'dan geliyorsan
> Orada okuyan yazanı bekleyebilir, o yüzden sorgulara `WITH (NOLOCK)` yazılır. PostgreSQL'de okuyan zaten beklemez. `NOLOCK` diye bir şey yok, `COMMIT` edilmemiş veriyi görmenin de yolu yok: `READ UNCOMMITTED` yazabilirsin ama `READ COMMITTED` gibi çalışır.

## Tablo kurmak ve silmek de geri alınır

Oracle'da `CREATE`, `ALTER`, `DROP`, `TRUNCATE` çalışmadan önce kendiliğinden `COMMIT` yapar. PostgreSQL'de yapmaz. Bunlar da transaction'ın parçasıdır:

```sql
CREATE TABLE tarife_kopya AS
SELECT * FROM tarife;
```

```sql
BEGIN;

ALTER TABLE tarife_kopya ADD COLUMN not_metni text;

TRUNCATE TABLE tarife_kopya;

DROP TABLE tarife_kopya;

ROLLBACK;

SELECT COUNT(*) AS satir FROM tarife_kopya;
```

Üç komut da olmamış gibi. Bu, tablo değiştiren betikleri çok rahatlatır: başına `BEGIN`, sonuna `COMMIT` koyarsın. Ortada bir hata çıkarsa veritabanı yarım kalmaz, eski haline döner.

> [!dikkat] Hepsi değil
> `CREATE DATABASE`, `VACUUM` ve `CREATE INDEX CONCURRENTLY` transaction içinde çalışmaz, "cannot run inside a transaction block" der. Bir de unutma: `DROP TABLE` tabloyu sen bitirene kadar kilitler, onu **okumak** isteyenler bile bekler.

## Yanlışlıkla sildiysen

Oracle'daki `AS OF TIMESTAMP` (tablonun on dakika önceki hali) ve çöp kutusu PostgreSQL'de **yok**. `COMMIT` edilmiş bir silmeyi SQL ile geri getiremezsin, tek yol yedektir. Bu yüzden elle veri silerken sıra hep aynıdır:

```sql
BEGIN;

DELETE FROM tarife_kopya
WHERE  hizmet = 'STANDART';

SELECT hizmet, COUNT(*) AS kalan
FROM   tarife_kopya
GROUP  BY hizmet
ORDER  BY hizmet;

ROLLBACK;
```

Sil, bak, sonuç beklediğin gibiyse `COMMIT`, değilse `ROLLBACK`. Daha da emin olmak istersen silmeden önce satırları kenara al: `CREATE TABLE yedek AS SELECT * FROM ... WHERE ...`.

```tahmin
`BEGIN` dedin, üç satır `INSERT` ettin, sonra `CREATE TABLE deneme (...)` çalıştırdın, sonra `ROLLBACK` dedin. Ne kaldı?
- Üç satır duruyor, tablo da duruyor
- Satırlar geri alındı, tablo duruyor
* İkisi de geri alındı
> PostgreSQL'de `CREATE TABLE` da transaction'ın parçasıdır. Aynı şeyi Oracle'da yapsaydın hem satırlar hem tablo kalırdı, çünkü `CREATE` önce kendiliğinden `COMMIT` yapar.
```

```alistirma 26.1 Yalnızca silmeyi geri al
`deneme_tarife` üzerinde sırayla: bir transaction aç, bütün `HIZLI` fiyatları 20 artır, `on_silme` adında bir savepoint koy, bütün `AYNI_GUN` satırlarını sil, savepoint'e dön, `COMMIT` et. DBeaver'da hepsini seçip birlikte çalıştır (Alt+X). "SAVEPOINT can only be used in transaction blocks" çıkarsa `BEGIN`'i unutmuşsundur.
tur: VERI
ipucu: Savepoint zamdan **sonra**, silmeden **önce** konmalı. Oraya dönünce yalnızca sonrası geri alınır.
ipucu: `SAVEPOINT on_silme;` ve dönmek için `ROLLBACK TO on_silme;`
hazirlik:
DROP TABLE IF EXISTS deneme_tarife;
CREATE TABLE deneme_tarife AS SELECT * FROM tarife;
baslangic:
BEGIN;

UPDATE deneme_tarife SET ;

SAVEPOINT ;
cozum:
BEGIN;

UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

SAVEPOINT on_silme;

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TO on_silme;

COMMIT;
test:
esit('AYNI_GUN satırları duruyor mu', say('SELECT COUNT(*) FROM deneme_tarife WHERE hizmet = ''AYNI_GUN'''), 2);
esit('Fiyatı 20 artmış HIZLI satır', say('SELECT COUNT(*) FROM deneme_tarife d JOIN tarife t ON t.hizmet = d.hizmet AND t.desi_alt = d.desi_alt WHERE d.fiyat = t.fiyat + 20'), 4);
dogru('Değişiklik COMMIT edilmemiş', pg_current_xact_id_if_assigned() IS NULL);
yanlis: Savepoint yerine her şey geri alınmış, zam da gitmiş.
UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK;
```

```alistirma 26.2 Hata çıksa da bitir
`deneme_sube2` tablosuna tek transaction içinde iki şube eklenecek: 21 numaralı `Lara` ve 4 numaralı `Moda`. 4 numara zaten dolu, ikinci ekleme hata verecek. Yine de `Lara` kalıcı olsun. İki `INSERT`'i de çalıştır, hatalı olanı **savepoint** ile geri al, sonunda `COMMIT` et. `ON CONFLICT` kullanma. Hata verince DBeaver durur: kalan komutları seçip ayrıca çalıştır.
tur: VERI
ipucu: Hata, transaction'ı kullanılamaz hale getirir. Onu yalnızca hatadan **önce** konmuş bir savepoint'e dönmek kurtarır.
ipucu: `BEGIN;`, `Lara`'yı ekle, `SAVEPOINT s;`, `Moda`'yı ekle (hata), `ROLLBACK TO s;`, `COMMIT;`
hazirlik:
DROP TABLE IF EXISTS deneme_sube2;
CREATE TABLE deneme_sube2 (sube_id integer PRIMARY KEY, ad varchar(40) NOT NULL);
INSERT INTO deneme_sube2 SELECT sube_id, ad FROM sube WHERE sube_id <= 10;
baslangic:
BEGIN;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');
cozum:
BEGIN;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

SAVEPOINT s;

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

ROLLBACK TO s;

COMMIT;
test:
esit('21 numaralı Lara eklenmiş mi', say($q$SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 21 AND ad = 'Lara'$q$), 1);
esit('Satır sayısı', say('SELECT COUNT(*) FROM deneme_sube2'), 11);
esit('4 numaranın adı değişmemeli', say($q$SELECT COUNT(*) FROM deneme_sube2 d JOIN sube s ON s.sube_id = d.sube_id AND s.ad = d.ad WHERE d.sube_id = 4$q$), 1);
dogru('Değişiklik COMMIT edilmemiş', pg_current_xact_id_if_assigned() IS NULL);
yanlis: Savepoint yok. Hata bütün transaction'ı durdurdu, `COMMIT` da `ROLLBACK` sayıldı.
BEGIN;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

COMMIT;
```
