---
no: 29
ad: View, materialized view ve synonym
kisim: 4
ozet: Uzun sorguya bir ad vermek, sonucunu saklamak, başkasının tablosuna kısa ad takmak.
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
         WHEN g.teslim_tarihi IS NULL                       THEN 'BEKLIYOR'
         WHEN TRUNC(g.teslim_tarihi) > g.soz_tarihi         THEN 'GEC'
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

```cizim View ile materialized view
boyut: 760 250
kutu: s1 20 90 150 | Sen | SELECT ...
kutu: v 250 20 200 k1 | View | yalnızca sorgu metni
kutu: m 250 160 200 k3 | Materialized view | sorgu + sonucu
kutu: t 560 90 170 bos | Tablolar | gonderi, musteri…
ok: s1 v
ok: s1 m
ok: v t duz | her seferinde okur
ok: m t kesik | yenilenince okur
```

### View'dan güncellemek

Basit view'lardan `UPDATE` yapabilirsin. View içindeki `WHERE`'e aykırı satır üretmeyi engellemek için `WITH CHECK OPTION`, hiç değiştirilmesin istiyorsan `WITH READ ONLY`:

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

Maaş sütununu view'a koymadık. Birine yalnızca view'ın yetkisini verirsen ([[51]]. bölüm) maaşları göremez. View'ın ikinci büyük işi budur.

> [!dikkat] View üstüne view üstüne view
> Her katman ayrı ayrı masum görünür, sonunda tek satır sormak için on tablo okunur. Yavaş bir sorgunun içinde view varsa önce içini aç bak: `SELECT text FROM user_views WHERE view_name = 'V_GONDERI'`.

> [!is] View içindeki ORDER BY
> View'ın içine `ORDER BY` yazma. Dışarıdaki sorgu onu dikkate almak zorunda değildir. Sıralamayı her zaman **en dıştaki** sorguda iste.

## Materialized view: sonucu saklamak

Aylık ciro raporu yirmi saniye sürüyor ve günde yüz kişi açıyor. Sonuç gün içinde değişmese de olur. O zaman sonucu sakla:

```sql
CREATE MATERIALIZED VIEW mv_aylik_ciro
BUILD IMMEDIATE
REFRESH COMPLETE ON DEMAND
AS
SELECT TRUNC(kabul_tarihi, 'MM') AS ay,
       cikis_sube_id             AS sube_id,
       COUNT(*)                  AS kargo,
       SUM(ucret)                AS ciro
FROM   gonderi
GROUP  BY TRUNC(kabul_tarihi, 'MM'), cikis_sube_id;
```

Kaynak tablo değişince ne olur?

```sql
UPDATE gonderi SET ucret = ucret + 100 WHERE gonderi_id = 1001;

COMMIT;

SELECT (SELECT SUM(ciro)  FROM mv_aylik_ciro) AS saklanan,
       (SELECT SUM(ucret) FROM gonderi)       AS gercek
FROM   dual;
```

Saklanan sonuç eski kaldı. Yenilemek gerekir:

```plsql
BEGIN
  DBMS_MVIEW.REFRESH('MV_AYLIK_CIRO');
END;
```

```sql
SELECT (SELECT SUM(ciro)  FROM mv_aylik_ciro) AS saklanan,
       (SELECT SUM(ucret) FROM gonderi)       AS gercek
FROM   dual;

UPDATE gonderi SET ucret = ucret - 100 WHERE gonderi_id = 1001;

COMMIT;
```

| Seçenek | Ne demek? |
|---|---|
| `REFRESH COMPLETE` | Baştan hesapla |
| `REFRESH FAST` | Yalnızca değişen satırları işle. Kaynak tabloda `MATERIALIZED VIEW LOG` ister |
| `ON DEMAND` | Sen söyleyince (çoğunlukla gece işi, [[43]]) |
| `ON COMMIT` | Kaynakta her `COMMIT` olunca. Yazmayı yavaşlatır |

## Synonym: takma ad

Başkasının tablosuna `muhasebe.fatura` diye erişirsin. Her sorguda şema adını yazmamak için:

```sql
CREATE OR REPLACE SYNONYM kargolar FOR gonderi;

SELECT COUNT(*) AS adet FROM kargolar;
```

