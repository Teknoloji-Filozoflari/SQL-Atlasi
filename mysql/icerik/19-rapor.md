---
no: 19
ad: ROLLUP, GROUP_CONCAT: rapor biçimleri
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
GROUP  BY s.bolge, s.ad WITH ROLLUP
ORDER  BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad
=== Önce bildiğin GROUP BY
isik: GROUP  BY s.bolge, s.ad
Her bölge ve şube için bir satır.
--- Şube satırları
SELECT CONCAT('s', s.ad) AS "_k", CONCAT('g', DENSE_RANK() OVER (ORDER BY s.bolge)) AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, s.ad ORDER BY s.bolge, s.ad
=== Sonra sağdan bir sütun düşer
isik: WITH ROLLUP
`ad` düşünce geriye yalnızca bölge kalır: bölge toplamları. Şube adı yerine `NULL` yazılır.
--- Bölge toplamları eklendi
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN CONCAT('b', s.bolge) ELSE CONCAT('s', s.ad) END AS "_k", CASE WHEN GROUPING(s.ad) = 1 THEN 'isik' ELSE CONCAT('g', DENSE_RANK() OVER (ORDER BY s.bolge)) END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, s.ad WITH ROLLUP HAVING GROUPING(s.bolge) = 0 ORDER BY s.bolge, GROUPING(s.ad), s.ad
=== En son hepsi düşer
isik: WITH ROLLUP || ORDER  BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad
Hiç sütun kalmayınca tek kova olur: genel toplam. Excel'deki en alt satır. `NULL` MySQL'de sıralamanın **başına** gelir, `ORDER BY`'daki `GROUPING` toplamları alta indirir.
--- Sonuç
SELECT CASE GROUPING(s.bolge, s.ad) WHEN 0 THEN CONCAT('s', s.ad) WHEN 1 THEN CONCAT('b', s.bolge) ELSE 'genel' END AS "_k", CASE GROUPING(s.bolge, s.ad) WHEN 3 THEN 'tut' WHEN 1 THEN 'isik' END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, s.ad WITH ROLLUP ORDER BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad
```

Toplam satırlarında `NULL` görmek okuyanı şaşırtır. Üstelik sütunda gerçekten `NULL` da olabilir. `GROUPING(sütun)`, o satır toplam satırıysa 1, değilse 0 verir. Etiketleri onunla yaz:

```sql
SELECT CASE WHEN GROUPING(s.bolge) = 1 THEN 'GENEL TOPLAM'
            WHEN GROUPING(s.ad)    = 1 THEN CONCAT(s.bolge, ' toplamı')
            ELSE s.bolge
       END                 AS bolge,
       s.ad                AS sube,
       SUM(g.ucret)        AS ciro
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
GROUP  BY s.bolge, s.ad WITH ROLLUP
ORDER  BY GROUPING(s.bolge), s.bolge, GROUPING(s.ad), s.ad;
```

MySQL'de yalnızca bu tür var. Başka veritabanlarındaki `CUBE` (bütün birleşimler) ve `GROUPING SETS` (yalnızca saydıkların) MySQL'in normal tablolarında çalışmaz. Aynı raporu `UNION ALL` ile kurarsın:

```sql
SELECT hizmet, NULL AS durum, COUNT(*) AS kargo
FROM   gonderi
GROUP  BY hizmet
UNION ALL
SELECT NULL, durum, COUNT(*)
FROM   gonderi
GROUP  BY durum
UNION ALL
SELECT NULL, NULL, COUNT(*)
FROM   gonderi;
```

> [!bilgi] ROLLUP (a, b) yazımı
> Oracle, PostgreSQL ve SQL Server'da `GROUP BY ROLLUP (a, b)` yazılır. MySQL'in son sürümleri bunu da kabul eder, her sürümde çalışanı `GROUP BY a, b WITH ROLLUP`'tır.

## Toplamı seçili satırlardan almak

Bir toplamın yalnızca bazı satırlara bakmasını istiyorsan koşulu `SUM`'ın içine yaz:

```sql
SELECT cikis_sube_id,
       COUNT(*)                   AS hepsi,
       SUM(durum = 'TESLIM')      AS teslim,
       SUM(durum = 'IADE')        AS iade
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

