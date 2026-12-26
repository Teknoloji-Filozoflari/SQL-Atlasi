---
no: 9
ad: GROUP BY ve HAVING
kisim: 2
ozet: Satırları kovalara ayır, her kovadan tek satır çıkar. WHERE kovadan önce, HAVING kovadan sonra eler.
---
"Kaç kargo var?" sorusu tek sayı ister. "**Her şubeden** kaç kargo çıkmış?" sorusu şube başına bir sayı ister. Cümlede "her", "başına", "göre" duyduğunda aklına `GROUP BY` gelsin: satırları kovalara ayırır, her kovadan **tek satır** çıkarır.

```sahne Şube başına teslim edilen kargo ve ciro
SELECT   cikis_sube_id,
         COUNT(*)    AS teslim,
         SUM(ucret)  AS ciro
FROM     gonderi
WHERE    durum = 'TESLIM'
GROUP BY cikis_sube_id
HAVING   COUNT(*) >= 10
ORDER BY ciro DESC
=== FROM: bütün satırlar
isik: FROM     gonderi
60 kargodan ilk on beşine bakalım.
--- gonderi (ilk 15)
SELECT gonderi_id AS "_k", gonderi_id, cikis_sube_id, durum, ucret FROM gonderi WHERE gonderi_id <= 1015 ORDER BY gonderi_id
=== WHERE: kovalara girmeden önce ele
isik: WHERE    durum = 'TESLIM'
Teslim edilmemişler daha kovaya girmeden atılır.
--- gonderi (ilk 15)
SELECT gonderi_id AS "_k", CASE WHEN durum = 'TESLIM' THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, cikis_sube_id, durum, ucret FROM gonderi WHERE gonderi_id <= 1015 ORDER BY gonderi_id
=== GROUP BY: aynı şube aynı kovaya
isik: GROUP BY cikis_sube_id
Aynı renktekiler aynı kovada. Satırlar yan yana geldi ama henüz birleşmedi.
--- Kovalar (ilk 15 içinden)
SELECT gonderi_id AS "_k", CONCAT('g', (DENSE_RANK() OVER (ORDER BY cikis_sube_id))) AS "_t", gonderi_id, cikis_sube_id, ucret FROM gonderi WHERE gonderi_id <= 1015 AND durum = 'TESLIM' ORDER BY cikis_sube_id, gonderi_id
=== Her kova tek satıra iner
isik: COUNT(*)    AS teslim || SUM(ucret)  AS ciro
Artık tek tek kargolar yok. Kovadaki satırlar sayılır ve ücretleri toplanır. Bu tablo 60 kargonun tamamıyla hesaplandı.
--- Kova başına bir satır
SELECT CONCAT('s', cikis_sube_id) AS "_k", CONCAT('g', (DENSE_RANK() OVER (ORDER BY cikis_sube_id))) AS "_t", cikis_sube_id, COUNT(*) AS teslim, SUM(ucret) AS ciro FROM gonderi WHERE durum = 'TESLIM' GROUP BY cikis_sube_id ORDER BY cikis_sube_id
=== HAVING: kovaları ele
isik: HAVING   COUNT(*) >= 10
`HAVING` kovalara bakar: içinde ondan az kargo olan kovalar gider. Bunu `WHERE` ile yapamazdın, çünkü `WHERE` çalışırken kovalar daha yoktu.
--- Kova başına bir satır
SELECT CONCAT('s', cikis_sube_id) AS "_k", CASE WHEN COUNT(*) >= 10 THEN 'tut' ELSE 'sil' END AS "_t", cikis_sube_id, COUNT(*) AS teslim, SUM(ucret) AS ciro FROM gonderi WHERE durum = 'TESLIM' GROUP BY cikis_sube_id ORDER BY cikis_sube_id
=== ORDER BY: en son sıra
isik: ORDER BY ciro DESC
Kalan iki kova cirosu büyük olandan başlayarak dizilir. `ciro` adı artık belli olduğu için burada kullanılabilir.
--- Sonuç
SELECT CONCAT('s', cikis_sube_id) AS "_k", cikis_sube_id, COUNT(*) AS teslim, SUM(ucret) AS ciro FROM gonderi WHERE durum = 'TESLIM' GROUP BY cikis_sube_id HAVING COUNT(*) >= 10 ORDER BY ciro DESC
```

## Kovadan ne çıkarabilirsin?

