-- 45. bölüm: Index: aradığını taramadan bulmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 45.1  Doğru sütun sırası
--
-- Aşağıdaki sorgu günde yüzlerce kez çalışıyor. Onun için odev_45_ix adında tek bir index kur.
-- Sütunları doğru sırala.
--
--     SELECT takip_no, ucret
--     FROM   arsiv
--     WHERE  durum = 'IADE'
--     AND    musteri_id = 42
--     AND    kabul_tarihi >= DATE '2023-01-01';
--
-- İki sütun eşitlikle, bir sütun aralıkla aranıyor. Yanlış kurarsan DROP INDEX odev_45_ix; deyip
-- yeniden dene.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('45.1');

----------------------------------------------------------------------------------------------------
-- 45.2  Fonksiyonu sütundan kurtar
--
-- Aşağıdaki sorgu index'i olduğu halde bütün tabloyu okuyor. Aynı satırları getiren ama index'i
-- kullanabilen halini hafta_arsivi adında bir görünüm olarak kaydet.
--
--     SELECT arsiv_id, takip_no, ucret
--     FROM   arsiv
--     WHERE  TRUNC(kabul_tarihi, 'IW') = DATE '2024-03-04';
--
-- TRUNC(tarih, 'IW') o haftanın pazartesisini verir. Yani 4 Mart 2024 Pazartesi günü başlayan hafta
-- isteniyor.

-- Önce bunu çalıştır:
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

CREATE OR REPLACE VIEW hafta_arsivi AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv
WHERE  ...
;

SELECT * FROM kontrol('45.2');

----------------------------------------------------------------------------------------------------
-- 45.3  Son dört hane
--
-- Şubeler kargoyu takip numarasının son dört hanesiyle arıyor:
--
--     SELECT * FROM arsiv WHERE SUBSTR(takip_no, -4) = '3456';
--
-- Sorguyu değiştiremiyorsun, uygulamanın içinde gömülü. Bu aramayı hızlandıran odev_45_son4_ix
-- index'ini kur.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('45.3');

----------------------------------------------------------------------------------------------------
-- 45.4  Tabloya hiç gitmeden
--
-- Müşteri ekranı her açılışta şunu çalıştırıyor:
--
--     SELECT SUM(ucret) FROM arsiv WHERE musteri_id = 42;
--
-- Bu sorgunun tabloya hiç uğramadan, yalnızca index'ten cevaplanmasını sağla. Index'in adı
-- odev_45_kapsayan_ix olsun.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('45.4');
