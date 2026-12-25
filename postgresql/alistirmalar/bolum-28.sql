-- PostgreSQL, 28. bölüm: Tabloyu değiştirmek, numara üretmek, hesaplanan sütun
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 28.1  Tabloyu büyüt
--
-- deneme_arac tablosunda şu değişiklikleri yap:
-- - plaka 15 harfe kadar değer alabilsin
-- - aktif adında, varsayılanı 'E' olan, boş olamayan 1 harflik bir sütun eklensin
-- - aktif yalnızca 'E' ya da 'H' olabilsin

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_arac;
CREATE TABLE deneme_arac (arac_id integer PRIMARY KEY, plaka varchar(8));
INSERT INTO deneme_arac VALUES (1, '34LYK01');

-- Komutunu buraya yaz:


SELECT * FROM kontrol('28.1');

----------------------------------------------------------------------------------------------------
-- 28.2  Tam ad kendiliğinden
--
-- deneme_kisi tablosuna tam_ad adında bir hesaplanan sütun ekle: ad, bir boşluk, soyad. Ad değişince
-- kendiliğinden değişmeli.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_kisi;
CREATE TABLE deneme_kisi AS SELECT calisan_id, ad, soyad FROM calisan WHERE sube_id = 4;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('28.2');

----------------------------------------------------------------------------------------------------
-- 28.3  Kendi sıran
--
-- 1000'den başlayan ve 10'ar artan iade_no adında bir sequence kur.

-- Önce bunu çalıştır:
DROP SEQUENCE IF EXISTS iade_no;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('28.3');
