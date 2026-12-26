---
no: 24
ad: INSERT, UPDATE, DELETE
kisim: 4
ozet: Satır eklemek, değiştirmek, silmek. Ve WHERE'i unutmanın bedeli.
---
Buraya kadar yalnızca okudun, hiçbir şeyi bozma ihtimalin yoktu. Artık veriyi **değiştireceğiz**. Üç komut var: `INSERT` ekler, `UPDATE` değiştirir, `DELETE` siler.

> [!dikkat] Denemeden önce BEGIN yaz
> MySQL'de her komut çalıştığı anda **kalıcı** olur, DBeaver da böyle açılır (araç çubuğunda **Auto** yazar). Geri alabilmek için denemeye `BEGIN;` ile başla. O andan sonra yaptıkların sen `COMMIT` diyene kadar yalnızca sana görünür, `ROLLBACK` dersen hiç olmamış gibi olur. Aşağıdaki örnekler böyle yazıldı, sırayla çalıştır. Ayrıntısı [[26]]. bölümde.

Bozmaktan korkma: tek komutla bütün tablolar ilk haline döner. Komut [[0]]. bölümde, **Veriyi ilk haline döndürmek** başlığında.

## INSERT: satır eklemek

```sql
BEGIN;

INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (11, 'Meram', 'Konya', 'İç Anadolu', DATE '2026-04-01', 3);
```

Sütun adlarını hep yaz. Yazmazsan MySQL tablodaki sıraya göre doldurur, bir gün tabloya sütun eklenince komutun ya bozulur ya da daha kötüsü değerler yanlış sütuna gider.

Yazmadığın sütun `NULL` kalır, varsa varsayılan değerini alır. Bir seferde birden çok satır ekleyebilirsin:

```sql
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (12, 'Selçuklu', 'Konya', 'İç Anadolu', DATE '2026-04-01', 3),
       (13, 'Atakum',   'Samsun', 'Karadeniz', DATE '2026-05-15', 3);
```

Bu şubeler gerçekte yok, geri alalım:

```sql
ROLLBACK;
```

Değerleri elle yazmak yerine bir sorgudan da alabilirsin. Başka tablodan veri taşımanın yolu budur:

```sql
CREATE TABLE iade_listesi (
  gonderi_id int,
  alici_ad   varchar(60),
  ucret      decimal(8,2)
);

INSERT INTO iade_listesi (gonderi_id, alici_ad, ucret)
SELECT gonderi_id, alici_ad, ucret
FROM   gonderi
WHERE  durum = 'IADE';
```

Bu sefer `BEGIN` yazmadık. Tablo da satırlar da o anda kalıcı oldu, `ROLLBACK` geri alamaz. Yazsaydık da `CREATE TABLE` geri alınmazdı: MySQL tablo açan ve silen komutlardan önce açık işlemi kendiliğinden `COMMIT` eder.

```sql hata
INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
VALUES (4, 'Moda', 'İstanbul', 'Marmara', DATE '2026-04-01');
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
Eşittirin sağındaki `maas` **eski** maaştır. MySQL `SET` satırlarını yukarıdan aşağıya sırayla işler, bunun bir tuzağı var, birazdan bakacağız.
--- Hesap [once]
SELECT calisan_id AS "_k", 'tut' AS "_t", ad, maas, maas * 1.10 AS yeni_maas, prim, COALESCE(prim, 0) + 500 AS yeni_prim FROM calisan WHERE sube_id = 6 AND gorev = 'Kurye' ORDER BY calisan_id
=== Tablonun yeni hali
isik: UPDATE calisan
İki satır değişti. DBeaver'da **Updated Rows** 2 yazar, komut satırında `Rows matched: 2  Changed: 2`. **Bu sayıya her zaman bak**, beklediğin sayı değilse `ROLLBACK`.
--- calisan
SELECT calisan_id AS "_k", CASE WHEN gorev = 'Kurye' THEN 'isik' END AS "_t", calisan_id, ad, gorev, maas, prim FROM calisan WHERE sube_id = 6 ORDER BY calisan_id
```

