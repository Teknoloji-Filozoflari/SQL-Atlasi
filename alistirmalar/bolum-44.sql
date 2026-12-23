-- 44. bölüm: Sağlam PL/SQL: yetki, kayıt, test ve ölçüm
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 44.1  Geri alınmayan iz
--
-- iz_birak adında bir prosedür yaz: p_mesaj alsın, iz_defteri tablosuna yazsın. Çağıran taraf ROLLBACK
-- yapsa da kayıt kalsın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS iz_defteri PURGE;
CREATE TABLE iz_defteri (ne_zaman TIMESTAMP DEFAULT SYSTIMESTAMP, mesaj VARCHAR2(200));

CREATE OR REPLACE PROCEDURE iz_birak(p_mesaj IN VARCHAR2) IS
BEGIN
  INSERT INTO iz_defteri (mesaj) VALUES (p_mesaj);
END;
/

SELECT * FROM kontrol('44.1');

----------------------------------------------------------------------------------------------------
-- 44.2  Kenarda yaşayan hata
--
-- Şu fonksiyon desiye göre fiyat grubu buluyor ama kenarlarda yanlış: 0 ve altı ile boş değer için
-- GECERSIZ, 5'e kadar (5 dahil) KUCUK, 15'e kadar (15 dahil) ORTA, 30'a kadar (30 dahil) BUYUK, üstü
-- OZEL olmalı. Düzelt.

CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  IF p_desi < 5 THEN
    RETURN 'KUCUK';
  ELSIF p_desi < 15 THEN
    RETURN 'ORTA';
  ELSIF p_desi < 30 THEN
    RETURN 'BUYUK';
  END IF;
  RETURN 'OZEL';
END;
/

SELECT * FROM kontrol('44.2');
