---
no: 75
ad: Sorgu dönüşümü: Oracle yazdığını değil, eşdeğerini çalıştırır
kisim: 6
ozet: İç içe SELECT'ler planda neden kayboluyor, bazen de neden kaybolmuyor? Uzun sorgularda Oracle'ın elini açan ve bağlayan yazımlar.
---
Dört kat iç içe bir sorgu yazdın, planına baktın ve şaşırdın: planda tek bir tablo okuması var. Başka bir gün iki satırlık bir ekleme yaptın, sorgu yüz kat yavaşladı.

İkisinin de sebebi aynı. Oracle sorgunu senin yazdığın sırayla çalıştırmaz. Önce onu **aynı sonucu veren** başka bir sorguya çevirir, sonra o yeni hâli için plan yapar. Buna **sorgu dönüşümü** denir. Uzun rapor sorgularında hızın büyük kısmı, bu dönüşümün önünü açık bırakmaktan gelir.

Bu bölümde her dönüşümü iki hâliyle göreceksin: çalıştığında ve bir şey onu engellediğinde.

```sql ad="Arşiv, iki index ve küçük tabloların istatistiği"
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;

CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);
CREATE INDEX arsiv_tarih_ix   ON arsiv (kabul_tarihi);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'MUSTERI');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'SUBE');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'GONDERI');
END;
/
```

## İç içe SELECT'lerin düzleşmesi

Dört katlı bir sorgu. Her kat bir öncekine bir şart ekliyor:

```plan Dört kat yazdık, iki satır plan çıktı
SELECT *
FROM  (SELECT *
       FROM  (SELECT *
              FROM  (SELECT arsiv_id, musteri_id, ucret, durum
                     FROM   arsiv
                     WHERE  durum <> 'KAYIP')
              WHERE  ucret > 100)
       WHERE  musteri_id = 42)
WHERE  arsiv_id > 1000
===
2: En dıştan ikinci kattaki `musteri_id = 42` şartı en içteki tablonun index'ine kadar indi. İlk o çalıştı.
1: Öteki üç şart, tabloya gidilmişken bir arada soruldu. Planda dört katın izi bile yok.
```

Oracle iç sorguları dıştakinin içine kattı ve tek bir sorgu elde etti. Adı **view merging**. İç sorgu yerine `VIEW` ya da `WITH` ile yazılmış bir parça olsaydı da aynısı olurdu.

Buradan çıkan ders: **okunur olsun diye kat eklemek bedavadır.** Şartı "erken elensin" diye en içe taşımana da çoğu zaman gerek yok, Oracle taşır.

### Tek kelime bütün kapıyı kapatır

Aynı sorgunun en içine bir satır numarası ekleyelim. Belki ekranda "sıra" sütunu istendi:

```plan ROWNUM girdi, şart dışarıda kaldı
SELECT *
FROM  (SELECT ROWNUM AS sira, arsiv_id, musteri_id, ucret
       FROM   arsiv)
WHERE  musteri_id = 42
===
3: Bütün tablo okundu.
2: 200 bin satırın her birine sıra numarası verildi.
1: `musteri_id = 42` ancak şimdi, en sonda bakıldı. 200 bin satırdan 47'si kaldı.
```

Oracle burada haklı. Şartı içeri soksaydı numaralar yalnızca o müşterinin satırlarına verilir, 1'den 47'ye giderdi. Sen ise bütün arşivdeki sıra numarasını istedin. **Sonucu değiştirecek bir dönüşümü Oracle asla yapmaz.** Yavaşlığın sebebi de Oracle değil, sorgunun gerçekte ne sorduğu.

```cizim Şart nereye kadar inebilir?
boyut: 900 380
yazi: 40 36 | Düz iç sorgu
kutu: a1 40 50 300 bos | dış sorgu | musteri_id = 42
kutu: a2 40 150 300 bos | iç sorgu | sütun seçiyor
kutu: a3 40 250 300 k1 | arsiv | index: 47 satır
ok: a1 a2
ok: a2 a3 | şart iniyor
yazi: 520 36 | İç sorguda ROWNUM
kutu: b1 520 50 300 k2 | dış sorgu | şart burada kaldı
kutu: b2 520 150 300 bos | iç sorgu | 200 bin satırı numaralar
kutu: b3 520 250 300 k2 | arsiv | bütün tablo
ok: b1 b2 kesik
ok: b2 b3
yazi: 40 360 | Planda VIEW satırı görürsen o iç sorgu dışarıya katılamamış demektir.
```

İç sorgunun dışarıya katılmasını engelleyenler: `ROWNUM`, `FETCH FIRST`, `DISTINCT`, `GROUP BY`, `UNION`, analitik fonksiyonlar (`OVER`) ve `CONNECT BY`. Bunlar yasak değil, çoğu zaman gerekli. Ama "nasılsa dursun" diye bırakılanları silmek bedava bir hızlanmadır.

## Katılamıyorsa bile şart içeri sızabilir

`GROUP BY` olan iç sorgu dışarıya katılamaz. Ama şart yine de içeri girebilir, **eğer sonucu değiştirmiyorsa**:

```plan Şart grup sütununda: içeri girdi
SELECT *
FROM  (SELECT musteri_id, COUNT(*) AS adet, SUM(ucret) AS ciro
       FROM   arsiv
       GROUP  BY musteri_id)
WHERE  musteri_id = 42
===
3: `musteri_id = 42` index'e kadar indi.
2: Yalnızca o müşterinin 47 satırı okundu.
1: Tek grup kaldı, sıralamaya gerek olmadı (`NOSORT`). İç sorgu o kadar sadeleşti ki planda `VIEW` satırı bile kalmadı.
```

Bir müşterinin toplamı öteki müşterilere bağlı değil. O yüzden önce elemek de sonra elemek de aynı sonucu verir. Buna **predicate pushing**, yani şartı içeri itme denir. `WHERE adet > 40` yazsaydın itilemezdi, çünkü sayıyı bilmek için önce saymak gerekir.

Analitik fonksiyonlarda kural aynı ve iş sorgularında en çok burada takılınır:

```plan PARTITION BY musteri_id: içeri girdi
SELECT *
FROM  (SELECT arsiv_id, musteri_id, ucret,
              ROW_NUMBER() OVER (PARTITION BY musteri_id
                                 ORDER BY kabul_tarihi DESC) AS sn
       FROM   arsiv)
WHERE  musteri_id = 42
AND    sn = 1
===
4: Şart, bölümleme sütununda olduğu için içeri girdi.
3: 47 satır.
2: Yalnızca bu 47 satır sıralandı. `PUSHED RANK`, "birinciden sonrakileri taşıma" demek.
1: Son kargo.
```

```tahmin
`ROW_NUMBER() OVER (PARTITION BY sube_id ORDER BY kabul_tarihi)` hesaplayan bir iç sorgu var. Dışarıda `WHERE musteri_id = 42` diyorsun. Şart içeri girer mi?
~~~
SELECT *
FROM  (SELECT arsiv_id, musteri_id,
              ROW_NUMBER() OVER (PARTITION BY sube_id
                                 ORDER BY kabul_tarihi) AS sn
       FROM   arsiv)
WHERE  musteri_id = 42;
~~~
- Evet, musteri_id index'i var
* Hayır, önce bütün arşiv sıralanır
> Numara şubenin **bütün** kargolarına bakılarak veriliyor. Yalnızca 42 numaralı müşterinin kargoları bırakılsaydı numaralar değişirdi. Şart ancak `PARTITION BY` sütunundaysa içeri girer.
```

```plan PARTITION BY sube_id: dışarıda kaldı
SELECT *
FROM  (SELECT arsiv_id, musteri_id,
              ROW_NUMBER() OVER (PARTITION BY sube_id
                                 ORDER BY kabul_tarihi) AS sn
       FROM   arsiv)
WHERE  musteri_id = 42
===
3: Bütün arşiv.
2: 200 bin satır şube şube sıralandı.
1: En son 47 satır kaldı.
```

> [!is] Görünüm yazarken aklında olsun
> İçinde analitik fonksiyon olan bir görünümü herkes `WHERE sicil = …` diye sorguluyorsa, `PARTITION BY`'da `sicil` olmalı. `PARTITION BY TO_CHAR(sicil)` ya da `sicil || donem` gibi bir ifade de kapıyı kapatır, çünkü şart sütunda, bölümleme ise ifadede.

### Şart JOIN'in öbür tarafından da gelebilir

Bursalı müşterilerin arşivdeki toplamlarını istiyoruz. İç sorgu bütün müşterileri grupluyor, hangilerinin gerekeceği ise ancak `musteri` tablosuna bakınca belli oluyor:

```plan Dışarıdaki müşteri, iç sorguya şart oldu
SELECT m.ad, t.adet, t.ciro
FROM   musteri m
LEFT JOIN (SELECT musteri_id, COUNT(*) AS adet, SUM(ucret) AS ciro
           FROM   arsiv
           GROUP  BY musteri_id) t ON t.musteri_id = m.musteri_id
WHERE  m.sehir = 'Bursa'
===
2: İki Bursalı müşteri bulundu.
6: Her biri için iç sorgu yeniden çalıştı, ama bu sefer "yalnızca bu müşteri" şartıyla. Şart index'e indi.
5: O müşterinin satırları okundu.
4: Toplandı.
3: `VIEW PUSHED PREDICATE`: iç sorgunun dışarıdan şart aldığını söyleyen satır bu.
1: Müşteri ile toplamı birleşti.
```

Arşivdeki 5.000 müşterinin toplamı hesaplanıp çöpe atılmadı. Müşteri sayısı çok olsaydı Oracle hepsini bir kerede gruplayıp hash join yapmayı seçerdi. Kararı masrafa bakarak veriyor.

## WHERE içindeki SELECT'in açılması

Kendi müşterisinin ortalamasından pahalı olan kargolar kaç tane?

```sql
SELECT COUNT(*)
FROM   arsiv a
WHERE  a.ucret > (SELECT AVG(b.ucret)
                  FROM   arsiv b
                  WHERE  b.musteri_id = a.musteri_id);
```

Okunuşu şu: "her kargo için o müşterinin ortalamasını hesapla, karşılaştır". 200 bin kargo var. Gerçekten 200 bin kere mi hesaplanıyor?

```plan Alt sorgu bir JOIN'e dönüştü
SELECT COUNT(*)
FROM   arsiv a
WHERE  a.ucret > (SELECT AVG(b.ucret)
                  FROM   arsiv b
                  WHERE  b.musteri_id = a.musteri_id)
===
5: Arşiv bir kere okundu.
4: Her müşterinin ortalaması **tek seferde** hesaplandı.
3: Oracle'ın kendi yazdığı iç sorgu. `VW_SQ` ile başlayan adlar hep böyledir, senin sorgunda yoktur.
6: Arşiv ikinci kez okundu.
2: Her kargo kendi müşterisinin ortalamasıyla eşleşti, pahalı olanlar kaldı.
1: Sayıldı.
```

Oracle sorgunu şuna çevirdi:

```sql
SELECT COUNT(*)
FROM   arsiv a
JOIN  (SELECT musteri_id, AVG(ucret) AS ortalama
       FROM   arsiv
       GROUP  BY musteri_id) o ON o.musteri_id = a.musteri_id
WHERE  a.ucret > o.ortalama;
```

Adı **subquery unnesting**. `IN` ve `EXISTS` de böyle açılır, planda `SEMI` (bir eşi varsa yeter) ya da `ANTI` (hiç eşi olmasın) yazan birleştirmeler onlardır. Yani "`EXISTS` mi hızlı, `IN` mi?" sorusunun cevabı çoğu zaman "aynı plan"dır.

Açılmasaydı ne olurdu? `NO_UNNEST` ile engelleyip küçük bir parçada bakalım:

```plan Açılmayınca: satır satır yeniden
SELECT COUNT(*)
FROM   arsiv a
WHERE  a.arsiv_id <= 300
AND    a.ucret > (SELECT /*+ NO_UNNEST */ AVG(b.ucret)
                  FROM   arsiv b
                  WHERE  b.musteri_id = a.musteri_id)
===
3: Üç yüz kargo bulundu.
6: Her kargo için o müşterinin adresleri arandı. **Kez** sütununa bak: 289. Aynı müşteri tekrar gelince Oracle hesabı hatırladığı için 300 değil.
5: Tabloya gidildi.
4: Ortalama alındı.
2: `FILTER`: dıştaki her satır için alttaki dalı çalıştır demek.
1: Sayıldı.
```

Planda iki çocuğu olan bir `FILTER` görürsen dur. Alt dal, dıştan gelen satır kadar çalışıyordur. Üç yüz satırda önemi yok, üç milyonda sorgu bitmez.

Alt sorgunun açılmasını engelleyenler:

| Yazım | Neden açılamıyor | Yerine |
|---|---|---|
| Alt sorguda `FETCH FIRST 1 ROW` ya da `ROWNUM` | her satırın kendi "ilk"i var | `ROW_NUMBER()` ile tek geçiş ([[17]]) |
| `EXISTS (…) OR sehir = 'Ankara'` | iki şarttan biri alt sorguya bağlı değil | iki sorgu ve `UNION ALL` |
| Alt sorguda dış sütunu fonksiyona vermek | eşitlik bir JOIN'e çevrilemiyor | fonksiyonu öbür tarafa taşı |

Kural kesin değil, her sürüm biraz daha fazlasını açabiliyor. Ezberlemek yerine planda `FILTER`'a ve **Kez** sütununa bak.

## Hiç okunmayan tablo

Ortak bir görünümde beş tablo birleşiyor olsun, sen yalnızca birinin sütununu istiyorsun. Ötekiler boşuna mı okunur?

```plan musteri planda yok
SELECT g.gonderi_id, g.ucret
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
===
1: Yalnızca `gonderi` okundu. Her kargonun bir göndericisi olduğunu Oracle biliyor.
```

Buna **join elimination** denir. Oracle iki şeyden emin olduğu için tabloyu atabildi: `musteri.musteri_id` birincil anahtar olduğundan eşleşme satırı çoğaltmaz, `gonderen_id` yabancı anahtar olduğundan da satır kaybolmaz.

Yani yabancı anahtar yalnızca veriyi korumaz, sorguyu da hızlandırır. İş yerindeki tablolarda "uygulama zaten kontrol ediyor" diye tanımlanmamış ilişkiler varsa Oracle bu kısaltmayı yapamaz.

## WITH bir kez mi çalışır?

`WITH` ile yazdığın parçaya sorguda **bir kere** başvurursan Oracle onu dışarıya katar, düz iç sorgudan farkı kalmaz. **İki ya da daha çok** başvurursan genellikle sonucu geçici bir yere yazar ve oradan okur. Planda `TEMP TABLE TRANSFORMATION` ve `SYS_TEMP` ile başlayan bir ad görürsün.

Çoğu zaman istediğin budur: pahalı hesap bir kez yapılır. Ama yan etkisi var. Dışarıda yazdığın şart o parçanın içine inemez, çünkü iki yer farklı şartla okuyor olabilir. `WITH` parçan bütün arşivi topluyor, sen iki yerde de tek müşteriyi istiyorsan şartı **`WITH`'in içine** kendin yaz.

## Hazır toplamı kullanmak: query rewrite

[[29]]. bölümde materialized view'u öğrendin: sonucu saklanan sorgu. Raporu yazan kişinin onun adını bilmesi gerekmez. `ENABLE QUERY REWRITE` dersen Oracle, `arsiv` üzerine yazılmış bir sorguyu kendiliğinden özete yönlendirir:

```sql
DROP MATERIALIZED VIEW IF EXISTS arsiv_aylik_mv;

CREATE MATERIALIZED VIEW arsiv_aylik_mv
ENABLE QUERY REWRITE
AS
SELECT sube_id,
       TRUNC(kabul_tarihi, 'MM') AS ay,
       COUNT(*)                  AS kargo,
       COUNT(ucret)              AS ucretli,
       SUM(ucret)                AS ciro
FROM   arsiv
GROUP  BY sube_id, TRUNC(kabul_tarihi, 'MM');
```

```plan Sorguda arsiv yazıyor, planda yok
SELECT s.ad, AVG(a.ucret) AS ortalama
FROM   arsiv a
JOIN   sube  s ON s.sube_id = a.sube_id
GROUP  BY s.ad
===
4: Şubeler numara sırasıyla gezildi.
3: Adları okundu.
6: Özetin birkaç yüz satırı okundu. `REWRITE`, "sorgu buna çevrildi" demek.
5: Şube numarasına göre sıralandı.
2: İki sıralı liste birleşti.
1: Aylar toplandı. Ortalama, saklanan toplam bölü saklanan sayı ile bulundu.
```

Üç bin blokluk iş bir avuç bloğa indi, sorgunun metnine dokunulmadı. Sorgu özetle **birebir aynı olmak zorunda değil**: daha kaba toplam alabilir, başka tabloyla birleşebilir. Ama özette olmayan bir ayrıntıyı isteyemez:

```sql satir=40
EXPLAIN PLAN FOR
SELECT musteri_id, SUM(ucret) FROM arsiv GROUP BY musteri_id;

SELECT * FROM DBMS_XPLAN.DISPLAY(format => 'BASIC');
```

Özette müşteri yok, o yüzden arşive gidildi.

Arşive yeni satır girerse özet bayatlar. Varsayılan ayarda Oracle bayat özeti **kullanmaz**, doğru sonucu yavaş verir:

```sql
UPDATE arsiv SET ucret = ucret + 5 WHERE arsiv_id = 1;
COMMIT;
```

```plan Özet bayat: Oracle arşive döndü
SELECT /* bayat */ sube_id, SUM(ucret)
FROM   arsiv
GROUP  BY sube_id
===
2: Hızlı ama yanlış sayı yerine bütün arşiv okundu.
1: Gruplandı.
```

