-- 52. bölüm: Tablespace, segment ve disk alanı
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 52.1  Tablo mu büyük, index'leri mi?
--
-- GONDERI, HAREKET, ODEME, MUSTERI, CALISAN tabloları için table_name, tablo_kb ve bütün index'lerinin
-- toplamı olan index_kb sütunlarını getir. table_name sırasında.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('52.1');

----------------------------------------------------------------------------------------------------
-- 52.2  Tabloyu küçült
--
-- odev_52_log tablosundan binlerce satır silinmiş ama tablo hâlâ 100 bloktan fazla tutuyor. Kalan 100
-- satırı kaybetmeden 16 bloğun altına indir.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_52_log PURGE;
CREATE TABLE odev_52_log AS
SELECT level AS log_id, RPAD('kayıt', 100, '.') AS metin FROM dual CONNECT BY level <= 10000;
DELETE FROM odev_52_log WHERE MOD(log_id, 100) > 0;
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('52.2');

----------------------------------------------------------------------------------------------------
-- 52.3  Hangi depo gerçekten dolu?
--
-- odev_52_depo tablosunda depoların bugünkü durumu var: dosya_mb şimdiki boy, kullanilan_mb dolu
-- kısım, buyur ('E' ya da 'H') dosyanın kendi büyüyüp büyüyemediği, ust_sinir_mb büyüyebileceği en
-- fazla boy (büyümüyorsa boş). depo ve gerçek doluluğu tek ondalıkla yuzde olarak getir. Yalnızca
-- yüzde 85 ve üstünü (yuvarlamadan önceki değere göre), en doludan başlayarak.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_52_depo PURGE;
CREATE TABLE odev_52_depo (depo VARCHAR2(20), dosya_mb NUMBER, kullanilan_mb NUMBER, buyur CHAR(1), ust_sinir_mb NUMBER);
INSERT INTO odev_52_depo VALUES
  ('KARGO', 1000, 980, 'E', 32000), ('ARSIV', 5000, 4600, 'H', NULL), ('RAPOR', 9000, 8900, 'E', 10000),
  ('INDEXLER', 2000, 900, 'H', NULL), ('YEDEK', 6000, 5400, 'E', 4000), ('LOGLAR', 300, 260, 'E', 2000);
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('52.3');
