-- PostgreSQL, 14. bölüm: WITH: iç içeyi yukarıdan aşağı yazmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 14.1  İç içeyi WITH'e çevir
--
-- Şu sorguyu WITH ile yeniden yaz: en az 8 kargo çıkarmış şubelerin adı (ad) ve kargo sayısı (adet).

SELECT s.ad, x.adet
FROM  (SELECT cikis_sube_id, COUNT(*) AS adet
       FROM   gonderi
       GROUP  BY cikis_sube_id) x
JOIN   sube s ON s.sube_id = x.cikis_sube_id
WHERE  x.adet >= 8;

SELECT * FROM kontrol('14.1');

----------------------------------------------------------------------------------------------------
-- 14.2  Müşteri özeti
--
-- İki parça kur: müşteri başına kargo sayısı ve toplam ücret (kargo), müşteri başına şikâyet sayısı
-- (dert). Sonra en az bir şikâyeti olan müşterilerin ad, kargo_sayisi, toplam, sikayet_sayisi
-- değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('14.2');

----------------------------------------------------------------------------------------------------
-- 14.3  Boş günler de görünsün
--
-- 1 ile 7 Mart 2026 arasındaki her gün için teslim edilen kargo sayısını getir. Hiç teslim olmayan gün
-- 0 yazsın. Sütunlar: gun, teslim.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('14.3');
