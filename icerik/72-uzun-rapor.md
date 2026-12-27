---
no: 72
ad: Uzun sorgu yazmak: katman katman rapor
kisim: 3
ozet: On, on beş tabloya giden bir raporu boş sayfadan yazmak. Önce plan, sonra katmanlar, her katmanda sayım. Hizmet dökümü, maaş gideri, izin günleri ve personel dosyası.
---
[[71|Önceki bölümde]] tabloların yolunu buldun. Şimdi uzun olanı **sen** yazacaksın. Uzun sorgu yazmanın sırrı uzun düşünmek değil, işi her biri tek soruya cevap veren küçük katmanlara bölmektir. Kırk tabloya giden bir sorguda da bu değişmez: tabloların yarısı kod tablosudur, kalanı beş on katmana dağılır.

## Önce plan, sonra SQL

İstek şu: "Bir personelin **hizmet dökümü** lazım. Başına gelen her şey tarih sırasıyla dizilsin. Her satırda, **o gün** hangi birimde, hangi unvanla ve kaçıncı derecede olduğu yazsın."

Klavyeye dokunmadan üç soruyu cevapla:

1. **Bir satır ne?** Bir olay. Demek ki omurga kişi değil, olayların listesi.
2. **Olaylar nerede?** Atama, derece, görevlendirme, ödül, ceza. Beş ayrı tablo, tek liste: `UNION ALL`.
3. **Diğer sütunlar nereden gelecek?**

| Sütun | Tablo | Nasıl bulunur? |
|---|---|---|
| birim numarası, unvan | `ik_atama` | olay tarihi, atamanın iki ucunun arasında |
| birimin **o günkü** adı | `ik_birim_ad` | olay tarihi, adın iki ucunun arasında |
| unvanın adı | `ik_unvan` | numarayla |
| derece | `ik_terfi` | olay tarihine kadarki son satır |

Bu tablo planın kendisi. Her satırı bir `JOIN` ya da bir alt sorgu olacak. Birisi sana kocaman bir sorgu verdiğinde de önce bu tabloyu çıkar, yalnızca ters yönden.

## Hizmet dökümü

```sahne İlhan Kutlu'nun hizmet dökümü
WITH olay AS (
  SELECT a.personel_id, a.baslama AS tarih, 1 AS sira,
         'Atama' AS tur, t.ad AS aciklama
  FROM   ik_atama a
  JOIN   ik_atama_tur t ON t.atama_tur_id = a.atama_tur_id
  UNION  ALL
  SELECT personel_id, tarih, 2, 'Derece', derece || '. derece'
  FROM   ik_terfi
  UNION  ALL
  SELECT g.personel_id, g.baslama, 3,
         CASE g.vekalet WHEN 'E' THEN 'Vekalet' ELSE 'Geçici görev' END,
         b.ad || ', ' || v.ad
  FROM   ik_gorevlendirme g
  JOIN   ik_birim b ON b.birim_id = g.birim_id
  JOIN   ik_unvan v ON v.unvan_id = g.unvan_id
  UNION  ALL
  SELECT o.personel_id, o.tarih, 4, 'Ödül', t.ad
  FROM   ik_odul o
  JOIN   ik_odul_tur t ON t.odul_tur_id = o.odul_tur_id
  UNION  ALL
  SELECT c.personel_id, c.tarih, 5, 'Ceza', t.ad
  FROM   ik_ceza c
  JOIN   ik_ceza_tur t ON t.ceza_tur_id = c.ceza_tur_id
),
yer AS (
  SELECT o.*, a.birim_id, a.unvan_id
  FROM   olay o
  LEFT   JOIN ik_atama a
         ON  a.personel_id = o.personel_id
         AND o.tarih BETWEEN a.baslama
                     AND NVL(a.bitis, DATE '9999-12-31')
)
SELECT y.tarih, y.tur, y.aciklama,
       n.ad AS birim, u.ad AS unvan,
       (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih)
        FROM   ik_terfi t
        WHERE  t.personel_id = y.personel_id
        AND    t.tarih <= y.tarih) AS derece
FROM   yer y
JOIN   ik_personel p ON p.personel_id = y.personel_id
LEFT   JOIN ik_birim_ad n
       ON  n.birim_id = y.birim_id
       AND y.tarih BETWEEN n.baslama
                   AND NVL(n.bitis, DATE '9999-12-31')
LEFT   JOIN ik_unvan u ON u.unvan_id = y.unvan_id
WHERE  p.sicil_no = 'MB-1028'
ORDER  BY y.tarih, y.sira
=== İlk katman: olaylar
isik: WITH olay AS ( || UNION  ALL
Beş `SELECT` aynı beş sütunu veriyor. Tablo ne kadar farklı olursa olsun buraya "kim, ne zaman, ne oldu" diye giriyor. `sira`, aynı güne düşen olayların düzenini belirler: önce atama, sonra derece.
--- olay, bir kişi
SELECT o.tarih || o.sira AS "_k", 'g' || o.sira AS "_t", o.tarih, o.sira, o.tur, o.aciklama FROM (SELECT a.personel_id, a.baslama AS tarih, 1 AS sira, 'Atama' AS tur, t.ad AS aciklama FROM ik_atama a JOIN ik_atama_tur t ON t.atama_tur_id = a.atama_tur_id UNION ALL SELECT personel_id, tarih, 2, 'Derece', derece || '. derece' FROM ik_terfi UNION ALL SELECT o.personel_id, o.tarih, 4, 'Ödül', t.ad FROM ik_odul o JOIN ik_odul_tur t ON t.odul_tur_id = o.odul_tur_id) o WHERE o.personel_id = 504 ORDER BY o.tarih, o.sira
=== İkinci katman: o gün neredeydi?
isik: yer AS ( || AND o.tarih BETWEEN a.baslama || AND NVL(a.bitis, DATE '9999-12-31')
Her olay, tarihini içine alan atamayla eşleşir. Süren atamanın bitişi boş, `NVL` onu çok ileri bir tarih yapar ki `BETWEEN` çalışsın. İki uç da dahil, tablonun kuralı da böyle.
--- yer
SELECT o.tarih || o.sira AS "_k", CASE a.birim_id WHEN 12 THEN 'g1' ELSE 'g2' END AS "_t", o.tarih, o.tur, a.birim_id, a.unvan_id, a.baslama, a.bitis FROM (SELECT personel_id, baslama AS tarih, 1 AS sira, 'Atama' AS tur FROM ik_atama UNION ALL SELECT personel_id, tarih, 2, 'Derece' FROM ik_terfi UNION ALL SELECT personel_id, tarih, 4, 'Ödül' FROM ik_odul) o LEFT JOIN ik_atama a ON a.personel_id = o.personel_id AND o.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') WHERE o.personel_id = 504 ORDER BY o.tarih, o.sira
=== Üçüncü katman: numaralar ada dönüşür
isik: LEFT   JOIN ik_birim_ad n || AND y.tarih BETWEEN n.baslama || LEFT   JOIN ik_unvan u ON u.unvan_id = y.unvan_id
12 numaralı birimin adı 1 Temmuz 2019'da değişti. Bugünkü adı `ik_birim`'de, eski adları `ik_birim_ad`'da. Dökümde 2004 satırında **Trafik Müdürlüğü** yazmalı, o gün kapıda o yazıyordu.
--- ik_birim_ad
SELECT 'n' || birim_id || baslama AS "_k", CASE birim_id WHEN 12 THEN 'g1' ELSE 'g2' END AS "_t", birim_id, ad, baslama, bitis FROM ik_birim_ad WHERE birim_id IN (12, 121) ORDER BY birim_id, baslama
=== Derece: son satır
isik: MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) || AND    t.tarih <= y.tarih
`ik_terfi`'de bitiş yok. Olay gününe kadarki son satır geçerli. 2014'teki atamada 3. derece yazar, 1 değil.
--- ik_terfi, 3 Mart 2014'e göre
SELECT 't' || tarih AS "_k", CASE WHEN tarih > DATE '2014-03-03' THEN 'sil' WHEN tarih = DATE '2013-10-06' THEN 'isik' END AS "_t", tarih, derece FROM ik_terfi WHERE personel_id = 504 ORDER BY tarih
=== Sonuç
30 Haziran ve 1 Temmuz 2019'daki iki ödüle bak. Bir gün arayla birim de, birimin adı da, unvan da değişmiş. Rapor bugünkü bilgiyi değil, o günü anlatıyor.
--- Sonuç
sonuc
```