> [!is] WHERE'siz UPDATE
> `UPDATE calisan SET maas = 60000` yazıp çalıştırırsan **bütün şirketin** maaşı 60000 olur. MySQL sormaz. Üç alışkanlık seni kurtarır: önce aynı `WHERE` ile `SELECT` yaz ve satırlara bak, sonra `UPDATE`'e çevir, sonra değişen satır sayısını kontrol et. İstersen oturumun başında `SET SQL_SAFE_UPDATES = 1;` de: MySQL anahtar sütuna bakan bir `WHERE`'i ya da `LIMIT`'i olmayan `UPDATE` ve `DELETE`'leri reddeder.

> [!dikkat] SET sırası sonucu değiştirir
> Standart SQL'de ve diğer veritabanlarında `SET`'in sağındaki bütün sütunlar eski değerleriyle okunur. MySQL'de ise bir üst satırda değiştirdiğin sütunu aşağıda okursan **yeni** değerini görürsün. `SET maas = maas * 1.10, prim = maas * 0.1` primi zamlı maaştan hesaplar. Eskisinden istiyorsan `prim` satırını üste yaz.

Yeni değeri başka tablodan almak için `SET` içine alt sorgu yazarsın. Alt sorgu her satır için ayrı çalışır ([[13]]. bölümdeki gibi):

```sql
BEGIN;

UPDATE gonderi g
SET    ucret = (SELECT t.fiyat
                FROM   tarife t
                WHERE  t.hizmet = g.hizmet
                AND    g.desi BETWEEN t.desi_alt AND t.desi_ust)
WHERE  g.durum = 'KABUL';
```

> [!dikkat] Karşılığı yoksa NULL yazar
> Alt sorgu bir satır için hiçbir şey bulamazsa o sütuna `NULL` yazılır, eski değer gider. `WHERE EXISTS (...)` ile yalnızca karşılığı olanları güncelle.

`UPDATE`'e doğrudan tablo da bağlayabilirsin:

```sql
UPDATE gonderi g
JOIN   tarife t ON  t.hizmet = g.hizmet
                AND g.desi BETWEEN t.desi_alt AND t.desi_ust
SET    g.ucret = t.fiyat
WHERE  g.durum = 'KABUL';

ROLLBACK;
```

`JOIN`, `SET`'ten **önce** gelir. Eşi olmayan satır `JOIN`'den düştüğü için ona dokunulmaz, alt sorgudaki `NULL` tuzağı burada yok.

Bir de MySQL'e özgü bir yasak var: değiştirdiğin tabloyu aynı komutun alt sorgusunda okuyamazsın.

```sql hata
UPDATE calisan
SET    prim = 1000
WHERE  maas < (SELECT AVG(maas) FROM calisan);
```

Çaresi alt sorguyu bir kat daha sarmak: `(SELECT ort FROM (SELECT AVG(maas) AS ort FROM calisan) t)`. İçteki sorgu önce geçici bir tabloya yazılır, sonra güncelleme başlar.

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

| Komut | Ne yapar? | Geri alınır mı? |
|---|---|---|
| `DELETE FROM t` | Satırları tek tek siler, tablo kalır | `ROLLBACK` ile evet |
| `TRUNCATE TABLE t` | Tabloyu bir anda boşaltır | **Hayır** |
| `DROP TABLE t` | Tablonun kendisini kaldırır | **Hayır** |

`DELETE`'i geri alabilmen için önceden `BEGIN` demiş olman gerekir. Öbür ikisinde `BEGIN` de işe yaramaz, çalıştıkları anda kalıcıdırlar ve MySQL'de çöp kutusu yoktur.

## Ne değiştirdiğini görmek

PostgreSQL'deki `RETURNING` ya da SQL Server'daki `OUTPUT` gibi, dokunulan satırları geri veren bir söz MySQL'de yok. Elindekiler şunlar:

- **Kaç satır?** Komutun hemen arkasından `ROW_COUNT()`.
- **Hangi satırlar?** Aynı `WHERE` ile önce `SELECT` çalıştır. Başkası araya girmesin istiyorsan sonuna `FOR UPDATE` yaz ([[26]]. bölüm).
- **Yeni kaydın numarası ne oldu?** Numarayı veritabanı veriyorsa ([[27]]. bölüm) `LAST_INSERT_ID()`.

