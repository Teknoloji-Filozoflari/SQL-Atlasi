---
no: 12
ad: İç içe SELECT: önce içteki çalışır
kisim: 2
ozet: En içteki sorguyu bul, tek başına çalıştır, sonucunu yerine koy. İç içe sorguların çoğu bu üç hareketle okunur.
---
Bir sorgunun sonucu, başka bir sorguya malzeme olabilir. Bunun için içteki `SELECT`'i paranteze alıp dıştakinin içine yazarsın. İç içe sorgu karışık görünür ama okuma kuralı basittir: **en içteki parantezden başla, dışarı doğru ilerle.**

## Üç katlı bir sorguyu izle

Soru: "Geciktiği için şikâyet edilen kargoları hangi kuryeler taşıdı?" Şikâyetler `sikayet` tablosunda, kargoyu taşıyan `gonderi` tablosunda, kuryenin adı `calisan` tablosunda.

```sahne Geciktiği için şikâyet edilen kargoların kuryeleri
SELECT ad, soyad
FROM   calisan
WHERE  calisan_id IN (SELECT kurye_id
                      FROM   gonderi
                      WHERE  gonderi_id IN (SELECT gonderi_id
                                            FROM   sikayet
                                            WHERE  konu = 'Gecikme'))
=== En içteki SELECT çalışır
koli: 2
isik: WHERE  konu = 'Gecikme'
Dıştaki sorgular bekler. En içteki `sikayet` tablosuna bakar ve sadece konusu gecikme olan satırları tutar.
--- sikayet
SELECT CONCAT('g', gonderi_id) AS "_k", CASE WHEN konu = 'Gecikme' THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, konu FROM sikayet ORDER BY sikayet_id
=== Sonucu bir listedir
koli: 2
isik: SELECT gonderi_id
Elimizde artık dört kargo numarası var. Bu kutunun yerine `(1001, 1004, 1023, 1045)` yazılmış gibi düşün. İşi bitti.
--- İçteki sorgunun verdiği liste
SELECT CONCAT('g', gonderi_id) AS "_k", 'tut' AS "_t", gonderi_id FROM sikayet WHERE konu = 'Gecikme' ORDER BY gonderi_id
=== Ortadaki SELECT listeyi kullanır
koli: 1
isik: FROM   gonderi || WHERE  gonderi_id IN
Şimdi `gonderi` tablosundaki 60 kargoya tek tek sorulur: numaran listede var mı? Burada ilk birkaçı ile listedekiler görünüyor.
--- gonderi (60 satırdan 9'u)
SELECT CONCAT('g', gonderi_id) AS "_k", CASE WHEN gonderi_id IN (SELECT gonderi_id FROM sikayet WHERE konu = 'Gecikme') THEN 'tut' ELSE 'soluk' END AS "_t", gonderi_id, alici_ad, kurye_id FROM gonderi WHERE gonderi_id IN (1001,1002,1003,1004,1005,1022,1023,1044,1045) ORDER BY gonderi_id
=== Ortadaki de bir liste verir
koli: 1
isik: SELECT kurye_id
Bu sefer kurye numaraları. 112 üç kere geçiyor ama `IN` için fark etmez: listede olup olmadığına bakar, kaç kere olduğuna değil.
--- Ortadaki sorgunun verdiği liste
SELECT CONCAT('g', gonderi_id) AS "_k", 'tut' AS "_t", kurye_id FROM gonderi WHERE gonderi_id IN (SELECT gonderi_id FROM sikayet WHERE konu = 'Gecikme') ORDER BY gonderi_id
=== En dıştaki SELECT çalışır
koli: 0
isik: FROM   calisan || WHERE  calisan_id IN
Son iş dıştakinin: `calisan` tablosunda numarası listede olanları bulmak. Kuryeler arasında iki kişi tutuyor.
--- calisan (kuryeler)
SELECT CONCAT('c', calisan_id) AS "_k", CASE WHEN calisan_id IN (112, 118) THEN 'tut' ELSE 'soluk' END AS "_t", calisan_id, ad, soyad FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== Sonuç
koli: 0
isik: SELECT ad, soyad
Üç kat, üç küçük soru: hangi kargolar şikâyet edildi, onları kim taşıdı, o kişilerin adı ne.
--- Sonuç
SELECT CONCAT('c', calisan_id) AS "_k", ad, soyad FROM calisan WHERE calisan_id IN (112, 118) ORDER BY calisan_id
```

