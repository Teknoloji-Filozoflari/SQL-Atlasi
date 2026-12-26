---
no: 29
ad: View ve özet tablo
kisim: 4
ozet: Uzun sorguya bir ad vermek, sonucunu saklamak, başka şemadaki tabloya kısa yoldan ulaşmak.
---
İş yerinde bir ekranın arkasında altmış satırlık bir sorgu bulursun. Başka bir raporda aynı sorgunun hafif değişmiş hali vardır. Üçüncüsünde yine o. Biri düzeltilir, öteki ikisi eski kalır. Çözüm sorguya **ad vermek**.

## View: adı olan sorgu

```sql
CREATE OR REPLACE VIEW v_gonderi AS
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
         WHEN DATE(g.teslim_tarihi) > g.soz_tarihi  THEN 'GEC'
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

```cizim View ile özet tablo
boyut: 760 250
kutu: s1 20 90 150 | Sen | SELECT ...
kutu: v 250 20 200 k1 | View | yalnızca sorgu metni
kutu: m 250 160 200 k3 | Özet tablo | sorgunun sonucu
kutu: t 560 90 170 bos | Tablolar | gonderi, musteri…
ok: s1 v
ok: s1 m
ok: v t duz | her seferinde okur
ok: m t kesik | yenilenince okur
```

### View'ı değiştirmek

`CREATE OR REPLACE VIEW` eskisinin yerine yenisini koyar. Sütun ekleyebilir, çıkarabilir, adını değiştirebilirsin, MySQL itiraz etmez. Kullanan ekranlar bozulur mu, onu sen düşüneceksin.

Alttaki tabloyu değiştirirken de uyarmaz. View'ın kullandığı bir sütunu silersen hata o anda değil, **view bir sonraki kullanıldığında** çıkar:

```sql
CREATE TABLE zam_listesi AS
SELECT calisan_id, ad, maas FROM calisan WHERE gorev = 'Kurye';

CREATE VIEW v_zam AS
SELECT ad, maas FROM zam_listesi;

ALTER TABLE zam_listesi DROP COLUMN maas;
```

```sql hata
SELECT * FROM v_zam;
```

Oracle da böyledir, PostgreSQL ise sütunu sildirmez. Tabloya dokunmadan önce hangi view'ların onu kullandığına bak, nasıl bakılacağı [[30]]. bölümde.

### View'dan güncellemek

Basit view'lardan `UPDATE` yapabilirsin: tek tablodan geliyor, içinde `GROUP BY`, `DISTINCT`, `LIMIT` yok. View içindeki `WHERE`'e aykırı satır üretmeyi engellemek için `WITH CHECK OPTION` eklersin:

```sql
CREATE OR REPLACE VIEW v_kurye AS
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

Birden çok tabloyu birleştiren view'da da `UPDATE` yapabilirsin, yeter ki değiştirdiğin sütunlar **tek** tablodan gelsin. Hesaplanan sütun ise değişmez, çünkü yazılacağı bir yer yoktur:

```sql hata
UPDATE v_gonderi SET sonuc = 'ZAMANINDA' WHERE gonderi_id = 1001;
```

Oracle'daki `WITH READ ONLY` MySQL'de yok. Bir view'ı salt okunur yapmak istersen kullanıcıya yalnızca `SELECT` yetkisi verirsin.

> [!dikkat] View üstüne view üstüne view
> Her katman ayrı ayrı masum görünür, sonunda tek satır sormak için on tablo okunur. Yavaş bir sorgunun içinde view varsa önce içini aç bak: `SHOW CREATE VIEW v_gonderi`.

> [!is] "The user specified as a definer does not exist"
> View, onu **kuranın** yetkisiyle çalışır. Başka sunucudan taşınan bir view, orada kuran kullanıcı burada olmadığı için bu hatayı verir. View'ı kendi kullanıcınla yeniden kurunca düzelir.

> [!is] View içindeki ORDER BY
> View'ın içine `ORDER BY` yazma. Dışarıdaki sorgu onu dikkate almak zorunda değildir. Sıralamayı her zaman **en dıştaki** sorguda iste.

## Özet tablo: sonucu saklamak

Aylık ciro raporu yirmi saniye sürüyor ve günde yüz kişi açıyor. Sonuç gün içinde değişmese de olur. O zaman sonucu sakla. Oracle ve PostgreSQL'de bunun adı **materialized view**, yenilemeyi onlar yapar. MySQL'de yok, aynı işi sıradan bir tablo görür:

```sql
CREATE TABLE ozet_ciro (
  ay       char(7),
  sube_id  int,
  kargo    int            NOT NULL,
  ciro     decimal(12,2)  NOT NULL,
  PRIMARY KEY (ay, sube_id)
);

INSERT INTO ozet_ciro
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m'), cikis_sube_id, COUNT(*), SUM(ucret)
FROM   gonderi
GROUP  BY 1, 2;
```

