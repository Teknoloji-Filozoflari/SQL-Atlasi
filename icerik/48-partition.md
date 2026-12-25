---
no: 48
ad: Partition: büyük tabloyu bölmek
kisim: 6
ozet: Tek tabloyu içeriden parçalara ayırmak, sorgunun yalnızca ilgili parçayı okumasını sağlamak ve eski veriyi saniyede atmak.
---
Bazı tablolar hep büyür: hareketler, loglar, satışlar. Beş yıl sonra içinde yüz milyonlarca satır vardır ama sorguların çoğu son ayı ister. **Partition**, tabloyu bir sütuna göre parçalara böler. Dışarıdan hâlâ tek tablodur, sorgularını değiştirmezsin. İçeride her parça ayrı durur.

```cizim Bir tablo, aylık parçalar
boyut: 900 300
yazi: 30 40 | Sorgu: 10 Mart ile 20 Mart arası
kutu: tablo 30 120 150 k1 | ARSIV_AYLIK | tek tablo görünür
kutu: p1 280 60 170 bos | Ocak 2024 | okunmaz
kutu: p2 280 120 170 bos | Şubat 2024 | okunmaz
kutu: p3 280 180 170 k2 | Mart 2024 | okunur
kutu: p4 280 240 170 bos | Nisan 2024 | okunmaz
kutu: sonuc 620 180 170 k3 | Sonuç | on günün satırları
ok: tablo p1 kesik
ok: tablo p2 kesik
ok: tablo p3
ok: tablo p4 kesik
ok: p3 sonuc | 1 parça
```

> [!bilgi] Lisansına bak
> Partition, kurumsal sürümde (Enterprise Edition) ayrıca satın alınan bir seçenektir, Standard Edition'da yoktur. Öğrenirken kullandığın Free sürümünde ve Oracle'ın bulut servislerinin çoğunda açıktır. İş yerinde kullanmadan önce veritabanı yöneticine sor.

## Aylık parçalara böl

```sql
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

DROP TABLE IF EXISTS arsiv_aylik PURGE;

CREATE TABLE arsiv_aylik
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(
  PARTITION p_2021_01 VALUES LESS THAN (DATE '2021-02-01')
)
AS SELECT * FROM arsiv;
```

`RANGE` "aralığa göre böl" demek, `kabul_tarihi` **partition anahtarı**. İlk parçayı elle verdik: 1 Şubat 2021'den **küçük** olanlar. `INTERVAL` satırı gerisini Oracle'a bırakıyor: yeni bir aya ait ilk satır geldiğinde o ayın parçasını kendisi açar.

```sql satir=5
SELECT partition_name, partition_position, high_value
FROM   user_tab_partitions
WHERE  table_name = 'ARSIV_AYLIK'
ORDER  BY partition_position;

SELECT COUNT(*) AS mart_2024
FROM   arsiv_aylik PARTITION FOR (DATE '2024-03-15');
```

Kendiliğinden açılan parçaların adı `SYS_P…` diye gider ve sende farklı çıkar. Adla uğraşma, `PARTITION FOR (tarih)` "bu tarihin düştüğü parça" demektir.

## Yalnızca gereken parçayı okumak

Asıl kazanç burada. Optimizer `WHERE`'e bakıp ilgisiz parçaları baştan eler. Adı **partition pruning** (budama).

```plan Bölünmemiş tablo
SELECT COUNT(*), SUM(ucret)
FROM   arsiv
WHERE  kabul_tarihi >= DATE '2024-03-01'
AND    kabul_tarihi <  DATE '2024-04-01'
===
2: Bir ay için beş yılın tamamı okunuyor.
1: 3.410 satır toplanıyor.
```

