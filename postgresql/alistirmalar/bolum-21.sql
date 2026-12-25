-- PostgreSQL, 21. bölüm: Düzenli ifadeler: metinde desen aramak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 21.1  Cep telefonu olanlar
--
-- Temizlenmiş telefonu (yalnızca rakamlar, baştaki 90 ya da 0 atılmış) 5 ile başlayan müşterilerin ad
-- ve telefon değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('21.1');

----------------------------------------------------------------------------------------------------
-- 21.2  Bozuk e-postalar
--
-- E-postası yazılmış ama isim@alan.uzantı biçimine uymayan müşterilerin ad ve eposta değerlerini
-- getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('21.2');

----------------------------------------------------------------------------------------------------
-- 21.3  Alan adları
--
-- E-postası olan her müşterinin @ işaretinden sonraki kısmını (alan) ve o alanı kaç müşterinin
-- kullandığını (kac) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('21.3');

----------------------------------------------------------------------------------------------------
-- 21.4  Mesajdaki kargolar
--
-- Şu metindeki takip numaralarının gonderi tablosundaki takip_no ve durum değerlerini getir:
-- 'LK2600418, LK2600455 ve LK2600492 nerede kaldı?'

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('21.4');
