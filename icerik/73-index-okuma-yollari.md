---
no: 73
ad: Index okuma yolları: tablosuz cevap, sıralı okuma, dağınıklık
kisim: 6
ozet: Aynı index neden bir sorguda baştan sona, bir sorguda atlaya atlaya okunur? Aynı sayıda satır neden bir yerde ucuz, bir yerde pahalıdır?
---
[[45]]. bölümde index'i hep aynı işte kullandık: bir değeri bul, adresini al, tabloya git. Oysa index kendi başına da küçük bir tablodur. Oracle onu beş altı farklı yoldan okur ve hangisini seçtiği, sorgunun hangi sütunları istediğine ve satırların diskte nasıl dizildiğine bağlıdır.

Bu bölümde o yolların hepsini planda göreceksin. Sonunda da iş yerinde en çok kafa karıştıran soruya cevap vereceğiz: "İki sorgu da bin satır getiriyor. Biri index'i kullanıyor, öteki neden kullanmıyor?"

Aynı arşivle çalışıyoruz:

```sql ad="Arşiv ve iki index"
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

CREATE INDEX arsiv_sube_musteri_ix ON arsiv (sube_id, musteri_id);
CREATE INDEX arsiv_ucret_ix        ON arsiv (ucret);

SELECT segment_name, blocks
FROM   user_segments
WHERE  segment_name IN ('ARSIV', 'ARSIV_SUBE_MUSTERI_IX', 'ARSIV_UCRET_IX')
ORDER  BY blocks DESC;
```

Tablonun bir satırında dokuz sütun var, index'te yalnızca bir ya da ikisi. Index bu yüzden tablodan kat kat küçük. Birazdan göreceğimiz yolların çoğu tek bir düşünceye dayanıyor: **aradığım her şey index'teyse tabloyu neden açayım?**

## Index'i baştan sona okumak

Arşivde kaç kargo var?

```plan Saymak için bütün tablo
SELECT COUNT(*)
FROM   arsiv
===
2: Elimizde iki index var ama Oracle yine de tablonun tamamını okudu. Üç binden fazla blok.
1: Satırlar sayıldı, tek sayı çıktı.
```

Index'in yapraklarında satır başına bir kayıt var. Yaprakları saymak yetmez miydi? Yetmezdi, çünkü Oracle **bütün sütunları NULL olan satırı index'e yazmaz**. `ucret`'i boş bir kargo olsa `arsiv_ucret_ix`'te görünmez, sayı eksik çıkardı. Arşivde öyle bir kargo yok ama bunu biz biliyoruz, Oracle bilmiyor. Söyleyelim:

```sql
ALTER TABLE arsiv MODIFY ucret NOT NULL;
```

```plan NOT NULL deyince index yetiyor
SELECT COUNT(*)
FROM   arsiv
===
2: Artık her satırın index'te bir kaydı olduğu kesin. Oracle tabloya hiç dokunmadan index'in bütün bloklarını okudu.
1: Kayıtlar sayıldı. Okunan blok sekizde birinden aza indi.
```

Bir index eklemedik, sorguyu da değiştirmedik. Yalnızca doğru olan bir şeyi tabloya yazdık. `NOT NULL` bu yüzden hem veriyi korur hem de Oracle'ın önünü açar.

Plandaki `INDEX FAST FULL SCAN` şu demek: index'in blokları **diskte durdukları sırayla**, büyük lokmalar halinde okundu. Hızlıdır ama değerler karışık sırada gelir. Saymak için sıranın önemi yok. Sıra önemliyse başka bir yol var:

```plan Sıralı istenince: FULL SCAN
SELECT ucret
FROM   arsiv
ORDER  BY ucret
===
1: İlk yaprağa inildi, sonra yapraklar birbirine bağlı oldukları sırayla okundu. Değerler zaten sıralı geldiği için planda `SORT` satırı yok.
```

