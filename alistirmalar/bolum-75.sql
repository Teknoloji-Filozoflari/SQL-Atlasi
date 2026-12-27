-- 75. bölüm: Sorgu dönüşümü: Oracle yazdığını değil, eşdeğerini çalıştırır
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 75.1  Kapıyı kapatan ifade
--
-- odev_75_sira görünümü her kargoya "bu müşterinin bu şubedeki kaçıncı kargosu" numarasını veriyor.
-- Sayılar doğru, ama şu sorgu bütün tabloyu okuyup sıralıyor:
--
--     SELECT * FROM odev_75_sira WHERE musteri_id = 42;
--
-- Görünümü öyle yeniden yaz ki aynı sayıları versin ve musteri_id index'ini kullanabilsin.

-- Önce bunu çalıştır:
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

CREATE OR REPLACE VIEW odev_75_sira AS
SELECT arsiv_id, musteri_id, sube_id,
       ROW_NUMBER() OVER (PARTITION BY musteri_id || '-' || sube_id
                          ORDER BY kabul_tarihi, arsiv_id) AS kacinci
FROM   odev_75_kargo;

SELECT * FROM kontrol('75.1');

----------------------------------------------------------------------------------------------------
-- 75.2  Kimsenin bakmadığı sütun
--
-- odev_75_liste görünümünde yıllar önce bir ekran için eklenmiş sira sütunu var, artık kimse
-- kullanmıyor. Ama görünümü kullanan her sorgu onun bedelini ödüyor:
--
--     SELECT * FROM odev_75_liste WHERE musteri_id = 42;
--
-- Görünümü sira olmadan yeniden yaz. Öteki dört sütun (arsiv_id, musteri_id, ucret, kabul_tarihi) ve
-- bütün satırlar kalsın.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('75.2');

----------------------------------------------------------------------------------------------------
-- 75.3  Satır satır çalışan alt sorgu
--
-- Bu sorgu her müşterinin son kargosunu buluyor. Doğru çalışıyor ama alt sorgu her müşteri için
-- tabloyu yeniden okuyor:
--
--     SELECT k.musteri_id, k.arsiv_id, k.ucret
--     FROM   odev_75_kucuk k
--     WHERE  k.arsiv_id = (SELECT i.arsiv_id
--                          FROM   odev_75_kucuk i
--                          WHERE  i.musteri_id = k.musteri_id
--                          ORDER  BY i.kabul_tarihi DESC, i.arsiv_id DESC
--                          FETCH FIRST 1 ROW ONLY);
--
-- Aynı satırları getiren ama tabloyu bir kez okuyan hâlini odev_75_son adında bir görünüm olarak
-- kaydet. Index kurmak yok.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_75_kucuk PURGE;
CREATE TABLE odev_75_kucuk AS
SELECT level                                       AS arsiv_id,
       ORA_HASH(level, 499) + 1                    AS musteri_id,
       95 + ORA_HASH(level, 40, 5) * 5             AS ucret,
       DATE '2024-01-01' + ORA_HASH(level, 89, 3)  AS kabul_tarihi,
       RPAD('Kargo ', 60, '.')                     AS notlar
FROM   dual CONNECT BY level <= 10000;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('75.3');

----------------------------------------------------------------------------------------------------
-- 75.4  İki rapora bir özet
--
-- İki rapor her sabah odev_75_kargo tablosunu baştan sona okuyor:
--
--     SELECT sube_id, SUM(ucret) FROM odev_75_kargo GROUP BY sube_id;
--
--     SELECT TRUNC(kabul_tarihi, 'MM'), AVG(ucret)
--     FROM   odev_75_kargo
--     GROUP  BY TRUNC(kabul_tarihi, 'MM');
--
-- odev_75_mv adında tek bir materialized view kur, Oracle iki sorguyu da kendiliğinden ona
-- yönlendirsin.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('75.4');

----------------------------------------------------------------------------------------------------
-- 75.5  Söylenmemiş ilişki
--
-- odev_75_rapor görünümü fişleri firmalarla birleştiriyor. Aylık toplamı alan ekran firmanın hiçbir
-- sütununu istemiyor, ama Oracle her fiş için firmaya da bakıyor:
--
--     SELECT SUM(tutar) FROM odev_75_rapor;
--
-- Her fişin firması gerçekten odev_75_firma tablosunda var, yalnızca bunu kimse Oracle'a söylememiş.
-- Söyle. Görünüme dokunma.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('75.5');

----------------------------------------------------------------------------------------------------
-- 75.6  Beş SELECT'ten bire
--
-- Aşağıdaki sorgu, en az bir kargosu kaybolmuş müşterilerin özetini çıkarıyor. Aynı tabloya beş ayrı
-- yerden gidiyor:
--
--     SELECT m.musteri_id,
--            (SELECT COUNT(*) FROM odev_75_kargo k WHERE k.musteri_id = m.musteri_id) AS kargo,
--            (SELECT SUM(k.ucret) FROM odev_75_kargo k WHERE k.musteri_id = m.musteri_id) AS ciro,
--            (SELECT COUNT(*) FROM odev_75_kargo k
--             WHERE  k.musteri_id = m.musteri_id AND k.durum = 'KAYIP') AS kayip,
--            (SELECT MAX(k.kabul_tarihi) FROM odev_75_kargo k
--             WHERE  k.musteri_id = m.musteri_id) AS son_tarih
--     FROM  (SELECT DISTINCT musteri_id FROM odev_75_kargo WHERE durum = 'KAYIP') m;
--
-- Aynı satırları ve aynı beş sütunu veren, tabloyu bir kez okuyan hâlini odev_75_ozet görünümü olarak
-- kaydet.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('75.6');
