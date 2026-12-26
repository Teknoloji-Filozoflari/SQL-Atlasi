---
no: 70
ad: Çok katlı sorgular: o tarihte geçerli kayıt
kisim: 3
ozet: İç içe beş kat SELECT'i haritasını çıkararak okumak. Bir kaydın geçmiş bir tarihteki halini bulmak, CASE'in içine SELECT yazmak ve aynı sorguyu kısaltmak.
---
[[13|İç içe SELECT]] bölümlerinde kutular iki kattı. İş yerinde beş, altı kat görürsün. Katlar rastgele yığılmaz, hemen hepsi aynı üç ihtiyaçtan doğar:

1. Farklı tablolardaki olaylar `UNION ALL` ile **tek listeye** dizilir.
2. Listede boş kalan sütunlar, **o tarihte geçerli olan kayda** bakılarak doldurulur.
3. Satırın türüne göre başka tabloya gitmek gerekir: `CASE` içine `SELECT` yazılır.

Birincisini [[15|UNION bölümünde]] gördün. Önce diğer ikisini tek başına öğreneceğiz, sonra üçünü bir araya getiren tek bir sorguyu sökeceğiz.

## O tarihte geçerli kayıt

`sikayet` tablosunda şikâyetin **hangi şubedeyken** açıldığı yazmaz, sadece tarih yazar. Kargonun yerini `hareket` tablosu bilir ama orada da 8 Şubat diye bir satır yok. En son ne biliyorsak o geçerlidir: 8 Şubat'tan **önceki ya da o andaki son** hareket.

```sahne 1020'nin şikâyeti açıldığında kargo neredeydi?
SELECT k.gonderi_id, k.acilis,
       (SELECT h.sube_id
        FROM   hareket h
        WHERE  h.gonderi_id = k.gonderi_id
        AND    h.zaman = (SELECT MAX(x.zaman)
                          FROM   hareket x
                          WHERE  x.gonderi_id = k.gonderi_id
                          AND    x.zaman <= k.acilis)) AS sube_id
FROM   sikayet k
WHERE  k.gonderi_id = 1020
=== Dıştaki satır: tarihi veren
koli: 0
isik: FROM   sikayet k
Elimizde kargo numarası ve bir tarih var. `k.gonderi_id` yerine 1020, `k.acilis` yerine 8 Şubat koyarak içeri gir.
--- sikayet k
SELECT 'isik' AS "_t", gonderi_id, konu, acilis FROM sikayet WHERE gonderi_id = 1020
=== Sonrası elenir
koli: 2
isik: x.zaman <= k.acilis
En içteki kutu, kargonun 8 Şubat'a **kadarki** hareketlerini bırakır. 9 Şubat'ta olanlar şikâyet açıldığında henüz yaşanmamıştı.
--- hareket x, kargo 1020
SELECT CONCAT('h', hareket_id) AS "_k", CASE WHEN zaman <= DATE '2026-02-08' THEN 'tut' ELSE 'sil' END AS "_t", islem, sube_id, zaman FROM hareket WHERE gonderi_id = 1020 ORDER BY zaman
=== Kalanların en yenisi
koli: 2
isik: MAX(x.zaman)
Kalanların en büyük zamanı alınır. Bu kutu artık tek bir değer: 5 Şubat, 04:16.
--- hareket x, kargo 1020
SELECT CONCAT('h', hareket_id) AS "_k", CASE WHEN zaman > DATE '2026-02-08' THEN 'sil' WHEN islem = 'VARIS' THEN 'isik' END AS "_t", islem, sube_id, zaman FROM hareket WHERE gonderi_id = 1020 ORDER BY zaman
=== O andaki satırdan şube alınır
koli: 1
isik: h.sube_id || AND    h.zaman =
Ortadaki kutu, zamanı tam bu olan satırı bulur ve şubesini verir. Şikâyetin yanına 4 yazılır: kargo Kadıköy'deydi.
--- Sonuç
sonuc
```

Kalıbı aklında tut: içteki `MAX` **ne zaman** sorusunu, dışındaki **ne** sorusunu cevaplar. Tarihli bir satırın yanına o günkü adresi, o günkü fiyatı, o günkü müdürü getiren sorguların hepsi böyledir.

Aynı şeyi tek bir tarih için de sorabilirsin. "1 Mart sabahı kargolar neredeydi?"

```sql ad="1 Mart 2026, saat 00:00"
SELECT g.gonderi_id, g.kabul_tarihi,
       (SELECT h.sube_id
        FROM   hareket h
        WHERE  h.gonderi_id = g.gonderi_id
        AND    h.zaman = (SELECT MAX(x.zaman)
                          FROM   hareket x
                          WHERE  x.gonderi_id = g.gonderi_id
                          AND    x.zaman <= DATE '2026-03-01')) AS sube_id
FROM   gonderi g
WHERE  g.gonderi_id BETWEEN 1034 AND 1039
ORDER  BY g.gonderi_id;
```

Son satırlar boş. O kargolar 1 Mart'ta henüz kabul edilmemişti, yani öncesinde hiçbir hareketleri yok. Alt sorgu satır bulamayınca hata vermez, `NULL` verir. Boş görünmesini istemiyorsan `COALESCE(..., 'Henüz yok')` gibi bir karşılık yaz.

## Dört tuzak

### Aynı an: `<` mı, `<=` mi?

```tahmin
49 ödemenin hepsinde kargonun daha önce ya da aynı anda bir hareketi var. Kargo şubede kabul edilirken ödeme de alındıysa ikisinin saati birebir aynı. `<=` yerine `<` yazılırsa kaç ödemenin yanı dolu kalır?
~~~
(SELECT MAX(h.zaman) FROM hareket h
 WHERE  h.gonderi_id = o.gonderi_id
 AND    h.zaman < o.odeme_tarihi)
~~~
- 49
* 30
- 0
kanit: SELECT COUNT((SELECT MAX(h.zaman) FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman < o.odeme_tarihi)) FROM odeme o
> 19 ödeme kabul anında yapılmış, `<` onlardan önce bir şey bulamaz. "O anda geçerli olan" dediğinde eşitlik de dahildir: `<=`.
```

### Aynı anda iki kayıt

Kargonun aynı dakikaya yazılmış iki hareketi olursa en büyük zaman ikisine birden uyar. `=` tek değer beklediği için sorgu durur:

```sql ad="Aynı saatte iki satır" hata
WITH kayit (no, sube, zaman) AS (
  SELECT 1, 'Kadıköy', DATE '2026-02-05' UNION ALL
  SELECT 2, 'Nilüfer', DATE '2026-02-05'
)
SELECT (SELECT k.sube
        FROM   kayit k
        WHERE  k.zaman = (SELECT MAX(x.zaman)
                          FROM   kayit x
                          WHERE  x.zaman <= DATE '2026-02-08')) AS sube;
```

Bu hata test verisinde çıkmaz, aylar sonra gerçek veride çıkar. Eşitliği kimin bozacağını baştan söyle. Genellikle numarası büyük olan, yani sonradan yazılan kazanır:

```sql ad="Eşitlikte numarası büyük olan"
WITH kayit (no, sube, zaman) AS (
  SELECT 1, 'Kadıköy', DATE '2026-02-05' UNION ALL
  SELECT 2, 'Nilüfer', DATE '2026-02-05'
)
SELECT (SELECT k.sube
        FROM   kayit k
        WHERE  k.no = (SELECT MAX(y.no)
                       FROM   kayit y
                       WHERE  y.zaman = (SELECT MAX(x.zaman)
                                         FROM   kayit x
                                         WHERE  x.zaman <= DATE '2026-02-08'))) AS sube;
```

Bir kat daha eklendi. Derin sorguların çoğu böyle derinleşir: her kat bir soruyu kapatır.

### Kısa yol: ORDER BY ve LIMIT 1

"Ne zaman" ve "hangi satır" katlarını tek kutuda birleştirebilirsin: uyanları yeniden eskiye diz, en üsttekini al.

