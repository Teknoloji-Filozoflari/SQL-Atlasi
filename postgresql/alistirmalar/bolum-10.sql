-- PostgreSQL, 10. bölüm: INNER JOIN: iki tabloyu yan yana getirmek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 10.1  Kim, hangi şubede?
--
-- Kuryelerin ad, soyad değerlerini ve çalıştıkları şubenin adını sube adıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('10.1');

----------------------------------------------------------------------------------------------------
-- 10.2  Şikâyet eden müşteriler
--
-- Her şikâyet için şikâyetin konusunu ve kargoyu gönderen müşterinin adını getir: konu, musteri.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('10.2');

----------------------------------------------------------------------------------------------------
-- 10.3  Bölge ciroları
--
-- Kargonun çıktığı şubenin bölgesine göre kargo sayısını (kargo) ve toplam ücreti (ciro) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('10.3');

----------------------------------------------------------------------------------------------------
-- 10.4  Yanlış ücret var mı?
--
-- Tarifeyle karşılaştır: bireysel müşterilerin kargolarından, ücreti tarifedeki fiyattan farklı olan
-- kaç tane var? Tek sütun: farkli.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('10.4');

----------------------------------------------------------------------------------------------------
-- 10.5  Aynı şehre kargo
--
-- Çıkış ve varış şubesi aynı şehirde olan kargoların gonderi_id, iki şubenin adı (nereden, nereye) ve
-- sehir değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('10.5');
