---
no: 11
ad: LEFT JOIN: eşi olmayanı da tutmak
kisim: 2
ozet: Soldaki tablonun her satırı sonuca girer. Sağda eşi yoksa sağdaki sütunlar boş gelir. Eksikleri bulmanın yolu da budur.
---
[[10|INNER JOIN]] sadece iki tarafta da karşılığı olan satırları getirir. Hiç kargo göndermemiş müşteri sonuçta görünmez, sanki yokmuş gibi olur. `LEFT JOIN` ise şunu söyler: **soldaki tablodan kimseyi atma**.

## Adım adım

`LEFT JOIN`'in solundaki tabloya "sol", sağındakine "sağ" denir. Aşağıda sol `musteri`, sağ `gonderi`.

```sahne Son beş müşteri ve kargoları
SELECT m.ad, g.takip_no, g.durum
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE  m.musteri_id >= 14
=== Solda beş müşteri var
isik: FROM   musteri m || WHERE  m.musteri_id >= 14
Soldaki tablonun satırları. Bunların **hiçbiri** kaybolmayacak.
--- musteri
SELECT CONCAT('m', musteri_id) AS "_k", musteri_id AS "_b", CASE musteri_id WHEN 14 THEN 'g1' WHEN 15 THEN 'g2' WHEN 16 THEN 'g3' WHEN 17 THEN 'g4' WHEN 18 THEN 'g5' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id >= 14 ORDER BY musteri_id
=== ON her satıra eşini arar
isik: LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
Her müşteri için sağda `gonderen_id` değeri aynı olan satırlar aranır. Aynı renk aynı müşteri: Gizem üç eş buldu, Halil ve Jale birer tane. Işıl ile Kerem'in rengi sağda yok.
--- musteri
SELECT CONCAT('m', musteri_id) AS "_k", musteri_id AS "_b", CASE musteri_id WHEN 14 THEN 'g1' WHEN 15 THEN 'g2' WHEN 16 THEN 'g3' WHEN 17 THEN 'g4' WHEN 18 THEN 'g5' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id >= 14 ORDER BY musteri_id
--- gonderi
SELECT CONCAT('g', gonderi_id) AS "_k", gonderen_id AS "_b", CASE gonderen_id WHEN 14 THEN 'g1' WHEN 15 THEN 'g2' WHEN 17 THEN 'g4' END AS "_t", gonderen_id, takip_no, durum FROM gonderi WHERE gonderen_id >= 14 ORDER BY gonderen_id, gonderi_id
=== Eşi olanlar birleşir
Buraya kadar `INNER JOIN` ile aynı. Gizem'in üç kargosu olduğu için adı üç satırda geçiyor.
--- Birleşen satırlar
SELECT CONCAT('g', g.gonderi_id) AS "_k", CASE m.musteri_id WHEN 14 THEN 'g1' WHEN 15 THEN 'g2' WHEN 17 THEN 'g4' END AS "_t", m.ad, g.takip_no, g.durum FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE m.musteri_id >= 14 ORDER BY m.musteri_id, g.gonderi_id
=== Eşi olmayanlar da eklenir
isik: LEFT
`LEFT` kelimesinin tek işi bu: eş bulamayan sol satırlar da sonuca girer. Sağdan gelecek değer olmadığı için o sütunlar `NULL` olur.
--- Sonuç
SELECT CONCAT('g', COALESCE(g.gonderi_id, -m.musteri_id)) AS "_k", CASE m.musteri_id WHEN 16 THEN 'isik' WHEN 18 THEN 'isik' END AS "_t", m.ad, g.takip_no, g.durum FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE m.musteri_id >= 14 ORDER BY m.musteri_id, g.gonderi_id
```

Tek cümleyle: `LEFT JOIN` = eşleşen satırlar + soldan eşi olmayanlar (sağı boş).

