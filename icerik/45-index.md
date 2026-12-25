---
no: 45
ad: Index: aradığını taramadan bulmak
kisim: 6
ozet: Aynı sorgu neden bir yerde anında, bir yerde dakikalarca sürer? Index nasıl çalışır, ne zaman işe yaramaz?
---
Buraya kadar hep şunu sorduk: sorgu **doğru mu**? Bu kısımda ikinci soruya geçiyoruz: sorgu **hızlı mı**?

Leylek Kargo tablolarında 60 kargo var. Orada yavaş sorgu yazmak imkânsız, çünkü Oracle hepsini göz açıp kapayana kadar okur. Farkı görmek için büyük bir tablo gerekiyor. Eski kargoların arşivini uyduralım: 200 bin satır.

```sql ad="200 bin satırlık arşiv"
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

SELECT * FROM arsiv WHERE arsiv_id <= 3;
```

`CONNECT BY level <= n` satır üretir ([[20]]. bölüm), `ORA_HASH` de aynı girdiye hep aynı "rastgele" sayıyı verir. Böylece senin tablon benimkiyle aynı olur.

## Oracle nasıl arar?

Oracle satırları tek tek değil, **blok** blok okur. Blok, diskteki 8 KB'lik bir sayfadır, içine onlarca satır sığar. Bir sorgunun ne kadar iş yaptığının en dürüst ölçüsü de okuduğu blok sayısıdır. Süre bilgisayardan bilgisayara değişir, blok sayısı pek değişmez.

Tek bir kargoyu arayalım. Aşağıdaki tablo Oracle'ın bu sorgu için izlediği yoldur, adına **çalışma planı** denir. Okumayı [[46]]. bölümde ayrıntısıyla öğreneceksin, şimdilik yalnızca son sütuna, **Blok**'a bak. Telefondaysan tabloyu parmağınla yana kaydır. İleri düğmesine basınca aynı sayılar tablonun altında da yazar:

```plan Index yokken: bütün tabloyu oku
SELECT * FROM arsiv
WHERE  takip_no = 'AR00123456'
===
1: Oracle aradığı kargonun nerede olduğunu bilmiyor. Tablonun başından sonuna kadar her bloğu okuyor, her satırda "bu mu?" diye soruyor. Üstelik kargoyu bulunca da durmuyor, çünkü aynı numaradan bir tane daha olabilir.
```

Bir satır için 3 binden fazla blok okundu. `TABLE ACCESS FULL`, yani **full table scan**, tam olarak bu demek.

## Kitabın arkasındaki dizin

Kalın bir kitapta "trigger" kelimesini ararken bütün sayfaları okumazsın. Arkadaki dizini açarsın: kelimeler alfabetik dizilmiştir, yanında sayfa numarası yazar. **Index** de budur. Seçtiğin sütunun değerlerini sıralı tutar, yanına da satırın adresini (`ROWID`) yazar.

```sql
CREATE UNIQUE INDEX arsiv_takip_ux ON arsiv (takip_no);
```

```plan Index varken: adresi bul, satıra git
SELECT * FROM arsiv
WHERE  takip_no = 'AR00123456'
===
2: Önce index'e bakılıyor. Kökten yaprağa üç blok okunuyor ve kargonun adresi bulunuyor. Numara benzersiz olduğu için arama orada bitiyor (`UNIQUE SCAN`).
1: Index'te yalnızca numara ve adres var, sorgu ise bütün sütunları istiyor. Oracle elindeki adresle tabloda doğrudan o bloğa gidiyor. Bir blok daha, iş tamam.
```

Üç binden fazla blok yerine dört blok. Sorgunun tek harfini değiştirmedik.

Index'in içi bir ağaca benzer. Adı **B-tree**. En üstte kök, altında dallar, en altta sıralı değerlerin durduğu yapraklar vardır:

