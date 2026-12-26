---
no: 25
ad: Varsa güncelle, yoksa ekle
kisim: 4
ozet: Dışarıdan gelen listeyi tabloya tek komutla işlemek.
---
Her sabah muhasebeden yeni bir tarife dosyası geliyor. İçinde değişen fiyatlar da var, yeni satırlar da. Yapılacak iş belli: **satır varsa güncelle, yoksa ekle.** Bunu önce `UPDATE`, sonra `INSERT` diye iki komutla da yaparsın. Oracle, PostgreSQL ve SQL Server'da bunun tek komutluk yolu `MERGE`'dür. MySQL'de `MERGE` yok, aynı işi `INSERT ... ON DUPLICATE KEY UPDATE` yapar: "eklemeyi dene, o anahtar zaten varsa şunu güncelle".

Gelen dosya bu tabloda dursun:

```sql
CREATE TABLE yeni_tarife (
  hizmet   varchar(10),
  desi_alt int,
  desi_ust int,
  fiyat    decimal(8,2)
);

INSERT INTO yeni_tarife VALUES
  ('STANDART',  0,   5, 105),
  ('STANDART',  6,  15, 140),
  ('HIZLI',     0,   5, 155),
  ('AYNI_GUN', 16,  30, 450);
```

```sahne Gelen tarifeyi işlemek
INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
SELECT y.hizmet, y.desi_alt, y.desi_ust, y.fiyat
FROM   yeni_tarife y
ON DUPLICATE KEY UPDATE
       fiyat = y.fiyat
=== İki tablo
isik: INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat) || FROM   yeni_tarife y
`INTO` hedef: değişecek tablo. `SELECT` kaynak: gelen satırlar. İçine istediğin sorguyu yazabilirsin.
--- yeni_tarife (gelen) [once]
SELECT CONCAT('y', hizmet, desi_alt) AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM yeni_tarife ORDER BY hizmet, desi_alt
--- tarife (hedef) [once]
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
=== Anahtar eşleri bulur
isik: ON DUPLICATE KEY UPDATE
Eşleştirme koşulu yazmadın, MySQL onu tablonun **anahtarından** bilir. `tarife`'nin birincil anahtarı `(hizmet, desi_alt)`. Gelen dört satırın üçü bu anahtarla zaten var, biri yok.
--- Eşleşme [once]
SELECT CONCAT('y', y.hizmet, y.desi_alt) AS "_k", CASE WHEN t.hizmet IS NULL THEN 'yok' WHEN t.fiyat <> y.fiyat THEN 'isik' ELSE 'soluk' END AS "_t", y.hizmet, y.desi_alt, y.fiyat AS yeni_fiyat, t.fiyat AS eski_fiyat, CASE WHEN t.hizmet IS NULL THEN 'eklenecek' ELSE 'anahtar var' END AS durum FROM yeni_tarife y LEFT JOIN tarife t ON t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt ORDER BY y.hizmet, y.desi_alt
=== Eşi olanlar güncellenir
isik: fiyat = y.fiyat
Soldaki `fiyat` hedefin sütunu, `y.fiyat` gelen değer. Fiyatı zaten aynı olan satıra MySQL dokunmaz, gereksiz yazma olmaz.
--- tarife
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", CASE WHEN (hizmet, desi_alt) IN (('STANDART', 0), ('HIZLI', 0)) THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife WHERE NOT (hizmet = 'AYNI_GUN' AND desi_alt = 16) ORDER BY hizmet, desi_alt
=== Eşi olmayan eklenir
isik: SELECT y.hizmet, y.desi_alt, y.desi_ust, y.fiyat
Bir satır eklendi. Şaşırma, MySQL "5 satır" der: eklenen satırı 1, güncelleneni **2**, hiç değişmeyeni 0 sayar. Burada 1 + 2 + 2.
--- tarife
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", CASE WHEN hizmet = 'AYNI_GUN' AND desi_alt = 16 THEN 'tut' WHEN (hizmet, desi_alt) IN (('STANDART', 0), ('HIZLI', 0)) THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
```

## Bilmen gerekenler

- Hedefte `PRIMARY KEY` ya da `UNIQUE` **olmak zorunda**. MySQL tekrarı o kuraldan anlar. Anahtar yoksa hata da vermez, bütün satırları yeniden ekler.
- Tabloda birden çok tekil kural varsa hangisi çakışırsa çakışsın güncelleme çalışır. Bir tek kurala bağlayamazsın.
- Bazı satırları atlamak için kaynağa `WHERE` yazarsın. Silme yapamaz.
- Kaynağında `GROUP BY` ya da `DISTINCT` varsa sorguyu ayraç içine alıp ad ver: `FROM (SELECT ... GROUP BY ...) y`.