12 ayrı tablo var ama aynı anda düşündüğün hiçbir zaman üçü geçmedi. Katmanların kazancı bu.

## Her katmanı tek başına çalıştır

Uzun sorgu yanlış sonuç verdiğinde bütününe bakarak hata bulunmaz. `WITH` ile yazınca her katmanı tek başına görebilirsin: en sondaki `SELECT`'i geçici olarak değiştir.

```sql ad="Katmanı sayarak denemek"
WITH olay AS (
  SELECT personel_id, baslama AS tarih FROM ik_atama
  UNION  ALL
  SELECT personel_id, tarih FROM ik_terfi
  UNION  ALL
  SELECT personel_id, baslama FROM ik_gorevlendirme
  UNION  ALL
  SELECT personel_id, tarih FROM ik_odul
  UNION  ALL
  SELECT personel_id, tarih FROM ik_ceza
),
yer AS (
  SELECT o.personel_id, o.tarih, a.birim_id
  FROM   olay o
  LEFT   JOIN ik_atama a
         ON  a.personel_id = o.personel_id
         AND o.tarih BETWEEN a.baslama
                     AND NVL(a.bitis, DATE '9999-12-31')
)
SELECT (SELECT COUNT(*) FROM olay) AS olay,
       (SELECT COUNT(*) FROM yer)  AS yer,
       (SELECT COUNT(*) FROM yer WHERE birim_id IS NULL) AS yeri_bos
FROM   dual;
```

`olay` ile `yer` aynı sayı: hiçbir olay iki atamaya birden düşmemiş, hiçbiri kaybolmamış. `yer` daha **büyük** olsaydı üst üste binen iki atama var demekti, daha **küçük** olamaz çünkü `LEFT JOIN` yazdık.

> [!is] Üst üste binen kayıtlar
> Gerçek veride bir kişinin iki ataması aynı güne düşebilir: eskisi kapatılmadan yenisi girilmiştir. Rapor o kişiyi iki kez yazar. `DISTINCT` ile saklama. Önce kayıtları bul, sonra veriyi düzelttir ya da hangisinin geçerli olduğunu bilene sor.

```sql ad="Çakışan atama var mı?" satir=5
SELECT a.personel_id, a.baslama, a.bitis, y.baslama AS yeni_baslama
FROM   ik_atama a
JOIN   ik_atama y ON  y.personel_id = a.personel_id
                  AND y.baslama     > a.baslama
                  AND y.baslama    <= NVL(a.bitis, DATE '9999-12-31');
```

Boş geldi, veri temiz.

## Tarih aralığını kırpmak

"2025'te kaç gün izin kullandı?" sorusu basit görünür. Ama izin 22 Aralık'ta başlayıp 9 Ocak'ta bitebilir. Yalnızca yılın içinde kalan günler sayılmalı. İznin başı ile yılın başından **büyük** olanı, sonu ile yılın sonundan **küçük** olanı al:

```sql ad="Yılın içinde kalan günler"
SELECT i.personel_id, i.baslama, i.bitis,
       i.bitis - i.baslama + 1 AS butun_gun,
       LEAST(i.bitis, DATE '2025-12-31')
       - GREATEST(i.baslama, DATE '2025-01-01') + 1 AS yil_ici
FROM   ik_izin i
WHERE  i.baslama <= DATE '2025-12-31'
AND    i.bitis   >= DATE '2025-01-01'
AND   (i.baslama <  DATE '2025-01-01' OR i.bitis > DATE '2025-12-31');
```

`WHERE`'deki ilk iki satır ezberlenecek kalıp: **iki aralık, biri ötekinin bitişinden önce başlıyorsa kesişir.** Sondaki `+ 1`, iki uç da dahil olduğu için: aynı gün başlayıp biten izin 1 gündür.

## Aynı raporu birçok tarih için

"Bugünkü maaş gideri" yerine "her yılın başındaki maaş gideri" istenirse sorguyu beş kere kopyalama. Tarihleri bir katmana koy, `DATE '2026-01-01'` yazdığın her yere o sütunu yaz:

```sql ad="Her yılın başında geçerli katsayı"
WITH gun AS (
  SELECT ADD_MONTHS(DATE '2022-01-01', 12 * (LEVEL - 1)) AS tarih
  FROM   dual
  CONNECT BY LEVEL <= 5
)
SELECT g.tarih,
       (SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama)
        FROM   ik_katsayi k
        WHERE  k.baslama <= g.tarih) AS katsayi
FROM   gun g
ORDER  BY g.tarih;
```

Bugünün tek bir tarih olduğu raporda da `WITH gun AS (SELECT DATE '2026-03-26' AS tarih FROM dual)` diye bir katman işe yarar. Tarih tek yerde durur, geçen ayın raporu için tek satır değişir.

## Bitti demeden önce

- **Satır sayısı.** Planda "bir satır ne?" diye yazdın. Sayı ona uyuyor mu?
- **Bir kişiyi elle doğrula.** En karışık geçmişi olanı seç: ayrılıp dönen, vekalet eden, derecesi düzeltilen.
- **Boşları ara.** Her sütun için bir kere "burası neden boş?" diye sor. Bazıları doğru, bazıları unutulmuş bir koşul.
- **Değiştirdiysen karşılaştır.** `eski MINUS yeni` ve tersi, [[70]]. bölümdeki gibi.

> [!bilgi] Yavaşsa
> Bu veri küçük, her yazılış anında biter. Gerçek tabloda satır başına çalışan çok sayıda kutu zaman alabilir. Önce doğru yaz, sonra [[46|planına bak]].

```alistirma 72.1 Ödül günündeki hali
Her ödül için `odul_id`, `odul` (türünün adı), `soyad`, ödülün verildiği gündeki `birim` adı, `unvan` ve `derece`. Birimin **o günkü** adı yazsın.
ipucu: Omurga `ik_odul`. Atama ile birim adı tarih aralığıyla, derece ise son satırla bulunur.
ipucu: `o.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')`. Aynısını `ik_birim_ad` için de yaz. Derece: `MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih)`, koşulu `t.tarih <= o.tarih`.
cozum:
SELECT o.odul_id, ot.ad AS odul, p.soyad, n.ad AS birim, u.ad AS unvan,
       (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih)
        FROM   ik_terfi t
        WHERE  t.personel_id = o.personel_id
        AND    t.tarih <= o.tarih) AS derece
FROM   ik_odul o
JOIN   ik_odul_tur ot ON ot.odul_tur_id = o.odul_tur_id
JOIN   ik_personel p  ON p.personel_id  = o.personel_id
JOIN   ik_atama a     ON a.personel_id  = o.personel_id
                     AND o.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
JOIN   ik_unvan u     ON u.unvan_id     = a.unvan_id
JOIN   ik_birim_ad n  ON n.birim_id     = a.birim_id
                     AND o.tarih BETWEEN n.baslama AND NVL(n.bitis, DATE '9999-12-31');