```tahmin
`musteri` tablosunda 18, `gonderi` tablosunda 60 satır var. 4 müşteri hiç kargo göndermedi. `musteri LEFT JOIN gonderi` kaç satır verir?
- 18
- 60
* 64
- 78
kanit: SELECT COUNT(*) FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id
> 60 kargonun her biri göndereniyle eşleşir, bu 60 satır. Üstüne eşi olmayan 4 müşteri eklenir. `LEFT JOIN` satır sayısını soldaki tabloya sabitlemez; sağda çok eş varsa satırlar çoğalır.
```

## Eksik olanı bulmak

Boş gelen satırlar çoğu zaman asıl aradığın şeydir. "Hiç kargo göndermemiş müşteriler" sorusu, sağ tarafı boş kalanlar demektir:

```sql
SELECT m.musteri_id, m.ad, m.sehir
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE  g.gonderi_id IS NULL
ORDER  BY m.musteri_id;
```

Koşulu sağ tablonun **hiç boş olamayacak** bir sütununa yaz, en iyisi anahtarı. `g.kurye_id IS NULL` yazsaydın kuryesi atanmamış kargolar da karışırdı.

## Saymak: COUNT(*) tuzağı

Müşteri başına kargo sayısı istiyorsun ve sıfır olanlar da görünsün. Burada `COUNT(*)` yanlış sonuç verir:

```sql ad="Işıl ve Kerem'in kargosu yok ama COUNT(*) 1 diyor"
SELECT m.ad,
       COUNT(*)            AS yanlis,
       COUNT(g.gonderi_id) AS dogru
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE  m.musteri_id >= 14
GROUP  BY m.ad
ORDER  BY m.ad;
```

`COUNT(*)` satır sayar ve eşi olmayan müşterinin de bir satırı var. `COUNT(g.gonderi_id)` ise sağdan gerçekten gelen değerleri sayar.

## En sık yapılan hata: koşulu yanlış yere yazmak

"Bütün müşteriler, yanlarında **teslim edilmemiş** kargoları varsa o" istiyorsun. Sağ tabloya ait bu koşul `ON`'a mı yazılır, `WHERE`'e mi? Fark çok büyük.

```sahne Koşul WHERE içinde olunca LEFT JOIN boşa gider
SELECT m.ad, g.gonderi_id, g.durum
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE  m.musteri_id BETWEEN 10 AND 13
AND    g.durum <> 'TESLIM'
=== Önce LEFT JOIN çalışır
isik: LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
Dört müşteri var. Ferit'in kargosu yok, sağı boş geldi ama satırı duruyor.
--- LEFT JOIN sonrası
SELECT CONCAT('g', COALESCE(g.gonderi_id, -m.musteri_id)) AS "_k", CASE WHEN g.gonderi_id IS NULL THEN 'isik' END AS "_t", m.ad, g.gonderi_id, g.durum FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE m.musteri_id BETWEEN 10 AND 13 ORDER BY m.musteri_id, g.gonderi_id
=== Sonra WHERE satır satır eler
isik: AND    g.durum <> 'TESLIM'
Teslim edilenler elenir, bunu istiyorduk. Ama Ferit de elendi! Onun `durum` değeri `NULL` ve `NULL <> 'TESLIM'` doğru sayılmaz.
--- WHERE uygulanıyor
SELECT CONCAT('g', COALESCE(g.gonderi_id, -m.musteri_id)) AS "_k", CASE WHEN g.durum <> 'TESLIM' THEN 'tut' ELSE 'sil' END AS "_t", m.ad, g.gonderi_id, g.durum FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE m.musteri_id BETWEEN 10 AND 13 ORDER BY m.musteri_id, g.gonderi_id
=== Tek satır kaldı
Cansu, Doruk ve Ferit tamamen kayboldu. `LEFT` yazmamış gibiyiz.
--- Sonuç
sonuc
```

Aynı koşulu `ON`'a taşı. `ON`, "kim kiminle eşleşir" sorusunu cevaplar; soldan kimseyi atamaz:

```sahne Koşul ON içinde olunca herkes kalır
SELECT m.ad, g.gonderi_id, g.durum
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
                     AND g.durum <> 'TESLIM'
WHERE  m.musteri_id BETWEEN 10 AND 13
=== Eş ararken iki koşula birden bakılır
isik: LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id || AND g.durum <> 'TESLIM'
Teslim edilmiş kargolar artık eş sayılmıyor. Dört müşteriden yalnızca Esra bir eş buldu.
--- musteri
SELECT CONCAT('m', musteri_id) AS "_k", CASE WHEN musteri_id = 12 THEN musteri_id END AS "_b", musteri_id, ad FROM musteri WHERE musteri_id BETWEEN 10 AND 13 ORDER BY musteri_id
--- gonderi
SELECT CONCAT('g', gonderi_id) AS "_k", CASE WHEN durum <> 'TESLIM' THEN gonderen_id END AS "_b", CASE WHEN durum = 'TESLIM' THEN 'soluk' ELSE 'tut' END AS "_t", gonderen_id, gonderi_id, durum FROM gonderi WHERE gonderen_id BETWEEN 10 AND 13 ORDER BY gonderi_id
=== Eş bulamayanlar boş gelir
isik: LEFT
Dört müşteri de listede. Açık kargosu olanın kargosu yanında, olmayanın yanı boş.
--- Sonuç
SELECT CONCAT('m', m.musteri_id) AS "_k", CASE WHEN g.gonderi_id IS NULL THEN 'isik' ELSE 'tut' END AS "_t", m.ad, g.gonderi_id, g.durum FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id AND g.durum <> 'TESLIM' WHERE m.musteri_id BETWEEN 10 AND 13 ORDER BY m.musteri_id
```

Aklında kalsın: **sağ tabloya ait süzme koşulu `ON`'a, sol tabloya ait olan `WHERE`'e.** Tek istisna, eksikleri bulurken yazdığın `IS NULL`.

> [!is] Başkasının sorgusunu okurken
> `LEFT JOIN` ile gelen bir tablonun sütunu `WHERE` içinde `=`, `<>`, `>` ya da `IN` ile kullanılıyorsa dur ve sor: bu gerçekten isteniyor mu, yoksa `LEFT` boşa mı yazılmış? Uzun sorgulardaki "kayıtlar neden eksik geliyor" sorusunun cevabı sık sık budur.

## Zincir halinde LEFT JOIN

İş sorgularında arka arkaya birkaç `LEFT JOIN` görürsün. Her biri, **o ana kadar oluşan sonucu** sol taraf kabul eder. Kargo, kuryesi ve varsa şikâyeti:

```sql satir=9
SELECT g.gonderi_id, g.durum,
       c.ad AS kurye,
       s.konu AS sikayet
FROM   gonderi g
LEFT   JOIN calisan c ON c.calisan_id = g.kurye_id
LEFT   JOIN sikayet s ON s.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id BETWEEN 1044 AND 1052
ORDER  BY g.gonderi_id;
```

Zincirin sonuna `LEFT` olmayan bir `JOIN` eklersen ve koşulu boş gelebilen bir sütuna dayanıyorsa, önceki `LEFT`'lerin tuttuğu satırları o atar:

```tahmin
Bu sorguda kuryesi atanmamış 8 kargo sonuçta görünür mü?
~~~
FROM   gonderi g
LEFT   JOIN calisan c ON c.calisan_id = g.kurye_id
JOIN   sube s         ON s.sube_id    = c.sube_id
~~~
- Evet, LEFT JOIN onları tutar
* Hayır, son JOIN onları atar
kanit: SELECT CASE COUNT(CASE WHEN g.kurye_id IS NULL THEN 1 END) WHEN 0 THEN 'Hayır, son JOIN onları atar' ELSE 'Evet, LEFT JOIN onları tutar' END FROM gonderi g LEFT JOIN calisan c ON c.calisan_id = g.kurye_id JOIN sube s ON s.sube_id = c.sube_id
> Kuryesiz kargoda `c.sube_id` boştur, `s.sube_id = NULL` tutmaz ve satır düşer. Zincirin devamı da `LEFT JOIN` olmalı.
```