```plan Aylık parçalara bölünmüş tablo
SELECT COUNT(*), SUM(ucret)
FROM   arsiv_aylik
WHERE  kabul_tarihi >= DATE '2024-03-01'
AND    kabul_tarihi <  DATE '2024-04-01'
===
3: Yine baştan sona okuma, ama yalnızca 39 numaralı parçada. `FULL` yazısı seni korkutmasın.
2: `PARTITION RANGE SINGLE`: tek parça yetti. "Elenen" satırı yok, çünkü parçanın tamamı zaten Mart.
1: Toplam. 3 bin küsur blok yerine 57.
```

Index kurmadık, sorguyu değiştirmedik. Bir ayın satırları yan yana durduğu için index'ten bile ucuz.

### Budamayı bozan yazım

[[45]]. bölümdeki kural burada da geçerli: sütunu fonksiyona sokma.

```plan Fonksiyon budamayı bozar
SELECT COUNT(*), SUM(ucret)
FROM   arsiv_aylik
WHERE  TO_CHAR(kabul_tarihi, 'YYYY-MM') = '2024-03'
===
3: **Kez** 60: parçaların hepsi tek tek okundu. Oracle `TO_CHAR`'ın sonucuna bakmadan hangi parçada olduğunu bilemez.
2: `PARTITION RANGE ALL`. Partition'lı tabloda bunu görürsen `WHERE`'e bak.
1: Sonuç aynı, okunan veri 60 katı.
```

```tahmin
`arsiv_aylik` için şu sorgu kaç parça okur?
~~~
SELECT * FROM arsiv_aylik
WHERE  takip_no = 'AR00000001';
~~~
- 1
* Hepsini
- Hiçbirini
> `WHERE`'de `kabul_tarihi` yok. Oracle bu takip numarasının hangi ayda olduğunu bilmez, hepsine bakar. Partition yalnızca **anahtar sütunla** sorduğunda kazandırır. Bu yüzden anahtarı seçerken "bu tablo en çok neyle sorgulanıyor?" diye sorarsın.
```

## Bölme çeşitleri

| Çeşit | Neye göre | Ne zaman |
|---|---|---|
| `RANGE` | aralık | tarih, neredeyse her zaman ilk tercih |
| `RANGE` + `INTERVAL` | aralık, parçalar kendiliğinden açılır | sürekli büyüyen tarihli tablo |
| `LIST` | değer listesi | bölge, ülke, durum |
| `HASH` | karma değer | doğal bir bölme yoksa, yükü eşit dağıtmak için |
| Bileşik | önce biri, içinde öteki | ay ay böl, her ayı şubelere ayır |

```sql ad="Listeye göre bölmek"
DROP TABLE IF EXISTS sube_bolgeli PURGE;

CREATE TABLE sube_bolgeli
PARTITION BY LIST (bolge) AUTOMATIC
(
  PARTITION p_marmara VALUES ('Marmara')
)
AS SELECT * FROM sube;

SELECT partition_name, high_value
FROM   user_tab_partitions
WHERE  table_name = 'SUBE_BOLGELI';
```

`AUTOMATIC`, listelerin `INTERVAL`'ıdır: yeni bir bölge gelince parçası kendiliğinden açılır.

## Eski veriyi atmak

Beş yıllık tablodan bir ayı silmek istiyorsun. `DELETE` her satırı tek tek siler, geri alınabilsin diye hepsini ayrıca not eder. Parçayı atmak ise çekmeceyi boşaltmak yerine çekmecenin kendisini çıkarıp atmaktır:

```plsql
DECLARE
  v_once NUMBER;

  FUNCTION kayit RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT m.value INTO v
    FROM   v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
    WHERE  n.name = 'redo size';
    RETURN v;
  END;
BEGIN
  v_once := kayit;
  DELETE FROM arsiv_aylik
  WHERE  kabul_tarihi >= DATE '2021-02-01' AND kabul_tarihi < DATE '2021-03-01';
  DBMS_OUTPUT.PUT_LINE('DELETE:         ' || ROUND((kayit - v_once) / 1024) || ' KB kayıt');
  COMMIT;

  v_once := kayit;
  EXECUTE IMMEDIATE
    'ALTER TABLE arsiv_aylik DROP PARTITION FOR (DATE ''2021-03-15'')';
  DBMS_OUTPUT.PUT_LINE('DROP PARTITION: ' || ROUND((kayit - v_once) / 1024) || ' KB kayıt');
END;
/
```