aciklama: Yedi tablo, ödül sayısı kadar satır. Tarih koşullarından biri unutulsaydı satırlar çoğalırdı, bu yüzden önce sayıya bakılır.
ek:
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=20 unvan_id=7 baslama=DATE '2016-06-01' bitis=DATE '2020-05-31'
ik_atama personel_id=951 birim_id=21 unvan_id=13 baslama=DATE '2020-06-01'
ik_terfi personel_id=951 tarih=DATE '2016-06-01' derece=6
ik_terfi personel_id=951 tarih=DATE '2019-06-01' derece=5
ik_terfi personel_id=951 tarih=DATE '2022-06-01' derece=6
ik_odul personel_id=951 tarih=DATE '2018-12-31'
ik_odul personel_id=951 tarih=DATE '2020-05-31'
ik_odul personel_id=951 tarih=DATE '2020-06-01'
yanlis: Bugünkü birim ve unvan gelmiş. Ödül verildiği gün kişi başka yerde olabilir, atamayı ödülün tarihiyle bağla.
SELECT o.odul_id, ot.ad AS odul, p.soyad, n.ad AS birim, u.ad AS unvan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = o.personel_id AND t.tarih <= o.tarih) AS derece FROM ik_odul o JOIN ik_odul_tur ot ON ot.odul_tur_id = o.odul_tur_id JOIN ik_personel p ON p.personel_id = o.personel_id JOIN ik_atama a ON a.personel_id = o.personel_id AND a.bitis IS NULL JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim_ad n ON n.birim_id = a.birim_id AND n.bitis IS NULL
yanlis: Birimin bugünkü adı yazılmış. O günkü ad `ik_birim_ad` tablosunda.
SELECT o.odul_id, ot.ad AS odul, p.soyad, n.ad AS birim, u.ad AS unvan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = o.personel_id AND t.tarih <= o.tarih) AS derece FROM ik_odul o JOIN ik_odul_tur ot ON ot.odul_tur_id = o.odul_tur_id JOIN ik_personel p ON p.personel_id = o.personel_id JOIN ik_atama a ON a.personel_id = o.personel_id AND o.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim n ON n.birim_id = a.birim_id
yanlis: Derece sütununda bugünkü derece var. Derece kaydını da ödül tarihiyle sınırla.
SELECT o.odul_id, ot.ad AS odul, p.soyad, n.ad AS birim, u.ad AS unvan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = o.personel_id) AS derece FROM ik_odul o JOIN ik_odul_tur ot ON ot.odul_tur_id = o.odul_tur_id JOIN ik_personel p ON p.personel_id = o.personel_id JOIN ik_atama a ON a.personel_id = o.personel_id AND o.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim_ad n ON n.birim_id = a.birim_id AND o.tarih BETWEEN n.baslama AND NVL(n.bitis, DATE '9999-12-31')
```

```alistirma 72.2 Bugün fiilen ne yapıyor?
Bugün çalışan herkes için `sicil_no`, `birim`, `unvan` ve `kaynak`. Kişinin bugün geçerli bir görevlendirmesi varsa birim ve unvan **oradan** gelsin, `kaynak` `Görevlendirme` olsun. Yoksa atamasından gelsin, `kaynak` `Kadro` olsun.
ipucu: Atama `JOIN`, görevlendirme `LEFT JOIN`, ikisinde de bugünün koşulu var. Birim ve unvan tablolarına hangi numarayla gideceksin?
ipucu: Numarayı seçtikten **sonra** ada dönüştür: `JOIN ik_birim b ON b.birim_id = NVL(g.birim_id, a.birim_id)`. `ik_unvan` için de aynısı.
cozum:
SELECT p.sicil_no, b.ad AS birim, u.ad AS unvan,
       NVL2(g.gorevlendirme_id, 'Görevlendirme', 'Kadro') AS kaynak
FROM   ik_personel p
JOIN   ik_atama a ON a.personel_id = p.personel_id
                 AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
LEFT   JOIN ik_gorevlendirme g ON g.personel_id = p.personel_id
                 AND DATE '2026-03-26' BETWEEN g.baslama AND NVL(g.bitis, DATE '9999-12-31')
