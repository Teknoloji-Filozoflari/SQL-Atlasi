---
no: 3
ad: WHERE, AND, OR: hangi satırlar?
kisim: 1
ozet: WHERE her satıra tek tek sorar, tutanı bırakır. AND ile OR bir araya gelince parantez şart.
---
`WHERE` bir süzgeçtir. Tablodaki her satır için koşula bakar: doğruysa satır kalır, değilse elenir. Satırlar birbirinden habersizdir, karar tek satıra bakarak verilir.

```sahne Ağır ve henüz yolda olan kargolar
SELECT gonderi_id, desi, durum
FROM   gonderi
WHERE  desi > 10
AND    durum <> 'TESLIM'
=== FROM bütün satırları getirir
isik: FROM   gonderi
60 kargonun son on ikisi burada görünüyor.
--- gonderi (son 12)
SELECT gonderi_id AS "_k", gonderi_id, desi, durum FROM gonderi WHERE gonderi_id >= 1049 ORDER BY gonderi_id
=== Birinci koşul
isik: WHERE  desi > 10
Desisi 10'dan büyük olanlar geçer.
--- gonderi (son 12)
SELECT gonderi_id AS "_k", CASE WHEN desi > 10 THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, desi, durum FROM gonderi WHERE gonderi_id >= 1049 ORDER BY gonderi_id
=== AND ikisini birden ister
isik: AND    durum <> 'TESLIM'
Kalanlardan durumu `TESLIM` olmayanlar geçer. `<>` "eşit değil" demektir, `!=` de aynı işi görür.
--- gonderi (son 12)
SELECT gonderi_id AS "_k", CASE WHEN desi > 10 AND durum <> 'TESLIM' THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, desi, durum FROM gonderi WHERE gonderi_id >= 1049 ORDER BY gonderi_id
=== Sonuç
isik: SELECT gonderi_id, desi, durum
İki koşulu da geçen satırlar.
--- Sonuç (son 12 içinden)
SELECT gonderi_id AS "_k", gonderi_id, desi, durum FROM gonderi WHERE gonderi_id >= 1049 AND desi > 10 AND durum <> 'TESLIM' ORDER BY gonderi_id
```

## Karşılaştırmalar

| Yazım | Anlamı |
|---|---|
| `=` `<>` `<` `<=` `>` `>=` | Eşit, farklı, küçük, büyük |
| `BETWEEN 5 AND 10` | 5 ile 10 arası, **iki uç dahil** |
| `IN ('YOLDA', 'KABUL')` | Listedekilerden biri |
| `LIKE 'A%'` | A ile başlayan. `%` ne olursa olsun, `_` tek karakter |
| `IS NULL` | Boş olan ([[4]]. bölümün konusu) |

Metinler tek tırnak içine yazılır ve büyük küçük harf farkeder: `'Teslim'` ile `'TESLIM'` aynı değildir. Tarih için `DATE '2026-03-01'` yaz.

```sql satir=5
SELECT ad, sehir
FROM   musteri
WHERE  ad LIKE '%Zeytin%'
OR     sehir IN ('Bursa', 'Trabzon')
ORDER  BY ad;
```

## OR: birinin tutması yeter

`AND` listeyi daraltır, `OR` genişletir. `OR` ile bağlanan koşullardan **en az biri** tutarsa satır kalır.

## AND ile OR yan yana: asıl tuzak

Soru: "Ankara'daki ya da İzmir'deki müşterilerden **bireysel** olanlar." İlk akla gelen yazım yanlış sonuç verir:

```sahne Parantezsiz yazınca kim karışıyor?
SELECT ad, sehir, tip
FROM   musteri
WHERE  sehir = 'Ankara'
OR     sehir = 'İzmir'
AND    tip = 'BIREYSEL'
=== Oracle önce AND'e bakar
isik: sehir = 'İzmir' || AND    tip = 'BIREYSEL'
Matematikte çarpmanın toplamadan önce yapılması gibi, `AND` da `OR`'dan önce gelir. Yani bu iki koşul birbirine yapışır: "İzmir'de **ve** bireysel".
--- musteri (Ankara ve İzmir)
SELECT musteri_id AS "_k", CASE WHEN sehir = 'İzmir' AND tip = 'BIREYSEL' THEN 'g3' END AS "_t", ad, sehir, tip FROM musteri WHERE sehir IN ('Ankara', 'İzmir') ORDER BY sehir, ad
=== OR diğerini olduğu gibi ekler
isik: WHERE  sehir = 'Ankara' || OR
Ankara'dakilerin hepsi girer, tipine bakılmaz.
--- musteri (Ankara ve İzmir)
SELECT musteri_id AS "_k", CASE WHEN sehir = 'Ankara' THEN 'g1' WHEN tip = 'BIREYSEL' THEN 'g3' ELSE 'sil' END AS "_t", ad, sehir, tip FROM musteri WHERE sehir IN ('Ankara', 'İzmir') ORDER BY sehir, ad
=== Sonuçta bir kurum var
Anka Elektronik kurumsal bir müşteri ama listeye girdi. Sorgu hata vermedi, sadece başka bir soruyu cevapladı.
--- Sonuç
SELECT musteri_id AS "_k", CASE WHEN tip = 'KURUMSAL' THEN 'isik' END AS "_t", ad, sehir, tip FROM musteri WHERE sehir = 'Ankara' OR sehir = 'İzmir' AND tip = 'BIREYSEL' ORDER BY sehir, ad
```

Doğrusu, `OR`'ları paranteze almak:

```sql
SELECT ad, sehir, tip
FROM   musteri
WHERE  (sehir = 'Ankara' OR sehir = 'İzmir')
AND    tip = 'BIREYSEL'
ORDER  BY sehir, ad;
```

Kural: **aynı `WHERE` içinde hem `AND` hem `OR` varsa parantez koy.** Gerekmese bile koy, okuyan kişi rahat eder. Aynı sütuna bakan `OR`'lar için `IN` daha da temizdir: `sehir IN ('Ankara', 'İzmir') AND tip = 'BIREYSEL'`.

```tahmin
Hangisi "teslim edilmemiş hızlı ya da aynı gün kargolar" sorusunu doğru cevaplar?
- `hizmet = 'HIZLI' OR hizmet = 'AYNI_GUN' AND durum <> 'TESLIM'`
* `(hizmet = 'HIZLI' OR hizmet = 'AYNI_GUN') AND durum <> 'TESLIM'`
- `hizmet = 'HIZLI' AND hizmet = 'AYNI_GUN' AND durum <> 'TESLIM'`
> Birincide teslim edilmiş `HIZLI` kargolar da gelir. Üçüncüsü hiçbir satır vermez: bir kargonun hizmeti aynı anda iki değer olamaz.
```

## NOT ile tersine çevirmek

`NOT` bir koşulu tersine çevirir. Parantezin önüne gelince dikkat: `OR` ile `AND` da yer değiştirir.

| Bunu yazarsan | Şu demektir |
|---|---|
| `NOT (a OR b)` | `NOT a AND NOT b` (ikisi de değil) |
| `NOT (a AND b)` | `NOT a OR NOT b` (en az biri değil) |

```sql satir=5 ad="Ne teslim edilmiş ne iade olmuş"
SELECT gonderi_id, durum
FROM   gonderi
WHERE  NOT (durum = 'TESLIM' OR durum = 'IADE')
ORDER  BY gonderi_id;
```

`durum NOT IN ('TESLIM', 'IADE')` de aynı sonucu verir ve daha okunaklıdır.

> [!is] Uzun WHERE'leri okumak
> İş yerinde on satırlık bir `WHERE` görünce önce parantez gruplarını bul, her grubu bir cümle olarak söyle: "(şehir şunlardan biri) **ve** (ya tarihi geçmiş ya da işaretlenmiş) **ve** ...". Sonra koşulları tek tek kapatıp (`--` ile yorum yapıp) satır sayısının nasıl değiştiğine bak.

