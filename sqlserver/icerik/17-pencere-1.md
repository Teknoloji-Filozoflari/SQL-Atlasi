---
no: 17
ad: Pencere fonksiyonları: sıra numarası ve toplam
kisim: 3
ozet: GROUP BY gibi kovalara bakar ama satırları birleştirmez. Her satır yerinde kalır, yanına kovasının bilgisi gelir.
---
`GROUP BY` kovadaki satırları tek satıra indirir, tek tek kargolar kaybolur. Bazen ikisini birden istersin: "kargoları listele, **yanına da** şubesinin toplamını yaz". Pencere fonksiyonu tam bunu yapar: her satır, kendi kovasına bir pencereden bakar ve gördüğünü yanına yazar.

```sahne Her şubenin en pahalı iki kargosu
SELECT *
FROM  (SELECT cikis_sube_id, gonderi_id, ucret,
              ROW_NUMBER() OVER (PARTITION BY cikis_sube_id
                                 ORDER BY ucret DESC, gonderi_id) AS sira
       FROM   gonderi
       WHERE  durum = 'IADE' OR durum = 'YOLDA') t
WHERE  sira <= 2
=== İçteki sorgunun satırları
koli: 1
isik: FROM   gonderi || WHERE  durum = 'IADE' OR durum = 'YOLDA'
İade olan ya da yolda olan on kargo.
--- gonderi
SELECT gonderi_id AS "_k", cikis_sube_id, gonderi_id, ucret FROM gonderi WHERE durum IN ('IADE', 'YOLDA') ORDER BY gonderi_id
=== PARTITION BY kovalara ayırır
koli: 1
isik: PARTITION BY cikis_sube_id
Aynı şubenin kargoları yan yana gelir. `GROUP BY`'dan farkı: **satırlar birleşmez**, on satır hâlâ on satır.
--- Kovalar
SELECT gonderi_id AS "_k", CONCAT('g', DENSE_RANK() OVER (ORDER BY cikis_sube_id)) AS "_t", cikis_sube_id, gonderi_id, ucret FROM gonderi WHERE durum IN ('IADE', 'YOLDA') ORDER BY cikis_sube_id, gonderi_id
=== ORDER BY kovanın içini sıralar
koli: 1
isik: ORDER BY ucret DESC, gonderi_id
Her kova kendi içinde, ücreti büyük olandan küçüğe dizilir.
--- Kovalar, içi sıralı
SELECT gonderi_id AS "_k", CONCAT('g', DENSE_RANK() OVER (ORDER BY cikis_sube_id)) AS "_t", cikis_sube_id, gonderi_id, ucret FROM gonderi WHERE durum IN ('IADE', 'YOLDA') ORDER BY cikis_sube_id, ucret DESC, gonderi_id
=== ROW_NUMBER numara verir
koli: 1
isik: ROW_NUMBER() OVER || AS sira
Kovanın başından 1, 2, 3 diye sayar. Yeni kovada sayı baştan başlar.
--- Numaralanmış
SELECT gonderi_id AS "_k", CONCAT('g', DENSE_RANK() OVER (ORDER BY cikis_sube_id)) AS "_t", cikis_sube_id, gonderi_id, ucret, ROW_NUMBER() OVER (PARTITION BY cikis_sube_id ORDER BY ucret DESC, gonderi_id) AS sira FROM gonderi WHERE durum IN ('IADE', 'YOLDA') ORDER BY cikis_sube_id, sira
=== Dıştaki sorgu ilk ikiyi bırakır
koli: 0
isik: WHERE  sira <= 2
`WHERE`, pencere fonksiyonundan **önce** çalıştığı için `sira`'yı aynı sorguda göremez. O yüzden bir kat dışarı çıktık.
--- Sonuç
SELECT gonderi_id AS "_k", CASE WHEN sira <= 2 THEN 'tut' ELSE 'sil' END AS "_t", cikis_sube_id, gonderi_id, ucret, sira FROM (SELECT cikis_sube_id, gonderi_id, ucret, ROW_NUMBER() OVER (PARTITION BY cikis_sube_id ORDER BY ucret DESC, gonderi_id) AS sira FROM gonderi WHERE durum IN ('IADE', 'YOLDA')) t ORDER BY cikis_sube_id, sira
```

