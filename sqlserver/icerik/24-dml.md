---
no: 24
ad: INSERT, UPDATE, DELETE
kisim: 4
ozet: Satır eklemek, değiştirmek, silmek. Ve WHERE'i unutmanın bedeli.
---
Buraya kadar yalnızca okudun, hiçbir şeyi bozma ihtimalin yoktu. Artık veriyi **değiştireceğiz**. Üç komut var: `INSERT` ekler, `UPDATE` değiştirir, `DELETE` siler.

> [!dikkat] Denemeden önce BEGIN TRANSACTION yaz
> SQL Server'da her komut çalıştığı anda **kalıcı** olur, DBeaver da böyle açılır (araç çubuğunda **Auto** yazar). Geri alabilmek için denemeye `BEGIN TRANSACTION;` ile başla. O andan sonra yaptıkların sen `COMMIT` diyene kadar kesinleşmez, `ROLLBACK` dersen hiç olmamış gibi olur. Aşağıdaki örnekler böyle yazıldı, sırayla çalıştır. Ayrıntısı [[26]]. bölümde.

Bozmaktan korkma: tek komutla bütün tablolar ilk haline döner. Komut [[0]]. bölümde, **Veriyi ilk haline döndürmek** başlığında.

## INSERT: satır eklemek

```sql
BEGIN TRANSACTION;

INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (11, 'Meram', 'Konya', 'İç Anadolu', '2026-04-01', 3);
```

Sütun adlarını hep yaz. Yazmazsan SQL Server tablodaki sıraya göre doldurur, bir gün tabloya sütun eklenince komutun bozulur.

Yazmadığın sütun `NULL` kalır, varsa varsayılan değerini alır. Bir seferde birden çok satır ekleyebilirsin, bir `VALUES` en çok 1000 satır alır:

```sql
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (12, 'Selçuklu', 'Konya', 'İç Anadolu', '2026-04-01', 3),
       (13, 'Atakum',   'Samsun', 'Karadeniz', '2026-05-15', 3);
```

Bu şubeler gerçekte yok, geri alalım:

```sql
ROLLBACK;
```

Değerleri elle yazmak yerine bir sorgudan da alabilirsin. Başka tablodan veri taşımanın yolu budur:

```sql
CREATE TABLE iade_listesi (
  gonderi_id int,
  alici_ad   nvarchar(60),
  ucret      decimal(8,2)
);

INSERT INTO iade_listesi (gonderi_id, alici_ad, ucret)
SELECT gonderi_id, alici_ad, ucret
FROM   gonderi
WHERE  durum = 'IADE';
```

Bu sefer `BEGIN TRANSACTION` yazmadık. Tablo da satırlar da o anda kalıcı oldu, `ROLLBACK` geri alamaz.

Tablo daha yoksa ikisi tek komutta olur. `SELECT ... INTO` sonucu **yeni bir tabloya** yazar, sütunların adını ve tipini sorgudan alır. Değişiklikten önce yedek almak için birebirdir:

```sql
SELECT *
INTO   tarife_yedek
FROM   tarife;
```

Yalnızca sütunlar ve satırlar kopyalanır. Birincil anahtar, index ve öteki kurallar yeni tabloda yoktur.

```sql hata
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
VALUES (4, 'Moda', 'İstanbul', 'Marmara', '2026-04-01');
```

4 numaralı şube zaten var. Tablonun kuralları ([[27]]. bölüm) yanlış satırı içeri almaz.

## UPDATE: var olanı değiştirmek

