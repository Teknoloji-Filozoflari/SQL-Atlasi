---
no: 22
ad: JSON ve XML
kisim: 3
ozet: Web'den gelen belgeyi tabloya, tabloyu belgeye çevirmek.
---
Bir web sitesi ya da telefon uygulaması veriyi tablo olarak değil **belge** olarak gönderir. Bugünün belgesi JSON, on beş yıl öncesininki XML. MySQL JSON için ayrı bir tip ve bolca fonksiyon sunar. XML desteği çok daha zayıftır, bölümün sonunda ona da bakacağız.

Diyelim ki Leylek Kargo'ya internetten sipariş geliyor. Gelen belgeyi olduğu gibi saklayalım:

```sql
CREATE TABLE web_siparis (
  siparis_id int PRIMARY KEY,
  belge      json
);
```

```sql
INSERT INTO web_siparis VALUES
  (1, '{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false,
             "paketler": [{"desi": 4, "hizmet": "HIZLI"},
                          {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, '{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true,
             "not": "Kapıcıya bırakmayın",
             "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, '{"musteri": "Toros Zeytin", "sehir": "Adana",
             "paketler": [{"desi": 25, "hizmet": "STANDART"},
                          {"desi": 25, "hizmet": "STANDART"},
                          {"desi": 6, "hizmet": "HIZLI"}]}');
```

`json` tipi belgeyi parçalayıp saklar: içinden tek bir alanı hızlı okur, fazladan boşlukları atar, alanların sırasını korumaz. Bozuk bir belge eklemeye kalkarsan hata verir. Belgeyi düz metin sütununda tutsaydın bunların hiçbiri olmazdı.

## Belgenin içinden okumak

En kısa yol oklardır. Sağına, belgenin içinde nereye gideceğini anlatan bir **yol** yazarsın: `$` belgenin kendisi, `$.musteri` içindeki alan, `[0]` listenin ilk elemanı. `->` oradaki **parçayı** verir (yine JSON), `->>` aynı şeyi **metin** olarak verir:

```sql
SELECT siparis_id,
       belge ->> '$.musteri'                        AS musteri,
       belge ->> '$.paketler[0].desi'               AS ilk_desi,
       belge ->> '$.not'                            AS siparis_notu
FROM   web_siparis
ORDER  BY siparis_id;
```

Belgede olmayan alan hata vermez, `NULL` gelir. Listede saymak **0'dan** başlar. Metinleri `->` ile alırsan çift tırnaklarıyla gelir, bu yüzden çoğu zaman istediğin `->>`'dir.

"Belgenin içinde şu var mı?" sorusunun kısa yolu `JSON_CONTAINS`:

```sql
SELECT siparis_id, belge ->> '$.musteri' AS musteri
FROM   web_siparis
WHERE  JSON_CONTAINS(belge, '{"paketler": [{"hizmet": "HIZLI"}]}')
ORDER  BY siparis_id;
```

Daha fazla denetim için fonksiyonlar var:

```sql
SELECT siparis_id,
       JSON_VALUE(belge, '$.sehir')                                    AS sehir,
       JSON_VALUE(belge, '$.hediye' DEFAULT 'false' ON EMPTY)          AS hediye,
       JSON_LENGTH(belge, '$.paketler')                                AS paket_sayisi,
       JSON_EXTRACT(belge, '$.paketler[*].hizmet')                     AS hizmetler
FROM   web_siparis
WHERE  JSON_CONTAINS_PATH(belge, 'one', '$.paketler')
ORDER  BY siparis_id;
```

- `JSON_VALUE` alanın değerini verir, alan yoksa ne yazılacağını `DEFAULT ... ON EMPTY` ile söylersin.
- `JSON_LENGTH` listede kaç eleman olduğunu sayar.
- `JSON_EXTRACT`, `->`'nin uzun yazımıdır. `[*]` "listedeki her eleman" demek, sonuç yine bir listedir.
- `JSON_CONTAINS_PATH` "böyle bir alan var mı?" diye sorar, 1 ya da 0 verir. `'one'`, saydığın yollardan birinin bulunması yeter demek.

## JSON_TABLE: belgeyi satırlara açmak

