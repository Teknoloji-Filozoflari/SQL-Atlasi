-- PostgreSQL, 12. bölüm: İç içe SELECT: önce içteki çalışır
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 12.1  En yeni şube
--
-- Açılış tarihi en yeni olan şubenin ad, sehir ve acilis değerlerini getir. Tarihi elle yazma, sorgu
-- bulsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('12.1');

----------------------------------------------------------------------------------------------------
-- 12.2  Ortalamadan pahalı kargolar
--
-- Ücreti, bütün kargoların ücret ortalamasından yüksek olan kargoların takip_no, hizmet, ucret
-- değerlerini getir. Sadece HIZLI hizmetler gelsin ama ortalama bütün kargolar üzerinden hesaplansın.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('12.2');

----------------------------------------------------------------------------------------------------
-- 12.3  İç Anadolu'ya gidenler
--
-- Varış şubesi İç Anadolu bölgesinde olan kargoların takip_no ve alici_ad değerlerini getir. JOIN
-- kullanma, iç içe SELECT ile çöz.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('12.3');

----------------------------------------------------------------------------------------------------
-- 12.4  Havaleyle ödeyen müşteriler
--
-- Kargosu için en az bir kere havaleyle (HAVALE) ödeme yapılmış müşterilerin adını getir. Her müşteri
-- bir kere görünsün.
-- Yol: odeme tablosu ödeme yöntemini ve kargo numarasını, gonderi tablosu göndereni (gonderen_id),
-- musteri tablosu adı bilir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('12.4');

----------------------------------------------------------------------------------------------------
-- 12.5  En yoğun şube
--
-- En çok kargo çıkaran şubenin adını ve kargo sayısını (adet) getir. LIMIT ve FETCH FIRST kullanmadan
-- çöz.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('12.5');