```sahne Çankaya'nın kuryelerine yüzde 10 zam
UPDATE calisan
SET    maas = maas * 1.10,
       prim = COALESCE(prim, 0) + 500
WHERE  sube_id = 6
AND    gorev = 'Kurye'
=== Önce WHERE satırları seçer
isik: WHERE  sube_id = 6 || AND    gorev = 'Kurye'
`UPDATE`, tıpkı `SELECT` gibi önce satırları bulur.
--- Çankaya'nın çalışanları [once]
SELECT calisan_id AS "_k", CASE WHEN gorev = 'Kurye' THEN 'tut' ELSE 'soluk' END AS "_t", calisan_id, ad, gorev, maas, prim FROM calisan WHERE sube_id = 6 ORDER BY calisan_id
=== Sağ taraf eski değerlerle hesaplanır
isik: maas = maas * 1.10 || prim = COALESCE(prim, 0) + 500
Eşittirin sağındaki `maas` **eski** maaştır. Bütün hesaplar eski satırla yapılır, sonra hepsi birden yerine yazılır.
--- Hesap [once]
SELECT calisan_id AS "_k", 'tut' AS "_t", ad, maas, maas * 1.10 AS yeni_maas, prim, COALESCE(prim, 0) + 500 AS yeni_prim FROM calisan WHERE sube_id = 6 AND gorev = 'Kurye' ORDER BY calisan_id
=== Tablonun yeni hali
isik: UPDATE calisan
İki satır değişti. DBeaver'da **Updated Rows** 2 yazar, SSMS'te "(2 rows affected)". **Bu sayıya her zaman bak**, beklediğin sayı değilse `ROLLBACK`.
--- calisan
SELECT calisan_id AS "_k", CASE WHEN gorev = 'Kurye' THEN 'isik' END AS "_t", calisan_id, ad, gorev, maas, prim FROM calisan WHERE sube_id = 6 ORDER BY calisan_id
```

> [!is] WHERE'siz UPDATE
> `UPDATE calisan SET maas = 60000` yazıp çalıştırırsan **bütün şirketin** maaşı 60000 olur. SQL Server sormaz. Üç alışkanlık seni kurtarır: önce aynı `WHERE` ile `SELECT` yaz ve satırlara bak, sonra `UPDATE`'e çevir, sonra değişen satır sayısını kontrol et.

Yeni değeri başka tablodan almak için `UPDATE`'e `FROM` ve `JOIN` eklersin. SQL Server'da en çok göreceğin yazım budur:

```sql
BEGIN TRANSACTION;

UPDATE g
SET    ucret = t.fiyat
FROM   gonderi g
JOIN   tarife t ON  t.hizmet = g.hizmet
                AND g.desi BETWEEN t.desi_alt AND t.desi_ust
WHERE  g.durum = 'KABUL';

ROLLBACK;
```

`UPDATE`'in arkasında tablonun adı değil **takma adı** duruyor, tablo aşağıda `FROM`'da. Takma adı yukarıda vermeye kalkarsan olmaz:

```sql hata
UPDATE gonderi g
SET    ucret = 0
WHERE  g.durum = 'KABUL';
```

> [!dikkat] Bir satıra iki karşılık
> `JOIN` bir kargoya iki tarife satırı bulursa SQL Server hata vermez, birini **rastgele** seçip yazar. Yazmadan önce aynı `FROM` ile `SELECT` çalıştır, satır sayısı artıyor mu bak.

Aynı iş `SET` içinde alt sorguyla da yazılır ([[13]]. bölümdeki gibi her satır için ayrı çalışır). Birden çok karşılık bulursa hata verdiği için daha dikkatlidir:

```sql
BEGIN TRANSACTION;

UPDATE gonderi
SET    ucret = (SELECT t.fiyat
                FROM   tarife t
                WHERE  t.hizmet = gonderi.hizmet
                AND    gonderi.desi BETWEEN t.desi_alt AND t.desi_ust)
WHERE  durum = 'KABUL';

ROLLBACK;
```

> [!dikkat] Karşılığı yoksa NULL yazar
> Alt sorgu bir satır için hiçbir şey bulamazsa o sütuna `NULL` yazılır, eski değer gider. `JOIN`'li yazım karşılığı olmayan satıra dokunmaz.

## DELETE: satır silmek

```sql
DELETE FROM iade_listesi
WHERE  ucret < 150;
```

`DELETE` satırı siler, sütunu değil. Bir sütunu boşaltmak için `UPDATE ... SET sütun = NULL`. Başka tablodan hâlâ kullanılan satırı silemezsin:

```sql hata
DELETE FROM musteri
WHERE  musteri_id = 1;
```

Müşterinin kargoları var. Silseydi o kargolar sahipsiz kalırdı. İş yerinde kayıtlar bu yüzden genellikle silinmez, `ayrilis` gibi bir tarih ya da `aktif` gibi bir sütunla kapatılır.

Takma ad burada da aynı kurala uyar: `DELETE m FROM musteri m WHERE ...`. İlk `m` neyin silineceğini, `FROM` satırı nereden bakılacağını söyler.

| Komut | Ne yapar? | Geri alınır mı? |
|---|---|---|
| `DELETE FROM t` | Satırları tek tek siler, tablo kalır | `ROLLBACK` ile evet |
| `TRUNCATE TABLE t` | Tabloyu bir anda boşaltır | `ROLLBACK` ile evet |
| `DROP TABLE t` | Tablonun kendisini kaldırır | `ROLLBACK` ile evet |

Üçü için de tek şart var: önceden `BEGIN TRANSACTION` demiş olman. Demediysen üçü de o anda kalıcı olur ve SQL Server'da çöp kutusu yoktur. `TRUNCATE` ayrıca `WHERE` almaz ve başka tablonun yabancı anahtarla baktığı tabloda çalışmaz.

> [!is] Milyonlarca satır silmek
> Tek komutla silersen uzun sürer, tabloyu kilitler, günlük dosyasını şişirir. İş yerinde parça parça silinir: `DELETE TOP (5000) FROM t WHERE ...` komutu, 0 satır silene kadar tekrar edilir.

## Ne değiştirdiğini görmek: OUTPUT

`OUTPUT`, dokunduğun satırları `SELECT` sonucu gibi geri verir. Silinen ya da eski satırın adı `deleted`, eklenen ya da yeni satırın adı `inserted`:

```sql
BEGIN TRANSACTION;

DELETE FROM iade_listesi
OUTPUT deleted.gonderi_id, deleted.alici_ad, deleted.ucret
WHERE  ucret < 200;
```

`UPDATE`'te ikisi de vardır, eski ve yeni değeri yan yana görürsün:

```sql
UPDATE calisan
SET    maas = maas + 1000
OUTPUT inserted.ad, deleted.maas AS eski, inserted.maas AS yeni
WHERE  calisan_id = 111;

ROLLBACK;
```

Yerine dikkat et: `OUTPUT` sona değil, `WHERE`'den **önceye** gelir. Sonucu ekrana değil bir tabloya yazdırmak için `OUTPUT ... INTO tablo` dersin, kimin neyi değiştirdiğini saklamanın en kısa yolu budur. `INSERT`'te de veritabanının verdiği numarayı ([[27]]. bölüm) böyle öğrenirsin.

## Bozuk satır yüzünden hepsi dönmesin

Bir komut ya bütünüyle olur ya hiç olmaz. Altmış satır eklerken biri kurala takılırsa altmışı da girmez. Kargolara 90 lira indirim yapılmış bir liste çıkaralım, ama ücret sıfırın altına inmesin:

```sql
CREATE TABLE indirimli (
  gonderi_id int PRIMARY KEY,
  ucret      decimal(8,2) CONSTRAINT indirimli_ucret_ck CHECK (ucret > 0)
);
```

```sql hata
INSERT INTO indirimli
SELECT gonderi_id, ucret - 90
FROM   gonderi;
```

Hata hangi **kuralın** bozulduğunu söyler, hangi kargonun bozduğunu söylemez. Oracle'da bunun için `LOG ERRORS` vardır, SQL Server'da yok. Kuralı bildiğine göre satırları kendin ayırırsın: sağlamlar yerine, bozuklar kenar tablosuna.

