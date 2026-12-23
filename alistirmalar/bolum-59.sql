-- 59. bölüm: Graf sorguları
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 59.1  En az kaç adım?
--
-- Hazır odev_59_ag grafında düğüm sube (sube_id, ad), bağ hat. Nilüfer'den çıkıp en çok 4 adımda
-- ulaşılan her şubeyi ve ona en az kaç adımda ulaşıldığını getir. Sütunlar: ad, adim. Nilüfer'in
-- kendisi listede olmasın.

-- Önce bunu çalıştır:
DROP PROPERTY GRAPH IF EXISTS odev_59_ag;
DROP TABLE IF EXISTS odev_59_h PURGE;
CREATE TABLE odev_59_h (hat_id NUMBER PRIMARY KEY, nereden NUMBER NOT NULL, nereye NUMBER NOT NULL);
INSERT INTO odev_59_h VALUES (1,2,3),(2,3,2),(3,2,4),(4,4,2),(5,2,5),(6,5,2),(7,2,7),(8,7,2),(9,3,6),(10,6,3),(11,3,8),(12,8,3),(13,3,9),(14,9,3),(15,5,6),(16,6,10);
COMMIT;
CREATE PROPERTY GRAPH odev_59_ag VERTEX TABLES (sube KEY (sube_id) PROPERTIES (sube_id, ad)) EDGE TABLES (odev_59_h AS hat KEY (hat_id) SOURCE KEY (nereden) REFERENCES sube (sube_id) DESTINATION KEY (nereye) REFERENCES sube (sube_id) PROPERTIES (hat_id));

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('59.1');

----------------------------------------------------------------------------------------------------
-- 59.2  Para halkası
--
-- odev_59_para grafında düğüm hesap (hesap_id, sahip), bağ transfer (tutar). Paranın üç farklı hesap
-- arasında dönüp başladığı yere geldiği halkaları bul: a → b → c → a. Sütunlar: h1, h2, h3 (hesap
-- numaraları). Her halka bir kez görünsün, en küçük numara h1 olsun.

-- Önce bunu çalıştır:
DROP PROPERTY GRAPH IF EXISTS odev_59_para;
DROP TABLE IF EXISTS odev_59_t PURGE;
DROP TABLE IF EXISTS odev_59_hs PURGE;
CREATE TABLE odev_59_hs (hesap_id NUMBER PRIMARY KEY, sahip VARCHAR2(30));
INSERT INTO odev_59_hs VALUES (1,'Lodos Ltd'),(2,'Poyraz AŞ'),(3,'Meltem Ticaret'),(4,'Karayel Yapı'),(5,'Samyeli Gıda'),(6,'Keşişleme Oto'),(7,'Yıldız Tekstil');
CREATE TABLE odev_59_t (transfer_id NUMBER PRIMARY KEY, kimden NUMBER NOT NULL, kime NUMBER NOT NULL, tutar NUMBER);
INSERT INTO odev_59_t VALUES (1,2,3,5000),(2,3,1,4900),(3,1,2,5100),(4,4,5,700),(5,5,4,650),(6,5,7,9000),(7,7,6,8900),(8,6,5,8800),(9,2,6,300),(10,3,4,1200),(11,1,4,80);
COMMIT;
CREATE PROPERTY GRAPH odev_59_para VERTEX TABLES (odev_59_hs AS hesap KEY (hesap_id) PROPERTIES (hesap_id, sahip)) EDGE TABLES (odev_59_t AS transfer KEY (transfer_id) SOURCE KEY (kimden) REFERENCES hesap (hesap_id) DESTINATION KEY (kime) REFERENCES hesap (hesap_id) PROPERTIES (transfer_id, tutar));

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('59.2');

----------------------------------------------------------------------------------------------------
-- 59.3  Kendi grafın
--
-- "Arkadaşını getir" kampanyası için odev_59_davet adında bir property graph oluştur. Düğüm:
-- odev_59_uye tablosu (anahtar uye_id, özellikler uye_id, ad), etiketi uye. Bağ: odev_59_d tablosu
-- (anahtar davet_id, özellik davet_id), etiketi davet. Bağ, davet edenden (eden) gelene (gelen)
-- baksın.

-- Önce bunu çalıştır:
DROP PROPERTY GRAPH IF EXISTS odev_59_davet;
DROP TABLE IF EXISTS odev_59_d PURGE;
DROP TABLE IF EXISTS odev_59_uye PURGE;
CREATE TABLE odev_59_uye (uye_id NUMBER PRIMARY KEY, ad VARCHAR2(30));
INSERT INTO odev_59_uye VALUES (1,'Ayşe'),(2,'Burak'),(3,'Cansu'),(4,'Doruk'),(5,'Esra'),(6,'Ferit');
CREATE TABLE odev_59_d (davet_id NUMBER PRIMARY KEY, eden NUMBER NOT NULL REFERENCES odev_59_uye, gelen NUMBER NOT NULL REFERENCES odev_59_uye);
INSERT INTO odev_59_d VALUES (1,1,2),(2,1,3),(3,2,4),(4,4,5);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('59.3');
