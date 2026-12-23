-- 33. bölüm: PL/SQL içinde SQL
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 33.1  Şubeye zam
--
-- zam_yap adında bir prosedür yaz. Çalışınca deneme_personel tablosunda 4 numaralı şubedeki herkesin
-- maaşını yüzde 10 artırsın ve kaç kişiye zam yaptığını 5 kişiye zam yapıldı biçiminde yazsın. COMMIT
-- yazma.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_personel PURGE;
CREATE TABLE deneme_personel AS SELECT calisan_id, ad, sube_id, maas FROM calisan;

CREATE OR REPLACE PROCEDURE zam_yap IS
BEGIN

END;
/

SELECT * FROM kontrol('33.1');

----------------------------------------------------------------------------------------------------
-- 33.2  Varsa artır, yoksa ekle
--
-- sayac_artir adında bir prosedür yaz. sayac tablosunda bugünün satırı (gun = TRUNC(SYSDATE)) varsa
-- adet'i 1 artırsın, yoksa adet = 1 ile yeni satır eklesin. MERGE kullanmadan, SQL%ROWCOUNT ya da
-- SQL%NOTFOUND ile çöz.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS sayac PURGE;
CREATE TABLE sayac (gun DATE PRIMARY KEY, adet NUMBER NOT NULL);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('33.2');
