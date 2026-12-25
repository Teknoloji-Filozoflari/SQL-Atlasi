-- PostgreSQL, 2. bölüm: SELECT: hangi sütunlar?
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 2.1  Şube tabelaları
--
-- Şubelerin adını ve şehrini tek sütunda, Kadıköy (İstanbul) biçiminde getir. Sütunun adı tabela
-- olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('2.1');

----------------------------------------------------------------------------------------------------
-- 2.2  Zam hesabı
--
-- Kuryelerin ad, soyad, maas değerlerini ve yüzde 12 zamlı maaşını getir. Yeni sütunun adı yeni_maas
-- olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('2.2');

----------------------------------------------------------------------------------------------------
-- 2.3  Hangi yollar kullanılıyor?
--
-- Kargoların gittiği farklı çıkış ve varış şubesi çiftlerini getir: cikis_sube_id, varis_sube_id.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('2.3');

----------------------------------------------------------------------------------------------------
-- 2.4  Kilo başına ücret
--
-- Desisi 30'dan büyük kargoların gonderi_id değerini ve kilogram başına ücretini (ucret / agirlik),
-- iki basamağa yuvarlayıp kilo_basi adıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('2.4');

----------------------------------------------------------------------------------------------------
-- 2.5  Kolinin ne kadarı?
--
-- Kargoların gonderi_id, desi değerlerini ve 35 desilik bir kolinin ne kadarını doldurduklarını
-- koli_orani adıyla getir. Oran küsuratlı olsun, iki basamağa yuvarla: 12 desilik kargo 0.34.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('2.5');