JOIN   ik_birim b ON b.birim_id = NVL(g.birim_id, a.birim_id)
JOIN   ik_unvan u ON u.unvan_id = NVL(g.unvan_id, a.unvan_id);
aciklama: Kod tablosuna iki kere gidip iki adı `NVL` ile birleştirmek de olurdu. Numarayı önce seçmek hem kısa hem de birim ile unvanın aynı kayıttan gelmesini garantiler.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_gorevlendirme personel_id=951 baslama=DATE '2026-03-02' bitis=DATE '2026-03-26'
ik_personel personel_id=952
ik_atama personel_id=952
ik_gorevlendirme personel_id=952 baslama=DATE '2026-04-01'
ik_personel personel_id=953 ayrilis=DATE '2026-02-27'
ik_atama personel_id=953 bitis=DATE '2026-02-27'
ik_gorevlendirme personel_id=953 baslama=DATE '2026-01-05'
yanlis: Görevlendirmesi olmayanlar kaybolmuş. `ik_gorevlendirme` `LEFT JOIN` ile gelmeli, tarih koşulu da `ON`'da durmalı.
SELECT p.sicil_no, b.ad AS birim, u.ad AS unvan, 'Görevlendirme' AS kaynak FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN ik_gorevlendirme g ON g.personel_id = p.personel_id JOIN ik_birim b ON b.birim_id = NVL(g.birim_id, a.birim_id) JOIN ik_unvan u ON u.unvan_id = NVL(g.unvan_id, a.unvan_id) WHERE DATE '2026-03-26' BETWEEN g.baslama AND NVL(g.bitis, DATE '9999-12-31')
yanlis: Süresi dolmuş görevlendirmeler de sayılmış. Görevlendirmenin de bugün geçerli olması gerekir.
SELECT p.sicil_no, b.ad AS birim, u.ad AS unvan, NVL2(g.gorevlendirme_id, 'Görevlendirme', 'Kadro') AS kaynak FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN ik_gorevlendirme g ON g.personel_id = p.personel_id JOIN ik_birim b ON b.birim_id = NVL(g.birim_id, a.birim_id) JOIN ik_unvan u ON u.unvan_id = NVL(g.unvan_id, a.unvan_id)
yanlis: Yalnızca bitişi boş görevlendirmelere bakılmış. Nisan sonunda bitecek olan bugün hâlâ geçerli.
SELECT p.sicil_no, b.ad AS birim, u.ad AS unvan, NVL2(g.gorevlendirme_id, 'Görevlendirme', 'Kadro') AS kaynak FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN ik_gorevlendirme g ON g.personel_id = p.personel_id AND g.bitis IS NULL JOIN ik_birim b ON b.birim_id = NVL(g.birim_id, a.birim_id) JOIN ik_unvan u ON u.unvan_id = NVL(g.unvan_id, a.unvan_id)
```

```alistirma 72.3 Yıl yıl maaş gideri
2022'den 2026'ya kadar her 1 Ocak için `tarih`, o gün çalışan `kisi` sayısı ve toplam aylık maaş `toplam`. Bir kişinin maaşı: (derecesinin `puan`'ı + unvanının `ek_puan`'ı) × katsayı. Derece, unvan ve katsayının hepsi **o gün** geçerli olan olsun.
ipucu: Beş tarihi `gun` adında bir katmana koy. Sonraki katmanın bir satırı "bir tarihte bir kişi" olsun, gruplama en sonda.
ipucu: `FROM gun g JOIN ik_atama a ON g.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')`. Derece ve katsayı için iki ayrı `KEEP` kutusu: `t.tarih <= g.tarih` ve `k.baslama <= g.tarih`.
cozum:
WITH gun AS (
  SELECT ADD_MONTHS(DATE '2022-01-01', 12 * (LEVEL - 1)) AS tarih
  FROM   dual
  CONNECT BY LEVEL <= 5
),
kisi AS (
  SELECT g.tarih, a.personel_id, u.ek_puan,
         (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih)
          FROM   ik_terfi t
          WHERE  t.personel_id = a.personel_id
          AND    t.tarih <= g.tarih) AS derece,
         (SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama)
          FROM   ik_katsayi k
          WHERE  k.baslama <= g.tarih) AS katsayi
  FROM   gun g
  JOIN   ik_atama a ON g.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
  JOIN   ik_unvan u ON u.unvan_id = a.unvan_id
)
SELECT k.tarih, COUNT(*) AS kisi, SUM((d.puan + k.ek_puan) * k.katsayi) AS toplam
FROM   kisi k
LEFT   JOIN ik_derece d ON d.derece = k.derece
GROUP  BY k.tarih;
aciklama: Kişi sayısı neredeyse aynı kalırken gider katlanıyor, farkı katsayı yapıyor. Üç ayrı geçmiş tek satırda buluştu: atama, derece ve katsayı.
ek:
ik_personel personel_id=951
ik_atama personel_id=951 unvan_id=7 baslama=DATE '2020-06-01' bitis=DATE '2023-12-31'
ik_atama personel_id=951 unvan_id=13 baslama=DATE '2024-01-01' bitis=DATE '2025-06-30'
ik_terfi personel_id=951 tarih=DATE '2020-06-01' derece=6
ik_terfi personel_id=951 tarih=DATE '2023-01-01' derece=5
ik_terfi personel_id=951 tarih=DATE '2025-03-01' derece=6
yanlis: Her yıla bugünkü katsayı uygulanmış. Katsayıyı da o tarihe göre seç.
WITH gun AS (SELECT ADD_MONTHS(DATE '2022-01-01', 12 * (LEVEL - 1)) AS tarih FROM dual CONNECT BY LEVEL <= 5), kisi AS (SELECT g.tarih, a.personel_id, u.ek_puan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = a.personel_id AND t.tarih <= g.tarih) AS derece, (SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama) FROM ik_katsayi k) AS katsayi FROM gun g JOIN ik_atama a ON g.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_unvan u ON u.unvan_id = a.unvan_id) SELECT k.tarih, COUNT(*) AS kisi, SUM((d.puan + k.ek_puan) * k.katsayi) AS toplam FROM kisi k LEFT JOIN ik_derece d ON d.derece = k.derece GROUP BY k.tarih
yanlis: Derece her yıl için bugünkü derece. Eski yılların gideri olduğundan yüksek çıkıyor.
WITH gun AS (SELECT ADD_MONTHS(DATE '2022-01-01', 12 * (LEVEL - 1)) AS tarih FROM dual CONNECT BY LEVEL <= 5), kisi AS (SELECT g.tarih, a.personel_id, u.ek_puan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = a.personel_id) AS derece, (SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama) FROM ik_katsayi k WHERE k.baslama <= g.tarih) AS katsayi FROM gun g JOIN ik_atama a ON g.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_unvan u ON u.unvan_id = a.unvan_id) SELECT k.tarih, COUNT(*) AS kisi, SUM((d.puan + k.ek_puan) * k.katsayi) AS toplam FROM kisi k LEFT JOIN ik_derece d ON d.derece = k.derece GROUP BY k.tarih
yanlis: 1 Ocak'ta yürürlüğe giren katsayı sayılmamış. O gün de dahil: `<=`.
WITH gun AS (SELECT ADD_MONTHS(DATE '2022-01-01', 12 * (LEVEL - 1)) AS tarih FROM dual CONNECT BY LEVEL <= 5), kisi AS (SELECT g.tarih, a.personel_id, u.ek_puan, (SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) FROM ik_terfi t WHERE t.personel_id = a.personel_id AND t.tarih <= g.tarih) AS derece, (SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama) FROM ik_katsayi k WHERE k.baslama < g.tarih) AS katsayi FROM gun g JOIN ik_atama a ON g.tarih BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_unvan u ON u.unvan_id = a.unvan_id) SELECT k.tarih, COUNT(*) AS kisi, SUM((d.puan + k.ek_puan) * k.katsayi) AS toplam FROM kisi k LEFT JOIN ik_derece d ON d.derece = k.derece GROUP BY k.tarih
```

```alistirma 72.4 2025'in izin günleri
Bugün çalışan herkes için `sicil_no` ve `gun`: 2025 yılına düşen **ücretli** izin günlerinin toplamı. İznin yıl dışında kalan günleri sayılmasın, iki uç da dahil, hafta sonları da sayılıyor. Hiç izni olmayan 0 ile gelsin.
ipucu: Üç iş var: yılla kesişen izinleri seç, her birini yılın içine kırp, kişi başına topla. Sonra çalışanlara `LEFT JOIN`.
ipucu: `LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01') + 1`. Ücretli olup olmadığı `ik_izin_tur.ucretli` sütununda.
cozum:
SELECT p.sicil_no, NVL(z.gun, 0) AS gun
FROM   ik_personel p
JOIN   ik_atama a ON a.personel_id = p.personel_id
                 AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
LEFT   JOIN (SELECT i.personel_id,
                    SUM(LEAST(i.bitis, DATE '2025-12-31')
                        - GREATEST(i.baslama, DATE '2025-01-01') + 1) AS gun
             FROM   ik_izin i
             JOIN   ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id
             WHERE  t.ucretli  = 'E'
             AND    i.baslama <= DATE '2025-12-31'
             AND    i.bitis   >= DATE '2025-01-01'
             GROUP  BY i.personel_id) z ON z.personel_id = p.personel_id;
aciklama: Yılbaşını aşan izinler var. Kırpılmasalar fazla sayılırlardı, `EXTRACT(YEAR FROM baslama) = 2025` yazılsa 2024'te başlayanlar hiç sayılmazdı.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_izin personel_id=951 baslama=DATE '2024-12-30' bitis=DATE '2025-01-01'
ik_izin personel_id=951 baslama=DATE '2025-12-31' bitis=DATE '2026-01-05'
ik_izin personel_id=951 izin_tur_id=4 baslama=DATE '2025-03-03' bitis=DATE '2025-04-01'
ik_personel personel_id=952
ik_atama personel_id=952
ik_izin personel_id=952 baslama=DATE '2024-12-02' bitis=DATE '2026-01-09'
yanlis: Yıl sınırını aşan iznin bütün günleri sayılmış. `LEAST` ve `GREATEST` ile yılın içine kırp.
SELECT p.sicil_no, NVL(z.gun, 0) AS gun FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN (SELECT i.personel_id, SUM(i.bitis - i.baslama + 1) AS gun FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id WHERE t.ucretli = 'E' AND i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01' GROUP BY i.personel_id) z ON z.personel_id = p.personel_id
yanlis: Yalnızca 2025'te **başlayan** izinler alınmış. 2024'te başlayıp ocakta süren izin kaçıyor.
SELECT p.sicil_no, NVL(z.gun, 0) AS gun FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN (SELECT i.personel_id, SUM(LEAST(i.bitis, DATE '2025-12-31') - i.baslama + 1) AS gun FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id WHERE t.ucretli = 'E' AND EXTRACT(YEAR FROM i.baslama) = 2025 GROUP BY i.personel_id) z ON z.personel_id = p.personel_id
yanlis: Bir gün eksik sayılıyor. İki uç da izne dahil olduğu için farkın sonuna `+ 1` gerekir.
SELECT p.sicil_no, NVL(z.gun, 0) AS gun FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN (SELECT i.personel_id, SUM(LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01')) AS gun FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id WHERE t.ucretli = 'E' AND i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01' GROUP BY i.personel_id) z ON z.personel_id = p.personel_id
yanlis: Ücretsiz izinler de toplanmış. İznin türüne bak.
SELECT p.sicil_no, NVL(z.gun, 0) AS gun FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') LEFT JOIN (SELECT i.personel_id, SUM(LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01') + 1) AS gun FROM ik_izin i WHERE i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01' GROUP BY i.personel_id) z ON z.personel_id = p.personel_id
```

```alistirma 72.5 Derecesi yükselecekler
Bugün çalışan ve derece kaydı olan herkes için `sicil_no`, bugünkü `derece`, `hak_tarihi` ve `durum`. `hak_tarihi`: son derece tarihinin üstüne o derecenin `bekleme_yil`'ı kadar yıl. `durum` şu sırayla belirlensin: 1. derecedeyse `Son derece`; son derecesinden **sonra** verilmiş ve silinmemiş bir cezası varsa `Ceza bekletiyor`; `hak_tarihi` bugün ya da daha önceyse `Hakkı doldu`; değilse `Bekliyor`.
ipucu: İki katman yeter: `son` (kişi başına son derece ve tarihi), üstüne `CASE`. Sıra önemli, `CASE` ilk tutan kolda durur.
ipucu: Yıl eklemek için `ADD_MONTHS(tarih, 12 * bekleme_yil)`. 1. derecede bekleme boş olduğu için sonuç da kendiliğinden boş kalır. Ceza için `EXISTS`: `c.silinme IS NULL AND c.tarih > s.tarih`.
cozum:
WITH son AS (
  SELECT personel_id, MAX(tarih) AS tarih,
         MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece
  FROM   ik_terfi
  WHERE  tarih <= DATE '2026-03-26'
  GROUP  BY personel_id
)
SELECT p.sicil_no, s.derece,
       ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) AS hak_tarihi,
       CASE
         WHEN s.derece = 1 THEN 'Son derece'
         WHEN EXISTS (SELECT 1
                      FROM   ik_ceza c
                      WHERE  c.personel_id = s.personel_id
                      AND    c.silinme IS NULL
                      AND    c.tarih > s.tarih) THEN 'Ceza bekletiyor'
         WHEN ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) <= DATE '2026-03-26' THEN 'Hakkı doldu'
         ELSE 'Bekliyor'
       END AS durum
