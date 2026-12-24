-- 58. bölüm: Vektör arama
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 58.1  Kırık fincana benzeyenler
--
-- Hazır odev_58_yorum(yorum_id, metin, anlam) tablosunda, 4 numaralı yoruma anlamca en yakın 3 yorumu
-- getir. Uzaklık ölçüsü COSINE. 4'ün kendisi listede olmasın. Sütunlar: yorum_id, metin. En yakın en
-- üstte.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_58_yorum PURGE;
CREATE TABLE odev_58_yorum (yorum_id NUMBER PRIMARY KEY, metin VARCHAR2(200), anlam VECTOR(3, FLOAT32));
INSERT INTO odev_58_yorum VALUES
  (1, 'Kargom üç gün geç geldi.', '[0.9,0,0.1]'),
  (2, 'Söz verilen günde ortada yoktu, hâlâ bekliyorum.', '[0.8,0,0.2]'),
  (3, 'Kutunun köşesi ezilmişti.', '[0,0.9,0.1]'),
  (4, 'Fincanlardan ikisi kırık çıktı.', '[0.1,0.9,0]'),
  (5, 'Kurye kapıyı çalmadan gitmiş.', '[0.3,0,0.8]'),
  (6, 'Kurye çok nazikti, paketi yukarı kadar taşıdı.', '[0,0.1,0.9]'),
  (7, 'Hem geç geldi hem ıslanmıştı.', '[0.7,0.7,0]'),
  (8, 'Telefonu açmadılar, saatlerce evde oturdum.', '[0.6,0,0.6]'),
  (9, 'Paket yırtılmış, içinden parça düşmüş.', '[0,1,0]');
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('58.1');

----------------------------------------------------------------------------------------------------
-- 58.2  Yorumları etiketle
--
-- odev_58_konu(konu, merkez) tablosunda üç konunun merkezi var: Gecikme, Hasar, Kurye.
-- odev_58_y(yorum_id, anlam) tablosundaki her yorumu en yakın konuyla etiketle. Uzaklık ölçüsü COSINE.
-- Sütunlar: yorum_id, konu.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_58_y PURGE;
DROP TABLE IF EXISTS odev_58_konu PURGE;
CREATE TABLE odev_58_konu (konu VARCHAR2(20) PRIMARY KEY, merkez VECTOR(3, FLOAT32));
INSERT INTO odev_58_konu VALUES ('Gecikme', '[1,0,0.1]'), ('Hasar', '[0.1,1,0]'), ('Kurye', '[0.1,0,1]');
CREATE TABLE odev_58_y (yorum_id NUMBER PRIMARY KEY, anlam VECTOR(3, FLOAT32));
INSERT INTO odev_58_y VALUES (1,'[0.9,0,0.1]'), (2,'[0.8,0,0.2]'), (3,'[0,0.9,0.1]'), (4,'[0.1,0.9,0]'), (5,'[0.3,0,0.8]'), (6,'[0,0.1,0.9]'), (7,'[0.6,0.7,0]'), (8,'[0.6,0,0.5]'), (9,'[0,1,0]');
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('58.2');

----------------------------------------------------------------------------------------------------
-- 58.3  Yalnızca gerçekten benzeyenler
--
-- odev_58_m(musteri_id, ad, oranlar) tablosunda müşterilerin kargo alışkanlıkları var. Aralarındaki
-- EUCLIDEAN uzaklık 0,15'ten küçük olan müşteri çiftlerini getir. Her çift bir kez görünsün, küçük
-- numaralı olan ad1, öbürü ad2 olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_58_m PURGE;
CREATE TABLE odev_58_m AS
SELECT g.gonderen_id AS musteri_id, m.ad, TO_VECTOR(JSON_ARRAY(ROUND(AVG(CASE hizmet WHEN 'STANDART' THEN 1 ELSE 0 END), 2), ROUND(AVG(CASE hizmet WHEN 'HIZLI' THEN 1 ELSE 0 END), 2), ROUND(AVG(CASE hizmet WHEN 'AYNI_GUN' THEN 1 ELSE 0 END), 2)), 3, FLOAT32) AS oranlar
FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY g.gonderen_id, m.ad HAVING COUNT(*) >= 3;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('58.3');
