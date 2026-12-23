-- 40. bölüm: BULK COLLECT ve FORALL
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 40.1  Toplu ücret indirimi
--
-- toplu_indirim adında bir prosedür yaz. deneme_gonderi tablosundaki HIZLI kargoların numaralarını
-- BULK COLLECT ile al, sonra FORALL ile ücretlerini yüzde 5 düşür. En sonda kaç satır güncellendiğini
-- 18 kargoya indirim biçiminde yaz.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_gonderi PURGE;
CREATE TABLE deneme_gonderi AS SELECT gonderi_id, hizmet, ucret FROM gonderi;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('40.1');

----------------------------------------------------------------------------------------------------
-- 40.2  Paket paket gez
--
-- hareket tablosunun numaralarını (hareket_id sırasıyla) cursor ve LIMIT 50 ile çek. Her pakette kaç
-- satır geldiğini Paket 1: 50 biçiminde yaz. En sonda Toplam: 281 yaz.

CREATE OR REPLACE PROCEDURE odev_40_2 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('40.2');
