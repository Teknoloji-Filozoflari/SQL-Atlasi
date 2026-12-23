---
no: 10
ad: INNER JOIN: iki tabloyu yan yana getirmek
kisim: 2
ozet: Her satır, karşı tablodaki eşini bulur. Eşi yoksa düşer, birden çok eşi varsa çoğalır.
---
Kargonun gittiği şubenin **adı** `gonderi` tablosunda yok, yalnızca numarası var. Ad `sube` tablosunda. Bilgi iki tabloya bölündüğünde onları `JOIN` yan yana getirir.

```sahne Her kargo hangi şubeden çıktı?
SELECT g.gonderi_id, s.ad, g.ucret
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
WHERE  g.gonderi_id <= 1006
=== İki ayrı tablo
isik: FROM   gonderi g || JOIN   sube s
`g` ve `s` tabloların kısa adı. Uzun sorgularda "bu sütun hangi tablodan?" sorusunun cevabı bu harflerdir.
--- gonderi g
SELECT 'g' || gonderi_id AS "_k", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE gonderi_id <= 1006 ORDER BY gonderi_id
--- sube s
SELECT 's' || sube_id AS "_k", sube_id, ad FROM sube ORDER BY sube_id
=== ON: kim kimin eşi?
isik: ON s.sube_id = g.cikis_sube_id
Her kargo için `sube` tablosunda numarası tutan satır aranır. Aynı renktekiler eştir.
--- gonderi g
SELECT 'g' || gonderi_id AS "_k", 'g' || (DENSE_RANK() OVER (ORDER BY cikis_sube_id)) AS "_t", 's' || cikis_sube_id AS "_b", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE gonderi_id <= 1006 ORDER BY gonderi_id
--- sube s
SELECT 's' || s.sube_id AS "_k", NVL2(x.sira, 'g' || x.sira, 'soluk') AS "_t", s.sube_id, s.ad FROM sube s LEFT JOIN (SELECT cikis_sube_id, DENSE_RANK() OVER (ORDER BY cikis_sube_id) sira FROM (SELECT DISTINCT cikis_sube_id FROM gonderi WHERE gonderi_id <= 1006)) x ON x.cikis_sube_id = s.sube_id ORDER BY s.sube_id
=== Eşler yan yana gelir
isik: JOIN   sube s ON s.sube_id = g.cikis_sube_id
Artık tek bir geniş tablo var. Aynı şubeden çıkan kargolar şubenin bilgisini tekrar tekrar taşır, bu normal.
--- gonderi ile sube yan yana
SELECT 'g' || g.gonderi_id AS "_k", 'g' || (DENSE_RANK() OVER (ORDER BY g.cikis_sube_id)) AS "_t", g.gonderi_id, g.cikis_sube_id, g.ucret, s.sube_id, s.ad FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE g.gonderi_id <= 1006 ORDER BY g.gonderi_id
=== SELECT istediğini alır
isik: SELECT g.gonderi_id, s.ad, g.ucret
Geniş tablodan yalnızca üç sütun kalır.
--- Sonuç
SELECT 'g' || g.gonderi_id AS "_k", g.gonderi_id, s.ad, g.ucret FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE g.gonderi_id <= 1006 ORDER BY g.gonderi_id
```

`JOIN` ile `INNER JOIN` aynı şeydir. "Inner", yani iç: yalnızca **iki tarafta da** eşi olanlar kalır.

## Üç kural

1. **Eşi olmayan düşer.** Kuryesi atanmamış kargo, `calisan` ile birleşince sonuçta yoktur.
2. **Birden çok eşi olan çoğalır.** İki ödemesi olan kargo, `odeme` ile birleşince iki satır olur.
3. **Eşlik kuralı `ON`'da yazar.** Kaç sütun gerekiyorsa o kadar.

```sql ad="1. kural: 60 kargodan kaçı kaldı?"
SELECT COUNT(*) AS satir
FROM   gonderi g
JOIN   calisan c ON c.calisan_id = g.kurye_id;
```

