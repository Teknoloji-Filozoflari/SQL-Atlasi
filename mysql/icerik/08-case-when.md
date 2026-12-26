---
no: 8
ad: CASE WHEN: satıra göre karar vermek
kisim: 1
ozet: Koşulları yukarıdan aşağı dener, ilk tutanın değerini verir. Etiketleme, koşullu toplama ve özel sıralama hep bununla yapılır.
---
Tablodaki bir değeri olduğu gibi göstermek her zaman yetmez. Desisi 4 olan kargoya "Küçük", 27 olana "Büyük" demek istersin. `CASE` tam bunu yapar: **her satır için** koşulları yukarıdan aşağı dener ve **ilk tutan** koşulun değerini verir.

## Nasıl okunur

`WHEN` "eğer", `THEN` "o zaman", `ELSE` "hiçbiri tutmazsa" demektir. `END` ile biter. Aşağıda Nilüfer şubesinin kargoları var; İleri'ye basarak koşulların satırları sırayla nasıl yakaladığını izle.

```sahne Kargoyu boyuna göre etiketlemek
SELECT gonderi_id, desi,
       CASE
         WHEN desi <= 5  THEN 'Küçük'
         WHEN desi <= 15 THEN 'Orta'
         ELSE 'Büyük'
       END AS boy
FROM   gonderi
WHERE  cikis_sube_id = 5
=== Önce satırlar gelir
isik: FROM   gonderi || WHERE  cikis_sube_id = 5
`FROM` ve `WHERE` çalışır, Nilüfer'den çıkan 8 kargo kalır. `CASE` henüz hiçbir şey yapmadı.
--- gonderi
SELECT gonderi_id AS "_k", gonderi_id, desi FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== İlk WHEN bütün satırlara sorulur
isik: WHEN desi <= 5  THEN 'Küçük'
Desisi 5 ya da altında olan satırlar `'Küçük'` değerini alır. Bu satırlar için `CASE` **bitti**, aşağıdaki koşullara bakılmaz.
--- gonderi
SELECT gonderi_id AS "_k", CASE WHEN desi <= 5 THEN 'g1' END AS "_t", gonderi_id, desi, CASE WHEN desi <= 5 THEN 'Küçük' ELSE '?' END AS boy FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== İkinci WHEN sadece kalanlara sorulur
isik: WHEN desi <= 15 THEN 'Orta'
Koşul `desi <= 15` diyor. Desisi 4 olan satır da buna uyar ama o zaten yakalandı. Bu yüzden "5'ten büyük ve" diye ayrıca yazmana gerek yok.
--- gonderi
SELECT gonderi_id AS "_k", CASE WHEN desi <= 5 THEN 'soluk' WHEN desi <= 15 THEN 'g2' END AS "_t", gonderi_id, desi, CASE WHEN desi <= 5 THEN 'Küçük' WHEN desi <= 15 THEN 'Orta' ELSE '?' END AS boy FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== ELSE artakalanı alır
isik: ELSE 'Büyük'
Hiçbir `WHEN` tutmadıysa `ELSE` değeri yazılır.
--- gonderi
SELECT gonderi_id AS "_k", CASE WHEN desi <= 15 THEN 'soluk' ELSE 'g5' END AS "_t", gonderi_id, desi, CASE WHEN desi <= 5 THEN 'Küçük' WHEN desi <= 15 THEN 'Orta' ELSE 'Büyük' END AS boy FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== Sonuç
isik: END AS boy
`CASE ... END` baştan sona tek bir değerdir. Sütun yazabildiğin her yere yazabilirsin. `AS boy` ona sütun adı verir.
--- Sonuç
SELECT gonderi_id AS "_k", CASE WHEN desi <= 5 THEN 'g1' WHEN desi <= 15 THEN 'g2' ELSE 'g5' END AS "_t", gonderi_id, desi, CASE WHEN desi <= 5 THEN 'Küçük' WHEN desi <= 15 THEN 'Orta' ELSE 'Büyük' END AS boy FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
```

Kural kısa: **ilk tutan kazanır**. Koşulların sırası bu yüzden önemlidir.

