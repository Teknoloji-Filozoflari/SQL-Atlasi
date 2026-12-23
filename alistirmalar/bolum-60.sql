-- 60. bölüm: Metin arama ve konum verisi
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.
-- Bu bölümün soruları tam kurulumda çözülür (port 1522). Nasıl açılacağı bölümün başında.

----------------------------------------------------------------------------------------------------
-- 60.1  Geç kaldığını söyleyenler
--
-- Yorumunda "geç geldi" ya da "geç kaldı" diyenlerin kargolarını bul. Harf yazımı fark etmesin.
-- takip_no, kurye (kuryenin adı) ve metin gelsin, takip numarasına göre sıralı olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('60.1');

----------------------------------------------------------------------------------------------------
-- 60.2  Müşteri arama kutusu
--
-- Gişedekiler müşteriyi adının bir kelimesiyle arıyor ve Türkçe harf kullanmıyor: "isil" yazınca Işıl
-- Tekin çıkmalı. musteri tablosunun ad sütununa, bölümde kurduğumuz harf_ayari ile odev_60_ara adında
-- bir metin index'i kur. Yeni müşteri COMMIT ile birlikte aranabilsin.

-- Önce bunu çalıştır:
DROP INDEX IF EXISTS odev_60_ara;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('60.2');

----------------------------------------------------------------------------------------------------
-- 60.3  Samsun'a en yakın iki şube
--
-- Samsun'da (boylam 36.33, enlem 41.29) yeni bir müşteri var. Ona en yakın iki şubenin adını (ad) ve
-- kilometre olarak yuvarlanmış uzaklığını (km) getir, yakın olan üstte olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('60.3');

----------------------------------------------------------------------------------------------------
-- 60.4  Her şubenin en yakın komşusu
--
-- Bir şube kapandığında yükünü en yakın şube alacak. Her şube için en yakın başka şubeyi bul: sube,
-- komsu, km (yuvarlanmış). Şube adına göre sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('60.4');