Ölçtüğümüz şey **redo**, yani Oracle'ın yaptığı işi diske not ederken yazdığı miktar. İkisi de 3 bin küsur satır attı. Satır sayısı arttıkça `DELETE`'in kaydı da artar, `DROP PARTITION`'ınki aşağı yukarı aynı kalır.

> [!dikkat] DROP PARTITION geri alınmaz
> DDL'dir, `COMMIT` beklemez, `ROLLBACK` geri getirmez. Çalıştırmadan önce `SELECT COUNT(*), MIN(…), MAX(…) FROM tablo PARTITION FOR (…)` ile neyi attığına bak.

## Index'ler: local ve global

Bölünmüş bir tablonun index'i de iki türlü kurulabilir:

- **Local:** her parçanın kendi küçük index'i olur. Parça atılınca index'i de onunla gider.
- **Global:** bütün tablo için tek index. Parçaya bakmadan arayabilir ama bir parçayı atınca içindeki adresler boşa düşer.

```sql
CREATE INDEX arsiv_aylik_musteri_ix ON arsiv_aylik (musteri_id) LOCAL;
CREATE INDEX arsiv_aylik_fis_ix     ON arsiv_aylik (fis_no);

ALTER TABLE arsiv_aylik DROP PARTITION FOR (DATE '2021-04-15');

SELECT index_name, partitioned, status
FROM   user_indexes
WHERE  table_name = 'ARSIV_AYLIK';
```

Global index `UNUSABLE` oldu: duruyor ama işe yaramıyor. Fiş numarasıyla arayan ekranlar bir anda bütün tabloyu okumaya başlar. Sabah gelen "sistem yavaşladı" telefonunun bir başka klasiği. Önlemi iki kelime:

```sql
ALTER INDEX arsiv_aylik_fis_ix REBUILD;

ALTER TABLE arsiv_aylik DROP PARTITION FOR (DATE '2021-05-15') UPDATE INDEXES;

SELECT index_name, partitioned, status
FROM   user_indexes
WHERE  table_name = 'ARSIV_AYLIK';
```

Local index'te durum `N/A` yazar, çünkü her parçanın kendi durumu vardır. Ona `user_ind_partitions`'tan bakılır.

Peki hangisi? Sorgun partition anahtarını da kullanıyorsa **local**. Anahtar olmadan tek bir kayıt arıyorsan (fiş numarası, takip numarası) **global**. Local index'le o sorgu 60 küçük index'e tek tek bakar.

## Bir ayı tek hamlede içeri almak

Gece yüklemesini doğrudan büyük tabloya yazmak yerine yanda bir tabloya yazıp, kontrol edip, hazır olunca **yer değiştirebilirsin**. Satırlar kopyalanmaz, yalnızca etiketler değişir:

```sql
DROP TABLE IF EXISTS gelen_ocak PURGE;
CREATE TABLE gelen_ocak FOR EXCHANGE WITH TABLE arsiv_aylik;

INSERT INTO gelen_ocak
SELECT 900000 + level, 'YN' || TO_CHAR(level, 'FM00000000'), 'YN' || level,
       42, 5, 'TESLIM', DATE '2026-01-10', 100, 'Gece yüklemesi'
FROM   dual CONNECT BY level <= 1000;
COMMIT;

CREATE INDEX gelen_ocak_ix ON gelen_ocak (musteri_id);

LOCK TABLE arsiv_aylik PARTITION FOR (DATE '2026-01-10') IN SHARE MODE;

ALTER TABLE arsiv_aylik
  EXCHANGE PARTITION FOR (DATE '2026-01-10') WITH TABLE gelen_ocak
  INCLUDING INDEXES UPDATE INDEXES;

SELECT (SELECT COUNT(*) FROM arsiv_aylik PARTITION FOR (DATE '2026-01-10')) AS tabloda,
       (SELECT COUNT(*) FROM gelen_ocak)                                    AS yan_tabloda
FROM   dual;
```

