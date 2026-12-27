-- 73. bölüm: Index okuma yolları: tablosuz cevap, sıralı okuma, dağınıklık
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 73.1  Saymak için tabloyu okuma
--
-- odev_73_kargo tablosunun musteri_id sütununda odev_73_musteri_ix index'i var. Her kargonun bir
-- müşterisi olduğu da belli. Yine de şu sorgu bütün tabloyu okuyor:
--
--     SELECT COUNT(*) FROM odev_73_kargo;
--
-- Sorguyu değiştirmeden ve yeni index kurmadan sayının index'ten gelmesini sağla.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('73.1');

----------------------------------------------------------------------------------------------------
-- 73.2  Sıralamadan sıralı
--
-- Şube ekranı bir şubenin kargolarını tarih sırasıyla listeliyor:
--
--     SELECT kabul_tarihi, musteri_id, ucret
--     FROM   odev_73_liste
--     WHERE  sube_id = 5
--     ORDER  BY kabul_tarihi;
--
-- Öyle bir odev_73_liste_ix index'i kur ki planda ne TABLE ACCESS ne de SORT kalsın.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('73.2');

----------------------------------------------------------------------------------------------------
-- 73.3  Dağınıklığı kendin say
--
-- odev_73_olcum tablosunun musteri_id index'i için clustering factor'ı kendin hesapla. Sözlükten
-- okumak yok.
--
-- Index sırası musteri_id, ROWID'dir. Bu sırayla yürürken bulunduğun blok bir öncekinden farklıysa bir
-- say. İlk satır da bir blok açtığı için sayılır. Sonuç tek satır ve blok_degisimi adında tek sütun
-- olsun.
--
-- Satırın hangi blokta olduğunu DBMS_ROWID.ROWID_BLOCK_NUMBER(ROWID) söyler.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_73_olcum PURGE;
CREATE TABLE odev_73_olcum AS
SELECT level                       AS kargo_id,
       ORA_HASH(level, 99) + 1     AS musteri_id,
       RPAD('Kargo ', 80, '.')     AS notlar
FROM   dual CONNECT BY level <= 5000;
CREATE INDEX odev_73_olcum_ix ON odev_73_olcum (musteri_id);

SELECT ... AS blok_degisimi
FROM   ...
;

SELECT * FROM kontrol('73.3');

----------------------------------------------------------------------------------------------------
-- 73.4  Raporun istediği sıra
--
-- Müşteri raporu bir seferde 250 müşterinin bütün kargolarını çekiyor:
--
--     SELECT * FROM odev_73_rapor WHERE musteri_id BETWEEN 1 AND 250;
--
-- odev_73_kaynak tablosu her gece odev_73_rapor'a kopyalanıyor. odev_73_rapor tablosunu ve musteri_id
-- üzerindeki odev_73_rapor_ix index'ini öyle kur ki bu sorgu bütün tabloyu okumak yerine index'i
-- kullansın. Bütün satırlar ve sütunlar kopyalanmalı.

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('73.4');

----------------------------------------------------------------------------------------------------
-- 73.5  Hangi index gereksiz?
--
-- odev_73_depo tablosunda iki index var: odev_73_dm_ix (sube_id, musteri_id) ve odev_73_m_ix
-- (musteri_id). Tabloya her gün çok satır yazılıyor ve her fazla index o yazmayı yavaşlatıyor. Birini
-- sil. Ama şu iki sorgu da index kullanmaya devam etsin:
--
--     SELECT COUNT(*) FROM odev_73_depo WHERE sube_id = 5;
--     SELECT * FROM odev_73_depo WHERE musteri_id = 42;

-- Önce bunu çalıştır:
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

-- Komutunu buraya yaz:


SELECT * FROM kontrol('73.5');
