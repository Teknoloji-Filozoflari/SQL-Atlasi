---
no: 52
ad: Tablespace, segment ve disk alanı
kisim: 7
ozet: Gece yarısı "yer kalmadı" hatası veren bir INSERT, yüz bin satır silindiği halde küçülmeyen bir tablo ve ikisinin de arkasındaki depo düzeni.
---
Leylek Kargo'nun gece işi sabaha karşı üçte durmuş: `ORA-01653: unable to extend`. Diskte yer varmış ama Oracle bulamamış. Bu bölümde tabloların diskte nasıl durduğunu görüp aynı hatayı bilerek çıkarıyor, sonra düzeltiyoruz.

## Raftan kutuya

Sen `CREATE TABLE` yazarken dosya adı vermezsin. Oracle araya bir kat koyar: **tablespace**. Tablo bir tablespace'te yaşar, tablespace de diskteki dosyalardan oluşur.

```cizim Tablodan diske
boyut: 900 270
kap: 15 15 560 245 bos | Tablespace USERS
kutu: seg1 40 60 230 k1 | Segment: GONDERI | bir tablonun tuttuğu yer
kutu: seg2 320 60 230 k2 | Segment: GONDERI_PK | bir index'in tuttuğu yer
kutu: ext1 40 175 105 g1 | Extent 0 | 8 blok
kutu: ext2 165 175 105 g1 | Extent 1 | 8 blok
kutu: ext3 320 175 105 g2 | Extent 0 | 8 blok
kutu: dosya 665 105 220 k3 | users01.dbf | diskteki datafile
ok: seg1 ext1
ok: seg1 ext2
ok: seg2 ext3
yazi: 665 195 | 1 blok = 8 KB
yazi: 665 218 | Okuma ve yazma hep blokla
```

- **Blok:** Oracle'ın okuduğu en küçük parça, 8 KB.
- **Extent:** yan yana bloklar. Tablo büyüyünce satır satır değil, extent extent yer alır.
- **Segment:** bir nesnenin bütün extent'leri. Tablo bir segment, her index ayrı bir segmenttir.
- **Tablespace:** segmentlerin durduğu depo. **Datafile** ise o deponun diskteki dosyası.

```sql
SELECT segment_name, segment_type, tablespace_name, bytes / 1024 AS kb, blocks, extents
FROM   user_segments
WHERE  segment_name IN ('GONDERI', 'GONDERI_PK', 'HAREKET');
```

## Kendi depomuzu açalım

Eski kayıtlar için ayrı bir tablespace açıyoruz. Bilerek küçük tutuyoruz, yakında dolsun:

```sql oturum=yonetici
DROP TABLESPACE IF EXISTS leylek_depo INCLUDING CONTENTS AND DATAFILES;

CREATE TABLESPACE leylek_depo
  DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/leylek_depo01.dbf'
  SIZE 12M AUTOEXTEND OFF;
```

> [!bilgi] Dosya yolu sunucununkidir
> Bu yol, Oracle'ın çalıştığı makinedeki (bizde kutunun içindeki) yoldur, senin bilgisayarındaki değil. Mevcut dosyaların yerini `SELECT file_name FROM dba_data_files` gösterir.

`ogren` bu depoya henüz bir şey koyamaz. Tablespace'te yer kullanmak için **quota** gerekir:

```sql oturum=yonetici
ALTER USER ogren QUOTA 1M ON leylek_depo;
```

Şimdi kargo hareketlerini çoğaltıp depoya dolduralım:

```sql hata
CREATE TABLE eski_hareket TABLESPACE leylek_depo AS
SELECT h.*, RPAD('arşiv', 60, '.') AS notlar
FROM   hareket h
CROSS  JOIN (SELECT level AS kopya FROM dual CONNECT BY level <= 120);
```

Bu, kullanıcıya konan sınır. Sınırı kaldırınca tablo sığıyor:

```sql oturum=yonetici
ALTER USER ogren QUOTA UNLIMITED ON leylek_depo;
```

```sql
CREATE TABLE eski_hareket TABLESPACE leylek_depo AS
SELECT h.*, RPAD('arşiv', 60, '.') AS notlar
FROM   hareket h
CROSS  JOIN (SELECT level AS kopya FROM dual CONNECT BY level <= 120);

SELECT bytes / 1024 AS kb, blocks, extents FROM user_segments WHERE segment_name = 'ESKI_HAREKET';
```

