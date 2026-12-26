---
no: 14
ad: WITH: iç içeyi yukarıdan aşağı yazmak
kisim: 2
ozet: Her ara sonuca bir ad ver, sırayla yaz. Aynı sorgu, ama okunabilir hâli.
---
İç içe sorguyu okumak için en içteki paranteze inip dışarı çıkman gerekiyor. `WITH` aynı işi **yukarıdan aşağı** yazdırır: önce küçük parçalara ad verirsin, sonra o adları tablo gibi kullanırsın. MySQL açısından ikisi çoğu zaman aynı sorgudur, fark okuyan içindir.

```sahne Şubesinin ortalamasının çok üstünde kalan kargolar
WITH teslim AS (
  SELECT gonderi_id, cikis_sube_id, ucret
  FROM   gonderi
  WHERE  durum = 'TESLIM'
), ortalama AS (
  SELECT cikis_sube_id, AVG(ucret) AS ort
  FROM   teslim
  GROUP  BY cikis_sube_id
)
SELECT t.gonderi_id, t.ucret, ROUND(o.ort, 2) AS sube_ort
FROM   teslim t
JOIN   ortalama o ON o.cikis_sube_id = t.cikis_sube_id
WHERE  t.ucret > 1.5 * o.ort
=== Birinci parça: teslim
koli: 1
isik: WITH teslim AS
Parantezin içindeki sorgu çalışır, sonucuna `teslim` adı verilir. Bundan sonra `teslim` bir tablo gibi kullanılabilir.
--- teslim (43 satırdan ilk 8'i)
SELECT gonderi_id AS "_k", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE durum = 'TESLIM' AND gonderi_id <= 1008 ORDER BY gonderi_id
=== İkinci parça birinciyi kullanır
koli: 2
isik: ortalama AS || FROM   teslim
`ortalama`, `gonderi` tablosuna değil, az önce kurduğumuz `teslim`'e bakar. Her parça, kendinden **önce** yazılanları görebilir.
--- ortalama
SELECT CONCAT('s', cikis_sube_id) AS "_k", cikis_sube_id, ROUND(AVG(ucret), 2) AS ort FROM gonderi WHERE durum = 'TESLIM' GROUP BY cikis_sube_id ORDER BY cikis_sube_id
=== Asıl sorgu ikisini birleştirir
koli: 0
isik: FROM   teslim t || JOIN   ortalama o ON o.cikis_sube_id = t.cikis_sube_id
Her kargonun yanına, çıktığı şubenin ortalaması gelir.
--- teslim ile ortalama yan yana (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, cikis_sube_id, ucret, ROUND(ort, 2) AS ort FROM (SELECT gonderi_id, cikis_sube_id, ucret, AVG(ucret) OVER (PARTITION BY cikis_sube_id) AS ort FROM gonderi WHERE durum = 'TESLIM') t WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Sonuç
koli: 0
isik: WHERE  t.ucret > 1.5 * o.ort
Ücreti, şubesinin ortalamasının bir buçuk katını geçenler.
--- Sonuç
SELECT gonderi_id AS "_k", gonderi_id, ucret, ROUND(ort, 2) AS sube_ort FROM (SELECT gonderi_id, cikis_sube_id, ucret, AVG(ucret) OVER (PARTITION BY cikis_sube_id) AS ort FROM gonderi WHERE durum = 'TESLIM') t WHERE ucret > 1.5 * ort ORDER BY gonderi_id
```

## Yazım kuralı

```metin
WITH birinci AS (SELECT ...),
     ikinci  AS (SELECT ... FROM birinci ...)
SELECT ...
FROM   ikinci
```

- `WITH` bir kere yazılır, parçalar **virgülle** ayrılır.
- Son parçadan sonra virgül yok, hemen asıl `SELECT` gelir.
- Adlar yalnızca bu sorgu boyunca yaşar. Veritabanında bir şey oluşmaz.

## Neye yarar?

