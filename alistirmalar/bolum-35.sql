-- 35. bölüm: Hata yönetimi
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 35.1  Güvenli arama
--
-- sube_adi_yaz adında bir prosedür yaz: p_sube numarasını alsın, şubenin adını yazsın. Böyle bir şube
-- yoksa hata vermek yerine 99 numaralı şube yok yazsın.

CREATE OR REPLACE PROCEDURE sube_adi_yaz(p_sube IN NUMBER) IS
  v_ad sube.ad%TYPE;
BEGIN

END;
/

SELECT * FROM kontrol('35.1');

----------------------------------------------------------------------------------------------------
-- 35.2  Kuralı koru
--
-- ucret_degistir adında bir prosedür yaz: p_gonderi ve p_ucret alsın.
-- - Yeni ücret 0 ya da daha küçükse ya da boşsa -20010 numaralı hata versin.
-- - Kargo teslim edilmişse (TESLIM) -20011 numaralı hata versin.
-- - Böyle bir kargo yoksa -20012 numaralı hata versin.
-- - Yoksa gonderi.ucret'i değiştirsin. COMMIT yazma.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('35.2');
