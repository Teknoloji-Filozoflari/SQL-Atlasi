-- 76. bölüm: Tahminler ve plan satırları: Oracle kaç satır bekliyordu?
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 76.1  Unvan ile sınıf
--
-- odev_76_kadro tablosunda 60 bin kayıt, 60 unvan ve 5 sınıf var. Her unvan tek bir sınıfa ait. Şu
-- sorgu 1.000 satır getiriyor ama Oracle 200 bekliyor:
--
--     SELECT * FROM odev_76_kadro
--     WHERE  unvan = 'Unvan 07'
--     AND    sinif = 'Sınıf 3';
--
-- Sorguya, tabloya ve index'lere dokunmadan tahmini düzelt.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_76_kadro PURGE;
CREATE TABLE odev_76_kadro AS
SELECT level AS kadro_id,
       'Unvan ' || TO_CHAR(MOD(level, 60) + 1, 'FM00')  AS unvan,
       'Sınıf ' || (MOD(MOD(level, 60), 5) + 2 - 5 * TRUNC((MOD(MOD(level, 60), 5) + 1) / 5)) AS sinif
FROM   dual CONNECT BY level <= 60000;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('76.1');

----------------------------------------------------------------------------------------------------
-- 76.2  Fonksiyonun arkasındaki sütun
--
-- odev_76_uye tablosunda durumlar karışık yazılmış: Aktif, AKTIF, Pasif. Bütün raporlar UPPER(durum) =
-- 'AKTIF' diye soruyor. 50 bin üyenin 45 bini aktif, ama Oracle bu şarttan 500 satır bekliyor ve
-- raporlarda yanlış JOIN seçiyor.
--
-- Veriyi ve sorguları değiştiremiyorsun. Tahmini düzelt, beklenen sayı 45 bine yaklaşsın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_76_uye PURGE;
CREATE TABLE odev_76_uye AS
SELECT level AS uye_id,
       CASE WHEN MOD(level, 10) = 0 THEN 'Pasif'
            WHEN MOD(level, 2) = 0  THEN 'Aktif'
            ELSE 'AKTIF' END AS durum
FROM   dual CONNECT BY level <= 50000;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_UYE', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('76.2');

----------------------------------------------------------------------------------------------------
-- 76.3  İki uç birden
--
-- Bir ekran açılırken arşivin ilk ve son gününü soruyor. gun sütununda index var, yine de her açılışta
-- 100 bin kayıt okunuyor:
--
--     SELECT MIN(gun) AS ilk, MAX(gun) AS son FROM odev_76_gunluk;
--
-- Aynı iki sütunu tek satırda veren odev_76_sinir görünümünü yaz. Index'in yalnızca iki ucuna
-- bakılsın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_76_gunluk PURGE;
CREATE TABLE odev_76_gunluk (kayit_no NUMBER, gun DATE NOT NULL, metin VARCHAR2(60));
INSERT INTO odev_76_gunluk
SELECT level, DATE '2020-01-01' + MOD(level, 2000), RPAD('Kayıt ', 40, '.') FROM dual CONNECT BY level <= 100000;
CREATE INDEX odev_76_gunluk_ix ON odev_76_gunluk (gun);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_GUNLUK');
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('76.3');

----------------------------------------------------------------------------------------------------
-- 76.4  Var mı, yok mu?
--
-- Ana ekrandaki iki uyarı ışığı şu sorguyla yanıyor:
--
--     SELECT CASE WHEN COUNT(CASE WHEN tur = 'ACIL'  THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS acil_var,
--            CASE WHEN COUNT(CASE WHEN tur = 'HASAR' THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS hasar_var
--     FROM   odev_76_kuyruk;
--
-- Cevap için bir kayıt yeter ama bütün kuyruk sayılıyor. Aynı iki sütunu veren odev_76_isik görünümünü
-- yaz: aranan bulununca dursun, hiçbir şey saymasın.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_76_kuyruk PURGE;
CREATE TABLE odev_76_kuyruk AS
SELECT level AS kayit_no, CASE WHEN MOD(level, 500) = 9 THEN 'ACIL' ELSE 'NORMAL' END AS tur,
       RPAD('Kayıt ', 60, '.') AS metin
FROM   dual CONNECT BY level <= 50000;
CREATE INDEX odev_76_kuyruk_ix ON odev_76_kuyruk (tur);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('76.4');

----------------------------------------------------------------------------------------------------
-- 76.5  Sıralamadan kurtul
--
-- Şube ekranı en son on hareketi gösteriyor:
--
--     SELECT hareket_id, zaman
--     FROM   odev_76_hareket
--     WHERE  sube_id = 4
--     ORDER  BY zaman DESC
--     FETCH FIRST 10 ROWS ONLY;
--
-- Oracle o şubenin bütün hareketlerini bulup sıralıyor. Tek bir index kur: ne bütün tablo okunsun ne
-- sıralama yapılsın, on satır bulununca durulsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_76_hareket PURGE;
CREATE TABLE odev_76_hareket AS
SELECT level AS hareket_id, ORA_HASH(level, 199) + 1 AS sube_id,
       DATE '2024-01-01' + ORA_HASH(level, 499999, 3) / 1440 AS zaman,
       RPAD('Hareket ', 60, '.') AS metin
FROM   dual CONNECT BY level <= 100000;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('76.5');