```sql ad="Bir koşulu kapatıp denemek"
SELECT COUNT(*) AS adet
FROM   gonderi
WHERE  (hizmet = 'HIZLI' OR hizmet = 'AYNI_GUN')
--AND    durum <> 'TESLIM'
AND    ucret > 200;
```

```alistirma 3.1 Hafif ve pahalı
Desisi en çok 5 olduğu halde ücreti 200'den fazla olan kargoların `takip_no`, `hizmet`, `desi`, `ucret` değerlerini getir.
ipucu: "En çok 5" demek `<= 5` demek. İki koşul `AND` ile bağlanır.
cozum:
SELECT takip_no, hizmet, desi, ucret
FROM   gonderi
WHERE  desi <= 5
AND    ucret > 200;
yanlis: OR kullanmışsın: hafif olanların hepsi ile pahalı olanların hepsi gelmiş. İkisi birden isteniyor, AND yaz.
SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi <= 5 OR ucret > 200
```

```alistirma 3.2 Ocak ayının kargoları
Kabul tarihi 2026 Ocak ayında olan kargoların `gonderi_id` ve `kabul_tarihi` değerlerini getir. `kabul_tarihi` içinde saat de var.
ipucu: Ayın sonunu `BETWEEN` ile yakalamaya çalışma. `>= DATE '2026-01-01' AND < DATE '2026-02-01'` hiçbir saati kaçırmaz.
cozum:
SELECT gonderi_id, kabul_tarihi
FROM   gonderi
WHERE  kabul_tarihi >= DATE '2026-01-01'
AND    kabul_tarihi <  DATE '2026-02-01';
```

```alistirma 3.3 Parantez şart
Çıkış ya da varış şubesi 9 olan ve **teslim edilmemiş** kargoların `gonderi_id`, `cikis_sube_id`, `varis_sube_id`, `durum` değerlerini getir. İade de "teslim edilmemiş" sayılır.
ipucu: `(cikis_sube_id = 9 OR varis_sube_id = 9) AND durum <> 'TESLIM'`
cozum:
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum
FROM   gonderi
WHERE  (cikis_sube_id = 9 OR varis_sube_id = 9)
AND    durum <> 'TESLIM';
yanlis: Teslim edilmiş kargolar da gelmiş. AND, OR'dan önce çalışır; OR'lu kısmı paranteze al.
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 OR varis_sube_id = 9 AND durum <> 'TESLIM'
yanlis: Sadece çıkışı 9 olanlara bakmışsın, varışı 9 olanlar eksik.
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 AND durum <> 'TESLIM'
```

```alistirma 3.4 İki ayrı grup
Şu iki gruptan birine giren kargoların `gonderi_id`, `hizmet`, `desi`, `durum` değerlerini getir: hizmeti `AYNI_GUN` olup ücreti 300'ün üstünde olanlar **ya da** hizmeti `STANDART` olup desisi 30'un üstünde olanlar.
ipucu: Her grubu ayrı paranteze al, ortalarına `OR` koy.
cozum:
SELECT gonderi_id, hizmet, desi, durum
FROM   gonderi
WHERE  (hizmet = 'AYNI_GUN' AND ucret > 300)
OR     (hizmet = 'STANDART' AND desi > 30);
yanlis: Hiç satır gelmez, çünkü bir kargo aynı anda iki hizmette olamaz. Grupların arasında OR olmalı.
SELECT gonderi_id, hizmet, desi, durum FROM gonderi WHERE (hizmet = 'AYNI_GUN' AND ucret > 300) AND (hizmet = 'STANDART' AND desi > 30)
```

```alistirma 3.5 Adında ara
Adının içinde `an` geçen **bireysel** müşterilerin `ad` ve `sehir` değerlerini getir (büyük küçük harfe bakmadan, yani `An` da olur).
ipucu: `LOWER(ad) LIKE '%an%'` adı küçük harfe çevirip arar.
cozum:
SELECT ad, sehir
FROM   musteri
WHERE  tip = 'BIREYSEL'
AND    LOWER(ad) LIKE '%an%';
yanlis: Kurumsal müşteriler de gelmiş.
SELECT ad, sehir FROM musteri WHERE LOWER(ad) LIKE '%an%'
```