```sql
BEGIN
  DBMS_MVIEW.REFRESH('ARSIV_AYLIK_MV');
END;
/
```

```plan Yenilendi: özet yine devrede
SELECT /* taze */ sube_id, SUM(ucret)
FROM   arsiv
GROUP  BY sube_id
===
2: Özet okundu.
1: Aylar şube şube toplandı.
```

"Dünkü sayı bana yeter" diyen raporlarda oturum için `query_rewrite_integrity = stale_tolerated` ayarı bayat özete de izin verir. Bu ayarı bilerek ver ve raporun üstüne sayının ne zamana ait olduğunu yaz.

```sql
DROP MATERIALIZED VIEW arsiv_aylik_mv;
```

## Yıldız sorgular

Rapor veritabanlarında tablolar yıldız biçimindedir. Ortada milyonlarca satırlık bir **olgu** tablosu, çevresinde küçük **boyut** tabloları: takvim, şube, durum türü. Sorgular da hep aynı kalıptadır: boyutlarda ele, ortadakini topla.

```sql ad="Küçük bir yıldız"
DROP TABLE IF EXISTS satis PURGE;
DROP TABLE IF EXISTS takvim PURGE;
DROP TABLE IF EXISTS durum_tur PURGE;

CREATE TABLE takvim (gun CONSTRAINT takvim_pk PRIMARY KEY, ay) AS
SELECT DATE '2021-01-01' + level - 1,
       TO_CHAR(DATE '2021-01-01' + level - 1, 'YYYY-MM')
FROM   dual CONNECT BY level <= 1830;

CREATE TABLE durum_tur (durum_id CONSTRAINT durum_tur_pk PRIMARY KEY, ad) AS
SELECT level, DECODE(level, 1, 'KAYIP', 2, 'IADE', 'TESLIM')
FROM   dual CONNECT BY level <= 3;

CREATE TABLE satis AS
SELECT arsiv_id AS satis_id,
       TRUNC(kabul_tarihi) AS gun,
       sube_id,
       CASE durum WHEN 'KAYIP' THEN 1 WHEN 'IADE' THEN 2 ELSE 3 END AS durum_id,
       ucret, notlar
FROM   arsiv;

CREATE BITMAP INDEX satis_gun_bx   ON satis (gun);
CREATE BITMAP INDEX satis_sube_bx  ON satis (sube_id);
CREATE BITMAP INDEX satis_durum_bx ON satis (durum_id);
```

```plan Yıldız dönüşümü kapalı: ortadaki tablo baştan sona
SELECT COUNT(*), SUM(f.ucret)
FROM   satis f
JOIN   takvim    t ON t.gun      = f.gun
JOIN   sube      s ON s.sube_id  = f.sube_id
JOIN   durum_tur d ON d.durum_id = f.durum_id
WHERE  t.ay BETWEEN '2024-01' AND '2024-12'
AND    s.sehir = 'Ankara'
AND    d.ad = 'KAYIP'
===
5: Durum türü: tek satır.
7: Ankara'daki şubeler.
6: Küçük liste bellekte tutuldu.
4: Durum ile şubelerin her eşleşmesi kuruldu. `CARTESIAN` normalde alarm sebebidir ama burada bir satırla iki satırın çarpımı.
9: 2024'ün günleri.
8: Bellekte tutuldu.
3: Üç küçük listenin bütün eşleşmeleri.
10: Olgu tablosunun 200 bin satırı okundu.
2: Eşleşen sekiz satır kaldı.
1: Toplandı.
```

Sekiz satır için bütün tablo. **Star transformation** açılınca Oracle her boyut şartını bir bitmap'e çevirir ([[74]]. bölümdeki var/yok listeleri), listeleri üst üste koyar ve olgu tablosuna yalnızca kalan satırlar için gider. Varsayılan olarak kapalıdır. Burada yalnızca bu sorgu için açtık:

```plan Yıldız dönüşümü açık: önce listeler, sonra sekiz satır
SELECT /*+ OPT_PARAM('star_transformation_enabled' 'true') */
       COUNT(*), SUM(f.ucret)
FROM   satis f
JOIN   takvim    t ON t.gun      = f.gun
JOIN   sube      s ON s.sube_id  = f.sube_id
JOIN   durum_tur d ON d.durum_id = f.durum_id
WHERE  t.ay BETWEEN '2024-01' AND '2024-12'
AND    s.sehir = 'Ankara'
AND    d.ad = 'KAYIP'
===
8: Ankara'daki şubeler bulundu.
9: Her şube için olgu tablosunun bitmap'i alındı.
7: Bu ikili her şube için tekrarlandı.
6: Listeler tek listede birleşti: "Ankara'dan çıkanlar".
12: Durum türü bulundu.
13: Onun bitmap'i alındı.
11: Tek tur yetti.
10: "Kayıp olanlar" listesi.
16: 2024'ün 366 günü.
17: Her günün bitmap'i.
15: 366 tur. Bu planın en çok blok okuyan yeri burası.
14: "2024'te kabul edilenler" listesi.
5: Üç liste üst üste kondu, üçünde de olan sekiz satır kaldı.
4: Liste satır adreslerine çevrildi.
18: Olgu tablosuna yalnızca o sekiz satır için gidildi.
3: Adresler satırlarla buluştu.
2: Oracle'ın kendi kurduğu iç sorgu.
1: Toplandı.
```

> [!bilgi] Lisansına bak
> Query rewrite (`ENABLE QUERY REWRITE` ile sorgunun özete yönlenmesi) ve bitmap index'ler yalnızca Enterprise Edition'da vardır. Yıldız dönüşümü bitmap'lere dayandığı için Standard Edition'da işine yaramaz. Materialized view'un kendisi ise Standard'da da vardır: özeti adıyla sorgularsın. View merging, şartın içeri itilmesi, alt sorgunun açılması ve join elimination iki sürümde de çalışır.

## Uzun sorguda nereye bakmalı?

