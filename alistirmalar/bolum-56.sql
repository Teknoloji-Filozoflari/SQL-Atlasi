-- 56. bölüm: Büyük kurulumlar: RAC, Data Guard ve ötesi
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 56.1  Kesintiler ne kadar sürdü?
--
-- odev_56_yoklama tablosunda uygulamanın her dakika sorduğu "ayakta mısın" cevabı var: dakika (DATE),
-- durum (VAR ya da YOK). Art arda gelen YOK dakikalarını bir kesinti say. Her kesinti için baslangic,
-- bitis (son YOK dakikası) ve sure (kaç dakika) getir, başlangıca göre sırala.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_56_yoklama PURGE;
CREATE TABLE odev_56_yoklama (dakika DATE, durum VARCHAR2(3));
INSERT INTO odev_56_yoklama
SELECT DATE '2026-03-26' + NUMTODSINTERVAL(LEVEL - 1, 'MINUTE'),
       CASE WHEN LEVEL - 1 BETWEEN 134 AND 141 OR LEVEL - 1 = 600 OR LEVEL - 1 BETWEEN 602 AND 604 THEN 'YOK' ELSE 'VAR' END
CONNECT BY LEVEL <= 1440;
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('56.1');

----------------------------------------------------------------------------------------------------
-- 56.2  Bina yandı, ne kaybettik?
--
-- odev_56_redo primary'de commit edilen işlemleri tutuyor: islem_no, commit_zamani, standby_zamani
-- (standby'a vardığı an, hiç varmadıysa NULL). Primary tam 2026-03-26 14:30:00'da gitti. Tek satırda
-- kayip_islem (o ana kadar commit edilmiş ama standby'a varmamış işlem sayısı) ve kayip_saniye
-- (kaybolan ilk işlemin commit'inden kaza anına kadar geçen saniye) getir.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_56_redo PURGE;
CREATE TABLE odev_56_redo (islem_no NUMBER, commit_zamani DATE, standby_zamani DATE);
INSERT INTO odev_56_redo
SELECT n, d, CASE WHEN n <= 40 THEN d + 2/86400 WHEN n <= 43 THEN d + 30/86400 END
FROM   (SELECT LEVEL AS n, TO_DATE('2026-03-26 14:29:00', 'YYYY-MM-DD HH24:MI:SS') + LEVEL / 86400 AS d CONNECT BY LEVEL <= 62);
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('56.2');

----------------------------------------------------------------------------------------------------
-- 56.3  Dördüncü makine geldi
--
-- odev_56_parca tablosunda 24 parça üç makineye sekizer sekizer dağıtılmış (parca_no, shard). Dördüncü
-- makine geldi. shard sütununu öyle güncelle ki dört makinede de altışar parça olsun ve olabilecek en
-- az parça yer değiştirsin. Bittiğinde COMMIT et.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_56_parca PURGE;
DROP TABLE IF EXISTS odev_56_eski PURGE;
CREATE TABLE odev_56_parca (parca_no NUMBER PRIMARY KEY, shard NUMBER);
INSERT INTO odev_56_parca SELECT LEVEL, MOD(LEVEL, 3) + 1 CONNECT BY LEVEL <= 24;
CREATE TABLE odev_56_eski AS SELECT * FROM odev_56_parca;
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('56.3');
