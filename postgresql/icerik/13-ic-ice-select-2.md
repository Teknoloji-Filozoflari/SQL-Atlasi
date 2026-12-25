---
no: 13
ad: İç içe SELECT: her satır için yeniden
kisim: 2
ozet: İçteki sorgu dıştaki satırın değerini kullanıyorsa tek başına çalışmaz. Dıştaki her satır için bir kere daha çalışır. EXISTS de böyledir.
---
[[12|Önceki bölümde]] içteki sorguyu seçip tek başına çalıştırabiliyorduk. Bazen bunu yapınca PostgreSQL "missing FROM-clause entry for table" der, yani içerideki takma adı tanımaz. Çünkü içerideki sorgu dışarıdaki tablonun bir sütununu kullanıyordur. Buna **bağlı alt sorgu** denir (İngilizcesi *correlated subquery*).

## Dıştaki bir satır verir, içteki cevap verir

Soru: "**Kendi şubesindeki** kuryelerin ortalamasından çok kazanan kuryeler kim?" Ortalama herkes için aynı değil; her kuryenin karşılaştırılacağı sayı şubesine göre değişiyor.

```sahne Kendi şubesinin ortalamasını geçen kuryeler
SELECT c.ad, c.sube_id, c.maas
FROM   calisan c
WHERE  c.gorev = 'Kurye'
AND    c.maas > (SELECT AVG(x.maas)
                 FROM   calisan x
                 WHERE  x.gorev = 'Kurye'
                 AND    x.sube_id = c.sube_id)
=== İçteki dışarıya bağlı
isik: c.sube_id #2
İçerideki `c.sube_id` dıştaki satırdan gelir. Bu kutuyu tek başına çalıştıramazsın, çünkü `c` içeride tanımlı değil. Dıştaki sorgu satırlarını sırayla ele alır ve her satırda kutuyu bir kere çalıştırır.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== Birinci satır: Murat, şube 4
koli: 1
isik: AND    x.sube_id = c.sube_id
`c.sube_id` yerine 4 konur. İçteki sorgu şube 4'ün kurye ortalamasını bulur: 51667. Murat'ın maaşı 52000, geçiyor.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE calisan_id WHEN 111 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 4 için
SELECT 'x' || calisan_id AS "_k", 'g1' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 4 ORDER BY calisan_id
=== İkinci satır: Oya, yine şube 4
koli: 1
isik: AND    x.sube_id = c.sube_id
Aynı şube, aynı ortalama. Oya 54000 ile geçiyor.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE calisan_id WHEN 111 THEN 'tut' WHEN 112 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 4 için
SELECT 'x' || calisan_id AS "_k", 'g1' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 4 ORDER BY calisan_id
=== Beşinci satır: Rıza, şube 6
koli: 1
isik: AND    x.sube_id = c.sube_id
Kaan ve Volkan elendi. Sıra Rıza'da ve değer değişti: `c.sube_id` artık 6. İçteki sorgu bu sefer Çankaya kuryelerinin ortalamasını alır: 51500.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE WHEN calisan_id IN (111, 112) THEN 'tut' WHEN calisan_id IN (113, 115) THEN 'sil' WHEN calisan_id = 117 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 6 için
SELECT 'x' || calisan_id AS "_k", 'g3' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 6 ORDER BY calisan_id
=== Bütün satırlar bitti
koli: 0
isik: AND    c.maas >
Volkan, Yusuf ve Tuncay şubelerinin tek kuryesi. Ortalama kendi maaşlarına eşit çıktığı için `>` tutmadı.
--- calisan c (kuryeler)
SELECT 'c' || c.calisan_id AS "_k", CASE WHEN c.maas > (SELECT AVG(x.maas) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) THEN 'tut' ELSE 'sil' END AS "_t", c.ad, c.sube_id, c.maas, (SELECT ROUND(AVG(x.maas)) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) AS "içteki" FROM calisan c WHERE c.gorev = 'Kurye' ORDER BY c.calisan_id
=== Sonuç
koli: 0
isik: SELECT c.ad, c.sube_id, c.maas
Dört kurye kaldı.
--- Sonuç
SELECT 'c' || c.calisan_id AS "_k", c.ad, c.sube_id, c.maas FROM calisan c WHERE c.gorev = 'Kurye' AND c.maas > (SELECT AVG(x.maas) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) ORDER BY c.calisan_id
```

