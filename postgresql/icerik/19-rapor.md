---
no: 19
ad: ROLLUP, FILTER, STRING_AGG: rapor biçimleri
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
ORDER  BY s.bolge, s.ad
=== Önce bildiğin GROUP BY
isik: s.bolge, s.ad #3
Her bölge ve şube için bir satır.
--- Şube satırları
SELECT 's' || s.ad AS "_k", 'g' || DENSE_RANK() OVER (ORDER BY s.bolge) AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, s.ad ORDER BY s.bolge, s.ad
=== Sonra sağdan bir sütun düşer
isik: ROLLUP
`ad` düşünce geriye yalnızca bölge kalır: bölge toplamları. Şube adı yerine `NULL` yazılır.
--- Bölge toplamları eklendi
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'b' || s.bolge ELSE 's' || s.ad END AS "_k", CASE WHEN GROUPING(s.ad) = 1 THEN 'isik' ELSE 'g' || DENSE_RANK() OVER (ORDER BY s.bolge) END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY s.bolge, ROLLUP (s.ad) ORDER BY s.bolge, s.ad
=== En son hepsi düşer
isik: ROLLUP
Hiç sütun kalmayınca tek kova olur: genel toplam. Excel'deki en alt satır.
--- Sonuç
SELECT CASE GROUPING(s.bolge, s.ad) WHEN 0 THEN 's' || s.ad WHEN 1 THEN 'b' || s.bolge ELSE 'genel' END AS "_k", CASE GROUPING(s.bolge, s.ad) WHEN 3 THEN 'tut' WHEN 1 THEN 'isik' END AS "_t", s.bolge, s.ad, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE s.bolge IN ('Marmara', 'Ege') GROUP BY ROLLUP (s.bolge, s.ad) ORDER BY s.bolge, s.ad
```

Toplam satırlarında `NULL` görmek okuyanı şaşırtır. Üstelik sütunda gerçekten `NULL` da olabilir. `GROUPING(sütun)`, o satır toplam satırıysa 1, değilse 0 verir. Etiketleri onunla yaz:

```sql
SELECT CASE WHEN GROUPING(s.bolge) = 1 THEN 'GENEL TOPLAM'
            WHEN GROUPING(s.ad)    = 1 THEN s.bolge || ' toplamı'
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
ORDER  BY GROUPING(hizmet, durum), hizmet, durum;
```

Üç ayrı `GROUP BY` sorgusunu `UNION ALL` ile birleştirmek yerine tek sorgu, tabloyu bir kere okur.

## FILTER: toplamı seçili satırlardan almak

Bir toplamın yalnızca bazı satırlara bakmasını istiyorsan arkasına `FILTER` yaz:

```sql
SELECT cikis_sube_id,
       COUNT(*)                                    AS hepsi,
       COUNT(*) FILTER (WHERE durum = 'TESLIM')    AS teslim,
       COUNT(*) FILTER (WHERE durum = 'IADE')      AS iade
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

[[9|Dokuzuncu bölümde]] aynı işi `COUNT(CASE WHEN ... THEN 1 END)` ile yapmıştın. İkisi aynı sonucu verir. `FILTER` okuması kolay olandır, `CASE` ise her veritabanında çalışandır.

## Satırlar sütun olsun

Hizmet ve ay için ciroyu istiyorsun ama aylar alt alta değil **yan yana** olsun. Excel'deki özet tablo gibi. Her sütun, kovanın yalnızca bir ayını toplayan bir `FILTER`'dır.