Bir kat daha eklemek isteyince gece yarısı hatası karşımızda:

```sql hata
INSERT INTO eski_hareket SELECT * FROM eski_hareket;
```

Türkçe mesajda kelimelerin yeri yine karışmış. Demek istediği: `OGREN.ESKI_HAREKET` tablosu `LEYLEK_DEPO` içinde 1 MB daha istedi, bulamadı. Hata kodu her dilde aynıdır, ararken onu kullan.

"Yer yok" diyen üç hata birbirine benzer ama çareleri ayrıdır:

| Hata | Ne dolmuş? | Kim, nasıl çözer? |
|---|---|---|
| `ORA-01536` | Kullanıcının quota'sı | Yönetici `ALTER USER ... QUOTA` |
| `ORA-01653` | Tablespace'in kendisi | Yönetici dosyayı büyütür ya da yeni dosya ekler |
| `ORA-01652` | Mesajda adı geçen depo. `TEMP` ise geçici alan bitmiştir | `TEMP` ise önce sorguya bak: dev bir sıralama ya da unutulmuş bir join koşulu olabilir. Başka bir ad yazıyorsa yeni tablo ya da index o depoya sığmamıştır |

## Yer açmak

Dosyayı büyüt ya da kendi büyümesine izin ver, ama üst sınır koyarak:

```sql oturum=yonetici
ALTER DATABASE DATAFILE '/opt/oracle/oradata/FREE/FREEPDB1/leylek_depo01.dbf'
  AUTOEXTEND ON NEXT 5M MAXSIZE 100M;
```

```sql
INSERT INTO eski_hareket SELECT * FROM eski_hareket;

COMMIT;

SELECT bytes / 1024 AS kb, blocks, extents FROM user_segments WHERE segment_name = 'ESKI_HAREKET';
```

> [!is] "Yüzde 95 dolu" ne demek?
> Dosya şu anki boyuna göre dolu olabilir ama daha büyüyebilir. Alarm kurarken bakılacak oran, kullanılan yerin **çıkabileceği en büyük boya** oranıdır. `DBA_TABLESPACE_USAGE_METRICS` bunu hazır verir.

```sql oturum=yonetici
SELECT tablespace_name, ROUND(used_percent, 1) AS yuzde_dolu
FROM   dba_tablespace_usage_metrics
WHERE  tablespace_name = 'LEYLEK_DEPO';
```

## Sildim ama küçülmedi

Eski hareketlerin onda dokuzunu silelim:

```sql
DELETE FROM eski_hareket WHERE MOD(hareket_id, 10) > 0;

COMMIT;

SELECT bytes / 1024 AS kb, blocks FROM user_segments WHERE segment_name = 'ESKI_HAREKET';
```

```tahmin
Satırların yüzde 90'ı gitti, tablo aynı boyda. Neden?
- `COMMIT` henüz diske yazılmadı.
* `DELETE` bloğu boşaltır ama bloğu depoya geri vermez.
- Silinenler çöp kutusunda duruyor.
> Oracle tablonun ulaştığı en ileri bloğu işaretler: **high water mark**, yani su izi. `DELETE` suyu çeker ama iz yerinde kalır. Boşalan bloklar bu tabloya eklenecek yeni satırları bekler, başka tablo kullanamaz.
```

```cizim Su izi nerede duruyor?
boyut: 900 220
yazi: 20 40 | Doluyken
kutu: a1 200 15 80 k1 | dolu
kutu: a2 290 15 80 k1 | dolu
kutu: a3 380 15 80 k1 | dolu
kutu: a4 470 15 80 k1 | dolu
kutu: a5 560 15 80 k1 | dolu
kutu: a6 650 15 80 k1 | dolu
yazi: 745 40 | ◂ su izi
yazi: 20 110 | DELETE sonrası
kutu: b1 200 85 80 k1 | az
kutu: b2 290 85 80 bos | boş
kutu: b3 380 85 80 k1 | az
kutu: b4 470 85 80 bos | boş
kutu: b5 560 85 80 bos | boş
kutu: b6 650 85 80 k1 | az
yazi: 745 110 | ◂ su izi
yazi: 20 180 | SHRINK sonrası
kutu: c1 200 155 80 k1 | dolu
yazi: 295 180 | ◂ su izi, kalanı depoya döndü
```

