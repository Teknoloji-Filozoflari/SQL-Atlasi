---
no: 25
ad: MERGE: varsa güncelle, yoksa ekle
kisim: 4
ozet: Dışarıdan gelen listeyi tabloya tek komutla işlemek, ara veriyi geçici tabloda tutmak.
---
Her sabah muhasebeden yeni bir tarife dosyası geliyor. İçinde değişen fiyatlar da var, yeni satırlar da. Yapılacak iş belli: **satır varsa güncelle, yoksa ekle.** Bunu önce `UPDATE`, sonra `INSERT` diye iki komutla da yaparsın. `MERGE` ikisini tek komutta yapar.

Gelen dosya bu tabloda dursun:

```sql
CREATE TABLE yeni_tarife (
  hizmet   nvarchar(10),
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
MERGE INTO tarife t
USING yeni_tarife y
ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
WHEN MATCHED AND t.fiyat <> y.fiyat THEN
  UPDATE SET fiyat = y.fiyat
WHEN NOT MATCHED THEN
  INSERT (hizmet, desi_alt, desi_ust, fiyat)
  VALUES (y.hizmet, y.desi_alt, y.desi_ust, y.fiyat);
=== İki tablo
isik: MERGE INTO tarife t || USING yeni_tarife y
`INTO` hedef: değişecek tablo. `USING` kaynak: gelen satırlar. Kaynak bir sorgu da olabilir.
--- yeni_tarife (gelen) [once]
SELECT CONCAT('y', hizmet, desi_alt) AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM yeni_tarife ORDER BY hizmet, desi_alt
--- tarife (hedef) [once]
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
=== ON eşleri bulur
isik: ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
Gelen her satır için "hedefte eşi var mı?" diye bakılır. Üçünün var, birinin yok.
--- Eşleşme [once]
SELECT CONCAT('y', y.hizmet, y.desi_alt) AS "_k", CASE WHEN t.hizmet IS NULL THEN 'yok' WHEN t.fiyat <> y.fiyat THEN 'isik' ELSE 'soluk' END AS "_t", y.hizmet, y.desi_alt, y.fiyat AS yeni_fiyat, t.fiyat AS eski_fiyat, CASE WHEN t.hizmet IS NULL THEN 'NOT MATCHED' ELSE 'MATCHED' END AS durum FROM yeni_tarife y LEFT JOIN tarife t ON t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt ORDER BY y.hizmet, y.desi_alt
=== Eşi olanlar güncellenir
isik: WHEN MATCHED AND t.fiyat <> y.fiyat THEN || UPDATE SET fiyat = y.fiyat
`AND` ile eklenen koşul sayesinde fiyatı zaten aynı olan satıra dokunulmaz. Gereksiz yazma olmaz.
--- tarife
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", CASE WHEN hizmet IN ('STANDART', 'HIZLI') AND desi_alt = 0 THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife WHERE NOT (hizmet = 'AYNI_GUN' AND desi_alt = 16) ORDER BY hizmet, desi_alt
=== Eşi olmayan eklenir
isik: WHEN NOT MATCHED THEN || INSERT (hizmet, desi_alt, desi_ust, fiyat) || VALUES (y.hizmet, y.desi_alt, y.desi_ust, y.fiyat)
Bir satır eklendi. Toplam 3 satır etkilendi: iki güncelleme, bir ekleme.
--- tarife
SELECT CONCAT('t', hizmet, desi_alt) AS "_k", CASE WHEN hizmet = 'AYNI_GUN' AND desi_alt = 16 THEN 'tut' WHEN hizmet IN ('STANDART', 'HIZLI') AND desi_alt = 0 THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
```

## Bilmen gerekenler

- `MERGE` sondaki `;` olmadan **çalışmaz**. SQL Server'da noktalı virgülün zorunlu olduğu ender yerlerden biri.
- İki `WHEN` kısmından biri olmayabilir. Yalnızca güncelle ya da yalnızca eklenmeyenleri ekle.
- `WHEN MATCHED` en çok iki kere yazılır: birine `AND koşul` koyar, birinde `UPDATE`, ötekinde `DELETE` yaparsın.
- `WHEN NOT MATCHED BY SOURCE THEN DELETE`, gelen listede **olmayan** satırları hedeften siler. Listeyi birebir aynalamak için kullanılır, eksik bir liste gelirse bütün tabloyu boşaltır.

Hangi satıra ne yapıldığını `OUTPUT` söyler. `$action` sütunu `INSERT`, `UPDATE` ya da `DELETE` yazar:

```sql
BEGIN TRANSACTION;

MERGE INTO tarife t
USING (VALUES ('HIZLI', 0, 5, 149), ('EKONOMIK', 0, 5, 80)) y (hizmet, desi_alt, desi_ust, fiyat)
ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
WHEN MATCHED THEN
  UPDATE SET fiyat = y.fiyat
WHEN NOT MATCHED THEN
  INSERT (hizmet, desi_alt, desi_ust, fiyat)
  VALUES (y.hizmet, y.desi_alt, y.desi_ust, y.fiyat)
OUTPUT $action AS islem, inserted.hizmet, deleted.fiyat AS eski, inserted.fiyat AS yeni;

ROLLBACK;
```

Kaynakta aynı anahtar iki kere geçerse komut durur:

```sql hata
MERGE INTO tarife t
USING (VALUES ('HIZLI', 0, 150), ('HIZLI', 0, 160)) y (hizmet, desi_alt, fiyat)
ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
WHEN MATCHED THEN UPDATE SET fiyat = y.fiyat;
```

Aynı hedef satıra iki kaynak satır denk geldi. Hangisinin kazanacağı belli olmadığı için SQL Server durdu. Kaynağı önce tekilleştir: [[17]]. bölümdeki `ROW_NUMBER` kalıbıyla her anahtardan bir tane bırak.

> [!is] Aynı komutu iki kere çalıştırmak
> Gece işi yarıda kaldı, yeniden başlattın. `INSERT` olsa aynı satırları ikinci kez eklerdi. `MERGE` ise ikinci çalıştırmada hiçbir şeyi bozmaz: satırlar artık var, günceller geçer.

## Tek satır için: önce güncelle, olmazsa ekle

Bir program tek bir satır gönderiyorsa çoğu ekip `MERGE` yerine iki komut yazar. `@@ROWCOUNT`, az önceki komutun kaç satıra dokunduğunu söyler:

```sql
BEGIN TRANSACTION;

UPDATE tarife WITH (UPDLOCK, SERIALIZABLE)
SET    fiyat = 149
WHERE  hizmet = 'HIZLI'
AND    desi_alt = 0;

IF @@ROWCOUNT = 0
  INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
  VALUES ('HIZLI', 0, 5, 149);

ROLLBACK;
```

`WITH (UPDLOCK, SERIALIZABLE)` neden var? İki kişi aynı yeni satırı aynı anda gönderirse ikisi de "yok" görür, ikisi de eklemeye kalkar ve biri birincil anahtar hatası alır. Bu söz satır daha yokken bile yerini tutar, ikinci kişi bekler. `MERGE` de aynı tuzağa düşer, orada `MERGE INTO tarife WITH (HOLDLOCK) t` yazılır. Kilitlerin ayrıntısı [[26]]. bölümde.

## Ara veriyi nereye koyarsın? #geçici tablo

Gelen listeyi temizleyip işlemek için birkaç adım gerekiyorsa her adımın sonucunu bir yerde tutman gerekir. Adı `#` ile başlayan tablo yalnızca **senin bağlantında** görünür ve bağlantı kapanınca kendiliğinden silinir:

```sql
SELECT hizmet, desi_alt, MIN(fiyat) AS fiyat
INTO   #temiz
FROM   yeni_tarife
GROUP  BY hizmet, desi_alt;

SELECT t.hizmet, t.desi_alt, t.fiyat AS simdiki, z.fiyat AS gelen
FROM   #temiz z
JOIN   tarife t ON t.hizmet = z.hizmet AND t.desi_alt = z.desi_alt
ORDER  BY t.hizmet, t.desi_alt;

DROP TABLE #temiz;
```

İş yerindeki SQL Server kodlarında bunu çok göreceksin: uzun bir sorgu yerine üç dört `SELECT ... INTO #ad` ve en sonda bir birleştirme. Bildiğin tablodur, index de alır.

| | Ne kadar yaşar? | Ne zaman? |
|---|---|---|
| `WITH ad AS (...)` | Tek komut | Sorguyu okunur kılmak |
| `#ad` | Bağlantı kapanana kadar | Ara sonucu birkaç kere kullanmak |
| `DECLARE @ad TABLE (...)` | Birlikte çalıştırılan komutlar | Birkaç satırlık küçük liste |

```tahmin
Gelen listede olmayan ama hedefte duran satırlara, bu bölümdeki ilk `MERGE` ne yapar?
- Siler
- `NULL` yapar
* Hiç dokunmaz
> `MERGE` sen istemedikçe kaynaktan bakar: gelen her satır için hedefte eşini arar. Listeden **çıkarılmış** satırları silmesi için `WHEN NOT MATCHED BY SOURCE THEN DELETE` yazman gerekir.
```

