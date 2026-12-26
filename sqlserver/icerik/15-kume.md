---
no: 15
ad: UNION, INTERSECT, EXCEPT: sonuçları alt alta koymak
kisim: 2
ozet: JOIN tabloları yan yana getirir, küme işlemleri sonuçları alt alta. İki listenin farkını bulmanın en kısa yolu.
---
`JOIN` sütun ekler: iki tablo **yan yana** gelir. Buradaki dört komut ise iki sorgunun sonucunu **alt alta** koyup karşılaştırır.

| Komut | Ne verir |
|---|---|
| `UNION ALL` | Hepsi, tekrarlarıyla |
| `UNION` | Hepsi, tekrarlar atılmış |
| `INTERSECT` | İkisinde de olanlar |
| `EXCEPT` | Birincide olup ikincide olmayanlar |

Oracle'daki `MINUS`, SQL Server'da `EXCEPT` adını taşır. İkisi aynı işi yapar.

```sahne Kargo yollayan ama şikâyet etmeyen müşteriler
SELECT gonderen_id
FROM   gonderi
WHERE  kabul_tarihi < '2026-02-01'
EXCEPT
SELECT g.gonderen_id
FROM   sikayet s
JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
=== Üstteki sorgu
isik: SELECT gonderen_id
Ocak ayında kargo veren müşteriler. Aynı müşteri birden çok kere geçiyor.
--- Üstteki sonuç
SELECT gonderi_id AS "_k", gonderen_id FROM gonderi WHERE kabul_tarihi < '2026-02-01' ORDER BY gonderi_id
=== Alttaki sorgu
isik: SELECT g.gonderen_id
Şikâyeti olan kargoların gönderenleri.
--- Alttaki sonuç
SELECT s.sikayet_id AS "_k", g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id ORDER BY s.sikayet_id
=== EXCEPT önce tekrarları atar
isik: EXCEPT
İki liste de sadeleşir. Alttakinde de olanlar üstten silinecek.
--- Üstteki, tekrarsız
SELECT DISTINCT CONCAT('m', gonderen_id) AS "_k", CASE WHEN gonderen_id IN (SELECT g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id) THEN 'sil' ELSE 'tut' END AS "_t", gonderen_id FROM gonderi WHERE kabul_tarihi < '2026-02-01' ORDER BY gonderen_id
--- Alttaki, tekrarsız
SELECT DISTINCT CONCAT('a', g.gonderen_id) AS "_k", g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id ORDER BY g.gonderen_id
=== Sonuç
Üstte olup altta olmayanlar.
--- Sonuç
SELECT CONCAT('m', gonderen_id) AS "_k", gonderen_id FROM (SELECT gonderen_id FROM gonderi WHERE kabul_tarihi < '2026-02-01' EXCEPT SELECT g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id) t ORDER BY gonderen_id
```

## Kurallar

1. İki tarafta **sütun sayısı** aynı olmalı.
2. Karşılıklı sütunların **tipi** uymalı: sayı sayıyla, tarih tarihle.
3. Sütun adları **ilk** sorgudan gelir.
4. `ORDER BY` bir kere, **en sona** yazılır ve bütün sonucu sıralar.

```sql hata
SELECT ad, sehir FROM sube
UNION ALL
SELECT ad FROM musteri;
```

Bir tarafta olmayan sütunun yerine `NULL` ya da sabit bir yazı koyarsın:

```sql satir=6 ad="Şikâyet ve ödemeler tek zaman çizgisinde"
SELECT 'Ödeme' AS olay, gonderi_id, odeme_tarihi AS tarih, tutar
FROM   odeme
WHERE  gonderi_id IN (1009, 1001, 1004)
UNION ALL
SELECT 'Şikâyet', gonderi_id, acilis, NULL
FROM   sikayet
WHERE  gonderi_id IN (1009, 1001, 1004)
ORDER  BY gonderi_id, tarih;
```

## UNION mı UNION ALL mı?

`UNION` tekrarları atmak için bütün sonucu karşılaştırır, bu yüzden daha yavaştır. Üstelik **gerçek** tekrarları da siler:

```sql ad="Ödemeler ALL ile"
SELECT SUM(tutar) AS toplam
FROM  (SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'HAVALE'
       UNION ALL
       SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'KART') t;
```

```sql ad="Ödemeler UNION ile: para kayboldu"
SELECT SUM(tutar) AS toplam
FROM  (SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'HAVALE'
       UNION
       SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'KART') t;
```