> [!bilgi] DBeaver'da aynı şeyi yap
> Karışık bir sorguda en içteki `SELECT`'i **farenle seç** ve Ctrl+Enter'a bas. DBeaver yalnızca seçtiğin kısmı çalıştırır. Sonucu gör, sonra bir dış kutuyu seçip yine çalıştır. İş yerinde uzun bir sorguyu anlamanın en hızlı yolu budur.

## İçteki sorgu üç şeyden birini verir

Dıştakinin onu nasıl kullanabileceği, içtekinin ne döndürdüğüne bağlı.

| İçteki ne döndürür | Nerede kullanılır | Örnek |
|---|---|---|
| Tek değer | `=`, `>`, `<` yanında ya da `SELECT` satırında | `maas > (SELECT AVG(maas) ...)` |
| Liste (tek sütun, çok satır) | `IN`, `NOT IN` yanında | `sube_id IN (SELECT sube_id ...)` |
| Tablo (birkaç sütun, çok satır) | `FROM` ya da `JOIN` içinde | `FROM (SELECT ... GROUP BY ...) t` |

### Tek değer

"Ortalamadan çok kazanan kuryeler" sorusunda önce ortalamayı bilmek gerekir. İçteki sorgu onu hesaplar, dıştaki onunla karşılaştırır.

```sql
SELECT ad, soyad, maas
FROM   calisan
WHERE  gorev = 'Kurye'
AND    maas > (SELECT AVG(maas)
               FROM   calisan
               WHERE  gorev = 'Kurye')
ORDER  BY maas DESC;
```

`=`, `>`, `<` tek bir değer bekler. İçteki birden çok satır döndürürse SQL Server durur:

```sql hata
SELECT ad, soyad
FROM   calisan
WHERE  sube_id = (SELECT sube_id
                  FROM   sube
                  WHERE  sehir = 'İstanbul');
```

İstanbul'da üç şube var, SQL Server hangisiyle karşılaştıracağını bilemez. Çözüm `=` yerine `IN` yazmak.

> [!is] "Subquery returned more than 1 value"
> Bu hata iş yerinde ansızın çıkar: sorgu aylarca çalışır, sonra veriye ikinci bir kayıt eklenir ve patlar. Görürsen `=` ya da `SELECT` satırındaki iç sorguyu bul, tek başına çalıştır ve kaç satır döndürdüğüne bak.

```tahmin
İçteki sorgu **hiç** satır döndürmezse ne olur? Mersin'de şube yok.
~~~
SELECT COUNT(*)
FROM   calisan
WHERE  sube_id = (SELECT sube_id FROM sube WHERE sehir = 'Mersin')
~~~
- Hata verir
* 0
- 26, koşul yok sayılır
kanit: SELECT COUNT(*) FROM calisan WHERE sube_id = (SELECT sube_id FROM sube WHERE sehir = 'Mersin')
> Boş sonuç `NULL` sayılır. `sube_id = NULL` hiçbir satırda tutmaz, hata da çıkmaz. Beklemediğin boş bir sonuç gördüğünde içteki sorgunun gerçekten satır döndürdüğünü kontrol et.
```

### Liste

`IN` ile kullanılır. İstanbul şubelerinde çalışanlar:

```sql
SELECT ad, soyad, gorev
FROM   calisan
WHERE  sube_id IN (SELECT sube_id
                   FROM   sube
                   WHERE  sehir = 'İstanbul')
ORDER  BY calisan_id;
```

### Tablo

İçteki sorguyu `FROM`'un yanına yazarsan sonucu geçici bir tablo gibi davranır. Ona bir ad verirsin (aşağıda `o`) ve sütunlarını normal bir tabloymuş gibi kullanırsın. Soru: "Kurye maaş ortalaması genel ortalamanın üstünde olan şubeler hangileri?"