| Planda görünen | Ne demek | Ne yap |
|---|---|---|
| İç sorgunun izi yok | dışarıya katıldı | bir şey yapma |
| `VIEW`, altında büyük bir okuma | katılamadı, şart da inmedi | içeride `ROWNUM`, `DISTINCT`, `OVER` gerekli mi? |
| `VIEW PUSHED PREDICATE` | şart dışarıdan içeri girdi | **Kez** küçükse iyi |
| `VW_SQ_…`, `VW_NSO_…` | alt sorgu JOIN'e çevrildi | bir şey yapma |
| İki çocuklu `FILTER` | alt sorgu satır satır çalışıyor | alt sorguyu JOIN ya da analitik olarak yaz |
| `TEMP TABLE TRANSFORMATION` | `WITH` parçası saklandı | şartı `WITH`'in içine yaz |
| `MAT_VIEW REWRITE` | hazır özet kullanıldı | bir şey yapma |

```alistirma 75.1 Kapıyı kapatan ifade
soru:
`odev_75_sira` görünümü her kargoya "bu müşterinin bu şubedeki kaçıncı kargosu" numarasını veriyor. Sayılar doğru, ama şu sorgu bütün tabloyu okuyup sıralıyor:

~~~
SELECT * FROM odev_75_sira WHERE musteri_id = 42;
~~~

Görünümü öyle yeniden yaz ki aynı sayıları versin ve `musteri_id` index'ini kullanabilsin.
ipucu: Şart `musteri_id` sütununda. `PARTITION BY`'da ise bir metin ifadesi var.
ipucu: `PARTITION BY` birden çok sütun alabilir, birleştirmeye gerek yok.
tur: NESNE
nesne: odev_75_sira
hazirlik:
DROP TABLE IF EXISTS odev_75_kargo PURGE;
CREATE TABLE odev_75_kargo AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
CREATE INDEX odev_75_kargo_ix ON odev_75_kargo (musteri_id);
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY musteri_id || '-' || sube_id
                          ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
baslangic:
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY musteri_id || '-' || sube_id
                          ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
cozum:
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY musteri_id, sube_id
                          ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
aciklama:
Sonuç aynı, ama artık Oracle "42'yi baştan ayırsam da numaralar değişmez" diyebiliyor. Birleştirmenin bir tehlikesi daha var: araya ayraç koymasaydın `1 || 23` ile `12 || 3` aynı grup olurdu.
yanlis: Şube düşünce numaralar değişir
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY musteri_id ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
yanlis: Müşteri hâlâ bir ifadenin içinde
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY TO_CHAR(musteri_id), sube_id ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
dogru: Sütun sırası fark etmez
CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY sube_id, musteri_id ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_75_sira'), 200000);
esit('Numaralar değişmemeli', say(q'[SELECT COUNT(*) FROM odev_75_sira v JOIN (SELECT arsiv_id, ROW_NUMBER() OVER (PARTITION BY musteri_id, sube_id ORDER BY kabul_tarihi, arsiv_id) AS n FROM odev_75_kargo) d ON d.arsiv_id = v.arsiv_id AND d.n = v.kacinci]'), 200000);
dogru('Müşteri şartı index''e inmeli', plan_metni('SELECT * FROM odev_75_sira WHERE musteri_id = 42') LIKE '%INDEX RANGE SCAN ODEV_75_KARGO_IX%');
```

```alistirma 75.2 Kimsenin bakmadığı sütun
soru:
`odev_75_liste` görünümünde yıllar önce bir ekran için eklenmiş `sira` sütunu var, artık kimse kullanmıyor. Ama görünümü kullanan her sorgu onun bedelini ödüyor:

~~~
SELECT * FROM odev_75_liste WHERE musteri_id = 42;
~~~

Görünümü `sira` olmadan yeniden yaz. Öteki dört sütun (`arsiv_id`, `musteri_id`, `ucret`, `kabul_tarihi`) ve bütün satırlar kalsın.
ipucu: Planda `COUNT` ve `VIEW` satırlarını doğuran nedir?
ipucu: İç sorguya hiç gerek yok, dört sütunu doğrudan tablodan seç.
tur: NESNE
nesne: odev_75_liste
hazirlik:
DROP TABLE IF EXISTS odev_75_kargo PURGE;
CREATE TABLE odev_75_kargo AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
CREATE INDEX odev_75_kargo_ix ON odev_75_kargo (musteri_id);
CREATE OR REPLACE VIEW odev_75_liste AS
SELECT sira, arsiv_id, musteri_id, ucret, kabul_tarihi
FROM  (SELECT ROWNUM AS sira, k.* FROM odev_75_kargo k);
cozum:
CREATE OR REPLACE VIEW odev_75_liste AS
SELECT arsiv_id, musteri_id, ucret, kabul_tarihi
FROM   odev_75_kargo;
aciklama:
İş yerinde uzun bir görünümü hızlandırmaya buradan başla: `ROWNUM`, gereksiz `DISTINCT` ve kimsenin okumadığı analitik sütunlar. Silmeden önce kimin kullandığını `USER_DEPENDENCIES` ile kontrol et.
yanlis: Sütun gitti ama ROWNUM içeride kaldı
CREATE OR REPLACE VIEW odev_75_liste AS
SELECT arsiv_id, musteri_id, ucret, kabul_tarihi
FROM  (SELECT k.*, ROWNUM AS sira FROM odev_75_kargo k WHERE ROWNUM > 0);
yanlis: Yerine ROW_NUMBER koymak aynı engeli geri getirir
CREATE OR REPLACE VIEW odev_75_liste AS
SELECT arsiv_id, musteri_id, ucret, kabul_tarihi, ROW_NUMBER() OVER (ORDER BY arsiv_id) AS sira
FROM   odev_75_kargo;
test:
esit('Sütun sayısı', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'ODEV_75_LISTE' AND column_name IN ('ARSIV_ID', 'MUSTERI_ID', 'UCRET', 'KABUL_TARIHI')]'), 4);
esit('sira sütunu kalmamalı', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'ODEV_75_LISTE' AND column_name = 'SIRA']'), 0);
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_75_liste'), 200000);
dogru('Müşteri şartı index''e inmeli', plan_metni('SELECT * FROM odev_75_liste WHERE musteri_id = 42') LIKE '%INDEX RANGE SCAN ODEV_75_KARGO_IX%');
```