Asıl güçlü olan bu. Belgenin içindeki listeyi, bildiğin satır ve sütunlara çevirir. Ondan sonrası düz SQL.

```sahne İki belge, beş satır
SELECT s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$'
         COLUMNS (
           musteri varchar(40) PATH '$.musteri',
           NESTED PATH '$.paketler[*]'
             COLUMNS (
               sira   FOR ORDINALITY,
               desi   int      PATH '$.desi',
               hizmet varchar(10)  PATH '$.hizmet'))) t
WHERE  s.siparis_id <> 2
=== Tabloda belge başına bir satır var
isik: FROM   web_siparis s
Paketler belgenin içinde kapalı duruyor. Toplamlarını almak için dışarı çıkmaları gerek.
--- web_siparis
SELECT CONCAT('s', siparis_id) AS "_k", CONCAT('g', siparis_id) AS "_t", siparis_id, belge AS belge FROM web_siparis WHERE siparis_id <> 2 ORDER BY siparis_id
=== Belgenin tepesi
isik: JSON_TABLE(s.belge, '$' || musteri varchar(40) PATH '$.musteri'
`'$'` "belgenin tamamından başla" demek. `PATH`, sütunun belgede nerede durduğunu söyler.
--- Belge başına bir satır
SELECT CONCAT('s', s.siparis_id) AS "_k", CONCAT('g', s.siparis_id) AS "_t", s.siparis_id, t.musteri FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri varchar(40) PATH '$.musteri')) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id
=== İç liste satır satır açılır
isik: NESTED PATH '$.paketler[*]' || sira   FOR ORDINALITY || desi   int      PATH '$.desi' || hizmet varchar(10)  PATH '$.hizmet'
`[*]` "listedeki her eleman". Her paket bir satır olur, müşteri adı yanında tekrar eder. `FOR ORDINALITY` sıra numarası verir.
--- Sonuç
SELECT CONCAT('s', s.siparis_id, t.sira) AS "_k", CONCAT('g', s.siparis_id) AS "_t", s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri varchar(40) PATH '$.musteri', NESTED PATH '$.paketler[*]' COLUMNS (sira FOR ORDINALITY, desi int PATH '$.desi', hizmet varchar(10)  PATH '$.hizmet'))) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id, t.sira
```

`FROM` içinde virgülle yazılan `JSON_TABLE`, solundaki tablonun **her satırı için** çalışır. Artık tarife ile birleştirip fiyat bile çıkarabilirsin:

```sql
SELECT s.siparis_id, SUM(f.fiyat) AS tahmini_ucret
FROM   web_siparis s
CROSS  JOIN JSON_TABLE(s.belge, '$.paketler[*]'
         COLUMNS (desi   int PATH '$.desi',
                  hizmet varchar(10) COLLATE utf8mb4_turkish_ci PATH '$.hizmet')) p
JOIN   tarife f ON  f.hizmet = p.hizmet
                AND p.desi BETWEEN f.desi_alt AND f.desi_ust
GROUP  BY s.siparis_id
ORDER  BY s.siparis_id;
```

> [!dikkat] "Illegal mix of collations"
> `JSON_TABLE`'ın metin sütunu bağlantının harf düzeniyle gelir, `tarife.hizmet` ise Atlas'ın Türkçe düzeniyle kurulmuş. İkisini `=` ile karşılaştırınca MySQL hangisine uyacağını bilemez ve bu hatayı verir. Sütunun tipinin arkasına tablonunkiyle aynı düzeni yaz: `COLLATE utf8mb4_turkish_ci`. Aynı hatayı geçici tablolarda ve farklı programların kurduğu tablolarda da görürsün, çaresi aynıdır.

`JSON_TABLE` virgülle ayrılmış bir listeyi satırlara bölmenin de en kısa yoludur. Virgülleri tırnaklı virgüle çevirince liste bir JSON dizisi olur:

```sql
SELECT p.sira, p.sehir
FROM   JSON_TABLE(CONCAT('["', REPLACE('Ankara,İzmir,Bursa', ',', '","'), '"]'), '$[*]'
         COLUMNS (sira FOR ORDINALITY, sehir varchar(50) PATH '$')) AS p;
```