```sahne Aylar yan yana
SELECT hizmet,
       SUM(ucret) FILTER (WHERE ay = '01') AS ocak,
       SUM(ucret) FILTER (WHERE ay = '02') AS subat,
       SUM(ucret) FILTER (WHERE ay = '03') AS mart
FROM  (SELECT hizmet, TO_CHAR(kabul_tarihi, 'MM') AS ay, ucret
       FROM   gonderi)
GROUP  BY hizmet
ORDER  BY hizmet
=== İçerideki sorgu üç sütun verir
koli: 1
isik: SELECT hizmet, TO_CHAR || AS ay || ucret #4
Biri satır başlığı olacak (`hizmet`), biri sütun başlığı (`ay`), biri hücrelere yazılacak (`ucret`).
--- İçerideki sorgu (seçilmiş 8 satır)
SELECT gonderi_id AS "_k", 'g' || EXTRACT(MONTH FROM kabul_tarihi) AS "_t", hizmet, TO_CHAR(kabul_tarihi, 'MM') AS ay, ucret FROM gonderi WHERE gonderi_id IN (1001, 1002, 1005, 1019, 1020, 1037, 1038, 1040) ORDER BY gonderi_id
=== Her (hizmet, ay) ayrı toplanır
koli: 0
isik: SUM(ucret) FILTER (WHERE ay = '01') || SUM(ucret) FILTER (WHERE ay = '02') || SUM(ucret) FILTER (WHERE ay = '03')
Bu kadarı `GROUP BY hizmet, ay` ile aynı.
--- Kovalar
SELECT hizmet || TO_CHAR(kabul_tarihi, 'MM') AS "_k", 'g' || EXTRACT(MONTH FROM kabul_tarihi) AS "_t", hizmet, TO_CHAR(kabul_tarihi, 'MM') AS ay, SUM(ucret) AS toplam FROM gonderi GROUP BY hizmet, TO_CHAR(kabul_tarihi, 'MM'), EXTRACT(MONTH FROM kabul_tarihi) ORDER BY hizmet, ay
=== Ay değerleri sütun başlığına çıkar
koli: 0
isik: AS ocak || AS subat || AS mart || GROUP  BY hizmet
Sekiz satır üçe indi. Şubatta hiç aynı gün kargosu olmadığı için orası `NULL`. Sütun adlarını sen verirsin, hangi değerlerin sütun olacağını önceden bilmen gerekir.
--- Sonuç
sonuc
```

İş yerinde aynı şeyi `CASE` ile yazılmış da göreceksin:

```sql
SELECT hizmet,
       SUM(CASE WHEN TO_CHAR(kabul_tarihi, 'MM') = '01' THEN ucret END) AS ocak,
       SUM(CASE WHEN TO_CHAR(kabul_tarihi, 'MM') = '02' THEN ucret END) AS subat,
       SUM(CASE WHEN TO_CHAR(kabul_tarihi, 'MM') = '03' THEN ucret END) AS mart,
       SUM(ucret)                                                       AS toplam
FROM   gonderi
GROUP  BY hizmet
ORDER  BY hizmet;
```

> [!bilgi] PIVOT nerede?
> Oracle ve SQL Server'daki `PIVOT` ve `UNPIVOT` PostgreSQL'de yok. `tablefunc` eklentisinde `crosstab` diye bir fonksiyon var ama kurulum ister ve sütunların tiplerini elle yazdırır. Çoğu kişi `FILTER` ile yazar.

> [!dikkat] Sütun sayısı baştan bellidir
> SQL'de bir sorgunun kaç sütunu olacağı, sorgu yazılırken bilinmelidir. "Tabloda ne kadar ay varsa o kadar sütun" isteği düz SQL ile olmaz. Sorgu metnini o an üreten bir program gerekir, buna dinamik SQL denir.

## Sütunlar satır olsun

Tersi de gerekir: yan yana duran sütunları alt alta indirmek. Excel'den gelen "Ocak, Şubat, Mart" sütunlu tabloları düzeltirken işine yarar. Her satır için küçük bir `VALUES` tablosu kurarsın, [[13|LATERAL]] de onu satıra bağlar:

```sql
SELECT c.ad, k.kalem, k.tutar
FROM   calisan c
CROSS  JOIN LATERAL (VALUES ('Maaş', c.maas),
                            ('Prim', c.prim)) AS k (kalem, tutar)
WHERE  c.gorev = 'Kurye'
AND    c.calisan_id <= 113
ORDER  BY c.ad, k.kalem;
```

Kaan'ın primi boş, satırı yine de geldi. İstemiyorsan `AND k.tutar IS NOT NULL` ekle.

## STRING_AGG: kovayı tek hücreye yazmak

```sql
SELECT s.ad AS sube,
       COUNT(*) AS kisi,
       STRING_AGG(c.ad, ', ' ORDER BY c.ad) AS ekip
FROM   sube s
JOIN   calisan c ON c.sube_id = s.sube_id
GROUP  BY s.ad
ORDER  BY s.ad;
```

- `', '` araya girecek metindir.
- `ORDER BY` parantezin **içinde**, virgülsüz yazılır ve listenin içindeki sırayı belirler.
- `STRING_AGG(DISTINCT ...)` tekrarları atar. O zaman yalnızca listeye giren sütuna göre sıralayabilirsin.
- Yalnızca metin alır. Sayı dizeceksen önce çevir: `STRING_AGG(calisan_id::text, ', ')`.

> [!bilgi] Dizi olarak da toplayabilirsin
> `ARRAY_AGG(ad ORDER BY ad)` aynı listeyi metin değil **dizi** olarak verir: `{Buse,Pınar,Volkan}`. Dizinin elemanına köşeli parantezle ulaşırsın, `[1]` ilk elemandır. Bir sonraki başlıkta işe yarayacak.

