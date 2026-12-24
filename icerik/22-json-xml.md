---
no: 22
ad: JSON ve XML
kisim: 3
ozet: Web'den gelen belgeyi tabloya, tabloyu belgeye çevirmek.
---
Bir web sitesi ya da telefon uygulaması veriyi tablo olarak değil **belge** olarak gönderir. Bugünün belgesi JSON, on beş yıl öncesininki XML. Oracle ikisini de saklar, içini okur ve üretir.

Diyelim ki Leylek Kargo'ya internetten sipariş geliyor. Gelen belgeyi olduğu gibi saklayalım:

```sql
CREATE TABLE web_siparis (
  siparis_id NUMBER PRIMARY KEY,
  belge      JSON
);
```

```sql
INSERT INTO web_siparis VALUES
  (1, JSON('{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false,
             "paketler": [{"desi": 4, "hizmet": "HIZLI"},
                          {"desi": 12, "hizmet": "STANDART"}]}')),
  (2, JSON('{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true,
             "not": "Kapıcıya bırakmayın",
             "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}')),
  (3, JSON('{"musteri": "Toros Zeytin", "sehir": "Adana",
             "paketler": [{"desi": 25, "hizmet": "STANDART"},
                          {"desi": 25, "hizmet": "STANDART"},
                          {"desi": 6, "hizmet": "HIZLI"}]}'));
```

{21c+} `JSON` diye bir veri tipi var. Eski sürümlerde belge `VARCHAR2` ya da `CLOB` sütununda durur, başına `CHECK (belge IS JSON)` kuralı konur. Aşağıdaki fonksiyonların hepsi orada da çalışır. {23ai+} Bir `INSERT` ile birden çok satır eklemek de yenidir, eskiden her satır için ayrı yazılırdı.

## Belgenin içinden okumak

En kısa yol noktadır: `takma_ad.sütun.alan`. Tabloya takma ad vermen şart.

```sql
SELECT s.siparis_id,
       s.belge.musteri.string()       AS musteri,
       s.belge.paketler[0].desi.number() AS ilk_desi,
       s.belge."not".string()         AS siparis_notu
FROM   web_siparis s
ORDER  BY s.siparis_id;
```

`not` SQL'de özel bir kelime olduğu için çift tırnak içinde yazıldı. Belgede olmayan alan hata vermez, `NULL` gelir. Listede saymak **0'dan** başlar. Daha fazla denetim için `JSON_VALUE` var:

```sql
SELECT siparis_id,
       JSON_VALUE(belge, '$.sehir')                                    AS sehir,
       JSON_VALUE(belge, '$.hediye' DEFAULT 'false' ON EMPTY)          AS hediye,
       JSON_VALUE(belge, '$.paketler.size()' RETURNING NUMBER)         AS paket_sayisi,
       JSON_QUERY(belge, '$.paketler[*].hizmet' WITH WRAPPER)          AS hizmetler
FROM   web_siparis
WHERE  JSON_EXISTS(belge, '$.paketler[*]?(@.hizmet == "HIZLI")')
ORDER  BY siparis_id;
```

- `$` belgenin kendisi, `$.sehir` içindeki alan.
- `JSON_VALUE` **tek değer** verir, `JSON_QUERY` **parça** (liste ya da nesne).
- `JSON_EXISTS` "böyle bir şey var mı?" diye sorar. `?(...)` bir süzgeç, `@` o anki eleman.

## JSON_TABLE: belgeyi satırlara açmak

Asıl güçlü olan bu. Belgenin içindeki listeyi, bildiğin satır ve sütunlara çevirir. Ondan sonrası düz SQL.

```sahne İki belge, beş satır
SELECT s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$'
         COLUMNS (
           musteri VARCHAR2(40 CHAR) PATH '$.musteri',
           NESTED PATH '$.paketler[*]'
             COLUMNS (
               sira   FOR ORDINALITY,
               desi   NUMBER       PATH '$.desi',
               hizmet VARCHAR2(10) PATH '$.hizmet'))) t
WHERE  s.siparis_id <> 2
=== Tabloda belge başına bir satır var
isik: FROM   web_siparis s
Paketler belgenin içinde kapalı duruyor. Toplamlarını almak için dışarı çıkmaları gerek.
--- web_siparis
SELECT 's' || siparis_id AS "_k", 'g' || siparis_id AS "_t", siparis_id, JSON_SERIALIZE(belge RETURNING VARCHAR2(400)) AS belge FROM web_siparis WHERE siparis_id <> 2 ORDER BY siparis_id
=== Belgenin tepesi
isik: JSON_TABLE(s.belge, '$' || musteri VARCHAR2(40 CHAR) PATH '$.musteri'
`'$'` "belgenin tamamından başla" demek. `PATH`, sütunun belgede nerede durduğunu söyler.
--- Belge başına bir satır
SELECT 's' || s.siparis_id AS "_k", 'g' || s.siparis_id AS "_t", s.siparis_id, t.musteri FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri VARCHAR2(40 CHAR) PATH '$.musteri')) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id
=== İç liste satır satır açılır
isik: NESTED PATH '$.paketler[*]' || sira   FOR ORDINALITY || desi   NUMBER       PATH '$.desi' || hizmet VARCHAR2(10) PATH '$.hizmet'
`[*]` "listedeki her eleman". Her paket bir satır olur, müşteri adı yanında tekrar eder. `FOR ORDINALITY` sıra numarası verir.
--- Sonuç
SELECT 's' || s.siparis_id || t.sira AS "_k", 'g' || s.siparis_id AS "_t", s.siparis_id, t.musteri, t.sira, t.desi, t.hizmet FROM web_siparis s, JSON_TABLE(s.belge, '$' COLUMNS (musteri VARCHAR2(40 CHAR) PATH '$.musteri', NESTED PATH '$.paketler[*]' COLUMNS (sira FOR ORDINALITY, desi NUMBER PATH '$.desi', hizmet VARCHAR2(10) PATH '$.hizmet'))) t WHERE s.siparis_id <> 2 ORDER BY s.siparis_id, t.sira
```

