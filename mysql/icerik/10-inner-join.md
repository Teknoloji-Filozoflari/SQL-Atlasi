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
SELECT CONCAT('g', gonderi_id) AS "_k", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE gonderi_id <= 1006 ORDER BY gonderi_id
--- sube s
SELECT CONCAT('s', sube_id) AS "_k", sube_id, ad FROM sube ORDER BY sube_id
=== ON: kim kimin eşi?
isik: ON s.sube_id = g.cikis_sube_id
Her kargo için `sube` tablosunda numarası tutan satır aranır. Aynı renktekiler eştir.
--- gonderi g
SELECT CONCAT('g', gonderi_id) AS "_k", CONCAT('g', (DENSE_RANK() OVER (ORDER BY cikis_sube_id))) AS "_t", CONCAT('s', cikis_sube_id) AS "_b", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE gonderi_id <= 1006 ORDER BY gonderi_id
--- sube s
SELECT CONCAT('s', s.sube_id) AS "_k", CASE WHEN x.sira IS NOT NULL THEN CONCAT('g', x.sira) ELSE 'soluk' END AS "_t", s.sube_id, s.ad FROM sube s LEFT JOIN (SELECT cikis_sube_id, DENSE_RANK() OVER (ORDER BY cikis_sube_id) sira FROM (SELECT DISTINCT cikis_sube_id FROM gonderi WHERE gonderi_id <= 1006) t) x ON x.cikis_sube_id = s.sube_id ORDER BY s.sube_id
=== Eşler yan yana gelir
isik: JOIN   sube s ON s.sube_id = g.cikis_sube_id
Artık tek bir geniş tablo var. Aynı şubeden çıkan kargolar şubenin bilgisini tekrar tekrar taşır, bu normal.
--- gonderi ile sube yan yana
SELECT CONCAT('g', g.gonderi_id) AS "_k", CONCAT('g', (DENSE_RANK() OVER (ORDER BY g.cikis_sube_id))) AS "_t", g.gonderi_id, g.cikis_sube_id, s.sube_id, s.ad FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE g.gonderi_id <= 1006 ORDER BY g.gonderi_id
=== SELECT istediğini alır
isik: SELECT g.gonderi_id, s.ad, g.ucret
Geniş tablodan yalnızca üç sütun kalır.
--- Sonuç
SELECT CONCAT('g', g.gonderi_id) AS "_k", g.gonderi_id, s.ad, g.ucret FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE g.gonderi_id <= 1006 ORDER BY g.gonderi_id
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

Kargonun bir çıkış, bir de varış şubesi var. İkisi de `sube` tablosunda. Tabloyu iki kere yazıp **farklı kısa adlar** verirsin, MySQL onlara iki ayrı tablo gibi bakar.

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

Sonuç aynıdır. Tehlikesi şu: eşlik koşulunu unutursan MySQL uyarmaz, her satırı her satırla eşler.

```sql ad="Eşlik unutulunca: 60 × 10"
SELECT COUNT(*) AS satir
FROM   gonderi g, sube s;
```

Buna **kartezyen çarpım** denir. Bilerek istediğinde `CROSS JOIN` yaz ki okuyan unuttuğunu sanmasın. Dikkat: çoğu veritabanında `JOIN` yazıp `ON`'u unutursan hata alırsın, MySQL ise bunu da `CROSS JOIN` sayar ve çalıştırır:

```sql ad="JOIN var, ON yok: MySQL uyarmıyor"
SELECT COUNT(*) AS satir
FROM   gonderi g
JOIN   sube s;
```

Yine de yeni yazdıklarında hep `JOIN ... ON` kullan: eşlik tablonun hemen yanında durduğu için eksikliği göze çarpar. Beklediğinden çok satır geldiyse ilk bakacağın yer yine `ON`'dur.

> [!is] USING ve NATURAL JOIN
> İki tabloda sütun adı aynıysa `JOIN odeme USING (gonderi_id)` kısa yazımdır. `NATURAL JOIN` ise adı aynı olan **bütün** sütunları kendiliğinden eşler. Bir gün iki tabloya da `aciklama` adında sütun eklenirse sorgun sessizce bozulur. Kullanma.

```alistirma 10.1 Kim, hangi şubede?
Kuryelerin `ad`, `soyad` değerlerini ve çalıştıkları şubenin adını `sube` adıyla getir.
ipucu: Kuryenin satırında şubenin numarası var, adı `sube` tablosunda. İki tabloda da `ad` sütunu olduğu için hangisini istediğini söylemen gerekecek.
ipucu: `calisan c JOIN sube s ON s.sube_id = c.sube_id`, sütunları `c.ad`, `c.soyad`, `s.ad AS sube` diye yaz.
cozum:
SELECT c.ad, c.soyad, s.ad AS sube
FROM   calisan c
JOIN   sube s ON s.sube_id = c.sube_id
WHERE  c.gorev = 'Kurye';
ek:
calisan ad='Aynı' soyad='Kişi'
calisan ad='Aynı' soyad='Kişi'
yanlis: Bütün çalışanlar gelmiş, sadece kuryeler isteniyordu.
SELECT c.ad, c.soyad, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.sube_id
yanlis: Yanlış sütunları eşlemişsin: kuryenin yöneticisi bir şube değildir. Ortak sütun `sube_id`.
SELECT c.ad, c.soyad, s.ad AS sube FROM calisan c JOIN sube s ON s.sube_id = c.yonetici_id - 101 WHERE c.gorev = 'Kurye'
```

