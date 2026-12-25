-- 46. bölüm: Çalışma planını okumak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 46.1  Üç tarama yerine bir
--
-- Şu rapor şube başına kayıp, iade ve toplam ciroyu gösteriyor. Planına bakarsan arsiv tablosunun üç
-- kere baştan sona okunduğunu görürsün:
--
--     SELECT s.sube_id, s.ad,
--            (SELECT COUNT(*) FROM arsiv a
--             WHERE  a.sube_id = s.sube_id AND a.durum = 'KAYIP') AS kayip,
--            (SELECT COUNT(*) FROM arsiv a
--             WHERE  a.sube_id = s.sube_id AND a.durum = 'IADE')  AS iade,
--            (SELECT SUM(a.ucret) FROM arsiv a
--             WHERE  a.sube_id = s.sube_id)                       AS ciro
--     FROM   sube s;
--
-- Aynı sonucu arsiv'i bir kere okuyarak veren görünümü sube_ozeti adıyla kaydet. Arşivde hiç kaydı
-- olmayan şubeler de listede kalsın: kayip ve iade 0 olsun, ciro boş kalabilir.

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

CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad,
       ... AS kayip,
       ... AS iade,
       ... AS ciro
FROM   sube s
...
;

SELECT * FROM kontrol('46.1');

----------------------------------------------------------------------------------------------------
-- 46.2  Sıralamadan kurtul
--
-- Şube ekranı, son beş kargoyu gösteriyor:
--
--     SELECT arsiv_id, takip_no, kabul_tarihi
--     FROM   arsiv
--     WHERE  sube_id = 5
--     ORDER  BY kabul_tarihi DESC
--     FETCH  FIRST 5 ROWS ONLY;
--
-- Beş satır için 33 bin satır okunup sıralanıyor. Doğru index'le Oracle listenin sonundan beş satır
-- alıp durabilir. Index'in adı odev_46_son_ix olsun.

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
DROP INDEX IF EXISTS odev_46_son_ix;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('46.2');

----------------------------------------------------------------------------------------------------
-- 46.3  OR'un eksik ayağı
--
-- Arama kutusu ya müşteri numarasına ya da fiş numarasına bakıyor:
--
--     SELECT * FROM arsiv
--     WHERE  musteri_id = 42
--     OR     fis_no = '623456';
--
-- musteri_id üzerinde index var ama plan yine de bütün tabloyu okuyor. odev_46_or_ix adında tek bir
-- index daha kurarak bunu düzelt.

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
DROP INDEX IF EXISTS odev_46_or_ix;
DROP INDEX IF EXISTS arsiv_musteri_ix;
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('46.3');