```sql
CREATE TABLE indirimli_bozuk (gonderi_id int, ucret decimal(8,2));

INSERT INTO indirimli
SELECT gonderi_id, ucret - 90 FROM gonderi WHERE ucret - 90 > 0;

INSERT INTO indirimli_bozuk
SELECT gonderi_id, ucret - 90 FROM gonderi WHERE ucret - 90 <= 0;

SELECT (SELECT COUNT(*) FROM indirimli)       AS giren,
       (SELECT COUNT(*) FROM indirimli_bozuk) AS kenarda;
```

**Aynı kayıt ikinci kez geliyorsa** yalnızca hedefte olmayanı eklersin. Az önceki komut şimdi 0 satır ekler, hata da vermez:

```sql
INSERT INTO indirimli
SELECT g.gonderi_id, g.ucret - 90
FROM   gonderi g
WHERE  g.ucret - 90 > 0
AND    NOT EXISTS (SELECT 1 FROM indirimli i WHERE i.gonderi_id = g.gonderi_id);
```

Bu, aynı kayıt **gelen listenin içinde** iki kere geçiyorsa yetmez, listeyi önce [[17|ROW_NUMBER]] ile tekilleştirirsin.

**Sayı yerine yazı gelmişse** `CAST` bütün komutu durdurur, `TRY_CAST` o satırda `NULL` verir. Bozukları böyle bulursun:

```sql
SELECT deger, TRY_CAST(deger AS decimal(8,2)) AS sayi
FROM  (VALUES ('120.50'), ('yüz'), ('95')) v (deger);
```

```tahmin
`UPDATE calisan SET maas = maas + 1000, prim = maas * 0.1 WHERE calisan_id = 111` çalıştı. Murat'ın maaşı 52000 idi. Primi ne oldu?
* 5200
- 5300
- `NULL`
> `SET` satırlarının hepsi **eski** satıra bakar. `prim` hesaplanırken `maas` hâlâ 52000'dir, yazılış sırası fark etmez.
```

```alistirma 24.1 Yeni şube
Aşağıdaki şubeyi `deneme_sube` tablosuna ekle: numarası 20, adı `Kaleiçi`, şehri `Antalya`, bölgesi `Akdeniz`, açılışı 1 Haziran 2026, bağlı olduğu şube 3.
tur: VERI
ipucu: Önce hangi sütunlara değer vereceğini yaz, sonra değerleri aynı sırayla diz. Metin de tarih de tek tırnakta.
ipucu: `INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES (20, ...)`, tarih `'2026-06-01'`.
hazirlik:
DROP TABLE IF EXISTS deneme_sube;
SELECT * INTO deneme_sube FROM sube WHERE sube_id <= 10;
baslangic:
INSERT INTO deneme_sube ( )
VALUES ( );
cozum:
INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (20, 'Kaleiçi', 'Antalya', 'Akdeniz', '2026-06-01', 3);
test:
esit('Tablodaki satır sayısı', (SELECT COUNT(*) FROM deneme_sube), 11);
esit('20 numaralı şube', (SELECT COUNT(*) FROM deneme_sube WHERE sube_id = 20), 1);
dogru('Şubenin bilgileri tam tutmuyor: ad, şehir, bölge, açılış ya da bağlı olduğu şube farklı', EXISTS (SELECT 1 FROM deneme_sube WHERE sube_id = 20 AND ad = N'Kaleiçi' AND sehir = 'Antalya' AND bolge = 'Akdeniz' AND acilis = '2026-06-01' AND ust_sube_id = 3));
yanlis: Bağlı olduğu şube boş kalmış.
INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis) VALUES (20, 'Kaleiçi', 'Antalya', 'Akdeniz', '2026-06-01');
```

