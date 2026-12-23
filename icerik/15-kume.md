---
no: 15
ad: UNION, INTERSECT, MINUS: sonuçları alt alta koymak
kisim: 2
ozet: JOIN tabloları yan yana getirir, küme işlemleri sonuçları alt alta. İki listenin farkını bulmanın en kısa yolu.
---
`JOIN` sütun ekler: iki tablo **yan yana** gelir. Buradaki dört komut ise iki sorgunun sonucunu **alt alta** koyup karşılaştırır.

| Komut | Ne verir |
|---|---|
| `UNION ALL` | Hepsi, tekrarlarıyla |
| `UNION` | Hepsi, tekrarlar atılmış |
| `INTERSECT` | İkisinde de olanlar |
| `MINUS` | Birincide olup ikincide olmayanlar |

```sahne Kargo yollayan ama şikâyet etmeyen müşteriler
SELECT gonderen_id
FROM   gonderi
WHERE  kabul_tarihi < DATE '2026-02-01'
MINUS
SELECT g.gonderen_id
FROM   sikayet s
JOIN   gonderi g ON g.gonderi_id = s.gonderi_id
=== Üstteki sorgu
isik: SELECT gonderen_id
Ocak ayında kargo veren müşteriler. Aynı müşteri birden çok kere geçiyor.
--- Üstteki sonuç
SELECT gonderi_id AS "_k", gonderen_id FROM gonderi WHERE kabul_tarihi < DATE '2026-02-01' ORDER BY gonderi_id
=== Alttaki sorgu
isik: SELECT g.gonderen_id
Şikâyeti olan kargoların gönderenleri.
--- Alttaki sonuç
SELECT s.sikayet_id AS "_k", g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id ORDER BY s.sikayet_id
=== MINUS önce tekrarları atar
isik: MINUS
İki liste de sadeleşir. Alttakinde de olanlar üstten silinecek.
--- Üstteki, tekrarsız
SELECT DISTINCT 'm' || gonderen_id AS "_k", CASE WHEN gonderen_id IN (SELECT g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id) THEN 'sil' ELSE 'tut' END AS "_t", gonderen_id FROM gonderi WHERE kabul_tarihi < DATE '2026-02-01' ORDER BY gonderen_id
--- Alttaki, tekrarsız
SELECT DISTINCT 'a' || g.gonderen_id AS "_k", g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id ORDER BY g.gonderen_id
=== Sonuç
Üstte olup altta olmayanlar.
--- Sonuç
SELECT 'm' || gonderen_id AS "_k", gonderen_id FROM (SELECT gonderen_id FROM gonderi WHERE kabul_tarihi < DATE '2026-02-01' MINUS SELECT g.gonderen_id FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id) ORDER BY gonderen_id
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
       SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'KART');
```

```sql ad="Ödemeler UNION ile: para kayboldu"
SELECT SUM(tutar) AS toplam
FROM  (SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'HAVALE'
       UNION
       SELECT gonderi_id, tutar FROM odeme WHERE yontem = 'KART');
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
kanit: SELECT COUNT(*) FROM (SELECT sehir FROM sube UNION SELECT sehir FROM sube)
> `UNION` yalnızca iki liste arasındaki tekrarı değil, bir listenin **kendi içindeki** tekrarı da atar. 10 şube 7 farklı şehirde.
```

## MINUS ile iki listeyi karşılaştırmak

"Bu iki tablo aynı mı?" sorusunun kısa cevabı: iki yönden `MINUS` al, ikisi de boşsa aynıdır. Tek yön yetmez.

```sql ad="Kargo verenlerin şehri olup şubemiz olmayan yer: yok"
SELECT m.sehir
FROM   musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id
MINUS
SELECT sehir FROM sube;
```

```sql ad="Ters yönü: şubemiz var ama oradan kargo veren yok"
SELECT sehir FROM sube
MINUS
SELECT m.sehir
FROM   musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id;
```