> [!bilgi] Gerçekte her satır için mi çalışır?
> Sonucu anlamak için böyle düşün, hep doğru çıkar. `EXISTS` ve `IN` için PostgreSQL arka planda çoğu zaman tek bir `JOIN` yapar. Ama yukarıdaki gibi **tek değer** veren bağlı alt sorguyu gerçekten her satır için yeniden çalıştırır. Tablo büyükse aynı işi `GROUP BY` kutusu ve `JOIN` ile yaz, çok daha hızlıdır. 13.1'in ikinci doğru cevabı böyledir.

Bağlı alt sorguyu okurken yöntem: dıştakinden **bir satır seç**, içeride `c.` ile başlayan yerlere o satırın değerini yaz, sonra içtekini çalıştır. DBeaver'da `c.sube_id` yerine elle 4 yazıp deneyebilirsin.

## EXISTS: var mı, yok mu?

Bazen içteki sorgunun **ne** döndürdüğü değil, **bir şey döndürüp döndürmediği** önemlidir. `EXISTS` tam bunu sorar: en az bir satır varsa doğru, yoksa yanlış.

```sahne En az bir şikâyeti olan müşteriler
SELECT m.ad
FROM   musteri m
WHERE  EXISTS (SELECT 1
               FROM   gonderi g
               JOIN   sikayet s ON s.gonderi_id = g.gonderi_id
               WHERE  g.gonderen_id = m.musteri_id)
=== Defne Kitabevi için sorulur
koli: 1
isik: WHERE  g.gonderen_id = m.musteri_id
`m.musteri_id` yerine 1 konur. İçteki bir satır buldu, bu yeter. `EXISTS` doğru, Defne sonuca girer.
--- musteri m (ilk 8)
SELECT 'm' || musteri_id AS "_k", CASE musteri_id WHEN 1 THEN 'isik' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id <= 8 ORDER BY musteri_id
--- İçteki, müşteri 1 için
SELECT 'g1' AS "_t", g.gonderi_id, s.konu FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 1
=== Mavi Fincan için sorulur
koli: 1
isik: WHERE  g.gonderen_id = m.musteri_id
Bu sefer 2 konur. İçteki hiç satır bulamadı. `EXISTS` yanlış, Mavi Fincan elenir.
--- musteri m (ilk 8)
SELECT 'm' || musteri_id AS "_k", CASE musteri_id WHEN 1 THEN 'tut' WHEN 2 THEN 'isik' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id <= 8 ORDER BY musteri_id
--- İçteki, müşteri 2 için
SELECT 'g1' AS "_t", g.gonderi_id, s.konu FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 2
=== Her müşteri için aynısı
koli: 0
isik: WHERE  EXISTS
18 müşterinin hepsine aynı soru sorulur. Müşterinin beş şikâyeti olsa bile sonuçta bir kere görünür, çünkü `EXISTS` satır eklemez, sadece evet ya da hayır der.
--- musteri m (ilk 8)
SELECT 'm' || m.musteri_id AS "_k", CASE WHEN EXISTS (SELECT 1 FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = m.musteri_id) THEN 'tut' ELSE 'sil' END AS "_t", m.musteri_id, m.ad FROM musteri m WHERE m.musteri_id <= 8 ORDER BY m.musteri_id
```

İçteki `SELECT 1` seni şaşırtmasın. `EXISTS` sütunlara bakmaz; `SELECT 1`, `SELECT *` ya da `SELECT NULL` aynı sonucu verir.

## NOT EXISTS ve NOT IN: boş değer tuzağı

"Hiç kargo taşımamış kuryeler" sorusunu iki türlü yazabilirsin. Biri doğru cevap verir, diğeri hiçbir şey vermez.

```sql ad="NOT EXISTS: doğru sonuç"
SELECT c.ad, c.soyad
FROM   calisan c
WHERE  c.gorev = 'Kurye'
AND    NOT EXISTS (SELECT 1
                   FROM   gonderi g
                   WHERE  g.kurye_id = c.calisan_id);
```

```sql ad="NOT IN: hiç satır gelmedi"
SELECT ad, soyad
FROM   calisan
WHERE  gorev = 'Kurye'
AND    calisan_id NOT IN (SELECT kurye_id FROM gonderi);
```