## Boşların yerine bir şey yazmak

Rapor okuyanlar `NULL` görmek istemez. `COALESCE` boş değerin yerine verdiğini koyar, dolu değere dokunmaz:

```sql satir=5
SELECT g.gonderi_id,
       COALESCE(c.ad, 'Atanmadı') AS kurye
FROM   gonderi g
LEFT   JOIN calisan c ON c.calisan_id = g.kurye_id
WHERE  g.gonderi_id >= 1048
ORDER  BY g.gonderi_id;
```

## RIGHT ve FULL

- `RIGHT JOIN` aynısının tersidir: sağdakileri tutar. Tabloların yerini değiştirip `LEFT JOIN` yazmak daha okunaklı, bu yüzden pek kullanılmaz.
- `FULL JOIN` iki taraftan da kimseyi atmaz. İki listeyi karşılaştırırken işe yarar ama **MySQL'de yoktur**.

```sql ad="Çalışanı olmayan şubeler de listede" satir=4
SELECT s.ad AS sube, COUNT(c.calisan_id) AS calisan
FROM   calisan c
RIGHT  JOIN sube s ON s.sube_id = c.sube_id
GROUP  BY s.ad
ORDER  BY calisan, sube;
```

`FULL JOIN` gerektiğinde iki sorguyu alt alta eklersin: önce soldakilerin hepsi, sonra sağdakilerden eşi olmayanlar. `UNION ALL` iki sonucu birleştirir, [[15]]. bölümde ayrıntısı var. Kuryeler ile henüz kuryesi olmayan kargoların tam listesi:

```sql satir=5 ad="MySQL'de FULL JOIN'in karşılığı"
SELECT c.ad AS kurye, g.gonderi_id
FROM   calisan c
LEFT   JOIN gonderi g ON g.kurye_id = c.calisan_id
WHERE  c.gorev = 'Kurye'
UNION  ALL
SELECT NULL, g.gonderi_id
FROM   gonderi g
LEFT   JOIN calisan c ON c.calisan_id = g.kurye_id
WHERE  c.calisan_id IS NULL
ORDER  BY gonderi_id, kurye;
```

Hiç kargosu olmayan kuryeler en üstte, kuryesi olmayan kargolar en altta. Hiçbiri kaybolmadı.

> [!dikkat] FULL JOIN yazınca hata almayabilirsin
> `FROM calisan FULL JOIN sube ON ...` yazarsan MySQL `FULL` kelimesini `calisan` tablosunun **takma adı** sanır ve düz `JOIN` çalıştırır. Hata çıkmaz, eşi olmayanlar sessizce kaybolur. Tabloya kısa ad verdiysen (`calisan c FULL JOIN ...`) bu sefer söz dizimi hatası alırsın.

> [!is] Oracle'dan gelen sorguda: (+)
> Eski Oracle sorgularında `LEFT JOIN` yerine `WHERE m.musteri_id = g.gonderen_id (+)` yazılır. MySQL bu işareti tanımaz ve sorguyu hiç çalıştırmaz. `(+)` **boş gelebilecek** tarafı gösterir, yani burada `gonderi`. Çevirisi: `musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id`.

```sql hata ad="MySQL (+) işaretini tanımaz"
SELECT m.ad, g.takip_no
FROM   musteri m, gonderi g
WHERE  m.musteri_id = g.gonderen_id (+)
AND    m.musteri_id >= 15;
```