1006 ve 1034 numaralı kargolar iki eşit parçada ödenmişti. `UNION` eşit parçaları "aynı satır" sanıp birer tanesini attı. **Varsayılanın `UNION ALL` olsun**, tekrarları atmak istediğinde `UNION` yaz.

```tahmin
Bu sorgu kaç satır verir?
~~~
SELECT sehir FROM sube
UNION
SELECT sehir FROM sube
~~~
- 20
- 10
* 7
kanit: SELECT COUNT(*) FROM (SELECT sehir FROM sube UNION SELECT sehir FROM sube) t
> `UNION` yalnızca iki liste arasındaki tekrarı değil, bir listenin **kendi içindeki** tekrarı da atar. 10 şube 7 farklı şehirde.
```

## EXCEPT ile iki listeyi karşılaştırmak

"Bu iki tablo aynı mı?" sorusunun kısa cevabı: iki yönden `EXCEPT` al, ikisi de boşsa aynıdır. Tek yön yetmez.

```sql ad="Kargo verenlerin şehri olup şubemiz olmayan yer: yok"
SELECT m.sehir
FROM   musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id
EXCEPT
SELECT sehir FROM sube;
```

```sql ad="Ters yönü: şubemiz var ama oradan kargo veren yok"
SELECT sehir FROM sube
EXCEPT
SELECT m.sehir
FROM   musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id;
```

Yalnızca birincisini çalıştırsaydın "iki liste aynı" derdin.

> [!is] Küme işlemlerinde NULL eşittir
> `=` ile `NULL` hiçbir şeye eşit değildir, ama `UNION`, `EXCEPT` ve `INTERSECT` iki `NULL`'ı **aynı** sayar. Boş değer içerebilen sütunları karşılaştırırken `EXCEPT` bu yüzden `=`'den güvenlidir.

`EXCEPT` ve `INTERSECT` tekrarları atar. Tekrarları sayarak karşılaştıran `EXCEPT ALL` ve `INTERSECT ALL` SQL Server'da yoktur. Gerekirse her tekrara bir sıra numarası verip öyle karşılaştırırsın, o zaman "ikinci İstanbul" ile "birinci İstanbul" ayrı satırlar olur:

```sql
SELECT sehir, ROW_NUMBER() OVER (PARTITION BY sehir ORDER BY sehir) AS kacinci
FROM   musteri
EXCEPT
SELECT sehir, ROW_NUMBER() OVER (PARTITION BY sehir ORDER BY sehir)
FROM   sube
ORDER  BY sehir, kacinci;
```

İstanbul'da beş müşteri, üç şube var. Beşten üç çıkınca iki İstanbul kaldı. `ROW_NUMBER`'ı [[17]]. bölümde göreceksin.

> [!dikkat] Üç sorguyu alt alta koyarken
> SQL Server `INTERSECT`'i her zaman `UNION` ve `EXCEPT`'ten **önce** yapar, tıpkı çarpmanın toplamadan önce yapılması gibi. Aynı sorgu Oracle'da yukarıdan aşağı işlenir, yani iki veritabanı farklı sonuç verebilir. Karıştırıyorsan parantez yaz: `(A UNION B) INTERSECT C`.

```tahmin
Bu sorgu SQL Server'da kaç satır verir?
~~~
SELECT 1 UNION SELECT 2 INTERSECT SELECT 3
~~~
- 0
* 1
- 3
kanit: SELECT COUNT(*) FROM (SELECT 1 AS n UNION SELECT 2 INTERSECT SELECT 3) t
> Önce `2 INTERSECT 3` yapılır, ortak bir şey yok, boş. Sonra 1 ile boş birleşir: tek satır.
```

```alistirma 15.1 Hiç kargo vermemiş müşteriler
`EXCEPT` ile hiç kargo göndermemiş müşterilerin `musteri_id` değerlerini bul.
sart: \sEXCEPT\s => Sonuç doğru ama bu soruda EXCEPT kullanman isteniyor.
ipucu: İki liste kur: bütün müşteriler ve kargo gönderenler. Hangisinden hangisini çıkaracaksın?
ipucu: `SELECT musteri_id FROM musteri EXCEPT SELECT ... FROM gonderi`
cozum:
SELECT musteri_id FROM musteri
EXCEPT
SELECT gonderen_id FROM gonderi;
yanlis: Hiç satır gelmez, çünkü yönü ters: her gönderen zaten müşteri.
SELECT gonderen_id AS musteri_id FROM gonderi EXCEPT SELECT musteri_id FROM musteri
```