**Parçayı tek başına denersin.** Uzun bir `WITH` sorgusunda ikinci parçanın ne verdiğini merak ediyorsan, en alttaki asıl sorguyu geçici olarak `SELECT * FROM ikinci` yap ve çalıştır. Hiçbir şeyi silmeden adım adım ilerlersin.

**Aynı parçayı iki kere yazmazsın.** İç içe sorguda aynı alt sorgu iki yerde gerekirse kopyalarsın ve bir gün birini düzeltip diğerini unutursun. Burada adı iki kere yazarsın:

```sql ad="ciro parçası iki yerde kullanıldı"
WITH ciro AS (
  SELECT cikis_sube_id, SUM(ucret) AS toplam
  FROM   gonderi
  GROUP  BY cikis_sube_id
)
SELECT s.ad, c.toplam
FROM   ciro c
JOIN   sube s ON s.sube_id = c.cikis_sube_id
WHERE  c.toplam > (SELECT AVG(toplam) FROM ciro)
ORDER  BY c.toplam DESC;
```

Aynı kutunun üç kere kopyalandığı bir sorguyu toparlamak [[70|çok katlı sorgular bölümünde]].

**Küçük bir deneme tablosu kurarsın.** Gerçek tabloda örnek yoksa veriyi sorgunun içinde `VALUES` ile yazabilirsin:

```sql
WITH deneme (ad, puan) AS (
  VALUES ROW('Ada', 80),
         ROW('Efe', NULL),
         ROW('Ela', 65)
)
SELECT ad, puan, COALESCE(puan, 0) AS puan_ya_da_sifir
FROM   deneme;
```

Her satırın başındaki `ROW` MySQL'e özeldir. Başka veritabanından gelen `VALUES ('Ada', 80)` yazımı burada söz dizimi hatası verir. (`INSERT` cümlesinde `ROW` gerekmez.)

```tahmin
Bu sorgu ne yapar?
~~~
WITH a AS (SELECT * FROM b),
     b AS (SELECT * FROM sube)
SELECT COUNT(*) FROM a
~~~
- 10 döndürür
- 0 döndürür
* Hata verir
> `a` parçası `b`'yi kullanıyor ama `b` ondan sonra yazılmış. Bir parça yalnızca kendinden **önce** yazılanları görür. MySQL `Table 'atlas.b' doesn't exist` der. İkisinin yerini değiştirince çalışır.
```

## Kendini çağıran WITH: satır üretmek

Bir parçanın kendi adını kullanmasını istiyorsan `WITH RECURSIVE` yazarsın. `RECURSIVE` kelimesi zorunludur, yazmazsan MySQL "böyle bir tablo yok" der. (Oracle bu kelimeyi istemez, oradan gelen sorguda ilk ekleyeceğin şey budur.) İlk `SELECT` başlangıç satırını verir, `UNION ALL`'dan sonraki kısım bir önceki satırdan yenisini üretir, koşul tutmayınca durur.

```sql satir=10 ad="23 ile 29 Mart arasındaki günler"
WITH RECURSIVE gunler (gun) AS (
  SELECT DATE '2026-03-23'
  UNION ALL
  SELECT gun + INTERVAL 1 DAY FROM gunler
  WHERE  gun < DATE '2026-03-29'
)
SELECT gun, DAYNAME(gun) AS adi
FROM   gunler;
```

> [!dikkat] Bin satırda durur
> MySQL kendini en fazla **1000** kere çağırtır, sonra "Recursive query aborted after 1001 iterations" hatasıyla keser. Unuttuğun bir durma koşulu sunucuyu böylece kilitlemez. Daha uzun bir takvim gerekiyorsa sınırı kendi oturumun için büyüt: `SET SESSION cte_max_recursion_depth = 5000;`. PostgreSQL'deki `generate_series` MySQL'de yoktur, satır üretmenin yolu budur.

Bu ne işe yarar? Tabloda **olmayan** günleri göstermeye. Pazar günü hiç kargo kabul edilmediyse `GROUP BY` o günü yazmaz. Takvimi kendin üretip `LEFT JOIN` ile bağlarsan yazar:

```sql satir=10
WITH RECURSIVE gunler (gun) AS (
  SELECT DATE '2026-03-16'
  UNION ALL
  SELECT gun + INTERVAL 1 DAY FROM gunler
  WHERE  gun < DATE '2026-03-22'
)
SELECT d.gun, COUNT(g.gonderi_id) AS kabul
FROM   gunler d
LEFT   JOIN gonderi g ON g.kabul_tarihi >= d.gun AND g.kabul_tarihi < d.gun + INTERVAL 1 DAY
GROUP  BY d.gun
ORDER  BY d.gun;
```

Aynı yöntem, amir ve memur gibi iç içe geçmiş yapılarda dolaşmak için de kullanılır. O [[20]]. bölümün konusu.

> [!is] WITH hızlandırır mı?
> Kendiliğinden değil. MySQL basit bir parçayı kullanıldığı yere açar. İçinde `GROUP BY` gibi açılamayan bir iş varsa sonucu bir kere hesaplar, saklar ve kaç yerde kullanırsan kullan onu okur. `WITH`'i hız için değil, **okunsun** diye kullan.

```alistirma 14.1 İç içeyi WITH'e çevir
Şu sorguyu `WITH` ile yeniden yaz: en az 8 kargo çıkarmış şubelerin adı (`ad`) ve kargo sayısı (`adet`).
sart: ^\s*WITH\s => Sonuç tutuyor ama soru WITH ile yazmanı istiyor.
baslangic:
SELECT s.ad, x.adet
FROM  (SELECT cikis_sube_id, COUNT(*) AS adet
       FROM   gonderi
       GROUP  BY cikis_sube_id) x