Aynı anahtar listede iki kere geçerse MySQL durmaz, sırayla işler ve **son gelen** kazanır:

```sql
BEGIN;

INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('HIZLI', 0, 5, 150),
       ('HIZLI', 0, 5, 160) AS y
ON DUPLICATE KEY UPDATE fiyat = y.fiyat;

SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'HIZLI'
AND    desi_alt = 0;

ROLLBACK;
```

`MERGE` olan veritabanları burada hata verip seni uyarırdı. MySQL uyarmaz. Kaynak bir tabloysa hangisinin son geldiği de garanti değildir, bu yüzden önce tekilleştir: [[17]]. bölümdeki `ROW_NUMBER` kalıbıyla her anahtardan bir tane bırak.

Değerleri elle yazınca gelen satıra `VALUES (...) AS y` diye bir ad verirsin. Eski kodlarda bunun yerine `fiyat = VALUES(fiyat)` görürsün, hâlâ çalışır ama kaldırılacak.

> [!is] Aynı komutu iki kere çalıştırmak
> Gece işi yarıda kaldı, yeniden başlattın. Düz `INSERT` anahtara takılıp dururdu. `ON DUPLICATE KEY UPDATE` ise ikinci çalıştırmada hiçbir şeyi bozmaz: satırlar artık var, günceller geçer.

## Diğer yollar

**Anahtar yoksa ya da eşleştirme daha karışıksa** iki komut yazarsın. Önce var olanları `JOIN` ile güncelle, sonra olmayanları `NOT EXISTS` ile ekle, ikisini bir işlemin içine al:

```sql
BEGIN;

UPDATE tarife t
JOIN   yeni_tarife y ON  y.hizmet = t.hizmet
                     AND y.desi_alt = t.desi_alt
SET    t.fiyat = y.fiyat;

INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
SELECT y.hizmet, y.desi_alt, y.desi_ust, y.fiyat
FROM   yeni_tarife y
WHERE  NOT EXISTS (SELECT 1
                   FROM   tarife t
                   WHERE  t.hizmet = y.hizmet
                   AND    t.desi_alt = y.desi_alt);

ROLLBACK;
```

> [!dikkat] REPLACE güncelleme değildir
> İnternette `REPLACE INTO` da önerilir. O, anahtarı aynı olan eski satırı **siler**, yenisini ekler. Yazmadığın sütunlar eski değerini kaybeder, satıra bağlı kayıtlar varsa ya hata alırsın ya da onlar da silinir.

| | `ON DUPLICATE KEY UPDATE` | `UPDATE` + `INSERT` | `REPLACE` |
|---|---|---|---|
| Eşleştirme | Yalnızca tekil anahtar | İstediğin koşul | Yalnızca tekil anahtar |
| Yazmadığın sütunlar | Eski değerinde kalır | Eski değerinde kalır | Varsayılana döner |
| Aynı satırı iki kişi aynı anda eklerse | İkincisi güncellemeye döner | Biri "Duplicate entry" hatası alabilir | İkincisi birincinin satırını siler |
| Başka veritabanında | MySQL'e özgü | Her yerde | MySQL'e özgü (SQLite de tanır) |

```tahmin
Gelen listede olmayan ama hedefte duran satırlara `INSERT ... ON DUPLICATE KEY UPDATE` ne yapar?
- Siler
- `NULL` yapar
* Hiç dokunmaz
> Komut kaynaktan bakar: gelen her satır için hedefte eşini arar. Listeden **çıkarılmış** satırları silmek istiyorsan ayrıca `DELETE ... WHERE NOT EXISTS (...)` yazman gerekir.
```