```alistirma 15.2 Telefon rehberi
Çalışanlar ve müşterileri tek listede topla. Sütunlar: `ad`, `kim`. Çalışanların adı `ad soyad` biçiminde, `kim` sütunu `Çalışan` ya da `Müşteri` olsun.
ipucu: Karşılıklı sütunlar aynı sırada olmalı. `kim` sütununu her listede sabit bir metin olarak yaz.
ipucu: `SELECT ad + ' ' + soyad AS ad, 'Çalışan' AS kim FROM calisan`, altına `UNION ALL` ve müşteriler.
cozum:
SELECT ad + ' ' + soyad AS ad, 'Çalışan' AS kim
FROM   calisan
UNION ALL
SELECT ad, 'Müşteri'
FROM   musteri;
yanlis: Çalışanların soyadı eksik.
SELECT ad, 'Çalışan' AS kim FROM calisan UNION ALL SELECT ad, 'Müşteri' FROM musteri
yanlis: `UNION` aynı satırları teke indirir. Aynı adda iki müşteri varsa rehberde yalnızca biri kalır. `UNION ALL` yaz.
SELECT ad + ' ' + soyad AS ad, 'Çalışan' AS kim FROM calisan UNION SELECT ad, 'Müşteri' FROM musteri
```

```alistirma 15.3 Hem çıkış hem varış
Hem en az bir hızlı kargonun **çıktığı** hem de en az bir hızlı kargonun **vardığı** şubelerin numaralarını `sube_id` adıyla getir.
ipucu: İki liste kur: hızlı kargoların çıkış şubeleri ve varış şubeleri. Sana ikisinde de olanlar lazım.
ipucu: Araya `INTERSECT` yaz. Sütun adı ilk sorgudan gelir: `cikis_sube_id AS sube_id`.
cozum:
SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = 'HIZLI'
INTERSECT
SELECT varis_sube_id FROM gonderi WHERE hizmet = 'HIZLI';
ek:
sube sube_id=951
sube sube_id=952
gonderi cikis_sube_id=951 varis_sube_id=4 hizmet='HIZLI'
gonderi cikis_sube_id=4 varis_sube_id=951 hizmet='STANDART'
gonderi cikis_sube_id=4 varis_sube_id=952 hizmet='HIZLI'
gonderi cikis_sube_id=952 varis_sube_id=4 hizmet='STANDART'
yanlis: Bu, ikisinden **en az birinde** olanlar. Ortak olanlar için `INTERSECT` gerekir.
SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = 'HIZLI' UNION SELECT varis_sube_id FROM gonderi WHERE hizmet = 'HIZLI'
yanlis: Hizmet koşulu yalnızca ilk listede var. İki `SELECT` birbirinden habersiz çalışır, koşulu ikincisine de yaz.
SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = 'HIZLI' INTERSECT SELECT varis_sube_id FROM gonderi
```

```alistirma 15.4 Tabloya toplam satırı eklemek
Ödeme yöntemlerine göre toplam tutarı getir, en alta da `TOPLAM` satırı ekle. Sütunlar: `yontem`, `tutar`. Yöntemler ada göre sıralı, `TOPLAM` en sonda olsun.
sirali: evet
ipucu: `TOPLAM` satırını `UNION ALL` ile ekle. Alta inmesi için harf sırasına güvenme, satırlara gizli bir sıra numarası ver.
ipucu: İçeride `SELECT 1 AS sira, yontem, ...` ve `SELECT 2, 'TOPLAM', ...`, dışarıda iki sütun ve `ORDER BY sira, yontem`.
cozum:
SELECT yontem, tutar
FROM  (SELECT 1 AS sira, yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem
       UNION ALL
       SELECT 2, 'TOPLAM', SUM(tutar) FROM odeme) t
ORDER  BY sira, yontem;
ek:
odeme yontem='VERESIYE' tutar=75
yanlis: `TOPLAM` şimdilik altta, çünkü alfabede H, K ve N'den sonra geliyor. Yarın `VERESIYE` diye bir yöntem eklenince araya girer. Sırayı kendin ver.
SELECT yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem UNION ALL SELECT 'TOPLAM', SUM(tutar) FROM odeme ORDER BY yontem
yanlis: `TOPLAM` satırı yok. Aynı tablodan gruplamadan bir toplam daha alıp `UNION ALL` ile ekle.
SELECT yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem ORDER BY yontem
dogru: ROLLUP ile de olur, onu [[19]]. bölümde göreceksin.
SELECT COALESCE(yontem, 'TOPLAM') AS yontem, SUM(tutar) AS tutar FROM odeme GROUP BY ROLLUP (yontem) ORDER BY GROUPING(odeme.yontem), 1
```
