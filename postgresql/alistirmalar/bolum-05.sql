-- PostgreSQL, 5. bölüm: ORDER BY ve LIMIT: sırala, ilkleri al
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 5.1  En yeni müşteriler
--
-- En son kaydolan beş müşterinin ad ve kayit_tarihi değerlerini, en yeniden eskiye getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('5.1');

----------------------------------------------------------------------------------------------------
-- 5.2  Prim sıralaması
--
-- Kuryeleri primi çok olandan az olana sırala. Primi boş olanlar en sonda dursun. Primi aynı ya da boş
-- olanları ada göre diz. Sütunlar: ad, prim.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('5.2');

----------------------------------------------------------------------------------------------------
-- 5.3  İkinci sayfa
--
-- Şikâyetler sayfa sayfa, 4'er 4'er gösteriliyor. En yeni açılandan eskiye doğru sıralanınca ikinci
-- sayfada görünecek şikâyetlerin sikayet_id, konu, acilis değerlerini getir. Aynı gün açılanlarda
-- numarası büyük olan önce gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('5.3');

----------------------------------------------------------------------------------------------------
-- 5.4  Eşitleri de al
--
-- Desisi en büyük üç kargonun gonderi_id ve desi değerlerini getir. Üçüncüyle aynı desiye sahip başka
-- kargo varsa o da listede olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('5.4');