```sql
BEGIN;

SELECT gonderi_id, alici_ad, ucret
FROM   iade_listesi
WHERE  ucret < 200
FOR    UPDATE;

DELETE FROM iade_listesi
WHERE  ucret < 200;

SELECT ROW_COUNT() AS silinen;

ROLLBACK;
```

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

MySQL yalnızca hangi kuralın bozulduğunu söyler. Hangi kargo takıldı, arkasında kaç tane daha var, belli değil. Oracle'da bunun için `LOG ERRORS` vardır, MySQL'de yok. Aynı işi iki yoldan yaparsın.

**Kuralı biliyorsan** satırları kendin ayır. Bozuklar kenar tablosuna, sağlamlar yerine gider. `BEGIN` ile `COMMIT` arasına al ki ya ikisi de olsun ya hiçbiri:

```sql
CREATE TABLE indirimli_bozuk (gonderi_id int, ucret decimal(8,2));

BEGIN;

INSERT INTO indirimli_bozuk
SELECT gonderi_id, ucret - 90
FROM   gonderi
WHERE  ucret - 90 <= 0;

INSERT INTO indirimli
SELECT gonderi_id, ucret - 90
FROM   gonderi
WHERE  ucret - 90 > 0;

COMMIT;

SELECT (SELECT COUNT(*) FROM indirimli)       AS giren,
       (SELECT COUNT(*) FROM indirimli_bozuk) AS kenarda;
```

**Aynı kayıt ikinci kez geliyorsa** `INSERT IGNORE` onu atlar. Az önce eklediklerimizi yeniden ekleyelim:

```sql
INSERT IGNORE INTO indirimli
SELECT gonderi_id, ucret - 90
FROM   gonderi
WHERE  ucret - 90 > 0;

SELECT ROW_COUNT() AS eklenen;
```

Hata yok, 0 satır eklendi. Neleri atladığını hemen ardından `SHOW WARNINGS;` yazıp görürsün.

> [!dikkat] IGNORE yalnızca tekrarı atlamaz
> `IGNORE` hataların çoğunu uyarıya çevirir. `CHECK` kuralına takılan satırı da sessizce atlar. Daha kötüsü, `NOT NULL` sütuna gelen `NULL`'ı 0 ya da boş metin yapıp **ekler**, sütuna sığmayan metni kırpar. Satırlarını önce `WHERE` ile süz, `IGNORE`'u yalnızca tekrar için kullan. Yalnızca tekrarı yakalamak istiyorsan sıradaki bölümdeki `ON DUPLICATE KEY UPDATE` daha güvenli.

> [!bilgi] Dosyadan yüklerken
> `LOAD DATA LOCAL INFILE 'liste.csv' INTO TABLE ...` komutu dosyayı hızlıca yükler ama tipe uymayan değeri atlamaz, 0 gibi en yakın değere çevirip uyarı yazar. En sağlamı, dosyayı önce bütün sütunları metin olan bir ara tabloya yüklemek, sonra yukarıdaki gibi ayırmaktır.

```tahmin
`UPDATE calisan SET maas = maas + 1000, prim = maas * 0.1 WHERE calisan_id = 111` çalıştı. Murat'ın maaşı 52000 idi. Primi ne oldu?
- 5200
* 5300
- `NULL`
> MySQL `SET` satırlarını sırayla işler. `prim` hesaplanırken `maas` çoktan 53000 olmuştur. Oracle, PostgreSQL ve SQL Server aynı komutta 5200 yazardı, çünkü onlarda hepsi eski satıra bakar. İki yerde de aynı sonucu istiyorsan `prim` satırını `maas`'ın üstüne koy.
```

