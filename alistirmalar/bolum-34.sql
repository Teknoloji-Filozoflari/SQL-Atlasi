-- 34. bölüm: Cursor: satırları tek tek işlemek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 34.1  Geciken teslimatlar
--
-- Seyhan'dan (8) çıkan ve söz verilen günden sonra teslim edilen kargoları gonderi_id sırasıyla yaz:
-- LK... 2 gün geç. Gün farkı TRUNC(teslim_tarihi) - soz_tarihi. En sonda Toplam: 2 kargo gibi bir
-- satır olsun.

CREATE OR REPLACE PROCEDURE odev_34_1 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('34.1');

----------------------------------------------------------------------------------------------------
-- 34.2  Şube başlıklı liste
--
-- Açılışı 2017'den önce olan şubeleri sube_id sırasıyla gez. Her şube için önce adını, altına iki
-- boşluk girintiyle hâlâ çalışan kuryelerinin ad ve soyadını (calisan_id sırasıyla) yaz. Kuryesi yoksa
-- (kurye yok) yaz.

CREATE OR REPLACE PROCEDURE odev_34_2 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('34.2');

----------------------------------------------------------------------------------------------------
-- 34.3  Listeyi geri ver
--
-- musteri_kargolari adında bir prosedür yaz: p_musteri numarasını alsın, o müşterinin kargolarını
-- (takip_no, durum, ucret) p_liste adlı SYS_REFCURSOR çıkış parametresiyle geri versin. En yeni kargo
-- (gonderi_id büyük olan) başta olsun.

CREATE OR REPLACE PROCEDURE musteri_kargolari(
  p_musteri IN  NUMBER,
  p_liste   OUT SYS_REFCURSOR
) IS
BEGIN

END;
/

SELECT * FROM kontrol('34.3');
