-- PostgreSQL, 8. bölüm: CASE WHEN: satıra göre karar vermek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 8.1  Maaş bandı
--
-- Her kuryenin adını, soyadını, maaşını ve maaş bandını getir. Band sütununun adı band olsun: 50000'in
-- altı Başlangıç, 50000 ile 52000 arası (iki uç dahil) Orta, daha fazlası Kıdemli.
-- Tablo calisan, kurye olanların gorev değeri Kurye.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('8.1');

----------------------------------------------------------------------------------------------------
-- 8.2  Prim durumu
--
-- Kuryelerin adını ve prim_durumu sütununu getir. Primi boş olana Yok, 5000 ve üzeri olana Yüksek,
-- diğerlerine Normal yaz.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('8.2');

----------------------------------------------------------------------------------------------------
-- 8.3  Şube karnesi
--
-- Her çıkış şubesi (cikis_sube_id) için üç sayı getir: toplam kargo sayısı, teslim edilenlerin sayısı
-- ve yurt_ici_hizli adıyla, hizmeti HIZLI ya da AYNI_GUN olanların sayısı.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('8.3');

----------------------------------------------------------------------------------------------------
-- 8.4  Gecikme cezası
--
-- Teslim edilmiş kargolar için takip_no ve ceza getir. Teslim günü söz verilen günden sonraysa ceza
-- ücretin yüzde 10'u, değilse 0. Teslim tarihinde saat de var, o yüzden gün olarak karşılaştır:
-- teslim_tarihi::date.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('8.4');

----------------------------------------------------------------------------------------------------
-- 8.5  Aranacaklar listesi
--
-- Teslim edilmemiş kargoları (durumu TESLIM ve IADE dışında olanlar) gonderi_id, durum olarak getir.
-- Sıra şöyle olsun: önce DAGITIMDA, sonra YOLDA, en son KABUL. Aynı durumdakiler gonderi_id sırasında.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('8.5');