```sql ad="Aynı cevap, tek kutu"
WITH kayit (no, sube, zaman) AS (
  SELECT 1, 'Kadıköy', DATE '2026-02-05' UNION ALL
  SELECT 2, 'Nilüfer', DATE '2026-02-05'
)
SELECT (SELECT k.sube
        FROM   kayit k
        WHERE  k.zaman <= DATE '2026-02-08'
        ORDER  BY k.zaman DESC, k.no DESC
        LIMIT  1) AS sube;
```

MySQL'de iş böyle yapılır. Ama `MAX`'lı katları da okuyabilmelisin, başkasının yazdığı sorgularda onlarla karşılaşırsın.

> [!is] MAX(sube) ile kapatma
> "Subquery returns more than 1 row" hatası çıkınca `(SELECT MAX(k.sube) ...` yazıp geçen sorgular göreceksin. Hata gider ama iki şubeden **alfabede sonra geleni** alırsın. Hangisinin doğru olduğunu tarih ve numara bilir, alfabe bilmez.

### Tarih mi, saat mi?

`DATE '2026-02-15'` o günün **00:00** anıdır. `zaman <= DATE '2026-02-15'` yazınca ayın 15'inde olan hiçbir şey sayılmaz (tam gece yarısı hariç). "15 Şubat günü **bittiğinde**" demek istiyorsan ertesi günden küçüğünü iste:

```sql ad="Aynı gün, iki farklı an"
SELECT (SELECT COUNT(*) FROM hareket
        WHERE  zaman <= DATE '2026-02-15') AS gun_baslarken,
       (SELECT COUNT(*) FROM hareket
        WHERE  zaman <  DATE '2026-02-16') AS gun_biterken;
```

Şikâyetlerin saati yok, hepsi 00:00. Bu yüzden 1020'nin şikâyeti o günün hareketlerinden **önce** sayıldı. Doğru olan bu mu, yoksa gün sonu mu, buna veri değil işi bilen karar verir. Sor.

### Bitiş tarihi de olan tablolar

Fiyat, adres, görev gibi tablolarda çoğu zaman iki tarih durur. O zaman `MAX` gerekmez, tarihin araya düşüp düşmediğine bakarsın:

```sql ad="20 Şubat'ta geçerli fiyat"
WITH fiyat (tutar, baslangic, bitis) AS (
  SELECT  90, DATE '2026-01-01', DATE '2026-02-01' UNION ALL
  SELECT 100, DATE '2026-02-01', DATE '2026-03-01' UNION ALL
  SELECT 115, DATE '2026-03-01', NULL
)
SELECT tutar
FROM   fiyat
WHERE  baslangic <= DATE '2026-02-20'
AND    (bitis > DATE '2026-02-20' OR bitis IS NULL);
```

Son satırın bitişi boş, yani hâlâ geçerli. `OR bitis IS NULL` unutulursa bugünün fiyatı bulunamaz. Burada bitiş, yeni fiyatın başladığı gün. Bazı tablolarda ise **son geçerli gün** yazar (31 Ocak gibi), o zaman `>=` gerekir. İlk iş iki satıra bakıp hangisi olduğunu anlamak.

## CASE'in içinde SELECT

[[8|CASE]] bir değer üretir. Tek değer veren bir `SELECT` de öyle. O yüzden `CASE`'in değer beklediği **her yere** yazılabilir: `WHEN`'e, `THEN`'e, `ELSE`'e.

"Şikâyetle kim ilgileniyor?" Hasarsa şubenin müdürü, değilse kargonun kuryesi:

```sql ad="THEN ve ELSE içinde SELECT"
SELECT k.sikayet_id, k.konu,
       CASE
         WHEN k.konu = 'Hasar'
         THEN (SELECT c.ad
               FROM   gonderi g
               JOIN   calisan c ON c.sube_id = g.varis_sube_id
               WHERE  g.gonderi_id = k.gonderi_id
               AND    c.gorev = 'Şube Müdürü')
         ELSE (SELECT c.ad
               FROM   gonderi g
               JOIN   calisan c ON c.calisan_id = g.kurye_id
               WHERE  g.gonderi_id = k.gonderi_id)
       END AS ilgilenen
FROM   sikayet k
ORDER  BY k.sikayet_id;
```

Okurken önce iskeleti gör: `CASE WHEN hasar THEN (kutu) ELSE (kutu) END`. Kutuların içine ancak ondan sonra gir. Her satır tek bir kola girer, diğer kolun `SELECT`'i o satır için çalışmaz.

`WHEN` içinde de olur. Orada kutu bir karşılaştırmanın yarısıdır ya da `EXISTS` ile evet/hayır sorusudur:

```sql ad="WHEN içinde SELECT"
SELECT g.gonderi_id, g.ucret,
       CASE
         WHEN NOT EXISTS (SELECT 1 FROM odeme o
                          WHERE  o.gonderi_id = g.gonderi_id)
         THEN 'Hiç ödenmedi'
         WHEN (SELECT SUM(o.tutar) FROM odeme o
               WHERE  o.gonderi_id = g.gonderi_id) < g.ucret
         THEN 'Eksik'
         ELSE 'Tamam'
       END AS odeme_durumu
FROM   gonderi g
WHERE  g.gonderi_id BETWEEN 1031 AND 1036
ORDER  BY g.gonderi_id;
```

Üç kural:

- **Tek değer:** Kutu iki satır verirse "Subquery returns more than 1 row" hatası. Hata ancak o kola giren bir satır gelince çıkar, bu yüzden uzun süre saklanabilir.
- **Satır yoksa boş:** Kutu hiçbir şey bulamazsa sonuç `NULL` olur, `ELSE`'e **geçmez**. Kol çoktan seçilmiştir.
- **Aynı tip:** Bir kol metin, diğeri sayı verirse MySQL hata vermez, **hepsini metne** çevirir. Oracle, PostgreSQL ve SQL Server durur.

```sql ad="Bir kol metin, diğeri sayı"
SELECT CASE WHEN g.kurye_id IS NULL
            THEN 'Kurye yok'
            ELSE (SELECT c.maas FROM calisan c
                  WHERE  c.calisan_id = g.kurye_id)
       END AS bilgi
FROM   gonderi g
WHERE  g.gonderi_id BETWEEN 1048 AND 1052
ORDER  BY bilgi;
```

Maaşlar soldan hizalı, çünkü artık metin. Sıralama da alfabeye göre olur: `'9000'`, `'34000'`'den büyük çıkar.

## Birkaç tarihten en yenisi

`MAX` **satırlar** arasından seçer. Aynı satırdaki birkaç **sütunun** en büyüğü istenince iş yerinde şuna benzer bir `CASE` görürsün: "teslim hepsinden yeniyse teslim, şikâyet hepsinden yeniyse şikâyet, değilse kabul."

```sql ad="Uzun CASE ile son tarih"
SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi, k.acilis,
       CASE
         WHEN g.teslim_tarihi >= k.acilis
          AND g.teslim_tarihi >= g.kabul_tarihi THEN g.teslim_tarihi
         WHEN k.acilis >= g.teslim_tarihi
          AND k.acilis >= g.kabul_tarihi        THEN k.acilis
         ELSE g.kabul_tarihi
       END AS son_tarih
FROM   gonderi g
JOIN   sikayet k ON k.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id IN (1009, 1012, 1020, 1031)
ORDER  BY g.gonderi_id;
```

1012 ve 1031 doğru. 1009 ve 1020 **yanlış**: şikâyetleri kabulden sonra açılmış ama sonuçta kabul tarihi yazıyor. Bu ikisi teslim edilmedi, `teslim_tarihi` boş. Boşla yapılan her karşılaştırma "bilinmiyor"dur, `WHEN` onu doğru saymaz ([[4|NULL]]). İki `WHEN` de düşer, `ELSE` eski tarihi verir. Hata yok, uyarı yok.

Sütunların en büyüğünü veren hazır bir fonksiyon var: `GREATEST`. Ama o da boşa takılır, bir tanesi bile boşsa sonuç boştur. Her boşu zararsız bir değerle değiştir:

```sql ad="GREATEST: korumasız ve korumalı"
SELECT g.gonderi_id,
       GREATEST(g.kabul_tarihi, g.teslim_tarihi, k.acilis) AS korumasiz,
       GREATEST(g.kabul_tarihi,
                COALESCE(g.teslim_tarihi, g.kabul_tarihi),
                COALESCE(k.acilis,        g.kabul_tarihi)) AS son_tarih
FROM   gonderi g
JOIN   sikayet k ON k.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id IN (1009, 1012, 1020, 1031)
ORDER  BY g.gonderi_id;
```

`kabul_tarihi` hiç boş kalmadığı için boşların yerine onu koyduk: kendisiyle yarışır, sonucu bozmaz. Hiçbiri garanti değilse hepsini çok eski bir tarihle koru: `COALESCE(tarih, DATE '1900-01-01')`. Hepsi boşsa sonuç 1900 çıkar, onu `NULLIF(..., DATE '1900-01-01')` ile yine boşa çevir. En eskisi lazımsa kardeşi `LEAST`, orada koruma için çok **ileri** bir tarih gerekir.

## Hepsi bir arada: tek sorgu, beş kat

Hasar şikâyeti olan kargolar için bir döküm isteniyor: kargonun başına gelen **her şey**, tarih sırasıyla, o anda bulunduğu şube ve aranacak kişi. Ödeme ve şikâyet satırlarında şube yok, onlar o tarihte geçerli harekete bakılarak dolacak.