Bunun bir bedeli var. Tam tarama su izine kadar **bütün** blokları okur, boş olsalar da. Tabloyu sıkıştırıp öncesini ve sonrasını ölçelim. Satırlar yer değiştireceği için önce izin vermek gerekir:

```sql
ALTER TABLE eski_hareket ENABLE ROW MOVEMENT;
```

```plsql ad="Aynı sayım, küçültmeden önce ve sonra"
DECLARE
  PROCEDURE say (p_ad VARCHAR2) IS
    v_satir NUMBER;
    v_blok  NUMBER;

    FUNCTION okunan_blok RETURN NUMBER IS
      v NUMBER;
    BEGIN
      SELECT s.value INTO v
      FROM   v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#
      WHERE  n.name = 'session logical reads';
      RETURN v;
    END;
  BEGIN
    SELECT COUNT(*) INTO v_satir FROM eski_hareket;
    v_blok := okunan_blok;
    SELECT COUNT(*) INTO v_satir FROM eski_hareket;
    DBMS_OUTPUT.PUT_LINE(p_ad || ': ' || v_satir || ' satır için ' || (okunan_blok - v_blok) || ' blok okundu');
  END;
BEGIN
  say('Önce');
  EXECUTE IMMEDIATE 'ALTER TABLE eski_hareket SHRINK SPACE';
  say('Sonra');
END;
/
```

```sql
SELECT bytes / 1024 AS kb, blocks FROM user_segments WHERE segment_name = 'ESKI_HAREKET';
```

Yer geri almanın yolları:

| Yol | Ne yapar? | Dikkat |
|---|---|---|
| `TRUNCATE TABLE t` | Hepsini siler, su izini başa çeker | Geri alınmaz, `ROLLBACK` işlemez |
| `ALTER TABLE t SHRINK SPACE` | Satırları öne toplar, sonunu geri verir | Yoğun saatte yapma, satır satır iş görür |
| `ALTER TABLE t MOVE ONLINE` | Tabloyu baştan, sıkışık yazar | İşlem sırasında iki katı yer ister |
| `ALTER INDEX i REBUILD ONLINE` | Aynısı, index için | Çoğu index'in buna ihtiyacı yoktur |
| Partition'ı `DROP` etmek | Eski ayı bir anda atar | Büyük tabloda en iyisi, [[48]]. bölüm |

> [!bilgi] Lisansına bak
> `MOVE ONLINE`, `REBUILD ONLINE` ve birazdan göreceğin `BASIC` sıkıştırma yalnızca Enterprise Edition'da vardır. Standard Edition'da `ONLINE` yazmadan taşırsın, ama o sırada tabloya kimse yazamaz. İşi gece yap.

> [!dikkat] Her silmeden sonra küçültme
> Tablo yarın yine dolacaksa boş bloklar zaten kullanılacak. Küçültmek, bir daha büyümeyecek tablolar içindir.

Tablolar küçüldü diye datafile küçülmez. {23ai+} ile bütün tablespace bir çağrıyla toplanabiliyor. Önce ne kazandıracağını sor:

```plsql oturum=yonetici
BEGIN
  DBMS_SPACE.SHRINK_TABLESPACE('LEYLEK_DEPO', shrink_mode => DBMS_SPACE.TS_MODE_ANALYZE);
END;
/
```

## Sıkıştırarak saklamak

Arada bir okunan, hiç değişmeyen tablolar sıkıştırılabilir. Aynı blokta tekrar eden değerler bir kez yazılır, satırlar onu gösterir:

```sql
CREATE TABLE eski_sikisik TABLESPACE leylek_depo ROW STORE COMPRESS BASIC AS
SELECT h.*, RPAD('arşiv', 60, '.') AS notlar
FROM   hareket h
CROSS  JOIN (SELECT level AS kopya FROM dual CONNECT BY level <= 120);

CREATE TABLE eski_duz TABLESPACE leylek_depo AS SELECT * FROM eski_sikisik;

SELECT segment_name, bytes / 1024 AS kb, blocks
FROM   user_segments
WHERE  segment_name IN ('ESKI_SIKISIK', 'ESKI_DUZ');
```

`BASIC` yalnızca toplu yüklenen (`CREATE TABLE AS SELECT`, `INSERT /*+ APPEND */`) satırları sıkıştırır. Tek tek `INSERT` edilenleri de sıkıştıran `COMPRESS ADVANCED`, Enterprise Edition'da ayrı lisans ister. İş yerinde açmadan önce sor.

