---
no: 19
ad: ROLLUP, PIVOT, STRING_AGG: rapor biçimleri
kisim: 3
ozet: Ara toplamlı rapor, satırı sütuna çeviren tablo ve bir hücreye sığan liste.
---
Şimdiye kadar doğru satırları bulmayı öğrendin. Patronun istediği ise çoğu zaman bir **rapor**: altında toplamı olan, ayları yan yana dizen, isimleri virgülle sıralayan. Bunların hepsi SQL'de tek sorguyla yapılır.

## ROLLUP: ara toplamlar ve genel toplam

```sahne Bölge, şube ve en altta genel toplam
SELECT s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
WHERE  s.bolge IN ('Marmara', 'Ege')
GROUP  BY ROLLUP (s.bolge, s.ad)
ORDER  BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad
=== Önce bildiğin GROUP BY
isik: s.bolge, s.ad #2
Her bölge ve şube için bir satır.
--- Şube satırları
SELECT CONCAT('s', s.ad) AS "_k", CONCAT('g', DENSE_RANK() OVER (ORDER BY s.bolge)) AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, s.ad ORDER BY s.bolge, s.ad
=== Sonra sağdan bir sütun düşer
isik: ROLLUP
`ad` düşünce geriye yalnızca bölge kalır: bölge toplamları. Şube adı yerine `NULL` yazılır.
--- Bölge toplamları eklendi
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN CONCAT('b', s.bolge) ELSE CONCAT('s', s.ad) END AS "_k", CASE WHEN GROUPING(s.ad) = 1 THEN 'isik' ELSE CONCAT('g', DENSE_RANK() OVER (ORDER BY s.bolge)) END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, ROLLUP (s.ad) ORDER BY s.bolge, GROUPING(s.ad), s.ad
=== En son hepsi düşer
isik: ROLLUP
Hiç sütun kalmayınca tek kova olur: genel toplam. Excel'deki en alt satır.
--- Sonuç
SELECT CASE GROUPING_ID(s.bolge, s.ad) WHEN 0 THEN CONCAT('s', s.ad) WHEN 1 THEN CONCAT('b', s.bolge) ELSE 'genel' END AS "_k", CASE GROUPING_ID(s.bolge, s.ad) WHEN 3 THEN 'tut' WHEN 1 THEN 'isik' END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY ROLLUP (s.bolge, s.ad) ORDER BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad
```

Toplam satırlarında `NULL` görmek okuyanı şaşırtır. Üstelik sütunda gerçekten `NULL` da olabilir. `GROUPING(sütun)`, o satır toplam satırıysa 1, değilse 0 verir. Sıralamayı da onunla yaptık: SQL Server `NULL`'ı en küçük saydığı için yalnızca `ORDER BY s.bolge, s.ad` yazsaydın genel toplam en **üste** çıkardı. Etiketleri de `GROUPING` ile yaz:

```sql
SELECT CASE WHEN GROUPING(s.bolge) = 1 THEN 'GENEL TOPLAM'
            WHEN GROUPING(s.ad)    = 1 THEN s.bolge + ' toplamı'
            ELSE s.bolge
       END                 AS bolge,
       s.ad                AS sube,
       SUM(g.ucret)        AS ciro
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
GROUP  BY ROLLUP (s.bolge, s.ad)
ORDER  BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad;
```

| Yazım | Hangi toplamlar gelir? |
|---|---|
| `ROLLUP (a, b)` | (a, b), (a), genel |
| `CUBE (a, b)` | (a, b), (a), (b), genel: bütün birleşimler |
| `GROUPING SETS ((a), (b))` | Yalnızca saydıkların |

```sql
SELECT hizmet, durum, COUNT(*) AS kargo
FROM   gonderi
GROUP  BY GROUPING SETS ((hizmet), (durum), ())
ORDER  BY GROUPING_ID(hizmet, durum), hizmet, durum;
```

Üç ayrı `GROUP BY` sorgusunu `UNION ALL` ile birleştirmek yerine tek sorgu, tabloyu bir kere okur.


## PIVOT: satırlar sütun olsun

Hizmet ve ay için ciroyu istiyorsun ama aylar alt alta değil **yan yana** olsun. Excel'deki özet tablo gibi.