```cizim İki okuma, aynı index
boyut: 900 330
kutu: a1 40 60 120 k1 | 2. yaprak | 130 … 165
kutu: a2 180 60 120 k1 | 4. yaprak | 235 … 295
kutu: a3 320 60 120 k1 | 1. yaprak | 95 … 125
kutu: a4 460 60 120 k1 | 3. yaprak | 170 … 230
yazi: 610 95 | FAST FULL SCAN: diskteki sırayla
yazi: 610 118 | hızlı, değerler karışık gelir
kutu: b1 40 210 120 k2 | 1. yaprak | 95 … 125
kutu: b2 180 210 120 k2 | 2. yaprak | 130 … 165
kutu: b3 320 210 120 k2 | 3. yaprak | 170 … 230
kutu: b4 460 210 120 k2 | 4. yaprak | 235 … 295
ok: b1 b2
ok: b2 b3
ok: b3 b4
yazi: 610 245 | FULL SCAN: değer sırasıyla
yazi: 610 268 | blok blok, ama sıralama bedava
```

```tahmin
`arsiv_sube_musteri_ix` index'i `(sube_id, musteri_id)` üzerine kurulu. Bu sorgu tabloya gider mi?
~~~
SELECT DISTINCT sube_id, musteri_id
FROM   arsiv
WHERE  sube_id IS NOT NULL;
~~~
- Evet, WHERE'de `=` yok
* Hayır, index'i okuması yeter
> İstenen iki sütun da index'te. `sube_id IS NOT NULL` şartı da Oracle'a "aradığın her satır index'te var" diyor. Bir sütunun dolu olması kaydın index'e yazılmasına yeter.
```

## Baştaki sütunu atlamak: SKIP SCAN

Birleşik index'te sıranın önemini biliyorsun: `(sube_id, musteri_id)` index'i önce şubeye, sonra müşteriye göre dizilidir. Yalnızca müşteriyi sorarsan?

```plan Baştaki sütun yok, index yine kullanılıyor
SELECT *
FROM   arsiv
WHERE  musteri_id = 42
===
2: Arşivde yalnızca altı şube var. Oracle index'i altı küçük index gibi gördü: "4. şubenin 42'si, 5. şubenin 42'si…" Her birinde ağaçtan inip aradı, aradaki yaprakları atladı.
1: Bulunan adreslerle tabloya gidildi. Asıl masraf yine burada.
```

`INDEX SKIP SCAN` baştaki sütunda **az sayıda** farklı değer varken işe yarar. Başta `takip_no` gibi her satırda değişen bir sütun olsaydı atlayacak bir şey kalmazdı, Oracle bütün tabloyu okurdu.

> [!is] SKIP SCAN bir kurtarıcıdır, hedef değil
> Bu sorgu günde bir kez çalışan bir rapordaysa ayrı index kurmana gerek yok. Ekranın her açılışında çalışıyorsa `musteri_id` ile başlayan bir index daha az okur. Karar verirken yeni index'in her `INSERT`'te ödenecek bedelini de hesaba kat.

## İki index'i birbirine bağlamak

Peki istediğin sütunlar tek bir index'te değil de ikisine dağılmışsa? Müşteri aramaları için ayrı bir index kuralım ve iki sütun isteyelim:

```sql
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);
```

```plan Tablo yok, iki index var
SELECT musteri_id, ucret
FROM   arsiv
WHERE  musteri_id BETWEEN 1 AND 100
AND    ucret = 100
===
3: Birinci index'ten müşterisi 1 ile 100 arasında olan satırların adresleri geldi.
4: İkinci index'ten ücreti 100 olan satırların adresleri geldi.
2: İki liste **satır adresi** üzerinden birleştirildi. İkisinde de olan adres, iki şartı da sağlayan satırdır.
1: Oracle'ın kendi kurduğu geçici sonuç. Adı da öyle: `index$_join$`.
```

İki index de aynı satırı aynı `ROWID` ile gösterir. Oracle bunu ortak anahtar gibi kullandı, tabloya hiç gitmedi. Buna **index join** denir. `*` ya da index'lerde olmayan tek bir sütun istesen bu yol kapanırdı.

## Aynı sayıda satır, farklı masraf

Şimdi baştaki soruya gelelim. Tarihe de bir index koyup iki sorgu çalıştıralım. İkisi de aşağı yukarı bin yüz satır getiriyor:

```sql
CREATE INDEX arsiv_tarih_ix ON arsiv (kabul_tarihi);

SELECT COUNT(CASE WHEN kabul_tarihi >= DATE '2024-03-01'
                   AND kabul_tarihi <  DATE '2024-03-11' THEN 1 END) AS on_gun,
       COUNT(CASE WHEN musteri_id BETWEEN 1 AND 28 THEN 1 END)       AS yirmi_sekiz_musteri
FROM   arsiv;
```

