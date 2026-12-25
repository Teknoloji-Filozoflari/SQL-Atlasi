-- PostgreSQL, 15. bölüm: UNION, INTERSECT, EXCEPT: sonuçları alt alta koymak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 15.1  Hiç kargo vermemiş müşteriler
--
-- EXCEPT ile hiç kargo göndermemiş müşterilerin musteri_id değerlerini bul.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('15.1');

----------------------------------------------------------------------------------------------------
-- 15.2  Telefon rehberi
--
-- Çalışanlar ve müşterileri tek listede topla. Sütunlar: ad, kim. Çalışanların adı ad soyad biçiminde,
-- kim sütunu Çalışan ya da Müşteri olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('15.2');

----------------------------------------------------------------------------------------------------
-- 15.3  Hem çıkış hem varış
--
-- Hem en az bir hızlı kargonun çıktığı hem de en az bir hızlı kargonun vardığı şubelerin numaralarını
-- sube_id adıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('15.3');

----------------------------------------------------------------------------------------------------
-- 15.4  Tabloya toplam satırı eklemek
--
-- Ödeme yöntemlerine göre toplam tutarı getir, en alta da TOPLAM satırı ekle. Sütunlar: yontem, tutar.
-- Yöntemler ada göre sıralı, TOPLAM en sonda olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('15.4');