`FROM` içinde virgülle yazılan `JSON_TABLE`, solundaki tablonun **her satırı için** çalışır. Artık tarife ile birleştirip fiyat bile çıkarabilirsin:

```sql
SELECT s.siparis_id, SUM(f.fiyat) AS tahmini_ucret
FROM   web_siparis s
CROSS  JOIN JSON_TABLE(s.belge, '$.paketler[*]'
         COLUMNS (desi NUMBER PATH '$.desi', hizmet VARCHAR2(10) PATH '$.hizmet')) p
JOIN   tarife f ON  f.hizmet = p.hizmet
                AND p.desi BETWEEN f.desi_alt AND f.desi_ust
GROUP  BY s.siparis_id
ORDER  BY s.siparis_id;
```

## Tablodan belge üretmek

Tersi de gerekir: sitenin istediği JSON'u sen hazırlarsın.

```sql
SELECT JSON_SERIALIZE(
         JSON_OBJECT(
           'sube'  VALUE s.ad,
           'sehir' VALUE s.sehir,
           'ekip'  VALUE (SELECT JSON_ARRAYAGG(
                                   JSON_OBJECT('ad' VALUE c.ad, 'gorev' VALUE c.gorev)
                                   ORDER BY c.calisan_id)
                          FROM   calisan c
                          WHERE  c.sube_id = s.sube_id))
         PRETTY) AS belge
FROM   sube s
WHERE  s.sube_id = 9;
```

`JSON_OBJECT` bir satırı nesneye, `JSON_ARRAYAGG` bir kovayı listeye çevirir. {19c+} `JSON_OBJECT(*)` bütün sütunları kendi adlarıyla koyar.

