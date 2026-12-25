-- PostgreSQL, 6. bölüm: Metin ve sayı fonksiyonları
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 6.1  Baş harfler
--
-- Şube müdürlerinin adının ilk harfini, bir nokta, bir boşluk ve soyadını birleştirip kisa_ad adıyla
-- getir: H. ... gibi.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('6.1');

----------------------------------------------------------------------------------------------------
-- 6.2  E-posta kullanıcı adı
--
-- E-postası dolu olan müşterilerin ad değerini ve e-postasında @ işaretinden önceki kısmı kullanici
-- adıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('6.2');

----------------------------------------------------------------------------------------------------
-- 6.3  Dört haneli şube kodu
--
-- Her şube için ad ve kod getir. Kod, S harfi ile başlayıp şube numarasını üç haneye tamamlasın: 4
-- numaralı şube S004 olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('6.3');

----------------------------------------------------------------------------------------------------
-- 6.4  Bozuk e-postalar
--
-- E-postası dolu olduğu halde @ işaretinden sonra hiç nokta geçmeyen müşterilerin ad ve eposta
-- değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('6.4');
