---
no: 25
ad: MERGE: varsa güncelle, yoksa ekle
kisim: 4
ozet: Dışarıdan gelen listeyi tabloya tek komutla işlemek.
---
Her sabah muhasebeden yeni bir tarife dosyası geliyor. İçinde değişen fiyatlar da var, yeni satırlar da. Yapılacak iş belli: **satır varsa güncelle, yoksa ekle.** Bunu önce `UPDATE`, sonra `INSERT` diye iki komutla da yaparsın. PostgreSQL'de tek komutluk iki yolu var: her yerde aynı olan `MERGE` ve PostgreSQL'e özgü, daha kısa `INSERT ... ON CONFLICT`.

Gelen dosya bu tabloda dursun:

```sql
CREATE TABLE yeni_tarife (
  hizmet   varchar(10),
  desi_alt integer,
  desi_ust integer,
  fiyat    numeric(8,2)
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
  VALUES (y.hizmet, y.desi_alt, y.desi_ust, y.fiyat)
=== İki tablo
isik: MERGE INTO tarife t || USING yeni_tarife y
`INTO` hedef: değişecek tablo. `USING` kaynak: gelen satırlar. Kaynak bir sorgu da olabilir.
--- yeni_tarife (gelen) [once]
SELECT 'y' || hizmet || desi_alt AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM yeni_tarife ORDER BY hizmet, desi_alt
--- tarife (hedef) [once]
SELECT 't' || hizmet || desi_alt AS "_k", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
=== ON eşleri bulur
isik: ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
Gelen her satır için "hedefte eşi var mı?" diye bakılır. Üçünün var, birinin yok.
--- Eşleşme [once]
SELECT 'y' || y.hizmet || y.desi_alt AS "_k", CASE WHEN t.hizmet IS NULL THEN 'yok' WHEN t.fiyat <> y.fiyat THEN 'isik' ELSE 'soluk' END AS "_t", y.hizmet, y.desi_alt, y.fiyat AS yeni_fiyat, t.fiyat AS eski_fiyat, CASE WHEN t.hizmet IS NULL THEN 'NOT MATCHED' ELSE 'MATCHED' END AS durum FROM yeni_tarife y LEFT JOIN tarife t ON t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt ORDER BY y.hizmet, y.desi_alt
=== Eşi olanlar güncellenir
isik: WHEN MATCHED AND t.fiyat <> y.fiyat THEN || UPDATE SET fiyat = y.fiyat
`AND` ile eklenen koşul sayesinde fiyatı zaten aynı olan satıra dokunulmaz. Gereksiz yazma olmaz.
--- tarife
SELECT 't' || hizmet || desi_alt AS "_k", CASE WHEN (hizmet, desi_alt) IN (('STANDART', 0), ('HIZLI', 0)) THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife WHERE NOT (hizmet = 'AYNI_GUN' AND desi_alt = 16) ORDER BY hizmet, desi_alt
=== Eşi olmayan eklenir
isik: WHEN NOT MATCHED THEN || INSERT (hizmet, desi_alt, desi_ust, fiyat) || VALUES (y.hizmet, y.desi_alt, y.desi_ust, y.fiyat)
Bir satır eklendi. PostgreSQL `MERGE 3` der: iki güncelleme, bir ekleme.
--- tarife
SELECT 't' || hizmet || desi_alt AS "_k", CASE WHEN hizmet = 'AYNI_GUN' AND desi_alt = 16 THEN 'tut' WHEN (hizmet, desi_alt) IN (('STANDART', 0), ('HIZLI', 0)) THEN 'isik' END AS "_t", hizmet, desi_alt, desi_ust, fiyat FROM tarife ORDER BY hizmet, desi_alt
```

## Bilmen gerekenler