```alistirma 75.3 Satır satır çalışan alt sorgu
soru:
Bu sorgu her müşterinin **son** kargosunu buluyor. Doğru çalışıyor ama alt sorgu her müşteri için tabloyu yeniden okuyor:

~~~
SELECT k.musteri_id, k.arsiv_id, k.ucret
FROM   odev_75_kucuk k
WHERE  k.arsiv_id = (SELECT i.arsiv_id
                     FROM   odev_75_kucuk i
                     WHERE  i.musteri_id = k.musteri_id
                     ORDER  BY i.kabul_tarihi DESC, i.arsiv_id DESC
                     FETCH FIRST 1 ROW ONLY);
~~~

Aynı satırları getiren ama tabloyu **bir kez** okuyan hâlini `odev_75_son` adında bir görünüm olarak kaydet. Index kurmak yok.
ipucu: "Her grubun ilk satırı" kalıbını [[17]]. bölümden biliyorsun.
ipucu: İçeride `ROW_NUMBER() OVER (PARTITION BY musteri_id ORDER BY kabul_tarihi DESC, arsiv_id DESC)`, dışarıda `= 1`.
tur: NESNE
nesne: odev_75_son
hazirlik:
DROP TABLE IF EXISTS odev_75_kucuk PURGE;
CREATE TABLE odev_75_kucuk AS
SELECT level                                       AS arsiv_id,
       ORA_HASH(level, 499) + 1                    AS musteri_id,
       95 + ORA_HASH(level, 40, 5) * 5             AS ucret,
       DATE '2024-01-01' + ORA_HASH(level, 89, 3)  AS kabul_tarihi,
       RPAD('Kargo ', 60, '.')                     AS notlar
FROM   dual CONNECT BY level <= 10000;
cozum:
CREATE OR REPLACE VIEW odev_75_son AS
SELECT musteri_id, arsiv_id, ucret
FROM  (SELECT musteri_id, arsiv_id, ucret,
              ROW_NUMBER() OVER (PARTITION BY musteri_id
                                 ORDER BY kabul_tarihi DESC, arsiv_id DESC) AS sn
       FROM   odev_75_kucuk)
WHERE  sn = 1;
aciklama:
`FETCH FIRST` alt sorguyu açılamaz yaptığı için Oracle onu satır satır çalıştırıyordu. Analitik fonksiyon tabloyu bir kez okur, müşteri müşteri sıralar, birincileri verir. Atama ve terfi tablolarında "geçerli son kayıt" ararken de aynı değişiklik işe yarar.
yanlis: Aynı günde iki kargo varsa ikisi de gelir
CREATE OR REPLACE VIEW odev_75_son AS
SELECT musteri_id, arsiv_id, ucret
FROM  (SELECT musteri_id, arsiv_id, ucret, RANK() OVER (PARTITION BY musteri_id ORDER BY kabul_tarihi DESC) AS sn
       FROM odev_75_kucuk)
WHERE  sn = 1;
yanlis: Sorguyu olduğu gibi kaydetmek
CREATE OR REPLACE VIEW odev_75_son AS
SELECT k.musteri_id, k.arsiv_id, k.ucret FROM odev_75_kucuk k
WHERE  k.arsiv_id = (SELECT i.arsiv_id FROM odev_75_kucuk i WHERE i.musteri_id = k.musteri_id
                     ORDER BY i.kabul_tarihi DESC, i.arsiv_id DESC FETCH FIRST 1 ROW ONLY);
yanlis: En büyük numara en son tarih değildir
CREATE OR REPLACE VIEW odev_75_son AS
SELECT musteri_id, MAX(arsiv_id) AS arsiv_id, MAX(ucret) AS ucret FROM odev_75_kucuk GROUP BY musteri_id;
dogru: KEEP ile tek gruplama
CREATE OR REPLACE VIEW odev_75_son AS
SELECT musteri_id,
       MAX(arsiv_id) KEEP (DENSE_RANK LAST ORDER BY kabul_tarihi) AS arsiv_id,
       MAX(ucret)    KEEP (DENSE_RANK LAST ORDER BY kabul_tarihi, arsiv_id) AS ucret
FROM   odev_75_kucuk GROUP BY musteri_id;
test:
esit('Müşteri başına tek satır', say('SELECT COUNT(*) FROM odev_75_son'), say('SELECT COUNT(DISTINCT musteri_id) FROM odev_75_kucuk'));
esit('Doğru kargolar', say('SELECT COUNT(*) FROM odev_75_son s WHERE EXISTS (SELECT 1 FROM odev_75_kucuk k WHERE k.arsiv_id = s.arsiv_id AND k.musteri_id = s.musteri_id AND k.ucret = s.ucret) AND NOT EXISTS (SELECT 1 FROM odev_75_kucuk k JOIN odev_75_kucuk b ON b.arsiv_id = s.arsiv_id WHERE k.musteri_id = s.musteri_id AND (k.kabul_tarihi > b.kabul_tarihi OR (k.kabul_tarihi = b.kabul_tarihi AND k.arsiv_id > b.arsiv_id)))'), say('SELECT COUNT(DISTINCT musteri_id) FROM odev_75_kucuk'));
esit('Tablo planda kaç kez okunuyor', REGEXP_COUNT(plan_metni('SELECT * FROM odev_75_son'), 'ODEV_75_KUCUK'), 1);
```