```sahne Hasarlı kargoların dökümü
SELECT d.gonderi_id, d.tarih, d.olay,
       (SELECT s.ad FROM sube s
        WHERE  s.sube_id = d.sube_id) AS sube,
       CASE
         WHEN d.tur = 'SIKAYET'
         THEN (SELECT c.ad FROM calisan c
               WHERE  c.sube_id = d.sube_id
               AND    c.gorev = 'Şube Müdürü')
         WHEN d.olay IN ('DAGITIM', 'TESLIM', 'IADE')
         THEN (SELECT c.ad
               FROM   gonderi g
               JOIN   calisan c ON c.calisan_id = g.kurye_id
               WHERE  g.gonderi_id = d.gonderi_id)
         ELSE '-'
       END AS aranacak
FROM  (SELECT o.gonderi_id, o.tarih, o.tur, o.olay,
              COALESCE(o.sube_id,
                  (SELECT h.sube_id
                   FROM   hareket h
                   WHERE  h.hareket_id =
                          (SELECT MAX(y.hareket_id)
                           FROM   hareket y
                           WHERE  y.gonderi_id = o.gonderi_id
                           AND    y.zaman =
                                  (SELECT MAX(x.zaman)
                                   FROM   hareket x
                                   WHERE  x.gonderi_id = o.gonderi_id
                                   AND    x.zaman <= o.tarih)))) AS sube_id
       FROM  (SELECT gonderi_id, zaman AS tarih, 'HAREKET' AS tur,
                     islem AS olay, sube_id
              FROM   hareket
              UNION  ALL
              SELECT gonderi_id, odeme_tarihi, 'ODEME',
                     CONCAT(yontem, ' ödeme'), NULL
              FROM   odeme
              UNION  ALL
              SELECT gonderi_id, acilis, 'SIKAYET',
                     CONCAT('Şikâyet: ', konu), NULL
              FROM   sikayet
              UNION  ALL
              SELECT gonderi_id, kapanis, 'SIKAYET',
                     'Şikâyet kapandı', NULL
              FROM   sikayet
              WHERE  kapanis IS NOT NULL) o
       WHERE  o.gonderi_id IN (SELECT k.gonderi_id
                               FROM   sikayet k
                               WHERE  k.konu = 'Hasar')) d
ORDER  BY d.gonderi_id, d.tarih, d.tur
=== Önce harita, sonra ayrıntı
Hiçbir satırı okumadan parantezleri say. Her `(SELECT` bir kat aşağı iner. Yanına bir cümle yaz: "ne veriyor?" Bilmediğini boş bırak, sonra doldurursun.
--- Kutuların haritası
SELECT 'g1' AS "_t", 2 AS kat, 'SELECT satırı' AS yeri, 'şubenin adı' AS verdigi UNION ALL SELECT 'g1', 2, 'iki THEN', 'aranacak kişi' UNION ALL SELECT 'g2', 2, 'FROM: d', 'şubesi dolmuş olaylar' UNION ALL SELECT 'g3', 3, 'd içinde FROM: o', 'bütün olaylar' UNION ALL SELECT 'g2', 3, 'd içinde WHERE', 'hangi kargolar' UNION ALL SELECT 'g3', 3, 'COALESCE içinde: h', 'şube' UNION ALL SELECT 'g3', 4, 'h içinde: y', 'hareket numarası' UNION ALL SELECT 'g3', 5, 'y içinde: x', 'zaman'
=== FROM'ları izleyerek dibe in
koli: 8
isik: 'HAREKET' AS tur || 'ODEME' || 'SIKAYET' || UNION  ALL
Dıştaki `FROM` bir kutu, onun `FROM`'u da bir kutu. En dipte **gerçek tablolar** var, okumaya oradan başla. Dört `SELECT` aynı beş sütunu veriyor: biri hareketler, biri ödemeler, ikisi şikâyetler. Bir şikâyet listede iki kere geçebilir: açıldığında ve kapandığında.
--- o, kargo 1020
SELECT CONCAT(o.tarih, o.tur) AS "_k", CASE o.tur WHEN 'HAREKET' THEN 'g1' WHEN 'ODEME' THEN 'g2' ELSE 'g3' END AS "_t", o.gonderi_id, o.tarih, o.tur, o.olay, o.sube_id FROM (SELECT gonderi_id, zaman AS tarih, 'HAREKET' AS tur, islem AS olay, sube_id FROM hareket UNION ALL SELECT gonderi_id, odeme_tarihi, 'ODEME', CONCAT(yontem, ' ödeme'), NULL FROM odeme UNION ALL SELECT gonderi_id, acilis, 'SIKAYET', CONCAT('Şikâyet: ', konu), NULL FROM sikayet UNION ALL SELECT gonderi_id, kapanis, 'SIKAYET', 'Şikâyet kapandı', NULL FROM sikayet WHERE kapanis IS NOT NULL) o WHERE o.gonderi_id = 1020 ORDER BY o.tarih, o.tur
=== Boş kalan sütun, sonraki katın sebebi
koli: 4
isik: COALESCE(o.sube_id,
Şikâyet satırlarında `sube_id` boş, çünkü o tabloda böyle bir sütun yok. `COALESCE` "doluysa kendisi, boşsa şu kutu" der. Demek ki alttaki üç katın tek işi bu boşluğu doldurmak.
--- o, kargo 1020
SELECT CONCAT(o.tarih, o.tur) AS "_k", CASE WHEN o.sube_id IS NULL THEN 'yok' END AS "_t", o.gonderi_id, o.tarih, o.tur, o.olay, o.sube_id FROM (SELECT gonderi_id, zaman AS tarih, 'HAREKET' AS tur, islem AS olay, sube_id FROM hareket UNION ALL SELECT gonderi_id, acilis, 'SIKAYET', CONCAT('Şikâyet: ', konu), NULL FROM sikayet UNION ALL SELECT gonderi_id, kapanis, 'SIKAYET', 'Şikâyet kapandı', NULL FROM sikayet WHERE kapanis IS NOT NULL) o WHERE o.gonderi_id = 1020 ORDER BY o.tarih, o.tur
=== Beşinci kat: ne zaman?
koli: 7
isik: x.gonderi_id = o.gonderi_id || x.zaman <= o.tarih
Tek satır seç: 8 Şubat'ta açılan şikâyet. `o.gonderi_id` yerine 1020, `o.tarih` yerine 8 Şubat yaz. Kutunun cevabı: 5 Şubat, 04:16.
--- hareket x, kargo 1020
SELECT CONCAT('h', hareket_id) AS "_k", CASE WHEN zaman > DATE '2026-02-08' THEN 'sil' WHEN islem = 'VARIS' THEN 'isik' ELSE 'tut' END AS "_t", hareket_id, islem, sube_id, zaman FROM hareket WHERE gonderi_id = 1020 ORDER BY zaman
=== Dördüncü kat: hangi satır?
koli: 6
isik: MAX(y.hareket_id)
O andaki hareketin numarası. Aynı anda iki hareket olsaydı büyük numaralı olan seçilecekti. Bu kat sadece eşitlik için var.
--- hareket y
SELECT CONCAT('h', hareket_id) AS "_k", 'isik' AS "_t", hareket_id, islem, sube_id, zaman FROM hareket WHERE gonderi_id = 1020 AND zaman = (SELECT MAX(zaman) FROM hareket WHERE gonderi_id = 1020 AND zaman <= DATE '2026-02-08')
=== Üçüncü kat: hangi şube?
koli: 5
isik: h.sube_id
Numarası bilinen satırdan şube alınır. Boşluklar doldu: `d` hazır, artık her satırda şube var.
--- d, kargo 1020
SELECT CONCAT(o.tarih, o.tur) AS "_k", CASE WHEN o.sube_id IS NULL THEN 'isik' END AS "_t", o.gonderi_id, o.tarih, o.tur, o.olay, COALESCE(o.sube_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman <= o.tarih ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1)) AS sube_id FROM (SELECT gonderi_id, zaman AS tarih, 'HAREKET' AS tur, islem AS olay, sube_id FROM hareket UNION ALL SELECT gonderi_id, acilis, 'SIKAYET', CONCAT('Şikâyet: ', konu), NULL FROM sikayet UNION ALL SELECT gonderi_id, kapanis, 'SIKAYET', 'Şikâyet kapandı', NULL FROM sikayet WHERE kapanis IS NOT NULL) o WHERE o.gonderi_id = 1020 ORDER BY o.tarih, o.tur
=== CASE'in kolları
koli: 0
isik: WHEN d.tur = 'SIKAYET' || WHEN d.olay IN ('DAGITIM', 'TESLIM', 'IADE') || ELSE '-'
En dışa döndük. Her satır bir kola girer. Şikâyetse `d.sube_id` ile o şubenin müdürü, kapıya giden bir hareketse kargonun kuryesi, değilse çizgi.
--- Hangi satır hangi kola
SELECT h.hareket_id AS "_k", CASE WHEN h.islem IN ('DAGITIM', 'TESLIM', 'IADE') THEN 'g2' END AS "_t", h.zaman AS tarih, h.islem AS olay, CASE WHEN h.islem IN ('DAGITIM', 'TESLIM', 'IADE') THEN '2. THEN: kurye' ELSE 'ELSE' END AS kol FROM hareket h WHERE h.gonderi_id = 1020 UNION ALL SELECT -k.sikayet_id, 'g1', k.acilis, CONCAT('Şikâyet: ', k.konu), '1. THEN: müdür' FROM sikayet k WHERE k.gonderi_id = 1020 UNION ALL SELECT -100 - k.sikayet_id, 'g1', k.kapanis, 'Şikâyet kapandı', '1. THEN: müdür' FROM sikayet k WHERE k.gonderi_id = 1020 ORDER BY 3
=== Sonuç
koli: 0
İki kargonun tam öyküsü. 1012'nin ödemesine bak: yanında kargonun son durağı Nilüfer değil, **ödeme anında** bulunduğu Çankaya yazıyor. Bütün o katlar bunun içindi.
--- Sonuç
sonuc
```

Sökerken yaptığın dört hareket her derin sorguda aynı:

1. **Harita çıkar.** Her `(SELECT` için kaçıncı kat olduğunu ve ne verdiğini yaz.
2. **`FROM`'ları izleyerek dibe in.** Gerçek tabloya varana kadar durma, okumaya oradan başla.
3. **Tek satır seç.** Dışarıdan gelen her adın (`o.`, `d.`) yerine o satırın değerini koyup kutuyu tek başına çalıştır.
4. **Kat kat yukarı çık.** Her kat için "bunu niye eklemişler?" sorusunu cevapla.

> [!dikkat] Aynı takma ad, farklı kutu
> Yukarıda iki `THEN` kutusunda da `c` var ve ikisinin birbiriyle ilgisi yok. Takma ad sadece kendi kutusunda ve onun içindekilerde geçerli. İş yerindeki sorgularda aynı `a` harfi beş ayrı katta karşına çıkabilir. Karıştırırsan önce adları değiştir, sonra oku.

> [!dikkat] Karşılaştırılan iki şey aynı şey mi?
> Derin sorguda `IN (SELECT ...)` içinde ne seçildiği gözden kaçar. `gonderi_id IN (SELECT sikayet_id ...)` hata vermez, iki taraf da sayı. Ama biri 1001, öteki 1 diye gider, hiçbiri eşleşmez. Numara yerine **ad** seçilmişse de MySQL durmaz: metni sayıya çevirir, `'Kadıköy'` 0 olur ve yine hiçbiri eşleşmez. Bir sütun hep boş ya da hep 0 ise ilk buraya bak.

## Aynı sonuç, daha az kat

### Kopyalanmış kutular

Uzun sorguların bir kısmı derin değil, **tekrarlıdır**. Aynı kutu kelimesi kelimesine üç yere yapıştırılmıştır:

```sql ad="Aynı kutu üç kere"
SELECT k.sikayet_id,
       (SELECT MAX(h.zaman) FROM hareket h
        WHERE  h.gonderi_id = k.gonderi_id
        AND    h.zaman <= k.acilis) AS son_hareket,
       CASE
         WHEN (SELECT MAX(h.zaman) FROM hareket h
               WHERE  h.gonderi_id = k.gonderi_id
               AND    h.zaman <= k.acilis) IS NULL THEN 'Hareket yok'
         WHEN k.acilis > (SELECT MAX(h.zaman) FROM hareket h
                          WHERE  h.gonderi_id = k.gonderi_id
                          AND    h.zaman <= k.acilis) + INTERVAL 3 DAY THEN 'Uzun süre beklemiş'
         ELSE 'Normal'
       END AS bekleme
FROM   sikayet k
ORDER  BY k.sikayet_id;
```

Okurken önce kopyaları bul: aynıysa bir kere anlaman yeter. Ama **gerçekten** aynı mı, dikkatle bak. Birinde `<=`, ötekinde `<` kalmış olabilir. Yazarken [[14|WITH]] ile kutuya bir ad ver, sonra adını kullan:

```sql ad="Bir kere yaz, adıyla kullan"
WITH s AS (
  SELECT k.sikayet_id, k.acilis,
         (SELECT MAX(h.zaman) FROM hareket h
          WHERE  h.gonderi_id = k.gonderi_id
          AND    h.zaman <= k.acilis) AS son_hareket
  FROM   sikayet k
)
SELECT sikayet_id, son_hareket,
       CASE
         WHEN son_hareket IS NULL THEN 'Hareket yok'
         WHEN acilis > son_hareket + INTERVAL 3 DAY THEN 'Uzun süre beklemiş'
         ELSE 'Normal'
       END AS bekleme
FROM   s
ORDER  BY sikayet_id;
```

### Beş katı ikiye indirmek

Yukarıdaki döküme dönelim. İç içe yazım zorunlu değil, iki değişiklik yeter: [[14|WITH]] ile adımları sırala, `ORDER BY` ve `LIMIT 1` ile üç katı tek kutuya indir.

Kutu şunu der: "uygun hareketleri zamana, eşitse numaraya göre yeniden eskiye diz, **en üstteki** satırın şubesini ver." Ne zaman, hangi satır, hangi şube soruları tek kutuda.

```sql ad="Yukarıdan aşağı okunan hali" satir=15
WITH olay AS (
  SELECT gonderi_id, zaman AS tarih, 'HAREKET' AS tur,
         islem AS olay, sube_id
  FROM   hareket
  UNION  ALL
  SELECT gonderi_id, odeme_tarihi, 'ODEME', CONCAT(yontem, ' ödeme'), NULL
  FROM   odeme
  UNION  ALL
  SELECT gonderi_id, acilis, 'SIKAYET', CONCAT('Şikâyet: ', konu), NULL
  FROM   sikayet
  UNION  ALL
  SELECT gonderi_id, kapanis, 'SIKAYET', 'Şikâyet kapandı', NULL
  FROM   sikayet
  WHERE  kapanis IS NOT NULL
),
dolu AS (
  SELECT o.gonderi_id, o.tarih, o.tur, o.olay,
         COALESCE(o.sube_id,
             (SELECT h.sube_id
              FROM   hareket h
              WHERE  h.gonderi_id = o.gonderi_id
              AND    h.zaman <= o.tarih
              ORDER  BY h.zaman DESC, h.hareket_id DESC
              LIMIT  1)) AS sube_id
  FROM   olay o
  WHERE  o.gonderi_id IN (SELECT gonderi_id FROM sikayet
                          WHERE  konu = 'Hasar')
)
SELECT d.gonderi_id, d.tarih, d.olay, s.ad AS sube,
       CASE
         WHEN d.tur = 'SIKAYET'
         THEN (SELECT c.ad FROM calisan c
               WHERE  c.sube_id = d.sube_id
               AND    c.gorev = 'Şube Müdürü')
         WHEN d.olay IN ('DAGITIM', 'TESLIM', 'IADE')
         THEN k.ad
         ELSE '-'
       END AS aranacak
FROM   dolu d
JOIN   gonderi g      ON g.gonderi_id = d.gonderi_id
LEFT   JOIN sube s    ON s.sube_id    = d.sube_id
LEFT   JOIN calisan k ON k.calisan_id = g.kurye_id
ORDER  BY d.gonderi_id, d.tarih, d.tur;
```

Aynı 15 satır. En derin yer beş kattan ikiye indi ve adımların adı var: `olay`, `dolu`. Satır sayısı az değil, ama artık yukarıdan aşağı okunuyor.

Kurye `LEFT JOIN`'e taşındı, çünkü numarası `gonderi`'de tek. Müdür `THEN` içinde kaldı: bir şubede iki müdür olursa `JOIN` satırları **sessizce** çoğaltır, alt sorgu ise hata verip haber verir.

Olaylar zaten tek listede olduğuna göre üçüncü bir yol daha var: yukarıdaki son dolu değeri aşağı taşımak. Diğer veritabanlarında `LAST_VALUE(...) IGNORE NULLS` bunu tek seferde yapar, MySQL'de `IGNORE NULLS` yok. Aynı iş iki adımda olur ([[18]]. bölüm): `COUNT(sube_id)` yalnızca dolu satırlarda artar, boş satır üstündekiyle aynı **grup** numarasını alır. Sonra her grubun tek dolu değeri bütün gruba yazılır.

```sql ad="Boşluğu üstteki satırdan doldurmak"
WITH olay AS (
  SELECT zaman AS tarih, 1 AS oncelik, hareket_id AS no,
         islem AS olay, sube_id
  FROM   hareket WHERE gonderi_id = 1020
  UNION  ALL
  SELECT acilis, 2, sikayet_id, CONCAT('Şikâyet: ', konu), NULL
  FROM   sikayet WHERE gonderi_id = 1020
),
gruplu AS (
  SELECT olay.*,
         COUNT(sube_id) OVER (ORDER BY tarih, oncelik, no) AS grup
  FROM   olay
)
SELECT tarih, olay, sube_id, grup,
       MAX(sube_id) OVER (PARTITION BY grup) AS dolu_sube
FROM   gruplu
ORDER  BY tarih, oncelik, no;
```

`oncelik`, aynı ana düşen olaylarda hareketi öne alır. `<=` içindeki eşitliğin karşılığı budur. Birden çok kargo varsa iki `OVER`'a da `PARTITION BY gonderi_id` eklemeyi unutma, yoksa bir kargonun şubesi ötekine taşar.

> [!is] Çalışan sorguyu kısaltırken
> Eskiyi silmeden iki sonucu karşılaştır: `eski EXCEPT yeni` ve `yeni EXCEPT eski`. İkisi de boş gelmeli. `EXCEPT` tekrarları göstermez, bu yüzden satır sayılarına da bak. [[15|EXCEPT]] bu iş için en ucuz testtir.

```alistirma 70.1 CASE'in iki kolu
Her şikâyet için `sikayet_id` ve `bilgi` getir. Şikâyet kapandıysa (`kapanis` dolu) `bilgi` sütununda `Kapandı` yazsın, açıksa kargoyu taşıyan kuryenin **adı** yazsın.
ipucu: İskelet: `CASE WHEN k.kapanis IS NOT NULL THEN 'Kapandı' ELSE (SELECT ...) END`.
ipucu: Kurye `gonderi.kurye_id` içinde, adı `calisan` tablosunda. Kutunun içinde ikisini birleştir ve `g.gonderi_id = k.gonderi_id` ile dıştaki satıra bağla.
cozum:
SELECT k.sikayet_id,
       CASE
         WHEN k.kapanis IS NOT NULL THEN 'Kapandı'
         ELSE (SELECT c.ad
               FROM   gonderi g
               JOIN   calisan c ON c.calisan_id = g.kurye_id
               WHERE  g.gonderi_id = k.gonderi_id)
       END AS bilgi
FROM   sikayet k;
aciklama: Kuryesi atanmamış bir kargonun açık şikâyetinde `bilgi` boş gelir. Kutu satır bulamadı, `CASE` başka kola geçmedi.
ek:
gonderi gonderi_id=9501 kurye_id=NULL
sikayet gonderi_id=9501 kapanis=NULL
yanlis: Kollar ters. `kapanis` boşsa şikâyet hâlâ açıktır, `Kapandı` dolu olanlara yazılmalı.
SELECT k.sikayet_id, CASE WHEN k.kapanis IS NULL THEN 'Kapandı' ELSE (SELECT c.ad FROM gonderi g JOIN calisan c ON c.calisan_id = g.kurye_id WHERE g.gonderi_id = k.gonderi_id) END AS bilgi FROM sikayet k
yanlis: Kuryesi olmayan kargonun şikâyeti kayboldu. `JOIN` satırı atıyor. Kuryeyi `ELSE` içindeki kutuda ara ya da `LEFT JOIN` yaz.
SELECT k.sikayet_id, CASE WHEN k.kapanis IS NOT NULL THEN 'Kapandı' ELSE c.ad END AS bilgi FROM sikayet k JOIN gonderi g ON g.gonderi_id = k.gonderi_id JOIN calisan c ON c.calisan_id = g.kurye_id
dogru: Aynı sonucu `LEFT JOIN` ile de alırsın. Kurye numarası tek olduğu için satır çoğalmaz.
SELECT k.sikayet_id, CASE WHEN k.kapanis IS NOT NULL THEN 'Kapandı' ELSE c.ad END AS bilgi FROM sikayet k JOIN gonderi g ON g.gonderi_id = k.gonderi_id LEFT JOIN calisan c ON c.calisan_id = g.kurye_id
```

```alistirma 70.2 Ödeme alınırken kargo neredeydi?
Her ödeme için `odeme_id`, `gonderi_id` ve ödeme anında kargonun bulunduğu `sube_id`. Aynı anda birden çok hareket varsa `hareket_id`'si büyük olan geçerli. Öncesinde hiç hareket yoksa `sube_id` boş kalsın.
ipucu: Üç kat: en içte "ne zaman" (`MAX(zaman)`), üstünde "hangi satır" (`MAX(hareket_id)`), üstünde "hangi şube".
ipucu: Koşul `x.zaman <= o.odeme_tarihi`. Kısa yol: `ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1`.
cozum:
SELECT o.odeme_id, o.gonderi_id,
       (SELECT h.sube_id
        FROM   hareket h
        WHERE  h.hareket_id =
               (SELECT MAX(y.hareket_id)
                FROM   hareket y
                WHERE  y.gonderi_id = o.gonderi_id
                AND    y.zaman =
                       (SELECT MAX(x.zaman)
                        FROM   hareket x
                        WHERE  x.gonderi_id = o.gonderi_id
                        AND    x.zaman <= o.odeme_tarihi))) AS sube_id
FROM   odeme o;
aciklama: `ORDER BY ... LIMIT 1` ile aynı sonuç tek kutuda çıkar. İkisini de tanı: birini okuyacaksın, diğerini yazacaksın.
ek:
gonderi gonderi_id=9501 cikis_sube_id=4 varis_sube_id=6
hareket hareket_id=9591 gonderi_id=9501 sube_id=8 islem='KABUL' zaman=TIMESTAMP '2026-02-10 10:00:00'
hareket hareket_id=9592 gonderi_id=9501 sube_id=2 islem='AKTARMA' zaman=TIMESTAMP '2026-02-10 10:00:00'
hareket hareket_id=9593 gonderi_id=9501 sube_id=6 islem='VARIS' zaman=TIMESTAMP '2026-02-12 10:00:00'
odeme gonderi_id=9501 odeme_tarihi=TIMESTAMP '2026-02-11 09:00:00'
gonderi gonderi_id=9502 cikis_sube_id=5 varis_sube_id=6
hareket hareket_id=9599 gonderi_id=9502 sube_id=5 islem='KABUL' zaman=TIMESTAMP '2026-02-10 10:00:00'
yanlis: Kabul anında yapılan ödemelerin şubesi boş kalmış. O an da dahil: `<` yerine `<=` yaz.
SELECT o.odeme_id, o.gonderi_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman < o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) AS sube_id FROM odeme o
yanlis: Bu, kargonun bugünkü yeri. Ödeme tarihinden sonraki hareketleri ele: `zaman <= o.odeme_tarihi`.
SELECT o.odeme_id, o.gonderi_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) AS sube_id FROM odeme o
yanlis: Aynı anda iki hareket olunca şube numarası büyük olanı almışsın. Soruda `hareket_id`'si büyük olan isteniyor.
SELECT o.odeme_id, o.gonderi_id, (SELECT MAX(h.sube_id) FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.gonderi_id = o.gonderi_id AND x.zaman <= o.odeme_tarihi)) AS sube_id FROM odeme o
dogru: `LIMIT 1` üç katı tek kutuya indirir.
SELECT o.odeme_id, o.gonderi_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman <= o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) AS sube_id FROM odeme o
```

```alistirma 70.3 15 Şubat akşamı
Bütün kargolar için `gonderi_id` ve `son_islem`: **15 Şubat 2026 günü bittiğinde** kargonun son hareketi neydi? O güne kadar hiç hareketi yoksa `Henüz yok` yazsın. Aynı kargonun aynı anda iki hareketi olmadığını varsayabilirsin.
ipucu: 15 Şubat'ta saat 18:00'de olan bir hareket sayılmalı. `<= DATE '2026-02-15'` onu alır mı?
ipucu: `zaman < DATE '2026-02-16'`. Boş kalanlar için bütün kutuyu `COALESCE(( ... ), 'Henüz yok')` içine al.
cozum:
SELECT g.gonderi_id,
       COALESCE((SELECT h.islem
            FROM   hareket h
            WHERE  h.gonderi_id = g.gonderi_id
            AND    h.zaman = (SELECT MAX(x.zaman)
                              FROM   hareket x
                              WHERE  x.gonderi_id = g.gonderi_id
                              AND    x.zaman < DATE '2026-02-16')),
           'Henüz yok') AS son_islem
FROM   gonderi g;
ek:
gonderi gonderi_id=9501
hareket gonderi_id=9501 islem='KABUL' zaman=TIMESTAMP '2026-02-15 18:00:00'
hareket gonderi_id=9501 islem='AKTARMA' zaman=TIMESTAMP '2026-02-16 00:00:00'
gonderi gonderi_id=9502
hareket gonderi_id=9502 islem='VARIS' zaman=TIMESTAMP '2026-02-15 18:00:00'
yanlis: `DATE '2026-02-15'` günün başıdır, o gün olanlar sayılmamış. `zaman < DATE '2026-02-16'` yaz.
SELECT g.gonderi_id, COALESCE((SELECT h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman <= DATE '2026-02-15' ORDER BY h.zaman DESC LIMIT 1), 'Henüz yok') AS son_islem FROM gonderi g
yanlis: 16 Şubat tam gece yarısı artık ertesi gün. `<=` değil `<` kullan.
SELECT g.gonderi_id, COALESCE((SELECT h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman <= DATE '2026-02-16' ORDER BY h.zaman DESC LIMIT 1), 'Henüz yok') AS son_islem FROM gonderi g
yanlis: Hareketi olmayan kargolar boş kalmış. Kutunun tamamını `COALESCE` içine alıp `Henüz yok` yazdır.
SELECT g.gonderi_id, (SELECT h.islem FROM hareket h WHERE h.gonderi_id = g.gonderi_id AND h.zaman < DATE '2026-02-16' ORDER BY h.zaman DESC LIMIT 1) AS son_islem FROM gonderi g
```

```alistirma 70.4 İki tablo, tek öykü
1031 numaralı kargonun hareketlerini ve ödemelerini tek listede topla: `tarih`, `olay`, `sube_id`. Hareketlerde `olay` işlemin adı, ödemelerde `ODEME` olsun. Ödeme satırında `sube_id`, ödeme anında geçerli olan şube.
ipucu: İki `SELECT`'i `UNION ALL` ile alt alta koy. İkincisinde üçüncü sütun bir alt sorgu.
ipucu: Alt sorgu: koşul `h.zaman <= o.odeme_tarihi`, sonunda `ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1`. `ODEME` satırı 1031'in olmalı, iki yerde de kargo koşulu gerekli.
cozum:
SELECT zaman AS tarih, islem AS olay, sube_id
FROM   hareket
WHERE  gonderi_id = 1031
UNION  ALL
SELECT o.odeme_tarihi, 'ODEME',
       (SELECT h.sube_id
        FROM   hareket h
        WHERE  h.gonderi_id = o.gonderi_id
        AND    h.zaman <= o.odeme_tarihi
        ORDER  BY h.zaman DESC, h.hareket_id DESC
        LIMIT  1)
FROM   odeme o
WHERE  o.gonderi_id = 1031;
ek:
odeme gonderi_id=1031 odeme_tarihi=TIMESTAMP '2026-02-20 17:32:00'
odeme gonderi_id=1031 odeme_tarihi=TIMESTAMP '2026-02-20 11:00:00'
odeme gonderi_id=1031 odeme_tarihi=TIMESTAMP '2026-02-20 11:00:00'
yanlis: Ödeme satırlarında şube boş. `NULL` yerine o anda geçerli hareketin şubesini getiren bir alt sorgu yaz.
SELECT zaman AS tarih, islem AS olay, sube_id FROM hareket WHERE gonderi_id = 1031 UNION ALL SELECT odeme_tarihi, 'ODEME', NULL FROM odeme WHERE gonderi_id = 1031
yanlis: Kargonun en son şubesini yazmışsın. Ödeme daha önceki bir durakta yapılmış olabilir: `h.zaman <= o.odeme_tarihi`.
SELECT zaman AS tarih, islem AS olay, sube_id FROM hareket WHERE gonderi_id = 1031 UNION ALL SELECT o.odeme_tarihi, 'ODEME', (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) FROM odeme o WHERE o.gonderi_id = 1031
dogru: Boşluğu gruplayıp üstteki satırdan doldurmak da olur.
SELECT tarih, olay, MAX(sube_id) OVER (PARTITION BY grup) AS sube_id FROM (SELECT t.*, COUNT(sube_id) OVER (ORDER BY tarih, oncelik, no) AS grup FROM (SELECT zaman AS tarih, 1 AS oncelik, hareket_id AS no, islem AS olay, sube_id FROM hareket WHERE gonderi_id = 1031 UNION ALL SELECT odeme_tarihi, 2, odeme_id, 'ODEME', NULL FROM odeme WHERE gonderi_id = 1031) t) u
```

```alistirma 70.5 Derindeki hatayı bul
Bu sorgu her şikâyetin yanına, şikâyet açıldığında kargonun bulunduğu şubenin **adını** yazmalıydı. Hata vermiyor ama `sube` sütunu boş geliyor. Hangi katta ne eksik? Düzelt.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT k.sikayet_id,
       (SELECT s.ad
        FROM   sube s
        WHERE  s.sube_id =
               (SELECT h.sube_id
                FROM   hareket h
                WHERE  h.gonderi_id = k.gonderi_id
                AND    h.zaman = (SELECT MAX(x.zaman)
                                  FROM   hareket x
                                  WHERE  x.zaman <= k.acilis))) AS sube
FROM   sikayet k
;
ipucu: İlk şikâyeti seç: kargo 1001, 11 Ocak. En içteki kutuyu bu değerlerle çalıştır. Çıkan zaman 1001'in bir hareketine mi ait?
ipucu: En içteki kutu **bütün** kargolara bakıyor. Onu da dıştaki kargoya bağla.
cozum:
SELECT k.sikayet_id,
       (SELECT s.ad
        FROM   sube s
        WHERE  s.sube_id =
               (SELECT h.sube_id
                FROM   hareket h
                WHERE  h.gonderi_id = k.gonderi_id
                AND    h.zaman = (SELECT MAX(x.zaman)
                                  FROM   hareket x
                                  WHERE  x.gonderi_id = k.gonderi_id
                                  AND    x.zaman <= k.acilis))) AS sube
FROM   sikayet k;
aciklama: Derin sorgularda sık görülen bir hata: bağ bir katta var, bir altındakinde unutulmuş. Hata çıkmaz, sonuç boşalır ya da başka kaydın değeri gelir. Her kat için "bu kutu hangi kargoya bakıyor?" diye sor.
ek:
gonderi gonderi_id=9501
hareket gonderi_id=9501 sube_id=4 zaman=TIMESTAMP '2026-02-10 10:00:00'
hareket gonderi_id=9501 sube_id=6 zaman=TIMESTAMP '2026-02-20 10:00:00'
sikayet gonderi_id=9501 acilis=DATE '2026-02-15'
gonderi gonderi_id=9502
hareket gonderi_id=9502 sube_id=5 zaman=TIMESTAMP '2026-02-10 10:00:00'
yanlis: En içteki kutu hâlâ bütün kargoların son hareketini buluyor. Oraya da `x.gonderi_id = k.gonderi_id` ekle.
SELECT k.sikayet_id, (SELECT s.ad FROM sube s WHERE s.sube_id = (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = k.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.zaman <= k.acilis))) AS sube FROM sikayet k
yanlis: Tarih koşulu kaybolmuş, kargonun bugünkü yeri geliyor. `x.zaman <= k.acilis` kalmalı.
SELECT k.sikayet_id, (SELECT s.ad FROM sube s WHERE s.sube_id = (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = k.gonderi_id AND h.zaman = (SELECT MAX(x.zaman) FROM hareket x WHERE x.gonderi_id = k.gonderi_id))) AS sube FROM sikayet k
```

```alistirma 70.6 Katları azalt
Aşağıdaki sorgu doğru çalışıyor: her ödemenin yanına, ödeme anında kargonun bulunduğu şubenin müdürünü yazıyor. Müdürü olmayan şubede `Müdür yok`, öncesinde hareket yoksa `Hareket yok` yazıyor. **Aynı sonucu** veren, `WITH` kullanan ve şubeyi tek yerde bulan bir hale getir.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT o.odeme_id,
       CASE
         WHEN (SELECT MAX(h.sube_id) FROM hareket h
               WHERE  h.gonderi_id = o.gonderi_id
               AND    h.zaman <= o.odeme_tarihi) IS NULL
         THEN 'Hareket yok'
         ELSE COALESCE((SELECT c.ad FROM calisan c
                   WHERE  c.gorev = 'Şube Müdürü'
                   AND    c.sube_id =
                          (SELECT h.sube_id FROM hareket h
                           WHERE  h.hareket_id =
                                  (SELECT MAX(y.hareket_id) FROM hareket y
                                   WHERE  y.gonderi_id = o.gonderi_id
                                   AND    y.zaman =
                                          (SELECT MAX(x.zaman) FROM hareket x
                                           WHERE  x.gonderi_id = o.gonderi_id
                                           AND    x.zaman <= o.odeme_tarihi)))),
                  'Müdür yok')
       END AS mudur
FROM   odeme o
;
ipucu: İlk adım: `WITH yer AS (SELECT o.odeme_id, (...) AS sube_id FROM odeme o)`. Şubeyi `ORDER BY ... LIMIT 1` ile tek kutuda bul.
ipucu: İkinci adım: `yer`'den oku. `CASE WHEN yer.sube_id IS NULL THEN 'Hareket yok' ELSE COALESCE((SELECT ...), 'Müdür yok') END`.
sart: with\s+\w+\s*(\([^)]*\)\s*)?as\s*\( => Sorgunun bir adımını `WITH` ile ayır.
cozum:
WITH yer AS (
  SELECT o.odeme_id,
         (SELECT h.sube_id
          FROM   hareket h
          WHERE  h.gonderi_id = o.gonderi_id
          AND    h.zaman <= o.odeme_tarihi
          ORDER  BY h.zaman DESC, h.hareket_id DESC
          LIMIT  1) AS sube_id
  FROM   odeme o
)
SELECT y.odeme_id,
       CASE
         WHEN y.sube_id IS NULL THEN 'Hareket yok'
         ELSE COALESCE((SELECT c.ad
                   FROM   calisan c
                   WHERE  c.sube_id = y.sube_id
                   AND    c.gorev = 'Şube Müdürü'),
                  'Müdür yok')
       END AS mudur
FROM   yer y;
aciklama: Şube artık bir kere hesaplanıyor ve bir adı var. Beş kat ikiye indi. Kontrol, senin sonucunu ilk sorgununkiyle karşılaştırdı.
ek:
gonderi gonderi_id=9501 cikis_sube_id=4 varis_sube_id=6
hareket gonderi_id=9501 sube_id=4 islem='KABUL' zaman=TIMESTAMP '2026-02-10 10:00:00'
hareket gonderi_id=9501 sube_id=2 islem='AKTARMA' zaman=TIMESTAMP '2026-02-11 10:00:00'
odeme gonderi_id=9501 odeme_tarihi=TIMESTAMP '2026-02-12 09:00:00'
yanlis: Müdürü olmayan şube ile hiç hareketi olmayan kargo karışmış. Önce `sube_id IS NULL` olanlara `Hareket yok` yaz.
WITH yer AS (SELECT o.odeme_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman <= o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) AS sube_id FROM odeme o) SELECT y.odeme_id, COALESCE((SELECT c.ad FROM calisan c WHERE c.sube_id = y.sube_id AND c.gorev = 'Şube Müdürü'), 'Müdür yok') AS mudur FROM yer y
dogru: Müdürü `LEFT JOIN` ile de bulabilirsin. Bir şubede iki müdür olursa ödeme iki satır olur, buna dikkat.
WITH yer AS (SELECT o.odeme_id, (SELECT h.sube_id FROM hareket h WHERE h.gonderi_id = o.gonderi_id AND h.zaman <= o.odeme_tarihi ORDER BY h.zaman DESC, h.hareket_id DESC LIMIT 1) AS sube_id FROM odeme o) SELECT y.odeme_id, CASE WHEN y.sube_id IS NULL THEN 'Hareket yok' ELSE COALESCE(c.ad, 'Müdür yok') END AS mudur FROM yer y LEFT JOIN calisan c ON c.sube_id = y.sube_id AND c.gorev = 'Şube Müdürü'
```

```alistirma 70.7 Son tarih
Her kargo için `gonderi_id` ve `son_tarih`: kabul, teslim ve **son** ödeme tarihinin en yenisi. Aşağıdaki sorgu teslim edilmemiş ya da ödemesi olmayan kargolarda yanılabiliyor. Düzelt. Hangisi boş olursa olsun, dolu olanların en yenisi gelmeli.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT x.gonderi_id,
       CASE
         WHEN x.teslim_tarihi >= x.odeme
          AND x.teslim_tarihi >= x.kabul_tarihi THEN x.teslim_tarihi
         WHEN x.odeme >= x.teslim_tarihi
          AND x.odeme >= x.kabul_tarihi         THEN x.odeme
         ELSE x.kabul_tarihi
       END AS son_tarih
FROM  (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi,
              (SELECT MAX(o.odeme_tarihi)
               FROM   odeme o
               WHERE  o.gonderi_id = g.gonderi_id) AS odeme
       FROM   gonderi g) x
;
ipucu: İçteki kutu doğru, ona dokunma. Sorun `CASE`'te: `teslim_tarihi` boşken hangi `WHEN` doğru olabilir?
ipucu: Bütün `CASE` yerine `GREATEST(a, COALESCE(b, a), COALESCE(c, a))`. Hiç boş kalmayan sütun `kabul_tarihi`.
cozum:
SELECT x.gonderi_id,
       GREATEST(x.kabul_tarihi,
                COALESCE(x.teslim_tarihi, x.kabul_tarihi),
                COALESCE(x.odeme,         x.kabul_tarihi)) AS son_tarih
FROM  (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi,
              (SELECT MAX(o.odeme_tarihi)
               FROM   odeme o
               WHERE  o.gonderi_id = g.gonderi_id) AS odeme
       FROM   gonderi g) x;
ek:
gonderi gonderi_id=9501 kabul_tarihi=TIMESTAMP '2026-02-10 10:00:00' teslim_tarihi=NULL
odeme gonderi_id=9501 odeme_tarihi=TIMESTAMP '2026-02-20 10:00:00'
gonderi gonderi_id=9502 kabul_tarihi=TIMESTAMP '2026-02-10 10:00:00' teslim_tarihi=TIMESTAMP '2026-02-14 10:00:00'
yanlis: Teslim ya da ödeme boşsa sonuç boş geliyor. `GREATEST` içindeki boş olabilecek her sütunu `COALESCE` ile koru.
SELECT g.gonderi_id, GREATEST(g.kabul_tarihi, g.teslim_tarihi, (SELECT MAX(o.odeme_tarihi) FROM odeme o WHERE o.gonderi_id = g.gonderi_id)) AS son_tarih FROM gonderi g
yanlis: Ödeme tarihi hesaba katılmamış. Üçünü de `GREATEST` içine yaz.
SELECT g.gonderi_id, GREATEST(g.kabul_tarihi, COALESCE(g.teslim_tarihi, g.kabul_tarihi)) AS son_tarih FROM gonderi g
yanlis: Bir tarih boşken karşılaştırma doğru sayılmıyor, `ELSE` kabul tarihini veriyor. `GREATEST` ile `COALESCE` kullan.
SELECT x.gonderi_id, CASE WHEN x.teslim_tarihi >= x.odeme AND x.teslim_tarihi >= x.kabul_tarihi THEN x.teslim_tarihi WHEN x.odeme >= x.teslim_tarihi AND x.odeme >= x.kabul_tarihi THEN x.odeme ELSE x.kabul_tarihi END AS son_tarih FROM (SELECT g.gonderi_id, g.kabul_tarihi, g.teslim_tarihi, (SELECT MAX(o.odeme_tarihi) FROM odeme o WHERE o.gonderi_id = g.gonderi_id) AS odeme FROM gonderi g) x
dogru: Hepsini tek kutuda yazmak da olur.
SELECT g.gonderi_id, GREATEST(g.kabul_tarihi, COALESCE(g.teslim_tarihi, g.kabul_tarihi), COALESCE((SELECT MAX(o.odeme_tarihi) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), g.kabul_tarihi)) AS son_tarih FROM gonderi g
```

```alistirma 70.8 Başkasının sorgusunda saklı hata
Bir iş arkadaşın kurye raporunu bırakıp izne çıktı. Rapor hatasız çalışıyor ama hiçbir kurye için şikâyet göstermiyor. Oysa şikâyetler var. `sikayetli`, kuryenin şikâyet gelen **kargolarının** sayısı olmalı. Tek bir yeri değiştirerek düzelt. Sütunlar aynı kalsın: `calisan_id`, `ad`, `teslim`, `sikayetli`, `durum`.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli,
       CASE
         WHEN t.sikayetli >= 2 THEN 'Görüşülecek'
         WHEN t.sikayetli = 1  THEN 'İzlenecek'
         WHEN t.teslim = 0     THEN 'Teslimatı yok'
         ELSE 'İyi'
       END AS durum
FROM  (SELECT c.calisan_id, c.ad,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.durum = 'TESLIM') AS teslim,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.gonderi_id IN
                      (SELECT k.sikayet_id
                       FROM   sikayet k)) AS sikayetli
       FROM   calisan c
       WHERE  c.gorev = 'Kurye') t
;
ipucu: `sikayetli` hep 0. O sütunu veren kutuyu bul, içindeki en derin `SELECT`'i tek başına çalıştır. Çıkan numaralar kargo numarasına benziyor mu?
ipucu: `IN`'in solunda kargo numarası var. Sağındaki `SELECT` de kargo numarası vermeli.
cozum:
SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli,
       CASE
         WHEN t.sikayetli >= 2 THEN 'Görüşülecek'
         WHEN t.sikayetli = 1  THEN 'İzlenecek'
         WHEN t.teslim = 0     THEN 'Teslimatı yok'
         ELSE 'İyi'
       END AS durum
FROM  (SELECT c.calisan_id, c.ad,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.durum = 'TESLIM') AS teslim,
              (SELECT COUNT(*)
               FROM   gonderi g
               WHERE  g.kurye_id = c.calisan_id
               AND    g.gonderi_id IN
                      (SELECT k.gonderi_id
                       FROM   sikayet k)) AS sikayetli
       FROM   calisan c
       WHERE  c.gorev = 'Kurye') t;
aciklama: İki taraf da sayı olduğu için MySQL uyarmadı. Hiç eşleşmeyen ya da hep 0 veren bir `IN` görünce iki tarafı ayrı ayrı çalıştırıp birkaç değere bak.
ek:
calisan calisan_id=951 sube_id=4 gorev='Kurye'
gonderi gonderi_id=9501 kurye_id=951
sikayet gonderi_id=9501
sikayet gonderi_id=9501
yanlis: Şikâyet sayısı hâlâ 0. En derindeki kutu şikâyetin kendi numarasını veriyor, `IN`'in solunda ise kargo numarası var. İkisi aynı şey olmalı.
SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli, CASE WHEN t.sikayetli >= 2 THEN 'Görüşülecek' WHEN t.sikayetli = 1 THEN 'İzlenecek' WHEN t.teslim = 0 THEN 'Teslimatı yok' ELSE 'İyi' END AS durum FROM (SELECT c.calisan_id, c.ad, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.durum = 'TESLIM') AS teslim, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.gonderi_id IN (SELECT k.sikayet_id FROM sikayet k)) AS sikayetli FROM calisan c WHERE c.gorev = 'Kurye') t
yanlis: Bir kargonun iki şikâyeti varsa iki kere sayılmış. Soru şikâyetli **kargo** sayısı: `JOIN` yerine `IN` kalsın.
SELECT t.calisan_id, t.ad, t.teslim, t.sikayetli, CASE WHEN t.sikayetli >= 2 THEN 'Görüşülecek' WHEN t.sikayetli = 1 THEN 'İzlenecek' WHEN t.teslim = 0 THEN 'Teslimatı yok' ELSE 'İyi' END AS durum FROM (SELECT c.calisan_id, c.ad, (SELECT COUNT(*) FROM gonderi g WHERE g.kurye_id = c.calisan_id AND g.durum = 'TESLIM') AS teslim, (SELECT COUNT(*) FROM gonderi g JOIN sikayet k ON k.gonderi_id = g.gonderi_id WHERE g.kurye_id = c.calisan_id) AS sikayetli FROM calisan c WHERE c.gorev = 'Kurye') t
```