FROM   ik_personel p
JOIN   ik_atama a  ON a.personel_id = p.personel_id
                  AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
JOIN   son s       ON s.personel_id = p.personel_id
JOIN   ik_derece d ON d.derece      = s.derece;
aciklama: Cezayı `JOIN` ile bağlasaydın iki cezası olan kişi iki satır olurdu. Yalnızca "var mı?" diye soruyorsan `EXISTS`.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_terfi personel_id=951 tarih=DATE '2020-06-01' derece=7
ik_terfi personel_id=951 tarih=DATE '2022-06-01' derece=8
ik_ceza personel_id=951 tarih=DATE '2023-01-09'
ik_ceza personel_id=951 tarih=DATE '2024-01-08'
ik_personel personel_id=952
ik_atama personel_id=952
ik_terfi personel_id=952 tarih=DATE '2023-03-26' derece=7
ik_ceza personel_id=952 tarih=DATE '2024-01-08' silinme=DATE '2026-01-08'
ik_ceza personel_id=952 tarih=DATE '2022-01-10'
ik_terfi personel_id=952 tarih=DATE '2026-03-27' derece=6
ik_personel personel_id=953
ik_atama personel_id=953
ik_terfi personel_id=953 tarih=DATE '2023-03-27' derece=7
yanlis: Silinmiş ya da son dereceden önce verilmiş cezalar da engel sayılmış. İki koşulu da ekle.
WITH son AS (SELECT personel_id, MAX(tarih) AS tarih, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id) SELECT p.sicil_no, s.derece, ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) AS hak_tarihi, CASE WHEN s.derece = 1 THEN 'Son derece' WHEN EXISTS (SELECT 1 FROM ik_ceza c WHERE c.personel_id = s.personel_id) THEN 'Ceza bekletiyor' WHEN ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) <= DATE '2026-03-26' THEN 'Hakkı doldu' ELSE 'Bekliyor' END AS durum FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN son s ON s.personel_id = p.personel_id JOIN ik_derece d ON d.derece = s.derece
yanlis: `CASE` kollarının sırası yanlış. Hakkı dolmuş ama cezası olan kişi `Hakkı doldu` diye çıkıyor.
WITH son AS (SELECT personel_id, MAX(tarih) AS tarih, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id) SELECT p.sicil_no, s.derece, ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) AS hak_tarihi, CASE WHEN s.derece = 1 THEN 'Son derece' WHEN ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) <= DATE '2026-03-26' THEN 'Hakkı doldu' WHEN EXISTS (SELECT 1 FROM ik_ceza c WHERE c.personel_id = s.personel_id AND c.silinme IS NULL AND c.tarih > s.tarih) THEN 'Ceza bekletiyor' ELSE 'Bekliyor' END AS durum FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN son s ON s.personel_id = p.personel_id JOIN ik_derece d ON d.derece = s.derece
yanlis: Bugünkü derece diye en küçük derece alınmış. Tarihi en yeni satırın derecesi gerekli.
WITH son AS (SELECT personel_id, MAX(tarih) AS tarih, MIN(derece) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id) SELECT p.sicil_no, s.derece, ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) AS hak_tarihi, CASE WHEN s.derece = 1 THEN 'Son derece' WHEN EXISTS (SELECT 1 FROM ik_ceza c WHERE c.personel_id = s.personel_id AND c.silinme IS NULL AND c.tarih > s.tarih) THEN 'Ceza bekletiyor' WHEN ADD_MONTHS(s.tarih, 12 * d.bekleme_yil) <= DATE '2026-03-26' THEN 'Hakkı doldu' ELSE 'Bekliyor' END AS durum FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN son s ON s.personel_id = p.personel_id JOIN ik_derece d ON d.derece = s.derece
```

```alistirma 72.6 Olmayan kaydı bulmak
Bugün çalışan herkes bütün **zorunlu** eğitimleri almış ve süresi geçmemiş olmalı. Eksikleri listele: `sicil_no`, `egitim`, `son_tarih` ve `durum`. Hiç almadıysa `son_tarih` boş, `durum` `Hiç almadı`. Aldıysa ama son aldığı günün üstünden `gecerlilik_yil` geçtiyse (bugün dolduysa da) `Süresi doldu`. Geçerlilik yılı boş olan eğitimin süresi dolmaz. Tamam olanlar listede olmasın.
ipucu: Olmayan satırı `JOIN` ile bulamazsın. Önce **olması gereken** listeyi kur: her çalışan × her zorunlu eğitim, yani `CROSS JOIN`.
ipucu: O listeye kişi ve eğitim başına `MAX(tarih)`'i `LEFT JOIN` ile bağla. Sonra tarihi boş olanları ya da `ADD_MONTHS(son_tarih, 12 * gecerlilik_yil) <= DATE '2026-03-26'` olanları bırak.
cozum:
WITH gereken AS (
  SELECT p.personel_id, p.sicil_no, e.egitim_id, e.ad, e.gecerlilik_yil
  FROM   ik_personel p
  JOIN   ik_atama a ON a.personel_id = p.personel_id
                   AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
  CROSS  JOIN ik_egitim e
  WHERE  e.zorunlu = 'E'
),
alinan AS (
  SELECT personel_id, egitim_id, MAX(tarih) AS son_tarih
  FROM   ik_egitim_kaydi
  WHERE  tarih <= DATE '2026-03-26'
  GROUP  BY personel_id, egitim_id
)
SELECT g.sicil_no, g.ad AS egitim, a.son_tarih,
       CASE WHEN a.son_tarih IS NULL THEN 'Hiç almadı' ELSE 'Süresi doldu' END AS durum
