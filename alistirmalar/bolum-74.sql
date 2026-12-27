-- 74. bölüm: Özel index ve tablolar: bitmap, IOT, cluster
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 74.1  Hep numarayla okunan tablo
--
-- odev_74_kaynak tablosunda 20 bin kargonun olayları var: takip_no, sira, olay, zaman. Aynı satırları
-- odev_74_olay adında bir index-organized table olarak kur. Bir kargonun olayları sırayla ve yan yana
-- dursun.
--
-- Ekranın sorgusu şu:
--
--     SELECT * FROM odev_74_olay WHERE takip_no = 'AR00001234' ORDER BY sira;

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_74_olay PURGE;
DROP TABLE IF EXISTS odev_74_kaynak PURGE;
CREATE TABLE odev_74_kaynak AS
SELECT 'AR' || TO_CHAR(k.no, 'FM00000000') AS takip_no,
       s.sira,
       'OLAY ' || s.sira                   AS olay,
       DATE '2024-01-01' + s.sira + MOD(k.no, 90) AS zaman
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 5) s
CROSS JOIN (SELECT level AS no FROM dual CONNECT BY level <= 20000) k
ORDER BY s.sira, k.no;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('74.1');

----------------------------------------------------------------------------------------------------
-- 74.2  Kaç sütun sıkışsın?
--
-- odev_74_arsiv tablosunda (sube_id, durum, takip_no) üzerine odev_74_sikisik_ix index'i kurulacak ve
-- yer kazanmak için sıkıştırılacak. En çok yeri kazandıran sayıyı bul ve index'i onunla kur.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_74_arsiv PURGE;
CREATE TABLE odev_74_arsiv AS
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


SELECT * FROM kontrol('74.2');

----------------------------------------------------------------------------------------------------
-- 74.3  Ters index'in kurbanı
--
-- odev_74_fatura tablosunda fatura numarası sırayla artıyor. Yıllar önce biri yazma yükünü dağıtmak
-- için odev_74_fatura_ux index'ini ters kurmuş. O yoğunluk artık yok, ama muhasebenin her gün
-- çalıştırdığı şu sorgu bütün tabloyu okuyor:
--
--     SELECT * FROM odev_74_fatura WHERE fatura_no BETWEEN 5000 AND 5050;
--
-- Sorguya dokunmadan ve yeni bir index eklemeden düzelt. Numara benzersiz kalmalı.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_74_fatura PURGE;
CREATE TABLE odev_74_fatura AS
SELECT level AS fatura_no, 100 + MOD(level, 900) AS tutar, RPAD('Fatura ', 60, '.') AS notlar
FROM   dual CONNECT BY level <= 50000;
CREATE UNIQUE INDEX odev_74_fatura_ux ON odev_74_fatura (fatura_no) REVERSE;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('74.3');

----------------------------------------------------------------------------------------------------
-- 74.4  Serbest birleşen şartlar
--
-- odev_74_ambar tablosu gece dolduruluyor, gündüz yalnızca okunuyor. Rapor ekranında kullanıcı durum,
-- sube_id ve ucret şartlarından istediğini seçip sayı alıyor. İki ya da üç şart seçildiğinde sayının
-- tabloya hiç gidilmeden gelmesini sağla. Hangi üçünün seçileceği belli olmadığı için her sütuna ayrı
-- bir bitmap index kur.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_74_ambar PURGE;
CREATE TABLE odev_74_ambar AS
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


SELECT * FROM kontrol('74.4');

----------------------------------------------------------------------------------------------------
-- 74.5  Fiş ve kalemleri aynı blokta
--
-- odev_74_fis_kaynak (fis_id, musteri) ve odev_74_kalem_kaynak (fis_id, sira, urun) tabloları hep
-- birlikte, tek fiş numarasıyla okunuyor. İkisini odev_74_cl adında bir index cluster içine koy. Yeni
-- tabloların adı odev_74_fis ve odev_74_kalem olsun, bütün satırlar kopyalansın.

-- Önce bunu çalıştır:
DROP CLUSTER IF EXISTS odev_74_cl INCLUDING TABLES;
DROP TABLE IF EXISTS odev_74_fis PURGE;
DROP TABLE IF EXISTS odev_74_kalem PURGE;
DROP TABLE IF EXISTS odev_74_fis_kaynak PURGE;
DROP TABLE IF EXISTS odev_74_kalem_kaynak PURGE;
CREATE TABLE odev_74_fis_kaynak AS
SELECT level AS fis_id, 'Müşteri ' || MOD(level, 700) AS musteri
FROM   dual CONNECT BY level <= 5000;
CREATE TABLE odev_74_kalem_kaynak AS
SELECT f.fis_id, s.sira, 'Ürün ' || MOD(f.fis_id * s.sira, 97) AS urun
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 4) s
CROSS JOIN odev_74_fis_kaynak f;

CREATE CLUSTER odev_74_cl (fis_id NUMBER) SIZE 400;

...

SELECT * FROM kontrol('74.5');