| Fonksiyon | Kovadan ne çıkarır |
|---|---|
| `COUNT(*)` | Satır sayısı |
| `COUNT(sütun)` | O sütunu **dolu** olan satır sayısı |
| `COUNT(DISTINCT sütun)` | Kaç **farklı** değer var |
| `SUM`, `AVG` | Toplam, ortalama (boşları atlar) |
| `MIN`, `MAX` | En küçük, en büyük (tarih ve metinde de çalışır) |
| `GROUP_CONCAT(sütun)` | Değerleri virgülle yan yana yazar, [[19]]. bölümde |

```sql
SELECT hizmet,
       COUNT(*)                      AS kargo,
       COUNT(teslim_tarihi)          AS teslim,
       COUNT(DISTINCT gonderen_id)   AS musteri,
       ROUND(AVG(ucret), 2)          AS ort_ucret,
       MAX(desi)                     AS en_buyuk_desi
FROM   gonderi
GROUP  BY hizmet
ORDER  BY hizmet;
```

Hesapladığın her sütuna `AS` ile ad ver. Adsız da çalışır ama alıştırmalarda cevabını bir görünüme (`cevap`) kaydediyorsun ve adsız bırakırsan sütunun adı `COUNT(*)` olarak kalır. Sonra o sütunu çağırmak için her seferinde ters tırnak içinde `` `COUNT(*)` `` yazman gerekir.

## "not in GROUP BY clause": herkesin gördüğü hata

Kovadan tek satır çıkacaksa, `SELECT`'e yazdığın her şeyin kova için **tek bir değeri** olmalı. Şubenin 13 kargosunun 13 ayrı numarası var, MySQL hangisini göstersin?

```sql hata
SELECT cikis_sube_id, gonderi_id, COUNT(*) AS adet
FROM   gonderi
GROUP  BY cikis_sube_id;
```

Kural: `SELECT`'te bir sütun ya `GROUP BY`'da yazılıdır ya da `COUNT`, `SUM`, `MAX` gibi bir fonksiyonun içindedir. Hatayı görünce kendine sor: "Bu sütunu **gruplamak** mı istiyorum, **özetlemek** mi?" Hata gitsin diye sütunu `GROUP BY`'a eklemek kovaları küçültür ve sonucu değiştirir.

> [!dikkat] Bazı sunucularda bu hata çıkmaz
> Kuralı `only_full_group_by` adında bir ayar denetler. Eski sunucularda ve onu kapatan uygulamalarda MySQL hata vermez, kovadan **rastgele bir satırın** değerini gösterir. Ayarı `SELECT @@sql_mode` listesinde görürsün. Kapalıysa bu kontrolü sen yapmak zorundasın.

```sql satir=5 ad="İki sütuna göre: şube ve hizmet başına"
SELECT cikis_sube_id, hizmet, COUNT(*) AS adet
FROM   gonderi
GROUP  BY cikis_sube_id, hizmet
ORDER  BY cikis_sube_id, hizmet;
```

MySQL'in bir kolaylığı var: bir tablonun **birincil anahtarına** göre gruplarsan o tablonun öbür sütunlarını `GROUP BY`'a yazman gerekmez. Anahtar satırı tek başına belirler, yani kovanın içinde o sütunların zaten tek değeri vardır. [[10]]. bölümü okuyunca şöyle sorgular yazacaksın:

```sql satir=4
SELECT s.sube_id, s.ad, s.sehir, COUNT(*) AS adet
FROM   sube s
JOIN   gonderi g ON g.cikis_sube_id = s.sube_id
GROUP  BY s.sube_id
ORDER  BY adet DESC, s.sube_id;
```

Çoğu başka veritabanı (Oracle, SQL Server) burada `ad` ve `sehir` için hata verir. Sorgunun başka yerde de çalışmasını istiyorsan hepsini yaz: `GROUP BY s.sube_id, s.ad, s.sehir`.

## Hesaba göre gruplamak

`GROUP BY`'a bir hesap da yazabilirsin. Aylık rapor bunun en bilinen örneğidir: her tarihi ayın ilk gününe çekersin, aynı aydakiler aynı kovaya düşer.

```sql
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m-01')  AS ay,
       COUNT(*)                   AS kargo,
       SUM(ucret)                 AS ciro
FROM   gonderi
GROUP  BY DATE_FORMAT(kabul_tarihi, '%Y-%m-01')
ORDER  BY ay;
```

`GROUP BY`, `SELECT`'ten önce çalışır ama MySQL burada takma ada izin verir: `GROUP BY ay` da aynı sonucu verir. Bir tuzağı var: tabloda aynı adda bir sütun varsa takma ad değil **o sütun** kullanılır. MySQL takma adı `HAVING` içinde de kabul eder (`HAVING ciro > 3000`), çoğu veritabanı etmez. `WHERE` içinde hiçbirinde olmaz, hesabı yeniden yazarsın.