## Tablodan belge üretmek

Tersi de gerekir: sitenin istediği JSON'u sen hazırlarsın.

```sql
SELECT JSON_PRETTY(
         JSON_OBJECT(
           'sube',  s.ad,
           'sehir', s.sehir,
           'ekip',  (SELECT JSON_ARRAYAGG(
                              JSON_OBJECT('ad', c.ad, 'gorev', c.gorev))
                     FROM   calisan c
                     WHERE  c.sube_id = s.sube_id))) AS belge
FROM   sube s
WHERE  s.sube_id = 9;
```

`JSON_OBJECT` bir satırı nesneye çevirir, ad ve değer sırayla yazılır. `JSON_ARRAYAGG` bir kovayı listeye çevirir. Listenin içindeki sırayı belirleyemezsin, MySQL'de `JSON_ARRAYAGG` `ORDER BY` almaz. `JSON_PRETTY` yalnızca okunur hâle getirir.

Belgenin bir köşesini değiştirmek için hepsini yeniden yazma. `JSON_SET` alan ekler ya da değiştirir, `JSON_REMOVE` siler:

```sql
UPDATE web_siparis
SET    belge = JSON_REMOVE(JSON_SET(belge, '$.durum', 'ONAYLANDI'), '$.not')
WHERE  siparis_id = 2;
```

```sql
SELECT belge FROM web_siparis WHERE siparis_id = 2;
```

Derindeki bir değer için de yolu yazman yeter: `JSON_SET(belge, '$.paketler[0].desi', 9)` ilk paketin desisini 9 yapar.

> [!bilgi] Ne zaman sütun, ne zaman JSON?
> Aradığın, topladığın, birleştirdiğin şey **sütun** olsun: müşteri, tarih, ücret. Biçimi değişip duran, dışarıdan geldiği gibi saklamak istediğin şey JSON kalabilir.

## XML

Eski sistemlerde, e-faturada, banka dosyalarında XML görürsün. MySQL'de XML için ayrı bir tip yok: belgeyi `text` ya da `longtext` sütununda saklarsın, içinden değeri `ExtractValue` ile alırsın:

```sql
WITH gelen (belge) AS (
  SELECT '<siparisler>
            <siparis no="71"><sehir>Bursa</sehir><desi>3</desi></siparis>
            <siparis no="72"><sehir>Trabzon</sehir><desi>14</desi></siparis>
          </siparisler>'
)
SELECT ExtractValue(belge, 'count(/siparisler/siparis)')       AS kac_siparis,
       ExtractValue(belge, '/siparisler/siparis[2]/@no')       AS ikinci_no,
       ExtractValue(belge, '/siparisler/siparis[2]/sehir')     AS ikinci_sehir
FROM   gelen;
```

`@no` bir **öznitelik** (etiketin içindeki değer), `sehir` ise iç etikettir. Listede saymak burada 1'den başlar. Oracle, PostgreSQL ve SQL Server'daki gibi XML'i satırlara açan ya da satırlardan XML üreten bir fonksiyon MySQL'de yok. Çok XML işleyeceksen onu veritabanına girmeden, programın içinde tabloya çevirmek daha kolaydır.

```tahmin
1 numaralı siparişte `belge -> '$.musteri'` ne yazdırır?
- `Defne Kitabevi`
* `"Defne Kitabevi"`, tırnaklarıyla
- `NULL`
> Tek ok bir JSON **parçası** verir, JSON'da metin tırnaklı yazılır. Raporda, ihraç ettiğin dosyada ya da `LIKE` aramasında bu tırnaklar başına iş açar. `->>` tırnakları atar.
```