`gonderi` tablosunda kuryesi henüz atanmamış kargolar var, yani listede `NULL` da geçiyor. `NOT IN` her eleman için "farklı mı?" diye sorar. `113 <> NULL` sorusunun cevabı "bilinmiyor"dur, o yüzden hiçbir kurye geçemez. Hata da çıkmaz, sadece boş sonuç görürsün.

> [!dikkat] NOT IN yazarken
> İçteki sütun boş olabiliyorsa `NOT IN` kullanma. Ya `NOT EXISTS` yaz ya da içeriye `WHERE kurye_id IS NOT NULL` ekle. `IN` (olumlu hali) bu tuzağa düşmez.

```tahmin
`NOT IN` listesine boşları elersek kaç kurye gelir?
~~~
calisan_id NOT IN (SELECT kurye_id FROM gonderi
                   WHERE  kurye_id IS NOT NULL)
~~~
- 0
* 2
- 10
kanit: SELECT COUNT(*) FROM calisan WHERE gorev = 'Kurye' AND calisan_id NOT IN (SELECT kurye_id FROM gonderi WHERE kurye_id IS NOT NULL)
> Kaan ve Sibel. `NOT EXISTS` ile aynı sonuç.
```

## SELECT satırında bağlı alt sorgu

İş yerindeki sorgularda çok sık görürsün: her satırın yanına başka bir tablodan tek bir bilgi getirmek.

```sql satir=6
SELECT g.gonderi_id, g.durum,
       (SELECT MAX(h.zaman)
        FROM   hareket h
        WHERE  h.gonderi_id = g.gonderi_id) AS son_hareket,
       (SELECT SUM(o.tutar)
        FROM   odeme o
        WHERE  o.gonderi_id = g.gonderi_id) AS odenen
FROM   gonderi g
WHERE  g.gonderi_id >= 1050
ORDER  BY g.gonderi_id;
```

Buradaki iki alt sorgu `LEFT JOIN` gibi davranır: bir şey bulamazsa `NULL` verir, satırı atmaz. Birden çok değer dönerse "more than one row returned by a subquery" hatası alırsın; `MAX`, `SUM` gibi bir hesap bunu önler.

## En son kaydı bulmak

"Her kargonun **son** hareketi" klasik bir sorudur. Bağlı alt sorguyla: o kargonun en büyük zamanına eşit olan hareketi al.

```sql satir=6
SELECT h.gonderi_id, h.islem, h.zaman
FROM   hareket h
WHERE  h.zaman = (SELECT MAX(x.zaman)
                  FROM   hareket x
                  WHERE  x.gonderi_id = h.gonderi_id)
ORDER  BY h.gonderi_id DESC;
```

Aynı soruyu [[17|pencere fonksiyonlarıyla]] tabloyu tek sefer okuyarak ya da PostgreSQL'in `DISTINCT ON` kısaltmasıyla çözeceğiz. Ama bu yazılışı iş yerinde bolca göreceksin. "En son" yerine "**o tarihteki** son" istenirse içteki kutuya bir tarih koşulu eklenir: [[70|o tarihte geçerli kayıt]].

## Her satır için birkaç satır: LATERAL

`SELECT` satırındaki alt sorgu tek bir değer verir. "Her şubeden çıkan en pahalı **iki** kargo" gibi birkaç satır gerekiyorsa alt sorguyu `FROM`'a taşımak istersin. Ama `FROM`'daki bir sorgu, yanındaki tabloyu göremez:

```sql hata
SELECT s.ad, p.gonderi_id, p.ucret
FROM   sube s
CROSS  JOIN (SELECT g.gonderi_id, g.ucret
             FROM   gonderi g
             WHERE  g.cikis_sube_id = s.sube_id
             ORDER  BY g.ucret DESC, g.gonderi_id
             LIMIT  2) p;
```

`LATERAL` kelimesi "solundaki tabloyu görebilirsin" der. Artık parantezin içi her şube için bir kere çalışır:

```sql
SELECT s.ad, p.gonderi_id, p.ucret
FROM   sube s
CROSS  JOIN LATERAL (SELECT g.gonderi_id, g.ucret
                     FROM   gonderi g
                     WHERE  g.cikis_sube_id = s.sube_id
                     ORDER  BY g.ucret DESC, g.gonderi_id
                     LIMIT  2) p
ORDER  BY s.sube_id, p.ucret DESC;
```

Kargosu olmayan şubeler (genel müdürlük gibi) sonuçta yok, çünkü parantezin içi onlara satır vermedi. Onlar da kalsın istersen `LEFT JOIN LATERAL (...) p ON TRUE` yaz, sütunları boş gelir. `LEFT JOIN` bir `ON` ister, bağlama işini parantezin içi zaten yaptığı için oraya `TRUE` yazılır. `INNER JOIN` ile `LEFT JOIN` arasındaki fark burada da aynen geçerli.

> [!bilgi] CROSS APPLY görürsen
> Oracle ve SQL Server sorgularında aynı iş `CROSS APPLY` ve `OUTER APPLY` diye yazılır. PostgreSQL bunları tanımaz: `CROSS APPLY` yerine `CROSS JOIN LATERAL`, `OUTER APPLY` yerine `LEFT JOIN LATERAL ... ON TRUE` yaz.

## Yazım hatası da bağlar

Bağlı alt sorguyu bilmeden de yazabilirsin. Şu soruya bak: "Kargosu iade edilmiş müşteriler kim?"

```tahmin
`gonderi` tablosunda `musteri_id` diye bir sütun **yok**, müşterinin numarası orada `gonderen_id` adını taşıyor. Tabloda 18 müşteri var. Bu sorgu ne verir?
~~~
SELECT COUNT(*)
FROM   musteri
WHERE  musteri_id IN (SELECT musteri_id
                      FROM   gonderi
                      WHERE  durum = 'IADE')
~~~
- `column "musteri_id" does not exist` hatası
- 0, çünkü içerideki sütun boş gelir
* 18, yani bütün müşteriler
kanit: SELECT COUNT(*) FROM musteri WHERE musteri_id IN (SELECT musteri_id FROM gonderi WHERE durum = 'IADE')
> PostgreSQL `musteri_id` adını önce içerideki tabloda arar, bulamayınca **dışarıya** bakar ve orada bulur. İçteki sorgu artık dıştaki satırın kendi numarasını döndürüyor, o da kendine hep eşit. Hata yok, uyarı yok.
```

Yanlışı ve doğrusu yan yana. Aradaki tek fark, içerideki sütunun hangi tablodan geldiğini söylemek:

```sql satir=3 ad="Yanlış: 18 müşterinin hepsi geldi, burada ilk üçü"
SELECT ad
FROM   musteri
WHERE  musteri_id IN (SELECT musteri_id
                      FROM   gonderi
                      WHERE  durum = 'IADE')
ORDER  BY musteri_id;
```

```sql ad="Doğru: iadesi olanlar"
SELECT m.ad
FROM   musteri m
WHERE  m.musteri_id IN (SELECT g.gonderen_id
                        FROM   gonderi g
                        WHERE  g.durum = 'IADE')
ORDER  BY m.musteri_id;
```

> [!dikkat] İç sorguda her sütunun önüne tablosunu yaz
> `g.musteri_id` yazsaydın PostgreSQL dışarıya bakamaz, `column g.musteri_id does not exist` ile hemen durdururdu. Bu alışkanlık en çok `DELETE` ve `UPDATE` yazarken işe yarar: aynı yazım hatası orada bütün tabloyu siler. Emin olmak için içteki sorguyu tek başına çalıştır. Hata veriyorsa ya bilerek bağlamışsındır ya da adı yanlış yazmışsındır.

## Hangisini seçmeli?

| İhtiyacın | Yaz |
|---|---|
| Karşı tabloda var mı? | `EXISTS` ya da `IN` |
| Karşı tabloda yok mu? | `NOT EXISTS` |
| Karşı tablodan sütun da lazım | `JOIN` ya da `LEFT JOIN` |
| Satırın yanına tek bir sayı | `SELECT` satırında alt sorgu ya da `LEFT JOIN` + `GROUP BY` |
| Her satır için birkaç satır | `CROSS JOIN LATERAL`, eşi olmayan da kalsın istersen `LEFT JOIN LATERAL ... ON TRUE` |