## WHERE mi HAVING mi?

```tahmin
"Ücreti 200'den fazla olan kargolara bakınca, en az 3 böyle kargosu olan şubeler" sorusunda hangi koşul nereye?
- İkisi de `HAVING` içine
* `ucret > 200` `WHERE`'e, `COUNT(*) >= 3` `HAVING`'e
- `COUNT(*) >= 3` `WHERE`'e, `ucret > 200` `HAVING`'e
> Tek bir kargoya bakarak karar verebiliyorsan `WHERE`. Kovanın tamamını görmen gerekiyorsa `HAVING`.
```

`WHERE COUNT(*) >= 3` yazarsan MySQL durdurur:

```sql hata
SELECT cikis_sube_id, COUNT(*) AS adet
FROM   gonderi
WHERE  COUNT(*) >= 3
GROUP  BY cikis_sube_id;
```

> [!is] Hiç satır yoksa
> `GROUP BY` **olmayan** bir `COUNT` ya da `SUM` her zaman tek satır verir, koşula uyan satır yoksa da: `COUNT` 0, `SUM` boş döner. `GROUP BY` varsa olmayan kova hiç görünmez. "Mart'ta hiç kargosu olmayan şube" raporunda şube bu yüzden listede yoktur. Çözümü [[11]]. bölümde: `LEFT JOIN`.

## Bir kovada koşullu saymak

"Şube başına teslim ve iade sayısını **yan yana** göster" derken `CASE` ile `COUNT`'u birleştirirsin. [[8]]. bölümde ayrıntısı var:

```sql satir=5
SELECT cikis_sube_id,
       COUNT(*)                                      AS toplam,
       COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END)  AS teslim,
       COUNT(CASE WHEN durum = 'IADE'   THEN 1 END)  AS iade
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

```alistirma 9.1 Şehir başına müşteri
Her şehir için müşteri sayısını getir: `sehir`, `adet`.
ipucu: Cümledeki "her şehir" sana kovayı söylüyor. Kovadaki satırları say.
ipucu: `COUNT(*)` say, `GROUP BY sehir` ile grupla.
cozum:
SELECT sehir, COUNT(*) AS adet
FROM   musteri
GROUP  BY sehir;
yanlis: Bu telefonu dolu olanları sayar. `COUNT(*)` satırların hepsini sayar.
SELECT sehir, COUNT(telefon) AS adet FROM musteri GROUP BY sehir
yanlis: Şehirler tekrar etmiş, çünkü tipe göre de gruplamışsın. Kova yalnızca şehir olmalı.
SELECT sehir, COUNT(*) AS adet FROM musteri GROUP BY sehir, tip
```

```alistirma 9.2 Çok kargo taşıyan kuryeler
En az 6 kargo **teslim etmiş** kuryelerin `kurye_id` değerini ve teslim sayısını (`teslim`) getir.
ipucu: Teslim edilmiş olması tek kargoya bakarak bilinir, "en az 6" ise ancak kovanın tamamına bakınca. Biri `WHERE`, biri `HAVING`.
ipucu: `WHERE durum = 'TESLIM' GROUP BY kurye_id HAVING COUNT(*) >= ...`
cozum:
SELECT kurye_id, COUNT(*) AS teslim
FROM   gonderi
WHERE  durum = 'TESLIM'
GROUP  BY kurye_id
HAVING COUNT(*) >= 6;
yanlis: Teslim edilmemiş kargolar da sayılmış. `WHERE durum = 'TESLIM'` eksik.
SELECT kurye_id, COUNT(*) AS teslim FROM gonderi WHERE kurye_id IS NOT NULL GROUP BY kurye_id HAVING COUNT(*) >= 6
yanlis: 6'dan **fazla** aramışsın, tam 6 olanlar da olmalı.
SELECT kurye_id, COUNT(*) AS teslim FROM gonderi WHERE durum = 'TESLIM' GROUP BY kurye_id HAVING COUNT(*) > 6
```

```alistirma 9.3 Ödeme yöntemleri
Her ödeme yöntemi için ödeme sayısını (`adet`), toplam tutarı (`toplam`) ve en son ödeme tarihini (`son_odeme`) getir.
ipucu: Üç sütun için üç ayrı fonksiyon. En son tarih, tarihlerin en büyüğüdür.
ipucu: `COUNT(*)`, `SUM(tutar)`, `MAX(odeme_tarihi)`, hepsi `GROUP BY yontem` ile.
cozum:
SELECT yontem,
       COUNT(*)           AS adet,
       SUM(tutar)         AS toplam,
       MAX(odeme_tarihi)  AS son_odeme