```plan On günün kargoları: index
SELECT *
FROM   arsiv
WHERE  kabul_tarihi >= DATE '2024-03-01'
AND    kabul_tarihi <  DATE '2024-03-11'
===
2: On günlük aralık index'te bulundu.
1: Adreslerle tabloya gidildi. Bu kargolar arşive aynı günlerde girdiği için tabloda da birbirine yakın bloklarda duruyor. Sayı 600'e yakın görünüyor, çünkü aynı bloğa her dönüş yeniden sayılıyor. Gerçekte açılan blok yirmi kadar.
```

```plan Yirmi sekiz müşterinin kargoları: bütün tablo
SELECT *
FROM   arsiv
WHERE  musteri_id BETWEEN 1 AND 28
===
1: Satır sayısı neredeyse aynı, index de var. Yine de Oracle bütün tabloyu okudu.
```

Fark satırların **nerede durduğunda**. Kargolar tabloya geliş sırasıyla yazıldı. Aynı günün kargoları birkaç blokta toplanmış, bir müşterinin kargoları ise beş yıla, yani bütün tabloya saçılmış. Birinci sorgu hep aynı birkaç blok arasında dolaşıyor, ikincisi neredeyse her satır için tablonun başka bir köşesindeki bloğu açmak zorunda.

```cizim Komşu satırlar ve dağınık satırlar
boyut: 900 360
yazi: 40 40 | Tarih index'i: art arda gelen adresler hep aynı blokta
kutu: t1 40 60 200 k1 | Index | 1 Mart, 1 Mart, 1 Mart
kutu: tb1 420 60 130 k1 | Blok 2101 | üç satır da burada
kutu: tb2 580 60 130 bos | Blok 2102
kutu: tb3 740 60 130 bos | Blok 2103
ok: t1 tb1
yazi: 40 220 | Müşteri index'i: her adres başka blokta
kutu: m1 40 240 200 k2 | Index | 42, 42, 42
kutu: mb1 420 240 130 k2 | Blok 87 | bir satır
kutu: mb2 580 240 130 k2 | Blok 1490 | bir satır
kutu: mb3 740 240 130 k2 | Blok 3012 | bir satır
ok: m1 mb1
ok: mb1 mb2 kesik
ok: mb2 mb3 kesik
```

Oracle bu dağınıklığı bir sayıyla tutar: **clustering factor**. Index'i baştan sona okuyup sırayla her adrese gitsen, kaç kez blok değiştirmen gerekirdi?

```sql
SELECT i.index_name, i.clustering_factor, t.blocks AS tablo_blok, t.num_rows AS satir
FROM   user_indexes i
JOIN   user_tables t ON t.table_name = i.table_name
WHERE  i.table_name = 'ARSIV'
ORDER  BY i.clustering_factor;
```

Okumak kolay: sayı **blok sayısına** yakınsa satırlar index sırasıyla dizili, **satır sayısına** yakınsa darmadağınık. `arsiv_musteri_ix` neredeyse satır sayısı kadar, yani olabilecek en kötü yerde. `arsiv_tarih_ix` ortada: günler sırayla girmiş ama gün içindeki saatler karışık.

Oracle index yolunun masrafını kabaca şöyle hesaplar: *istenen oran × clustering factor*. Yirmi sekiz müşteri tablonun binde 5,6'sı. 199 binin binde 5,6'sı yaklaşık 1.100 blok eder ve bu, bütün tabloyu büyük lokmalarla okumaktan pahalıdır.

### Tabloyu başka sırayla dizmek

Clustering factor index'in değil, **tablonun** özelliğidir. Index'i silip yeniden kurmak onu değiştirmez. Değişmesi için satırların yeri değişmeli:

```sql
DROP TABLE IF EXISTS arsiv_musteri_sirali PURGE;
CREATE TABLE arsiv_musteri_sirali AS
SELECT * FROM arsiv ORDER BY musteri_id;

CREATE INDEX ams_musteri_ix ON arsiv_musteri_sirali (musteri_id);
CREATE INDEX ams_tarih_ix   ON arsiv_musteri_sirali (kabul_tarihi);

SELECT index_name, clustering_factor
FROM   user_indexes
WHERE  table_name = 'ARSIV_MUSTERI_SIRALI';
```