```tahmin
Aynı koşulları ters sırada yazarsak desisi 4 olan kargo ne olur?
~~~
CASE
  WHEN desi <= 15 THEN 'Orta'
  WHEN desi <= 5  THEN 'Küçük'
  ELSE 'Büyük'
END
~~~
- Küçük
* Orta
- NULL
kanit: SELECT CASE WHEN desi <= 15 THEN 'Orta' WHEN desi <= 5 THEN 'Küçük' ELSE 'Büyük' END FROM gonderi WHERE gonderi_id = 1023
> 4, 15'ten küçük olduğu için ilk satırda yakalanır. `'Küçük'` satırına hiç sıra gelmez. Aralık yazarken **dar koşulu üste** koy.
```

## İki yazılışı var

Yukarıdaki yazılışta her `WHEN` tam bir koşuldur; içine `AND`, `OR`, `IN`, `LIKE`, `IS NULL` yazabilirsin. Tek bir sütunu sabit değerlerle karşılaştırıyorsan kısa yazılış da var:

```sql satir=5
SELECT takip_no,
       CASE durum
         WHEN 'TESLIM'    THEN 'Teslim edildi'
         WHEN 'IADE'      THEN 'Geri döndü'
         ELSE 'Yolda sayılır'
       END AS aciklama
FROM   gonderi
ORDER  BY gonderi_id DESC;
```

Kısa yazılış sadece **eşittir** ile karşılaştırır. Büyüktür, küçüktür ya da `IS NULL` gerekiyorsa uzun yazılışı kullan.

> [!dikkat] Kısa yazılışta NULL yakalanmaz
> `CASE prim WHEN NULL THEN ...` hiçbir zaman tutmaz, çünkü `prim = NULL` karşılaştırması doğru sonucunu vermez. Boş değeri yakalamak için `CASE WHEN prim IS NULL THEN ...` yaz. Nedeni [[4|NULL bölümünde]].

## ELSE yazmazsan

Hiçbir koşul tutmazsa ve `ELSE` yoksa sonuç `NULL` olur. MySQL uyarmaz.

```sql satir=4 ad="Sadece iadelere etiket yazdık, geri kalan boş geldi"
SELECT takip_no, durum,
       CASE WHEN durum = 'IADE' THEN 'Müşteriyi ara' END AS yapilacak
FROM   gonderi
WHERE  gonderi_id BETWEEN 1008 AND 1011;
```

Bu bazen hatadır, bazen de tam istediğin şeydir. Birazdan sayma işinde bilerek kullanacağız.

`THEN`, `ELSE` ve `WHEN` içine bir `SELECT` de yazılabilir. Onu [[70|çok katlı sorgular bölümünde]] göreceksin.

## Birden çok koşul: AND ve OR

İş kuralları çoğu zaman tek koşula sığmaz. Bir kargoya "Acil" demek için ya aynı gün hizmeti olsun ya da sözü geçmiş olsun:

```sql satir=8
SELECT gonderi_id, hizmet, soz_tarihi,
       CASE
         WHEN durum = 'TESLIM' THEN 'Bitti'
         WHEN hizmet = 'AYNI_GUN' OR soz_tarihi < DATE '2026-03-26' THEN 'Acil'
         ELSE 'Normal'
       END AS oncelik
FROM   gonderi
WHERE  gonderi_id >= 1049
ORDER  BY gonderi_id;
```

İlk `WHEN` teslim edilenleri ayırdığı için ikinci satırda "henüz teslim edilmemiş ve" demek gerekmedi. `CASE` yazarken kolay ayrılanları üste koymak alttaki koşulları sadeleştirir.

## Koşullu toplama: raporların belkemiği

İş yerindeki sorgularda en sık göreceğin kalıp budur: `COUNT` ya da `SUM` içinde `CASE`. Aynı satırları bir kere okuyup birkaç farklı sayı çıkarır.

