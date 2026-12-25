-- PostgreSQL, 30. bölüm: Veri sözlüğü: veritabanına kendini sormak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 30.1  Tarih sütunları
--
-- Leylek Kargo tablolarındaki (sube, calisan, musteri, gonderi, hareket, odeme, sikayet) bütün date ve
-- timestamp sütunlarını bul: tablo adı, sütun adı, veri tipi.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('30.1');

----------------------------------------------------------------------------------------------------
-- 30.2  Birincil anahtarlar
--
-- Aynı yedi tablo ve tarife için birincil anahtarın sütunlarını getir: tablo, sutun, sira (anahtar
-- içindeki sırası).

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('30.2');

----------------------------------------------------------------------------------------------------
-- 30.3  Boş olabilen sütunlar
--
-- gonderi tablosunda hangi sütunlar boş (NULL) olabilir? Sütun adını tablodaki sırasıyla getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('30.3');
