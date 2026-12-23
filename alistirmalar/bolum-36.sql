-- 36. bölüm: Prosedür ve fonksiyon
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 36.1  Yaş hesaplayan fonksiyon
--
-- kidem_yil adında bir fonksiyon yaz: p_giris ve p_bugun tarihlerini alsın, aradaki tamamlanmış yıl
-- sayısını döndürsün. p_bugun verilmezse bugünü (SYSDATE) kullansın. p_giris boşsa NULL döndürsün.

CREATE OR REPLACE FUNCTION kidem_yil(
  p_giris IN DATE,
  p_bugun IN DATE DEFAULT SYSDATE
) RETURN NUMBER IS
BEGIN

END;
/

SELECT * FROM kontrol('36.1');

----------------------------------------------------------------------------------------------------
-- 36.2  Kargoyu teslim et
--
-- teslim_et adında bir prosedür yaz: p_gonderi numarasını ve p_zaman tarihini (varsayılan SYSDATE)
-- alsın.
-- - Kargonun durum'unu TESLIM, teslim_tarihi'ni p_zaman yapsın.
-- - hareket tablosuna TESLIM işlemi eklesin. sube_id, kargonun varış şubesi olsun. hareket_id için
-- MAX(hareket_id) + 1 kullan. (Gerçekte sequence kullanırdık.)
-- - Kargo zaten TESLIM ya da IADE ise -20030 hatası versin.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('36.2');

----------------------------------------------------------------------------------------------------
-- 36.3  İki değer birden
--
-- fiyat_araligi adında bir prosedür yaz: p_hizmet alsın, o hizmetin tarifedeki en düşük ve en yüksek
-- fiyatını p_en_az ve p_en_cok adlı OUT parametrelerle versin.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('36.3');