```sahne Tek geçişte üç sayı
SELECT COUNT(*) AS toplam,
       COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim,
       SUM(CASE WHEN durum = 'IADE' THEN ucret ELSE 0 END) AS iade_tutari
FROM   gonderi
WHERE  cikis_sube_id = 5
=== Satırlar gelir
isik: FROM   gonderi || WHERE  cikis_sube_id = 5
Yine Nilüfer'den çıkan 8 kargo.
--- gonderi
SELECT gonderi_id AS "_k", gonderi_id, durum, ucret FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== CASE her satıra bir değer yazar
isik: CASE WHEN durum = 'TESLIM' THEN 1 END
Teslim edilenlere 1 yazılır. `ELSE` olmadığı için diğerleri `NULL` kalır.
--- Her satır için CASE sonucu
SELECT gonderi_id AS "_k", CASE WHEN durum = 'TESLIM' THEN 'tut' END AS "_t", gonderi_id, durum, CASE WHEN durum = 'TESLIM' THEN 1 END AS "CASE" FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
=== COUNT boşları saymaz
isik: COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim
`COUNT(ifade)` sadece **dolu** değerleri sayar. Boş bıraktığımız satırlar böylece sayım dışı kalır.
--- Her satır için CASE sonucu
SELECT gonderi_id AS "_k", CASE WHEN durum = 'TESLIM' THEN 'tut' ELSE 'soluk' END AS "_t", gonderi_id, durum, CASE WHEN durum = 'TESLIM' THEN 1 END AS "CASE" FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
--- teslim
SELECT COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim FROM gonderi WHERE cikis_sube_id = 5
=== SUM için 0 yazarız
isik: SUM(CASE WHEN durum = 'IADE' THEN ucret ELSE 0 END) AS iade_tutari
Toplamada tutmayan satıra 0 yazmak okunaklıdır: iade olanın ücreti girer, diğerleri toplamı değiştirmez.
--- Her satır için CASE sonucu
SELECT gonderi_id AS "_k", CASE WHEN durum = 'IADE' THEN 'g5' ELSE 'soluk' END AS "_t", gonderi_id, durum, CASE WHEN durum = 'IADE' THEN ucret ELSE 0 END AS "CASE" FROM gonderi WHERE cikis_sube_id = 5 ORDER BY gonderi_id
--- iade_tutari
SELECT SUM(CASE WHEN durum = 'IADE' THEN ucret ELSE 0 END) AS iade_tutari FROM gonderi WHERE cikis_sube_id = 5
=== Sonuç
isik: SELECT COUNT(*) AS toplam,
Tabloya tek kere bakıp üç ayrı soruyu cevapladık.
--- Sonuç
sonuc
```

`GROUP BY` ile birleşince satırları sütuna çevirirsin. Her şube için hizmet dağılımı:

```sql
SELECT cikis_sube_id,
       COUNT(CASE WHEN hizmet = 'STANDART' THEN 1 END) AS standart,
       COUNT(CASE WHEN hizmet = 'HIZLI'    THEN 1 END) AS hizli,
       COUNT(CASE WHEN hizmet = 'AYNI_GUN' THEN 1 END) AS ayni_gun
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

### Koşulu doğrudan toplamak: MySQL'deki kısa yol

MySQL'de `durum = 'TESLIM'` gibi bir koşulun kendisi de değerdir: doğruysa 1, yanlışsa 0. O yüzden sayma işini koşulu toplayarak da yapabilirsin:

```sql
SELECT cikis_sube_id,
       COUNT(*)                                              AS toplam,
       SUM(durum = 'TESLIM')                                 AS teslim,
       SUM(IF(durum = 'IADE', ucret, 0))                     AS iade_tutari
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

`IF(koşul, doğruysa, yanlışsa)` tek koşullu `CASE`'in kısa yazımıdır. İkisi de MySQL'e özeldir. `CASE` ile yazılan hâli her veritabanında çalışır. PostgreSQL'den tanıyor olabileceğin `COUNT(*) FILTER (WHERE ...)` ise MySQL'de yoktur.

```tahmin
`COUNT` içinde `ELSE 0` yazarsak ne olur? Nilüfer'in 8 kargosundan 2'si teslim edildi.
~~~
COUNT(CASE WHEN durum = 'TESLIM' THEN 1 ELSE 0 END)
~~~
- 2
* 8
- 0
kanit: SELECT COUNT(CASE WHEN durum = 'TESLIM' THEN 1 ELSE 0 END) FROM gonderi WHERE cikis_sube_id = 5
> `COUNT` değerin kaç olduğuna değil, dolu olup olmadığına bakar. 0 da dolu bir değerdir, o yüzden hepsi sayılır. `COUNT` ile `ELSE` yazma, `SUM` ile `ELSE 0` yaz.
```

