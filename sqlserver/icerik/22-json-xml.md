---
no: 22
ad: JSON ve XML
kisim: 3
ozet: Web'den gelen belgeyi tabloya, tabloyu belgeye çevirmek.
---
Bir web sitesi ya da telefon uygulaması veriyi tablo olarak değil **belge** olarak gönderir. Bugünün belgesi JSON, on beş yıl öncesininki XML. SQL Server ikisini de saklar, içini okur ve üretir.

Diyelim ki Leylek Kargo'ya internetten sipariş geliyor. Gelen belgeyi olduğu gibi saklayalım:

```sql
CREATE TABLE web_siparis (
  siparis_id int PRIMARY KEY,
  belge      json
);
```

```sql
INSERT INTO web_siparis VALUES
  (1, N'{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false,
             "paketler": [{"desi": 4, "hizmet": "HIZLI"},
                          {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, N'{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true,
             "not": "Kapıcıya bırakmayın",
             "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, N'{"musteri": "Toros Zeytin", "sehir": "Adana",
             "paketler": [{"desi": 25, "hizmet": "STANDART"},
                          {"desi": 25, "hizmet": "STANDART"},
                          {"desi": 6, "hizmet": "HIZLI"}]}');
```

`json` tipi {2025+} belgeyi parçalanmış halde saklar ve bozuk bir belgeyi içeri almaz. Daha eski sunucularda JSON düz metindir. Sütunu `nvarchar(max)` yapar, yanına da bozuk belgeyi reddeden kuralı kendin yazarsın: `CHECK (ISJSON(belge) = 1)`. Bu bölümdeki okuma fonksiyonları iki halde de aynıdır ve 2016'dan beri var.

## Belgenin içinden okumak

`JSON_VALUE` belgeden **tek değer** çeker, `JSON_QUERY` bir **parça** (liste ya da nesne) çeker:

```sql
SELECT siparis_id,
       JSON_VALUE(belge, '$.musteri')                  AS musteri,
       CAST(JSON_VALUE(belge, '$.paketler[0].desi') AS int) AS ilk_desi,
       JSON_VALUE(belge, '$.not')                      AS siparis_notu,
       JSON_QUERY(belge, '$.paketler')                 AS paketler
FROM   web_siparis
ORDER  BY siparis_id;
```

- `$` belgenin kendisi, `$.musteri` içindeki alan. Listede saymak **0'dan** başlar.
- `JSON_VALUE` hep **metin** verir. Hesap yapacaksan sayıya sen çevirirsin.
- Belgede olmayan alan hata vermez, `NULL` gelir.
- Alan adları büyük küçük harfe **bakar**: `$.Musteri` boş gelir.

"Belgede bu alan var mı?" sorusunun cevabını `JSON_PATH_EXISTS` 1 ya da 0 olarak verir {2022+}. "Şu değer geçiyor mu?" için de `JSON_CONTAINS` var {2025+}:

```sql
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri
FROM   web_siparis
WHERE  JSON_CONTAINS(belge, 'HIZLI', '$.paketler[*].hizmet') = 1
ORDER  BY siparis_id;
```

## OPENJSON: belgeyi satırlara açmak

Asıl güçlü olan bu. Belgenin içindeki listeyi, bildiğin satır ve sütunlara çevirir. Ondan sonrası düz SQL.