```cizim Bir numarayı bulmak için ağaçta üç adım
boyut: 900 400
kutu: kok 335 40 230 k1 | Kök | 00123456 hangi dalda?
kutu: d1 60 140 220 bos | Dal | 00000001 … 00089999
kutu: d2 340 140 220 k1 | Dal | 00090000 … 00179999
kutu: d3 620 140 220 bos | Dal | 00180000 … 00200000
kutu: y1 180 260 225 bos | Yaprak | …00123120 … 00123454
kutu: y2 440 260 225 k1 | Yaprak | …00123455 … 00123790
kutu: t 745 260 135 k2 | Tablo bloğu | satırın kendisi
ok: kok d1 kesik
ok: kok d2
ok: kok d3 kesik
ok: d2 y1 kesik
ok: d2 y2
ok: y2 t | ROWID
yazi: 40 380 | Tablo on kat büyüse ağaç çoğu zaman yalnızca bir kat uzar. Index'in gücü burada.
```

Yaprakların birbirine sıralı bağlı olması ikinci bir güç verir: **aralık** aramak. İlk değeri bulup yana doğru okumak yeter.

```plan Aynı değerden çok satır: RANGE SCAN
SELECT * FROM arsiv
WHERE  takip_no LIKE 'AR0012345%'
===
2: `AR0012345` ile başlayan ilk yaprağa iniliyor, oradan yana doğru okunuyor. Desen bitince duruluyor.
1: Bulunan her adres için tabloya gidiliyor.
```

## Index her zaman kazandırmaz

Bir müşterinin kargolarını sık arıyoruz diyelim:

```sql
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);
```

```tahmin
Müşteri numaraları 1 ile 5000 arasında, kargolar eşit dağılmış. Aşağıdaki sorgu bu index'i kullanır mı?
~~~
SELECT * FROM arsiv
WHERE  musteri_id BETWEEN 1 AND 2500;
~~~
- Evet, WHERE'de index'li sütun var
* Hayır, bütün tabloyu okur
> Bu koşul tablonun yarısını istiyor: 100 bin satır. Index'le gidilse 100 bin kez "adresi al, tabloda o bloğa git" yapılırdı ve aynı bloklara defalarca dönülürdü. Bütün tabloyu baştan sona bir kere okumak çok daha ucuz. Kitapta her sayfada geçen bir kelimeyi dizinden aramazsın.
```

```plan Tek müşteri: index kazanır
SELECT * FROM arsiv
WHERE  musteri_id = 42
===
2: Yapraklarda 42 değerinin yan yana duran adresleri bulunuyor. Yalnızca üç blok.
1: Her adres için tabloya gidiliyor. Bu müşterinin kargoları beş yıla dağılmış, neredeyse her biri başka blokta. Asıl masraf burada.
```

```plan Müşterilerin yarısı: tablo taraması kazanır
SELECT * FROM arsiv
WHERE  musteri_id BETWEEN 1 AND 2500
===
1: Oracle iki yolun masrafını tahmin etti ve bütün tabloyu okumayı seçti. `TABLE ACCESS FULL` görünce hemen "kötü" deme.
```

Buna **seçicilik** denir: koşul tablonun ne kadar küçük bir parçasını istiyorsa index o kadar değerlidir. Kesin bir sınır yok, ama yüzde birkaçın üstünde index genellikle kaybeder.

## Index'i boşa çıkaran yazımlar

Index sütunun **olduğu gibi** değerlerini sıralar. Sütunu bir işlemin içine soktuğun anda o sıralamanın anlamı kalmaz.

```sql
CREATE INDEX arsiv_tarih_ix ON arsiv (kabul_tarihi);
CREATE UNIQUE INDEX arsiv_fis_ux ON arsiv (fis_no);
```

```plan Sütun fonksiyonun içinde
SELECT * FROM arsiv
WHERE  TRUNC(kabul_tarihi) = DATE '2024-03-05'
===
1: Index'te saatli tarihler sıralı, `TRUNC` edilmiş halleri değil. Oracle her satırda fonksiyonu çalıştırıp bakmak zorunda.
```

