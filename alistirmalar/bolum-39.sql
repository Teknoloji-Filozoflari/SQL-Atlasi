-- 39. bölüm: Record ve koleksiyonlar
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 39.1  Şehir şehir müşteri
--
-- Müşterileri gezip her şehirde kaç müşteri olduğunu bir associative array'de say, sonra şehir adına
-- göre sırayla Ankara: 3 biçiminde yaz. GROUP BY kullanma, amaç koleksiyonla yapmak.

CREATE OR REPLACE PROCEDURE odev_39_1 IS
BEGIN
  ...
END;
/

SELECT * FROM kontrol('39.1');

----------------------------------------------------------------------------------------------------
-- 39.2  Listeyle ara
--
-- Önce t_sube_listesi adında, NUMBER tutan bir nested table tipi kur (CREATE TYPE). Sonra liste_cirosu
-- adında bir fonksiyon yaz: p_subeler t_sube_listesi alsın, o şubelerden çıkan kargoların toplam
-- ücretini döndürsün. Liste boşsa 0.

CREATE OR REPLACE TYPE t_sube_listesi IS TABLE OF NUMBER;
/
CREATE OR REPLACE FUNCTION liste_cirosu(p_subeler IN t_sube_listesi) RETURN NUMBER IS
  v_toplam NUMBER;
BEGIN

END;
/

SELECT * FROM kontrol('39.2');
