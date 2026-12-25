-- PostgreSQL, 3. bölüm: WHERE, AND, OR: hangi satırlar?
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 3.1  Hafif ve pahalı
--
-- Desisi en çok 5 olduğu halde ücreti 200'den fazla olan kargoların takip_no, hizmet, desi, ucret
-- değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('3.1');

----------------------------------------------------------------------------------------------------
-- 3.2  Ocak ayının kargoları
--
-- Kabul tarihi 2026 Ocak ayında olan kargoların gonderi_id ve kabul_tarihi değerlerini getir.
-- kabul_tarihi içinde saat de var.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('3.2');

----------------------------------------------------------------------------------------------------
-- 3.3  Parantez şart
--
-- Çıkış ya da varış şubesi 9 olan ve teslim edilmemiş kargoların gonderi_id, cikis_sube_id,
-- varis_sube_id, durum değerlerini getir. İade de "teslim edilmemiş" sayılır.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('3.3');

----------------------------------------------------------------------------------------------------
-- 3.4  İki ayrı grup
--
-- Şu iki gruptan birine giren kargoların gonderi_id, hizmet, desi, durum değerlerini getir: hizmeti
-- AYNI_GUN olup ücreti 300'den fazla olanlar ya da hizmeti STANDART olup desisi 30'dan büyük olanlar.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('3.4');

----------------------------------------------------------------------------------------------------
-- 3.5  Adında ara
--
-- Adının içinde an geçen bireysel müşterilerin ad ve sehir değerlerini getir (büyük küçük harfe
-- bakmadan, yani An da olur).

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('3.5');
