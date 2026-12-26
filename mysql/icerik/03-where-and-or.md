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

Metinler tek tırnak içine yazılır. Tarih için `DATE '2026-03-01'` yaz.

```sql satir=5
SELECT ad, sehir
FROM   musteri
WHERE  ad LIKE '%Zeytin%'
OR     sehir IN ('Bursa', 'Trabzon')
ORDER  BY ad;
```

### Büyük küçük harf fark etmez

MySQL'de `'Kurye'` ile `'KURYE'` aynı sayılır. Buna sütunun **harf kuralı** (collation) karar verir, `atlas` büyük küçük harfe bakmayan Türkçe kuralla kuruldu. `LIKE` da aynı kurala uyar:

```sql
SELECT ad, sehir
FROM   musteri
WHERE  sehir = 'İZMİR'
OR     ad LIKE '%zeytin%'
ORDER  BY ad;
```

Harfin tam aynı olması önemliyse, örneğin bir ürün kodunda, `BINARY` yazarsın: `WHERE takip_no = BINARY 'LK2600418'`. Kural Türkçe olduğu için `i` ile `İ` aynı harftir, `i` ile `I` ise farklıdır. Ayrıntısı [[6]]. bölümde.

> [!is] Oracle'dan ve PostgreSQL'den gelenlere
> Orada `'Kurye'` ile `'KURYE'` farklıdır, aramadan önce `LOWER` yazman gerekir. MySQL'de gerekmez.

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
=== Önce AND'e bakılır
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
-- AND    durum <> 'TESLIM'
AND    ucret > 200;
```

`--`'den sonra bir **boşluk** gerekir. Boşluksuz yazınca MySQL onu yorum saymaz, sorgu hata verir.

```alistirma 3.1 Hafif ve pahalı
Desisi en çok 5 olduğu halde ücreti 200'den fazla olan kargoların `takip_no`, `hizmet`, `desi`, `ucret` değerlerini getir.
ipucu: "En çok 5" 5'i de içerir. "200'den fazla" ise 200'ü içermez. İkisi birden isteniyor.
ipucu: `desi <= 5`, ardından `AND`
cozum:
SELECT takip_no, hizmet, desi, ucret
FROM   gonderi
WHERE  desi <= 5
AND    ucret > 200;
ek:
gonderi desi=5 ucret=250
gonderi desi=4 ucret=200.5
yanlis: OR kullanmışsın: hafif olanların hepsi ile pahalı olanların hepsi gelmiş. İkisi birden isteniyor, AND yaz.
SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi <= 5 OR ucret > 200
yanlis: Desisi tam 5 olanlar eksik. "En çok 5" 5'i de içerir, `<=` yaz.
SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi < 5 AND ucret > 200
yanlis: Ücreti tam 200 olanlar da gelmiş. "200'den fazla" 200'ü içermez, `>` yaz.
SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE desi <= 5 AND ucret >= 200
dogru: Koşulların sırası fark etmez.
SELECT takip_no, hizmet, desi, ucret FROM gonderi WHERE ucret > 200 AND NOT desi > 5
```

```alistirma 3.2 Ocak ayının kargoları
Kabul tarihi 2026 Ocak ayında olan kargoların `gonderi_id` ve `kabul_tarihi` değerlerini getir. `kabul_tarihi` içinde saat de var.
ipucu: Ayın sonunu `BETWEEN` ile yakalamaya çalışma. Ayın ilk günü dahil, sonraki ayın ilk günü hariç diye düşün.
ipucu: `kabul_tarihi >= DATE '2026-01-01'` ve `kabul_tarihi <  DATE '2026-02-01'`
cozum:
SELECT gonderi_id, kabul_tarihi
FROM   gonderi
WHERE  kabul_tarihi >= DATE '2026-01-01'
AND    kabul_tarihi <  DATE '2026-02-01';
ek:
gonderi kabul_tarihi=DATE '2026-01-01' soz_tarihi=DATE '2026-01-04'
gonderi kabul_tarihi=TIMESTAMP '2025-01-15 10:00:00' soz_tarihi=DATE '2025-01-18'
yanlis: 31 Ocak gününün kargoları eksik. `DATE '2026-01-31'` o günün gece yarısıdır, gündüz kabul edilenler ondan sonradır.
SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE kabul_tarihi BETWEEN DATE '2026-01-01' AND DATE '2026-01-31'
yanlis: 1 Şubat'ın gece yarısında kabul edilen kargo da gelmiş. Üst sınır dışarıda kalmalı, `<` yaz.
SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE kabul_tarihi BETWEEN DATE '2026-01-01' AND DATE '2026-02-01'
yanlis: 2026 dışındaki Ocak ayları da gelir. Yılı da süzmelisin.
SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE EXTRACT(MONTH FROM kabul_tarihi) = 1
dogru: Yıl ile ayı metne çevirip karşılaştırmak.
SELECT gonderi_id, kabul_tarihi FROM gonderi WHERE DATE_FORMAT(kabul_tarihi, '%Y-%m') = '2026-01'
```

```alistirma 3.3 Parantez şart
Çıkış ya da varış şubesi 9 olan ve **teslim edilmemiş** kargoların `gonderi_id`, `cikis_sube_id`, `varis_sube_id`, `durum` değerlerini getir. İade de "teslim edilmemiş" sayılır.
ipucu: `AND`, `OR`'dan önce çalışır. Şubeyle ilgili iki koşulu paranteze al.
ipucu: `(cikis_sube_id = 9 OR varis_sube_id = 9)`
cozum:
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum
FROM   gonderi
WHERE  (cikis_sube_id = 9 OR varis_sube_id = 9)
AND    durum <> 'TESLIM';
yanlis: Teslim edilmiş kargolar da gelmiş. AND, OR'dan önce çalışır; OR'lu kısmı paranteze al.
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 OR varis_sube_id = 9 AND durum <> 'TESLIM'
yanlis: Sadece çıkışı 9 olanlara bakmışsın, varışı 9 olanlar eksik.
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE cikis_sube_id = 9 AND durum <> 'TESLIM'
dogru: `IN` tersten de yazılır.
SELECT gonderi_id, cikis_sube_id, varis_sube_id, durum FROM gonderi WHERE 9 IN (cikis_sube_id, varis_sube_id) AND durum NOT IN ('TESLIM')
```

```alistirma 3.4 İki ayrı grup
Şu iki gruptan birine giren kargoların `gonderi_id`, `hizmet`, `desi`, `durum` değerlerini getir: hizmeti `AYNI_GUN` olup ücreti 300'den fazla olanlar **ya da** hizmeti `STANDART` olup desisi 30'dan büyük olanlar.
ipucu: Her grubu ayrı paranteze al, ortalarına `OR` koy.
cozum:
SELECT gonderi_id, hizmet, desi, durum
FROM   gonderi
WHERE  (hizmet = 'AYNI_GUN' AND ucret > 300)
OR     (hizmet = 'STANDART' AND desi > 30);
ek:
gonderi hizmet='AYNI_GUN' ucret=300
gonderi hizmet='AYNI_GUN' ucret=301
gonderi hizmet='STANDART' desi=31
yanlis: Hiç satır gelmez, çünkü bir kargo aynı anda iki hizmette olamaz. Grupların arasında OR olmalı.
SELECT gonderi_id, hizmet, desi, durum FROM gonderi WHERE (hizmet = 'AYNI_GUN' AND ucret > 300) AND (hizmet = 'STANDART' AND desi > 30)
yanlis: Ücreti tam 300 ya da desisi tam 30 olanlar da gelmiş. İkisi de sınırı içermiyor, `>` yaz.
SELECT gonderi_id, hizmet, desi, durum FROM gonderi WHERE (hizmet = 'AYNI_GUN' AND ucret >= 300) OR (hizmet = 'STANDART' AND desi >= 30)
```

```alistirma 3.5 Adında ara
Adının içinde `an` geçen **bireysel** müşterilerin `ad` ve `sehir` değerlerini getir (büyük küçük harfe bakmadan, yani `An` da olur).
ipucu: `%` her şeyin yerine geçer. MySQL büyük küçük harfe zaten bakmaz.
ipucu: `ad LIKE '%an%'`
cozum:
SELECT ad, sehir
FROM   musteri
WHERE  tip = 'BIREYSEL'
AND    ad LIKE '%an%';
ek:
musteri ad='Anıl Tezcan' sehir='Van'
musteri ad='Anıl Kurt' sehir='Van'
yanlis: Kurumsal müşteriler de gelmiş.
SELECT ad, sehir FROM musteri WHERE ad LIKE '%an%'
yanlis: `an` ile başlayanlar gelmiş, içinde geçenler eksik. Başına da `%` koy.
SELECT ad, sehir FROM musteri WHERE tip = 'BIREYSEL' AND ad LIKE 'an%'
yanlis: `BINARY` büyük küçük harfi ayırır, büyük harfle `An` diye başlayanlar eksik kalmış.
SELECT ad, sehir FROM musteri WHERE tip = 'BIREYSEL' AND ad LIKE BINARY '%an%'
dogru: `LOWER` gerekmez ama zararı da yok, başka veritabanında da aynı sonucu verir.
SELECT ad, sehir FROM musteri WHERE tip = 'BIREYSEL' AND LOWER(ad) LIKE '%an%'
```
