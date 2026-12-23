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
