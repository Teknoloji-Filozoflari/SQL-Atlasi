-- MySQL, 25. bölüm: Varsa güncelle, yoksa ekle
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 25.1  Müşteri listesini işle
--
-- gelen_musteri tablosundaki satırları deneme_musteri tablosuna işle: numarası varsa yalnızca telefon
-- değerini güncelle, yoksa satırı ekle.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_musteri;
DROP TABLE IF EXISTS gelen_musteri;
CREATE TABLE deneme_musteri (PRIMARY KEY (musteri_id)) AS SELECT musteri_id, ad, sehir, telefon FROM musteri;
CREATE TABLE gelen_musteri (musteri_id int, ad varchar(60), sehir varchar(30), telefon varchar(20));
INSERT INTO gelen_musteri
  SELECT musteri_id, ad, sehir, CONCAT('0850 000 00 0', musteri_id) FROM musteri WHERE musteri_id IN (3, 6)
  UNION ALL
  SELECT 19, 'Lale Sönmez', 'Bursa', '0850 000 00 19';

INSERT INTO deneme_musteri (musteri_id, ad, sehir, telefon)
SELECT
FROM   gelen_musteri g
ON DUPLICATE KEY UPDATE
;

CALL kontrol('25.1');

----------------------------------------------------------------------------------------------------
-- 25.2  Özet tablo
--
-- musteri_ozet tablosunu güncel hale getir. Kargo göndermiş her müşteri için bir satır olsun:
-- musteri_id, kargo (sayı), toplam (ücret toplamı). Tabloda bazı müşteriler eski sayılarla duruyor,
-- bazıları hiç yok.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS musteri_ozet;
CREATE TABLE musteri_ozet (musteri_id int PRIMARY KEY, kargo int, toplam decimal(10,2));
INSERT INTO musteri_ozet VALUES (1, 2, 378), (2, 1, 184.5), (8, 4, 1000);

-- Komutunu buraya yaz:


CALL kontrol('25.2');