## Bloğa sığmayan satır

Satır büyür ve bloğunda yer kalmazsa Oracle onu başka bloğa taşır, eski yerine "şuraya taşındı" notu bırakır. Buna **row migration** denir, o satırı okumak artık iki blok demektir.

```sql ad="Boş notla eklenen, sonra uzun not yazılan 2000 satır"
CREATE TABLE notlu (id NUMBER, notu VARCHAR2(2000));

INSERT INTO notlu SELECT level, 'x' FROM dual CONNECT BY level <= 2000;

UPDATE notlu SET notu = RPAD('uzun not', 1500, '.');

COMMIT;

ANALYZE TABLE notlu COMPUTE STATISTICS;

SELECT num_rows, blocks, chain_cnt AS tasinan FROM user_tables WHERE table_name = 'NOTLU';
```

```sql ad="Baştan yazınca"
ALTER TABLE notlu MOVE ONLINE;

ANALYZE TABLE notlu COMPUTE STATISTICS;

SELECT num_rows, blocks, chain_cnt AS tasinan FROM user_tables WHERE table_name = 'NOTLU';
```

Sonradan büyüyecek satırların tablosunda bloğun bir kısmı boş bırakılır: `CREATE TABLE ... PCTFREE 30`. Varsayılan yüzde 10'dur. Hiç değişmeyen arşivde `PCTFREE 0` yer kazandırır.

`CLOB` ve `BLOB` sütunlarının büyük içerikleri ise ayrı bir segmentte durur. "Tablo 1 GB ama depo 40 GB dolu" bilmecesinin cevabı genelde budur:

```sql
CREATE TABLE belge (belge_id NUMBER, icerik CLOB);

INSERT INTO belge
SELECT level, TO_CLOB(RPAD('taranmış irsaliye', 4000, '.')) || RPAD('.', 4000, '.')
FROM   dual CONNECT BY level <= 500;

COMMIT;

SELECT s.segment_type, l.table_name, l.column_name, s.bytes / 1024 AS kb
FROM   user_segments s
LEFT   JOIN user_lobs l ON l.segment_name = s.segment_name
WHERE  s.segment_name = 'BELGE' OR l.table_name = 'BELGE';
```

## İki özel depo

- **`TEMP`:** belleğe sığmayan sıralama ve hash join burada yapılır. İş bitince boşalır, dosya büyük kalabilir, sorun değildir. O an kim kullanıyor: `V$TEMPSEG_USAGE`.
- **`UNDO`:** değişen satırların eski hali. `ROLLBACK`, başkalarının tutarlı okuması ve bir sonraki bölümdeki flashback bununla çalışır. Saatler süren bir sorgu, ihtiyacı olan eski hali burada bulamazsa `ORA-01555: snapshot too old` alırsın. Çare çoğunlukla sorguyu hızlandırmak ya da işi parçalamaktır.

## Çöp kutusu da yer kaplar

`DROP TABLE` tabloyu hemen yok etmez, adını değiştirip **recycle bin**'e koyar. Yer, gerçekten ihtiyaç olana ya da sen boşaltana kadar geri gelmez:

```sql
DROP TABLE eski_duz;

SELECT original_name, type, can_undrop, space AS blok
FROM   user_recyclebin
WHERE  original_name = 'ESKI_DUZ';
```

Geri getirmek `FLASHBACK TABLE eski_duz TO BEFORE DROP`, çöpü boşaltmak `PURGE RECYCLEBIN`, hiç uğramadan silmek `DROP TABLE ... PURGE`. Ayrıntısı [[53]]. bölümde.

```sql oturum=yonetici ad="Depoyu kapatıyoruz"
DROP TABLESPACE leylek_depo INCLUDING CONTENTS AND DATAFILES;
```

> [!dikkat] Bu komutun geri dönüşü yok
> `INCLUDING CONTENTS AND DATAFILES` içindeki her tabloyu ve diskteki dosyayı siler. Çöp kutusuna uğramaz.

## Alıştırmalar