## Sıralamada CASE

Alfabetik sıra işine yaramıyorsa kendi sıranı verebilirsin:

```sql satir=8
SELECT gonderi_id, durum
FROM   gonderi
WHERE  gonderi_id >= 1050
ORDER  BY CASE durum
            WHEN 'DAGITIMDA' THEN 1
            WHEN 'YOLDA'     THEN 2
            ELSE 3
          END,
          gonderi_id;
```

## Türler karışmasın

`THEN` ve `ELSE` değerlerinin hepsi aynı türden olmalı. Biri sayı biri metin olursa çoğu veritabanı hata verir. MySQL vermez, sütunun **tamamını metne** çevirir:

```sql satir=5 ad="Ücret artık metin, sıra bozuldu"
SELECT gonderi_id, ucret,
       CASE WHEN durum = 'IADE' THEN 'İade' ELSE ucret END AS metin
FROM   gonderi
ORDER  BY metin DESC;
```

Metin sütunu harf harf sıralanır: `95.00`, `480.00`'dan önce gelir. Toplanırken de her değer yeniden sayıya çevrilir. Etiketi yalnızca ekranda göstereceksen sorun yok. Hesap ya da sıralama da yapacaksan sayı sütununu ayrı tut.

> [!is] DECODE ve IIF
> Oracle'dan gelen sorgularda `DECODE(durum, 'TESLIM', 'Bitti', 'Diğer')`, SQL Server'dan gelenlerde `IIF(...)` görebilirsin. İkisi de MySQL'de yoktur. `DECODE` yerine `CASE`, `IIF` yerine `IF` yaz.