```sahne Sorgunun sonucunu tablo gibi kullanmak
SELECT s.ad, o.ortalama
FROM   sube s
JOIN   (SELECT sube_id, CAST(AVG(maas) AS decimal(10,0)) AS ortalama
        FROM   calisan
        WHERE  gorev = 'Kurye'
        GROUP  BY sube_id) o ON o.sube_id = s.sube_id
WHERE  o.ortalama > (SELECT AVG(maas)
                     FROM   calisan
                     WHERE  gorev = 'Kurye')
=== Birinci kutu: şube başına ortalama
koli: 1
isik: WHERE  gorev = 'Kurye' #1 || GROUP  BY sube_id
Kuryeler alınır ve şubelerine göre gruplanır. Aynı renkteki satırlar aynı şubenin.
--- calisan (kuryeler)
SELECT CONCAT('c', calisan_id) AS "_k", CASE sube_id WHEN 4 THEN 'g1' WHEN 5 THEN 'g2' WHEN 6 THEN 'g3' WHEN 7 THEN 'g4' WHEN 8 THEN 'g5' WHEN 9 THEN 'g6' END AS "_t", sube_id, ad, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY sube_id, calisan_id
=== Kutunun adı o oldu
koli: 1
isik: SELECT sube_id, CAST(AVG(maas) AS decimal(10,0)) AS ortalama || ) o ON o.sube_id = s.sube_id
Altı satırlık küçük bir tablo çıktı. Parantezin sonundaki `o` onun adı. Dışarıdan sadece `o.sube_id` ve `o.ortalama` görünür, içerideki `maas` artık görünmez.
--- o
SELECT CONCAT('s', sube_id) AS "_k", CASE sube_id WHEN 4 THEN 'g1' WHEN 5 THEN 'g2' WHEN 6 THEN 'g3' WHEN 7 THEN 'g4' WHEN 8 THEN 'g5' WHEN 9 THEN 'g6' END AS "_t", sube_id, CAST(AVG(maas) AS decimal(10,0)) AS ortalama FROM calisan WHERE gorev = 'Kurye' GROUP BY sube_id ORDER BY sube_id
=== İkinci kutu: tek değer
koli: 2
isik: SELECT AVG(maas)
Bu kutu bütün kuryelerin ortalamasını tek sayı olarak verir.
--- İkinci kutunun sonucu
SELECT AVG(maas) FROM calisan WHERE gorev = 'Kurye'
=== Dıştaki birleştirir ve süzer
koli: 0
isik: FROM   sube s || WHERE  o.ortalama >
Şube adı `sube` tablosundan gelir. Sonra ortalaması 50850'yi geçmeyen satırlar elenir.
--- sube ile o yan yana
SELECT CONCAT('s', s.sube_id) AS "_k", CASE WHEN o.ortalama > 50850 THEN 'tut' ELSE 'sil' END AS "_t", s.ad, o.ortalama FROM sube s JOIN (SELECT sube_id, CAST(AVG(maas) AS decimal(10,0)) AS ortalama FROM calisan WHERE gorev = 'Kurye' GROUP BY sube_id) o ON o.sube_id = s.sube_id ORDER BY s.sube_id
=== Sonuç
koli: 0
isik: SELECT s.ad, o.ortalama
Üç şube kaldı.
--- Sonuç
SELECT CONCAT('s', s.sube_id) AS "_k", s.ad, o.ortalama FROM sube s JOIN (SELECT sube_id, CAST(AVG(maas) AS decimal(10,0)) AS ortalama FROM calisan WHERE gorev = 'Kurye' GROUP BY sube_id) o ON o.sube_id = s.sube_id WHERE o.ortalama > (SELECT AVG(maas) FROM calisan WHERE gorev = 'Kurye') ORDER BY s.sube_id
```

> [!dikkat] İç tablodan dışarı ne çıkar?
> Dıştaki sorgu, içtekinin yalnızca `SELECT` satırına yazdığı sütunları görür. İçeride `COUNT(*)` gibi bir hesap varsa ona `AS adet` diye ad ver; adı olmayan sütunu dışarıda çağıramazsın.

## SELECT satırında iç sorgu

Tek değer veren bir sorguyu sütun gibi de yazabilirsin. Her kuryenin maaşını genel ortalamanın yanında görmek için:

```sql satir=5
SELECT ad, maas,
       (SELECT CAST(AVG(maas) AS decimal(10,0)) FROM calisan WHERE gorev = 'Kurye') AS ortalama,
       maas - (SELECT CAST(AVG(maas) AS decimal(10,0)) FROM calisan WHERE gorev = 'Kurye') AS fark
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY fark DESC;
```

Aynı iç sorguyu iki kere yazmak hoş değil. [[14|WITH]] ve [[17|pencere fonksiyonları]] bunu temizler.

## En büyükten bir önceki

İçteki sorguyu bir kat daha indirerek "ikinci en yüksek maaş" gibi soruları çözebilirsin. En içteki en yüksek maaşı bulur, ortadaki ondan küçüklerin en büyüğünü:

```sql
SELECT ad, soyad, gorev, maas
FROM   calisan
WHERE  maas = (SELECT MAX(maas)
               FROM   calisan
               WHERE  maas < (SELECT MAX(maas) FROM calisan));
```

## ANY ve ALL: listeyle büyüklük karşılaştırmak

`IN`, "listedekilerden birine **eşit** mi?" diye sorar. Büyük mü, küçük mü diye sormak için `ANY` ve `ALL` var:

- `> ALL (liste)`: listedekilerin **hepsinden** büyük.
- `> ANY (liste)`: listedekilerin **en az birinden** büyük.

Bütün kuryelerden çok kazananlar:

```sql
SELECT ad, soyad, gorev, maas
FROM   calisan
WHERE  maas > ALL (SELECT maas
                   FROM   calisan
                   WHERE  gorev = 'Kurye')
ORDER  BY maas DESC;
```

"Hepsinden büyük" demek "en büyüğünden büyük" demektir, yani `maas > (SELECT MAX(maas) ...)` da aynı kişileri verir ve okuması daha kolaydır. Kendi sorgunda onu yaz, `ALL` ile `ANY`'yi başkasının sorgusunu okuyabilmek için bil. Eşitlikle yazılmış halleri de görürsün: `= ANY`, `IN` ile; `<> ALL`, `NOT IN` ile aynı şeydir.

```tahmin
İkisi bir yerde ayrılır: liste boşsa. Mersin'de şube yok, yani Mersin'de çalışan kimse de yok. Bu sorgu 26 çalışandan kaçını sayar?
~~~
SELECT COUNT(*)
FROM   calisan
WHERE  maas > ALL (SELECT c.maas
                   FROM   calisan c
                   JOIN   sube    s ON s.sube_id = c.sube_id
                   WHERE  s.sehir = 'Mersin')
~~~
- 0
* 26
- Hata verir
kanit: SELECT COUNT(*) FROM calisan WHERE maas > ALL (SELECT c.maas FROM calisan c JOIN sube s ON s.sube_id = c.sube_id WHERE s.sehir = 'Mersin')
> Boş listede itiraz edecek kimse yok, "hepsinden büyük" herkes için doğru sayılır. `MAX` ile yazsaydın boş listeden `NULL` gelir, sonuç 0 olurdu.
```

## Kendin okurken

1. En içteki parantezi bul. `SELECT` ile başlayan parantezler birer kutudur.
2. Seç, çalıştır, ne döndürdüğüne bak: tek değer mi, liste mi, tablo mu?
3. Kafanda kutunun yerine o sonucu koy.
4. Bir dıştakine geç ve aynısını yap.

İçteki sorgu dıştakinin bir sütununu kullanıyorsa (örneğin içeride `c.sube_id` görüyorsan ve `c` dışarıdaki tabloysa) bu yöntem işlemez, çünkü tek başına çalışmaz. O durum [[13|bir sonraki bölümün]] konusu. Tek başına çalıştırmanın bir faydası daha var: içerideki sütun adını yanlış yazdıysan hatayı yalnızca böyle görürsün. Onu da orada anlatıyoruz.

```alistirma 12.1 En yeni şube
Açılış tarihi en yeni olan şubenin `ad`, `sehir` ve `acilis` değerlerini getir. Tarihi elle yazma, sorgu bulsun.
yasak: '[^']*[0-9][^']*' => Tarihi elle yazmışsın. Yeni bir şube açıldığında sorgu eski şubeyi göstermeye devam eder. Tarihi iç sorguya buldur.
ipucu: Önce "en yeni tarih hangisi" diye soran küçük bir sorgu yaz, tek başına çalıştır. Sonra onu parantezle koşulun sağına koy.
ipucu: `WHERE acilis = (SELECT MAX(...) FROM sube)`
cozum:
SELECT ad, sehir, acilis
FROM   sube
WHERE  acilis = (SELECT MAX(acilis) FROM sube);
ek:
sube ad='Yepyeni' acilis='2026-03-26'
yanlis: En **eski** şube gelmiş. `MIN` değil `MAX`.
SELECT ad, sehir, acilis FROM sube WHERE acilis = (SELECT MIN(acilis) FROM sube)
yanlis: Tarihi elle yazmışsın. Yeni bir şube açıldığında sorgu eski şubeyi göstermeye devam eder. Tarihi iç sorguya buldur.
SELECT ad, sehir, acilis FROM sube WHERE acilis = '2026-03-23'
dogru: Sıralayıp ilkini almak da olur.
SELECT TOP (1) WITH TIES ad, sehir, acilis FROM sube ORDER BY acilis DESC
```

