-- PostgreSQL, 9. bölüm: GROUP BY ve HAVING
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 9.1  Şehir başına müşteri
--
-- Her şehir için müşteri sayısını getir: sehir, adet.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('9.1');

----------------------------------------------------------------------------------------------------
-- 9.2  Çok kargo taşıyan kuryeler
--
-- En az 6 kargo teslim etmiş kuryelerin kurye_id değerini ve teslim sayısını (teslim) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('9.2');

----------------------------------------------------------------------------------------------------
-- 9.3  Ödeme yöntemleri
--
-- Her ödeme yöntemi için ödeme sayısını (adet), toplam tutarı (toplam) ve en son ödeme tarihini
-- (son_odeme) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('9.3');

----------------------------------------------------------------------------------------------------
-- 9.4  Birden çok kere ödenmiş
--
-- İki ya da daha çok ödeme kaydı olan kargoların gonderi_id, ödeme sayısı (adet) ve toplam ödenen
-- (odenen) değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('9.4');

----------------------------------------------------------------------------------------------------
-- 9.5  Ay ve hizmet
--
-- 2026'nın her ayı ve her hizmet için kabul edilen kargo sayısını getir. Başka yılların kargoları
-- karışmasın. Ay, ayın ilk günü olarak görünsün. Sütunlar: ay, hizmet, adet.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('9.5');