JOIN   sube s ON s.sube_id = x.cikis_sube_id
WHERE  x.adet >= 8;
ipucu: Hiçbir şeyi yeniden hesaplama. Parantezin içindekini yukarı taşı, yerine yalnızca adını yaz.
ipucu: `WITH x AS ( ... )` ile başla, ardından gelen `SELECT`'te `FROM x` yaz.
cozum:
WITH x AS (
  SELECT cikis_sube_id, COUNT(*) AS adet
  FROM   gonderi
  GROUP  BY cikis_sube_id
)
SELECT s.ad, x.adet
FROM   x
JOIN   sube s ON s.sube_id = x.cikis_sube_id
WHERE  x.adet >= 8;
ek:
gonderi cikis_sube_id=92 varis_sube_id=4
gonderi cikis_sube_id=92 varis_sube_id=4
gonderi cikis_sube_id=92 varis_sube_id=4
gonderi cikis_sube_id=92 varis_sube_id=4
gonderi cikis_sube_id=10
yanlis: Sonuç tutuyor ama soru WITH ile yazmanı istiyor.
SELECT s.ad, x.adet FROM (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) x JOIN sube s ON s.sube_id = x.cikis_sube_id WHERE x.adet >= 8
yanlis: Tam 8 kargosu olan şubeler kaybolmuş. "En az 8" dediği için `>=`.
WITH x AS (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) SELECT s.ad, x.adet FROM x JOIN sube s ON s.sube_id = x.cikis_sube_id WHERE x.adet > 8
dogru: Elemeyi yukarıda HAVING ile yapmak da olur.
WITH x AS (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id HAVING COUNT(*) >= 8) SELECT s.ad, x.adet FROM x JOIN sube s ON s.sube_id = x.cikis_sube_id
```

```alistirma 14.2 Müşteri özeti
İki parça kur: müşteri başına kargo sayısı ve toplam ücret (`kargo`), müşteri başına şikâyet sayısı (`dert`). Sonra **en az bir şikâyeti olan** müşterilerin `ad`, `kargo_sayisi`, `toplam`, `sikayet_sayisi` değerlerini getir.
ipucu: Şikâyette müşteri numarası yok, kargo üzerinden bulunur. İki parçayı ayrı ayrı topla, en sonda birleştir.
ipucu: `dert` parçası: `sikayet` ile `gonderi`'yi birleştir, `gonderen_id`'ye göre grupla. `kargo` parçasında şikâyet hiç geçmesin.
cozum:
WITH kargo AS (
  SELECT gonderen_id, COUNT(*) AS kargo_sayisi, SUM(ucret) AS toplam
  FROM   gonderi
  GROUP  BY gonderen_id
), dert AS (
  SELECT g.gonderen_id, COUNT(*) AS sikayet_sayisi
  FROM   sikayet s
  JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
  GROUP  BY g.gonderen_id
)
SELECT m.ad, k.kargo_sayisi, k.toplam, d.sikayet_sayisi
FROM   musteri m
JOIN   kargo k ON k.gonderen_id = m.musteri_id
JOIN   dert  d ON d.gonderen_id = m.musteri_id;
yanlis: Kargo sayısı yalnızca şikâyetli kargoları saymış. Kargoları ayrı bir parçada, şikâyetle birleştirmeden topla.
SELECT m.ad, COUNT(DISTINCT g.gonderi_id) AS kargo_sayisi, SUM(g.ucret) AS toplam, COUNT(*) AS sikayet_sayisi FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY m.ad
```

```alistirma 14.3 Boş günler de görünsün
1 ile 7 Mart 2026 arasındaki **her gün** için teslim edilen kargo sayısını getir. Hiç teslim olmayan gün 0 yazsın. Sütunlar: `gun`, `teslim`.
ipucu: Olmayan gün hiçbir tabloda yazmaz, yedi günü kendin üretmelisin. Sonra kargoları o günlere `LEFT JOIN` ile bağla.
ipucu: Günler: `WITH RECURSIVE gunler (gun) AS (SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM gunler WHERE ...)`. Sayı: `COUNT(g.gonderi_id)`.
cozum:
WITH RECURSIVE gunler (gun) AS (
  SELECT DATE '2026-03-01'
  UNION ALL
  SELECT gun + INTERVAL 1 DAY FROM gunler
  WHERE  gun < DATE '2026-03-07'
)
SELECT d.gun, COUNT(g.gonderi_id) AS teslim
FROM   gunler d
LEFT   JOIN gonderi g ON g.teslim_tarihi >= d.gun AND g.teslim_tarihi < d.gun + INTERVAL 1 DAY
GROUP  BY d.gun;
ek:
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-01 00:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-04 00:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-07 23:59:59'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-08 00:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-02-28 23:59:59'
yanlis: Boş günlerde de 1 yazıyor. `COUNT(*)` satırı sayar, eşi olmayan gün de bir satırdır. Kargo numarasını say.
WITH RECURSIVE gunler (gun) AS (SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM gunler WHERE gun < DATE '2026-03-07') SELECT d.gun, COUNT(*) AS teslim FROM gunler d LEFT JOIN gonderi g ON g.teslim_tarihi >= d.gun AND g.teslim_tarihi < d.gun + INTERVAL 1 DAY GROUP BY d.gun
yanlis: Teslim olmayan günler listeden düşmüş. `JOIN` yerine `LEFT JOIN` gerekiyor.
SELECT DATE(teslim_tarihi) AS gun, COUNT(*) AS teslim FROM gonderi WHERE teslim_tarihi >= DATE '2026-03-01' AND teslim_tarihi < DATE '2026-03-08' GROUP BY DATE(teslim_tarihi)
dogru: Yedi günü elle yazmak da olur, aralık kısayken pratiktir.
SELECT d.gun, COUNT(g.gonderi_id) AS teslim FROM (VALUES ROW(DATE '2026-03-01'), ROW(DATE '2026-03-02'), ROW(DATE '2026-03-03'), ROW(DATE '2026-03-04'), ROW(DATE '2026-03-05'), ROW(DATE '2026-03-06'), ROW(DATE '2026-03-07')) AS d (gun) LEFT JOIN gonderi g ON g.teslim_tarihi >= d.gun AND g.teslim_tarihi < d.gun + INTERVAL 1 DAY GROUP BY d.gun
```
