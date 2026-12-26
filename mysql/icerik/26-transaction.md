---
no: 26
ad: Transaction ve kilit
kisim: 4
ozet: BEGIN, COMMIT ve ROLLBACK, iki kişinin aynı satıra dokunması, kendiliğinden gelen COMMIT.
---
Bir havale düşün: bir hesaptan para çıkar, ötekine girer. İki ayrı `UPDATE`. Birincisi çalışıp ikincisi patlarsa para kaybolur. **Transaction**, "bunların ya hepsi olsun ya hiçbiri" demektir.

MySQL'de her komut kendi başına bir transaction'dır: çalışır ve o anda kalıcı olur. Birkaç komutu birbirine bağlamak için `BEGIN` dersin. Şunlardan biriyle biter:

- `COMMIT`: hepsi kalıcı olur, herkes görür.
- `ROLLBACK`: hepsi geri alınır.

Oracle'da `BEGIN` yazılmaz, ilk değişiklik transaction'ı kendiliğinden açar ve sen `COMMIT` diyene kadar bekler. MySQL'e yeni geçen birinin en büyük sürprizi budur: `BEGIN` demeden yaptığın `DELETE`'in geri dönüşü yoktur.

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

İş arkadaşın **eski** fiyatı görür. Beklemez, yarım kalmış değişikliğini de görmez. Temel söz budur: **okuyan yazanı, yazan okuyanı beklemez.** MySQL bunu, `UPDATE`'ten önce satırın eski halini **undo log** denen bir kenara yazarak yapar. Okuyan, eski hali oradan görür.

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

`FOR UPDATE` "bu satırı değiştireceğim, bana kilitle" demek. `NOWAIT` "kilitliyse bekletme, hata ver". `NOWAIT` yazmasaydı iş arkadaşının ekranı sen bitirene kadar donardı. `SKIP LOCKED` ise kilitli satırları atlayıp kalanları verir, birden çok programın aynı işi paylaşması bununla olur. Süre vermezsen MySQL 50 saniye bekler, sonra "Lock wait timeout exceeded" hatası verir. "En çok beş saniye bekle" demek için önce `SET innodb_lock_wait_timeout = 5;` yazarsın.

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

> [!dikkat] Index yoksa bütün tablo kilitlenir
> MySQL yalnızca sonuca giren satırları değil, **ararken geçtiği** satırları da kilitler. `WHERE` anahtar ya da index'li bir sütuna bakıyorsa kilit o satırlarda kalır, yukarıdaki gibi. Index'siz bir sütuna bakıyorsa bütün tabloyu okur ve bütün satırları kilitler. Büyük tabloda `UPDATE` yazarken `WHERE` sütununda index olsun ([[30]]. bölüm).

| Durum | Ne olur? |
|---|---|
| Ben değiştirdim, sen okuyorsun | Eski hali görürsün, beklemezsin |
| Ben değiştirdim, sen aynı satırı değiştiriyorsun | Ben bitirene kadar beklersin |
| Ben A'yı tutup B'yi, sen B'yi tutup A'yı bekliyorsun | **Deadlock.** MySQL hemen fark eder, birimizin **bütün** transaction'ını "Deadlock found when trying to get lock" ile geri alır. O kişi baştan dener |

## Hata çıkınca ne olur?

`BEGIN` ile açtığın transaction'da bir komut hata verirse MySQL yalnızca **o komutu** geri alır. Transaction açık kalır, öncekiler bekler:

```sql
BEGIN;

UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';
```

```sql hata
INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('STANDART', 0, 5, 100);
```

O satır zaten vardı, hata beklenen bir hata. Zam ise yerinde duruyor:

```sql
SELECT fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

Şimdi `COMMIT` dersen zam kalıcı olur, ekleme olmaz. Yani işin **yarısı** girer. "Ya hepsi ya hiçbiri" istiyorsan hatayı görünce `ROLLBACK` demek sana düşer:

```sql
ROLLBACK;
```

> [!is] Betik yarıda hata verirse
> Komut satırındaki `mysql` programı ilk hatada durur, `COMMIT`'e hiç gelmez, bağlantı kapanınca yapılanlar geri alınır. `--force` ile çalıştırırsan hatayı atlayıp devam eder ve sondaki `COMMIT` yarım işi kalıcı yapar. DBeaver da hatada durup sorar, **Skip** dersen aynı şey olur. Prosedürde bunu `DECLARE EXIT HANDLER` ile yakalarsın.

Bu davranış Oracle ve SQL Server'dakine benzer. PostgreSQL'de ise tek hata bütün transaction'ı kullanılamaz hale getirir.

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

Silme geri alındı, zam duruyor. Transaction hâlâ açık, sonunda yine `COMMIT` ya da `ROLLBACK` demen gerekir.

```sql
ROLLBACK;
```

## Rapor boyunca aynı veriyi görmek: yalıtım düzeyi

Tek bir `SELECT` her zaman tutarlıdır: başladığı andaki hali okur, sürerken başkasının `COMMIT`'i onu etkilemez. Peki **iki** sorgu arasında? MySQL'de varsayılan düzey `REPEATABLE READ`'dir: transaction'ın **ilk sorgusunda** gördüğün hal, sonuna kadar gözünün önünde kalır.

```sql ad="Sen: raporun ilk sorgusu"
BEGIN;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: raporun ikinci sorgusu"
SELECT SUM(fiyat) AS toplam FROM tarife;
```

Toplam aynı, rapor kendi içinde tutarlı. Ama artık **eski** bir hale bakıyorsun. Bu halin üstüne yazmaya kalkarsan bir sürpriz var:

```sql ad="Sen"
SELECT fiyat FROM tarife WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;