```alistirma 75.4 İki rapora bir özet
soru:
İki rapor her sabah `odev_75_kargo` tablosunu baştan sona okuyor:

~~~
SELECT sube_id, SUM(ucret) FROM odev_75_kargo GROUP BY sube_id;

SELECT TRUNC(kabul_tarihi, 'MM'), AVG(ucret)
FROM   odev_75_kargo
GROUP  BY TRUNC(kabul_tarihi, 'MM');
~~~

`odev_75_mv` adında **tek** bir materialized view kur, Oracle iki sorguyu da kendiliğinden ona yönlendirsin.
ipucu: Özet, iki raporun da ihtiyacı olan ayrıntıyı taşımalı: hem şube hem ay. Bir de `ENABLE QUERY REWRITE` olmadan yönlendirme olmaz.
ipucu: Ortalama saklama. Ortalamaların ortalaması yanlış olur. `SUM(ucret)` ve `COUNT(ucret)` sakla, Oracle bölmeyi kendisi yapar.
tur: NESNE
nesne: odev_75_mv
hazirlik:
DROP MATERIALIZED VIEW IF EXISTS odev_75_mv;
DROP TABLE IF EXISTS odev_75_kargo PURGE;
CREATE TABLE odev_75_kargo AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
cozum:
CREATE MATERIALIZED VIEW odev_75_mv
ENABLE QUERY REWRITE
AS
SELECT sube_id,
       TRUNC(kabul_tarihi, 'MM') AS ay,
       COUNT(*)                  AS kargo,
       COUNT(ucret)              AS ucretli,
       SUM(ucret)                AS ciro
FROM   odev_75_kargo
GROUP  BY sube_id, TRUNC(kabul_tarihi, 'MM');
aciklama:
`COUNT(ucret)` yerine yalnızca `COUNT(*)` koysaydın ikinci rapor özete gitmezdi. `ucret` boş olabilen bir sütun ve ortalama boşları saymaz, `COUNT(*)` ise sayar. Oracle bu farkı bildiği için riske girmez. Bu yönlendirme iş yerinde Enterprise Edition ister.
yanlis: Yönlendirme açılmamış
CREATE MATERIALIZED VIEW odev_75_mv AS
SELECT sube_id, TRUNC(kabul_tarihi, 'MM') AS ay, COUNT(ucret) AS ucretli, SUM(ucret) AS ciro
FROM   odev_75_kargo GROUP BY sube_id, TRUNC(kabul_tarihi, 'MM');
yanlis: Ay yok, ikinci rapor arşive gider
CREATE MATERIALIZED VIEW odev_75_mv ENABLE QUERY REWRITE AS
SELECT sube_id, COUNT(ucret) AS ucretli, SUM(ucret) AS ciro FROM odev_75_kargo GROUP BY sube_id;
yanlis: COUNT(*) var, COUNT(ucret) yok
CREATE MATERIALIZED VIEW odev_75_mv ENABLE QUERY REWRITE AS
SELECT sube_id, TRUNC(kabul_tarihi, 'MM') AS ay, COUNT(*) AS kargo, SUM(ucret) AS ciro
FROM   odev_75_kargo GROUP BY sube_id, TRUNC(kabul_tarihi, 'MM');
test:
dogru('Şube toplamı özete yönlenmeli', plan_metni('SELECT sube_id, SUM(ucret) FROM odev_75_kargo GROUP BY sube_id') LIKE '%MAT_VIEW REWRITE ACCESS%ODEV_75_MV%');
dogru('Aylık ortalama özete yönlenmeli', plan_metni('SELECT TRUNC(kabul_tarihi, ''MM''), AVG(ucret) FROM odev_75_kargo GROUP BY TRUNC(kabul_tarihi, ''MM'')') LIKE '%MAT_VIEW REWRITE ACCESS%ODEV_75_MV%');
temizlik:
DROP MATERIALIZED VIEW IF EXISTS odev_75_mv;
```

```alistirma 75.5 Söylenmemiş ilişki
soru:
`odev_75_rapor` görünümü fişleri firmalarla birleştiriyor. Aylık toplamı alan ekran firmanın hiçbir sütununu istemiyor, ama Oracle her fiş için firmaya da bakıyor:

~~~
SELECT SUM(tutar) FROM odev_75_rapor;
~~~

Her fişin firması gerçekten `odev_75_firma` tablosunda var, yalnızca bunu kimse Oracle'a söylememiş. Söyle. Görünüme dokunma.
ipucu: Oracle "firması bulunmayan fiş olabilir" diye çekiniyor. Bu ihtimali ortadan kaldıran kural hangisi?
ipucu: `ALTER TABLE odev_75_fis ADD CONSTRAINT … FOREIGN KEY (firma_id) REFERENCES …`
tur: NESNE
nesne: odev_75_fis
hazirlik:
DROP TABLE IF EXISTS odev_75_fis PURGE;
DROP TABLE IF EXISTS odev_75_firma PURGE;
CREATE TABLE odev_75_firma (
  firma_id NUMBER CONSTRAINT odev_75_firma_pk PRIMARY KEY,
  ad       VARCHAR2(40)
);
INSERT INTO odev_75_firma SELECT level, 'Firma ' || level FROM dual CONNECT BY level <= 500;
CREATE TABLE odev_75_fis AS
SELECT level AS fis_id, MOD(level, 500) + 1 AS firma_id, 100 + MOD(level, 50) AS tutar
FROM   dual CONNECT BY level <= 20000;
CREATE OR REPLACE VIEW odev_75_rapor AS
SELECT f.fis_id, f.tutar, r.firma_id, r.ad AS firma
FROM   odev_75_fis f
JOIN   odev_75_firma r ON r.firma_id = f.firma_id;
COMMIT;
cozum:
ALTER TABLE odev_75_fis ADD CONSTRAINT odev_75_fis_fk
  FOREIGN KEY (firma_id) REFERENCES odev_75_firma (firma_id);
aciklama:
Artık planda yalnızca `odev_75_fis` var. Ekran firma adını istediği gün Oracle tabloyu kendiliğinden geri getirir. Gerçek bir tabloda önce ilişkiyi bozan satır var mı diye bakman gerekir, varsa komut `ORA-02298` verir.
yanlis: Eski kayıtlara bakma denirse Oracle da güvenmez
ALTER TABLE odev_75_fis ADD CONSTRAINT odev_75_fis_fk
  FOREIGN KEY (firma_id) REFERENCES odev_75_firma (firma_id) ENABLE NOVALIDATE;
yanlis: Boş olamaz demek yetmez
ALTER TABLE odev_75_fis MODIFY firma_id NOT NULL;
yanlis: Index ilişki değildir
CREATE INDEX odev_75_fis_ix ON odev_75_fis (firma_id);
test:
dogru('Firma tablosuna bakılmamalı', plan_metni('SELECT SUM(tutar) FROM odev_75_rapor') NOT LIKE '%ODEV_75_FIRMA%');
esit('Toplam değişmemeli', say('SELECT SUM(tutar) FROM odev_75_rapor'), 2490000);
esit('Görünüm firmayı hâlâ göstermeli', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'ODEV_75_RAPOR' AND column_name = 'FIRMA']'), 1);
```