```alistirma 25.1 Müşteri listesini işle
`gelen_musteri` tablosundaki satırları `deneme_musteri` tablosuna işle: numarası varsa yalnızca `telefon` değerini güncelle, yoksa satırı ekle.
tur: VERI
ipucu: Tek komut iki işi yapacak: numara varsa güncelle, yoksa ekle. İki tabloyu hangi sütun eşleştiriyor?
ipucu: `INSERT INTO deneme_musteri (...) SELECT ... FROM gelen_musteri g ON DUPLICATE KEY UPDATE ...`. `musteri_id` tablonun birincil anahtarı.
hazirlik:
DROP TABLE IF EXISTS deneme_musteri;
DROP TABLE IF EXISTS gelen_musteri;
CREATE TABLE deneme_musteri (PRIMARY KEY (musteri_id)) AS SELECT musteri_id, ad, sehir, telefon FROM musteri;
CREATE TABLE gelen_musteri (musteri_id int, ad varchar(60), sehir varchar(30), telefon varchar(20));
INSERT INTO gelen_musteri
  SELECT musteri_id, ad, sehir, CONCAT('0850 000 00 0', musteri_id) FROM musteri WHERE musteri_id IN (3, 6)
  UNION ALL
  SELECT 19, 'Lale Sönmez', 'Bursa', '0850 000 00 19';
baslangic:
INSERT INTO deneme_musteri (musteri_id, ad, sehir, telefon)
SELECT
FROM   gelen_musteri g
ON DUPLICATE KEY UPDATE
;
cozum:
INSERT INTO deneme_musteri (musteri_id, ad, sehir, telefon)
SELECT g.musteri_id, g.ad, g.sehir, g.telefon
FROM   gelen_musteri g
ON DUPLICATE KEY UPDATE
       telefon = g.telefon;
test:
esit('Satır sayısı', (SELECT COUNT(*) FROM deneme_musteri), 19);
esit('Telefonu güncellenen müşteri', (SELECT COUNT(*) FROM deneme_musteri d JOIN gelen_musteri g ON g.musteri_id = d.musteri_id AND g.telefon = d.telefon), 3);
esit('Listede olmayan müşterilerin değişen telefonu', (SELECT COUNT(*) FROM deneme_musteri d JOIN musteri m ON m.musteri_id = d.musteri_id WHERE d.musteri_id NOT IN (3, 6) AND COALESCE(d.telefon, '-') <> COALESCE(m.telefon, '-')), 0);
yanlis: Yeni müşteri eklendi ama var olanların telefonu eski kaldı. `IGNORE` tekrarı atlar, güncellemez.
INSERT IGNORE INTO deneme_musteri SELECT * FROM gelen_musteri;
dogru: İki komutla da olur.
UPDATE deneme_musteri m JOIN gelen_musteri g ON g.musteri_id = m.musteri_id SET m.telefon = g.telefon; INSERT INTO deneme_musteri SELECT * FROM gelen_musteri g WHERE NOT EXISTS (SELECT 1 FROM deneme_musteri m WHERE m.musteri_id = g.musteri_id);
```

```alistirma 25.2 Özet tablo
`musteri_ozet` tablosunu güncel hale getir. Kargo göndermiş her müşteri için bir satır olsun: `musteri_id`, `kargo` (sayı), `toplam` (ücret toplamı). Tabloda bazı müşteriler eski sayılarla duruyor, bazıları hiç yok.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS musteri_ozet;
CREATE TABLE musteri_ozet (musteri_id int PRIMARY KEY, kargo int, toplam decimal(10,2));
INSERT INTO musteri_ozet VALUES (1, 2, 378), (2, 1, 184.5), (8, 4, 1000);
ipucu: Kaynak bir tablo olmak zorunda değil. Doğru sayıları veren gruplanmış bir sorgu yaz, sonucunu tabloya işle.
ipucu: `SELECT g.gonderen_id, g.kargo, g.toplam FROM (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam FROM gonderi GROUP BY gonderen_id) g`
cozum:
INSERT INTO musteri_ozet (musteri_id, kargo, toplam)
SELECT g.gonderen_id, g.kargo, g.toplam
FROM   (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam
        FROM   gonderi
        GROUP  BY gonderen_id) g
ON DUPLICATE KEY UPDATE
       kargo  = g.kargo,
       toplam = g.toplam;
aciklama: Gruplanmış sorguyu ayraç içine alıp ad vermezsen `ON DUPLICATE KEY UPDATE` kısmında `COUNT(*)` ve `SUM(ucret)` sonuçlarına ulaşamazsın.
test:
esit('Satır sayısı', (SELECT COUNT(*) FROM musteri_ozet), 14);
esit('Kargo sayılarının toplamı', (SELECT SUM(kargo) FROM musteri_ozet), 60);
esit('Toplamı tutmayan müşteri', (SELECT COUNT(*) FROM musteri_ozet o JOIN (SELECT gonderen_id, SUM(ucret) AS t FROM gonderi GROUP BY gonderen_id) g ON g.gonderen_id = o.musteri_id WHERE o.toplam <> g.t), 0);
yanlis: Var olanlar eski sayılarla kalmış, `ON DUPLICATE KEY UPDATE` kısmı eksik.
INSERT IGNORE INTO musteri_ozet (musteri_id, kargo, toplam) SELECT gonderen_id, COUNT(*), SUM(ucret) FROM gonderi GROUP BY gonderen_id;
dogru: Bütün sütunlar yeniden yazıldığı için burada `REPLACE` de aynı sonucu verir.
REPLACE INTO musteri_ozet (musteri_id, kargo, toplam) SELECT gonderen_id, COUNT(*), SUM(ucret) FROM gonderi GROUP BY gonderen_id;
```
