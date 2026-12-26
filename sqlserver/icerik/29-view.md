---
no: 29
ad: View ve indexed view
kisim: 4
ozet: Uzun sorguya bir ad vermek, sonucunu saklamak, başka şemadaki tabloya kısa yoldan ulaşmak.
---
İş yerinde bir ekranın arkasında altmış satırlık bir sorgu bulursun. Başka bir raporda aynı sorgunun hafif değişmiş hali vardır. Üçüncüsünde yine o. Biri düzeltilir, öteki ikisi eski kalır. Çözüm sorguya **ad vermek**.

## View: adı olan sorgu

```sql
CREATE OR ALTER VIEW v_gonderi AS
SELECT g.gonderi_id,
       g.takip_no,
       m.ad      AS gonderen,
       m.tip     AS musteri_tipi,
       cs.ad     AS cikis_sube,
       vs.ad     AS varis_sube,
       g.durum,
       g.ucret,
       g.kabul_tarihi,
       CASE
         WHEN g.teslim_tarihi IS NULL               THEN 'BEKLIYOR'
         WHEN CAST(g.teslim_tarihi AS date) > g.soz_tarihi  THEN 'GEC'
         ELSE 'ZAMANINDA'
       END       AS sonuc
FROM   gonderi g
JOIN   musteri m  ON m.musteri_id = g.gonderen_id
JOIN   sube    cs ON cs.sube_id = g.cikis_sube_id
JOIN   sube    vs ON vs.sube_id = g.varis_sube_id;
```

Artık tabloymuş gibi kullanırsın:

```sql
SELECT cikis_sube, COUNT(*) AS gec_kalan
FROM   v_gonderi
WHERE  sonuc = 'GEC'
GROUP  BY cikis_sube
ORDER  BY gec_kalan DESC, cikis_sube;
```

View **veri tutmaz**. İçinde yalnızca sorgunun metni vardır, her çağırdığında yeniden çalışır. Tablodaki satır değişirse view de değişmiş görünür.

```cizim View ile indexed view
boyut: 760 250
kutu: s1 20 90 150 | Sen | SELECT ...
kutu: v 250 20 200 k1 | View | yalnızca sorgu metni
kutu: m 250 160 200 k3 | Indexed view | sorgu + sonucu
kutu: t 560 90 170 bos | Tablolar | gonderi, musteri…
ok: s1 v
ok: s1 m
ok: v t duz | her seferinde okur
ok: t m kesik | değişince günceller
```

### View'ı değiştirmek

`CREATE OR ALTER VIEW` hem kurar hem değiştirir. Sütun ekler, çıkarır, sırasını değiştirirsin, SQL Server karışmaz. View'a verilmiş yetkiler de yerinde kalır. Eski kodda göreceğin `DROP VIEW` ve ardından `CREATE VIEW` yetkileri siler.

Rahatlığın öteki yüzü: SQL Server view'ın altındaki tabloyu da **korumaz**. Sütunu silersin, komut geçer, view ilk çağrıldığında patlar:

```sql
SELECT calisan_id, ad, gorev, maas INTO calisan_kopya FROM calisan;
```

```sql
CREATE OR ALTER VIEW v_kopya AS
SELECT ad, gorev FROM calisan_kopya;
```

```sql
ALTER TABLE calisan_kopya DROP COLUMN gorev;
```

```sql hata
SELECT * FROM v_kopya;
```

Bunu istemiyorsan view'ı `WITH SCHEMABINDING` ile tabloya **bağlarsın**. O zaman tablolar şema adıyla (`dbo.`) yazılır:

```sql
CREATE OR ALTER VIEW v_kopya WITH SCHEMABINDING AS
SELECT ad, maas FROM dbo.calisan_kopya;
```

```sql hata
ALTER TABLE calisan_kopya DROP COLUMN maas;
```

> [!dikkat] View'daki yıldız donar
> `SELECT *` view kurulduğu andaki sütunlara açılıp öyle saklanır. Tabloya sonradan eklenen sütun view'da görünmez. Daha kötüsü, bir sütun silinip başkası eklenirse değerler **yanlış adın altında** görünebilir. `EXEC sp_refreshview 'v_kopya'` view'ı tazeler, en iyisi yıldız yazmamak.