```alistirma 24.1 Yeni şube
Aşağıdaki şubeyi `deneme_sube` tablosuna ekle: numarası 20, adı `Kaleiçi`, şehri `Antalya`, bölgesi `Akdeniz`, açılışı 1 Haziran 2026, bağlı olduğu şube 3.
tur: VERI
ipucu: Önce hangi sütunlara değer vereceğini yaz, sonra değerleri aynı sırayla diz. Metin tek tırnakta, tarih `DATE` ile.
ipucu: `INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id) VALUES (20, ...)`, tarih `DATE '2026-06-01'`.
hazirlik:
DROP TABLE IF EXISTS deneme_sube;
CREATE TABLE deneme_sube AS SELECT * FROM sube WHERE sube_id <= 10;
baslangic:
INSERT INTO deneme_sube ( )
VALUES ( );
cozum:
INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis, ust_sube_id)
VALUES (20, 'Kaleiçi', 'Antalya', 'Akdeniz', DATE '2026-06-01', 3);
test:
esit('Tablodaki satır sayısı', (SELECT COUNT(*) FROM deneme_sube), 11);
esit('20 numaralı şube', (SELECT COUNT(*) FROM deneme_sube WHERE sube_id = 20), 1);
dogru('Şubenin bilgileri tam tutmuyor: ad, şehir, bölge, açılış ya da bağlı olduğu şube farklı', (SELECT COUNT(*) FROM deneme_sube WHERE sube_id = 20 AND ad = 'Kaleiçi' AND sehir = 'Antalya' AND bolge = 'Akdeniz' AND acilis = DATE '2026-06-01' AND ust_sube_id = 3) = 1);
yanlis: Bağlı olduğu şube boş kalmış.
INSERT INTO deneme_sube (sube_id, ad, sehir, bolge, acilis) VALUES (20, 'Kaleiçi', 'Antalya', 'Akdeniz', DATE '2026-06-01');
```

```alistirma 24.2 Az kazanana zam
`deneme_calisan` tablosunda, hâlâ çalışan (`ayrilis` boş) ve maaşı 50000'in **altında** olan herkese yüzde 8 zam yap.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_calisan;
CREATE TABLE deneme_calisan AS SELECT * FROM calisan;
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
CREATE TABLE deneme_musteri AS SELECT * FROM musteri;
ipucu: "Hiç göndermemiş" sorusunu [[13]]. bölümde sormuştun. Aynı koşul `DELETE`'in `WHERE`'ine de yazılır.
ipucu: `DELETE FROM deneme_musteri m WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE ...)`
cozum:
DELETE FROM deneme_musteri m
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id);
test:
esit('Kalan müşteri sayısı', (SELECT COUNT(*) FROM deneme_musteri), 14);
esit('Kargosu olup silinen müşteri', (SELECT COUNT(DISTINCT g.gonderen_id) FROM gonderi g WHERE NOT EXISTS (SELECT 1 FROM deneme_musteri m WHERE m.musteri_id = g.gonderen_id)), 0);
yanlis: Tam tersi, kargosu olanları silmişsin.
DELETE FROM deneme_musteri m WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id);
```

```alistirma 24.4 Ücreti tarifeden al
`deneme_gonderi` tablosunda, **bireysel** müşterilerin kargolarının ücretini tarifedeki fiyata eşitle. Kurumsal müşterilere dokunma.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_gonderi;
CREATE TABLE deneme_gonderi AS SELECT g.gonderi_id, g.gonderen_id, g.hizmet, g.desi, CAST(1 AS decimal(8,2)) AS ucret FROM gonderi g;
INSERT INTO deneme_gonderi VALUES (2001, 4, 'STANDART', 6, 1);
INSERT INTO deneme_gonderi VALUES (2002, 4, 'HIZLI', 30, 1);
INSERT INTO deneme_gonderi VALUES (2003, 10, 'STANDART', 6, 1);
INSERT INTO deneme_gonderi VALUES (2004, 10, 'HIZLI', 30, 1);
ipucu: Yeni ücret her satır için ayrı hesaplanacak: `SET` içinde o satırın hizmetine ve desisine bakan bir alt sorgu. Kimlere dokunacağını ayrıca `WHERE` söyler.
ipucu: `SET ucret = (SELECT t.fiyat FROM tarife t WHERE t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust)`, sonra `WHERE gonderen_id IN (SELECT musteri_id ...)`.
cozum:
UPDATE deneme_gonderi g
SET    ucret = (SELECT t.fiyat
                FROM   tarife t
                WHERE  t.hizmet = g.hizmet
                AND    g.desi BETWEEN t.desi_alt AND t.desi_ust)
WHERE  gonderen_id IN (SELECT musteri_id FROM musteri WHERE tip = 'BIREYSEL');
test:
esit('Kurumsal kargoların ücreti değişmemeli (hepsi 1 kalmalı)', (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id WHERE m.tip = 'KURUMSAL' AND COALESCE(g.ucret, 0) <> 1), 0);
esit('Tarifeye uymayan bireysel kargo sayısı', (SELECT COUNT(*) FROM deneme_gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = 'BIREYSEL' AND COALESCE(g.ucret, 0) <> t.fiyat), 0);
yanlis: `WHERE` olmadığı için kurumsallar da değişmiş.
UPDATE deneme_gonderi g SET ucret = (SELECT t.fiyat FROM tarife t WHERE t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust);
```