```plan Aynı soru, sütun çıplak
SELECT * FROM arsiv
WHERE  kabul_tarihi >= DATE '2024-03-05'
AND    kabul_tarihi <  DATE '2024-03-06'
===
2: Aralığın başına in, sonuna kadar yana oku.
1: Aynı güne ait satırlar tabloya da arka arkaya yazılmış, o yüzden az sayıda blok dolaşılıyor.
```

İkisi aynı 110 satırı getirir. [[6]]. bölümde tarih aralığını böyle yazmayı alışkanlık edin dememizin sebebi buydu.

Daha sinsi olanı, fonksiyonu senin yazmadığın durumdur. `fis_no` bir metin sütunu:

```plan Tırnak unutulunca
SELECT * FROM arsiv
WHERE  fis_no = 623456
===
1: Metin ile sayı karşılaştırılamaz, Oracle sütunu gizlice sayıya çevirir. Elenen satırındaki `TO_NUMBER` senin eserin değil, ama index'i yine boşa çıkarıyor.
```

| Yazım | Neden index'e uymaz | Yerine |
|---|---|---|
| `TRUNC(tarih) = …` | sütun fonksiyonda | tarih aralığı |
| `metin_sutun = 123` | gizli dönüşüm | `metin_sutun = '123'` |
| `ucret * 1.2 > 300` | sütun işlemde | `ucret > 300 / 1.2` |
| `ad LIKE '%kitap'` | başı belli değil | metin arama, [[60]]. bölüm |
| `sutun <> 'X'` | neredeyse her satır uyar | çoğu zaman yapacak bir şey yok |
| `sutun IS NULL` | tümü NULL olan satır B-tree'ye girmez | `(sutun, 0)` gibi iki parçalı index |

> [!is] İş yerinde
> "Bu sorgu dün hızlıydı" şikâyetinde önce şuna bak: WHERE'deki sütunlardan biri fonksiyonun içinde mi, metin sütunu sayıyla mı karşılaştırılıyor? Uygulama kodunda parametrenin tipi yanlışsa da aynı gizli dönüşüm olur.

## Fonksiyonun kendisini index'lemek

Bazen sütunu çıplak bırakamazsın. Aylık rapor hep `TO_CHAR(kabul_tarihi, 'YYYY-MM')` ile arıyorsa ve raporu değiştiremiyorsan, index'i de o ifadeye kurarsın. Adı **function-based index**:

```sql
CREATE INDEX arsiv_ay_ix ON arsiv (TO_CHAR(kabul_tarihi, 'YYYY-MM'), durum);
```

```plan İfade birebir aynıysa kullanılır
SELECT COUNT(*) FROM arsiv
WHERE  TO_CHAR(kabul_tarihi, 'YYYY-MM') = '2024-03'
AND    durum = 'KAYIP'
===
2: Aranan ifade, index'teki ifadenin aynısı. Doğrudan o yaprağa iniliyor. (`SYS_NC…`, Oracle'ın bu ifade için tuttuğu gizli sütunun adı.)
1: Sayım yapılıyor. Tabloya hiç gidilmedi, çünkü sorgunun istediği her şey index'in içinde.
```

Son cümle önemli: sorgunun bütün sütunları index'te varsa tabloya gitmeye gerek kalmaz. Buna **covering index** denir ve okumayı bir basamak daha ucuzlatır.

## Birden çok sütun: sıra önemli

`(sube_id, kabul_tarihi)` üzerine kurulan index, telefon rehberi gibidir: önce soyada, aynı soyadlar içinde ada göre dizili. Soyadı biliyorsan hızlısın. Yalnızca adı biliyorsan rehber işine yaramaz.

```sql
CREATE INDEX arsiv_sube_tarih_ix ON arsiv (sube_id, kabul_tarihi);
```