UPDATE tarife SET fiyat = fiyat + 1 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;

SELECT fiyat FROM tarife WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

220 görüyordun, 1 ekledin, 231 oldu. `SELECT` eski hale, `UPDATE` ise satırın **en güncel** haline bakar. Oracle'ın `SERIALIZABLE`'ı ve PostgreSQL'in `REPEATABLE READ`'i burada hata verip seni uyarırdı, MySQL uyarmaz. Okuyup karar vereceğin satırı `SELECT ... FOR UPDATE` ile oku: hem en güncel hali görürsün hem de kimse araya giremez.

```sql ad="Sen"
ROLLBACK;
```

```sql oturum=2 ad="İş arkadaşın eski fiyata döner"
UPDATE tarife SET fiyat = fiyat - 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

Her sorgu o andaki hali görsün istersen, transaction'ı açmadan önce düzeyi söylersin. Bu yalnızca sıradaki transaction için geçerlidir:

```sql ad="Sen"
SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

BEGIN;

SELECT SUM(fiyat) AS toplam FROM tarife;
```

```sql oturum=2 ad="O arada iş arkadaşın"
UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

```sql ad="Sen: bu sefer toplam değişti"
SELECT SUM(fiyat) AS toplam FROM tarife;

COMMIT;
```

```sql oturum=2 ad="İş arkadaşın eski fiyata döner"
UPDATE tarife SET fiyat = fiyat - 10 WHERE hizmet = 'AYNI_GUN' AND desi_alt = 0;
```

| Düzey | Sorgu hangi hali görür? | Ne zaman? |
|---|---|---|
| `READ UNCOMMITTED` | `COMMIT` edilmemiş değişiklikleri de | Neredeyse hiç |
| `READ COMMITTED` | Her komut, **kendi başladığı** andaki hali | Çok kişinin aynı anda yazdığı uygulama, daha az kilit tutar |
| `REPEATABLE READ`, varsayılan | Bütün `SELECT`'ler, transaction'ın **ilk sorgusundaki** hali | Gündelik iş, birkaç sorgudan oluşan rapor |
| `SERIALIZABLE` | Aynısı. Ayrıca düz `SELECT` de okuduğu satırları kilitler | Okuyup karar verip yazan iş. Yazanlar okuyanı bekler, deadlock artar |

Oracle, PostgreSQL ve SQL Server'da varsayılan `READ COMMITTED`'dır. Rapor alırken `START TRANSACTION READ ONLY;` yazarsan yanlışlıkla veri değiştirmen de engellenir.

> [!bilgi] SQL Server'dan geliyorsan
> Orada okuyan yazanı bekleyebilir, o yüzden sorgulara `WITH (NOLOCK)` yazılır. MySQL'de okuyan zaten beklemez, `NOLOCK` diye bir şeye gerek yok.

## Tablo kurmak ve silmek geri alınmaz

`CREATE`, `ALTER`, `DROP`, `TRUNCATE` ve `RENAME` çalışmadan önce kendiliğinden `COMMIT` yapar. Oracle'da da böyledir. Hem kendileri geri alınmaz hem de **önceki** değişikliklerini kalıcı yaparlar:

```sql
CREATE TABLE tarife_kopya AS
SELECT * FROM tarife;
```

```sql
BEGIN;

DELETE FROM tarife_kopya
WHERE  hizmet = 'HIZLI';

ALTER TABLE tarife_kopya ADD COLUMN not_metni text;

ROLLBACK;

SELECT hizmet, COUNT(*) AS satir
FROM   tarife_kopya
GROUP  BY hizmet
ORDER  BY hizmet;
```

`HIZLI` satırları geri gelmedi. `ROLLBACK` hata vermedi, geri alacak bir şey bulamadı. Tablo değiştiren bir betik yarıda kalırsa veritabanı da yarıda kalır, bu yüzden veri değişikliği ile tablo değişikliğini aynı transaction'a koyma.

> [!dikkat] BEGIN de COMMIT eder
> Açık bir transaction varken yeniden `BEGIN` dersen MySQL öncekini `COMMIT` edip yenisini açar. İç içe transaction yoktur, onun yerine `SAVEPOINT` kullanılır.