### View'dan güncellemek

Basit view'lardan `UPDATE` yapabilirsin: içinde `GROUP BY`, `DISTINCT`, `TOP` yok. View içindeki `WHERE`'e aykırı satır üretmeyi engellemek için `WITH CHECK OPTION` eklersin:

```sql
CREATE OR ALTER VIEW v_kurye AS
SELECT calisan_id, ad, soyad, gorev, sube_id
FROM   calisan
WHERE  gorev = 'Kurye'
WITH CHECK OPTION;
```

```sql hata
UPDATE v_kurye
SET    gorev = 'Şube Müdürü'
WHERE  calisan_id = 111;
```

Maaş sütununu view'a koymadık. Birine tablonun değil, yalnızca view'ın yetkisini verirsen (`GRANT SELECT ON v_kurye TO ...`) maaşları göremez. View'ın ikinci büyük işi budur.

Birden çok tabloyu birleştiren view'dan da güncelleme yapılır, yeter ki tek komut **tek tablonun** sütunlarına dokunsun. Hesaplanan sütuna ise yazamazsın:

```sql
BEGIN TRANSACTION;

UPDATE v_gonderi SET ucret = 0 WHERE gonderi_id = 1001;

SELECT gonderi_id, ucret FROM gonderi WHERE gonderi_id = 1001;

ROLLBACK;
```

```sql hata
UPDATE v_gonderi SET sonuc = 'GEC' WHERE gonderi_id = 1001;
```

> [!dikkat] View üstüne view üstüne view
> Her katman ayrı ayrı masum görünür, sonunda tek satır sormak için on tablo okunur. Yavaş bir sorgunun içinde view varsa önce içini aç bak: `EXEC sp_helptext 'v_gonderi'`.

View'ın içine `ORDER BY` yazamazsın:

```sql hata
CREATE OR ALTER VIEW v_sirali AS
SELECT ad, maas FROM calisan
ORDER  BY maas DESC;
```

İş yerinde bunu aşmak için yazılmış `SELECT TOP (100) PERCENT ... ORDER BY` göreceksin. Hata gider ama **sıra gelmez**, SQL Server ikisini birden atar. Sıralamayı her zaman en dıştaki sorguda iste.

## Indexed view: sonucu saklamak

Aylık ciro raporu yirmi saniye sürüyor ve günde yüz kişi açıyor. O zaman sonucu sakla. SQL Server'da bunun yolu, view'ın üstüne bir **tekil clustered index** kurmaktır. Index kurulunca sonuç diske yazılır:

```sql
CREATE OR ALTER VIEW v_sube_ciro WITH SCHEMABINDING AS
SELECT cikis_sube_id AS sube_id,
       COUNT_BIG(*)  AS kargo,
       SUM(ucret)    AS ciro
FROM   dbo.gonderi
GROUP  BY cikis_sube_id;
```

```sql
CREATE UNIQUE CLUSTERED INDEX v_sube_ciro_ix ON v_sube_ciro (sube_id);
```

Kaynak tablo değişince ne olur?

```sql
BEGIN TRANSACTION;

UPDATE gonderi SET ucret = ucret + 100 WHERE gonderi_id = 1001;

SELECT (SELECT SUM(ciro)  FROM v_sube_ciro WITH (NOEXPAND)) AS saklanan,
       (SELECT SUM(ucret) FROM gonderi)                     AS gercek;

ROLLBACK;
```

İkisi aynı. SQL Server saklanan sonucu, tabloyu değiştiren komutun **içinde** günceller. Yenileme komutu yok, eskime de yok. `NOEXPAND` "view'ın metnini açma, saklanan sonucu oku" demek, yazmazsan bazı sürümlerde tabloya gidebilir.

Bedeli: her `INSERT` ve `UPDATE` biraz yavaşlar. Kuralları da sıkıdır:

- `WITH SCHEMABINDING` ve `dbo.gonderi` gibi iki parçalı adlar gerekir.
- `GROUP BY` varsa `COUNT_BIG(*)` olmak zorundadır. `AVG`, `MIN`, `MAX`, `LEFT JOIN`, `UNION`, alt sorgu ve `DISTINCT` yasaktır.
- `SUM` içindeki sütun boş olabilen bir sütunsa kurulmaz, `SUM(ISNULL(ucret, 0))` yazılır.

> [!bilgi] Eski kalsa da olur diyorsan
> Oracle ve PostgreSQL'deki **materialized view** sonucu saklar ve sen isteyince yeniler. SQL Server'da karşılığı yok. Kurallara sığmayan bir raporu her gece `TRUNCATE` ve `INSERT ... SELECT` ile bir tabloya yazarsın, zamanlayıcısı **SQL Server Agent**'tır (Express'te yoktur).

## Başka şemadaki tablo ve SYNONYM

Bir adın tamamı dört parçadır: `sunucu.veritabani.sema.tablo`. Bizim tablolar `dbo` şemasında durur. Şema yazmadığında SQL Server önce senin varsayılan şemana, sonra `dbo`'ya bakar:

```sql
SELECT SCHEMA_NAME() AS varsayilan_sema, DB_NAME() AS veritabani;
```

Aynı sunucudaki **başka veritabanına** da doğrudan ulaşırsın: `muhasebe.dbo.fatura`. Oracle'da ve PostgreSQL'de bu kadar kolay değildir. Uzun ada kısa bir ad takmak için `SYNONYM`:

```sql
CREATE SYNONYM kargolar FOR atlas.dbo.gonderi;

SELECT COUNT(*) AS adet FROM kargolar;
```

Tablo başka veritabanına taşınırsa yalnızca synonym'i değiştirirsin, sorgular aynı kalır.

> [!is] "Invalid object name"
> Tablo listede duruyor ama sorgu bulamıyorsa üç şeye bak: doğru **veritabanında** mısın (`DB_NAME()`, en sık sebep budur: yeni pencere `master`'da açılmıştır), tablo başka bir şemada mı, adı doğru mu yazdın.

```tahmin
`v_gonderi` view'ını oluşturduktan sonra `gonderi` tablosuna 100 satır eklendi. `SELECT COUNT(*) FROM v_gonderi` ne der?
- Eski sayıyı, view kurulduğu andaki hali tutar
* Yeni satırları da sayar
- View bozulur, yeniden oluşturmak gerekir
> View sonuç saklamaz. Her çağrıldığında alttaki sorgu yeniden çalışır. SQL Server'da **indexed** view bile eski kalmaz, tabloyla aynı anda güncellenir.
```

```alistirma 29.1 Borçlu müşteriler
`v_borclu` adında bir view kur: `musteri_id`, `ad` ve `borc`. Borç, müşterinin kargolarının toplam ücretinden ödenen toplamı çıkarınca kalandır. Yalnızca borcu 0'dan büyük olanlar gelsin.
tur: NESNE
nesne: v_borclu
ipucu: Bir kargonun iki ödemesi olabilir. Doğrudan birleştirirsen ücreti iki kere sayılır, o yüzden önce ödemeleri kargo başına tek satıra indir.
ipucu: `LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id) o`, borç `SUM(g.ucret - COALESCE(o.odenen, 0))`, sonda `HAVING ... > 0`.
baslangic:
CREATE OR ALTER VIEW v_borclu AS
SELECT ...
;
cozum:
CREATE OR ALTER VIEW v_borclu AS
SELECT m.musteri_id, m.ad,
       SUM(g.ucret - COALESCE(o.odenen, 0)) AS borc
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen
           FROM   odeme
           GROUP  BY gonderi_id) o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad
HAVING SUM(g.ucret - COALESCE(o.odenen, 0)) > 0;
test:
esit('Toplam borç', (SELECT SUM(borc) FROM v_borclu), (SELECT (SELECT SUM(ucret) FROM gonderi) - (SELECT SUM(tutar) FROM odeme)));
---
esit('Borcu 0 olan müşteri gelmemeli', (SELECT COUNT(*) FROM v_borclu WHERE borc <= 0), 0);
---
INSERT INTO gonderi (gonderi_id, takip_no, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, hizmet, agirlik, desi, durum, kabul_tarihi, soz_tarihi, ucret)
  SELECT 9400 + n.n, CONCAT('LK269400', n.n), m.musteri_id, 'Deneme', 4, 6, 'STANDART', 10, 10, 'YOLDA', '2026-03-20', '2026-03-27', 140
  FROM   (SELECT TOP (1) musteri_id FROM musteri WHERE musteri_id NOT IN (SELECT gonderen_id FROM gonderi) ORDER BY musteri_id) m CROSS JOIN (VALUES (1), (2)) n (n);
INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9400, 9401, 'KART', 279.5, '2026-03-20');
esit('Borcu 50 kuruş kalan müşteri de gelmeli', (SELECT borc FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)), 0.5);
UPDATE odeme SET tutar = 280 WHERE odeme_id = 9400;
esit('Borcu tam kapanan müşteri gelmemeli', (SELECT COUNT(*) FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)), 0);
---
esit('Bir müşteri bir kere gelmeli', (SELECT COUNT(*) - COUNT(DISTINCT musteri_id) FROM v_borclu), 0);
yanlis: Ödemeler doğrudan birleştirilmiş, iki ödemesi olan kargonun ücreti iki kere sayılmış.
CREATE OR ALTER VIEW v_borclu AS SELECT m.musteri_id, m.ad, SUM(g.ucret) - COALESCE(SUM(o.tutar), 0) AS borc FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad HAVING SUM(g.ucret) - COALESCE(SUM(o.tutar), 0) > 0;
yanlis: Hiç ödeme yapılmamış kargolar hesaba girmiyor. `NULL` ile çıkarma `NULL` verir, `COALESCE(..., 0)` gerekir.
CREATE OR ALTER VIEW v_borclu AS SELECT m.musteri_id, m.ad, SUM(g.ucret - o.odenen) AS borc FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id) o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad HAVING SUM(g.ucret - o.odenen) > 0;
```

