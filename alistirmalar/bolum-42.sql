-- 42. bölüm: Tablo döndüren fonksiyonlar, SQL macro ve nesne tipleri
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 42.1  Parametreli liste
--
-- musteri_gecmisi adında bir SQL macro (tablo) yaz: p_musteri alsın, o müşterinin kargolarını
-- (takip_no, kabul_tarihi, durum, ucret) versin.

CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[

  ]';
END;
/

SELECT * FROM kontrol('42.1');

----------------------------------------------------------------------------------------------------
-- 42.2  Metni satırlara böl
--
-- parcala adında, t_metinler (TABLE OF VARCHAR2(200)) döndüren pipelined bir fonksiyon yaz: p_metin
-- içindeki virgülle ayrılmış parçaları, başındaki ve sonundaki boşlukları silerek satır satır versin.
-- 'Ankara, İzmir,Bursa' üç satır olsun. p_metin boşsa hiç satır gelmesin.

CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
BEGIN

  RETURN;
END;
/

SELECT * FROM kontrol('42.2');