Bu kalıbı ezberle: **içeride numarala, dışarıda ele.** "Her müşterinin son kargosu", "her şubenin en çok kazananı", "her kargonun en son hareketi" hep aynı kalıptır.

Kovanın yalnızca **birinci** satırı gerekiyorsa tek katlık bir kısaltma da görürsün: `TOP (1) WITH TIES`. Her kovanın birincisi 1 numarayı alır, yani hepsi sıralamada eşittir. `WITH TIES` eşitlerin hepsini getirir:

```sql
SELECT TOP (1) WITH TIES cikis_sube_id, gonderi_id, ucret
FROM   gonderi
WHERE  durum = 'IADE' OR durum = 'YOLDA'
ORDER  BY ROW_NUMBER() OVER (PARTITION BY cikis_sube_id
                             ORDER BY ucret DESC, gonderi_id);
```

Güzel numara ama `ORDER BY` bu işe harcandığı için sonucu başka bir sıraya dizemezsin. İlk iki, ilk üç gibi istekler için de `ROW_NUMBER` kalıbına dönersin.

> [!bilgi] QUALIFY görürsen
> Snowflake, BigQuery ve Oracle'ın son sürümünde pencere sonucunu aynı katta süzen `QUALIFY` var. SQL Server'da yok: bir kat dışarı çıkarsın.

## Üç numaralama

Eşitlik olunca üçü farklı davranır:

```sql
SELECT gonderi_id, ucret,
       ROW_NUMBER() OVER (ORDER BY ucret DESC, gonderi_id) AS satir_no,
       RANK()       OVER (ORDER BY ucret DESC)             AS rank_,
       DENSE_RANK() OVER (ORDER BY ucret DESC)             AS dense_rank_
FROM   gonderi
WHERE  hizmet = 'AYNI_GUN'
ORDER  BY satir_no;
```

| Fonksiyon | Eşit olanlara | Sonrakine |
|---|---|---|
| `ROW_NUMBER` | Yine de ayrı numara verir | Bir sonraki numara |
| `RANK` | Aynı sıra | Atlar: 1, 1, 1, **4** (yarıştaki gibi) |
| `DENSE_RANK` | Aynı sıra | Atlamaz: 1, 1, 1, **2** |

```tahmin
Maaşlar 90, 80, 80, 70. "En yüksek **ikinci maaşı** alan herkes" için hangisi doğru?
- `ROW_NUMBER() ... = 2`
- `RANK() ... = 3`
* `DENSE_RANK() ... = 2`
> `ROW_NUMBER` 80 alanlardan yalnızca birini getirir, hangisi olduğu da belirsizdir. `RANK` için 3 diye bir sıra yok: 1, 2, 2, 4. `DENSE_RANK` farklı değerleri sayar: 90 birinci, 80 ikinci.
```

## Kovanın toplamı, satırın yanında

`COUNT`, `SUM`, `AVG`, `MAX` gibi fonksiyonların arkasına `OVER (...)` koyunca onlar da pencere fonksiyonu olur. Parantezin içi boşsa pencere **bütün tablo** demektir.

```sql satir=6
SELECT cikis_sube_id, gonderi_id, ucret,
       SUM(ucret) OVER (PARTITION BY cikis_sube_id)                         AS sube_toplam,
       CAST(100 * ucret / SUM(ucret) OVER (PARTITION BY cikis_sube_id) AS decimal(10,1)) AS yuzde,
       COUNT(*)   OVER ()                                                   AS butun_kargo
FROM   gonderi
ORDER  BY cikis_sube_id, yuzde DESC;
```

"Ortalamasından pahalı olanlar" sorusunu [[13]]. bölümde bağlı alt sorguyla, [[14]]. bölümde `WITH` ile çözmüştük. Bu üçüncü ve çoğu zaman en kısa yol:

```sql
SELECT gonderi_id, cikis_sube_id, ucret, CAST(ort AS decimal(10,2)) AS sube_ort
FROM  (SELECT gonderi_id, cikis_sube_id, ucret,
              AVG(ucret) OVER (PARTITION BY cikis_sube_id) AS ort
       FROM   gonderi
       WHERE  durum = 'TESLIM') t
WHERE  ucret > 1.5 * ort
ORDER  BY gonderi_id;
```