FROM   gereken g
LEFT   JOIN alinan a ON a.personel_id = g.personel_id
                    AND a.egitim_id   = g.egitim_id
WHERE  a.son_tarih IS NULL
OR     ADD_MONTHS(a.son_tarih, 12 * g.gecerlilik_yil) <= DATE '2026-03-26';
aciklama: "Eksik olan ne?" diye soran raporların hepsi böyle kurulur: olması gerekenler, olanlar ve ikisinin farkı.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_egitim_kaydi personel_id=951 egitim_id=1 tarih=DATE '2020-06-15'
ik_egitim_kaydi personel_id=951 egitim_id=1 tarih=DATE '2023-03-26'
ik_egitim_kaydi personel_id=951 egitim_id=2 tarih=DATE '2020-06-15' puan=NULL
ik_personel personel_id=952
ik_atama personel_id=952
ik_egitim_kaydi personel_id=952 egitim_id=1 tarih=DATE '2020-06-15'
ik_egitim_kaydi personel_id=952 egitim_id=1 tarih=DATE '2025-06-16'
ik_egitim_kaydi personel_id=951 egitim_id=1 tarih=DATE '2026-03-27'
yanlis: Hiç almamış olanlar listede yok. Var olan kayıtlardan yola çıkarsan olmayanı göremezsin, önce `CROSS JOIN` ile gerekenleri kur.
SELECT p.sicil_no, e.ad AS egitim, MAX(k.tarih) AS son_tarih, 'Süresi doldu' AS durum FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_egitim_kaydi k ON k.personel_id = p.personel_id JOIN ik_egitim e ON e.egitim_id = k.egitim_id AND e.zorunlu = 'E' GROUP BY p.sicil_no, e.ad, e.gecerlilik_yil HAVING ADD_MONTHS(MAX(k.tarih), 12 * e.gecerlilik_yil) <= DATE '2026-03-26'
yanlis: Eğitimi yenilemiş kişinin eski kaydı da listelenmiş. Kişi ve eğitim başına yalnızca **son** tarihe bak.
SELECT p.sicil_no, e.ad AS egitim, k.tarih AS son_tarih, CASE WHEN k.tarih IS NULL THEN 'Hiç almadı' ELSE 'Süresi doldu' END AS durum FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') CROSS JOIN ik_egitim e LEFT JOIN ik_egitim_kaydi k ON k.personel_id = p.personel_id AND k.egitim_id = e.egitim_id WHERE e.zorunlu = 'E' AND (k.tarih IS NULL OR ADD_MONTHS(k.tarih, 12 * e.gecerlilik_yil) <= DATE '2026-03-26')
```

```alistirma 72.7 Sayı doğru, içi yanlış
Bu rapor **30 Haziran 2018** günü çalışan herkesi, birimin **o günkü** adını, unvanını ve o günkü derecesini vermeliydi. Satır sayısı doğru, hata mesajı yok, ama **iki sütun** yanlış. Bul ve düzelt.
baslangic:
CREATE OR REPLACE VIEW cevap AS
WITH gun AS (
  SELECT DATE '2018-06-30' AS tarih FROM dual
),
kadro AS (
  SELECT g.tarih, a.personel_id, a.birim_id, a.unvan_id
  FROM   gun g
  JOIN   ik_atama a ON g.tarih BETWEEN a.baslama
                               AND NVL(a.bitis, DATE '9999-12-31')
),
son_derece AS (
  SELECT t.personel_id,
         MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece
  FROM   ik_terfi t
  GROUP  BY t.personel_id
)
SELECT p.sicil_no, p.soyad, b.ad AS birim, u.ad AS unvan, s.derece
FROM   kadro k
JOIN   ik_personel p     ON p.personel_id = k.personel_id
JOIN   ik_unvan u        ON u.unvan_id    = k.unvan_id
JOIN   ik_birim b        ON b.birim_id    = k.birim_id
LEFT   JOIN son_derece s ON s.personel_id = k.personel_id
;
ipucu: Her katman için sor: "burada 30 Haziran 2018 geçiyor mu?" Geçmeyen katman bugünü anlatıyor olabilir.
ipucu: `son_derece` bütün derece kayıtlarına bakıyor, `t.tarih <= DATE '2018-06-30'` gerekir. Birimin adı da `ik_birim_ad`'dan, o günü içine alan satırdan gelmeli.
cozum:
WITH gun AS (
  SELECT DATE '2018-06-30' AS tarih FROM dual
),
kadro AS (
  SELECT g.tarih, a.personel_id, a.birim_id, a.unvan_id
  FROM   gun g
  JOIN   ik_atama a ON g.tarih BETWEEN a.baslama
                               AND NVL(a.bitis, DATE '9999-12-31')
),
son_derece AS (
  SELECT t.personel_id,
         MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece
  FROM   ik_terfi t
  JOIN   gun g ON t.tarih <= g.tarih
  GROUP  BY t.personel_id
)
SELECT p.sicil_no, p.soyad, n.ad AS birim, u.ad AS unvan, s.derece
FROM   kadro k
JOIN   ik_personel p     ON p.personel_id = k.personel_id
JOIN   ik_unvan u        ON u.unvan_id    = k.unvan_id
JOIN   ik_birim_ad n     ON n.birim_id    = k.birim_id
                        AND k.tarih BETWEEN n.baslama AND NVL(n.bitis, DATE '9999-12-31')
