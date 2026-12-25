---
no: 22
ad: JSON ve XML
kisim: 3
ozet: Web'den gelen belgeyi tabloya, tabloyu belgeye çevirmek.
---
Bir web sitesi ya da telefon uygulaması veriyi tablo olarak değil **belge** olarak gönderir. Bugünün belgesi JSON, on beş yıl öncesininki XML. PostgreSQL ikisini de saklar, içini okur ve üretir.

Diyelim ki Leylek Kargo'ya internetten sipariş geliyor. Gelen belgeyi olduğu gibi saklayalım:

```sql
CREATE TABLE web_siparis (
  siparis_id integer PRIMARY KEY,
  belge      jsonb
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

PostgreSQL'de iki JSON tipi var. `json` metni geldiği gibi saklar. `jsonb` onu parçalayıp saklar: içinde hızlı arar, fazladan boşlukları atar, alanların sırasını korumaz. Sen hep `jsonb` kullan. Bozuk bir belge eklemeye kalkarsan ikisi de hata verir.

## Belgenin içinden okumak

En kısa yol oklardır. `->` belgenin bir **parçasını** verir (yine JSON), `->>` aynı şeyi **metin** olarak verir:

```sql
SELECT siparis_id,
       belge ->> 'musteri'                          AS musteri,
       (belge -> 'paketler' -> 0 ->> 'desi')::int   AS ilk_desi,
       belge ->> 'not'                              AS siparis_notu
FROM   web_siparis
ORDER  BY siparis_id;
```

Ara basamaklarda `->`, en sonda `->>` kullan. Sayı istiyorsan sonunu `::int` ile çevir. Belgede olmayan alan hata vermez, `NULL` gelir. Listede saymak **0'dan** başlar (dizilerde 1'den başlıyordu, karıştırma).

"Belgenin içinde şu var mı?" sorusunun kısa yolu `@>`, yani "içerir" işareti:

```sql
SELECT siparis_id, belge ->> 'musteri' AS musteri
FROM   web_siparis
WHERE  belge @> '{"paketler": [{"hizmet": "HIZLI"}]}'
ORDER  BY siparis_id;
```

{17+} Daha fazla denetim için standart SQL fonksiyonları da var. Bunlar Oracle'da da aynı adla durur:

```sql
SELECT siparis_id,
       JSON_VALUE(belge, '$.sehir')                                    AS sehir,
       JSON_VALUE(belge, '$.hediye' DEFAULT 'false' ON EMPTY)          AS hediye,
       JSON_VALUE(belge, '$.paketler.size()' RETURNING integer)         AS paket_sayisi,
       JSON_QUERY(belge, '$.paketler[*].hizmet' WITH WRAPPER)          AS hizmetler
FROM   web_siparis
WHERE  JSON_EXISTS(belge, '$.paketler[*]?(@.hizmet == "HIZLI")')
ORDER  BY siparis_id;
```

- `$` belgenin kendisi, `$.sehir` içindeki alan.
- `JSON_VALUE` **tek değer** verir, `JSON_QUERY` **parça** (liste ya da nesne).
- `JSON_EXISTS` "böyle bir şey var mı?" diye sorar. `?(...)` bir süzgeç, `@` o anki eleman.

## JSON_TABLE: belgeyi satırlara açmak

{17+} Asıl güçlü olan bu. Belgenin içindeki listeyi, bildiğin satır ve sütunlara çevirir. Ondan sonrası düz SQL.

```sahne İki belge, beş satır
SELECT s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$'
         COLUMNS (
           musteri varchar(40) PATH '$.musteri',
           NESTED PATH '$.paketler[*]'
             COLUMNS (
               sira   FOR ORDINALITY,
               desi   integer      PATH '$.desi',
               hizmet varchar(10)  PATH '$.hizmet'))) t
WHERE  s.siparis_id <> 2
=== Tabloda belge başına bir satır var
isik: FROM   web_siparis s
Paketler belgenin içinde kapalı duruyor. Toplamlarını almak için dışarı çıkmaları gerek.
--- web_siparis
SELECT 's' || siparis_id AS "_k", 'g' || siparis_id AS "_t", siparis_id, belge::text AS belge FROM web_siparis WHERE siparis_id <> 2 ORDER BY siparis_id
=== Belgenin tepesi
isik: JSON_TABLE(s.belge, '$' || musteri varchar(40) PATH '$.musteri'
`'$'` "belgenin tamamından başla" demek. `PATH`, sütunun belgede nerede durduğunu söyler.
--- Belge başına bir satır
SELECT 's' || s.siparis_id AS "_k", 'g' || s.siparis_id AS "_t", s.siparis_id, t.musteri FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri varchar(40) PATH '$.musteri')) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id
=== İç liste satır satır açılır
isik: NESTED PATH '$.paketler[*]' || sira   FOR ORDINALITY || desi   integer      PATH '$.desi' || hizmet varchar(10)  PATH '$.hizmet'
`[*]` "listedeki her eleman". Her paket bir satır olur, müşteri adı yanında tekrar eder. `FOR ORDINALITY` sıra numarası verir.
--- Sonuç
SELECT 's' || s.siparis_id || t.sira AS "_k", 'g' || s.siparis_id AS "_t", s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri varchar(40) PATH '$.musteri', NESTED PATH '$.paketler[*]' COLUMNS (sira FOR ORDINALITY, desi integer PATH '$.desi', hizmet varchar(10)  PATH '$.hizmet'))) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id, t.sira
```

`FROM` içinde virgülle yazılan `JSON_TABLE`, solundaki tablonun **her satırı için** çalışır. Artık tarife ile birleştirip fiyat bile çıkarabilirsin:

```sql
SELECT s.siparis_id, SUM(f.fiyat) AS tahmini_ucret
FROM   web_siparis s
CROSS  JOIN JSON_TABLE(s.belge, '$.paketler[*]'
         COLUMNS (desi integer PATH '$.desi', hizmet varchar(10)  PATH '$.hizmet')) p