```alistirma 52.1 Tablo mu büyük, index'leri mi?
soru:
`GONDERI`, `HAREKET`, `ODEME`, `MUSTERI`, `CALISAN` tabloları için `table_name`, `tablo_kb` ve bütün index'lerinin toplamı olan `index_kb` sütunlarını getir. `table_name` sırasında.
ipucu: Tablonun boyunu ve index'lerin toplamını iki ayrı alt sorguda bul. Tek join'de toplarsan tablo boyu index sayısı kadar katlanır.
ipucu: Tablonun boyu `user_segments`'te kendi adıyla durur. Index'in hangi tabloya ait olduğunu `user_indexes` söyler. KB için `bytes / 1024`.
sirali: evet
cozum:
SELECT t.table_name,
       (SELECT SUM(s.bytes) / 1024 FROM user_segments s WHERE s.segment_name = t.table_name) AS tablo_kb,
       (SELECT SUM(s.bytes) / 1024
        FROM   user_indexes i JOIN user_segments s ON s.segment_name = i.index_name
        WHERE  i.table_name = t.table_name) AS index_kb
FROM   user_tables t
WHERE  t.table_name IN ('GONDERI', 'HAREKET', 'ODEME', 'MUSTERI', 'CALISAN')
ORDER  BY t.table_name;
aciklama:
Küçük tablolarda index'ler tablodan büyük çıkar, çünkü her segment en az bir extent (64 KB) alır. Büyük tabloda da durum şaşırtıcı olabilir: on index'li bir tabloda asıl yeri index'ler kaplar.
yanlis: Tablo boyunu katlamak
SELECT i.table_name, SUM(t.bytes) / 1024 AS tablo_kb, SUM(s.bytes) / 1024 AS index_kb
FROM   user_indexes i
JOIN   user_segments s ON s.segment_name = i.index_name
JOIN   user_segments t ON t.segment_name = i.table_name
WHERE  i.table_name IN ('GONDERI', 'HAREKET', 'ODEME', 'MUSTERI', 'CALISAN')
GROUP  BY i.table_name ORDER BY i.table_name;
yanlis: KB yerine blok
SELECT t.table_name,
       (SELECT SUM(s.blocks) FROM user_segments s WHERE s.segment_name = t.table_name) AS tablo_kb,
       (SELECT SUM(s.blocks) FROM user_indexes i JOIN user_segments s ON s.segment_name = i.index_name
        WHERE  i.table_name = t.table_name) AS index_kb
FROM   user_tables t WHERE  t.table_name IN ('GONDERI', 'HAREKET', 'ODEME', 'MUSTERI', 'CALISAN') ORDER  BY t.table_name;
dogru: Önce toplayıp sonra bağlamak
SELECT t.segment_name AS table_name, t.bytes / 1024 AS tablo_kb, i.kb AS index_kb
FROM   user_segments t
JOIN   (SELECT x.table_name, SUM(s.bytes) / 1024 AS kb
        FROM   user_indexes x JOIN user_segments s ON s.segment_name = x.index_name
        GROUP  BY x.table_name) i ON i.table_name = t.segment_name
WHERE  t.segment_name IN ('GONDERI', 'HAREKET', 'ODEME', 'MUSTERI', 'CALISAN')
ORDER  BY table_name;
```

```alistirma 52.2 Tabloyu küçült
soru:
`odev_52_log` tablosundan binlerce satır silinmiş ama tablo hâlâ 100 bloktan fazla tutuyor. Kalan 100 satırı kaybetmeden 16 bloğun altına indir.
ipucu: Silinen satırların yeri boş duruyor. Kalan satırlar öne toplanırsa sondaki bloklar geri verilebilir.
ipucu: `ENABLE ROW MOVEMENT`, ardından `SHRINK SPACE`. `MOVE` da olur.
tur: NESNE
nesne: odev_52_log
hazirlik:
DROP TABLE IF EXISTS odev_52_log PURGE;
CREATE TABLE odev_52_log AS
SELECT level AS log_id, RPAD('kayıt', 100, '.') AS metin FROM dual CONNECT BY level <= 10000;
DELETE FROM odev_52_log WHERE MOD(log_id, 100) > 0;
COMMIT;
cozum:
ALTER TABLE odev_52_log ENABLE ROW MOVEMENT;
ALTER TABLE odev_52_log SHRINK SPACE;
yanlis: Yalnızca izin vermek
ALTER TABLE odev_52_log ENABLE ROW MOVEMENT;
yanlis: Satırları da kaybetmek
TRUNCATE TABLE odev_52_log;
test:
esit('Kalan satır', say('SELECT COUNT(*) FROM odev_52_log'), 100);
dogru('Tablo 16 bloğun altında', say(q'[SELECT blocks FROM user_segments WHERE segment_name = 'ODEV_52_LOG']') < 16);
dogru: Tabloyu taşımak
ALTER TABLE odev_52_log MOVE;
```