Yalnızca birincisini çalıştırsaydın "iki liste aynı" derdin.

> [!is] Küme işlemlerinde NULL eşittir
> `=` ile `NULL` hiçbir şeye eşit değildir, ama `UNION`, `MINUS` ve `INTERSECT` iki `NULL`'ı **aynı** sayar. Boş değer içerebilen sütunları karşılaştırırken `MINUS` bu yüzden `=`'den güvenlidir.

{21c+} `EXCEPT`, `MINUS`'un diğer veri tabanlarındaki adıdır, artık Oracle'da da çalışır. `INTERSECT ALL` ve `EXCEPT ALL` tekrarları sayarak karşılaştırır.

```sql
SELECT sehir FROM musteri
EXCEPT ALL
SELECT sehir FROM sube
ORDER  BY sehir;
```

İstanbul'da beş müşteri, üç şube var. Beşten üç çıkınca iki İstanbul kaldı.

```alistirma 15.1 Hiç kargo vermemiş müşteriler
`MINUS` ile hiç kargo göndermemiş müşterilerin `musteri_id` değerlerini bul.
sart: \sMINUS\s => Sonuç doğru ama bu soruda MINUS kullanman isteniyor.
ipucu: Bütün müşteriler eksi kargo gönderenler.
cozum:
SELECT musteri_id FROM musteri
MINUS
SELECT gonderen_id FROM gonderi;
yanlis: Hiç satır gelmez, çünkü yönü ters: her gönderen zaten müşteri.
SELECT gonderen_id AS musteri_id FROM gonderi MINUS SELECT musteri_id FROM musteri
```

```alistirma 15.2 Telefon rehberi
Çalışanlar ve müşterileri tek listede topla. Sütunlar: `ad`, `kim`. Çalışanların adı `ad soyad` biçiminde, `kim` sütunu `Çalışan` ya da `Müşteri` olsun.
ipucu: Karşılıklı sütunlar aynı sırada olmalı. `UNION ALL` yeter.
cozum:
SELECT ad || ' ' || soyad AS ad, 'Çalışan' AS kim
FROM   calisan
UNION ALL
SELECT ad, 'Müşteri'
FROM   musteri;
yanlis: Çalışanların soyadı eksik.
SELECT ad, 'Çalışan' AS kim FROM calisan UNION ALL SELECT ad, 'Müşteri' FROM musteri
```

```alistirma 15.3 Hem çıkış hem varış
Hem en az bir hızlı kargonun **çıktığı** hem de en az bir hızlı kargonun **vardığı** şubelerin numaralarını `sube_id` adıyla getir.
ipucu: İki liste kur, `INTERSECT` ile ortak olanları al. Sütun adı ilk sorgudan gelir.
cozum:
SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = 'HIZLI'
INTERSECT
SELECT varis_sube_id FROM gonderi WHERE hizmet = 'HIZLI';
yanlis: Bu, ikisinden **en az birinde** olanlar. Ortak olanlar için `INTERSECT` gerekir.
SELECT cikis_sube_id AS sube_id FROM gonderi WHERE hizmet = 'HIZLI' UNION SELECT varis_sube_id FROM gonderi WHERE hizmet = 'HIZLI'
```

```alistirma 15.4 Tabloya toplam satırı eklemek
Ödeme yöntemlerine göre toplam tutarı getir, en alta da `TOPLAM` satırı ekle. Sütunlar: `yontem`, `tutar`. Yöntemler ada göre sıralı, `TOPLAM` en sonda olsun.
sirali: evet
ipucu: Sıralama için sorguların içine gizli bir sıra sütunu koyup dışarıda sadece iki sütunu seçebilirsin.
cozum:
SELECT yontem, tutar
FROM  (SELECT 1 AS sira, yontem, SUM(tutar) AS tutar FROM odeme GROUP BY yontem
       UNION ALL
       SELECT 2, 'TOPLAM', SUM(tutar) FROM odeme)
ORDER  BY sira, yontem;
```