```alistirma 75.6 Beş SELECT'ten bire
soru:
Aşağıdaki sorgu, en az bir kargosu kaybolmuş müşterilerin özetini çıkarıyor. Aynı tabloya beş ayrı yerden gidiyor:

~~~
SELECT m.musteri_id,
       (SELECT COUNT(*) FROM odev_75_kargo k WHERE k.musteri_id = m.musteri_id) AS kargo,
       (SELECT SUM(k.ucret) FROM odev_75_kargo k WHERE k.musteri_id = m.musteri_id) AS ciro,
       (SELECT COUNT(*) FROM odev_75_kargo k
        WHERE  k.musteri_id = m.musteri_id AND k.durum = 'KAYIP') AS kayip,
       (SELECT MAX(k.kabul_tarihi) FROM odev_75_kargo k
        WHERE  k.musteri_id = m.musteri_id) AS son_tarih
FROM  (SELECT DISTINCT musteri_id FROM odev_75_kargo WHERE durum = 'KAYIP') m;
~~~

Aynı satırları ve aynı beş sütunu veren, tabloyu **bir kez** okuyan hâlini `odev_75_ozet` görünümü olarak kaydet.
ipucu: Beş parçanın hepsi `musteri_id` başına bir sayı. Tek bir `GROUP BY` hepsine yeter.
ipucu: Yalnızca kayıpları saymak için `COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END)`, yalnızca kaybı olan müşteriler için aynı ifadeyi `HAVING`'de kullan.
tur: NESNE
nesne: odev_75_ozet
hazirlik:
DROP TABLE IF EXISTS odev_75_kargo PURGE;
CREATE TABLE odev_75_kargo AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
CREATE OR REPLACE VIEW odev_75_beklenen AS
SELECT DISTINCT musteri_id,
       COUNT(*)          OVER (PARTITION BY musteri_id) AS kargo,
       SUM(ucret)        OVER (PARTITION BY musteri_id) AS ciro,
       SUM(DECODE(durum, 'KAYIP', 1, 0)) OVER (PARTITION BY musteri_id) AS kayip,
       MAX(kabul_tarihi) OVER (PARTITION BY musteri_id) AS son_tarih
FROM   odev_75_kargo;
cozum:
CREATE OR REPLACE VIEW odev_75_ozet AS
SELECT musteri_id,
       COUNT(*)                                    AS kargo,
       SUM(ucret)                                  AS ciro,
       COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END) AS kayip,
       MAX(kabul_tarihi)                           AS son_tarih
FROM   odev_75_kargo
GROUP  BY musteri_id
HAVING COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END) > 0;
aciklama:
Oracle bu parçaların bazılarını kendisi JOIN'e çevirir ama hepsini tek okumaya indiremez. "Aynı tablo, aynı anahtar, farklı şartlar" gördüğün her yerde şartları `CASE` ile sütunlara taşı. Uzun iş raporlarında en çok kazandıran değişiklik budur.
yanlis: WHERE ile elemek kargo sayısını ve ciroyu da küçültür
CREATE OR REPLACE VIEW odev_75_ozet AS
SELECT musteri_id, COUNT(*) AS kargo, SUM(ucret) AS ciro, COUNT(*) AS kayip, MAX(kabul_tarihi) AS son_tarih
FROM   odev_75_kargo WHERE durum = 'KAYIP' GROUP BY musteri_id;
yanlis: Kaybı olmayan müşteriler de geliyor
CREATE OR REPLACE VIEW odev_75_ozet AS
SELECT musteri_id, COUNT(*) AS kargo, SUM(ucret) AS ciro,
       COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END) AS kayip, MAX(kabul_tarihi) AS son_tarih
FROM   odev_75_kargo GROUP BY musteri_id;
yanlis: Sonuç doğru ama tablo iki kez okunuyor
CREATE OR REPLACE VIEW odev_75_ozet AS
SELECT musteri_id, COUNT(*) AS kargo, SUM(ucret) AS ciro,
       COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END) AS kayip, MAX(kabul_tarihi) AS son_tarih
FROM   odev_75_kargo
WHERE  musteri_id IN (SELECT musteri_id FROM odev_75_kargo WHERE durum = 'KAYIP')
GROUP  BY musteri_id;
dogru: SUM ile saymak
CREATE OR REPLACE VIEW odev_75_ozet AS
SELECT musteri_id, COUNT(*) AS kargo, SUM(ucret) AS ciro,
       SUM(CASE WHEN durum = 'KAYIP' THEN 1 ELSE 0 END) AS kayip, MAX(kabul_tarihi) AS son_tarih
FROM   odev_75_kargo GROUP BY musteri_id
HAVING SUM(CASE WHEN durum = 'KAYIP' THEN 1 ELSE 0 END) > 0;
test:
esit('Müşteri sayısı', say('SELECT COUNT(*) FROM odev_75_ozet'), say('SELECT COUNT(*) FROM odev_75_beklenen WHERE kayip > 0'));
esit('Tutmayan satır olmamalı', say('SELECT COUNT(*) FROM (SELECT musteri_id, kargo, ciro, kayip, son_tarih FROM odev_75_ozet MINUS SELECT * FROM odev_75_beklenen)'), 0);
esit('Tablo planda kaç kez okunuyor', REGEXP_COUNT(plan_metni('SELECT * FROM odev_75_ozet'), 'ODEV_75_KARGO'), 1);
```
