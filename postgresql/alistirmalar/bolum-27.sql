-- PostgreSQL, 27. bölüm: Tablo kurmak: veri tipleri ve kurallar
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
  kupon_id integer,
  ...
);

SELECT * FROM kontrol('27.1');

----------------------------------------------------------------------------------------------------
-- 27.2  Bozuk tabloyu onar
--
-- Birisi servis_kaydi tablosunu hiç kural koymadan kurmuş. Aynı adla, doğru tiplerle yeniden kur:
-- servis_id birincil anahtar olsun ve numarayı PostgreSQL versin, plaka boş olmasın, tarih gerçek bir
-- tarih olsun ve yazılmazsa bugünü alsın, tutar iki ondalıklı para olsun ve eksi olamasın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS servis_kaydi;
CREATE TABLE servis_kaydi (servis_id text, plaka text, tarih text, tutar text);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('27.2');

----------------------------------------------------------------------------------------------------
-- 27.3  Hangisi sığmaz?
--
-- Müşteri adları, alanları baytla ölçen eski bir sisteme gönderilecek. Baytı harfinden çok olan adları
-- bul: ad, harf sayısı ve bayt sayısını getir. Yalnızca harf olarak 14 ve altında olanlara bak.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('27.3');

----------------------------------------------------------------------------------------------------
-- 27.4  Durakların yerini değiştir
--
-- Kuryenin rotasını tutan rota tablosunu kur: durak_id (birincil anahtar), sira (boş olamaz). Aynı
-- sıra numarası iki durakta olamaz, bu kısıtın adı rota_sira_uk olsun. Ama iki durağın yerini
-- değiştirirken numaralar bir an için aynı olabilsin: kısıt COMMIT'e kadar beklesin.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS rota;

CREATE TABLE rota (
  durak_id integer PRIMARY KEY,
  sira     integer
);

SELECT * FROM kontrol('27.4');