```plan Dokuz kat müşteri, onda bir masraf
SELECT *
FROM   arsiv_musteri_sirali
WHERE  musteri_id BETWEEN 1 AND 250
===
2: Yaklaşık on bin adres, hepsi yan yana.
1: Aynı müşterinin kargoları artık aynı blokta. On bin satır, birkaç yüz blokla geldi.
```

Bedava değil. Bir tablo tek bir sıraya dizilebilir. Müşteriye göre dizince bu sefer tarih index'inin sayısı tavana vurdu ve on günlük sorgu bütün tabloyu okumaya başladı:

```plan Bu sefer tarih kaybetti
SELECT *
FROM   arsiv_musteri_sirali
WHERE  kabul_tarihi >= DATE '2024-03-01'
AND    kabul_tarihi <  DATE '2024-03-11'
===
1: Aynı satırlar, aynı index. Ama satırlar artık müşteriye göre dizili olduğu için on günün kargoları bütün tabloya dağılmış.
```

Bu yüzden sırayı en sık çalışan, en çok satır okuyan sorgu belirler. Geceleri doldurulan bir rapor tablosunda bu, `INSERT … SELECT`'in sonuna eklenen tek bir `ORDER BY`'dır.

> [!bilgi] Yeni satırlar sıraya girmez
> Tabloyu bir kere dizdin. Sonradan eklenen kargolar boş yer neredeyse oraya yazılır, düzen zamanla bozulur. Satırı hep doğru yerinde tutan özel tablo türleri var, onlar [[74]]. bölümde.

### Oracle'ın fazla karamsar olduğu yer

Ortada kalan `arsiv_tarih_ix`'e geri dönelim. Oracle bu sayıyı sayarken yalnızca **bir önceki** bloğu hatırlar. Günün kargoları iki üç blok arasında gidip geliyorsa her gidişi yeni blok sayar. Oysa o bloklar bellekte, ikinci kez açmak neredeyse bedava. Oracle'a "son 16 bloğu hatırla" diyebilirsin:

```sql
BEGIN
  DBMS_STATS.SET_TABLE_PREFS(USER, 'ARSIV', 'TABLE_CACHED_BLOCKS', '16');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV', no_invalidate => FALSE);
END;
/

SELECT index_name, clustering_factor
FROM   user_indexes
WHERE  table_name = 'ARSIV'
ORDER  BY clustering_factor;
```

Tarih index'inin sayısı blok sayısına indi, müşterininki kıpırdamadı. Yani ayar gerçekten dağınık olanı saklamadı, yalnızca yanlış alarmı düzeltti. Tarihle ya da sıra numarasıyla büyüyen, birçok kullanıcının aynı anda yazdığı tablolarda işe yarar.

## Planda görünce ne anlarsın?

| Plan satırı | Ne oluyor | Ne zaman iyi |
|---|---|---|
| `INDEX UNIQUE SCAN` | tek değer, en fazla bir satır | anahtarla arama |
| `INDEX RANGE SCAN` | yan yana duran bir aralık | az satır, komşu satır |
| `INDEX SKIP SCAN` | baştaki sütun atlanarak arama | baştaki sütunda az değer varsa |
| `INDEX FULL SCAN` | bütün yapraklar, değer sırasıyla | sıralı sonuç istenince |
| `INDEX FAST FULL SCAN` | bütün bloklar, diskteki sırayla | saymak, toplamak, `DISTINCT` |
| `index$_join$` | iki index adres üzerinden birleşti | sütunlar iki index'e dağılmışsa |

Altı satırın son dördünde altta `TABLE ACCESS` yoksa sorgu tabloya hiç uğramamıştır.

