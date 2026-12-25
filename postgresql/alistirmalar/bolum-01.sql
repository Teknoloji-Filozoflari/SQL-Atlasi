-- PostgreSQL, 1. bölüm: Veritabanının içine ilk bakış
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 1.1  Tabloyu tanı
--
-- musteri tablosundaki bütün satırları ve bütün sütunları getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('1.1');

----------------------------------------------------------------------------------------------------
-- 1.2  Bir kargonun ödemesi
--
-- 1006 numaralı kargonun ödemelerini odeme tablosundan bütün sütunlarıyla getir. Kaç parçada
-- ödendiğine dikkat et.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('1.2');