- İki `WHEN` kısmından biri olmayabilir. Yalnızca güncelle ya da yalnızca eklenmeyenleri ekle.
- `SET`'in solunda sütun **takma adsız** yazılır: `SET fiyat = ...`, `SET t.fiyat = ...` değil.
- Birden çok `WHEN MATCHED AND koşul` yazabilirsin, ilk tutan çalışır. `THEN` arkasına `UPDATE` yerine `DELETE` ya da `DO NOTHING` de gelebilir.
- {17+} `WHEN NOT MATCHED BY SOURCE THEN DELETE`, gelen listede **olmayan** satırları hedeften siler. Listeyi birebir aynalamak için kullanılır, eksik bir liste gelirse bütün tabloyu boşaltır.
- {17+} Sonuna `RETURNING merge_action(), t.*` yazarsan hangi satıra ne yapıldığını görürsün.

```sql hata
MERGE INTO tarife t
USING (SELECT 'HIZLI' AS hizmet, 0 AS desi_alt, 150 AS fiyat
       UNION ALL
       SELECT 'HIZLI', 0, 160) y
ON    (t.hizmet = y.hizmet AND t.desi_alt = y.desi_alt)
WHEN MATCHED THEN UPDATE SET fiyat = y.fiyat;
```

Aynı hedef satıra iki kaynak satır denk geldi. Hangisinin kazanacağı belli olmadığı için PostgreSQL durdu. Kaynağı önce tekilleştir: [[17]]. bölümdeki `DISTINCT ON` ya da `ROW_NUMBER` kalıbıyla her anahtardan bir tane bırak.

> [!is] Aynı komutu iki kere çalıştırmak
> Gece işi yarıda kaldı, yeniden başlattın. `INSERT` olsa aynı satırları ikinci kez eklerdi. `MERGE` ise ikinci çalıştırmada hiçbir şeyi bozmaz: satırlar artık var, günceller geçer. Gece işleri bu yüzden `MERGE` ile yazılır.

## Kısa yol: INSERT ... ON CONFLICT

Aynı işi PostgreSQL'de çoğu kişi böyle yazar. "Eklemeyi dene, o anahtar zaten varsa şunu yap" demektir:

```sql
BEGIN;

INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('HIZLI',     0,  5, 149),
       ('AYNI_GUN', 16, 30, 450)
ON     CONFLICT (hizmet, desi_alt) DO UPDATE
SET    fiyat = excluded.fiyat
RETURNING hizmet, desi_alt, fiyat;

ROLLBACK;
```

- `excluded`, eklenmek istenip çakışan satırdır. `tarife.fiyat` eski değeri, `excluded.fiyat` gelen değeri verir.
- Ayraç içindeki sütunlarda `PRIMARY KEY` ya da `UNIQUE` **olmak zorunda**. PostgreSQL çakışmayı o kuraldan anlar. Yoksa hata alırsın:

```sql hata
INSERT INTO tarife (hizmet, desi_alt, desi_ust, fiyat)
VALUES ('HIZLI', 0, 5, 149)
ON     CONFLICT (hizmet) DO NOTHING;
```

| | `MERGE` | `INSERT ... ON CONFLICT` |
|---|---|---|
| Eşleştirme | İstediğin koşul | Yalnızca tekil anahtar |
| Silme | Yapar | Yapmaz |
| Aynı satırı iki kişi aynı anda eklerse | Biri "duplicate key" hatası alabilir | Hata vermez, ikincisi güncellemeye döner |
| Başka veritabanında | Oracle ve SQL Server'da da var | PostgreSQL'e özgü (SQLite de tanır) |

Tek satırlık "varsa güncelle, yoksa ekle" için, hele aynı anda çok kişi yazıyorsa, `ON CONFLICT` daha güvenli. Bir listeyi koşullu işlemek için `MERGE`.

```tahmin
Gelen listede olmayan ama hedefte duran satırlara `MERGE` ne yapar?
- Siler
- `NULL` yapar
* Hiç dokunmaz
> `MERGE` kaynaktan bakar: gelen her satır için hedefte eşini arar. Listeden **çıkarılmış** satırları silmek istiyorsan ayrıca `DELETE ... WHERE NOT EXISTS (...)` yazman gerekir.
```