```alistirma 10.2 Şikâyet eden müşteriler
Her şikâyet için şikâyetin konusunu ve kargoyu **gönderen** müşterinin adını getir: `konu`, `musteri`.
ipucu: Şikâyette müşterinin adı yok, kargonun numarası var. Kargoda da gönderenin numarası var. İki adım gerekiyor.
ipucu: `sikayet s JOIN gonderi g ON ... JOIN musteri m ON m.musteri_id = g.gonderen_id`
cozum:
SELECT s.konu, m.ad AS musteri
FROM   sikayet s
JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id;
ek:
sikayet gonderi_id=1001 konu='Gecikme'
sikayet gonderi_id=1001 konu='Gecikme'
yanlis: Şikâyet numarasını müşteri numarası sanmışsın, ikisi de sayı olduğu için hata çıkmadı. Araya `gonderi` tablosunu koy.
SELECT s.konu, m.ad AS musteri FROM sikayet s JOIN musteri m ON m.musteri_id = s.sikayet_id
yanlis: Aynı müşterinin aynı konudaki iki şikâyeti tek satıra inmiş. "Her şikâyet için" dediği için `DISTINCT` olmamalı.
SELECT DISTINCT s.konu, m.ad AS musteri FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id JOIN musteri m ON m.musteri_id = g.gonderen_id
```

```alistirma 10.3 Bölge ciroları
Kargonun **çıktığı** şubenin bölgesine göre kargo sayısını (`kargo`) ve toplam ücreti (`ciro`) getir.
ipucu: Bölge `sube` tablosunda, ücret `gonderi` tablosunda. Önce birleştir, sonra bölge başına topla.
ipucu: `ON s.sube_id = g.cikis_sube_id`, sonda `GROUP BY s.bolge`.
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
ipucu: Üç tablo gerekiyor. Tarifede doğru satırı bulmak için iki şey tutmalı: hizmet ve desi aralığı.
ipucu: `JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust`, sonra `WHERE m.tip = ... AND g.ucret <> ...`
cozum:
SELECT COUNT(*) AS farkli
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
JOIN   tarife t  ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust
WHERE  m.tip = 'BIREYSEL'
AND    g.ucret <> t.fiyat;
ek:
gonderi gonderen_id=8 desi=0 ucret=1
gonderi gonderen_id=8 desi=5 ucret=1
gonderi gonderen_id=8 desi=6 ucret=1
gonderi gonderen_id=8 desi=6 ucret=9999
gonderi gonderen_id=8 desi=6 ucret=9998
gonderi gonderen_id=8 hizmet='AYNI_GUN' desi=15 ucret=9999
yanlis: Kurumsal müşterileri de saymışsın. Onlara indirim yapıldığı için ücretleri zaten farklı.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE g.ucret <> t.fiyat
yanlis: Hizmet eşliği eksik. Her kargo üç hizmetin de aynı aralığıyla eşleşip çoğalmış.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = 'BIREYSEL' AND g.ucret <> t.fiyat
yanlis: Yalnızca tarifeden **yüksek** ücretleri saymışsın. "Farklı" dediği için `<>` gerekiyor.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi BETWEEN t.desi_alt AND t.desi_ust WHERE m.tip = 'BIREYSEL' AND g.ucret > t.fiyat
yanlis: Aralığın alt ucundaki kargolar tarifede karşılık bulamıyor. İki uç da dahil: `BETWEEN` ya da `>=` ve `<=`.
SELECT COUNT(*) AS farkli FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id JOIN tarife t ON t.hizmet = g.hizmet AND g.desi > t.desi_alt AND g.desi <= t.desi_ust WHERE m.tip = 'BIREYSEL' AND g.ucret <> t.fiyat
```

```alistirma 10.5 Aynı şehre kargo
Çıkış ve varış şubesi **aynı şehirde** olan kargoların `gonderi_id`, iki şubenin adı (`nereden`, `nereye`) ve `sehir` değerlerini getir.
ipucu: Her kargonun iki şubesi var. `sube` tablosunu iki ayrı takma adla iki kere birleştir.
ipucu: `JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON ...`, sonra `WHERE c.sehir = v.sehir`.
cozum:
SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir
FROM   gonderi g
JOIN   sube c ON c.sube_id = g.cikis_sube_id
JOIN   sube v ON v.sube_id = g.varis_sube_id
WHERE  c.sehir = v.sehir;
ek:
gonderi cikis_sube_id=4 varis_sube_id=2
gonderi cikis_sube_id=2 varis_sube_id=4
gonderi cikis_sube_id=4 varis_sube_id=5
yanlis: Şubeleri karşılaştırmışsın. Aynı şehirde iki ayrı şube de olabilir: şehirlere bak.
SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE g.cikis_sube_id = g.varis_sube_id
yanlis: Çıkış ve varış yer değiştirmiş.
SELECT g.gonderi_id, v.ad AS nereden, c.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE c.sehir = v.sehir
yanlis: Bölge şehirden büyüktür: İstanbul ile Bursa aynı bölgede ama aynı şehir değil.
SELECT g.gonderi_id, c.ad AS nereden, v.ad AS nereye, c.sehir FROM gonderi g JOIN sube c ON c.sube_id = g.cikis_sube_id JOIN sube v ON v.sube_id = g.varis_sube_id WHERE c.bolge = v.bolge
```