```alistirma 13.1 Kendi türünün ortalamasını geçenler
Ücreti, **aynı hizmetteki** kargoların ücret ortalamasından yüksek olan kargoların `gonderi_id`, `hizmet`, `ucret` değerlerini getir.
ipucu: Ortalama her hizmet için ayrı bir sayı. İç sorgu, dıştaki kargonun hizmetini bilmeli.
ipucu: İçteki tabloya başka bir takma ad ver ve dışa bağla: `WHERE x.hizmet = g.hizmet`.
cozum:
SELECT g.gonderi_id, g.hizmet, g.ucret
FROM   gonderi g
WHERE  g.ucret > (SELECT AVG(x.ucret)
                  FROM   gonderi x
                  WHERE  x.hizmet = g.hizmet);
ek:
UPDATE gonderi SET ucret = 100 WHERE hizmet = 'AYNI_GUN'
yanlis: Bütün kargoların ortalamasıyla karşılaştırmışsın. İç sorguyu dıştaki satıra bağla: x.hizmet = g.hizmet. Takma ad koymadan hizmet = hizmet yazarsan iki taraf da içteki tabloyu gösterir ve koşul hep doğru olur.
SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g WHERE g.ucret > (SELECT AVG(x.ucret) FROM gonderi x)
yanlis: Ortalamaya **eşit** olanlar da gelmiş. Bütün kargoları aynı ücretli olan bir hizmette hiçbiri ortalamayı geçmez: `>` yaz.
SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g WHERE g.ucret >= (SELECT AVG(x.ucret) FROM gonderi x WHERE x.hizmet = g.hizmet)
dogru: Ortalamaları ayrı bir kutuda hesaplayıp birleştirmek de olur.
SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g JOIN (SELECT hizmet, AVG(ucret) AS ort FROM gonderi GROUP BY hizmet) o ON o.hizmet = g.hizmet WHERE g.ucret > o.ort
```

```alistirma 13.2 Aynı gün hizmeti almış müşteriler
En az bir kere `AYNI_GUN` hizmetiyle kargo göndermiş müşterilerin `ad` ve `tip` değerlerini `EXISTS` kullanarak getir.
sart: EXISTS => Bu soruyu EXISTS ile çözmen isteniyor.
ipucu: Her müşteri için sor: bu müşterinin aynı gün hizmetiyle gitmiş bir kargosu var mı?
ipucu: İçteki sorguda iki koşul olacak: dıştaki müşteriye bağlayan `g.gonderen_id = m.musteri_id` ve hizmet.
cozum:
SELECT m.ad, m.tip
FROM   musteri m
WHERE  EXISTS (SELECT 1
               FROM   gonderi g
               WHERE  g.gonderen_id = m.musteri_id
               AND    g.hizmet = 'AYNI_GUN');
yanlis: Bütün müşteriler gelmiş. İçteki sorguyu dıştaki müşteriye bağlamayı unutmuşsun: g.gonderen_id = m.musteri_id.
SELECT m.ad, m.tip FROM musteri m WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.hizmet = 'AYNI_GUN')
```

```alistirma 13.3 Sorunsuz şubeler
Çıkış yaptığı kargolardan **hiçbirine** şikâyet gelmemiş şubelerin adını getir. Hiç kargo çıkarmamış şubeler de sayılsın.
ipucu: Şube şikâyeti doğrudan bilmez, arada kargo var. "Hiçbirine" sözü sana `NOT EXISTS` desin.
ipucu: İçeride `gonderi g JOIN sikayet k ON k.gonderi_id = g.gonderi_id`, dışa bağlayan koşul `g.cikis_sube_id = s.sube_id`.
cozum:
SELECT s.ad
FROM   sube s
WHERE  NOT EXISTS (SELECT 1
                   FROM   gonderi g
                   JOIN   sikayet k ON k.gonderi_id = g.gonderi_id
                   WHERE  g.cikis_sube_id = s.sube_id);
yanlis: Şikâyeti olan şubeler de gelmiş. "En az bir şikâyetsiz kargosu var" ile "hiç şikâyeti yok" aynı şey değil.
SELECT s.ad FROM sube s WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.cikis_sube_id = s.sube_id AND g.gonderi_id NOT IN (SELECT gonderi_id FROM sikayet))
yanlis: Hiç kargo çıkarmamış şubeler eksik kalmış. Onlar da şikâyetsiz sayılıyor. `JOIN` yerine `NOT EXISTS` ile sor.
SELECT s.ad FROM sube s JOIN gonderi g ON g.cikis_sube_id = s.sube_id LEFT JOIN sikayet k ON k.gonderi_id = g.gonderi_id GROUP BY s.ad HAVING COUNT(k.sikayet_id) = 0
dogru: NOT IN de olur, çünkü çıkış şubesi hiç boş kalmaz.
SELECT ad FROM sube WHERE sube_id NOT IN (SELECT g.cikis_sube_id FROM gonderi g JOIN sikayet k ON k.gonderi_id = g.gonderi_id)
```