```alistirma 12.2 Ortalamadan pahalı kargolar
Ücreti, bütün kargoların ücret ortalamasından yüksek olan kargoların `takip_no`, `hizmet`, `ucret` değerlerini getir. Sadece `HIZLI` hizmetler gelsin ama ortalama **bütün** kargolar üzerinden hesaplansın.
ipucu: İki ayrı koşul var. Biri dıştaki sorguda hizmeti süzer, öbürü iç sorguyla karşılaştırır. İç sorgu hizmete karışmasın.
ipucu: `WHERE hizmet = 'HIZLI' AND ucret > (SELECT AVG(ucret) FROM ...)`
cozum:
SELECT takip_no, hizmet, ucret
FROM   gonderi
WHERE  hizmet = 'HIZLI'
AND    ucret > (SELECT AVG(ucret) FROM gonderi);
ek:
gonderi hizmet='HIZLI' ucret=5000
gonderi hizmet='HIZLI' ucret=150
yanlis: İç sorguda ortalamayı sadece HIZLI kargolardan almışsın. Soru bütün kargoların ortalamasını istiyor.
SELECT takip_no, hizmet, ucret FROM gonderi WHERE hizmet = 'HIZLI' AND ucret > (SELECT AVG(ucret) FROM gonderi WHERE hizmet = 'HIZLI')
yanlis: Hizmete göre süzmemişsin, diğer hizmetler de gelmiş.
SELECT takip_no, hizmet, ucret FROM gonderi WHERE ucret > (SELECT AVG(ucret) FROM gonderi)
yanlis: Ortalamayı elle yazmışsın. Yeni kargo gelince ortalama değişir, sorgu eski sayıyla karşılaştırır.
SELECT takip_no, hizmet, ucret FROM gonderi WHERE hizmet = 'HIZLI' AND ucret > 180
```

```alistirma 12.3 İç Anadolu'ya gidenler
Varış şubesi İç Anadolu bölgesinde olan kargoların `takip_no` ve `alici_ad` değerlerini getir. `JOIN` kullanma, iç içe `SELECT` ile çöz.
sart: \(\s*SELECT\s => Sonuç doğru ama bu soruda `JOIN` kullanmadan, iç içe `SELECT` ile çözmen isteniyor.
yasak: (^|\W)JOIN(\W|$) => Sonuç doğru ama bu soruda `JOIN` kullanmadan, iç içe `SELECT` ile çözmen isteniyor.
ipucu: Kargonun satırında varış şubesinin numarası var, bölgesi yok. Önce İç Anadolu'daki şubelerin numaralarını bulan küçük sorguyu yaz.
ipucu: Birden çok şube olduğu için `=` değil `IN`: `WHERE varis_sube_id IN (SELECT ...)`
cozum:
SELECT takip_no, alici_ad
FROM   gonderi
WHERE  varis_sube_id IN (SELECT sube_id
                         FROM   sube
                         WHERE  bolge = 'İç Anadolu');
ek:
gonderi varis_sube_id=91
gonderi varis_sube_id=6
yanlis: Varış yerine çıkış şubesine bakmışsın.
SELECT takip_no, alici_ad FROM gonderi WHERE cikis_sube_id IN (SELECT sube_id FROM sube WHERE bolge = 'İç Anadolu')
yanlis: Sonuç doğru ama bu soruda `JOIN` kullanmadan, iç içe `SELECT` ile çözmen isteniyor.
SELECT g.takip_no, g.alici_ad FROM gonderi g JOIN sube s ON s.sube_id = g.varis_sube_id WHERE s.bolge = 'İç Anadolu'
yanlis: Şube numaralarını elle yazmışsın. İç Anadolu'da yeni bir şube açılınca onun kargoları listeye girmez.
SELECT takip_no, alici_ad FROM gonderi WHERE varis_sube_id IN (SELECT sube_id FROM sube WHERE sube_id IN (3, 6, 10))
dogru: EXISTS da bir iç içe SELECT'tir.
SELECT takip_no, alici_ad FROM gonderi g WHERE EXISTS (SELECT 1 FROM sube s WHERE s.sube_id = g.varis_sube_id AND s.bolge = 'İç Anadolu')
```

