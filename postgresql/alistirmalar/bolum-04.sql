-- PostgreSQL, 4. bölüm: NULL: bilinmeyen değer
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 4.1  Kuryesi atanmamış kargolar
--
-- Kuryesi henüz atanmamış kargoların gonderi_id, durum ve kabul_tarihi değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('4.1');

----------------------------------------------------------------------------------------------------
-- 4.2  Kimin primi eksik?
--
-- Bütün kuryelerin ad, maas, prim ve toplam kazancını (toplam) getir. Primi boş olanın toplamı maaşı
-- kadar olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('4.2');

----------------------------------------------------------------------------------------------------
-- 4.3  5 puan almayanlar
--
-- Puanı 5 olmayan şikâyetlerin sikayet_id, konu, puan değerlerini getir. Henüz puan verilmemiş olanlar
-- da listede olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('4.3');

----------------------------------------------------------------------------------------------------
-- 4.4  Kargo nerede?
--
-- Numarası 1045 ve üstü olan kargoların gonderi_id değerini ve teslim_durumu adında bir sütun getir:
-- teslim tarihi doluysa teslim edildi, boşsa teslim edilmedi yazsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('4.4');

----------------------------------------------------------------------------------------------------
-- 4.5  Ulaşım satırı
--
-- Her müşteri için ad ve ulasim getir. ulasim, telefon ile e-postanın arasına  /  konmuş hâli olsun.
-- Biri boşsa yalnızca dolu olan, ayraçsız yazılsın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('4.5');