```sql ad="2. kural: 1006 numaralı kargo iki kere"
SELECT g.gonderi_id, g.ucret, o.yontem, o.tutar
FROM   gonderi g
JOIN   odeme o ON o.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id IN (1005, 1006, 1007)
ORDER  BY g.gonderi_id;
```

> [!dikkat] Çoğalan satırları toplamak
> Yukarıdaki sonuçta `SUM(g.ucret)` alırsan 1006'nın ücreti iki kere toplanır. Rapordaki ciro kasadakinden fazlaysa ilk bakacağın yer burasıdır: `JOIN`'den **önce** ve **sonra** satır sayısına bak.

```tahmin
`musteri` tablosunda 18 müşteri var, 4'ü hiç kargo göndermemiş. Bu sorgu kaç satır verir? (`gonderi` 60 satır, her kargonun bir göndereni var.)
~~~
SELECT m.ad, g.gonderi_id
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
~~~
- 14
- 18
* 60
kanit: SELECT COUNT(*) FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id
> Her kargonun tam bir göndereni var, o yüzden kargo sayısı kadar satır çıkar. Kargosu olmayan 4 müşteri düştü, çok kargosu olanlar tekrar tekrar göründü.
```

## Aynı tabloyu iki kere kullanmak

Kargonun bir çıkış, bir de varış şubesi var. İkisi de `sube` tablosunda. Tabloyu iki kere yazıp **farklı kısa adlar** verirsin, Oracle onlara iki ayrı tablo gibi bakar.

```sql satir=5
SELECT g.gonderi_id,
       cikis.ad  AS nereden,
       varis.ad  AS nereye,
       c.ad      AS kurye
FROM   gonderi g
JOIN   sube cikis  ON cikis.sube_id = g.cikis_sube_id
JOIN   sube varis  ON varis.sube_id = g.varis_sube_id
JOIN   calisan c   ON c.calisan_id  = g.kurye_id
ORDER  BY g.gonderi_id;
```

Tablo kendisiyle de birleşir. Bir çalışanın yöneticisi yine bir çalışandır:

```sql satir=5
SELECT c.ad AS calisan, c.gorev, y.ad AS yonetici
FROM   calisan c
JOIN   calisan y ON y.calisan_id = c.yonetici_id
ORDER  BY c.calisan_id;
```

Genel müdürün yöneticisi olmadığı için bu listede yok. 1. kural.

## Eşitlikten başka eşlikler

`ON` her koşulu kabul eder. Tarifede fiyat, desi **aralığına** göre yazılı. Kargo, desisi aralığa düşen satırla eşleşir:

```sql satir=5
SELECT g.gonderi_id, g.hizmet, g.desi, t.desi_alt, t.desi_ust, t.fiyat, g.ucret
FROM   gonderi g
JOIN   tarife t ON  t.hizmet = g.hizmet
                AND g.desi BETWEEN t.desi_alt AND t.desi_ust
ORDER  BY g.gonderi_id;
```

`ucret` bazen `fiyat`'tan az: kurumsal müşterilere yüzde 10 indirim var.

## Eski yazım: virgülle

İş yerindeki eski sorgularda `JOIN` kelimesini görmeyebilirsin. Tablolar virgülle yan yana, eşlik `WHERE` içindedir:

```sql satir=3
SELECT g.gonderi_id, s.ad
FROM   gonderi g, sube s
WHERE  s.sube_id = g.cikis_sube_id
AND    g.desi > 30;
```

Sonuç aynıdır. Tehlikesi şu: eşlik koşulunu unutursan Oracle uyarmaz, her satırı her satırla eşler.

```sql ad="Eşlik unutulunca: 60 × 10"
SELECT COUNT(*) AS satir
FROM   gonderi g, sube s;
```