```alistirma 12.4 Havaleyle ödeyen müşteriler
Kargosu için en az bir kere havaleyle (`HAVALE`) ödeme yapılmış müşterilerin adını getir. Her müşteri bir kere görünsün.
Yol: `odeme` tablosu ödeme yöntemini ve kargo numarasını, `gonderi` tablosu göndereni (`gonderen_id`), `musteri` tablosu adı bilir.
ipucu: Bölümün ilk örneğiyle aynı yapı, üç kat. En içte havaleyle ödenen kargoların numaraları olsun, ortada onları gönderenler, dışta adları.
ipucu: `WHERE musteri_id IN (SELECT gonderen_id FROM gonderi WHERE gonderi_id IN (SELECT ... FROM odeme WHERE ...))`
cozum:
SELECT ad
FROM   musteri
WHERE  musteri_id IN (SELECT gonderen_id
                      FROM   gonderi
                      WHERE  gonderi_id IN (SELECT gonderi_id
                                            FROM   odeme
                                            WHERE  yontem = 'HAVALE'));
ek:
gonderi gonderen_id=9
odeme gonderi_id=9501 yontem='HAVALE'
odeme gonderi_id=9501 yontem='HAVALE'
yanlis: Bazı müşteriler birden çok kez gelmiş. JOIN satırları çoğaltır; IN kullanırsan her müşteri bir kere sorulur.
SELECT m.ad FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.yontem = 'HAVALE'
yanlis: `DISTINCT ad` aynı adı taşıyan iki ayrı müşteriyi tek satıra indirir. Tekrarı en sonda silmek yerine hiç doğurma: `IN` ile her müşteriyi bir kere sor.
SELECT DISTINCT m.ad FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.yontem = 'HAVALE'
dogru: Müşteri numarasıyla gruplarsan JOIN ile de doğru olur.
SELECT m.ad FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE o.yontem = 'HAVALE' GROUP BY m.musteri_id, m.ad
```

```alistirma 12.5 En yoğun şube
En çok kargo çıkaran şubenin adını ve kargo sayısını (`adet`) getir. `TOP` ve `FETCH` kullanmadan çöz.
yasak: FETCH\s+(FIRST|NEXT)|(^|\W)TOP(\W|$) => Sonuç doğru ama bu soruda `TOP` ve `FETCH` kullanmadan çözmen isteniyor.
ipucu: Önce şube başına sayıları veren bir iç tablo yap. Sonra sayısı, o sayıların en büyüğüne eşit olan satırı tut.
ipucu: Sayıların en büyüğü tek başına bir iç sorgudur: `SELECT MAX(x.adet) FROM (SELECT COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) x`. Bunu `t.adet = (...)` diye kullan.
cozum:
SELECT s.ad, t.adet
FROM   sube s
JOIN   (SELECT cikis_sube_id, COUNT(*) AS adet
        FROM   gonderi
        GROUP  BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id
WHERE  t.adet = (SELECT MAX(x.adet)
                 FROM   (SELECT COUNT(*) AS adet
                         FROM   gonderi
                         GROUP  BY cikis_sube_id) x);
aciklama: `MAX(COUNT(*))` diye kısaltamazsın: SQL Server bir özet fonksiyonunun içine bir başkasını almaz ("Cannot perform an aggregate function on an expression containing an aggregate or a subquery"). Önce şube başına say, sonra o küçük tablonun en büyüğünü al.
yanlis: Bütün şubeler gelmiş. Dıştaki sorguda en büyük sayıya eşit olanı seçen koşul eksik.
SELECT s.ad, t.adet FROM sube s JOIN (SELECT cikis_sube_id, COUNT(*) AS adet FROM gonderi GROUP BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id
yanlis: Sonuç doğru ama bu soruda `TOP` ve `FETCH` kullanmadan çözmen isteniyor.
SELECT TOP (1) WITH TIES s.ad, COUNT(*) AS adet FROM sube s JOIN gonderi g ON g.cikis_sube_id = s.sube_id GROUP BY s.sube_id, s.ad ORDER BY adet DESC
dogru: `HAVING` ve `ALL` ile de çözülür.
SELECT s.ad, COUNT(*) AS adet FROM sube s JOIN gonderi g ON g.cikis_sube_id = s.sube_id GROUP BY s.sube_id, s.ad HAVING COUNT(*) >= ALL (SELECT COUNT(*) FROM gonderi GROUP BY cikis_sube_id)
```