## Ortadaki değer: medyan

Ortalama birkaç çok pahalı kargoyla yukarı kaçar. Tam ortadaki değeri `PERCENTILE_CONT(0.5)` verir. SQL Server'da bu bir pencere fonksiyonudur: `OVER` ister, satırları birleştirmez. Hizmet başına tek satır için `DISTINCT` ekle:

```sql
SELECT DISTINCT hizmet,
       PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY ucret)
                            OVER (PARTITION BY hizmet) AS ortadaki,
       CAST(AVG(ucret) OVER (PARTITION BY hizmet) AS decimal(10,2)) AS ortalama
FROM   gonderi
ORDER  BY hizmet;
```

## Ne zaman çalışır?

Pencere fonksiyonları `WHERE`, `GROUP BY` ve `HAVING` bittikten **sonra**, `ORDER BY`'dan hemen önce çalışır. Bundan iki sonuç çıkar:

- `WHERE` içinde pencere fonksiyonu yazamazsın. "Windowed functions can only appear in the SELECT or ORDER BY clauses" hatası alırsın.
- `GROUP BY` sonucunun üstünde de çalışır. Önce topla, sonra sırala:

```sql
SELECT cikis_sube_id,
       SUM(ucret)                              AS ciro,
       RANK() OVER (ORDER BY SUM(ucret) DESC)  AS ciro_sirasi
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY ciro_sirasi;
```

```sql hata
SELECT gonderi_id, ucret
FROM   gonderi
WHERE  ROW_NUMBER() OVER (ORDER BY ucret DESC) <= 3;
```

> [!is] Tekrar eden kayıtları bulmak ve silmek
> Aynı kayıt iki kere girilmişse, tekrarı belirleyen sütunlara göre `PARTITION BY` yapıp numara ver. Numarası 1'den büyük olanlar fazlalıktır. Silmeden önce mutlaka `SELECT` ile bak.

```alistirma 17.1 Son hareket
Her kargonun **en son** hareketini getir: `gonderi_id`, `islem`, `zaman`. Yalnızca numarası 1050 ve üstü olan kargolar.
ipucu: Hareketleri kargo başına numarala, en yenisi 1 olsun. Pencerenin sonucu aynı katın `WHERE`'inde kullanılamaz, bir kat dışarı çık.
ipucu: `ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira`, dışarıda `WHERE sira = 1`.
cozum:
SELECT gonderi_id, islem, zaman
FROM  (SELECT gonderi_id, islem, zaman,
              ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC) AS sira
       FROM   hareket
       WHERE  gonderi_id >= 1050) t
WHERE  sira = 1;
dogru: `TOP (1) WITH TIES` da kargo başına en üstteki satırı bırakır.
SELECT TOP (1) WITH TIES gonderi_id, islem, zaman FROM hareket WHERE gonderi_id >= 1050 ORDER BY ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman DESC)
yanlis: Bunlar kargoların **ilk** hareketi. Sıralamayı `DESC` yap.
SELECT gonderi_id, islem, zaman FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (PARTITION BY gonderi_id ORDER BY zaman) AS sira FROM hareket WHERE gonderi_id >= 1050) t WHERE sira = 1
yanlis: Tek satır gelmiş: `PARTITION BY` olmadığı için bütün kargolar tek kova sayılmış.
SELECT gonderi_id, islem, zaman FROM (SELECT gonderi_id, islem, zaman, ROW_NUMBER() OVER (ORDER BY zaman DESC) AS sira FROM hareket WHERE gonderi_id >= 1050) t WHERE sira = 1
```