```alistirma 8.1 Maaş bandı
Her kuryenin adını, soyadını, maaşını ve maaş bandını getir. Band sütununun adı `band` olsun: 50000'in altı `Başlangıç`, 50000 ile 52000 arası (iki uç dahil) `Orta`, daha fazlası `Kıdemli`.
Tablo `calisan`, kurye olanların `gorev` değeri `Kurye`.
ipucu: Koşullar yukarıdan aşağı sorulur, ilk tutan kazanır. En dar olanı en üste koy.
ipucu: `CASE WHEN maas < 50000 THEN 'Başlangıç' WHEN maas <= ... THEN 'Orta' ELSE ... END AS band`
cozum:
SELECT ad, soyad, maas,
       CASE
         WHEN maas < 50000  THEN 'Başlangıç'
         WHEN maas <= 52000 THEN 'Orta'
         ELSE 'Kıdemli'
       END AS band
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Alt' maas=49999.5
calisan ad='Üst' maas=52000.5
calisan ad='Aynı' soyad='Kişi' maas=51000
calisan ad='Aynı' soyad='Kişi' maas=51000
yanlis: 52000 alan kuryeler yanlış banda düştü. "İki uç dahil" dediği için ikinci koşul <= olmalı.
SELECT ad, soyad, maas, CASE WHEN maas < 50000 THEN 'Başlangıç' WHEN maas < 52000 THEN 'Orta' ELSE 'Kıdemli' END FROM calisan WHERE gorev = 'Kurye'
yanlis: Koşulların sırasına bak: 52000'e kadar olan koşul en üstteyse 50000'in altındakiler de ona takılır.
SELECT ad, soyad, maas, CASE WHEN maas <= 52000 THEN 'Orta' WHEN maas < 50000 THEN 'Başlangıç' ELSE 'Kıdemli' END FROM calisan WHERE gorev = 'Kurye'
yanlis: Bütün çalışanları almışsın, sadece kuryeler istendi.
SELECT ad, soyad, maas, CASE WHEN maas < 50000 THEN 'Başlangıç' WHEN maas <= 52000 THEN 'Orta' ELSE 'Kıdemli' END FROM calisan
dogru: BETWEEN iki ucu da alır, o da doğru.
SELECT ad, soyad, maas, CASE WHEN maas < 50000 THEN 'Başlangıç' WHEN maas BETWEEN 50000 AND 52000 THEN 'Orta' ELSE 'Kıdemli' END AS band FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 8.2 Prim durumu
Kuryelerin adını ve `prim_durumu` sütununu getir. Primi boş olana `Yok`, 5000 ve üzeri olana `Yüksek`, diğerlerine `Normal` yaz.
ipucu: Boş değeri `=` ile yakalayamazsın. Boş olanı ilk koşulda ayır, kalanlara sayıyla bak.
ipucu: `CASE WHEN prim IS NULL THEN 'Yok' WHEN ... THEN 'Yüksek' ELSE 'Normal' END AS prim_durumu`
cozum:
SELECT ad,
       CASE
         WHEN prim IS NULL THEN 'Yok'
         WHEN prim >= 5000 THEN 'Yüksek'
         ELSE 'Normal'
       END AS prim_durumu
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Tam' prim=5000
calisan ad='Alt' prim=4999.5
calisan ad='Sıfır' prim=0
yanlis: Primi boş olanlar Normal çıkmış. NULL ile yapılan karşılaştırma tutmaz, satır ELSE'e düşer. IS NULL ile yakala.
SELECT ad, CASE prim WHEN NULL THEN 'Yok' ELSE CASE WHEN prim >= 5000 THEN 'Yüksek' ELSE 'Normal' END END FROM calisan WHERE gorev = 'Kurye'
yanlis: 5000 alan kurye `Normal` çıkıyor. "5000 ve üzeri" dediği için `>= 5000` olmalı.
SELECT ad, CASE WHEN prim IS NULL THEN 'Yok' WHEN prim > 5000 THEN 'Yüksek' ELSE 'Normal' END AS prim_durumu FROM calisan WHERE gorev = 'Kurye'
yanlis: Primi 0 olan da `Yok` sayılmış. 0 bir değerdir, boş değildir.
SELECT ad, CASE WHEN COALESCE(prim, 0) = 0 THEN 'Yok' WHEN prim >= 5000 THEN 'Yüksek' ELSE 'Normal' END AS prim_durumu FROM calisan WHERE gorev = 'Kurye'
dogru: Koşulların yeri değişse de olur, çünkü boş değer hiçbir karşılaştırmada tutmaz.
SELECT ad, CASE WHEN prim >= 5000 THEN 'Yüksek' WHEN prim < 5000 THEN 'Normal' ELSE 'Yok' END AS prim_durumu FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 8.3 Şube karnesi
Her çıkış şubesi (`cikis_sube_id`) için üç sayı getir: `toplam` kargo sayısı, `teslim` edilenlerin sayısı ve `yurt_ici_hizli` adıyla, hizmeti `HIZLI` **ya da** `AYNI_GUN` olanların sayısı.
ipucu: Üç ayrı sorgu yazma. Şube başına tek kova kur, kovanın içinde koşullu say.
ipucu: `COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END)` kalıbını bir kere de iki hizmet için yaz, sonuna `GROUP BY cikis_sube_id` ekle.
cozum:
SELECT cikis_sube_id,
       COUNT(*) AS toplam,
       COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim,
       COUNT(CASE WHEN hizmet = 'HIZLI' OR hizmet = 'AYNI_GUN' THEN 1 END) AS yurt_ici_hizli
FROM   gonderi
GROUP  BY cikis_sube_id;
yanlis: Bütün sayılar toplamla aynı çıkmış. COUNT içinde ELSE 0 yazınca 0'lar da sayılır; ELSE'i sil.
SELECT cikis_sube_id, COUNT(*), COUNT(CASE WHEN durum = 'TESLIM' THEN 1 ELSE 0 END), COUNT(CASE WHEN hizmet IN ('HIZLI', 'AYNI_GUN') THEN 1 ELSE 0 END) FROM gonderi GROUP BY cikis_sube_id
yanlis: Sadece HIZLI sayılmış, AYNI_GUN eksik.
SELECT cikis_sube_id, COUNT(*), COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END), COUNT(CASE WHEN hizmet = 'HIZLI' THEN 1 END) FROM gonderi GROUP BY cikis_sube_id
dogru: SUM ile 1 ve 0 toplamak aynı sayıyı verir.
SELECT cikis_sube_id, COUNT(*) AS toplam, SUM(CASE WHEN durum = 'TESLIM' THEN 1 ELSE 0 END) AS teslim, SUM(CASE WHEN hizmet IN ('HIZLI', 'AYNI_GUN') THEN 1 ELSE 0 END) AS yurt_ici_hizli FROM gonderi GROUP BY cikis_sube_id
dogru: Koşulları doğrudan toplayarak.
SELECT cikis_sube_id, COUNT(*) AS toplam, SUM(durum = 'TESLIM') AS teslim, SUM(hizmet IN ('HIZLI', 'AYNI_GUN')) AS yurt_ici_hizli FROM gonderi GROUP BY cikis_sube_id
```