`LOCK TABLE` satırı garip görünebilir. Ocak 2026 parçası henüz yoktu, o satır parçayı açtırıyor.

## Var olan tabloyu bölmek

Tabloyu yeniden kurman gerekmez. `ONLINE` yazarsan bölünürken kullanıcılar çalışmaya devam eder:

```sql
ALTER TABLE arsiv MODIFY
  PARTITION BY RANGE (kabul_tarihi) INTERVAL (NUMTOYMINTERVAL(1, 'YEAR'))
  (PARTITION p_2021 VALUES LESS THAN (DATE '2022-01-01'))
  ONLINE;

SELECT partition_position, high_value
FROM   user_tab_partitions
WHERE  table_name = 'ARSIV'
ORDER  BY partition_position;
```

Bir sınır daha var. Partition anahtarını değiştiren `UPDATE`, satırı başka parçaya taşımak demektir ve varsayılan olarak yasaktır:

```sql hata
UPDATE arsiv
SET    kabul_tarihi = DATE '2025-05-05'
WHERE  arsiv_id = 1;
```

Gerekiyorsa `ALTER TABLE arsiv ENABLE ROW MOVEMENT` ile açılır. Ama anahtar sık değişiyorsa muhtemelen yanlış sütunu seçmişsindir.

> [!is] Ne zaman bölmeye değmez?
> Tablo birkaç gigabayttan küçükse iyi bir index çoğu zaman yeter. Partition'ı iki şeyden en az biri varsa düşün: sorguların çoğu tek bir döneme bakıyor ya da eski veriyi düzenli olarak atman gerekiyor.