```alistirma 17.2 Görevinde en çok kazananlar
Her görevde **en yüksek maaşı** alan herkesin `gorev`, `ad`, `maas` değerlerini getir. Eşitlik varsa hepsi gelsin.
ipucu: Her görevi ayrı sırala. Eşit maaş alan iki kişiye aynı sıra numarasını veren fonksiyonu seç.
ipucu: `RANK() OVER (PARTITION BY gorev ORDER BY maas DESC) AS sira`, dışarıda `WHERE sira = 1`.
cozum:
SELECT gorev, ad, maas
FROM  (SELECT gorev, ad, maas,
              RANK() OVER (PARTITION BY gorev ORDER BY maas DESC) AS sira
       FROM   calisan) t
WHERE  sira = 1;
ek:
calisan ad='Eşit' maas=54000
calisan ad='Eşit' maas=54000
calisan ad='Ortak' gorev='Şube Müdürü' maas=92000
yanlis: En düşük maaşlılar gelmiş, sıralama ters.
SELECT gorev, ad, maas FROM (SELECT gorev, ad, maas, RANK() OVER (PARTITION BY gorev ORDER BY maas) AS sira FROM calisan) t WHERE sira = 1
yanlis: Aynı en yüksek maaşı alan iki kişiden yalnızca biri geliyor. `ROW_NUMBER` eşitlere de ayrı numara verir, `RANK` aynı numarayı verir.
SELECT gorev, ad, maas FROM (SELECT gorev, ad, maas, ROW_NUMBER() OVER (PARTITION BY gorev ORDER BY maas DESC) AS sira FROM calisan) t WHERE sira = 1
dogru: En yükseği pencereyle yanına yazıp eşitlemek de olur.
SELECT gorev, ad, maas FROM (SELECT gorev, ad, maas, MAX(maas) OVER (PARTITION BY gorev) AS en FROM calisan) t WHERE maas = en
```

```alistirma 17.3 Müşterinin payı
Kargo göndermiş her müşterinin `gonderen_id` değerini, toplam ücretini (`toplam`) ve bunun şirketin bütün cirosu içindeki yüzdesini (`yuzde`, bir basamak) getir.
ipucu: Önce müşteri başına topla. Sonra o toplamların toplamına böl: pencere fonksiyonu `GROUP BY`'dan sonra çalışır.
ipucu: Genel toplam: `SUM(SUM(ucret)) OVER ()`. Yüzde için 100 ile çarp, `CAST(... AS decimal(10,1))` ile yuvarla.
cozum:
SELECT gonderen_id,
       SUM(ucret)                                             AS toplam,
       CAST(100 * SUM(ucret) / SUM(SUM(ucret)) OVER () AS decimal(10,1))   AS yuzde
FROM   gonderi
GROUP  BY gonderen_id;
yanlis: 100 ile çarpılmamış, yüzde değil oran çıkmış.
SELECT gonderen_id, SUM(ucret) AS toplam, CAST(SUM(ucret) / SUM(SUM(ucret)) OVER () AS decimal(10,1)) AS yuzde FROM gonderi GROUP BY gonderen_id
```

```alistirma 17.4 İlk kargosu neydi?
Her müşterinin ilk kargosunun `gonderen_id`, `gonderi_id`, `kabul_tarihi` ve müşterinin **toplam** kargo sayısını (`toplam`) getir.
ipucu: İçeride iki pencere olsun: biri kargoları numaralasın, biri müşterinin bütün kargolarını saysın. İkisinin de `ORDER BY`'ı olmak zorunda değil.
ipucu: `ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi)` ve `COUNT(*) OVER (PARTITION BY gonderen_id)`.
cozum:
SELECT gonderen_id, gonderi_id, kabul_tarihi, toplam
FROM  (SELECT gonderen_id, gonderi_id, kabul_tarihi,
              ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS sira,
              COUNT(*)     OVER (PARTITION BY gonderen_id)                       AS toplam
       FROM   gonderi) t
WHERE  sira = 1;
yanlis: `COUNT(*) OVER` içine `ORDER BY` yazınca sayı o satıra **kadar** olanları verir, bu yüzden hepsi 1 çıktı. Bir sonraki bölümün konusu.
SELECT gonderen_id, gonderi_id, kabul_tarihi, toplam FROM (SELECT gonderen_id, gonderi_id, kabul_tarihi, ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS sira, COUNT(*) OVER (PARTITION BY gonderen_id ORDER BY kabul_tarihi) AS toplam FROM gonderi) t WHERE sira = 1
```