```alistirma 73.1 Saymak için tabloyu okuma
soru:
`odev_73_kargo` tablosunun `musteri_id` sütununda `odev_73_musteri_ix` index'i var. Her kargonun bir müşterisi olduğu da belli. Yine de şu sorgu bütün tabloyu okuyor:

~~~
SELECT COUNT(*) FROM odev_73_kargo;
~~~

Sorguyu değiştirmeden ve **yeni index kurmadan** sayının index'ten gelmesini sağla.
ipucu: Oracle index'te eksik satır olabileceğinden çekiniyor. Hangi satırlar index'e yazılmıyordu?
ipucu: `ALTER TABLE … MODIFY …` ile sütunun boş kalamayacağını söyle.
tur: NESNE
nesne: odev_73_kargo
hazirlik:
DROP TABLE IF EXISTS odev_73_kargo PURGE;
CREATE TABLE odev_73_kargo AS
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
CREATE INDEX odev_73_musteri_ix ON odev_73_kargo (musteri_id);
cozum:
ALTER TABLE odev_73_kargo MODIFY musteri_id NOT NULL;
aciklama:
`NOT NULL` hem bir kural hem de Oracle'a verilmiş bir bilgidir. İş yerinde "boş olamaz" dediğin ama tabloda serbest bırakılmış sütunlar varsa, veriyi kontrol ettikten sonra bunu yazmak bedava bir hızlanma olabilir.
yanlis: İstatistik toplamak yetmez
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_73_KARGO', no_invalidate => FALSE);
END;
/
yanlis: Yanlış sütun
ALTER TABLE odev_73_kargo MODIFY ucret NOT NULL;
yanlis: Yeni index kurmak
CREATE INDEX odev_73_ikinci_ix ON odev_73_kargo (sube_id, 1);
test:
dogru('Sayı index''ten gelmeli', plan_metni('SELECT COUNT(*) FROM odev_73_kargo') LIKE '%INDEX FAST FULL SCAN ODEV_73_MUSTERI_IX%');
esit('Index sayısı değişmemeli', say(q'[SELECT COUNT(*) FROM user_indexes WHERE table_name = 'ODEV_73_KARGO']'), 1);
esit('Satırlar yerinde durmalı', say('SELECT COUNT(*) FROM odev_73_kargo'), 200000);
```

```alistirma 73.2 Sıralamadan sıralı
soru:
Şube ekranı bir şubenin kargolarını tarih sırasıyla listeliyor:

~~~
SELECT kabul_tarihi, musteri_id, ucret
FROM   odev_73_liste
WHERE  sube_id = 5
ORDER  BY kabul_tarihi;
~~~

Öyle bir `odev_73_liste_ix` index'i kur ki planda ne `TABLE ACCESS` ne de `SORT` kalsın.
ipucu: İki ayrı istek var. Tabloya gitmemek için dört sütun da index'te olmalı, sıralamamak için de doğru sırada durmalı.
ipucu: Önce eşitlikle aranan sütun, hemen arkasında sıralanan sütun, en sonda yalnızca gösterilenler.
tur: NESNE
nesne: odev_73_liste_ix
hazirlik:
DROP TABLE IF EXISTS odev_73_liste PURGE;
CREATE TABLE odev_73_liste AS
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
CREATE INDEX odev_73_liste_ix ON odev_73_liste (sube_id, kabul_tarihi, musteri_id, ucret);
aciklama:
5. şubenin kayıtları index'te yan yana duruyor, kendi içlerinde de tarihe göre dizili. Oracle okuduğu sırayla veriyor. Sonuna `FETCH FIRST 20 ROWS ONLY` eklense yalnızca birkaç blok okuyup dururdu.
yanlis: Tarih sona kalınca sıralamak gerekiyor
CREATE INDEX odev_73_liste_ix ON odev_73_liste (sube_id, musteri_id, ucret, kabul_tarihi);
yanlis: Sıra doğru ama iki sütun eksik
CREATE INDEX odev_73_liste_ix ON odev_73_liste (sube_id, kabul_tarihi);
yanlis: Tarih başta
CREATE INDEX odev_73_liste_ix ON odev_73_liste (musteri_id, sube_id, kabul_tarihi, ucret);
dogru: Gösterilen sütunların sırası fark etmez
CREATE INDEX odev_73_liste_ix ON odev_73_liste (sube_id, kabul_tarihi, ucret, musteri_id);
test:
dogru('Bu index kullanılmalı', plan_metni('SELECT kabul_tarihi, musteri_id, ucret FROM odev_73_liste WHERE sube_id = 5 ORDER BY kabul_tarihi') LIKE '%ODEV_73_LISTE_IX%');
dogru('Tabloya gidilmemeli', plan_metni('SELECT kabul_tarihi, musteri_id, ucret FROM odev_73_liste WHERE sube_id = 5 ORDER BY kabul_tarihi') NOT LIKE '%TABLE ACCESS%');
dogru('Sıralama yapılmamalı', plan_metni('SELECT kabul_tarihi, musteri_id, ucret FROM odev_73_liste WHERE sube_id = 5 ORDER BY kabul_tarihi') NOT LIKE '%SORT%');
```