```alistirma 11.1 Bütün kuryeler ve kargo sayıları
Her kuryenin `ad`, `soyad` ve taşıdığı kargo sayısını (`adet`) getir. Hiç kargo taşımamış kuryeler de 0 ile görünsün.
ipucu: Hiç kargosu olmayan kurye de kalsın istiyorsan sol tablo kurye olmalı. Sayarken de satırı değil, sağdan gerçekten geleni say.
ipucu: `calisan c LEFT JOIN gonderi g ON g.kurye_id = c.calisan_id`, `WHERE c.gorev = 'Kurye'` ve `COUNT(g.gonderi_id)`.
cozum:
SELECT c.ad, c.soyad, COUNT(g.gonderi_id) AS adet
FROM   calisan c
LEFT   JOIN gonderi g ON g.kurye_id = c.calisan_id
WHERE  c.gorev = 'Kurye'
GROUP  BY c.ad, c.soyad;
yanlis: Hiç kargo taşımayanlarda 1 yazıyor. COUNT(*) satırı sayar; sağ tablonun anahtarını say.
SELECT c.ad, c.soyad, COUNT(*) AS adet FROM calisan c LEFT JOIN gonderi g ON g.kurye_id = c.calisan_id WHERE c.gorev = 'Kurye' GROUP BY c.ad, c.soyad
yanlis: Kargo taşımayan iki kurye eksik. JOIN yerine LEFT JOIN gerekiyor.
SELECT c.ad, c.soyad, COUNT(g.gonderi_id) AS adet FROM calisan c JOIN gonderi g ON g.kurye_id = c.calisan_id WHERE c.gorev = 'Kurye' GROUP BY c.ad, c.soyad
```

```alistirma 11.2 Ödemesi gelmemiş kargolar
`odeme` tablosunda hiç kaydı olmayan kargoların `gonderi_id`, `durum` ve `ucret` değerlerini getir.
ipucu: Eşi olmayan satırı arıyorsun: sola kargoyu, sağa ödemeyi koy, sonra sağı boş kalanları tut.
ipucu: `gonderi g LEFT JOIN odeme o ON ...`, süzme `WHERE o.odeme_id IS NULL`.
cozum:
SELECT g.gonderi_id, g.durum, g.ucret
FROM   gonderi g
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
WHERE  o.odeme_id IS NULL;
yanlis: Ödemesi olanlar gelmiş. Eşi olmayanı bulmak için IS NOT NULL değil IS NULL yaz.
SELECT g.gonderi_id, g.durum, g.ucret FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.odeme_id IS NOT NULL
dogru: NOT EXISTS de aynı soruyu sorar, [[13]]. bölümde göreceksin.
SELECT g.gonderi_id, g.durum, g.ucret FROM gonderi g WHERE NOT EXISTS (SELECT 1 FROM odeme o WHERE o.gonderi_id = g.gonderi_id)
```

```alistirma 11.3 Açık şikâyetler
**Bütün** kargo durumlarını listelemek yerine şunu istiyoruz: Nilüfer'den (`cikis_sube_id = 5`) çıkan her kargonun `gonderi_id` değeri ve yanında, varsa, **hâlâ kapanmamış** şikâyetinin konusu. Kapanmış şikâyetler görünmesin ama kargosu listede kalsın.
Kapanmamış şikâyetin `kapanis` değeri boştur.
ipucu: "Kapanmamış olsun" koşulu sağ tabloya ait. `WHERE`'e yazarsan kargo da düşer. Başka nereye yazabilirsin?
ipucu: `LEFT JOIN sikayet s ON s.gonderi_id = g.gonderi_id AND s.kapanis IS NULL`
cozum:
SELECT g.gonderi_id, s.konu
FROM   gonderi g
LEFT   JOIN sikayet s ON s.gonderi_id = g.gonderi_id
                     AND s.kapanis IS NULL
WHERE  g.cikis_sube_id = 5;
aciklama: Koşulu `WHERE`'e yazınca hata vermez ama iki farklı "boş"u karıştırır: hiç şikâyeti olmayan kargonun `kapanis` değeri de boştur.
yanlis: Şikâyeti kapanmış kargo listeden düşmüş. kapanis IS NULL koşulunu WHERE'den ON'a taşı.
SELECT g.gonderi_id, s.konu FROM gonderi g LEFT JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.cikis_sube_id = 5 AND s.kapanis IS NULL
yanlis: Kapanmış şikâyetin konusu da görünüyor. ON içine s.kapanis IS NULL ekle.
SELECT g.gonderi_id, s.konu FROM gonderi g LEFT JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.cikis_sube_id = 5
```