```alistirma 29.2 Maaşı gizle
İnsan kaynakları dışındakiler için `v_rehber` adında bir view kur: `ad_soyad` (ad, boşluk, soyad), `gorev`, `sube` (şubenin adı). Ayrılmış çalışanlar görünmesin, maaş da görünmesin.
tur: NESNE
nesne: v_rehber
ipucu: Sorguyu önce tek başına yaz: iki tablo, bir koşul. Doğru sonucu görünce başına view'ı kuran satırı ekle.
ipucu: Başı `CREATE OR ALTER VIEW v_rehber AS`, koşul `WHERE c.ayrilis IS NULL`.
cozum:
CREATE OR ALTER VIEW v_rehber AS
SELECT c.ad + ' ' + c.soyad AS ad_soyad,
       c.gorev,
       s.ad AS sube
FROM   calisan c
JOIN   sube s ON s.sube_id = c.sube_id
WHERE  c.ayrilis IS NULL;
test:
esit('Kişi sayısı', (SELECT COUNT(*) FROM v_rehber), 25);
---
esit('Murat Tez satırı', (SELECT COUNT(*) FROM v_rehber WHERE ad_soyad = 'Murat Tez' AND gorev = 'Kurye' AND sube = 'Kadıköy'), 1);
---
esit('Sütun sayısı', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'v_rehber'), 3);
yanlis: Ayrılmış çalışan da görünüyor.
CREATE OR ALTER VIEW v_rehber AS SELECT c.ad + ' ' + c.soyad AS ad_soyad, c.gorev, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id;
yanlis: Maaş da gelmiş. Gizlemek istediğin tam olarak oydu.
CREATE OR ALTER VIEW v_rehber AS SELECT c.ad + ' ' + c.soyad AS ad_soyad, c.gorev, s.ad AS sube, c.maas FROM calisan c JOIN sube s ON s.sube_id = c.sube_id WHERE c.ayrilis IS NULL;
```
