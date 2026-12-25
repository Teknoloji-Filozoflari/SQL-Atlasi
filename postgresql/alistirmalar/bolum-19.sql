-- PostgreSQL, 19. bölüm: ROLLUP, FILTER, STRING_AGG: rapor biçimleri
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 19.1  Yönteme göre ödeme raporu
--
-- Ödemeleri ay (ay, '2026-01' biçiminde) ve yontem başına topla. Her ayın ara toplamı ve en altta
-- genel toplam da gelsin. Sütunlar: ay, yontem, toplam.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('19.1');

----------------------------------------------------------------------------------------------------
-- 19.2  Durumlar yan yana
--
-- Her hizmet için kaç kargonun TESLIM, kaçının IADE, kaçının YOLDA olduğunu yan yana getir. Sütunlar:
-- hizmet, teslim, iade, yolda. İstersen FILTER, istersen CASE kullan. Hiç yoksa 0 yazsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('19.2');

----------------------------------------------------------------------------------------------------
-- 19.3  Kargonun izi
--
-- Numarası 1010 ve altında olan her kargonun gonderi_id değerini ve hareketlerini, zaman sırasıyla,
-- aralarında ' > ' olacak şekilde tek hücrede (iz) getir. Örnek: KABUL > AKTARMA > VARIS.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('19.3');

----------------------------------------------------------------------------------------------------
-- 19.4  Bölge karnesi
--
-- Çıkış şubesinin bölgesine göre: bolge, kargo sayısı (kargo), iade sayısı (iade) ve o bölgeden kargo
-- göndermiş müşterilerin farklı şehirlerinin alfabetik, ', ' ile ayrılmış listesi (sehirler).

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('19.4');

----------------------------------------------------------------------------------------------------
-- 19.5  Son hareketi
--
-- Her kargo için: gonderi_id, hareket sayısı (adet), son hareketin zamanı (son_zaman) ve o son
-- hareketin islem değeri (son_islem). Yalnızca numarası 1040 ve üstünde olanlar.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('19.5');