```alistirma 48.1 Kargoları aylara böl
soru:
`gonderi` tablosunun `gonderi_id`, `takip_no`, `kabul_tarihi` ve `ucret` sütunlarını `odev_48_gonderi` adında yeni bir tabloya al. Tablo `kabul_tarihi`'ne göre **aylık** bölünsün, yeni aylar kendiliğinden açılsın. İlk parça 1 Şubat 2026'dan öncesi olsun.
ipucu: Bölümün başındaki `arsiv_aylik` ile aynı kalıp: sütuna göre `RANGE`, yeni aylar için `INTERVAL`, bir de ilk parça.
ipucu: `PARTITION BY RANGE (kabul_tarihi) INTERVAL (NUMTOYMINTERVAL(1, 'MONTH')) (PARTITION … VALUES LESS THAN (DATE '2026-02-01')) AS SELECT …`
tur: NESNE
nesne: odev_48_gonderi
hazirlik:
DROP TABLE IF EXISTS odev_48_gonderi PURGE;
cozum:
CREATE TABLE odev_48_gonderi
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(
  PARTITION p_ilk VALUES LESS THAN (DATE '2026-02-01')
)
AS SELECT gonderi_id, takip_no, kabul_tarihi, ucret
   FROM   gonderi;
aciklama:
`COUNT(*)` ile kontrol et: 60 kargo, üç parçaya dağılmış olmalı.
yanlis: Yıllık bölmek
CREATE TABLE odev_48_gonderi
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (NUMTOYMINTERVAL(1, 'YEAR'))
(PARTITION p_ilk VALUES LESS THAN (DATE '2026-02-01'))
AS SELECT gonderi_id, takip_no, kabul_tarihi, ucret FROM gonderi;
yanlis: Bölmeden kopyalamak
CREATE TABLE odev_48_gonderi
AS SELECT gonderi_id, takip_no, kabul_tarihi, ucret FROM gonderi;
yanlis: İlk parça bir ay geç bitiyor, şubat ocakla aynı parçada
CREATE TABLE odev_48_gonderi
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(PARTITION p_ilk VALUES LESS THAN (DATE '2026-03-01'))
AS SELECT gonderi_id, takip_no, kabul_tarihi, ucret FROM gonderi;
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_48_gonderi'), say('SELECT COUNT(*) FROM gonderi'));
esit('Dört sütunu da gonderi ile aynı olan satır', say('SELECT COUNT(*) FROM odev_48_gonderi o JOIN gonderi g ON g.gonderi_id = o.gonderi_id AND g.takip_no = o.takip_no AND g.kabul_tarihi = o.kabul_tarihi AND g.ucret = o.ucret'), say('SELECT COUNT(*) FROM gonderi'));
esit('Bölünmüş mü', say(q'[SELECT COUNT(*) FROM user_part_tables WHERE table_name = 'ODEV_48_GONDERI' AND interval IS NOT NULL]'), 1);
esit('İlk parçanın sınırı', say(q'[SELECT COUNT(*) FROM user_tab_partitions WHERE table_name = 'ODEV_48_GONDERI' AND partition_position = 1 AND high_value_clob LIKE '% 2026-02-01 %']'), 1);
esit('Mart 2026 parçasındaki kargolar', say(q'[SELECT COUNT(*) FROM odev_48_gonderi PARTITION FOR (DATE '2026-03-15')]'), say(q'[SELECT COUNT(*) FROM gonderi WHERE kabul_tarihi >= DATE '2026-03-01' AND kabul_tarihi < DATE '2026-04-01']'));
dogru: Önce boş tablo, sonra INSERT
CREATE TABLE odev_48_gonderi (gonderi_id NUMBER, takip_no VARCHAR2(20), kabul_tarihi DATE, ucret NUMBER(10,2))
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (INTERVAL '1' MONTH)
(PARTITION ocak VALUES LESS THAN (TO_DATE('01.02.2026', 'DD.MM.YYYY')));
INSERT INTO odev_48_gonderi SELECT gonderi_id, takip_no, kabul_tarihi, ucret FROM gonderi;
COMMIT;
```