```alistirma 24.5 Gelen listeyi yükle
Bir müşteri ücret listesini `gelen_ucret` tablosuna koydu. İçinde bozuk satırlar var. Listeyi yükle: müşterisi dolu ve ücreti 0'dan büyük satırlar `yeni_ucret` tablosuna, kalanlar `bozuk_ucret` tablosuna gitsin. Aynı müşteri listede ikinci kez geçiyorsa hata verme, ikincisini atla. Üç tablo da hazır.
tur: VERI
ipucu: İki ayrı `INSERT ... SELECT` yeter. Tekrarı atlatan söz, birincisinin başındaki `INSERT`'ün yanına gelir. O söz bozuk satırları da içeri sokabilir, `WHERE`'i unutma.
ipucu: Sağlamlar `INSERT IGNORE INTO ...` ve `WHERE musteri_id IS NOT NULL AND ucret > 0`. Bozuklar `WHERE musteri_id IS NULL OR ucret <= 0`.
hazirlik:
DROP TABLE IF EXISTS yeni_ucret;
DROP TABLE IF EXISTS gelen_ucret;
DROP TABLE IF EXISTS bozuk_ucret;
CREATE TABLE gelen_ucret (musteri_id int, ucret decimal(8,2));
INSERT INTO gelen_ucret VALUES (1, 120), (2, -5), (3, 95), (3, 97), (4, 150), (NULL, 80), (6, 60);
CREATE TABLE yeni_ucret (musteri_id int NOT NULL, ucret decimal(8,2), CONSTRAINT yeni_ucret_uk UNIQUE (musteri_id), CONSTRAINT yeni_ucret_ck CHECK (ucret > 0));
CREATE TABLE bozuk_ucret (musteri_id int, ucret decimal(8,2));
baslangic:
INSERT INTO yeni_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
;
cozum:
INSERT IGNORE INTO yeni_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
WHERE  musteri_id IS NOT NULL
AND    ucret > 0;

INSERT INTO bozuk_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
WHERE  musteri_id IS NULL
OR     ucret <= 0;
aciklama: Aynı müşterinin iki satırından hangisinin gireceğine MySQL karar verir, `ORDER BY` yazmadıkça sıra garanti değildir. Bu önemliyse listeyi önceden `ROW_NUMBER` ile tekilleştir ([[17]]. bölüm).
test:
esit('Yüklenen satır sayısı', (SELECT COUNT(*) FROM yeni_ucret), 4);
esit('Kenara yazılan bozuk satır sayısı', (SELECT COUNT(*) FROM bozuk_ucret), 2);
yanlis: 3 numaralı müşteri iki kere geçtiği için bütün komut durdu. `INSERT` yerine `INSERT IGNORE` yaz.
INSERT INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NOT NULL AND ucret > 0;
yanlis: Sağlamlar girdi ama bozuklar kenara yazılmadı.
INSERT IGNORE INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NOT NULL AND ucret > 0;
yanlis: `WHERE` olmadığı için `IGNORE` numarası boş satırı 0 numaralı müşteri diye içeri aldı.
INSERT IGNORE INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret; INSERT INTO bozuk_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NULL OR ucret <= 0;
dogru: `ON DUPLICATE KEY UPDATE` ile de olur, yalnızca tekrarı yakalar.
INSERT INTO yeni_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NOT NULL AND ucret > 0 ON DUPLICATE KEY UPDATE musteri_id = yeni_ucret.musteri_id; INSERT INTO bozuk_ucret (musteri_id, ucret) SELECT musteri_id, ucret FROM gelen_ucret WHERE musteri_id IS NULL OR ucret <= 0;
```