## Kovanın son satırından değer almak

"Her müşteri kaç kargo gönderdi, **sonuncusunun** ücreti neydi?" `MAX(ucret)` bunu vermez, o en pahalısını bulur. Değerleri sıralı bir diziye toplayıp ilkini almak bunu tek satırda çözer:

```sql satir=6
SELECT gonderen_id,
       COUNT(*)          AS kargo,
       MAX(kabul_tarihi) AS son_kabul,
       MAX(ucret)        AS en_pahalisi,
       (ARRAY_AGG(ucret ORDER BY kabul_tarihi DESC))[1] AS sonuncunun_ucreti
FROM   gonderi
GROUP  BY gonderen_id
ORDER  BY gonderen_id;
```

İçeriden dışarıya oku: ücretleri kabul tarihine göre **yeniden eskiye** diz, ilkini al. Baştaki kargonunkini istersen `DESC`'i sil.

Aynı anda kabul edilmiş iki kargo varsa hangisinin öne geçeceği belirsizdir. Sıraya bir sütun daha ekle: `ORDER BY kabul_tarihi DESC, gonderi_id DESC`.

`ARRAY_AGG` kovanın bütün değerlerini belleğe toplar. Kovada binlerce satır varsa [[17|önceki bölümlerdeki]] `ROW_NUMBER` kalıbı ya da `DISTINCT ON` daha iyidir.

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
ipucu: `GROUP BY ROLLUP (TO_CHAR(odeme_tarihi, 'YYYY-MM'), yontem)`
cozum:
SELECT TO_CHAR(odeme_tarihi, 'YYYY-MM') AS ay, yontem, SUM(tutar) AS toplam
FROM   odeme
GROUP  BY ROLLUP (TO_CHAR(odeme_tarihi, 'YYYY-MM'), yontem);
yanlis: Ara toplamlar yok. `ROLLUP` eklemeyi unutmuşsun.
SELECT TO_CHAR(odeme_tarihi, 'YYYY-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY TO_CHAR(odeme_tarihi, 'YYYY-MM'), yontem
yanlis: Ay toplamları yerine **yöntem** toplamları gelmiş. `ROLLUP` sağdan düşürür, sütunların yerini değiştir.
SELECT TO_CHAR(odeme_tarihi, 'YYYY-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY ROLLUP (yontem, TO_CHAR(odeme_tarihi, 'YYYY-MM'))
yanlis: Fazladan yöntem toplamları var. `CUBE` değil `ROLLUP`.
SELECT TO_CHAR(odeme_tarihi, 'YYYY-MM') AS ay, yontem, SUM(tutar) AS toplam FROM odeme GROUP BY CUBE (TO_CHAR(odeme_tarihi, 'YYYY-MM'), yontem)
```

```alistirma 19.2 Durumlar yan yana
Her `hizmet` için kaç kargonun `TESLIM`, kaçının `IADE`, kaçının `YOLDA` olduğunu yan yana getir. Sütunlar: `hizmet`, `teslim`, `iade`, `yolda`. İstersen `FILTER`, istersen `CASE` kullan. Hiç yoksa 0 yazsın.
ipucu: Hizmet başına tek satır, durumlar sütun olacak. Olmayanı 0 gösteren bir sayma yolu seç: `COUNT` bulamayınca 0 verir, `SUM` ise `NULL`.
ipucu: `COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim` ya da `COUNT(*) FILTER (WHERE durum = 'TESLIM') AS teslim` kalıbını üç durum için yaz.
cozum:
SELECT hizmet,
       COUNT(*) FILTER (WHERE durum = 'TESLIM') AS teslim,
       COUNT(*) FILTER (WHERE durum = 'IADE')   AS iade,
       COUNT(*) FILTER (WHERE durum = 'YOLDA')  AS yolda
FROM   gonderi
GROUP  BY hizmet;
yanlis: Olmayanlarda 0 yerine `NULL` var. `SUM(CASE ... END)` yerine `COUNT(CASE ... END)` yaz ya da `ELSE 0` ekle.
SELECT hizmet, SUM(CASE durum WHEN 'TESLIM' THEN 1 END) AS teslim, SUM(CASE durum WHEN 'IADE' THEN 1 END) AS iade, SUM(CASE durum WHEN 'YOLDA' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet
dogru: CASE ile de aynı tablo çıkar.
SELECT hizmet, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim, COUNT(CASE WHEN durum = 'IADE' THEN 1 END) AS iade, COUNT(CASE WHEN durum = 'YOLDA' THEN 1 END) AS yolda FROM gonderi GROUP BY hizmet
```

```alistirma 19.3 Kargonun izi
Numarası 1010 ve altında olan her kargonun `gonderi_id` değerini ve hareketlerini, zaman sırasıyla, aralarında `' > '` olacak şekilde tek hücrede (`iz`) getir. Örnek: `KABUL > AKTARMA > VARIS`.
ipucu: Bir kovadaki metinleri yan yana dizen fonksiyon `STRING_AGG`. Dizme sırasını ayrıca söylemen gerekir.
ipucu: `STRING_AGG(islem, ' > ' ORDER BY zaman)`, sonda `GROUP BY gonderi_id`.
cozum:
SELECT gonderi_id,
       STRING_AGG(islem, ' > ' ORDER BY zaman) AS iz
FROM   hareket
WHERE  gonderi_id <= 1010
GROUP  BY gonderi_id;
ek:
hareket gonderi_id=1005 islem='ARAMA' zaman=TIMESTAMP '2026-03-25 10:00:00'
hareket gonderi_id=1005 islem='NOT' zaman=TIMESTAMP '2026-03-24 10:00:00'
yanlis: Adımlar zamana göre değil alfabeye göre dizilmiş. Parantezin içinde `ORDER BY zaman` olmalı.
SELECT gonderi_id, STRING_AGG(islem, ' > ' ORDER BY islem) AS iz FROM hareket WHERE gonderi_id <= 1010 GROUP BY gonderi_id
```

```alistirma 19.4 Bölge karnesi
Çıkış şubesinin bölgesine göre: `bolge`, kargo sayısı (`kargo`), iade sayısı (`iade`) ve o bölgeden kargo göndermiş müşterilerin **farklı** şehirlerinin alfabetik, `', '` ile ayrılmış listesi (`sehirler`).
ipucu: Üç tablo gerekiyor: kargo, çıkış şubesi (bölge için), gönderen müşteri (şehir için). Hepsi bölge başına tek satıra inecek.
ipucu: `STRING_AGG(DISTINCT m.sehir, ', ' ORDER BY m.sehir)` yazabilirsin.
cozum:
SELECT s.bolge,
       COUNT(*)                                      AS kargo,
       COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END)  AS iade,
       STRING_AGG(DISTINCT m.sehir, ', ' ORDER BY m.sehir) AS sehirler
FROM   gonderi g
JOIN   sube s    ON s.sube_id    = g.cikis_sube_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id
GROUP  BY s.bolge;
yanlis: Şehirler tekrar ediyor, `DISTINCT` ekle.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 END) AS iade, STRING_AGG(m.sehir, ', ' ORDER BY m.sehir) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge
yanlis: İade sayısı kargo sayısıyla aynı. `COUNT(CASE ... ELSE 0 END)` sıfırları da sayar, `ELSE` kısmını sil.
SELECT s.bolge, COUNT(*) AS kargo, COUNT(CASE WHEN g.durum = 'IADE' THEN 1 ELSE 0 END) AS iade, STRING_AGG(DISTINCT m.sehir, ', ' ORDER BY m.sehir) AS sehirler FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY s.bolge
```

```alistirma 19.5 Son hareketi
Her kargo için: `gonderi_id`, hareket sayısı (`adet`), son hareketin zamanı (`son_zaman`) ve o son hareketin `islem` değeri (`son_islem`). Yalnızca numarası 1040 ve üstünde olanlar.
ipucu: Zamanın en büyüğü kolay. İşlemin en büyüğü ise alfabede sonda olandır, sen en son **yapılanı** istiyorsun.
ipucu: `(ARRAY_AGG(islem ORDER BY zaman DESC))[1] AS son_islem`
cozum:
SELECT gonderi_id,
       COUNT(*)   AS adet,
       MAX(zaman) AS son_zaman,
       (ARRAY_AGG(islem ORDER BY zaman DESC))[1] AS son_islem
FROM   hareket
WHERE  gonderi_id >= 1040
GROUP  BY gonderi_id;
yanlis: `son_islem` alfabede sonda olan işlem. İşlemleri zamana göre dizip ilkini alman gerekiyor.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, MAX(islem) AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id
yanlis: Bu, **ilk** hareketin işlemi. Diziyi `DESC` ile yeniden eskiye sırala.
SELECT gonderi_id, COUNT(*) AS adet, MAX(zaman) AS son_zaman, (ARRAY_AGG(islem ORDER BY zaman))[1] AS son_islem FROM hareket WHERE gonderi_id >= 1040 GROUP BY gonderi_id
```