```alistirma 48.2 Tek parça oku
soru:
Şu sorgu doğru sonucu veriyor ama 60 parçanın hepsini okuyor:

~~~
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  EXTRACT(YEAR  FROM kabul_tarihi) = 2024
AND    EXTRACT(MONTH FROM kabul_tarihi) = 8;
~~~

Aynı satırları **tek parça** okuyarak getiren sorguyu `agustos_2024` görünümüne koy.
ipucu: Sütunu fonksiyondan çıkar, ayı iki tarih arasında bir aralık olarak yaz. 1 Ağustos dahil, 1 Eylül hariç.
ipucu: `kabul_tarihi >= DATE '2024-08-01' AND kabul_tarihi < …`
tur: NESNE
nesne: agustos_2024
baslangic:
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  ...
;
hazirlik:
DROP TABLE IF EXISTS arsiv_aylik PURGE;
CREATE TABLE arsiv_aylik
PARTITION BY RANGE (kabul_tarihi)
INTERVAL (NUMTOYMINTERVAL(1, 'MONTH'))
(
  PARTITION p_2021_01 VALUES LESS THAN (DATE '2021-02-01')
)
AS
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
DROP VIEW IF EXISTS agustos_2024;
cozum:
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  kabul_tarihi >= DATE '2024-08-01'
AND    kabul_tarihi <  DATE '2024-09-01';
yanlis: BETWEEN ile son günü kaçırmak
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  kabul_tarihi BETWEEN DATE '2024-08-01' AND DATE '2024-08-31';
yanlis: TRUNC de fonksiyondur
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  TRUNC(kabul_tarihi, 'MM') = DATE '2024-08-01';
yanlis: 1 Ağustos'un ilk anı dışarıda kalıyor
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  kabul_tarihi > DATE '2024-08-01'
AND    kabul_tarihi < DATE '2024-09-01';
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM agustos_2024'), say(q'[SELECT COUNT(*) FROM arsiv_aylik PARTITION FOR (DATE '2024-08-15')]'));
dogru('Tek parça okunmalı', plan_metni('SELECT * FROM agustos_2024') LIKE '%PARTITION RANGE SINGLE%');
---
INSERT INTO arsiv_aylik (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-1, 'X1', 1, TO_DATE('2024-08-01 00:00:00', 'YYYY-MM-DD HH24:MI:SS'));
INSERT INTO arsiv_aylik (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-2, 'X2', 1, TO_DATE('2024-08-31 23:59:59', 'YYYY-MM-DD HH24:MI:SS'));
INSERT INTO arsiv_aylik (arsiv_id, takip_no, ucret, kabul_tarihi) VALUES (-3, 'X3', 1, TO_DATE('2024-09-01 00:00:00', 'YYYY-MM-DD HH24:MI:SS'));
esit('1 Ağustos 00:00 ve 31 Ağustos 23:59:59 girmeli', say('SELECT COUNT(*) FROM agustos_2024 WHERE arsiv_id IN (-1, -2)'), 2);
esit('1 Eylül 00:00 girmemeli', say('SELECT COUNT(*) FROM agustos_2024 WHERE arsiv_id = -3'), 0);
dogru: Parçayı doğrudan söylemek
CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik PARTITION FOR (DATE '2024-08-15');
```

```alistirma 48.3 Eski yılı at, index'i koru
soru:
`odev_48_log` tablosu yıllara bölünmüş, `kod` sütununda da global bir index var. 2023 yılının parçasını at. İş bittiğinde index hâlâ kullanılabilir olsun.
ipucu: Parçayı tarihiyle göster, adını bilmen gerekmez. Yalnızca `DROP PARTITION` dersen global index `UNUSABLE` olur.
ipucu: `ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2023-…') UPDATE INDEXES`
tur: NESNE
nesne: odev_48_log
hazirlik:
DROP TABLE IF EXISTS odev_48_log PURGE;
CREATE TABLE odev_48_log
PARTITION BY RANGE (zaman) INTERVAL (NUMTOYMINTERVAL(1, 'YEAR'))
(PARTITION p_2022 VALUES LESS THAN (DATE '2023-01-01'))
AS SELECT level AS kod, DATE '2022-01-01' + MOD(level, 1400) AS zaman
   FROM   dual CONNECT BY level <= 14000;
CREATE INDEX odev_48_log_ix ON odev_48_log (kod);
cozum:
ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2023-06-15') UPDATE INDEXES;
yanlis: Index'i düşünmeden
ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2023-06-15');
yanlis: Yanlış yıl
ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2024-06-15') UPDATE INDEXES;
test:
esit('2023''ten kalan satır', say(q'[SELECT COUNT(*) FROM odev_48_log WHERE zaman >= DATE '2023-01-01' AND zaman < DATE '2024-01-01']'), 0);
esit('Kalan toplam satır', say('SELECT COUNT(*) FROM odev_48_log'), 10350);
esit('Index kullanılabilir mi', say(q'[SELECT COUNT(*) FROM user_indexes WHERE index_name = 'ODEV_48_LOG_IX' AND status = 'VALID']'), 1);
dogru: GLOBAL sözüyle
ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2023-01-01') UPDATE GLOBAL INDEXES;
dogru: Önce atıp sonra index'i yeniden kurmak
ALTER TABLE odev_48_log DROP PARTITION FOR (DATE '2023-12-31');
ALTER INDEX odev_48_log_ix REBUILD;
```
