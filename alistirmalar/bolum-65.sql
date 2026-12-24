-- 65. bölüm: Tablolar arası kural: assertion
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 65.1  Rafın taşıma sınırı
--
-- raf tablosunda her rafın sinir_kg değeri, kutu tablosunda her kutunun raf_id ve agirlik değeri var.
-- Tek bir kutunun ağırlığı, durduğu rafın sınırını aşamasın. Kural iki tarafı da korusun: ağır kutu
-- konurken de, rafın sınırı düşürülürken de. Kuralın adı kutu_rafa_sigsin olsun.
-- Bu soru 26ai ister (23.26.1 ve sonrası).

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS kutu CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS raf CASCADE CONSTRAINTS PURGE;
CREATE TABLE raf (raf_id NUMBER PRIMARY KEY, sinir_kg NUMBER NOT NULL);
CREATE TABLE kutu (kutu_id NUMBER PRIMARY KEY, raf_id NUMBER NOT NULL REFERENCES raf, agirlik NUMBER NOT NULL);
INSERT INTO raf VALUES (1, 50);
INSERT INTO raf VALUES (2, 10);
INSERT INTO kutu VALUES (1, 1, 40);
INSERT INTO kutu VALUES (2, 2, 10);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('65.1');

----------------------------------------------------------------------------------------------------
-- 65.2  Tek açık vardiya
--
-- vardiya tablosunda her kuryenin vardiyaları duruyor. bitis sütunu boşsa vardiya hâlâ açık demek. Bir
-- kuryenin aynı anda en çok bir açık vardiyası olabilsin, bitmiş vardiyaları istediği kadar olsun.
-- Bunu her sürümde çalışan bir index ile sağla, adı vardiya_tek_acik_ux olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS vardiya PURGE;
CREATE TABLE vardiya (vardiya_id NUMBER PRIMARY KEY, kurye_id NUMBER NOT NULL, baslangic DATE NOT NULL, bitis DATE);
INSERT INTO vardiya VALUES (1, 111, DATE '2026-03-01', DATE '2026-03-02');
INSERT INTO vardiya VALUES (2, 111, DATE '2026-03-02', DATE '2026-03-03');
INSERT INTO vardiya VALUES (3, 111, DATE '2026-03-03', NULL);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('65.2');