> [!dikkat] MATERIALIZED yazınca hata vermiyor
> MySQL 9 `CREATE MATERIALIZED VIEW` komutunu kabul eder ama sonucu saklamaz, ortaya **sıradan** bir view çıkar. Hızlanma bekleyip yanılma.

Kaynak tablo değişince ne olur?

```sql
UPDATE gonderi SET ucret = ucret + 100 WHERE gonderi_id = 1001;

COMMIT;

SELECT (SELECT SUM(ciro)  FROM ozet_ciro) AS saklanan,
       (SELECT SUM(ucret) FROM gonderi)       AS gercek;
```

Saklanan sonuç eski kaldı. Yenilemek gerekir. Silme ile yeniden doldurma **tek transaction'da** olsun, yoksa o arada raporu açan boş tablo görür:

```sql
BEGIN;

DELETE FROM ozet_ciro;

INSERT INTO ozet_ciro
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m'), cikis_sube_id, COUNT(*), SUM(ucret)
FROM   gonderi
GROUP  BY 1, 2;

COMMIT;
```

Burada `TRUNCATE` kullanma: kendiliğinden `COMMIT` yapar, tablo bir süre herkese boş görünür.

```sql
SELECT (SELECT SUM(ciro)  FROM ozet_ciro) AS saklanan,
       (SELECT SUM(ucret) FROM gonderi)       AS gercek;

UPDATE gonderi SET ucret = ucret - 100 WHERE gonderi_id = 1001;

COMMIT;
```

### Kendiliğinden yenilensin

MySQL'in içinde bir zamanlayıcı var: `EVENT`. Her gece ikide yalnızca bu ayı yenileyen bir iş kuralım. `ON DUPLICATE KEY UPDATE`'i [[25]]. bölümden tanıyorsun:

```sql
CREATE EVENT ozet_yenile
ON SCHEDULE EVERY 1 DAY STARTS CURRENT_DATE + INTERVAL 1 DAY + INTERVAL 2 HOUR
DO
  INSERT INTO ozet_ciro
  SELECT * FROM (
    SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m') AS ay, cikis_sube_id AS sube_id,
           COUNT(*) AS kargo, SUM(ucret) AS ciro
    FROM   gonderi
    WHERE  kabul_tarihi >= DATE_FORMAT(CURRENT_DATE, '%Y-%m-01')
    GROUP  BY 1, 2
  ) AS yeni
  ON DUPLICATE KEY UPDATE kargo = yeni.kargo, ciro = yeni.ciro;

SELECT event_name AS is_adi, interval_value AS her, interval_field AS birim, status AS durum
FROM   information_schema.events
WHERE  event_schema = DATABASE();

DROP EVENT ozet_yenile;
```

Son satır, denemeden sonra arkada çalışan bir iş kalmasın diye. İşin çalışması için sunucuda `event_scheduler` açık olmalı, MySQL 8'den beri açık gelir.

> [!bilgi] Oracle'dan geliyorsan
> `REFRESH FAST` (yalnızca değişeni hesapla) ve `ON COMMIT` (kendiliğinden yenile) MySQL'de yok, yenilemeyi yukarıdaki gibi sen yazarsın. Oracle uygun gördüğünde sorguyu kendiliğinden materialized view'a **yönlendirir**, burada özet tabloyu adıyla sen sorarsın.

## Başka veritabanındaki tablo

MySQL'de **şema ile veritabanı aynı şeydir**. Bir sunucuda birçok veritabanı durur, başkasındaki tabloya adını önüne yazarak ulaşırsın: `muhasebe.fatura`. İki veritabanındaki tabloları tek sorguda birleştirebilirsin, yetkin olması yeter. Adını yazmadığında MySQL **seçili** veritabanına bakar:

```sql
SELECT DATABASE() AS secili;
```

Başkasına geçmek için `USE muhasebe;` yazarsın. DBeaver'da soldaki listede veritabanına sağ tıklayıp **Set as default** dersin.

Oracle'da bu iş `SYNONYM` ile yapılır, MySQL'de synonym yok. Tek bir tabloya başka ad takmak istersen küçük bir view yeter:

```sql
CREATE VIEW kargolar AS
SELECT * FROM gonderi;

SELECT COUNT(*) AS adet FROM kargolar;
```

> [!dikkat] View'daki yıldız donar
> `SELECT *` view kurulduğu andaki sütunlara açılıp öyle saklanır. Tabloya sonradan eklenen sütun view'da **görünmez**, view'ı yeniden kurman gerekir.

> [!is] "Table 'atlas.Gonderi' doesn't exist"
> Tablo listede duruyor ama sorgu bulamıyorsa üç şeye bak: doğru veritabanı mı seçili (`SELECT DATABASE()`), doğru sunucuya mı bağlısın, adını büyük küçük harfine kadar aynı mı yazdın. Linux'ta `Gonderi` ile `gonderi` ayrı tablolardır, Windows'ta aynı ([[2]]. bölüm).

