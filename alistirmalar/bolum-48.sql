-- 48. bölüm: Partition: büyük tabloyu bölmek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 48.1  Kargoları aylara böl
--
-- gonderi tablosunun gonderi_id, takip_no, kabul_tarihi ve ucret sütunlarını odev_48_gonderi adında
-- yeni bir tabloya al. Tablo kabul_tarihi'ne göre aylık bölünsün, yeni aylar kendiliğinden açılsın.
-- İlk parça 1 Şubat 2026'dan öncesi olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_48_gonderi PURGE;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('48.1');

----------------------------------------------------------------------------------------------------
-- 48.2  Tek parça oku
--
-- Şu sorgu doğru sonucu veriyor ama 60 parçanın hepsini okuyor:
--
--     SELECT arsiv_id, takip_no, ucret
--     FROM   arsiv_aylik
--     WHERE  EXTRACT(YEAR  FROM kabul_tarihi) = 2024
--     AND    EXTRACT(MONTH FROM kabul_tarihi) = 8;
--
-- Aynı satırları tek parça okuyarak getiren sorguyu agustos_2024 görünümüne koy.

-- Önce bunu çalıştır:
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

CREATE OR REPLACE VIEW agustos_2024 AS
SELECT arsiv_id, takip_no, ucret
FROM   arsiv_aylik
WHERE  ...
;

SELECT * FROM kontrol('48.2');

----------------------------------------------------------------------------------------------------
-- 48.3  Eski yılı at, index'i koru
--
-- odev_48_log tablosu yıllara bölünmüş, kod sütununda da global bir index var. 2023 yılının parçasını
-- at. İş bittiğinde index hâlâ kullanılabilir olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_48_log PURGE;
CREATE TABLE odev_48_log
PARTITION BY RANGE (zaman) INTERVAL (NUMTOYMINTERVAL(1, 'YEAR'))
(PARTITION p_2022 VALUES LESS THAN (DATE '2023-01-01'))
AS SELECT level AS kod, DATE '2022-01-01' + MOD(level, 1400) AS zaman
   FROM   dual CONNECT BY level <= 14000;
CREATE INDEX odev_48_log_ix ON odev_48_log (kod);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('48.3');
