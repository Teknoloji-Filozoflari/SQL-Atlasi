-- PostgreSQL, 7. bölüm: Tarih ve zaman
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 7.1  Mart ayının teslimleri
--
-- Teslim tarihi 2026 Mart ayında olan kargoların gonderi_id ve teslim_tarihi değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('7.1');

----------------------------------------------------------------------------------------------------
-- 7.2  Söz geçti, kargo gelmedi
--
-- Bugün 26 Mart 2026. Söz tarihi bugünden önce olduğu halde teslim tarihi boş olan ve iade de olmamış
-- kargoların gonderi_id, durum, soz_tarihi ve kaç gün geçtiğini (gecen_gun) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('7.2');

----------------------------------------------------------------------------------------------------
-- 7.3  Kıdem
--
-- Kuryelerin ad, ise_giris değerlerini ve 26 Mart 2026 itibarıyla tamamladığı yıl sayısını kidem
-- adıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('7.3');

----------------------------------------------------------------------------------------------------
-- 7.4  Akşam kabulleri
--
-- Saat 17.00 ya da sonrasında kabul edilen kargoların gonderi_id değerini ve kabul saatini saat adıyla
-- 17:25 biçiminde getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('7.4');

----------------------------------------------------------------------------------------------------
-- 7.5  Berlin'deki ortağa
--
-- Almanya'daki ortağın, 1001 ile 1010 arasındaki kargoların kabul saatini kendi saatiyle görmek
-- istiyor. gonderi_id ve Berlin saatiyle kabul zamanını (berlin, 26.03.2026 14:30 biçiminde) getir.
-- Tablodaki saatler Türkiye saatidir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('7.5');