```plan İki sütun birlikte
SELECT * FROM arsiv
WHERE  sube_id = 7
AND    kabul_tarihi >= DATE '2024-03-05'
AND    kabul_tarihi <  DATE '2024-03-06'
===
2: Önce şube 7'nin bölümüne, onun içinde 5 Mart'ın başına iniliyor. Okunan her index satırı işe yarıyor.
1: Yalnızca eşleşen satırlar için tabloya gidiliyor.
```

Kural kısa: **önce eşitlikle aradığın sütun, sonra aralıkla aradığın.** Tersini kursaydık `(kabul_tarihi, sube_id)`, o günün bütün şubeleri okunup yedinin dışındakiler elenecekti.

> [!bilgi] Her sütuna ayrı index kurmak bunun yerini tutmaz
> İki sütunla birlikte arıyorsan iki ayrı index çoğu zaman tek bir ikili index kadar iyi değildir. Öte yandan `(sube_id, kabul_tarihi)` varsa yalnızca `(sube_id)` üzerine ayrıca index kurmana da genellikle gerek yoktur.

## Bedeli var

Index okumayı hızlandırır, yazmayı yavaşlatır. Tabloya eklenen her satır için bütün index'lere de bir satır eklenir. Aynı 10 bin satırı index'siz ve index'li bir tabloya yazıp Oracle'ın günlüğe (redo) ne kadar kayıt düştüğünü ölçelim:

```plsql
CREATE TABLE yuk_0 AS SELECT * FROM arsiv WHERE 1 = 0;
CREATE TABLE yuk_4 AS SELECT * FROM arsiv WHERE 1 = 0;
CREATE INDEX yuk_i1 ON yuk_4 (takip_no);
CREATE INDEX yuk_i2 ON yuk_4 (musteri_id);
CREATE INDEX yuk_i3 ON yuk_4 (kabul_tarihi);
CREATE INDEX yuk_i4 ON yuk_4 (sube_id, durum);

DECLARE
  FUNCTION redo RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT m.value INTO v
    FROM   v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
    WHERE  n.name = 'redo size';
    RETURN v;
  END;

  PROCEDURE olc(p_tablo VARCHAR2) IS
    v_once NUMBER := redo;
  BEGIN
    EXECUTE IMMEDIATE 'INSERT INTO ' || p_tablo || ' SELECT * FROM arsiv WHERE arsiv_id <= 10000';
    DBMS_OUTPUT.PUT_LINE(p_tablo || ': ' || ROUND((redo - v_once) / 1024) || ' KB');
    ROLLBACK;
  END;
BEGIN
  olc('yuk_0');
  olc('yuk_4');
END;
/
DROP TABLE yuk_0 PURGE;
DROP TABLE yuk_4 PURGE;
```

O yüzden "ne olur ne olmaz" diye index kurulmaz. Kurarken de, silerken de ölç.

- `PRIMARY KEY` ve `UNIQUE` kısıtları kendi index'ini kendisi kurar. Ayrıca kurma.
- `FOREIGN KEY` index **kurmaz**. Üst tablodan satır siliyor ya da anahtarını değiştiriyorsan o sütuna index koy, yoksa hem yavaşlar hem de alt tablo gereksiz yere kilitlenir.
- Çok az farklı değeri olan sütunlarda (`durum` gibi) veri ambarlarında **bitmap index** kullanılır. Satır satır güncellenen canlı tablolarda kullanma: bir satırı değiştiren, binlercesini kilitler.

> [!bilgi] Lisansına bak
> Bitmap index yalnızca Enterprise Edition'da vardır, Standard Edition'da yoktur. Bu bölümde kurduğun index'lerin hepsi ikisinde de açıktır.

## Silmeden önce görünmez yap

Kullanılmadığını sandığın bir index'i hemen silme. Görünmez yap, bir süre bekle, kimse şikâyet etmezse sil. Oracle görünmez index'i güncellemeye devam eder ama planlarda kullanmaz. Geri açmak bir saniye sürer, yeniden kurmak saatler sürebilir.