```alistirma 73.3 Dağınıklığı kendin say
soru:
`odev_73_olcum` tablosunun `musteri_id` index'i için clustering factor'ı **kendin hesapla**. Sözlükten okumak yok.

Index sırası `musteri_id, ROWID`'dir. Bu sırayla yürürken bulunduğun blok bir öncekinden farklıysa bir say. İlk satır da bir blok açtığı için sayılır. Sonuç tek satır ve `blok_degisimi` adında tek sütun olsun.

Satırın hangi blokta olduğunu `DBMS_ROWID.ROWID_BLOCK_NUMBER(ROWID)` söyler.
ipucu: Her satırın yanına bir önceki satırın blok numarasını getir. Bunu yapan analitik fonksiyonu [[17]]. bölümden biliyorsun.
ipucu: İçeride `LAG(blok) OVER (ORDER BY musteri_id, adres)`, dışarıda `COUNT(CASE WHEN onceki IS NULL OR onceki <> blok THEN 1 END)`.
yasak: CLUSTERING_FACTOR => Sayıyı sözlükten okuma, kendin hesapla
hazirlik:
DROP TABLE IF EXISTS odev_73_olcum PURGE;
CREATE TABLE odev_73_olcum AS
SELECT level                       AS kargo_id,
       ORA_HASH(level, 99) + 1     AS musteri_id,
       RPAD('Kargo ', 80, '.')     AS notlar
FROM   dual CONNECT BY level <= 5000;
CREATE INDEX odev_73_olcum_ix ON odev_73_olcum (musteri_id);
baslangic:
SELECT ... AS blok_degisimi
FROM   ...
;
cozum:
SELECT COUNT(CASE WHEN onceki IS NULL OR onceki <> blok THEN 1 END) AS blok_degisimi
FROM  (SELECT blok,
              LAG(blok) OVER (ORDER BY musteri_id, adres) AS onceki
       FROM  (SELECT musteri_id,
                     ROWID AS adres,
                     DBMS_ROWID.ROWID_BLOCK_NUMBER(ROWID) AS blok
              FROM   odev_73_olcum));
aciklama:
Şimdi `SELECT clustering_factor FROM user_indexes WHERE index_name = 'ODEV_73_OLCUM_IX'` ile karşılaştır, aynı sayı çıkar. Artık bu sayının ne dediğini ezberden değil, hesabından biliyorsun.
yanlis: Bu, tablonun kaç blok olduğunu sayar. Index sırasıyla yürüyüp değişimleri saymalısın
SELECT COUNT(DISTINCT DBMS_ROWID.ROWID_BLOCK_NUMBER(ROWID)) AS blok_degisimi FROM odev_73_olcum;
yanlis: İlk satır unutulmuş
SELECT COUNT(CASE WHEN onceki <> blok THEN 1 END) AS blok_degisimi
FROM  (SELECT blok, LAG(blok) OVER (ORDER BY musteri_id, adres) AS onceki
       FROM  (SELECT musteri_id, ROWID AS adres, DBMS_ROWID.ROWID_BLOCK_NUMBER(ROWID) AS blok FROM odev_73_olcum));
```