```alistirma 52.3 Hangi depo gerçekten dolu?
soru:
`odev_52_depo` tablosunda depoların bugünkü durumu var: `dosya_mb` şimdiki boy, `kullanilan_mb` dolu kısım, `buyur` ('E' ya da 'H') dosyanın kendi büyüyüp büyüyemediği, `ust_sinir_mb` büyüyebileceği en fazla boy (büyümüyorsa boş). `depo` ve gerçek doluluğu tek ondalıkla `yuzde` olarak getir. Yalnızca yüzde 85 ve üstünü (yuvarlamadan önceki değere göre), en doludan başlayarak.
ipucu: Önce her depo için gerçek sınırı bul: büyüyebiliyorsa üst sınır, büyüyemiyorsa şimdiki boy. Dosya bazen üst sınırını elle aşmış olabilir, o zaman yine şimdiki boya bakılır.
ipucu: `CASE WHEN buyur = 'E' THEN GREATEST(ust_sinir_mb, dosya_mb) ELSE dosya_mb END`. Süzerken yuvarlanmamış oranı kullan.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_52_depo PURGE;
CREATE TABLE odev_52_depo (depo VARCHAR2(20), dosya_mb NUMBER, kullanilan_mb NUMBER, buyur CHAR(1), ust_sinir_mb NUMBER);
INSERT INTO odev_52_depo VALUES
  ('KARGO', 1000, 980, 'E', 32000), ('ARSIV', 5000, 4600, 'H', NULL), ('RAPOR', 9000, 8900, 'E', 10000),
  ('INDEXLER', 2000, 900, 'H', NULL), ('YEDEK', 6000, 5400, 'E', 4000), ('LOGLAR', 300, 260, 'E', 2000);
COMMIT;
cozum:
SELECT depo,
       ROUND(100 * kullanilan_mb /
             CASE WHEN buyur = 'E' THEN GREATEST(ust_sinir_mb, dosya_mb) ELSE dosya_mb END, 1) AS yuzde
FROM   odev_52_depo
WHERE  kullanilan_mb >= 0.85 * CASE WHEN buyur = 'E' THEN GREATEST(ust_sinir_mb, dosya_mb) ELSE dosya_mb END
ORDER  BY yuzde DESC;
aciklama:
`KARGO` dosyası yüzde 98 dolu görünür ama 32 GB'a kadar yolu var, alarm verilecek bir şey yok. Yanlış orana bakan bir alarm her gece çalar, bir süre sonra kimse bakmaz.
ek:
INSERT INTO odev_52_depo VALUES ('ARALIK', 3000, 2550, 'H', NULL);
INSERT INTO odev_52_depo VALUES ('SINIRDA', 100000, 84980, 'H', NULL);
INSERT INTO odev_52_depo VALUES ('BUYUR', 4000, 3900, 'E', 4500);
yanlis: Şimdiki boya bakmak
SELECT depo, ROUND(100 * kullanilan_mb / dosya_mb, 1) AS yuzde FROM odev_52_depo WHERE kullanilan_mb >= 0.85 * dosya_mb ORDER BY yuzde DESC;
yanlis: Üst sınırını aşan dosyayı unutmak
SELECT depo, ROUND(100 * kullanilan_mb / COALESCE(ust_sinir_mb, dosya_mb), 1) AS yuzde
FROM odev_52_depo WHERE kullanilan_mb >= 0.85 * COALESCE(ust_sinir_mb, dosya_mb) ORDER BY yuzde DESC;
yanlis: Önce yuvarlayıp sonra süzmek, yüzde 84,98'i 85 sayar
SELECT depo, yuzde FROM (
  SELECT depo, ROUND(100 * kullanilan_mb / CASE WHEN buyur = 'E' THEN GREATEST(ust_sinir_mb, dosya_mb) ELSE dosya_mb END, 1) AS yuzde
  FROM   odev_52_depo)
WHERE yuzde >= 85 ORDER BY yuzde DESC;
dogru: Sınırı içeride bulmak
SELECT depo, ROUND(oran, 1) AS yuzde FROM (
  SELECT depo, 100 * kullanilan_mb / GREATEST(dosya_mb, NVL(ust_sinir_mb, 0)) AS oran FROM odev_52_depo)
WHERE oran >= 85 ORDER BY oran DESC;
```