```alistirma 25.1 Müşteri listesini işle
`gelen_musteri` tablosundaki satırları `deneme_musteri` tablosuna işle: numarası varsa yalnızca `telefon` değerini güncelle, yoksa satırı ekle.
tur: VERI
ipucu: Tek komut iki işi yapacak: numara varsa güncelle, yoksa ekle. İki tabloyu hangi sütun eşleştiriyor?
ipucu: `ON (m.musteri_id = g.musteri_id)`, ardından `WHEN MATCHED THEN UPDATE SET ...` ve `WHEN NOT MATCHED THEN INSERT (...) VALUES (...)`.
hazirlik:
DROP TABLE IF EXISTS deneme_musteri;
DROP TABLE IF EXISTS gelen_musteri;
CREATE TABLE deneme_musteri AS SELECT musteri_id, ad, sehir, telefon FROM musteri;
CREATE TABLE gelen_musteri AS
  SELECT musteri_id, ad, sehir, '0850 000 00 0' || musteri_id AS telefon FROM musteri WHERE musteri_id IN (3, 6)
  UNION ALL
  SELECT 19, 'Lale Sönmez', 'Bursa', '0850 000 00 19';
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
esit('Satır sayısı', say('SELECT COUNT(*) FROM deneme_musteri'), 19);
esit('Telefonu güncellenen müşteri', say('SELECT COUNT(*) FROM deneme_musteri d JOIN gelen_musteri g ON g.musteri_id = d.musteri_id AND g.telefon = d.telefon'), 3);
esit('Listede olmayan müşterilerin değişen telefonu', say('SELECT COUNT(*) FROM deneme_musteri d JOIN musteri m ON m.musteri_id = d.musteri_id WHERE d.musteri_id NOT IN (3, 6) AND COALESCE(d.telefon, ''-'') <> COALESCE(m.telefon, ''-'')'), 0);
yanlis: Hepsi eklenmiş, var olanlar iki kere duruyor.
INSERT INTO deneme_musteri SELECT * FROM gelen_musteri;
```

```alistirma 25.2 Özet tablo
`musteri_ozet` tablosunu güncel hale getir. Kargo göndermiş her müşteri için bir satır olsun: `musteri_id`, `kargo` (sayı), `toplam` (ücret toplamı). Tabloda bazı müşteriler eski sayılarla duruyor, bazıları hiç yok.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS musteri_ozet;
CREATE TABLE musteri_ozet (musteri_id integer PRIMARY KEY, kargo integer, toplam numeric);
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
aciklama: `musteri_id` birincil anahtar olduğu için `INSERT INTO musteri_ozet SELECT ... ON CONFLICT (musteri_id) DO UPDATE SET ...` de olur.
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM musteri_ozet'), 14);
esit('Kargo sayılarının toplamı', say('SELECT SUM(kargo) FROM musteri_ozet'), 60);
esit('Toplamı tutmayan müşteri', say('SELECT COUNT(*) FROM musteri_ozet o JOIN (SELECT gonderen_id, SUM(ucret) AS t FROM gonderi GROUP BY gonderen_id) g ON g.gonderen_id = o.musteri_id WHERE o.toplam <> g.t'), 0);
yanlis: Var olanlar eski sayılarla kalmış, `WHEN MATCHED` kısmı eksik.
MERGE INTO musteri_ozet o USING (SELECT gonderen_id, COUNT(*) AS kargo, SUM(ucret) AS toplam FROM gonderi GROUP BY gonderen_id) g ON (o.musteri_id = g.gonderen_id) WHEN NOT MATCHED THEN INSERT (musteri_id, kargo, toplam) VALUES (g.gonderen_id, g.kargo, g.toplam);
dogru: `ON CONFLICT` ile aynı iş.
INSERT INTO musteri_ozet (musteri_id, kargo, toplam) SELECT gonderen_id, COUNT(*), SUM(ucret) FROM gonderi GROUP BY gonderen_id ON CONFLICT (musteri_id) DO UPDATE SET kargo = excluded.kargo, toplam = excluded.toplam;
```