```alistirma 25.1 Müşteri listesini işle
`gelen_musteri` tablosundaki satırları `deneme_musteri` tablosuna işle: numarası varsa yalnızca `telefon` değerini güncelle, yoksa satırı ekle.
tur: VERI
ipucu: Tek komut iki işi yapacak: numara varsa güncelle, yoksa ekle. İki tabloyu hangi sütun eşleştiriyor?
ipucu: `ON (m.musteri_id = g.musteri_id)`, ardından `WHEN MATCHED THEN UPDATE SET ...` ve `WHEN NOT MATCHED THEN INSERT (...) VALUES (...)`. Sondaki `;` unutulmasın.
hazirlik:
DROP TABLE IF EXISTS deneme_musteri;
DROP TABLE IF EXISTS gelen_musteri;
SELECT musteri_id, ad, sehir, telefon INTO deneme_musteri FROM musteri;
SELECT musteri_id, ad, sehir, CAST(CONCAT('0850 000 00 0', musteri_id) AS nvarchar(20)) AS telefon INTO gelen_musteri FROM musteri WHERE musteri_id IN (3, 6);
INSERT INTO gelen_musteri VALUES (19, 'Lale Sönmez', 'Bursa', '0850 000 00 19');
baslangic:
MERGE INTO deneme_musteri m
USING gelen_musteri g
ON    ( )
...
;
cozum:
MERGE INTO deneme_musteri m
USING gelen_musteri g
ON    (m.musteri_id = g.musteri_id)
WHEN MATCHED THEN
  UPDATE SET telefon = g.telefon
WHEN NOT MATCHED THEN
  INSERT (musteri_id, ad, sehir, telefon)
  VALUES (g.musteri_id, g.ad, g.sehir, g.telefon);
test:
esit('Satır sayısı', (SELECT COUNT(*) FROM deneme_musteri), 19);
esit('Telefonu güncellenen müşteri', (SELECT COUNT(*) FROM deneme_musteri d JOIN gelen_musteri g ON g.musteri_id = d.musteri_id AND g.telefon = d.telefon), 3);
esit('Listede olmayan müşterilerin değişen telefonu', (SELECT COUNT(*) FROM deneme_musteri d JOIN musteri m ON m.musteri_id = d.musteri_id WHERE d.musteri_id NOT IN (3, 6) AND COALESCE(d.telefon, '-') <> COALESCE(m.telefon, '-')), 0);
yanlis: Hepsi eklenmiş, var olanlar iki kere duruyor.
INSERT INTO deneme_musteri SELECT * FROM gelen_musteri;
```

```alistirma 25.2 Özet tablo
`musteri_ozet` tablosunu güncel hale getir. Kargo göndermiş her müşteri için bir satır olsun: `musteri_id`, `kargo` (sayı), `toplam` (ücret toplamı). Tabloda bazı müşteriler eski sayılarla duruyor, bazıları hiç yok.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS musteri_ozet;
CREATE TABLE musteri_ozet (musteri_id int PRIMARY KEY, kargo int, toplam decimal(10,2));
INSERT INTO musteri_ozet VALUES (1, 2, 378), (2, 1, 184.5), (8, 4, 1000);
ipucu: Kaynak bir tablo olmak zorunda değil. Doğru sayıları veren gruplanmış bir sorgu yaz, `MERGE` onu tabloya işlesin.
ipucu: `USING (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam FROM gonderi GROUP BY gonderen_id) g`
cozum:
MERGE INTO musteri_ozet o
USING (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam
       FROM   gonderi
       GROUP  BY gonderen_id) g
ON    (o.musteri_id = g.gonderen_id)
WHEN MATCHED THEN
  UPDATE SET kargo = g.kargo, toplam = g.toplam
WHEN NOT MATCHED THEN
  INSERT (musteri_id, kargo, toplam)
  VALUES (g.gonderen_id, g.kargo, g.toplam);
test:
esit('Satır sayısı', (SELECT COUNT(*) FROM musteri_ozet), 14);
esit('Kargo sayılarının toplamı', (SELECT SUM(kargo) FROM musteri_ozet), 60);
esit('Toplamı tutmayan müşteri', (SELECT COUNT(*) FROM musteri_ozet o JOIN (SELECT gonderen_id, SUM(ucret) AS t FROM gonderi GROUP BY gonderen_id) g ON g.gonderen_id = o.musteri_id WHERE o.toplam <> g.t), 0);
yanlis: Var olanlar eski sayılarla kalmış, `WHEN MATCHED` kısmı eksik.
MERGE INTO musteri_ozet o USING (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam FROM gonderi GROUP BY gonderen_id) g ON (o.musteri_id = g.gonderen_id) WHEN NOT MATCHED THEN INSERT (musteri_id, kargo, toplam) VALUES (g.gonderen_id, g.kargo, g.toplam);
dogru: Boşaltıp yeniden doldurmak da aynı sonucu verir.
TRUNCATE TABLE musteri_ozet; INSERT INTO musteri_ozet (musteri_id, kargo, toplam) SELECT gonderen_id, COUNT(*), SUM(ucret) FROM gonderi GROUP BY gonderen_id;
```