```sahne İki belge, beş satır
SELECT s.siparis_id,
       JSON_VALUE(s.belge, '$.musteri') AS musteri,
       p.desi, p.hizmet
FROM   web_siparis s
CROSS  APPLY OPENJSON(s.belge, '$.paketler')
       WITH (desi   int          '$.desi',
             hizmet nvarchar(10) '$.hizmet') p
WHERE  s.siparis_id <> 2
=== Tabloda belge başına bir satır var
isik: FROM   web_siparis s
Paketler belgenin içinde kapalı duruyor. Toplamlarını almak için dışarı çıkmaları gerek.
--- web_siparis
SELECT CONCAT('s', siparis_id) AS "_k", CONCAT('g', siparis_id) AS "_t", siparis_id, LEFT(CAST(belge AS nvarchar(max)), 50) AS belge FROM web_siparis WHERE siparis_id <> 2 ORDER BY siparis_id
=== Liste satır satır açılır
isik: CROSS  APPLY OPENJSON(s.belge, '$.paketler')
`OPENJSON` listedeki her eleman için **bir satır** verir. `WITH` yazmazsan üç sütunu vardır: `[key]` sıra numarası, `value` elemanın kendisi, `type` türü. [[13|CROSS APPLY]] onu her sipariş için ayrı çalıştırır.
--- WITH olmadan
SELECT CONCAT('s', s.siparis_id, '-', p.[key]) AS "_k", CONCAT('g', s.siparis_id) AS "_t", s.siparis_id, p.[key], p.value FROM web_siparis s CROSS APPLY OPENJSON(s.belge, '$.paketler') p WHERE s.siparis_id <> 2 ORDER BY s.siparis_id, CAST(p.[key] AS int)
=== WITH alanları sütun yapar
isik: WITH (desi   int          '$.desi', || hizmet nvarchar(10) '$.hizmet')
Her sütunun adını, tipini ve elemanın içindeki yerini yazarsın. Müşteri adı belgenin tepesinden geldiği için her pakette tekrar eder.
--- Sonuç
SELECT CONCAT('s', s.siparis_id, '-', p.[key]) AS "_k", CONCAT('g', s.siparis_id) AS "_t", s.siparis_id, JSON_VALUE(s.belge, '$.musteri') AS musteri, CAST(JSON_VALUE(p.value, '$.desi') AS int) AS desi, JSON_VALUE(p.value, '$.hizmet') AS hizmet FROM web_siparis s CROSS APPLY OPENJSON(s.belge, '$.paketler') p WHERE s.siparis_id <> 2 ORDER BY s.siparis_id, CAST(p.[key] AS int)
```

Artık tarife ile birleştirip fiyat bile çıkarabilirsin:

```sql
SELECT s.siparis_id, SUM(f.fiyat) AS tahmini_ucret
FROM   web_siparis s
CROSS  APPLY OPENJSON(s.belge, '$.paketler')
       WITH (desi int '$.desi', hizmet nvarchar(10) '$.hizmet') p
JOIN   tarife f ON  f.hizmet = p.hizmet
                AND p.desi BETWEEN f.desi_alt AND f.desi_ust
GROUP  BY s.siparis_id
ORDER  BY s.siparis_id;
```

`CROSS APPLY` listesi boş olan siparişi atar. O da görünsün istiyorsan `OUTER APPLY` yaz.

## Tablodan belge üretmek

Tersi de gerekir: sitenin istediği JSON'u sen hazırlarsın. Sorgunun sonuna `FOR JSON PATH` eklemen yeter, sütun adları alan adı olur:

```sql
SELECT s.ad   AS sube,
       s.sehir,
       (SELECT c.ad, c.gorev
        FROM   calisan c
        WHERE  c.sube_id = s.sube_id
        ORDER  BY c.calisan_id
        FOR    JSON PATH) AS ekip
FROM   sube s
WHERE  s.sube_id = 9
FOR    JSON PATH;
```

- Sonuç hep bir **listedir**, köşeli parantezle başlar. Tek nesne istiyorsan sona `, WITHOUT_ARRAY_WRAPPER` ekle.
- `NULL` olan sütun belgeye hiç yazılmaz. `, INCLUDE_NULL_VALUES` ile yazdırırsın.
- Sütun adında nokta iç içe nesne yapar: `s.sehir AS [adres.sehir]`.

Her satır kendi belgesini üretsin istiyorsan {2022+} `JSON_OBJECT('sube': s.ad, 'sehir': s.sehir)` var. İki nokta üst üste ile yazılır.