[[8|Sekizinci]] ve [[9|dokuzuncu bölümde]] aynı işi `COUNT(CASE WHEN ... THEN 1 END)` ile yapmıştın. İkisi aynı sonucu verir. `SUM(koşul)` kısa olandır, `CASE` ise her veritabanında çalışandır.

## Satırlar sütun olsun

Hizmet ve ay için ciroyu istiyorsun ama aylar alt alta değil **yan yana** olsun. Excel'deki özet tablo gibi. Her sütun, kovanın yalnızca bir ayını toplayan bir `SUM(CASE ...)`'dir.

```sahne Aylar yan yana
SELECT hizmet,
       SUM(CASE WHEN ay = '01' THEN ucret END) AS ocak,
       SUM(CASE WHEN ay = '02' THEN ucret END) AS subat,
       SUM(CASE WHEN ay = '03' THEN ucret END) AS mart
FROM  (SELECT hizmet, DATE_FORMAT(kabul_tarihi, '%m') AS ay, ucret
       FROM   gonderi) t
GROUP  BY hizmet
ORDER  BY hizmet
=== İçerideki sorgu üç sütun verir
koli: 1
isik: SELECT hizmet, DATE_FORMAT(kabul_tarihi, '%m') AS ay, ucret
Biri satır başlığı olacak (`hizmet`), biri sütun başlığı (`ay`), biri hücrelere yazılacak (`ucret`).
--- İçerideki sorgu (seçilmiş 8 satır)
SELECT gonderi_id AS "_k", CONCAT('g', EXTRACT(MONTH FROM kabul_tarihi)) AS "_t", hizmet, DATE_FORMAT(kabul_tarihi, '%m') AS ay, ucret FROM gonderi WHERE gonderi_id IN (1001, 1002, 1005, 1019, 1020, 1037, 1038, 1040) ORDER BY gonderi_id
=== Her (hizmet, ay) ayrı toplanır
koli: 0
isik: SUM(CASE WHEN ay = '01' THEN ucret END) || SUM(CASE WHEN ay = '02' THEN ucret END) || SUM(CASE WHEN ay = '03' THEN ucret END)
Bu kadarı `GROUP BY hizmet, ay` ile aynı.
--- Kovalar
SELECT CONCAT(hizmet, ay) AS "_k", CONCAT('g', ay + 0) AS "_t", hizmet, ay, toplam FROM (SELECT hizmet, DATE_FORMAT(kabul_tarihi, '%m') AS ay, SUM(ucret) AS toplam FROM gonderi GROUP BY hizmet, DATE_FORMAT(kabul_tarihi, '%m')) t ORDER BY hizmet, ay
=== Ay değerleri sütun başlığına çıkar
koli: 0
isik: AS ocak || AS subat || AS mart || GROUP  BY hizmet
Sekiz satır üçe indi. Şubatta hiç aynı gün kargosu olmadığı için orası `NULL`. Sütun adlarını sen verirsin, hangi değerlerin sütun olacağını önceden bilmen gerekir.
--- Sonuç
sonuc
```

İçerideki kutu şart değil. Aynı tablo tek katta, sona bir toplam sütunu eklenmiş hâliyle:

```sql
SELECT hizmet,
       SUM(CASE WHEN DATE_FORMAT(kabul_tarihi, '%m') = '01' THEN ucret END) AS ocak,
       SUM(CASE WHEN DATE_FORMAT(kabul_tarihi, '%m') = '02' THEN ucret END) AS subat,
       SUM(CASE WHEN DATE_FORMAT(kabul_tarihi, '%m') = '03' THEN ucret END) AS mart,
       SUM(ucret)                                                       AS toplam
FROM   gonderi
GROUP  BY hizmet
ORDER  BY hizmet;
```

> [!bilgi] PIVOT nerede?
> Oracle ve SQL Server'daki `PIVOT` ve `UNPIVOT` MySQL'de yok. Bu yazım onların yerini tutar.

> [!dikkat] Sütun sayısı baştan bellidir
> SQL'de bir sorgunun kaç sütunu olacağı, sorgu yazılırken bilinmelidir. "Tabloda ne kadar ay varsa o kadar sütun" isteği düz SQL ile olmaz. Sorgu metnini o an üreten bir program gerekir, buna dinamik SQL denir.