```alistirma 11.4 Müşteri özeti
Her müşteri için `musteri_id`, `ad`, toplam kargo sayısı (`toplam`) ve teslim edilmiş kargo sayısı (`teslim`) getir. Kargosu olmayan müşteriler de 0, 0 ile gelsin.
ipucu: Tek `LEFT JOIN` yeter. İkinci sayı, kovanın içinde koşullu sayılır. Aynı adda iki müşteri olabileceği için adla değil numarayla grupla.
ipucu: `GROUP BY m.musteri_id, m.ad`, ikinci sayı `COUNT(CASE WHEN g.durum = 'TESLIM' THEN 1 END)`.
cozum:
SELECT m.musteri_id, m.ad,
       COUNT(g.gonderi_id) AS toplam,
       COUNT(CASE WHEN g.durum = 'TESLIM' THEN 1 END) AS teslim
FROM   musteri m
LEFT   JOIN gonderi g ON g.gonderen_id = m.musteri_id
GROUP  BY m.musteri_id, m.ad;
yanlis: Kargosu olmayanlarda toplam 1 görünüyor. COUNT(*) yerine COUNT(g.gonderi_id) yaz.
SELECT m.musteri_id, m.ad, COUNT(*) AS toplam, COUNT(CASE WHEN g.durum = 'TESLIM' THEN 1 END) AS teslim FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id GROUP BY m.musteri_id, m.ad
yanlis: Durum koşulunu WHERE'e yazınca kargosu olmayan müşteriler düşmüş, toplam da sadece teslim edilenleri saymış.
SELECT m.musteri_id, m.ad, COUNT(g.gonderi_id) AS toplam, COUNT(g.gonderi_id) AS teslim FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id WHERE g.durum = 'TESLIM' GROUP BY m.musteri_id, m.ad
```

```alistirma 11.5 Tahsilat durumu
Müşteri numarası 5 olan firmanın her kargosu için `gonderi_id`, `ucret` ve o ana kadar ödenen toplam tutarı (`odenen`) getir. Ödeme yoksa 0 yazsın. Bir kargonun birden çok ödemesi olabilir.
ipucu: Ödemesi olmayan kargo da kalsın: `LEFT JOIN`. Birden çok ödeme varsa topla, hiç yoksa boş gelen toplamı 0 yap.
ipucu: `COALESCE(SUM(o.tutar), 0)` ve `GROUP BY g.gonderi_id, g.ucret`.
cozum:
SELECT g.gonderi_id, g.ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   gonderi g
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
WHERE  g.gonderen_id = 5
GROUP  BY g.gonderi_id, g.ucret;
ek:
gonderi gonderen_id=5 ucret=300
odeme gonderi_id=9501 tutar=100
odeme gonderi_id=9501 tutar=50 yontem='KART'
odeme gonderi_id=9501 tutar=50 yontem='KART'
gonderi gonderen_id=5 ucret=300
yanlis: Ödemesi olmayanlarda boş geliyor. SUM hiç satır bulamazsa NULL verir, COALESCE ile 0 yap.
SELECT g.gonderi_id, g.ucret, SUM(o.tutar) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 5 GROUP BY g.gonderi_id, g.ucret
yanlis: Aynı tutarlı iki ödeme tek sayılmış. `SUM(DISTINCT ...)` farklı değerleri toplar, ödemeleri değil.
SELECT g.gonderi_id, g.ucret, COALESCE(SUM(DISTINCT o.tutar), 0) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 5 GROUP BY g.gonderi_id, g.ucret
```