```alistirma 24.2 Az kazanana zam
`deneme_calisan` tablosunda, hâlâ çalışan (`ayrilis` boş) ve maaşı 50000'in **altında** olan herkese yüzde 8 zam yap.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_calisan;
SELECT * INTO deneme_calisan FROM calisan;
ipucu: Kimlerin değişeceğini önce `SELECT` ile gör: iki koşul var. Koşul doğruysa aynı `WHERE`'i `UPDATE`'e taşı.
ipucu: Yüzde 8 zam `maas * 1.08`. Koşullar `ayrilis IS NULL` ve `maas < 50000`.
baslangic:
UPDATE deneme_calisan
SET    maas = 
WHERE  ;
cozum:
UPDATE deneme_calisan
SET    maas = maas * 1.08
WHERE  ayrilis IS NULL
AND    maas < 50000;
test:
esit('Zam alan kişi sayısı', (SELECT COUNT(*) FROM deneme_calisan d JOIN calisan c ON c.calisan_id = d.calisan_id WHERE d.maas <> c.maas), (SELECT COUNT(*) FROM calisan WHERE ayrilis IS NULL AND maas < 50000));
esit('Ayrılmış çalışanın maaşı değişmemeli', (SELECT maas FROM deneme_calisan WHERE calisan_id = 122), (SELECT maas FROM calisan WHERE calisan_id = 122));
esit('Kaan''ın yeni maaşı', (SELECT maas FROM deneme_calisan WHERE calisan_id = 113), 52920);
yanlis: Ayrılan Onur'a da zam yapılmış.
UPDATE deneme_calisan SET maas = maas * 1.08 WHERE maas < 50000;
yanlis: Herkese zam yapılmış.
UPDATE deneme_calisan SET maas = maas * 1.08;
```

```alistirma 24.3 Hiç göndermeyenleri sil
`deneme_musteri` tablosundan, hiç kargo göndermemiş müşterileri sil.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_musteri;
SELECT * INTO deneme_musteri FROM musteri;
ipucu: "Hiç göndermemiş" sorusunu [[13]]. bölümde sormuştun. Aynı koşul `DELETE`'in `WHERE`'ine de yazılır.
ipucu: `DELETE m FROM deneme_musteri m WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE ...)`
cozum:
DELETE m
FROM   deneme_musteri m
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id);
test:
esit('Kalan müşteri sayısı', (SELECT COUNT(*) FROM deneme_musteri), 14);
esit('Kargosu olup silinen müşteri', (SELECT COUNT(DISTINCT g.gonderen_id) FROM gonderi g WHERE NOT EXISTS (SELECT 1 FROM deneme_musteri m WHERE m.musteri_id = g.gonderen_id)), 0);
yanlis: Tam tersi, kargosu olanları silmişsin.
DELETE m FROM deneme_musteri m WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id);
```

```alistirma 24.4 Ücreti tarifeden al
`deneme_gonderi` tablosunda, **bireysel** müşterilerin kargolarının ücretini tarifedeki fiyata eşitle. Kurumsal müşterilere dokunma.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_gonderi;
SELECT gonderi_id, gonderen_id, hizmet, desi, CAST(1 AS decimal(8,2)) AS ucret INTO deneme_gonderi FROM gonderi;
INSERT INTO deneme_gonderi VALUES (2001, 4, 'STANDART', 6, 1), (2002, 4, 'HIZLI', 30, 1), (2003, 10, 'STANDART', 6, 1), (2004, 10, 'HIZLI', 30, 1);
ipucu: Fiyat başka tabloda. `UPDATE`'e `FROM` ekle, tarifeyi hizmete ve desi aralığına göre bağla. Kimlere dokunacağını müşteri tablosu söyler.
ipucu: `UPDATE g SET ucret = t.fiyat FROM deneme_gonderi g JOIN tarife t ON ... JOIN musteri m ON ... WHERE m.tip = 'BIREYSEL'`
cozum:
UPDATE g
SET    ucret = t.fiyat
FROM   deneme_gonderi g
JOIN   musteri m ON  m.musteri_id = g.gonderen_id
JOIN   tarife t  ON  t.hizmet = g.hizmet
                 AND g.desi BETWEEN t.desi_alt AND t.desi_ust
WHERE  m.tip = 'BIREYSEL';
test:
esit('Kurumsal kargoların ücreti değişmemeli (hepsi 1 kalmalı)', (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id WHERE m.tip = 'KURUMSAL' AND COALESCE(g.ucret, 0) <> 1), 0);
esit('Tarifeye uymayan bireysel kargo sayısı', (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = 'BIREYSEL' AND COALESCE(g.ucret, 0) <> t.fiyat), 0);
dogru: Alt sorguyla da olur.
UPDATE deneme_gonderi SET ucret = (SELECT t.fiyat FROM tarife t WHERE t.hizmet = deneme_gonderi.hizmet AND deneme_gonderi.desi BETWEEN t.desi_alt AND t.desi_ust) WHERE gonderen_id IN (SELECT musteri_id FROM musteri WHERE tip = 'BIREYSEL');
yanlis: `WHERE` olmadığı için kurumsallar da değişmiş.
UPDATE g SET ucret = t.fiyat FROM deneme_gonderi g JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust;
```

