-- 53. bölüm: Yedek, geri dönüş ve flashback
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 53.1  Kim zam almış?
--
-- odev_53_tarife tablosundaki fiyatlar az önce değişti. ODEV_53_ONCE yer imindeki hali ile şimdiki
-- hali karşılaştır. Yalnızca fiyatı değişen satırlar için hizmet, desi_alt, eski, yeni getir, hizmet
-- ve desi_alt sırasında. Yer iminin SCN'ini odev_53_scn function'ı verir.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_53_tarife PURGE;
CREATE TABLE odev_53_tarife AS SELECT * FROM tarife;
BEGIN
  DBMS_SESSION.SLEEP(6);
  FOR r IN (SELECT name FROM v$restore_point WHERE name = 'ODEV_53_ONCE') LOOP
    EXECUTE IMMEDIATE 'DROP RESTORE POINT odev_53_once';
  END LOOP;
END;
/
CREATE RESTORE POINT odev_53_once;
CREATE OR REPLACE FUNCTION odev_53_scn RETURN NUMBER IS
  v_scn NUMBER;
BEGIN
  SELECT scn INTO v_scn FROM v$restore_point WHERE name = 'ODEV_53_ONCE';
  RETURN v_scn;
END;
/
UPDATE odev_53_tarife SET fiyat = fiyat * 1.1 WHERE desi_alt >= 16;
COMMIT;
UPDATE odev_53_tarife SET fiyat = fiyat;
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('53.1');

----------------------------------------------------------------------------------------------------
-- 53.2  Kazayı düzelt, sonrasını koru
--
-- odev_53_sube tablosunda sırayla şunlar oldu: ODEV_53_KAZA_ONCESI yer imi kondu, biri yanlışlıkla
-- bütün şubelerin bolge bilgisini Ege yaptı, sonra 11 numaralı yeni şube doğru bilgilerle eklendi.
-- Eski şubelerin bölgesini geri getir, yeni şubeye dokunma. SCN'i odev_53_kaza function'ı verir. İşin
-- bitince COMMIT et.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_53_sube PURGE;
CREATE TABLE odev_53_sube (sube_id NUMBER, ad VARCHAR2(40), bolge VARCHAR2(20)) ENABLE ROW MOVEMENT;
INSERT INTO odev_53_sube SELECT sube_id, ad, bolge FROM sube;
COMMIT;
BEGIN
  DBMS_SESSION.SLEEP(6);
  FOR r IN (SELECT name FROM v$restore_point WHERE name = 'ODEV_53_KAZA_ONCESI') LOOP
    EXECUTE IMMEDIATE 'DROP RESTORE POINT odev_53_kaza_oncesi';
  END LOOP;
END;
/
CREATE RESTORE POINT odev_53_kaza_oncesi;
CREATE OR REPLACE FUNCTION odev_53_kaza RETURN NUMBER IS
  v_scn NUMBER;
BEGIN
  SELECT scn INTO v_scn FROM v$restore_point WHERE name = 'ODEV_53_KAZA_ONCESI';
  RETURN v_scn;
END;
/
UPDATE odev_53_sube SET bolge = 'Ege';
COMMIT;
INSERT INTO odev_53_sube VALUES (11, 'Serdivan', 'Marmara');
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('53.2');

----------------------------------------------------------------------------------------------------
-- 53.3  Hangi yedekler lazım?
--
-- odev_53_yedek (yedek_no, tur, bitis) tablosunda TAM ve ARTIMLI yedekler var. 26 Mart 2026 saat
-- 14.30'a dönmek için gereken yedekleri sırayla getir: o andan önce biten son tam yedek ve ondan
-- sonra, yine 14.30'dan önce biten bütün artımlılar. Sütunlar: yedek_no, tur, bitis.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_53_yedek PURGE;
CREATE TABLE odev_53_yedek (yedek_no NUMBER, tur VARCHAR2(10), bitis DATE);
INSERT INTO odev_53_yedek VALUES
  (1, 'TAM',     TO_DATE('2026-03-15 03:40', 'YYYY-MM-DD HH24:MI')),
  (2, 'ARTIMLI', TO_DATE('2026-03-16 03:10', 'YYYY-MM-DD HH24:MI')),
  (3, 'TAM',     TO_DATE('2026-03-22 03:45', 'YYYY-MM-DD HH24:MI')),
  (4, 'ARTIMLI', TO_DATE('2026-03-23 03:12', 'YYYY-MM-DD HH24:MI')),
  (5, 'ARTIMLI', TO_DATE('2026-03-24 03:09', 'YYYY-MM-DD HH24:MI')),
  (6, 'ARTIMLI', TO_DATE('2026-03-25 03:15', 'YYYY-MM-DD HH24:MI')),
  (7, 'ARTIMLI', TO_DATE('2026-03-26 03:11', 'YYYY-MM-DD HH24:MI')),
  (8, 'ARTIMLI', TO_DATE('2026-03-27 03:14', 'YYYY-MM-DD HH24:MI')),
  (9, 'TAM',     TO_DATE('2026-03-29 03:50', 'YYYY-MM-DD HH24:MI'));
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('53.3');
