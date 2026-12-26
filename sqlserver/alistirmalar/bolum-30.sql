-- SQL Server, 30. bölüm: Veri sözlüğü: veritabanına kendini sormak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 30.1  Tarih sütunları
--
-- Leylek Kargo tablolarındaki (sube, calisan, musteri, gonderi, hareket, odeme, sikayet) bütün tarih
-- sütunlarını (date ve datetime2) bul: tablo adı, sütun adı, veri tipi.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '30.1';

----------------------------------------------------------------------------------------------------
-- 30.2  Birincil anahtarlar
--
-- Aynı yedi tablo ve tarife için birincil anahtarın sütunlarını getir: tablo, sutun, sira (anahtar
-- içindeki sırası).

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '30.2';

----------------------------------------------------------------------------------------------------
-- 30.3  Boş olabilen sütunlar
--
-- gonderi tablosunda hangi sütunlar boş (NULL) olabilir? Sütun adını tablodaki sırasıyla getir.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '30.3';