```sahne Aylar yan yana
SELECT hizmet, [01] AS ocak, [02] AS subat, [03] AS mart
FROM  (SELECT hizmet, FORMAT(kabul_tarihi, 'MM') AS ay, ucret
       FROM   gonderi) t
PIVOT (SUM(ucret) FOR ay IN ([01], [02], [03])) p
ORDER  BY hizmet
=== İçerideki sorgu üç sütun verir
koli: 1
isik: SELECT hizmet, FORMAT || AS ay || ucret
Biri satır başlığı olacak (`hizmet`), biri sütun başlığı (`ay`), biri hücrelere yazılacak (`ucret`). Fazladan sütun koyma: `PIVOT` adı geçmeyen her sütunu satır başlığı sayar ve satırları böler.
--- İçerideki sorgu (seçilmiş 8 satır)
SELECT gonderi_id AS "_k", CONCAT('g', MONTH(kabul_tarihi)) AS "_t", hizmet, FORMAT(kabul_tarihi, 'MM') AS ay, ucret FROM gonderi WHERE gonderi_id IN (1001, 1002, 1005, 1019, 1020, 1037, 1038, 1040) ORDER BY gonderi_id
=== PIVOT her (hizmet, ay) kovasını toplar
koli: 0
isik: SUM(ucret)
Bu kadarı `GROUP BY hizmet, ay` ile aynı.
--- Kovalar
SELECT hizmet + FORMAT(kabul_tarihi, 'MM') AS "_k", CONCAT('g', MONTH(kabul_tarihi)) AS "_t", hizmet, FORMAT(kabul_tarihi, 'MM') AS ay, SUM(ucret) AS toplam FROM gonderi GROUP BY hizmet, FORMAT(kabul_tarihi, 'MM'), MONTH(kabul_tarihi) ORDER BY hizmet, ay
=== Ay değerleri sütun başlığına çıkar
koli: 0
isik: FOR ay IN ([01], [02], [03]) || [01] AS ocak, [02] AS subat, [03] AS mart
Sekiz satır üçe indi. `ay` sütunundaki **değerler** artık sütun adı, o yüzden köşeli parantezle yazılır. Şubatta hiç aynı gün kargosu olmadığı için orası `NULL`. Hangi değerlerin sütun olacağını önceden bilmen gerekir.
--- Sonuç
sonuc
```

Aynı iş `CASE` ile de yapılır. İş yerinde bunu çok göreceksin, üstelik daha esnektir: bir sütunda toplam, yanındakinde adet olabilir.

```sql
SELECT hizmet,
       SUM(CASE WHEN FORMAT(kabul_tarihi, 'MM') = '01' THEN ucret END) AS ocak,
       SUM(CASE WHEN FORMAT(kabul_tarihi, 'MM') = '02' THEN ucret END) AS subat,
       SUM(CASE WHEN FORMAT(kabul_tarihi, 'MM') = '03' THEN ucret END) AS mart,
       SUM(ucret)                                                       AS toplam
FROM   gonderi
GROUP  BY hizmet
ORDER  BY hizmet;
```


> [!dikkat] Sütun sayısı baştan bellidir
> SQL'de bir sorgunun kaç sütunu olacağı, sorgu yazılırken bilinmelidir. "Tabloda ne kadar ay varsa o kadar sütun" isteği düz SQL ile olmaz. Sorgu metnini o an üreten bir program gerekir, buna dinamik SQL denir.

## UNPIVOT: sütunlar satır olsun

Tersi de gerekir: yan yana duran sütunları alt alta indirmek. Excel'den gelen "Ocak, Şubat, Mart" sütunlu tabloları düzeltirken işine yarar.

```sql
SELECT ad, kalem, tutar
FROM  (SELECT ad, maas, prim
       FROM   calisan
       WHERE  gorev = 'Kurye'
       AND    calisan_id <= 113) t
UNPIVOT (tutar FOR kalem IN (maas, prim)) u
ORDER  BY ad, kalem;
```

Kaan'ın primi boş ve satırı gelmedi: `UNPIVOT` boşları atar, bunu değiştiren bir ayarı da yok. Boşları da istiyorsan ya da `kalem`'e kendi etiketini yazacaksan [[13|CROSS APPLY]] daha rahattır. Her satır için küçük bir `VALUES` tablosu kurarsın:

```sql
SELECT c.ad, k.kalem, k.tutar
FROM   calisan c
CROSS  APPLY (VALUES ('Maaş', c.maas),
                     ('Prim', c.prim)) k (kalem, tutar)
WHERE  c.gorev = 'Kurye'
AND    c.calisan_id <= 113
ORDER  BY c.ad, k.kalem;
```

## STRING_AGG: kovayı tek hücreye yazmak

```sql
SELECT s.ad AS sube,
       COUNT(*) AS kisi,
       STRING_AGG(c.ad, ', ') WITHIN GROUP (ORDER BY c.ad) AS ekip
FROM   sube s
JOIN   calisan c ON c.sube_id = s.sube_id
GROUP  BY s.ad
ORDER  BY s.ad;
```

- `', '` araya girecek metindir.
- `WITHIN GROUP (ORDER BY ...)` listenin **içindeki** sırayı belirler.
- `STRING_AGG(DISTINCT ...)` SQL Server'da yok. Tekrarları önce iç sorguda `DISTINCT` ile atarsın.
- Sayı da alır, kendisi metne çevirir.

> [!is] "STRING_AGG aggregation result exceeded the limit of 8000 bytes"
> Sonuç 8000 baytı geçerse bu hatayı alırsın. İçerideki değeri sınırsız metne çevir: `STRING_AGG(CAST(ad AS nvarchar(max)), ', ')`.

> [!bilgi] STUFF ve FOR XML PATH görürsen
> `STRING_AGG` 2017'de geldi. Ondan önce aynı iş `STUFF((SELECT ', ' + ad FROM ... FOR XML PATH('')), 1, 2, '')` diye yazılırdı. Eski sorgularda çok göreceksin, tek yaptığı virgüllü listedir.

## Kovanın son satırından değer almak

"Her müşteri kaç kargo gönderdi, **sonuncusunun** ücreti neydi?" `MAX(ucret)` bunu vermez, o en pahalısını bulur. [[17|ROW_NUMBER]] ile kargoları yeniden eskiye numarala, sonra toplarken yalnızca 1 numaraya bak:

```sql satir=5
SELECT gonderen_id,
       COUNT(*)          AS kargo,
       MAX(kabul_tarihi) AS son_kabul,
       MAX(ucret)        AS en_pahalisi,
       MAX(CASE WHEN sira = 1 THEN ucret END) AS sonuncunun_ucreti
FROM  (SELECT gonderen_id, kabul_tarihi, ucret,
              ROW_NUMBER() OVER (PARTITION BY gonderen_id
                                 ORDER BY kabul_tarihi DESC) AS sira
       FROM   gonderi) t
GROUP  BY gonderen_id
ORDER  BY gonderen_id;
```

`CASE` her kovada tek bir satırda dolu değer verir, `MAX` da boşları atlayıp onu alır. Baştaki kargonunkini istersen `DESC`'i sil.

Aynı anda kabul edilmiş iki kargo varsa hangisinin öne geçeceği belirsizdir. Sıraya bir sütun daha ekle: `ORDER BY kabul_tarihi DESC, gonderi_id DESC`.

```tahmin
`GROUP BY ROLLUP (hizmet, durum)` ile `GROUP BY ROLLUP (durum, hizmet)` arasındaki fark ne?
- Fark yok, aynı satırlar gelir
* Ara toplamlar değişir: birincisinde hizmet toplamları, ikincisinde durum toplamları
- Yalnızca sütunların sırası değişir
> `ROLLUP` hep **sağdan** düşer. (hizmet, durum) yazınca önce `durum` düşer ve hizmet başına toplam kalır. İkisini de istersen `CUBE` yaz.
```