## Sütunlar satır olsun

Tersi de gerekir: yan yana duran sütunları alt alta indirmek. Excel'den gelen "Ocak, Şubat, Mart" sütunlu tabloları düzeltirken işine yarar. Her satır için küçük bir tablo kurarsın, [[13|LATERAL]] de onu satıra bağlar:

```sql
SELECT c.ad, k.kalem, k.tutar
FROM   calisan c
CROSS  JOIN LATERAL (VALUES ROW('Maaş', c.maas),
                            ROW('Prim', c.prim)) AS k (kalem, tutar)
WHERE  c.gorev = 'Kurye'
AND    c.calisan_id <= 113
ORDER  BY c.ad, k.kalem;
```

Kaan'ın primi boş, satırı yine de geldi. İstemiyorsan `AND k.tutar IS NOT NULL` ekle.

## GROUP_CONCAT: kovayı tek hücreye yazmak

```sql
SELECT s.ad AS sube,
       COUNT(*) AS kisi,
       GROUP_CONCAT(c.ad ORDER BY c.ad SEPARATOR ', ') AS ekip
FROM   sube s
JOIN   calisan c ON c.sube_id = s.sube_id
GROUP  BY s.ad
ORDER  BY s.ad;
```

- `SEPARATOR ', '` araya girecek metindir. Yazmazsan boşluksuz virgül konur.
- `ORDER BY` parantezin **içinde**, virgülsüz yazılır ve listenin içindeki sırayı belirler.
- `GROUP_CONCAT(DISTINCT ...)` tekrarları atar.
- Boş değerler listeye girmez. Sayıları kendisi metne çevirir.

> [!dikkat] Uzun liste sessizce kesilir
> `GROUP_CONCAT` en fazla 1024 **bayt** yazar, gerisini atar ve yalnızca bir uyarı bırakır. Türkçe harfler ikişer bayt tutar. Uzun liste bekliyorsan önce sınırı büyüt: `SET SESSION group_concat_max_len = 100000;`

> [!bilgi] Başka veritabanlarındaki adları
> Aynı iş PostgreSQL ve SQL Server'da `STRING_AGG`, Oracle'da `LISTAGG` adını taşır.

## Kovanın son satırından değer almak

"Her müşteri kaç kargo gönderdi, **sonuncusunun** ücreti neydi?" `MAX(ucret)` bunu vermez, o en pahalısını bulur. Değerleri sıralı bir listeye yazıp ilk parçasını almak bunu tek satırda çözer:

```sql satir=6
SELECT gonderen_id,
       COUNT(*)          AS kargo,
       MAX(kabul_tarihi) AS son_kabul,
       MAX(ucret)        AS en_pahalisi,
       SUBSTRING_INDEX(GROUP_CONCAT(ucret ORDER BY kabul_tarihi DESC), ',', 1) AS sonuncunun_ucreti
FROM   gonderi
GROUP  BY gonderen_id
ORDER  BY gonderen_id;
```

İçeriden dışarıya oku: ücretleri kabul tarihine göre **yeniden eskiye** diz, `SUBSTRING_INDEX(..., ',', 1)` ile ilk virgüle kadarını al. Baştaki kargonunkini istersen `DESC`'i sil.

Aynı anda kabul edilmiş iki kargo varsa hangisinin öne geçeceği belirsizdir. Sıraya bir sütun daha ekle: `ORDER BY kabul_tarihi DESC, gonderi_id DESC`.

Bu kısayolun iki sınırı var. Sonuç sayı değil **metindir**. Değerin içinde virgül geçiyorsa yanlış yerden kesersin, ayracı değiştirmen gerekir. Bunlar sorun olacaksa ya da kovada binlerce satır varsa [[17|önceki bölümlerdeki]] `ROW_NUMBER` kalıbını kullan.