Belgenin bir köşesini değiştirmek için hepsini yeniden yazma. `JSON_MODIFY` yolunu verdiğin alanı değiştirir, yoksa ekler, değeri `NULL` ise siler:

```sql
UPDATE web_siparis
SET    belge = JSON_MODIFY(JSON_MODIFY(CAST(belge AS nvarchar(max)), '$.durum', 'ONAYLANDI'), '$.not', NULL)
WHERE  siparis_id = 2;
```

```sql
SELECT belge FROM web_siparis WHERE siparis_id = 2;
```

> [!bilgi] Ne zaman sütun, ne zaman JSON?
> Aradığın, topladığın, birleştirdiğin şey **sütun** olsun: müşteri, tarih, ücret. Biçimi değişip duran, dışarıdan geldiği gibi saklamak istediğin şey JSON kalabilir.

## XML

Eski sistemlerde, e-faturada, banka dosyalarında XML görürsün. SQL Server'da `xml` diye bir tip var ve içi, sütuna nokta koyup çağırdığın **yöntemlerle** okunur. `nodes` satırlara açar, `value` tek değer çeker. Örnek iki komuttan oluşuyor ve ikincisi `@belge` değişkenini kullanıyor. DBeaver'da **hepsini seç, sonra Ctrl+Enter'a bas**:

```sql
DECLARE @belge xml = N'<siparisler>
  <siparis no="71"><sehir>Bursa</sehir><desi>3</desi></siparis>
  <siparis no="72"><sehir>Trabzon</sehir><desi>14</desi></siparis>
</siparisler>';

SELECT x.s.value('@no', 'int')                    AS no,
       x.s.value('(sehir)[1]', 'nvarchar(20)')    AS sehir,
       x.s.value('(desi)[1]', 'int')              AS desi
FROM   @belge.nodes('/siparisler/siparis') AS x (s);
```

- `@no` bir **öznitelik** (etiketin içindeki değer), `sehir` ise iç etikettir.
- `(sehir)[1]` "ilk sehir etiketi" demek. `value` tek değer ister, `[1]` yazmazsan hata verir.
- `nodes` ve `value` küçük harfle yazılır. SQL Server'da büyük küçük harfin fark ettiği ender yerlerden biri.

Üretmek için `FOR XML PATH`. Adı `@` ile başlayan sütun öznitelik olur:

```sql
SELECT s.sube_id AS [@no], s.ad, s.sehir
FROM   sube s
WHERE  s.bolge = 'Ege'
FOR    XML PATH('sube'), ROOT('subeler');
```

```tahmin
`JSON_VALUE(belge, '$.paketler')` ne verir? `paketler` bir liste.
- Listeyi metin olarak
- Listenin ilk elemanını
* `NULL`
> `JSON_VALUE` yalnızca tek değer getirir. Liste ya da nesneye denk gelirse sessizce `NULL` verir, en çok zaman kaybettiren JSON hatası budur. Parça için `JSON_QUERY` yaz ya da yolun başına `strict` koy ki sana söylesin: `'strict $.paketler'`.
```