```alistirma 19.1 Yönteme göre ödeme raporu
Ödemeleri ay (`ay`, `'2026-01'` biçiminde) ve `yontem` başına topla. Her ayın ara toplamı ve en altta genel toplam da gelsin. Sütunlar: `ay`, `yontem`, `toplam`.
ipucu: Hem ayrıntı hem ara toplam hem genel toplam tek `GROUP BY` ile çıkar. Hangi sütun önce yazılırsa ara toplam onun için gelir.
ipucu: `GROUP BY ROLLUP (FORMAT(odeme_tarihi, 'yyyy-MM'), yontem)`
cozum:
SELECT FORMAT(odeme_tarihi, 'yyyy-MM') AS ay, yontem, SUM(tutar) AS toplam
FROM   odeme
GROUP  BY ROLLUP (FORMAT(odeme_tarihi, 'yyyy-MM'), yontem);
yanlis: Ara toplamlar yok. `ROLLUP` eklemeyi unutmuşsun.
SELECT FORMAT(odeme_tarihi, 'yyyy-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY FORMAT(odeme_tarihi, 'yyyy-MM'), yontem
yanlis: Ay toplamları yerine **yöntem** toplamları gelmiş. `ROLLUP` sağdan düşürür, sütunların yerini değiştir.
SELECT FORMAT(odeme_tarihi, 'yyyy-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY ROLLUP (yontem, FORMAT(odeme_tarihi, 'yyyy-MM'))
yanlis: Fazladan yöntem toplamları var. `CUBE` değil `ROLLUP`.
SELECT FORMAT(odeme_tarihi, 'yyyy-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY CUBE (FORMAT(odeme_tarihi, 'yyyy-MM'), yontem)
```

```alistirma 19.2 Durumlar yan yana
Her `hizmet` için kaç kargonun `TESLIM`, kaçının `IADE`, kaçının `YOLDA` olduğunu yan yana getir. Sütunlar: `hizmet`, `teslim`, `iade`, `yolda`. İstersen `PIVOT`, istersen `CASE` kullan. Hiç yoksa 0 yazsın.
ipucu: Hizmet başına tek satır, durumlar sütun olacak. Olmayanı 0 gösteren bir sayma yolu seç: `COUNT` bulamayınca 0 verir, `SUM` ise `NULL`.
ipucu: `COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim` kalıbını üç durum için yaz.
cozum:
SELECT hizmet,
       COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim,
       COUNT(CASE WHEN durum = 'IADE' THEN 1 END)   AS iade,
       COUNT(CASE WHEN durum = 'YOLDA' THEN 1 END)  AS yolda
FROM   gonderi
GROUP  BY hizmet;
yanlis: Olmayanlarda 0 yerine `NULL` var. `SUM(CASE ... END)` yerine `COUNT(CASE ... END)` yaz ya da `ELSE 0` ekle.
SELECT hizmet, SUM(CASE durum WHEN 'TESLIM' THEN 1 END) AS teslim, SUM(CASE durum WHEN 'IADE' THEN 1 END) AS iade, SUM(CASE durum WHEN 'YOLDA' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet
dogru: PIVOT ile de aynı tablo çıkar.
SELECT hizmet, [TESLIM] AS teslim, [IADE] AS iade, [YOLDA] AS yolda FROM (SELECT hizmet, durum, gonderi_id FROM gonderi) t PIVOT (COUNT(gonderi_id) FOR durum IN ([TESLIM], [IADE], [YOLDA])) p
```

```alistirma 19.3 Kargonun izi
Numarası 1010 ve altında olan her kargonun `gonderi_id` değerini ve hareketlerini, zaman sırasıyla, aralarında `' > '` olacak şekilde tek hücrede (`iz`) getir. Örnek: `KABUL > AKTARMA > VARIS`.
ipucu: Bir kovadaki metinleri yan yana dizen fonksiyon `STRING_AGG`. Dizme sırasını ayrıca söylemen gerekir.
ipucu: `STRING_AGG(islem, ' > ') WITHIN GROUP (ORDER BY zaman)`, sonda `GROUP BY gonderi_id`.
cozum:
SELECT gonderi_id,
       STRING_AGG(islem, ' > ') WITHIN GROUP (ORDER BY zaman) AS iz
FROM   hareket
WHERE  gonderi_id <= 1010
GROUP  BY gonderi_id;
ek:
hareket gonderi_id=1005 islem='ARAMA' zaman='2026-03-25 10:00:00'
hareket gonderi_id=1005 islem='NOT' zaman='2026-03-24 10:00:00'
yanlis: Adımlar zamana göre değil alfabeye göre dizilmiş. Parantezin içinde `ORDER BY zaman` olmalı.
SELECT gonderi_id, STRING_AGG(islem, ' > ') WITHIN GROUP (ORDER BY islem) AS iz FROM hareket WHERE gonderi_id <= 1010 GROUP BY gonderi_id
```

