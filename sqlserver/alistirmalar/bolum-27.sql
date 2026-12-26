-- SQL Server, 27. bölüm: Tablo kurmak: veri tipleri ve kurallar
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 27.1  İndirim kuponu tablosu
--
-- kupon adında bir tablo kur:
-- - kupon_id: sayı, birincil anahtar
-- - kod: en çok 20 harf, boş olamaz, aynısından iki tane olamaz
-- - musteri_id: musteri tablosunda gerçekten var olmalı (boş olabilir)
-- - yuzde: sayı, boş olamaz, 1 ile 50 arasında
-- - bitis: tarih, boş olamaz

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS kupon;

CREATE TABLE kupon (
  kupon_id int,
  ...
);

EXEC kontrol '27.1';

----------------------------------------------------------------------------------------------------
-- 27.2  Bozuk tabloyu onar
--
-- Birisi servis_kaydi tablosunu hiç kural koymadan kurmuş. Aynı adla, doğru tiplerle yeniden kur:
-- servis_id birincil anahtar olsun ve numarayı SQL Server versin, plaka boş olmasın, tarih gerçek bir
-- tarih olsun ve yazılmazsa bugünü alsın, tutar iki ondalıklı para olsun ve eksi olamasın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS servis_kaydi;
CREATE TABLE servis_kaydi (servis_id nvarchar(50), plaka nvarchar(50), tarih nvarchar(50), tutar nvarchar(50));

-- Komutunu buraya yaz:


EXEC kontrol '27.2';

----------------------------------------------------------------------------------------------------
-- 27.3  Hangisi sığmaz?
--
-- Müşteri adları, alanları UTF-8 baytıyla ölçen eski bir sisteme gönderilecek. Baytı harfinden çok
-- olan adları bul: ad, harf sayısı (harf) ve bayt sayısı (bayt) getir. Yalnızca harf olarak 14 ve
-- altında olanlara bak.

CREATE OR ALTER PROCEDURE cevap AS
SELECT ...
;

EXEC kontrol '27.3';

----------------------------------------------------------------------------------------------------
-- 27.4  Durakların yerini değiştir
--
-- Kuryenin rotasını tutan rota tablosu hazır: durak_id, sira. Aynı sıra numarası iki durakta olamaz
-- (rota_sira_uk). 1 ve 2 numaralı durakların sırasını birbiriyle değiştir. Kısıtı kaldırma.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS rota;
CREATE TABLE rota (durak_id int PRIMARY KEY, sira int NOT NULL CONSTRAINT rota_sira_uk UNIQUE);
INSERT INTO rota VALUES (1, 1), (2, 2), (3, 3);

UPDATE rota SET sira = 2 WHERE durak_id = 1;

UPDATE rota SET sira = 1 WHERE durak_id = 2;

EXEC kontrol '27.4';
