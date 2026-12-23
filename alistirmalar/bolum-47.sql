-- 47. bölüm: İstatistik, bind değişkeni ve hint
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 47.1  Yüklemeden sonra
--
-- Gece işi odev_47_yukleme tablosunu doldurdu ama Oracle tabloyu hâlâ boş sanıyor. Doğrusunu
-- öğrenmesini sağla.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_47_yukleme PURGE;
CREATE TABLE odev_47_yukleme (gonderi_id NUMBER, ucret NUMBER);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_YUKLEME');
END;
/
INSERT INTO odev_47_yukleme SELECT level, 100 FROM dual CONNECT BY level <= 25000;
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('47.1');

----------------------------------------------------------------------------------------------------
-- 47.2  Dengesiz sütun
--
-- odev_47_talep tablosunda 50 bin talep var, yalnızca 25'i ACIL. oncelik sütununda index de hazır, ama
-- şu sorgu bütün tabloyu okuyor:
--
--     SELECT * FROM odev_47_talep WHERE oncelik = 'ACIL';
--
-- Sorguya ve index'e dokunmadan, hint de yazmadan index'in kullanılmasını sağla.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_47_talep PURGE;
CREATE TABLE odev_47_talep AS
SELECT level AS talep_id,
       CASE WHEN MOD(level, 2000) = 9 THEN 'ACIL' ELSE 'NORMAL' END AS oncelik,
       RPAD('Talep ', 80, '.') AS metin
FROM   dual CONNECT BY level <= 50000;
CREATE INDEX odev_47_talep_ix ON odev_47_talep (oncelik);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_TALEP', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('47.2');

----------------------------------------------------------------------------------------------------
-- 47.3  Dinlenmeyen hint
--
-- Birisi yeni_talepler görünümüne hint koymuş ama plan değişmemiş. İki ayrı hata var. Görünümü, hint
-- gerçekten uygulanacak şekilde yeniden yaz:
--
--     CREATE OR REPLACE VIEW yeni_talepler AS
--     SELECT /* + INDEX(odev_47_is odev_47_is_ix) */ i.is_id, i.asama
--     FROM   odev_47_is i
--     WHERE  i.asama = 'YENI';

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_47_is PURGE;
CREATE TABLE odev_47_is AS
SELECT level AS is_id,
       CASE MOD(level, 2) WHEN 0 THEN 'YENI' ELSE 'BITTI' END AS asama,
       RPAD('İş ', 80, '.') AS metin
FROM   dual CONNECT BY level <= 20000;
CREATE INDEX odev_47_is_ix ON odev_47_is (asama);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('47.3');