```sql
ALTER INDEX arsiv_ay_ix INVISIBLE;

SELECT index_name, visibility, uniqueness, leaf_blocks
FROM   user_indexes
WHERE  table_name = 'ARSIV'
ORDER  BY index_name;
```

Hangi index'in ne zaman kullanıldığını da Oracle zaten yazıyor: `DBA_INDEX_USAGE` görünümünde her index için kaç kez okunduğu ve son kullanım zamanı var. Kayıtlar belirli aralıklarla yazıldığı için yeni kullandığın bir index orada hemen görünmeyebilir.

```alistirma 45.1 Doğru sütun sırası
soru:
Aşağıdaki sorgu günde yüzlerce kez çalışıyor. Onun için `odev_45_ix` adında **tek** bir index kur. Sütunları doğru sırala.

~~~
SELECT takip_no, ucret
FROM   arsiv
WHERE  durum = 'IADE'
AND    musteri_id = 42
AND    kabul_tarihi >= DATE '2023-01-01';
~~~

İki sütun eşitlikle, bir sütun aralıkla aranıyor. Yanlış kurarsan `DROP INDEX odev_45_ix;` deyip yeniden dene.
ipucu: Eşitlikle aranan sütunlar önce, aralıkla aranan sütun en sona gelir.
ipucu: `CREATE INDEX odev_45_ix ON arsiv (…, …, kabul_tarihi)`. İlk ikisinin kendi arasındaki sırası bu sorgu için fark etmez.
tur: NESNE
nesne: odev_45_ix
hazirlik:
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
cozum:
CREATE INDEX odev_45_ix ON arsiv (musteri_id, durum, kabul_tarihi);
aciklama:
Eşitlikler `musteri_id = 42` ve `durum = 'IADE'` index'in tek bir köşesini gösterir. Aralık da o köşenin içinde sıralı durur. `kabul_tarihi` başta olsaydı üç yılın bütün satırları okunup elenecekti.
yanlis: Tarih başta
CREATE INDEX odev_45_ix ON arsiv (kabul_tarihi, musteri_id, durum);
yanlis: Durum eksik
CREATE INDEX odev_45_ix ON arsiv (musteri_id, kabul_tarihi);
test:
esit('Index üç sütunlu olmalı', say(q'[SELECT COUNT(*) FROM user_ind_columns WHERE index_name = 'ODEV_45_IX']'), 3);
esit('KABUL_TARIHI en sonda olmalı', say(q'[SELECT MAX(column_position) FROM user_ind_columns WHERE index_name = 'ODEV_45_IX' AND column_name = 'KABUL_TARIHI']'), 3);
esit('MUSTERI_ID ve DURUM başta olmalı', say(q'[SELECT COUNT(*) FROM user_ind_columns WHERE index_name = 'ODEV_45_IX' AND column_name IN ('MUSTERI_ID','DURUM') AND column_position <= 2]'), 2);
dogru('Sorgu bu index''i kullanmalı', plan_metni(q'[SELECT takip_no, ucret FROM arsiv WHERE durum = 'IADE' AND musteri_id = 42 AND kabul_tarihi >= DATE '2023-01-01']') LIKE '%INDEX RANGE SCAN ODEV_45_IX%');
dogru: Eşitlikler öbür sırayla
CREATE INDEX odev_45_ix ON arsiv (durum, musteri_id, kabul_tarihi);
```