JOIN   tarife f ON  f.hizmet = p.hizmet
                AND p.desi BETWEEN f.desi_alt AND f.desi_ust
GROUP  BY s.siparis_id
ORDER  BY s.siparis_id;
```

16 ve daha eski sürümlerde `JSON_TABLE` yok. Listeyi `jsonb_array_elements` açar, sütunları oklarla sen alırsın. Bu yazım yeni sürümde de çalışır ve iş yerinde çok göreceksin:

```sql
SELECT s.siparis_id, p.eleman ->> 'hizmet' AS hizmet, (p.eleman ->> 'desi')::int AS desi
FROM   web_siparis s
CROSS  JOIN LATERAL jsonb_array_elements(s.belge -> 'paketler') AS p (eleman)
WHERE  s.siparis_id = 3;
```

## Tablodan belge üretmek

Tersi de gerekir: sitenin istediği JSON'u sen hazırlarsın.

```sql
SELECT jsonb_pretty(
         jsonb_build_object(
           'sube',  s.ad,
           'sehir', s.sehir,
           'ekip',  (SELECT jsonb_agg(
                              jsonb_build_object('ad', c.ad, 'gorev', c.gorev)
                              ORDER BY c.calisan_id)
                     FROM   calisan c
                     WHERE  c.sube_id = s.sube_id))) AS belge