```tahmin
`v_gonderi` view'ını oluşturduktan sonra `gonderi` tablosuna 100 satır eklendi. `SELECT COUNT(*) FROM v_gonderi` ne der?
- Eski sayıyı, view kurulduğu andaki hali tutar
* Yeni satırları da sayar
- View bozulur, yeniden oluşturmak gerekir
> View sonuç saklamaz. Her çağrıldığında alttaki sorgu yeniden çalışır. Eski sonucu tutan, elle doldurduğun **özet tablodur**.
```

```alistirma 29.1 Borçlu müşteriler
`v_borclu` adında bir view kur: `musteri_id`, `ad` ve `borc`. Borç, müşterinin kargolarının toplam ücretinden ödenen toplamı çıkarınca kalandır. Yalnızca borcu 0'dan büyük olanlar gelsin.
tur: NESNE
nesne: v_borclu
ipucu: Bir kargonun iki ödemesi olabilir. Doğrudan birleştirirsen ücreti iki kere sayılır, o yüzden önce ödemeleri kargo başına tek satıra indir.
ipucu: `LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id) o`, borç `SUM(g.ucret - COALESCE(o.odenen, 0))`, sonda `HAVING ... > 0`.
baslangic:
CREATE OR REPLACE VIEW v_borclu AS
SELECT ...
;
cozum:
CREATE OR REPLACE VIEW v_borclu AS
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
  SELECT 9400 + n.n, CONCAT('LK269400', n.n), m.musteri_id, 'Deneme', 4, 6, 'STANDART', 10, 10, 'YOLDA', DATE '2026-03-20', DATE '2026-03-27', 140
  FROM   (SELECT musteri_id FROM musteri WHERE musteri_id NOT IN (SELECT gonderen_id FROM gonderi) ORDER BY musteri_id LIMIT  1) m CROSS JOIN (SELECT 1 AS n UNION ALL SELECT 2) n;
INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (9400, 9401, 'KART', 279.5, DATE '2026-03-20');
esit('Borcu 50 kuruş kalan müşteri de gelmeli', (SELECT borc FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)), 0.5);
UPDATE odeme SET tutar = 280 WHERE odeme_id = 9400;
esit('Borcu tam kapanan müşteri gelmemeli', (SELECT COUNT(*) FROM v_borclu v WHERE v.musteri_id = (SELECT gonderen_id FROM gonderi WHERE gonderi_id = 9401)), 0);
---
esit('Bir müşteri bir kere gelmeli', (SELECT COUNT(*) - COUNT(DISTINCT musteri_id) FROM v_borclu), 0);
yanlis: Ödemeler doğrudan birleştirilmiş, iki ödemesi olan kargonun ücreti iki kere sayılmış.
CREATE OR REPLACE VIEW v_borclu AS SELECT m.musteri_id, m.ad, SUM(g.ucret) - COALESCE(SUM(o.tutar), 0) AS borc FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad HAVING SUM(g.ucret) - COALESCE(SUM(o.tutar), 0) > 0;
yanlis: Hiç ödeme yapılmamış kargolar hesaba girmiyor. `NULL` ile çıkarma `NULL` verir, `COALESCE(..., 0)` gerekir.
CREATE OR REPLACE VIEW v_borclu AS SELECT m.musteri_id, m.ad, SUM(g.ucret - o.odenen) AS borc FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id) o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad HAVING SUM(g.ucret - o.odenen) > 0;
```

```alistirma 29.2 Maaşı gizle
İnsan kaynakları dışındakiler için `v_rehber` adında bir view kur: `ad_soyad` (ad, boşluk, soyad), `gorev`, `sube` (şubenin adı). Ayrılmış çalışanlar görünmesin, maaş da görünmesin.
tur: NESNE
nesne: v_rehber
ipucu: Sorguyu önce tek başına yaz: iki tablo, bir koşul. Doğru sonucu görünce başına view'ı kuran satırı ekle.
ipucu: Başı `CREATE OR REPLACE VIEW v_rehber AS`, koşul `WHERE c.ayrilis IS NULL`.
cozum:
CREATE OR REPLACE VIEW v_rehber AS
SELECT CONCAT(c.ad, ' ', c.soyad) AS ad_soyad,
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
esit('Sütun sayısı', (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'v_rehber'), 3);
yanlis: Ayrılmış çalışan da görünüyor.
CREATE OR REPLACE VIEW v_rehber AS SELECT CONCAT(c.ad, ' ', c.soyad) AS ad_soyad, c.gorev, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id;
yanlis: Maaş da gelmiş. Gizlemek istediğin tam olarak oydu.
CREATE OR REPLACE VIEW v_rehber AS SELECT CONCAT(c.ad, ' ', c.soyad) AS ad_soyad, c.gorev, s.ad AS sube, c.maas FROM calisan c JOIN sube s ON s.sube_id = c.sube_id WHERE c.ayrilis IS NULL;
```
