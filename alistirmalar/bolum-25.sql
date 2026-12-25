-- 25. bölüm: MERGE: varsa güncelle, yoksa ekle
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 25.1  Müşteri listesini işle
--
-- gelen_musteri tablosundaki satırları deneme_musteri tablosuna işle: numarası varsa yalnızca telefon
-- değerini güncelle, yoksa satırı ekle.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_musteri PURGE;
DROP TABLE IF EXISTS gelen_musteri PURGE;
CREATE TABLE deneme_musteri AS SELECT musteri_id, ad, sehir, telefon FROM musteri;
CREATE TABLE gelen_musteri AS
  SELECT musteri_id, ad, sehir, '0850 000 00 0' || musteri_id AS telefon FROM musteri WHERE musteri_id IN (3, 6)
  UNION ALL
  SELECT 19, 'Lale Sönmez', 'Bursa', '0850 000 00 19' FROM dual;

MERGE INTO deneme_musteri m
USING gelen_musteri g
ON    ( )
...
;

SELECT * FROM kontrol('25.1');

----------------------------------------------------------------------------------------------------
-- 25.2  Özet tablo
--
-- musteri_ozet tablosunu güncel hale getir. Kargo göndermiş her müşteri için bir satır olsun:
-- musteri_id, kargo (sayı), toplam (ücret toplamı). Tabloda bazı müşteriler eski sayılarla duruyor,
-- bazıları hiç yok.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS musteri_ozet PURGE;
CREATE TABLE musteri_ozet (musteri_id NUMBER PRIMARY KEY, kargo NUMBER, toplam NUMBER);
INSERT INTO musteri_ozet VALUES (1, 2, 378), (2, 1, 184.5), (8, 4, 1000);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('25.2');