```alistirma 13.4 Eksik ödemeler
Ödenen toplamı ücretinden az olan kargoların `gonderi_id`, `ucret` ve `odenen` değerlerini getir. Hiç ödemesi olmayanlar da listeye girsin ve `odenen` 0 görünsün.
ipucu: Ödenen toplam, kargo başına hesaplanan bağlı bir alt sorgu. Hiç ödeme yoksa boş döner, onu sıfıra çevirmeden karşılaştırma tutmaz.
ipucu: `COALESCE((SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), 0)` hem `SELECT` hem `WHERE` içinde gerekir.
cozum:
SELECT g.gonderi_id, g.ucret,
       COALESCE((SELECT SUM(o.tutar)
            FROM   odeme o
            WHERE  o.gonderi_id = g.gonderi_id), 0) AS odenen
FROM   gonderi g
WHERE  g.ucret > COALESCE((SELECT SUM(o.tutar)
                      FROM   odeme o
                      WHERE  o.gonderi_id = g.gonderi_id), 0);
ek:
gonderi ucret=300
odeme gonderi_id=9501 tutar=100
odeme gonderi_id=9501 tutar=100
gonderi ucret=300
odeme gonderi_id=9502 tutar=300
yanlis: Hiç ödemesi olmayanlar eksik. SUM boş dönünce karşılaştırma tutmaz, WHERE içindekini de COALESCE ile sar.
SELECT g.gonderi_id, g.ucret, COALESCE((SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), 0) AS odenen FROM gonderi g WHERE g.ucret > (SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id)
yanlis: Her ödemeyi tek başına karşılaştırmışsın. İki parçada tamamı ödenmiş kargo da eksik görünüyor. Önce topla.
SELECT g.gonderi_id, g.ucret, COALESCE(o.tutar, 0) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.ucret > COALESCE(o.tutar, 0)
dogru: LEFT JOIN ve HAVING ile de çözülür.
SELECT g.gonderi_id, g.ucret, COALESCE(SUM(o.tutar), 0) AS odenen FROM gonderi g LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY g.gonderi_id, g.ucret HAVING g.ucret > COALESCE(SUM(o.tutar), 0)
```

```alistirma 13.5 Kurye başına son teslimat
Her kuryenin en son teslim ettiği kargoyu getir: `kurye_id`, `gonderi_id`, `teslim_tarihi`.
ipucu: "En son" demek, aynı kuryenin teslim tarihlerinin en büyüğü demek. Her satır için kendi kuryesinin en büyüğünü sor.
ipucu: `WHERE g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi) FROM gonderi x WHERE ...)`. `MAX` boş tarihleri kendisi atlar.
cozum:
SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi
FROM   gonderi g
WHERE  g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi)
                          FROM   gonderi x
                          WHERE  x.kurye_id = g.kurye_id);
yanlis: Tek satır geldi. İçteki sorguyu kuryeye bağlamadığın için bütün tablonun son teslimatını bulmuş.
SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi FROM gonderi g WHERE g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi) FROM gonderi x)
```