`PUBLIC SYNONYM` herkes için geçerlidir ama onu kurmak ayrı yetki ister. İş yerinde "bu tablo nerede?" diye arayıp tablo listesinde bulamıyorsan büyük ihtimalle bir synonym'dir: `SELECT * FROM all_synonyms WHERE synonym_name = '...'`.

```tahmin
`v_gonderi` view'ını oluşturduktan sonra `gonderi` tablosuna 100 satır eklendi. `SELECT COUNT(*) FROM v_gonderi` ne der?
- Eski sayıyı, view kurulduğu andaki hali tutar
* Yeni satırları da sayar
- View bozulur, yeniden oluşturmak gerekir
> View sonuç saklamaz. Her çağrıldığında alttaki sorgu yeniden çalışır. Eski sonucu tutan **materialized** view'dır.
```

```alistirma 29.1 Borçlu müşteriler
`v_borclu` adında bir view kur: `musteri_id`, `ad` ve `borc`. Borç, müşterinin kargolarının toplam ücretinden ödenen toplamı çıkarınca kalandır. Yalnızca borcu 0'dan büyük olanlar gelsin.
tur: NESNE
nesne: v_borclu
ipucu: `odeme` ile `gonderi`'yi doğrudan birleştirip `SUM(ucret)` alma: bir kargonun iki ödemesi varsa ücreti iki kere sayılır. Önce ödemeleri kargo başına topla.
baslangic:
CREATE OR REPLACE VIEW v_borclu AS
SELECT 
cozum:
CREATE OR REPLACE VIEW v_borclu AS
SELECT m.musteri_id, m.ad,
       SUM(g.ucret - NVL(o.odenen, 0)) AS borc
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS odenen
           FROM   odeme
           GROUP  BY gonderi_id) o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad
HAVING SUM(g.ucret - NVL(o.odenen, 0)) > 0;
test:
esit('Toplam borç', say('SELECT SUM(borc) FROM v_borclu'), say('SELECT (SELECT SUM(ucret) FROM gonderi) - (SELECT SUM(tutar) FROM odeme) FROM dual'));
---
esit('Borcu 0 olan müşteri gelmemeli', say('SELECT COUNT(*) FROM v_borclu WHERE borc <= 0'), 0);
---
esit('Bir müşteri bir kere gelmeli', say('SELECT COUNT(*) - COUNT(DISTINCT musteri_id) FROM v_borclu'), 0);
yanlis: Ödemeler doğrudan birleştirilmiş, iki ödemesi olan kargonun ücreti iki kere sayılmış.
CREATE OR REPLACE VIEW v_borclu AS SELECT m.musteri_id, m.ad, SUM(g.ucret) - NVL(SUM(o.tutar), 0) AS borc FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad HAVING SUM(g.ucret) - NVL(SUM(o.tutar), 0) > 0;
```

```alistirma 29.2 Maaşı gizle
İnsan kaynakları dışındakiler için `v_rehber` adında bir view kur: `ad_soyad` (ad, boşluk, soyad), `gorev`, `sube` (şubenin adı). Ayrılmış çalışanlar görünmesin, view üzerinden değişiklik yapılamasın.
tur: NESNE
nesne: v_rehber
ipucu: En sona `WITH READ ONLY`.
cozum:
CREATE OR REPLACE VIEW v_rehber AS
SELECT c.ad || ' ' || c.soyad AS ad_soyad,
       c.gorev,
       s.ad AS sube
FROM   calisan c
JOIN   sube s ON s.sube_id = c.sube_id
WHERE  c.ayrilis IS NULL
WITH READ ONLY;
test:
esit('Kişi sayısı', say('SELECT COUNT(*) FROM v_rehber'), 25);
---
esit('Murat Tez satırı', say(q'[SELECT COUNT(*) FROM v_rehber WHERE ad_soyad = 'Murat Tez' AND gorev = 'Kurye' AND sube = 'Kadıköy']'), 1);
---
esit('Sütun sayısı', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'V_REHBER']'), 3);
---
hata_bekle('View üzerinden değişiklik yapılamamalı', q'[UPDATE v_rehber SET gorev = 'X']', -42399);
yanlis: Ayrılmış çalışan da görünüyor.
CREATE OR REPLACE VIEW v_rehber AS SELECT c.ad || ' ' || c.soyad AS ad_soyad, c.gorev, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id WITH READ ONLY;
```