LEFT   JOIN son_derece s ON s.personel_id = k.personel_id;
aciklama: Geçmişe dönük raporlarda en sık görülen hata: tarih bir katmana uygulanır, ötekine unutulur. Satır sayısı tuttuğu için kimse şüphelenmez.
ek:
ik_birim birim_id=951 ad='Yeni Ad Şefliği' acilis=DATE '2015-01-05'
ik_birim_ad birim_id=951 ad='Eski Ad Şefliği' baslama=DATE '2015-01-05' bitis=DATE '2018-06-30'
ik_birim_ad birim_id=951 ad='Yeni Ad Şefliği' baslama=DATE '2018-07-01'
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=951 baslama=DATE '2016-06-01' bitis=DATE '2018-06-30'
ik_terfi personel_id=951 tarih=DATE '2018-06-30' derece=6
ik_terfi personel_id=951 tarih=DATE '2018-07-02' derece=5
ik_personel personel_id=952
ik_atama personel_id=952 birim_id=951 baslama=DATE '2018-06-30' bitis=DATE '2018-07-31'
yanlis: Derece düzelmiş ama birimin hâlâ bugünkü adı geliyor.
WITH gun AS (SELECT DATE '2018-06-30' AS tarih FROM dual), son_derece AS (SELECT t.personel_id, MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece FROM ik_terfi t JOIN gun g ON t.tarih <= g.tarih GROUP BY t.personel_id) SELECT p.sicil_no, p.soyad, b.ad AS birim, u.ad AS unvan, s.derece FROM gun g JOIN ik_atama k ON g.tarih BETWEEN k.baslama AND NVL(k.bitis, DATE '9999-12-31') JOIN ik_personel p ON p.personel_id = k.personel_id JOIN ik_unvan u ON u.unvan_id = k.unvan_id JOIN ik_birim b ON b.birim_id = k.birim_id LEFT JOIN son_derece s ON s.personel_id = k.personel_id
yanlis: Birim adı düzelmiş ama derece hâlâ bugünkü derece.
WITH gun AS (SELECT DATE '2018-06-30' AS tarih FROM dual), son_derece AS (SELECT t.personel_id, MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece FROM ik_terfi t GROUP BY t.personel_id) SELECT p.sicil_no, p.soyad, n.ad AS birim, u.ad AS unvan, s.derece FROM gun g JOIN ik_atama k ON g.tarih BETWEEN k.baslama AND NVL(k.bitis, DATE '9999-12-31') JOIN ik_personel p ON p.personel_id = k.personel_id JOIN ik_unvan u ON u.unvan_id = k.unvan_id JOIN ik_birim_ad n ON n.birim_id = k.birim_id AND g.tarih BETWEEN n.baslama AND NVL(n.bitis, DATE '9999-12-31') LEFT JOIN son_derece s ON s.personel_id = k.personel_id
```

```alistirma 72.8 Personel dosyası
Bölümün büyük finali. Bugün çalışan herkes için tek satırda:
`sicil_no`, `ad_soyad` (arada boşluk), `birim`, `ust_birim`, `unvan`, `vekalet` (bugün vekaleten baktığı birimin adı), `derece`, `maas` (72.3'teki kural, bugüne göre), `duzey` ve `okul` (en yüksek düzeydeki öğrenim, eşitlikte mezuniyeti yeni olan), `dogum_ili`, `izin_2025` (72.4'teki ücretli gün), `odul` (sayı), `ceza` (silinmemiş ceza sayısı) ve `son_puan` (en son yılın değerlendirme puanı).
Sayılar yoksa 0, diğerleri yoksa boş. Derece kaydı olmayanın maaşı da boş.
ipucu: Hepsini birden yazma. Önce `kadro` katmanını kur ve 44 satır geldiğini gör. Sonra her seferinde bir katman ekle, sayı hep 44 kalsın.
ipucu: Birden çok satırı olabilen her tablo için ayrı katman: `derece`, `ogrenim`, `izin`, `odul`, `ceza`, `puan`. Her biri kişi başına **tek** satır versin, hepsi `LEFT JOIN` ile bağlansın.
ipucu: `ik_katsayi` kişiye bağlı değil. `SELECT` satırında tek değer veren bir kutu olarak yaz ya da tek satırlık bir katman yapıp `CROSS JOIN` ile ekle.
cozum:
WITH gun AS (
  SELECT DATE '2026-03-26' AS bugun,
         DATE '2025-01-01' AS yil_basi,
         DATE '2025-12-31' AS yil_sonu
  FROM   dual
),
katsayi AS (
  SELECT MAX(k.katsayi) KEEP (DENSE_RANK LAST ORDER BY k.baslama) AS katsayi
  FROM   ik_katsayi k
  JOIN   gun g ON k.baslama <= g.bugun
),
kadro AS (
  SELECT a.personel_id, a.birim_id, a.unvan_id
  FROM   ik_atama a
  JOIN   gun g ON g.bugun BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31')
),
vekil AS (
  SELECT v.personel_id, b.ad AS birim
  FROM   ik_gorevlendirme v
  JOIN   gun g      ON g.bugun BETWEEN v.baslama AND NVL(v.bitis, DATE '9999-12-31')
  JOIN   ik_birim b ON b.birim_id = v.birim_id
  WHERE  v.vekalet = 'E'
),
derece AS (
  SELECT t.personel_id,
         MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece
  FROM   ik_terfi t
  JOIN   gun g ON t.tarih <= g.bugun
  GROUP  BY t.personel_id
),
ogrenim AS (
  SELECT o.personel_id, d.ad AS duzey, k.ad AS okul,
         ROW_NUMBER() OVER (PARTITION BY o.personel_id
                            ORDER BY o.duzey_id DESC, o.mezuniyet_yili DESC) AS sira
  FROM   ik_ogrenim o
  JOIN   ik_duzey d ON d.duzey_id = o.duzey_id
  JOIN   ik_okul  k ON k.okul_id  = o.okul_id
),
izin AS (
  SELECT i.personel_id,
         SUM(LEAST(i.bitis, g.yil_sonu) - GREATEST(i.baslama, g.yil_basi) + 1) AS gun
  FROM   ik_izin i
  JOIN   ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id AND t.ucretli = 'E'
  JOIN   gun g         ON i.baslama <= g.yil_sonu AND i.bitis >= g.yil_basi
  GROUP  BY i.personel_id
),
odul AS (
  SELECT personel_id, COUNT(*) AS adet FROM ik_odul GROUP BY personel_id
),
ceza AS (
  SELECT personel_id, COUNT(*) AS adet
  FROM   ik_ceza
  WHERE  silinme IS NULL
  GROUP  BY personel_id
),
puan AS (
  SELECT personel_id, MAX(puan) KEEP (DENSE_RANK LAST ORDER BY yil) AS puan
  FROM   ik_degerlendirme
  GROUP  BY personel_id
)
SELECT p.sicil_no,
       p.ad || ' ' || p.soyad AS ad_soyad,
       b.ad                   AS birim,
       ust.ad                 AS ust_birim,
       u.ad                   AS unvan,
       v.birim                AS vekalet,
       d.derece,
       (kd.puan + u.ek_puan) * ks.katsayi AS maas,
       o.duzey,
       o.okul,
       il.ad                  AS dogum_ili,
       NVL(iz.gun, 0)         AS izin_2025,
       NVL(od.adet, 0)        AS odul,
       NVL(cz.adet, 0)        AS ceza,
       pn.puan                AS son_puan