```alistirma 22.1 Notu olan siparişler
`web_siparis` tablosunda, belgesinde `not` alanı **olan** siparişlerin `siparis_id` ve müşteri adını (`musteri`) getir.
ipucu: Belgede bir alanın **var olup olmadığını** soran fonksiyon başka, değerini getiren başka.
ipucu: Süzmede `JSON_CONTAINS_PATH(belge, 'one', '$.not')`, ad için `belge ->> '$.musteri'`.
hazirlik:
DROP TABLE IF EXISTS web_siparis;
CREATE TABLE web_siparis (siparis_id int PRIMARY KEY, belge json);
INSERT INTO web_siparis VALUES
  (1, '{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false, "paketler": [{"desi": 4, "hizmet": "HIZLI"}, {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, '{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true, "not": "Kapıcıya bırakmayın", "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, '{"musteri": "Toros Zeytin", "sehir": "Adana", "paketler": [{"desi": 25, "hizmet": "STANDART"}, {"desi": 25, "hizmet": "STANDART"}, {"desi": 6, "hizmet": "HIZLI"}]}');
cozum:
SELECT siparis_id, belge ->> '$.musteri' AS musteri
FROM   web_siparis
WHERE  JSON_CONTAINS_PATH(belge, 'one', '$.not');
ek:
INSERT INTO web_siparis VALUES (4, '{"musteri": "Mavi Fincan", "sehir": "İzmir", "paketler": [{"desi": 1, "hizmet": "HIZLI", "not": "kırılır"}]}');
INSERT INTO web_siparis VALUES (5, '{"musteri": "Burak Keskin", "sehir": "Ankara", "not": "Zile basmayın", "paketler": []}')
dogru: Okla da olur: alan yoksa sonuç `NULL`.
SELECT siparis_id, belge ->> '$.musteri' AS musteri FROM web_siparis WHERE belge -> '$.not' IS NOT NULL
yanlis: Bunlar notu **olmayan** siparişler.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE NOT JSON_CONTAINS_PATH(belge, 'one', '$.not')
yanlis: `$**.not` belgenin **her yerinde** arar, paketin üstündeki not da sayılır. Siparişin kendi alanı için `$.not` yaz.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE JSON_CONTAINS_PATH(belge, 'one', '$**.not')
```

```alistirma 22.2 Paketleri say
Her siparişin `siparis_id` değerini, paket sayısını (`paket`) ve toplam desisini (`toplam_desi`) getir. Tablo 22.1'deki hazırlıkta kuruldu.
ipucu: Paketler belgenin içinde bir liste. Önce listeyi satırlara aç, sonra sipariş başına say ve topla.
ipucu: `JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi int PATH '$.desi')) p`, sonda `GROUP BY s.siparis_id`.
cozum:
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi int PATH '$.desi')) p
GROUP  BY s.siparis_id;
dogru: Yalnızca saymak için listeyi açmaya gerek yok, `JSON_LENGTH` yeter. Toplam için yine açılır.
SELECT s.siparis_id, JSON_LENGTH(s.belge, '$.paketler') AS paket, (SELECT SUM(p.desi) FROM JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi int PATH '$.desi')) p) AS toplam_desi FROM web_siparis s
yanlis: Yalnızca ilk paketler sayılmış. Yolda `[*]` olmalı, `[0]` değil.
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi FROM web_siparis s, JSON_TABLE(s.belge, '$.paketler[0]' COLUMNS (desi int PATH '$.desi')) p GROUP BY s.siparis_id
```

```alistirma 22.3 Şube belgesi
Marmara'daki her şube için `{"ad": ..., "sehir": ...}` biçiminde bir JSON metni (`belge`) üret.
ipucu: Liste değil, adı ve değeri olan bir nesne istiyorsun. Alan adlarını küçük harfle, tırnak içinde ver.
ipucu: `JSON_OBJECT('ad', ad, ...) AS belge`
cozum:
SELECT JSON_OBJECT('ad', ad, 'sehir', sehir) AS belge
FROM   sube
WHERE  bolge = 'Marmara';
yanlis: Bu bir liste (`[...]`), nesne değil. `JSON_ARRAY` yerine `JSON_OBJECT`.
SELECT JSON_ARRAY(ad, sehir) AS belge FROM sube WHERE bolge = 'Marmara'
yanlis: Alan adları büyük harfle çıkmış. JSON'da `"AD"` ile `"ad"` farklıdır.
SELECT JSON_OBJECT('AD', ad, 'SEHIR', sehir) AS belge FROM sube WHERE bolge = 'Marmara'
```
