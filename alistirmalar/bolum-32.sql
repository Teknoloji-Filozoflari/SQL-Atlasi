-- 32. bölüm: IF, CASE ve döngüler
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 32.1  Fiyat cetveli
--
-- 5'ten 30'a kadar beşer beşer desiler için bir cetvel yaz: 5'e kadar (5 dahil) 95, 15'e kadar 140,
-- sonrası 210. Her satır şöyle olsun: 5 desi: 95 TL.

CREATE OR REPLACE PROCEDURE odev_32_1 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('32.1');

----------------------------------------------------------------------------------------------------
-- 32.2  Yöneticiler zinciri
--
-- 111 numaralı çalışandan başla, en tepedeki yöneticiye kadar çık. Her adımda Murat Tez (Kurye)
-- biçiminde bir satır yaz.

CREATE OR REPLACE PROCEDURE odev_32_2 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('32.2');

----------------------------------------------------------------------------------------------------
-- 32.3  Kaç ayda kapanır?
--
-- Aylık 5000 liradan başlayan ve her ay 500 lira artan taksitlerle 40000 liralık bir borç kapatılıyor.
-- Her ay için 1. ay: 5000 ödendi, 35000 kaldı yaz. Son ay kalan borçtan fazlası ödenmez.

CREATE OR REPLACE PROCEDURE odev_32_3 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('32.3');