> [!dikkat] ALTER bekliyorsa
> Bir tabloyu yalnızca **okumuş** ama transaction'ını kapatmamış biri bile `ALTER TABLE` ve `DROP TABLE`'ı bekletir ("Waiting for table metadata lock"). Bekleyen `ALTER`'ın arkasına da herkes dizilir. DBeaver'da **Manual commit**'te unutulmuş bir pencere bunun en sık sebebidir.

## Yanlışlıkla sildiysen

Oracle'daki `AS OF TIMESTAMP` (tablonun on dakika önceki hali) ve çöp kutusu MySQL'de **yok**. `COMMIT` edilmiş bir silmeyi SQL ile geri getiremezsin, tek yol yedektir. Bu yüzden elle veri silerken sıra hep aynıdır:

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
* Üç satır duruyor, tablo da duruyor
- Satırlar geri alındı, tablo duruyor
- İkisi de geri alındı
> `CREATE TABLE` çalışmadan önce kendiliğinden `COMMIT` yapar, üç satır o anda kalıcı olur. `ROLLBACK`'e geri alacak bir şey kalmaz. Oracle'da da böyledir, PostgreSQL ve SQL Server'da ikisi de geri alınırdı.
```

```alistirma 26.1 Yalnızca silmeyi geri al
`deneme_tarife` üzerinde sırayla: bir transaction aç, bütün `HIZLI` fiyatları 20 artır, `on_silme` adında bir savepoint koy, bütün `AYNI_GUN` satırlarını sil, savepoint'e dön, `COMMIT` et. DBeaver'da hepsini seçip birlikte çalıştır (Alt+X). "SAVEPOINT on_silme does not exist" çıkarsa `BEGIN`'i unutmuşsundur.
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
esit('AYNI_GUN satırları duruyor mu', (SELECT COUNT(*) FROM deneme_tarife WHERE hizmet = 'AYNI_GUN'), 2);
esit('Fiyatı 20 artmış HIZLI satır', (SELECT COUNT(*) FROM deneme_tarife d JOIN tarife t ON t.hizmet = d.hizmet AND t.desi_alt = d.desi_alt WHERE d.fiyat = t.fiyat + 20), 4);
dogru('Değişiklik COMMIT edilmemiş', @kontrol_acik = 0 OR @@autocommit = 0);
yanlis: Savepoint yerine her şey geri alınmış, zam da gitmiş.
UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK;
```

```alistirma 26.2 Ya ikisi ya hiçbiri
`deneme_sube2` tablosunda iki iş var. Önce 21 numaralı `Lara` şubesini ekle ve kalıcı yap. Sonra **ayrı** bir transaction'da 22 numaralı `Side` ile 4 numaralı `Moda`'yı iki ayrı `INSERT` ile ekle. 4 numara zaten dolu, `Moda` hata verecek: o zaman `Side` da girmesin. Hata verince DBeaver durur: kalan komutu seçip ayrıca çalıştır.
tur: VERI
ipucu: MySQL'de bir `INSERT`'in hatası öncekini geri almaz. Hatayı gördükten sonra ne demen gerekir?
ipucu: `Lara`'yı tek başına ekle, sonra `BEGIN;`, `Side`, `Moda` (hata), `ROLLBACK;`
hazirlik:
DROP TABLE IF EXISTS deneme_sube2;
CREATE TABLE deneme_sube2 (sube_id int PRIMARY KEY, ad varchar(40) NOT NULL);
INSERT INTO deneme_sube2 SELECT sube_id, ad FROM sube WHERE sube_id <= 10;
baslangic:
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN;

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');
cozum:
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN;

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

ROLLBACK;
aciklama: Hata çıkmasaydı sondaki komut `COMMIT` olurdu. Bu kararı her seferinde elle vermek zordur, programda ya da prosedürde hatayı yakalayan kısım `ROLLBACK`'i kendisi yapar.
test:
esit('21 numaralı Lara eklenmiş mi', (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 21 AND ad = 'Lara'), 1);
esit('22 numaralı Side girmemeli', (SELECT COUNT(*) FROM deneme_sube2 WHERE sube_id = 22), 0);
esit('4 numaranın adı değişmemeli', (SELECT COUNT(*) FROM deneme_sube2 d JOIN sube s ON s.sube_id = d.sube_id AND s.ad = d.ad WHERE d.sube_id = 4), 1);
dogru('Değişiklik COMMIT edilmemiş', @kontrol_acik = 0 OR @@autocommit = 0);
yanlis: `Moda` hata verdi ama `Side` girdi. Transaction açmak yetmez, hata çıkınca onu geri alman da gerekir.
INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN;

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

COMMIT;
yanlis: `Lara` da aynı transaction'daydı, onunla birlikte geri alındı.
BEGIN;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

ROLLBACK;
```
