-- MySQL, 28. bölüm: Tabloyu değiştirmek, numara üretmek, hesaplanan sütun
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
CREATE TABLE deneme_arac (arac_id int PRIMARY KEY, plaka varchar(8));
INSERT INTO deneme_arac VALUES (1, '34LYK01');

-- Komutunu buraya yaz:


CALL kontrol('28.1');

----------------------------------------------------------------------------------------------------
-- 28.2  Tam ad kendiliğinden
--
-- deneme_kisi tablosuna tam_ad adında bir hesaplanan sütun ekle: ad, bir boşluk, soyad. Ad değişince
-- kendiliğinden değişmeli.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_kisi;
CREATE TABLE deneme_kisi AS SELECT calisan_id, ad, soyad FROM calisan WHERE sube_id = 4;

-- Komutunu buraya yaz:


CALL kontrol('28.2');

----------------------------------------------------------------------------------------------------
-- 28.3  Numarayı veritabanı versin
--
-- İadeleri tutacak iade tablosunu kur: iade_no birincil anahtar olsun, numarayı MySQL versin ve
-- 1000'den başlasın. gonderi_id sayı, boş olamaz.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS iade;

CREATE TABLE iade (
  iade_no    int,
  gonderi_id int
);

CALL kontrol('28.3');