```alistirma 24.5 Gelen listeyi yükle
Bir müşteri ücret listesini `gelen_ucret` tablosuna koydu. İçinde bozuk satırlar var. Listeyi yükle: müşterisi dolu ve ücreti 0'dan büyük satırlar `yeni_ucret` tablosuna, kalanlar `bozuk_ucret` tablosuna gitsin. Aynı müşteri listede ikinci kez geçiyorsa **ucuz** olanı yükle, ötekini atla. Üç tablo da hazır.
tur: VERI
ipucu: İki ayrı `INSERT ... SELECT` yeter. Birincisinde her müşteriden bir satır kalacak: numarala ya da grupla.
ipucu: Sağlamlar `WHERE musteri_id IS NOT NULL AND ucret > 0`, her müşterinin ucuzu `MIN(ucret)` ve `GROUP BY musteri_id`. Bozuklar `WHERE musteri_id IS NULL OR ucret <= 0`.
hazirlik:
DROP TABLE IF EXISTS yeni_ucret;
DROP TABLE IF EXISTS gelen_ucret;
DROP TABLE IF EXISTS bozuk_ucret;
CREATE TABLE gelen_ucret (musteri_id int, ucret decimal(8,2));
INSERT INTO gelen_ucret VALUES (1, 120), (2, -5), (3, 97), (3, 95), (4, 150), (NULL, 80), (6, 60);
CREATE TABLE yeni_ucret (musteri_id int NOT NULL CONSTRAINT yeni_ucret_uk UNIQUE, ucret decimal(8,2) CONSTRAINT yeni_ucret_ck CHECK (ucret > 0));
CREATE TABLE bozuk_ucret (musteri_id int, ucret decimal(8,2));
baslangic:
INSERT INTO yeni_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
;
cozum:
INSERT INTO yeni_ucret (musteri_id, ucret)
SELECT musteri_id, MIN(ucret)
FROM   gelen_ucret
WHERE  musteri_id IS NOT NULL
AND    ucret > 0
GROUP  BY musteri_id;

INSERT INTO bozuk_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
WHERE  musteri_id IS NULL
OR     ucret <= 0;
aciklama: Listede başka sütunlar da olsaydı `MIN` yetmezdi, çünkü satırın geri kalanını da ucuz olandan almak gerekir. O zaman `ROW_NUMBER() OVER (PARTITION BY musteri_id ORDER BY ucret)` ile numaralayıp 1 numarayı alırsın ([[17]]. bölüm).
test:
esit('Yüklenen satır sayısı', (SELECT COUNT(*) FROM yeni_ucret), 4);
esit('3 numaralı müşterinin ücreti', (SELECT ucret FROM yeni_ucret WHERE musteri_id = 3), 95);
esit('Kenara yazılan bozuk satır sayısı', (SELECT COUNT(*) FROM bozuk_ucret), 2);
yanlis: 3 numaralı müşteri iki kere geçtiği için bütün komut durdu. Önce her müşteriden bir satır bırak.
INSERT INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NOT NULL AND ucret > 0;
yanlis: Sağlamlar girdi ama bozuklar kenara yazılmadı.
INSERT INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, MIN(ucret) FROM gelen_ucret WHERE musteri_id IS NOT NULL AND ucret > 0 GROUP BY musteri_id;
```