Belgenin bir köşesini değiştirmek için hepsini yeniden yazma, {21c+} `JSON_TRANSFORM` kullan (güncel yamaları yüklü bir 19c'de de var):

```sql
UPDATE web_siparis
SET    belge = JSON_TRANSFORM(belge,
                 SET    '$.durum' = 'ONAYLANDI',
                 REMOVE '$.not')
WHERE  siparis_id = 2;
```

```sql
SELECT JSON_SERIALIZE(belge) AS belge FROM web_siparis WHERE siparis_id = 2;
```

> [!bilgi] Ne zaman sütun, ne zaman JSON?
> Aradığın, topladığın, birleştirdiğin şey **sütun** olsun: müşteri, tarih, ücret. Biçimi değişip duran, dışarıdan geldiği gibi saklamak istediğin şey JSON kalabilir. İkisini birden isteyenler için [[57]]. bölümde "duality view" var.

## XML

Eski sistemlerde, e-faturada, banka dosyalarında XML görürsün. Aynı düşünce, başka yazım:

```sql
SELECT x.no, x.sehir, x.desi
FROM   XMLTABLE('/siparisler/siparis'
         PASSING XMLTYPE('<siparisler>
                            <siparis no="71"><sehir>Bursa</sehir><desi>3</desi></siparis>
                            <siparis no="72"><sehir>Trabzon</sehir><desi>14</desi></siparis>
                          </siparisler>')
         COLUMNS no    NUMBER            PATH '@no',
                 sehir VARCHAR2(20 CHAR) PATH 'sehir',
                 desi  NUMBER            PATH 'desi') x;
```

`@no` bir **öznitelik** (etiketin içindeki değer), `sehir` ise iç etikettir. Üretmek için `XMLELEMENT` ve `XMLAGG` var:

```sql
SELECT XMLSERIALIZE(CONTENT
         XMLELEMENT("sube", XMLATTRIBUTES(s.sube_id AS "no"),
           XMLELEMENT("ad", s.ad),
           XMLELEMENT("sehir", s.sehir)) AS VARCHAR2(200 CHAR)) AS belge
FROM   sube s
WHERE  s.bolge = 'Ege';
```

```tahmin
`JSON_VALUE(belge, '$.paketler')` ne verir? `paketler` bir liste.
- Listeyi metin olarak
- Listenin ilk elemanını
* `NULL`
> `JSON_VALUE` yalnızca tek değer getirir. Liste ya da nesneye denk gelirse sessizce `NULL` verir, en çok zaman kaybettiren JSON hatası budur. Parça için `JSON_QUERY` yaz ya da sonuna `ERROR ON ERROR` ekle ki sana söylesin.
```

```alistirma 22.1 Notu olan siparişler
`web_siparis` tablosunda, belgesinde `not` alanı **olan** siparişlerin `siparis_id` ve müşteri adını (`musteri`) getir.
ipucu: Belgede bir alanın **var olup olmadığını** soran fonksiyon başka, değerini getiren başka.
ipucu: Süzmede `JSON_EXISTS(belge, '$.not')`, ad için `JSON_VALUE(belge, '$.musteri')`.
hazirlik:
DROP TABLE IF EXISTS web_siparis PURGE;
CREATE TABLE web_siparis (siparis_id NUMBER PRIMARY KEY, belge JSON);
INSERT INTO web_siparis VALUES
  (1, JSON('{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false, "paketler": [{"desi": 4, "hizmet": "HIZLI"}, {"desi": 12, "hizmet": "STANDART"}]}')),
  (2, JSON('{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true, "not": "Kapıcıya bırakmayın", "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}')),
  (3, JSON('{"musteri": "Toros Zeytin", "sehir": "Adana", "paketler": [{"desi": 25, "hizmet": "STANDART"}, {"desi": 25, "hizmet": "STANDART"}, {"desi": 6, "hizmet": "HIZLI"}]}'));
COMMIT;
cozum:
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri
FROM   web_siparis
WHERE  JSON_EXISTS(belge, '$.not');
ek:
INSERT INTO web_siparis VALUES (4, JSON('{"musteri": "Mavi Fincan", "sehir": "İzmir", "paketler": [{"desi": 1, "hizmet": "HIZLI", "not": "kırılır"}]}'));
INSERT INTO web_siparis VALUES (5, JSON('{"musteri": "Burak Keskin", "sehir": "Ankara", "not": "Zile basmayın", "paketler": []}'))
yanlis: Bunlar notu **olmayan** siparişler.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE NOT JSON_EXISTS(belge, '$.not')
yanlis: İki nokta (`$..not`) belgenin **her yerinde** arar, paketin üstündeki not da sayılır. Siparişin kendi alanı için `$.not` yaz.
SELECT siparis_id, JSON_VALUE(belge, '$.musteri') AS musteri FROM web_siparis WHERE JSON_EXISTS(belge, '$..not')
```

```alistirma 22.2 Paketleri say
Her siparişin `siparis_id` değerini, paket sayısını (`paket`) ve toplam desisini (`toplam_desi`) getir. Tablo 22.1'deki hazırlıkta kuruldu.
ipucu: Paketler belgenin içinde bir liste. Önce listeyi satırlara aç, sonra sipariş başına say ve topla.
ipucu: `JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi NUMBER PATH '$.desi')) p`, sonda `GROUP BY s.siparis_id`.
cozum:
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi
FROM   web_siparis s,
       JSON_TABLE(s.belge, '$.paketler[*]' COLUMNS (desi NUMBER PATH '$.desi')) p
GROUP  BY s.siparis_id;
yanlis: Yalnızca ilk paketler sayılmış. Yolda `[*]` olmalı, `[0]` değil.
SELECT s.siparis_id, COUNT(*) AS paket, SUM(p.desi) AS toplam_desi FROM web_siparis s, JSON_TABLE(s.belge, '$.paketler[0]' COLUMNS (desi NUMBER PATH '$.desi')) p GROUP BY s.siparis_id
```

```alistirma 22.3 Şube belgesi
Marmara'daki her şube için `{"ad": ..., "sehir": ...}` biçiminde bir JSON metni (`belge`) üret.
ipucu: Liste değil, adı ve değeri olan bir nesne istiyorsun. Alan adlarını küçük harfle, tırnak içinde ver.
ipucu: `JSON_OBJECT('ad' VALUE ad, ...) AS belge`
cozum:
SELECT JSON_OBJECT('ad' VALUE ad, 'sehir' VALUE sehir) AS belge
FROM   sube
WHERE  bolge = 'Marmara';
yanlis: Bu bir liste (`[...]`), nesne değil. `JSON_ARRAY` yerine `JSON_OBJECT`.
SELECT JSON_ARRAY(ad, sehir) AS belge FROM sube WHERE bolge = 'Marmara'
yanlis: Alan adları büyük harfle çıkmış. JSON'da `"AD"` ile `"ad"` farklıdır.
SELECT JSON_OBJECT('AD' VALUE ad, 'SEHIR' VALUE sehir) AS belge FROM sube WHERE bolge = 'Marmara'
```