Buna **kartezyen çarpım** denir. Bilerek istediğinde `CROSS JOIN` yaz ki okuyan unuttuğunu sanmasın. `JOIN ... ON` yazımında ise `ON`'u unutamazsın, hata alırsın. Yeni yazdıklarında hep bunu kullan.

> [!is] USING ve NATURAL JOIN
> İki tabloda sütun adı aynıysa `JOIN odeme USING (gonderi_id)` kısa yazımdır. `NATURAL JOIN` ise adı aynı olan **bütün** sütunları kendiliğinden eşler. Bir gün iki tabloya da `aciklama` adında sütun eklenirse sorgun sessizce bozulur. Kullanma.

```alistirma 10.1 Kim, hangi şubede?
Kuryelerin `ad`, `soyad` değerlerini ve çalıştıkları şubenin adını `sube` adıyla getir.
ipucu: `calisan c JOIN sube s ON s.sube_id = c.sube_id`. İki tabloda da `ad` var, hangisini istediğini `c.ad` diye söyle.
cozum:
SELECT c.ad, c.soyad, s.ad AS sube
FROM   calisan c
JOIN   sube s ON s.sube_id = c.sube_id
WHERE  c.gorev = 'Kurye';
yanlis: Bütün çalışanlar gelmiş, sadece kuryeler isteniyordu.
SELECT c.ad, c.soyad, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id
```

```alistirma 10.2 Şikâyet eden müşteriler
Her şikâyet için şikâyetin konusunu ve kargoyu **gönderen** müşterinin adını getir: `konu`, `musteri`.
ipucu: Şikâyetten kargoya, kargodan müşteriye: iki `JOIN`.
cozum:
SELECT s.konu, m.ad AS musteri
FROM   sikayet s
JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id;
```

```alistirma 10.3 Bölge ciroları
Kargonun **çıktığı** şubenin bölgesine göre kargo sayısını (`kargo`) ve toplam ücreti (`ciro`) getir.
ipucu: Önce birleştir, sonra `GROUP BY s.bolge`.
cozum:
SELECT s.bolge, COUNT(*) AS kargo, SUM(g.ucret) AS ciro
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
GROUP  BY s.bolge;
yanlis: Varış şubesiyle birleştirmişsin, soru çıkış şubesini istiyor.
SELECT s.bolge, COUNT(*) AS kargo, SUM(g.ucret) AS ciro FROM gonderi g JOIN sube s ON s.sube_id = g.varis_sube_id GROUP BY s.bolge
```

```alistirma 10.4 Yanlış ücret var mı?
Tarifeyle karşılaştır: bireysel müşterilerin kargolarından, ücreti tarifedeki fiyattan farklı olan **kaç tane** var? Tek sütun: `farkli`.
ipucu: `gonderi`, `musteri` ve `tarife` tablolarını birleştir. Tarife için hem hizmet hem desi aralığı tutmalı.
cozum:
SELECT COUNT(*) AS farkli
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
JOIN   tarife t  ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust
WHERE  m.tip = 'BIREYSEL'
AND    g.ucret <> t.fiyat;
yanlis: Kurumsal müşterileri de saymışsın. Onlara indirim yapıldığı için ücretleri zaten farklı.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE g.ucret <> t.fiyat
yanlis: Hizmet eşliği eksik. Her kargo üç hizmetin de aynı aralığıyla eşleşip çoğalmış.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = 'BIREYSEL' AND g.ucret <> t.fiyat
```

```alistirma 10.5 Aynı şehre kargo
Çıkış ve varış şubesi **aynı şehirde** olan kargoların `gonderi_id`, iki şubenin adı (`nereden`, `nereye`) ve `sehir` değerlerini getir.
ipucu: `sube` tablosunu iki kere birleştir, sonra iki şehri karşılaştır.
cozum:
SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir
FROM   gonderi g
JOIN   sube c ON c.sube_id = g.cikis_sube_id
JOIN   sube v ON v.sube_id = g.varis_sube_id
WHERE  c.sehir = v.sehir;
```