```alistirma 45.2 Fonksiyonu sütundan kurtar
soru:
Aşağıdaki sorgu index'i olduğu halde bütün tabloyu okuyor. Aynı satırları getiren ama index'i kullanabilen halini `hafta_arsivi` adında bir **görünüm** olarak kaydet.

~~~
SELECT arsiv_id, takip_no, ucret
FROM   arsiv
WHERE  TRUNC(kabul_tarihi, 'IW') = DATE '2024-03-04';
~~~

`TRUNC(tarih, 'IW')` o haftanın pazartesisini verir. Yani 4 Mart 2024 Pazartesi günü başlayan hafta isteniyor.
ipucu: Sütunu fonksiyonun içinden çıkar. Haftanın ilk anını ve bittiği anı iki ayrı şart olarak yaz.
ipucu: Hafta 4 Mart'ın ilk anında başlar, 11 Mart'ın ilk anından hemen önce biter: `kabul_tarihi >= … AND kabul_tarihi < …`
tur: NESNE
nesne: hafta_arsivi
baslangic:
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv
WHERE  ...
;
hazirlik:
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
DROP INDEX IF EXISTS odev_45_tarih_ix;
DROP INDEX IF EXISTS arsiv_tarih_ix;
CREATE INDEX odev_45_tarih_ix ON arsiv (kabul_tarihi);
cozum:
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv
WHERE  kabul_tarihi >= DATE '2024-03-04'
AND    kabul_tarihi <  DATE '2024-03-11';
aciklama:
`<= DATE '2024-03-10'` yazsaydın 10 Mart'ın gündüzü dışarıda kalırdı, çünkü o tarih gece yarısını gösterir.

Bir hafta yerine bir **ay** isteseydin Oracle büyük ihtimalle index'i bırakıp bütün tabloyu okurdu. Denemek istersen DBeaver'da sorgunun üstünde `Ctrl+Shift+E` ile planına bak. Seçicilik tam olarak budur.
yanlis: 10 Mart'ın gündüzü eksik
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret FROM arsiv
WHERE  kabul_tarihi BETWEEN DATE '2024-03-04' AND DATE '2024-03-10';
yanlis: Fonksiyon hâlâ sütunda
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret FROM arsiv
WHERE  TO_CHAR(kabul_tarihi, 'IYYY-IW') = '2024-10';
yanlis: 11 Mart'ın ilk anı da giriyor
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret FROM arsiv
WHERE  kabul_tarihi BETWEEN DATE '2024-03-04' AND DATE '2024-03-11';
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM hafta_arsivi'), say(q'[SELECT COUNT(*) FROM arsiv WHERE TRUNC(kabul_tarihi, 'IW') = DATE '2024-03-04']'));
esit('Ücret toplamı', say('SELECT SUM(ucret) FROM hafta_arsivi'), say(q'[SELECT SUM(ucret) FROM arsiv WHERE TRUNC(kabul_tarihi, 'IW') = DATE '2024-03-04']'));
dogru('Tarih index''i aralık olarak taranmalı', plan_metni('SELECT * FROM hafta_arsivi') LIKE '%INDEX RANGE SCAN ODEV_45_TARIH_IX%');
---
INSERT INTO arsiv (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-1, 'X1', 1, TO_DATE('2024-03-04 00:00:00', 'YYYY-MM-DD HH24:MI:SS'));
INSERT INTO arsiv (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-2, 'X2', 1, TO_DATE('2024-03-10 23:59:59', 'YYYY-MM-DD HH24:MI:SS'));
INSERT INTO arsiv (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-3, 'X3', 1, TO_DATE('2024-03-11 00:00:00', 'YYYY-MM-DD HH24:MI:SS'));
esit('4 Mart 00:00''da gelen kargo haftaya girmeli', say('SELECT COUNT(*) FROM hafta_arsivi WHERE arsiv_id = -1'), 1);
esit('10 Mart 23:59:59''da gelen kargo haftaya girmeli', say('SELECT COUNT(*) FROM hafta_arsivi WHERE arsiv_id = -2'), 1);
esit('11 Mart 00:00''da gelen kargo haftaya girmemeli', say('SELECT COUNT(*) FROM hafta_arsivi WHERE arsiv_id = -3'), 0);
dogru: Son saniyeye kadar BETWEEN
CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret FROM arsiv
WHERE  kabul_tarihi BETWEEN DATE '2024-03-04' AND TO_DATE('2024-03-10 23:59:59', 'YYYY-MM-DD HH24:MI:SS');
```

