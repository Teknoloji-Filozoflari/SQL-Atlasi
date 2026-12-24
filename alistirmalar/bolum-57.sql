-- 57. bölüm: JSON duality view: tablo ve belge aynı anda
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 57.1  Şube belgesi
--
-- odev_57_sube adında bir duality view oluştur. Kökü odev_57_s tablosu: _id (sube_id), ad, sehir.
-- İçinde calisanlar dizisi, odev_57_c tablosundan: no (calisan_id), ad, maas. Bu belgeyle **yalnızca
-- maas** değiştirilebilsin. Silme ve ekleme olmasın.

-- Önce bunu çalıştır:
DROP VIEW IF EXISTS odev_57_sube;
DROP TABLE IF EXISTS odev_57_c PURGE;
DROP TABLE IF EXISTS odev_57_s PURGE;
CREATE TABLE odev_57_s (sube_id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, sehir VARCHAR2(40) NOT NULL);
CREATE TABLE odev_57_c (calisan_id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, maas NUMBER, sube_id NUMBER NOT NULL REFERENCES odev_57_s);
INSERT INTO odev_57_s SELECT sube_id, ad, sehir FROM sube WHERE sube_id IN (4, 6);
INSERT INTO odev_57_c SELECT calisan_id, ad, maas, sube_id FROM calisan WHERE sube_id IN (4, 6);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('57.1');

----------------------------------------------------------------------------------------------------
-- 57.2  Belgeden rapor
--
-- Hazır odev_57_musteri duality view'ında belgeler {_id, ad, kargolar: [{no, durum, ucret}]}
-- biçiminde. Yalnızca bu view'ı kullanarak, kargosu olan her müşteri için ad, adet (kargo sayısı) ve
-- iade (durumu IADE olan kargo sayısı) getir.

-- Önce bunu çalıştır:
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_musteri AS
SELECT JSON {'_id' : m.musteri_id, 'ad' : m.ad,
             'kargolar' : [SELECT JSON {'no' : g.gonderi_id, 'durum' : g.durum, 'ucret' : g.ucret}
                           FROM gonderi g WHERE g.gonderen_id = m.musteri_id]}
FROM musteri m;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('57.2');

----------------------------------------------------------------------------------------------------
-- 57.3  Eskimiş belgeyi reddet
--
-- odev_57_kaydet(p_belge JSON) RETURN VARCHAR2 fonksiyonunu yaz. odev_57_kart duality view'ında, gelen
-- belgenin _id'sine ait belgeyi p_belge ile değiştirsin. Kaydettiyse KAYDEDILDI, belge bu arada
-- değişmişse ESKIMIS, böyle bir kayıt yoksa YOK döndürsün. Başka hatalar yutulmasın.

-- Önce bunu çalıştır:
DROP FUNCTION IF EXISTS odev_57_kaydet;
DROP VIEW IF EXISTS odev_57_kart;
DROP TABLE IF EXISTS odev_57_k PURGE;
CREATE TABLE odev_57_k (id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, puan NUMBER CHECK (puan BETWEEN 0 AND 100));
INSERT INTO odev_57_k VALUES (1, 'Defne', 10), (2, 'Kerem', 20);
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_kart AS
SELECT JSON {'_id' : k.id, 'ad' : k.ad, 'puan' : k.puan} FROM odev_57_k k WITH UPDATE;
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('57.3');