FROM   kadro k
CROSS  JOIN katsayi ks
JOIN   ik_personel p       ON p.personel_id  = k.personel_id
JOIN   ik_birim b          ON b.birim_id     = k.birim_id
LEFT   JOIN ik_birim ust   ON ust.birim_id   = b.ust_birim_id
JOIN   ik_unvan u          ON u.unvan_id     = k.unvan_id
LEFT   JOIN vekil v        ON v.personel_id  = k.personel_id
LEFT   JOIN derece d       ON d.personel_id  = k.personel_id
LEFT   JOIN ik_derece kd   ON kd.derece      = d.derece
LEFT   JOIN ogrenim o      ON o.personel_id  = k.personel_id AND o.sira = 1
LEFT   JOIN ik_il il       ON il.il_id       = p.dogum_il_id
LEFT   JOIN izin iz        ON iz.personel_id = k.personel_id
LEFT   JOIN odul od        ON od.personel_id = k.personel_id
LEFT   JOIN ceza cz        ON cz.personel_id = k.personel_id
LEFT   JOIN puan pn        ON pn.personel_id = k.personel_id;
aciklama: On yedi tablo, yüz satırı aşan SQL, ama hiçbir katman on beş satırı geçmiyor. İş yerinde bunun aynısını iç içe yazılmış bulursan katmanlarını tek tek dışarı çıkar, elindeki sorgu buna döner.
ek:
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=1
ik_terfi personel_id=951 tarih=DATE '2020-06-01' derece=6
ik_terfi personel_id=951 tarih=DATE '2024-06-01' derece=7
ik_ogrenim personel_id=951 okul_id=6 mezuniyet_yili=2010
ik_ogrenim personel_id=951 okul_id=8 mezuniyet_yili=2014
ik_izin personel_id=951 baslama=DATE '2024-12-30' bitis=DATE '2025-01-02'
ik_odul personel_id=951
ik_odul personel_id=951 tarih=DATE '2025-03-04'
ik_ceza personel_id=951
ik_ceza personel_id=951 tarih=DATE '2021-03-01' silinme=DATE '2025-03-01'
ik_degerlendirme personel_id=951 yil=2024 puan=95
ik_degerlendirme personel_id=951 yil=2025 puan=60
ik_personel personel_id=952
ik_atama personel_id=952
ik_gorevlendirme personel_id=952 vekalet='H'
ik_personel personel_id=953
ik_atama personel_id=953 baslama=DATE '2026-03-26'
ik_gorevlendirme personel_id=953 vekalet='E' baslama=DATE '2026-03-26'
ik_terfi personel_id=953 tarih=DATE '2026-03-26' derece=6
ik_terfi personel_id=953 tarih=DATE '2026-03-27' derece=5
ik_izin personel_id=953 baslama=DATE '2025-12-31' bitis=DATE '2025-12-31'
ik_izin personel_id=953 baslama=DATE '2024-12-31' bitis=DATE '2025-01-01'
ik_personel personel_id=954
ik_atama personel_id=954 bitis=DATE '2026-03-26'
ik_gorevlendirme personel_id=954 vekalet='E' bitis=DATE '2026-03-26'
yanlis: Okulu, derecesi ya da doğum ili bilinmeyen kişiler düşmüş. Satır sayısı 44 olmalı, `kadro` dışındaki katmanlar `LEFT JOIN` ile bağlanır.
WITH d AS (SELECT personel_id, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id), o AS (SELECT o.personel_id, d.ad AS duzey, k.ad AS okul, ROW_NUMBER() OVER (PARTITION BY o.personel_id ORDER BY o.duzey_id DESC, o.mezuniyet_yili DESC) AS sira FROM ik_ogrenim o JOIN ik_duzey d ON d.duzey_id = o.duzey_id JOIN ik_okul k ON k.okul_id = o.okul_id) SELECT p.sicil_no, p.ad || ' ' || p.soyad AS ad_soyad, b.ad AS birim, ust.ad AS ust_birim, u.ad AS unvan, (SELECT x.ad FROM ik_gorevlendirme g JOIN ik_birim x ON x.birim_id = g.birim_id WHERE g.personel_id = p.personel_id AND g.vekalet = 'E' AND DATE '2026-03-26' BETWEEN g.baslama AND NVL(g.bitis, DATE '9999-12-31')) AS vekalet, d.derece, (kd.puan + u.ek_puan) * (SELECT MAX(katsayi) KEEP (DENSE_RANK LAST ORDER BY baslama) FROM ik_katsayi WHERE baslama <= DATE '2026-03-26') AS maas, o.duzey, o.okul, il.ad AS dogum_ili, NVL((SELECT SUM(LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01') + 1) FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id AND t.ucretli = 'E' WHERE i.personel_id = p.personel_id AND i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01'), 0) AS izin_2025, (SELECT COUNT(*) FROM ik_odul x WHERE x.personel_id = p.personel_id) AS odul, (SELECT COUNT(*) FROM ik_ceza x WHERE x.personel_id = p.personel_id AND x.silinme IS NULL) AS ceza, (SELECT MAX(puan) KEEP (DENSE_RANK LAST ORDER BY yil) FROM ik_degerlendirme x WHERE x.personel_id = p.personel_id) AS son_puan FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_birim b ON b.birim_id = a.birim_id JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN d ON d.personel_id = p.personel_id JOIN ik_derece kd ON kd.derece = d.derece JOIN o ON o.personel_id = p.personel_id AND o.sira = 1 JOIN ik_il il ON il.il_id = p.dogum_il_id
yanlis: Silinmiş cezalar da sayılmış. `silinme` boş olanlar dosyada durur.
WITH d AS (SELECT personel_id, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id), o AS (SELECT o.personel_id, d.ad AS duzey, k.ad AS okul, ROW_NUMBER() OVER (PARTITION BY o.personel_id ORDER BY o.duzey_id DESC, o.mezuniyet_yili DESC) AS sira FROM ik_ogrenim o JOIN ik_duzey d ON d.duzey_id = o.duzey_id JOIN ik_okul k ON k.okul_id = o.okul_id) SELECT p.sicil_no, p.ad || ' ' || p.soyad AS ad_soyad, b.ad AS birim, ust.ad AS ust_birim, u.ad AS unvan, (SELECT x.ad FROM ik_gorevlendirme g JOIN ik_birim x ON x.birim_id = g.birim_id WHERE g.personel_id = p.personel_id AND g.vekalet = 'E' AND DATE '2026-03-26' BETWEEN g.baslama AND NVL(g.bitis, DATE '9999-12-31')) AS vekalet, d.derece, (kd.puan + u.ek_puan) * (SELECT MAX(katsayi) KEEP (DENSE_RANK LAST ORDER BY baslama) FROM ik_katsayi WHERE baslama <= DATE '2026-03-26') AS maas, o.duzey, o.okul, il.ad AS dogum_ili, NVL((SELECT SUM(LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01') + 1) FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id AND t.ucretli = 'E' WHERE i.personel_id = p.personel_id AND i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01'), 0) AS izin_2025, (SELECT COUNT(*) FROM ik_odul x WHERE x.personel_id = p.personel_id) AS odul, (SELECT COUNT(*) FROM ik_ceza x WHERE x.personel_id = p.personel_id) AS ceza, (SELECT MAX(puan) KEEP (DENSE_RANK LAST ORDER BY yil) FROM ik_degerlendirme x WHERE x.personel_id = p.personel_id) AS son_puan FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_birim b ON b.birim_id = a.birim_id LEFT JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id LEFT JOIN d ON d.personel_id = p.personel_id LEFT JOIN ik_derece kd ON kd.derece = d.derece LEFT JOIN o ON o.personel_id = p.personel_id AND o.sira = 1 LEFT JOIN ik_il il ON il.il_id = p.dogum_il_id
dogru: Sayıları ve tek değerleri `SELECT` satırındaki kutularla da alabilirsin.
WITH d AS (SELECT personel_id, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id), o AS (SELECT o.personel_id, d.ad AS duzey, k.ad AS okul, ROW_NUMBER() OVER (PARTITION BY o.personel_id ORDER BY o.duzey_id DESC, o.mezuniyet_yili DESC) AS sira FROM ik_ogrenim o JOIN ik_duzey d ON d.duzey_id = o.duzey_id JOIN ik_okul k ON k.okul_id = o.okul_id) SELECT p.sicil_no, p.ad || ' ' || p.soyad AS ad_soyad, b.ad AS birim, ust.ad AS ust_birim, u.ad AS unvan, (SELECT x.ad FROM ik_gorevlendirme g JOIN ik_birim x ON x.birim_id = g.birim_id WHERE g.personel_id = p.personel_id AND g.vekalet = 'E' AND DATE '2026-03-26' BETWEEN g.baslama AND NVL(g.bitis, DATE '9999-12-31')) AS vekalet, d.derece, (kd.puan + u.ek_puan) * (SELECT MAX(katsayi) KEEP (DENSE_RANK LAST ORDER BY baslama) FROM ik_katsayi WHERE baslama <= DATE '2026-03-26') AS maas, o.duzey, o.okul, il.ad AS dogum_ili, NVL((SELECT SUM(LEAST(i.bitis, DATE '2025-12-31') - GREATEST(i.baslama, DATE '2025-01-01') + 1) FROM ik_izin i JOIN ik_izin_tur t ON t.izin_tur_id = i.izin_tur_id AND t.ucretli = 'E' WHERE i.personel_id = p.personel_id AND i.baslama <= DATE '2025-12-31' AND i.bitis >= DATE '2025-01-01'), 0) AS izin_2025, (SELECT COUNT(*) FROM ik_odul x WHERE x.personel_id = p.personel_id) AS odul, (SELECT COUNT(*) FROM ik_ceza x WHERE x.personel_id = p.personel_id AND x.silinme IS NULL) AS ceza, (SELECT MAX(puan) KEEP (DENSE_RANK LAST ORDER BY yil) FROM ik_degerlendirme x WHERE x.personel_id = p.personel_id) AS son_puan FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND DATE '2026-03-26' BETWEEN a.baslama AND NVL(a.bitis, DATE '9999-12-31') JOIN ik_birim b ON b.birim_id = a.birim_id LEFT JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id LEFT JOIN d ON d.personel_id = p.personel_id LEFT JOIN ik_derece kd ON kd.derece = d.derece LEFT JOIN o ON o.personel_id = p.personel_id AND o.sira = 1 LEFT JOIN ik_il il ON il.il_id = p.dogum_il_id
```