```alistirma 45.3 Son dört hane
soru:
Şubeler kargoyu takip numarasının son dört hanesiyle arıyor:

~~~
SELECT * FROM arsiv WHERE SUBSTR(takip_no, -4) = '3456';
~~~

Sorguyu değiştiremiyorsun, uygulamanın içinde gömülü. Bu aramayı hızlandıran `odev_45_son4_ix` index'ini kur.
ipucu: Index'i sütuna değil, sorgudaki ifadeye kur. İfade harfi harfine aynı olmalı.
ipucu: Sütun adı yerine ifadeyi yaz: `… ON arsiv (SUBSTR(takip_no, -4))`
tur: NESNE
nesne: odev_45_son4_ix
hazirlik:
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
DROP INDEX IF EXISTS odev_45_son4_ix;
cozum:
CREATE INDEX odev_45_son4_ix ON arsiv (SUBSTR(takip_no, -4));
aciklama:
Function-based index'in bedeli, ifadenin her INSERT ve UPDATE'te hesaplanmasıdır. Kullandığın fonksiyon aynı girdiye hep aynı sonucu vermek zorundadır, `SYSDATE` içeren bir ifadeye index kurulamaz.
yanlis: Düz sütuna index
CREATE INDEX odev_45_son4_ix ON arsiv (takip_no, 1);
yanlis: Sonuç bu tabloda aynı ama ifade sorgudakiyle aynı değil
CREATE INDEX odev_45_son4_ix ON arsiv (SUBSTR(takip_no, 7, 4));
test:
dogru('Sorgu bu index''i kullanmalı', plan_metni(q'[SELECT * FROM arsiv WHERE SUBSTR(takip_no, -4) = '3456']') LIKE '%INDEX RANGE SCAN ODEV_45_SON4_IX%');
```

```alistirma 45.4 Tabloya hiç gitmeden
soru:
Müşteri ekranı her açılışta şunu çalıştırıyor:

~~~
SELECT SUM(ucret) FROM arsiv WHERE musteri_id = 42;
~~~

Bu sorgunun **tabloya hiç uğramadan**, yalnızca index'ten cevaplanmasını sağla. Index'in adı `odev_45_kapsayan_ix` olsun.
ipucu: Sorguda iki sütun geçiyor. İkisi de index'te olursa tabloya gerek kalmaz.
ipucu: Aranan sütun başta, toplanan sütun arkasında: `(musteri_id, ucret)`
tur: NESNE
nesne: odev_45_kapsayan_ix
hazirlik:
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
DROP INDEX IF EXISTS odev_45_kapsayan_ix;
cozum:
CREATE INDEX odev_45_kapsayan_ix ON arsiv (musteri_id, ucret);
aciklama:
Tabloya gidiş, tek müşteri için yaklaşık elli blok tutuyordu. Bu index'le iki üç blok yeter. Karşılığında index biraz daha büyük oldu.
yanlis: Yalnızca aranan sütun
CREATE INDEX odev_45_kapsayan_ix ON arsiv (musteri_id, 0);
yanlis: Aranan sütun ikinci sırada
CREATE INDEX odev_45_kapsayan_ix ON arsiv (ucret, musteri_id);
test:
dogru('Index aralık olarak taranmalı', plan_metni('SELECT SUM(ucret) FROM arsiv WHERE musteri_id = 42') LIKE '%INDEX RANGE SCAN ODEV_45_KAPSAYAN_IX%');
dogru('Planda tabloya erişim olmamalı', plan_metni('SELECT SUM(ucret) FROM arsiv WHERE musteri_id = 42') NOT LIKE '%TABLE ACCESS%');
dogru: Arkasında bir sütun daha var
CREATE INDEX odev_45_kapsayan_ix ON arsiv (musteri_id, ucret, sube_id);
```