```alistirma 8.4 Gecikme cezası
Teslim edilmiş kargolar için `takip_no` ve `ceza` getir. Teslim günü söz verilen günden sonraysa ceza ücretin yüzde 10'u, değilse 0. Teslim tarihinde saat de var, o yüzden gün olarak karşılaştır: `DATE(teslim_tarihi)`.
ipucu: Ceza ya ücretin onda biri ya da sıfır. Karar için teslim **gününü** söz verilen günle karşılaştır.
ipucu: `CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN ... ELSE 0 END AS ceza`
cozum:
SELECT takip_no,
       CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN ucret * 0.10 ELSE 0 END AS ceza
FROM   gonderi
WHERE  durum = 'TESLIM';
ek:
gonderi durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-10 23:59:59' ucret=200
gonderi durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-11 00:00:00' ucret=200
yanlis: Söz verilen gün teslim edilenlere de ceza çıkmış. teslim_tarihi içinde saat var: 13 Ocak 12:03, 13 Ocak 00:00'dan büyüktür. `DATE()` ile saati at.
SELECT takip_no, CASE WHEN teslim_tarihi > soz_tarihi THEN ucret * 0.10 ELSE 0 END FROM gonderi WHERE durum = 'TESLIM'
yanlis: Zamanında teslim edilenlerde ceza boş kalmış. ELSE 0 ekle.
SELECT takip_no, CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN ucret * 0.10 END FROM gonderi WHERE durum = 'TESLIM'
dogru: Söz verilen günün ertesi gününe bakmak da aynı şeydir.
SELECT takip_no, CASE WHEN teslim_tarihi >= soz_tarihi + INTERVAL 1 DAY THEN ucret / 10 ELSE 0 END AS ceza FROM gonderi WHERE durum = 'TESLIM'
```

```alistirma 8.5 Aranacaklar listesi
Teslim edilmemiş kargoları (durumu `TESLIM` ve `IADE` dışında olanlar) `gonderi_id`, `durum` olarak getir. Sıra şöyle olsun: önce `DAGITIMDA`, sonra `YOLDA`, en son `KABUL`. Aynı durumdakiler `gonderi_id` sırasında.
sirali: evet
ipucu: Alfabetik sıra DAGITIMDA, KABUL, YOLDA verir. Her duruma bir sıra numarası uydurup ona göre sıralaman gerek.
ipucu: `ORDER BY CASE durum WHEN 'DAGITIMDA' THEN 1 WHEN ... END, gonderi_id`
cozum:
SELECT gonderi_id, durum
FROM   gonderi
WHERE  durum NOT IN ('TESLIM', 'IADE')
ORDER  BY CASE durum
            WHEN 'DAGITIMDA' THEN 1
            WHEN 'YOLDA'     THEN 2
            ELSE 3
          END,
          gonderi_id;
yanlis: Durumlar alfabetik sıralanmış, `KABUL` ortada kalmış. İstenen sıra alfabede yok, `CASE` ile kendin ver.
SELECT gonderi_id, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE') ORDER BY durum, gonderi_id
yanlis: Aynı durumdaki kargolar numaraya göre dizilmemiş. `ORDER BY` sonuna `gonderi_id` ekle.
SELECT gonderi_id, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE') ORDER BY CASE durum WHEN 'DAGITIMDA' THEN 1 WHEN 'YOLDA' THEN 2 ELSE 3 END, gonderi_id DESC
yanlis: `<>` koşullarını `OR` ile bağlayınca her satır birini tutturur, teslim edilenler de gelir. `AND` ya da `NOT IN` yaz.
SELECT gonderi_id, durum FROM gonderi WHERE durum <> 'TESLIM' OR durum <> 'IADE' ORDER BY CASE durum WHEN 'DAGITIMDA' THEN 1 WHEN 'YOLDA' THEN 2 ELSE 3 END, gonderi_id
```
