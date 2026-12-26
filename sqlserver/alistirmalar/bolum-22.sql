-- SQL Server, 22. bölüm: JSON ve XML
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 22.1  Notu olan siparişler
--
-- web_siparis tablosunda, belgesinde not alanı olan siparişlerin siparis_id ve müşteri adını (musteri)
-- getir.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS web_siparis;
CREATE TABLE web_siparis (siparis_id int PRIMARY KEY, belge json);
INSERT INTO web_siparis VALUES
  (1, N'{"musteri": "Defne Kitabevi", "sehir": "İstanbul", "hediye": false, "paketler": [{"desi": 4, "hizmet": "HIZLI"}, {"desi": 12, "hizmet": "STANDART"}]}'),
  (2, N'{"musteri": "Ayşe Tunalı", "sehir": "Ankara", "hediye": true, "not": "Kapıcıya bırakmayın", "paketler": [{"desi": 2, "hizmet": "AYNI_GUN"}]}'),
  (3, N'{"musteri": "Toros Zeytin", "sehir": "Adana", "paketler": [{"desi": 25, "hizmet": "STANDART"}, {"desi": 25, "hizmet": "STANDART"}, {"desi": 6, "hizmet": "HIZLI"}]}');

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '22.1';

----------------------------------------------------------------------------------------------------
-- 22.2  Paketleri say
--
-- Her siparişin siparis_id değerini, paket sayısını (paket) ve toplam desisini (toplam_desi) getir.
-- Tablo 22.1'deki hazırlıkta kuruldu.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '22.2';

----------------------------------------------------------------------------------------------------
-- 22.3  Şube belgesi
--
-- Marmara'daki her şube için {"ad": ..., "sehir": ...} biçiminde bir JSON metni (belge) üret. Her şube
-- ayrı satırda olsun.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '22.3';