```alistirma 22.1 Notu olan siparişler
`web_siparis` tablosunda, belgesinde `not` alanı **olan** siparişlerin `siparis_id` ve müşteri adını (`musteri`) getir.
ipucu: Belgede bir alanın **var olup olmadığını** soran fonksiyon başka, değerini getiren başka.
ipucu: Süzmede `JSON_PATH_EXISTS(belge, '$.not') = 1`, ad için `JSON_VALUE(belge, '$.musteri')`.
hazirlik:
DROP TABLE IF EXISTS web_siparis;
CREATE TABLE web_siparis (siparis_id int PRIMARY KEY, belge json);
INSERT INTO web_siparis VALUES
  (1, N'{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false, "paketler": [{"desi": 4, "hizmet": "HIZLI"}, {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, N'{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true, "not": "Kapıcıya bırakmayın", "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, N'{"musteri": "Toros Zeytin", "sehir": "Adana", "paketler": [{"desi": 25, "hizmet": "STANDART"}, {"desi": 25, "hizmet": "STANDART"}, {"desi": 6, "hizmet": "HIZLI"}]}');
cozum:
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri
FROM   web_siparis
WHERE  JSON_PATH_EXISTS(belge, '$.not') = 1;
ek:
INSERT INTO web_siparis VALUES (4, N'{"musteri": "Mavi Fincan", "sehir": "İzmir", "paketler": [{"desi": 1, "hizmet": "HIZLI", "not": "kırılır"}]}');
INSERT INTO web_siparis VALUES (5, N'{"musteri": "Burak Keskin", "sehir": "Ankara", "not": "Zile basmayın", "paketler": []}')
dogru: Alan yoksa sonuç `NULL`, böyle de olur.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE JSON_VALUE(belge, '$.not') IS NOT NULL
yanlis: Bunlar notu **olmayan** siparişler.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE JSON_PATH_EXISTS(belge, '$.not') = 0
yanlis: `LIKE` belgenin **her yerinde** arar, paketin üstündeki not da sayılır. Siparişin kendi alanı için `$.not` yoluna bak.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE CAST(belge AS nvarchar(max)) LIKE '%"not"%'
```

```alistirma 22.2 Paketleri say
Her siparişin `siparis_id` değerini, paket sayısını (`paket`) ve toplam desisini (`toplam_desi`) getir. Tablo 22.1'deki hazırlıkta kuruldu.
ipucu: Paketler belgenin içinde bir liste. Önce listeyi satırlara aç, sonra sipariş başına say ve topla.
ipucu: `CROSS APPLY OPENJSON(s.belge, '$.paketler') WITH (desi int '$.desi') p`, sonda `GROUP BY s.siparis_id`.
cozum:
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi
FROM   web_siparis s
CROSS  APPLY OPENJSON(s.belge, '$.paketler') WITH (desi int '$.desi') p
GROUP  BY s.siparis_id;
dogru: `WITH` olmadan, `value` sütunundan da okunur.
SELECT s.siparis_id, COUNT(*) AS paket, SUM(CAST(JSON_VALUE(p.value, '$.desi') AS int)) AS toplam_desi FROM web_siparis s CROSS APPLY OPENJSON(s.belge, '$.paketler') p GROUP BY s.siparis_id
yanlis: Yalnızca ilk paketler sayılmış. Yol listenin kendisini göstersin: `$.paketler`, `$.paketler[0]` değil.
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi FROM web_siparis s CROSS APPLY OPENJSON(s.belge, '$.paketler[0]') WITH (desi int '$.desi') p GROUP BY s.siparis_id
```

```alistirma 22.3 Şube belgesi
Marmara'daki her şube için `{"ad": ..., "sehir": ...}` biçiminde bir JSON metni (`belge`) üret. Her şube ayrı satırda olsun.
ipucu: Liste değil, adı ve değeri olan bir nesne istiyorsun. Alan adlarını küçük harfle, tırnak içinde ver.
ipucu: `JSON_OBJECT('ad': ad, ...) AS belge`
cozum:
SELECT JSON_OBJECT('ad': ad, 'sehir': sehir) AS belge
FROM   sube
WHERE  bolge = 'Marmara';
dogru: `FOR JSON PATH` içeride, satır başına da çalışır.
SELECT (SELECT s.ad, s.sehir FOR JSON PATH, WITHOUT_ARRAY_WRAPPER) AS belge FROM sube s WHERE s.bolge = 'Marmara'
yanlis: Bu bir liste (`[...]`), nesne değil. `JSON_ARRAY` yerine `JSON_OBJECT`.
SELECT JSON_ARRAY(ad, sehir) AS belge FROM sube WHERE bolge = 'Marmara'
yanlis: Alan adları büyük harfle çıkmış. JSON'da `"AD"` ile `"ad"` farklıdır.
SELECT JSON_OBJECT('AD': ad, 'SEHIR': sehir) AS belge FROM sube WHERE bolge = 'Marmara'
```
