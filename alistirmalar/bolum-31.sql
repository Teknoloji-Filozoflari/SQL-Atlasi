-- 31. bölüm: İlk PL/SQL bloğu
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 31.1  Şube tanıtımı
--
-- 6 numaralı şubenin adını, şehrini ve açılış yılını okuyup tek satır yaz: Çankaya, Ankara, 2016
-- yılından beri gibi. (Yılı TO_CHAR(acilis, 'YYYY') verir.)

CREATE OR REPLACE PROCEDURE odev_31_1 IS
  v_ad  sube.ad%TYPE;

BEGIN
  SELECT 

  DBMS_OUTPUT.PUT_LINE( );
END;
/

SELECT * FROM kontrol('31.1');

----------------------------------------------------------------------------------------------------
-- 31.2  Üç satırlık özet
--
-- gonderi tablosundan üç sayı oku ve üç ayrı satıra yaz: toplam kargo, teslim edilen kargo, toplam
-- ücret. Tam olarak şu biçimde:
-- Toplam: 60
-- Teslim: ...
-- Ücret: ...

CREATE OR REPLACE PROCEDURE odev_31_2 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('31.2');

----------------------------------------------------------------------------------------------------
-- 31.3  Yüzde hesabı
--
-- Kadıköy şubesinden (4) çıkan kargoların kaçta kaçı teslim edilmiş? Yüzdeyi virgülden sonra bir
-- basamağa yuvarla ve Kadıköy teslim oranı: %81,3 biçiminde yaz. (Virgül ya da nokta olması oturum
-- ayarına bağlı, ikisi de olur.)

CREATE OR REPLACE PROCEDURE odev_31_3 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('31.3');