```tahmin
`GROUP BY hizmet, durum WITH ROLLUP` ile `GROUP BY durum, hizmet WITH ROLLUP` arasındaki fark ne?
- Fark yok, aynı satırlar gelir
* Ara toplamlar değişir: birincisinde hizmet toplamları, ikincisinde durum toplamları
- Yalnızca sütunların sırası değişir
> `ROLLUP` hep **sağdan** düşer. (hizmet, durum) yazınca önce `durum` düşer ve hizmet başına toplam kalır. İkisini de istersen iki sorguyu `UNION ALL` ile birleştir.
```

```alistirma 19.1 Yönteme göre ödeme raporu
Ödemeleri ay (`ay`, `'2026-01'` biçiminde) ve `yontem` başına topla. Her ayın ara toplamı ve en altta genel toplam da gelsin. Sütunlar: `ay`, `yontem`, `toplam`.
ipucu: Hem ayrıntı hem ara toplam hem genel toplam tek `GROUP BY` ile çıkar. Hangi sütun önce yazılırsa ara toplam onun için gelir.
ipucu: `GROUP BY DATE_FORMAT(odeme_tarihi, '%Y-%m'), yontem WITH ROLLUP`
cozum:
SELECT DATE_FORMAT(odeme_tarihi, '%Y-%m') AS ay, yontem, SUM(tutar) AS toplam
FROM   odeme
GROUP  BY DATE_FORMAT(odeme_tarihi, '%Y-%m'), yontem WITH ROLLUP;
yanlis: Ara toplamlar yok. `ROLLUP` eklemeyi unutmuşsun.
SELECT DATE_FORMAT(odeme_tarihi, '%Y-%m') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY DATE_FORMAT(odeme_tarihi, '%Y-%m'), yontem
yanlis: Ay toplamları yerine **yöntem** toplamları gelmiş. `ROLLUP` sağdan düşürür, sütunların yerini değiştir.
SELECT DATE_FORMAT(odeme_tarihi, '%Y-%m') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY yontem, DATE_FORMAT(odeme_tarihi, '%Y-%m') WITH ROLLUP
```

```alistirma 19.2 Durumlar yan yana
Her `hizmet` için kaç kargonun `TESLIM`, kaçının `IADE`, kaçının `YOLDA` olduğunu yan yana getir. Sütunlar: `hizmet`, `teslim`, `iade`, `yolda`. İstersen `CASE`, istersen koşulu doğrudan topla. Hiç yoksa 0 yazsın.
ipucu: Hizmet başına tek satır, durumlar sütun olacak. Olmayanı 0 gösteren bir sayma yolu seç: `COUNT` bulamayınca 0 verir, `SUM` ise `NULL`.
ipucu: `COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim` ya da `SUM(durum = 'TESLIM') AS teslim` kalıbını üç durum için yaz.
cozum:
SELECT hizmet,
       SUM(durum = 'TESLIM') AS teslim,
       SUM(durum = 'IADE')   AS iade,
       SUM(durum = 'YOLDA')  AS yolda
FROM   gonderi
GROUP  BY hizmet;
yanlis: Olmayanlarda 0 yerine `NULL` var. `SUM(CASE ... END)` yerine `COUNT(CASE ... END)` yaz ya da `ELSE 0` ekle.
SELECT hizmet, SUM(CASE durum WHEN 'TESLIM' THEN 1 END) AS teslim, SUM(CASE durum WHEN 'IADE' THEN 1 END) AS iade, SUM(CASE durum WHEN 'YOLDA' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet
dogru: CASE ile de aynı tablo çıkar.
SELECT hizmet, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim, COUNT(CASE WHEN durum = 'IADE' THEN 1 END) AS iade, COUNT(CASE WHEN durum = 'YOLDA' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet
```