```alistirma 19.4 Bölge karnesi
Çıkış şubesinin bölgesine göre: `bolge`, kargo sayısı (`kargo`), iade sayısı (`iade`) ve o bölgeden kargo göndermiş müşterilerin **farklı** şehirlerinin alfabetik, `', '` ile ayrılmış listesi (`sehirler`).
ipucu: Sayılar için kargoya kargo, şehirler için farklı (bölge, şehir) ikililerine bakman gerekiyor. İki ayrı parça kur, bölgeye göre birleştir.
ipucu: Şehir parçasında önce `SELECT DISTINCT s.bolge, m.sehir`, sonra onun üstünde `STRING_AGG(sehir, ', ') WITHIN GROUP (ORDER BY sehir)`.
cozum:
WITH sayi AS (
  SELECT s.bolge, COUNT(*) AS kargo,
         COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END) AS iade
  FROM   gonderi g
  JOIN   sube s ON s.sube_id = g.cikis_sube_id
  GROUP  BY s.bolge
), tekil AS (
  SELECT DISTINCT s.bolge, m.sehir
  FROM   gonderi g
  JOIN   sube s    ON s.sube_id    = g.cikis_sube_id
  JOIN   musteri m ON m.musteri_id = g.gonderen_id
), liste AS (
  SELECT bolge, STRING_AGG(sehir, ', ') WITHIN GROUP (ORDER BY sehir) AS sehirler
  FROM   tekil
  GROUP  BY bolge
)
SELECT y.bolge, y.kargo, y.iade, l.sehirler
FROM   sayi y
JOIN   liste l ON l.bolge = y.bolge;
yanlis: Şehirler tekrar ediyor. Önce iç sorguda `DISTINCT` ile tekille.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END) AS iade, STRING_AGG(m.sehir, ', ') WITHIN GROUP (ORDER BY m.sehir) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge
yanlis: İade sayısı kargo sayısıyla aynı. `COUNT(CASE ... ELSE 0 END)` sıfırları da sayar, `ELSE` kısmını sil.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 ELSE 0 END) AS iade, (SELECT STRING_AGG(x.sehir, ', ') WITHIN GROUP (ORDER BY x.sehir) FROM (SELECT DISTINCT m.sehir FROM gonderi g2 JOIN sube s2 ON s2.sube_id = g2.cikis_sube_id JOIN musteri m ON m.musteri_id = g2.gonderen_id WHERE s2.bolge = s.bolge) x) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id GROUP BY s.bolge
```

```alistirma 19.5 Son hareketi
Her kargo için: `gonderi_id`, hareket sayısı (`adet`), son hareketin zamanı (`son_zaman`) ve o son hareketin `islem` değeri (`son_islem`). Yalnızca numarası 1040 ve üstünde olanlar.
ipucu: Zamanın en büyüğü kolay. İşlemin en büyüğü ise alfabede sonda olandır, sen en son **yapılanı** istiyorsun.
ipucu: İçeride hareketleri `ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC)` ile numarala, dışarıda `MAX(CASE WHEN sira = 1 THEN islem END) AS son_islem`.
cozum:
SELECT gonderi_id,
       COUNT(*)   AS adet,
       MAX(zaman) AS son_zaman,
       MAX(CASE WHEN sira = 1 THEN islem END) AS son_islem
FROM  (SELECT gonderi_id, islem, zaman,
              ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira
       FROM   hareket
       WHERE  gonderi_id >= 1040) t
GROUP  BY gonderi_id;
yanlis: `son_islem` alfabede sonda olan işlem. Hareketleri zamana göre numaralayıp 1 numaranın işlemini alman gerekiyor.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(islem) AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id
yanlis: Bu, **ilk** hareketin işlemi. Numarayı `DESC` ile yeniden eskiye ver.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(CASE WHEN sira = 1 THEN islem END) AS son_islem FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman) AS sira FROM hareket WHERE gonderi_id >= 1040) t GROUP BY gonderi_id
```