```alistirma 73.4 Raporun istediği sıra
soru:
Müşteri raporu bir seferde 250 müşterinin bütün kargolarını çekiyor:

~~~
SELECT * FROM odev_73_rapor WHERE musteri_id BETWEEN 1 AND 250;
~~~

`odev_73_kaynak` tablosu her gece `odev_73_rapor`'a kopyalanıyor. `odev_73_rapor` tablosunu ve `musteri_id` üzerindeki `odev_73_rapor_ix` index'ini öyle kur ki bu sorgu bütün tabloyu okumak yerine index'i kullansın. Bütün satırlar ve sütunlar kopyalanmalı.
ipucu: On bin satır için index'in kazanması, o satırların tabloda yan yana durmasına bağlı.
ipucu: `CREATE TABLE … AS SELECT … ORDER BY …`, arkasından index.
tur: NESNE
nesne: odev_73_rapor
hazirlik:
DROP TABLE IF EXISTS odev_73_rapor PURGE;
DROP TABLE IF EXISTS odev_73_kaynak PURGE;
CREATE TABLE odev_73_kaynak AS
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
CREATE TABLE odev_73_rapor AS
SELECT * FROM odev_73_kaynak ORDER BY musteri_id;

CREATE INDEX odev_73_rapor_ix ON odev_73_rapor (musteri_id);
aciklama:
Aynı veriyi, aynı index'i, yalnızca farklı sırayla yazdın. Her gece baştan doldurulan rapor tablolarında bu düzen hiç bozulmaz.
yanlis: Geldiği sırayla kopyalamak
CREATE TABLE odev_73_rapor AS SELECT * FROM odev_73_kaynak;
CREATE INDEX odev_73_rapor_ix ON odev_73_rapor (musteri_id);
yanlis: Başka sütuna göre dizmek
CREATE TABLE odev_73_rapor AS SELECT * FROM odev_73_kaynak ORDER BY kabul_tarihi;
CREATE INDEX odev_73_rapor_ix ON odev_73_rapor (musteri_id);
yanlis: Yalnızca raporun bugünkü müşterileri
CREATE TABLE odev_73_rapor AS SELECT * FROM odev_73_kaynak WHERE musteri_id <= 250 ORDER BY musteri_id;
CREATE INDEX odev_73_rapor_ix ON odev_73_rapor (musteri_id);
dogru: Müşteri içinde bir de tarihe göre
CREATE TABLE odev_73_rapor AS SELECT * FROM odev_73_kaynak ORDER BY musteri_id, kabul_tarihi;
CREATE INDEX odev_73_rapor_ix ON odev_73_rapor (musteri_id);
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_73_rapor'), 200000);
esit('Kaynakla farkı olmamalı', say('SELECT COUNT(*) FROM (SELECT * FROM odev_73_kaynak MINUS SELECT * FROM odev_73_rapor)'), 0);
dogru('Rapor index''i kullanmalı', plan_metni('SELECT * FROM odev_73_rapor WHERE musteri_id BETWEEN 1 AND 250') LIKE '%INDEX RANGE SCAN ODEV_73_RAPOR_IX%');
```

```alistirma 73.5 Hangi index gereksiz?
soru:
`odev_73_depo` tablosunda iki index var: `odev_73_dm_ix` `(sube_id, musteri_id)` ve `odev_73_m_ix` `(musteri_id)`. Tabloya her gün çok satır yazılıyor ve her fazla index o yazmayı yavaşlatıyor. **Birini sil.** Ama şu iki sorgu da index kullanmaya devam etsin:

~~~
SELECT COUNT(*) FROM odev_73_depo WHERE sube_id = 5;
SELECT * FROM odev_73_depo WHERE musteri_id = 42;
~~~
ipucu: Her index için sor: bu giderse iki sorgudan hangisi ortada kalır?
ipucu: Baştaki sütunda yalnızca altı şube var. Oracle bunu atlayabiliyordu.
tur: NESNE
nesne: odev_73_dm_ix
hazirlik:
DROP TABLE IF EXISTS odev_73_depo PURGE;
CREATE TABLE odev_73_depo AS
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
CREATE INDEX odev_73_dm_ix ON odev_73_depo (sube_id, musteri_id);
CREATE INDEX odev_73_m_ix ON odev_73_depo (musteri_id);
cozum:
DROP INDEX odev_73_m_ix;
aciklama:
İkinci sorgu artık `INDEX SKIP SCAN` ile çalışıyor: birkaç blok fazla okuyor, karşılığında her `INSERT` bir index daha az güncelliyor. Müşteri sorgusu ekranda her saniye çalışsaydı terazi öbür yana yatardı.
yanlis: Birleşik index'i silmek şube sorgusunu ortada bırakır
DROP INDEX odev_73_dm_ix;
yanlis: İkisini de silmek
DROP INDEX odev_73_m_ix;
DROP INDEX odev_73_dm_ix;
yanlis: İkisini de bırakmak
SELECT COUNT(*) FROM odev_73_depo;
test:
esit('Tek index kalmalı', say(q'[SELECT COUNT(*) FROM user_indexes WHERE table_name = 'ODEV_73_DEPO']'), 1);
dogru('Şube sorgusu index kullanmalı', plan_metni('SELECT COUNT(*) FROM odev_73_depo WHERE sube_id = 5') LIKE '%INDEX RANGE SCAN%');
dogru('Müşteri sorgusu index kullanmalı', plan_metni('SELECT * FROM odev_73_depo WHERE musteri_id = 42') LIKE '%INDEX%SCAN%');
```
