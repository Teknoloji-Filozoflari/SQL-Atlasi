-- 37. bölüm: Paket
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 37.1  İlk paketin
--
-- sube_araci adında bir paket yaz. İçinde iki fonksiyon olsun:
-- - ekip_sayisi(p_sube): o şubede hâlâ çalışan kişi sayısı
-- - ciro(p_sube): o şubeden çıkan kargoların toplam ücreti. Hiç kargo yoksa NULL değil 0.

CREATE OR REPLACE PACKAGE sube_araci AS
  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER;
  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER;
END sube_araci;
/
CREATE OR REPLACE PACKAGE BODY sube_araci AS

END sube_araci;
/

SELECT * FROM kontrol('37.1');

----------------------------------------------------------------------------------------------------
-- 37.2  Kapı bekçisi
--
-- tarife_yonet adında bir paket yaz. Dışarıya tek bir prosedür açık olsun: fiyat_degistir(p_hizmet,
-- p_desi_alt, p_fiyat). İçeride kontrol_et(p_fiyat) adlı özel bir prosedür olsun: fiyat boşsa, 0 ya da
-- daha küçükse ya da 1000'den büyükse -20200 hatası versin. fiyat_degistir önce onu çağırsın, sonra
-- tarife'yi güncellesin. Güncellenen satır yoksa -20201 hatası versin.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('37.2');