```alistirma 19.3 Kargonun izi
Numarası 1010 ve altında olan her kargonun `gonderi_id` değerini ve hareketlerini, zaman sırasıyla, aralarında `' > '` olacak şekilde tek hücrede (`iz`) getir. Örnek: `KABUL > AKTARMA > VARIS`.
ipucu: Bir kovadaki metinleri yan yana dizen fonksiyon `GROUP_CONCAT`. Dizme sırasını ayrıca söylemen gerekir.
ipucu: `GROUP_CONCAT(islem ORDER BY zaman SEPARATOR ' > ')`, sonda `GROUP BY gonderi_id`.
cozum:
SELECT gonderi_id,
       GROUP_CONCAT(islem ORDER BY zaman SEPARATOR ' > ') AS iz
FROM   hareket
WHERE  gonderi_id <= 1010
GROUP  BY gonderi_id;
ek:
hareket gonderi_id=1005 islem='ARAMA' zaman=TIMESTAMP '2026-03-25 10:00:00'
hareket gonderi_id=1005 islem='NOT' zaman=TIMESTAMP '2026-03-24 10:00:00'
yanlis: Adımlar zamana göre değil alfabeye göre dizilmiş. Parantezin içinde `ORDER BY zaman` olmalı.
SELECT gonderi_id, GROUP_CONCAT(islem ORDER BY islem SEPARATOR ' > ') AS iz FROM hareket WHERE gonderi_id <= 1010 GROUP BY gonderi_id
```

```alistirma 19.4 Bölge karnesi
Çıkış şubesinin bölgesine göre: `bolge`, kargo sayısı (`kargo`), iade sayısı (`iade`) ve o bölgeden kargo göndermiş müşterilerin **farklı** şehirlerinin alfabetik, `', '` ile ayrılmış listesi (`sehirler`).
ipucu: Üç tablo gerekiyor: kargo, çıkış şubesi (bölge için), gönderen müşteri (şehir için). Hepsi bölge başına tek satıra inecek.
ipucu: `GROUP_CONCAT(DISTINCT m.sehir ORDER BY m.sehir SEPARATOR ', ')` yazabilirsin.
cozum:
SELECT s.bolge,
       COUNT(*)                                      AS kargo,
       COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END)  AS iade,
       GROUP_CONCAT(DISTINCT m.sehir ORDER BY m.sehir SEPARATOR ', ') AS sehirler
FROM   gonderi g
JOIN   sube s    ON s.sube_id    = g.cikis_sube_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id
GROUP  BY s.bolge;
yanlis: Şehirler tekrar ediyor, `DISTINCT` ekle.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END) AS iade, GROUP_CONCAT(m.sehir ORDER BY m.sehir SEPARATOR ', ') AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge
yanlis: İade sayısı kargo sayısıyla aynı. `COUNT(CASE ... ELSE 0 END)` sıfırları da sayar, `ELSE` kısmını sil.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 ELSE 0 END) AS iade, GROUP_CONCAT(DISTINCT m.sehir ORDER BY m.sehir SEPARATOR ', ') AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge
```

```alistirma 19.5 Son hareketi
Her kargo için: `gonderi_id`, hareket sayısı (`adet`), son hareketin zamanı (`son_zaman`) ve o son hareketin `islem` değeri (`son_islem`). Yalnızca numarası 1040 ve üstünde olanlar.
ipucu: Zamanın en büyüğü kolay. İşlemin en büyüğü ise alfabede sonda olandır, sen en son **yapılanı** istiyorsun.
ipucu: `SUBSTRING_INDEX(GROUP_CONCAT(islem ORDER BY zaman DESC), ',', 1) AS son_islem`
cozum:
SELECT gonderi_id,
       COUNT(*)   AS adet,
       MAX(zaman) AS son_zaman,
       SUBSTRING_INDEX(GROUP_CONCAT(islem ORDER BY zaman DESC), ',', 1) AS son_islem
FROM   hareket
WHERE  gonderi_id >= 1040
GROUP  BY gonderi_id;
yanlis: `son_islem` alfabede sonda olan işlem. İşlemleri zamana göre dizip ilkini alman gerekiyor.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(islem) AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id
yanlis: Bu, **ilk** hareketin işlemi. Listeyi `DESC` ile yeniden eskiye sırala.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, SUBSTRING_INDEX(GROUP_CONCAT(islem ORDER BY zaman), ',', 1) AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id
dogru: `ROW_NUMBER` ile son satırı seçmek de olur, uzun kovalarda daha sağlamdır.
SELECT gonderi_id, adet, zaman AS son_zaman, islem AS son_islem FROM (SELECT gonderi_id, zaman, islem, COUNT(*) OVER (PARTITION BY gonderi_id) AS adet, ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira FROM hareket WHERE gonderi_id >= 1040) t WHERE sira = 1
```