```alistirma 13.6 Herkes mi gelmiş?
Aşağıdaki sorgu Nilüfer şubesinde (`sube_id` 5) çalışanların taşıdığı kargoları getirsin diye yazılmış. Hata vermiyor ama kuryesi olan **bütün** kargolar geliyor. Hatayı bul ve düzelt.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT gonderi_id, alici_ad
FROM   gonderi
WHERE  kurye_id IN (SELECT kurye_id
                    FROM   calisan
                    WHERE  sube_id = 5)
;
ipucu: İçteki `SELECT`'i seçip tek başına çalıştır. PostgreSQL'in bulamadığı sütun, dışarıdan alınan sütundur.
ipucu: `calisan` tablosunda çalışanın numarası `calisan_id` adını taşır.
cozum:
SELECT g.gonderi_id, g.alici_ad
FROM   gonderi g
WHERE  g.kurye_id IN (SELECT c.calisan_id
                      FROM   calisan c
                      WHERE  c.sube_id = 5);
aciklama: Takma adları yazdığın anda hata ortaya çıkardı: `c.kurye_id` diye bir sütun yok.
ek:
calisan calisan_id=951 sube_id=5
gonderi kurye_id=951
gonderi kurye_id=115
yanlis: Hâlâ kuryesi olan bütün kargolar geliyor. `calisan` tablosunda `kurye_id` yok, PostgreSQL onu dıştaki `gonderi` satırından alıyor. İçeride `calisan_id` seç.
SELECT gonderi_id, alici_ad FROM gonderi WHERE kurye_id IN (SELECT kurye_id FROM calisan WHERE sube_id = 5)
yanlis: Nilüfer'den **çıkan** kargoları almışsın. Soru, orada çalışanların taşıdıklarını istiyor.
SELECT gonderi_id, alici_ad FROM gonderi WHERE cikis_sube_id = 5
dogru: JOIN de aynı sonucu verir, çünkü her kargonun tek kuryesi var.
SELECT g.gonderi_id, g.alici_ad FROM gonderi g JOIN calisan c ON c.calisan_id = g.kurye_id WHERE c.sube_id = 5
```

```alistirma 13.7 Müşteri başına en pahalı iki kargo
Her müşterinin en pahalı iki kargosunu getir: `ad`, `gonderi_id`, `ucret`. Aynı ücrette iki kargo varsa numarası küçük olan önce gelsin. Hiç kargo göndermemiş müşteriler de listede kalsın, kargo sütunları boş olsun.
ipucu: Her müşteri için birkaç satır dönecek, yani alt sorgu `FROM`'da duracak ve müşteriyi görecek. Eşi olmayan da kalacak.
ipucu: `LEFT JOIN LATERAL (SELECT ... WHERE g.gonderen_id = m.musteri_id ORDER BY g.ucret DESC, g.gonderi_id LIMIT 2) p ON TRUE`
cozum:
SELECT m.ad, p.gonderi_id, p.ucret
FROM   musteri m
LEFT   JOIN LATERAL (SELECT g.gonderi_id, g.ucret
                     FROM   gonderi g
                     WHERE  g.gonderen_id = m.musteri_id
                     ORDER  BY g.ucret DESC, g.gonderi_id
                     LIMIT  2) p ON TRUE;
yanlis: Kargo göndermemiş müşteriler kaybolmuş. `CROSS JOIN LATERAL` onları atar, `LEFT JOIN LATERAL ... ON TRUE` yaz.
SELECT m.ad, p.gonderi_id, p.ucret FROM musteri m CROSS JOIN LATERAL (SELECT g.gonderi_id, g.ucret FROM gonderi g WHERE g.gonderen_id = m.musteri_id ORDER BY g.ucret DESC, g.gonderi_id FETCH FIRST 2 ROWS ONLY) p
yanlis: En **ucuz** iki kargo gelmiş. Sıralamaya `DESC` ekle.
SELECT m.ad, p.gonderi_id, p.ucret FROM musteri m LEFT JOIN LATERAL (SELECT g.gonderi_id, g.ucret FROM gonderi g WHERE g.gonderen_id = m.musteri_id ORDER BY g.ucret, g.gonderi_id LIMIT 2) p ON TRUE
dogru: `ROW_NUMBER` ile numaralayıp `LEFT JOIN` yapmak da aynı sonucu verir. Onu 17. bölümde göreceksin.
SELECT m.ad, p.gonderi_id, p.ucret FROM musteri m LEFT JOIN (SELECT gonderen_id, gonderi_id, ucret, ROW_NUMBER() OVER (PARTITION BY gonderen_id ORDER BY ucret DESC, gonderi_id) AS sira FROM gonderi) p ON p.gonderen_id = m.musteri_id AND p.sira <= 2
```