FROM   odeme
GROUP  BY yontem;
yanlis: En eski tarih gelmiş, `MIN` yerine `MAX` gerekiyor.
SELECT yontem, COUNT(*) AS adet, SUM(tutar) AS toplam, MIN(odeme_tarihi) AS son_odeme FROM odeme GROUP BY yontem
yanlis: Farklı tutarları saymışsın, aynı tutarlı ödemeler tek sayılıyor. Bütün satırları say.
SELECT yontem, COUNT(DISTINCT tutar) AS adet, SUM(tutar) AS toplam, MAX(odeme_tarihi) AS son_odeme FROM odeme GROUP BY yontem
```

```alistirma 9.4 Birden çok kere ödenmiş
İki ya da daha çok ödeme kaydı olan kargoların `gonderi_id`, ödeme sayısı (`adet`) ve toplam ödenen (`odenen`) değerlerini getir.
ipucu: Kargo başına bir kova kur, sonra kovanın içinde kaç ödeme olduğuna bak.
ipucu: `GROUP BY gonderi_id` ve en sonda kovayı eleyen `HAVING COUNT(*) ...`
cozum:
SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen
FROM   odeme
GROUP  BY gonderi_id
HAVING COUNT(*) >= 2;
ek:
odeme gonderi_id=1001 tutar=1
odeme gonderi_id=1001 tutar=1
odeme gonderi_id=1001 tutar=1
yanlis: Tek ödemesi olanlar da gelmiş. Kovaları elemek için `HAVING COUNT(*) >= 2` ekle.
SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id
yanlis: Ödeme yöntemine göre de gruplamışsın. Biri kartla, biri havaleyle ödenen kargo iki ayrı kovaya düşüyor ve elenip gidiyor.
SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id, yontem HAVING COUNT(*) >= 2
yanlis: Tam iki ödemesi olanları almışsın, üç kere ödenen de sayılmalı.
SELECT gonderi_id, COUNT(*) AS adet, SUM(tutar) AS odenen FROM odeme GROUP BY gonderi_id HAVING COUNT(*) = 2
```

```alistirma 9.5 Ay ve hizmet
2026'nın her ayı ve her hizmet için kabul edilen kargo sayısını getir. Başka yılların kargoları karışmasın. Ay, ayın ilk günü olarak görünsün. Sütunlar: `ay`, `hizmet`, `adet`.
ipucu: Kova iki sütunlu: ay ve hizmet. Yıl koşulu tek kargoya bakarak bilinir, `WHERE`'e yaz.
ipucu: `DATE_FORMAT(kabul_tarihi, '%Y-%m-01')` hem `SELECT`'te hem `GROUP BY`'da olacak.
cozum:
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, hizmet, COUNT(*) AS adet
FROM   gonderi
WHERE  kabul_tarihi >= DATE '2026-01-01'
AND    kabul_tarihi <  DATE '2027-01-01'
GROUP  BY DATE_FORMAT(kabul_tarihi, '%Y-%m-01'), hizmet;
ek:
gonderi kabul_tarihi=TIMESTAMP '2027-01-01 00:00:00'
gonderi kabul_tarihi=TIMESTAMP '2026-12-31 23:59:59'
gonderi kabul_tarihi=TIMESTAMP '2026-01-01 00:00:00'
yanlis: Gün gün gruplanmış, çünkü `kabul_tarihi` her satırda farklı. Aya indirmek için `DATE_FORMAT(..., '%Y-%m-01')` ile grupla.
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, hizmet, COUNT(*) AS adet FROM gonderi GROUP BY kabul_tarihi, hizmet
yanlis: Yıl koşulu yok. Tabloda şimdi yalnızca 2026 var ama geçen yılın kargoları gelince rapora onlar da girer.
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, hizmet, COUNT(*) AS adet FROM gonderi GROUP BY DATE_FORMAT(kabul_tarihi, '%Y-%m-01'), hizmet
dogru: Ayı yazı değil tarih olarak vermek de doğru.
SELECT CAST(DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS DATE) AS ay, hizmet, COUNT(*) AS adet FROM gonderi WHERE YEAR(kabul_tarihi) = 2026 GROUP BY ay, hizmet
dogru: Yılı EXTRACT ile süzmek de doğru.
SELECT DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, hizmet, COUNT(*) AS adet FROM gonderi WHERE EXTRACT(YEAR FROM kabul_tarihi) = 2026 GROUP BY DATE_FORMAT(kabul_tarihi, '%Y-%m-01'), hizmet
```