FROM   sube s
WHERE  s.sube_id = 9;
```

`jsonb_build_object` bir satırı nesneye çevirir, ad ve değer sırayla yazılır. `jsonb_agg` bir kovayı listeye çevirir. `to_jsonb(s)` satırın bütün sütunlarını kendi adlarıyla koyar. {16+} Standart yazımı da var: `JSON_OBJECT('sube' VALUE s.ad)` ve `JSON_ARRAYAGG(...)`.

Belgenin bir köşesini değiştirmek için hepsini yeniden yazma. `||` alan ekler ya da değiştirir, `-` alan siler:

```sql
UPDATE web_siparis
SET    belge = (belge || '{"durum": "ONAYLANDI"}') - 'not'
WHERE  siparis_id = 2;
```

```sql
SELECT belge FROM web_siparis WHERE siparis_id = 2;
```

Derindeki bir değer için yolu söylersin: `jsonb_set(belge, '{paketler,0,desi}', '9')` ilk paketin desisini 9 yapar.

> [!bilgi] Ne zaman sütun, ne zaman JSON?
> Aradığın, topladığın, birleştirdiğin şey **sütun** olsun: müşteri, tarih, ücret. Biçimi değişip duran, dışarıdan geldiği gibi saklamak istediğin şey JSON kalabilir.

## XML

Eski sistemlerde, e-faturada, banka dosyalarında XML görürsün. Aynı düşünce, başka yazım:

```sql
SELECT x.no, x.sehir, x.desi
FROM   XMLTABLE('/siparisler/siparis'
         PASSING XMLPARSE(DOCUMENT '<siparisler>
                                    <siparis no="71"><sehir>Bursa</sehir><desi>3</desi></siparis>
                                    <siparis no="72"><sehir>Trabzon</sehir><desi>14</desi></siparis>
                                  </siparisler>')
         COLUMNS no    integer     PATH '@no',
                 sehir varchar(20) PATH 'sehir',
                 desi  integer     PATH 'desi') x;
```

`@no` bir **öznitelik** (etiketin içindeki değer), `sehir` ise iç etikettir. Üretmek için `XMLELEMENT` ve `XMLAGG` var:

```sql
SELECT XMLSERIALIZE(CONTENT
         XMLELEMENT(NAME sube, XMLATTRIBUTES(s.sube_id AS no),
           XMLELEMENT(NAME ad, s.ad),
           XMLELEMENT(NAME sehir, s.sehir)) AS text) AS belge
FROM   sube s
WHERE  s.bolge = 'Ege';
```

```tahmin
`JSON_VALUE(belge, '$.paketler')` ne verir? `paketler` bir liste.
- Listeyi metin olarak
- Listenin ilk elemanını
* `NULL`
> `JSON_VALUE` yalnızca tek değer getirir. Liste ya da nesneye denk gelirse sessizce `NULL` verir, en çok zaman kaybettiren JSON hatası budur. Parça için `JSON_QUERY` yaz ya da sonuna `ERROR ON ERROR` ekle ki sana söylesin. Oklarda bu tuzak yok: `belge ->> 'paketler'` listeyi metin olarak verir.
```

```alistirma 22.1 Notu olan siparişler
`web_siparis` tablosunda, belgesinde `not` alanı **olan** siparişlerin `siparis_id` ve müşteri adını (`musteri`) getir.
ipucu: Belgede bir alanın **var olup olmadığını** soran fonksiyon başka, değerini getiren başka.
ipucu: Süzmede `JSON_EXISTS(belge, '$.not')`, ad için `JSON_VALUE(belge, '$.musteri')`.
hazirlik:
DROP TABLE IF EXISTS web_siparis;
CREATE TABLE web_siparis (siparis_id integer PRIMARY KEY, belge jsonb);
INSERT INTO web_siparis VALUES
  (1, '{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false, "paketler": [{"desi": 4, "hizmet": "HIZLI"}, {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, '{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true, "not": "Kapıcıya bırakmayın", "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, '{"musteri": "Toros Zeytin", "sehir": "Adana", "paketler": [{"desi": 25, "hizmet": "STANDART"}, {"desi": 25, "hizmet": "STANDART"}, {"desi": 6, "hizmet": "HIZLI"}]}');
cozum:
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri
FROM   web_siparis
WHERE  JSON_EXISTS(belge, '$.not');
ek:
INSERT INTO web_siparis VALUES (4, '{"musteri": "Mavi Fincan", "sehir": "İzmir", "paketler": [{"desi": 1, "hizmet": "HIZLI", "not": "kırılır"}]}');
INSERT INTO web_siparis VALUES (5, '{"musteri": "Burak Keskin", "sehir": "Ankara", "not": "Zile basmayın", "paketler": []}')
dogru: Okla da olur: alan yoksa sonuç `NULL`.
SELECT siparis_id, belge ->> 'musteri' AS musteri FROM web_siparis WHERE belge -> 'not' IS NOT NULL
yanlis: Bunlar notu **olmayan** siparişler.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE NOT JSON_EXISTS(belge, '$.not')
yanlis: `$.**.not` belgenin **her yerinde** arar, paketin üstündeki not da sayılır. Siparişin kendi alanı için `$.not` yaz.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE JSON_EXISTS(belge, '$.**.not')
```

```alistirma 22.2 Paketleri say
Her siparişin `siparis_id` değerini, paket sayısını (`paket`) ve toplam desisini (`toplam_desi`) getir. Tablo 22.1'deki hazırlıkta kuruldu.
ipucu: Paketler belgenin içinde bir liste. Önce listeyi satırlara aç, sonra sipariş başına say ve topla.
ipucu: `JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi integer PATH '$.desi')) p`, sonda `GROUP BY s.siparis_id`.
cozum:
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi integer PATH '$.desi')) p
GROUP  BY s.siparis_id;
dogru: `jsonb_array_elements` ile de olur.
SELECT s.siparis_id, COUNT(*) AS paket, SUM((p.e ->> 'desi')::int) AS toplam_desi FROM web_siparis s CROSS JOIN LATERAL jsonb_array_elements(s.belge -> 'paketler') AS p (e) GROUP BY s.siparis_id
yanlis: Yalnızca ilk paketler sayılmış. Yolda `[*]` olmalı, `[0]` değil.
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi FROM web_siparis s, JSON_TABLE(s.belge, '$.paketler[0]' COLUMNS (desi integer PATH '$.desi')) p GROUP BY s.siparis_id
```

```alistirma 22.3 Şube belgesi
Marmara'daki her şube için `{"ad": ..., "sehir": ...}` biçiminde bir JSON metni (`belge`) üret.
ipucu: Liste değil, adı ve değeri olan bir nesne istiyorsun. Alan adlarını küçük harfle, tırnak içinde ver.
ipucu: `jsonb_build_object('ad', ad, ...) AS belge`
cozum:
SELECT jsonb_build_object('ad', ad, 'sehir', sehir) AS belge
FROM   sube
WHERE  bolge = 'Marmara';
dogru: Standart yazım da aynı belgeyi verir.
SELECT JSON_OBJECT('ad' VALUE ad, 'sehir' VALUE sehir) AS belge FROM sube WHERE bolge = 'Marmara'
yanlis: Bu bir liste (`[...]`), nesne değil. `jsonb_build_array` yerine `jsonb_build_object`.
SELECT jsonb_build_array(ad, sehir) AS belge FROM sube WHERE bolge = 'Marmara'
yanlis: Alan adları büyük harfle çıkmış. JSON'da `"AD"` ile `"ad"` farklıdır.
SELECT jsonb_build_object('AD', ad, 'SEHIR', sehir) AS belge FROM sube WHERE bolge = 'Marmara'
```
