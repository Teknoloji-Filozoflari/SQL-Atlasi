-- 55. bölüm: Güvenlik: satır gizleme, maskeleme ve denetim
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 55.1  Şikayetler kendi şubesine
--
-- VPD'ye bağlanacak odev_55_kural(p_sema VARCHAR2, p_nesne VARCHAR2) fonksiyonunu yaz. sikayet tablosu
-- için bir koşul metni döndürecek: kullanıcı yalnızca, çıkış şubesi odev_55_yetki tablosunda kendi
-- adına yazılı olan kargoların şikayetlerini görsün. Kullanıcı adı SYS_CONTEXT('USERENV',
-- 'SESSION_USER'). Tablolara ogren. önekiyle eriş.

-- Önce bunu çalıştır:
DROP FUNCTION IF EXISTS odev_55_kural;
DROP TABLE IF EXISTS odev_55_yetki PURGE;
CREATE TABLE odev_55_yetki (kullanici VARCHAR2(128), sube_id NUMBER);
INSERT INTO odev_55_yetki VALUES ('OGREN', 4), ('OGREN', 7), ('BASKASI', 6);
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('55.1');

----------------------------------------------------------------------------------------------------
-- 55.2  Parola denemesi yapan kim?
--
-- odev_55_giris denetim kaydından alınmış: zaman, kullanici, adres, kod (0 başarılı, 1017 yanlış
-- parola). Bir adresten 10 dakika içinde 5 ya da daha fazla başarısız deneme yapılmışsa o adres
-- şüphelidir. Şüpheli adresleri ve 10 dakikalık pencerede ulaştıkları en yüksek başarısız deneme
-- sayısını (en_cok) getir.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_55_giris PURGE;
CREATE TABLE odev_55_giris (zaman DATE, kullanici VARCHAR2(20), adres VARCHAR2(20), kod NUMBER);
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 3/24 + (LEVEL * 80) / 86400, 'KULLANICI' || MOD(LEVEL, 4), '10.0.0.66', 1017 CONNECT BY LEVEL <= 9;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 8/24 + LEVEL / 24, 'OYA', '10.0.0.12', 1017 CONNECT BY LEVEL <= 6;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 9/24 + (LEVEL * 60) / 86400, 'HAKAN', '10.0.0.15', CASE WHEN LEVEL <= 4 THEN 1017 ELSE 0 END CONNECT BY LEVEL <= 12;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 23/24 + 57/1440 + (LEVEL * 60) / 86400, 'SYSTEM', '10.0.0.70', 1017 CONNECT BY LEVEL <= 5;
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('55.2');

----------------------------------------------------------------------------------------------------
-- 55.3  Aynı kişi, her yerde aynı takma ad
--
-- odev_55_hasta (tc, ad) ve odev_55_randevu (tc, gun) test ortamına gidecek. İki tablodaki tc
-- değerlerini K0001, K0002 … biçiminde takma adlarla değiştir. Sıra, odev_55_hasta tablosunda ad
-- sırasına göre verilsin ve aynı kişi iki tabloda aynı takma adı alsın. Adı aynı olan iki ayrı kişi
-- ayrı takma ad almalı, hangisinin önce geldiği fark etmez. ad sütununu da takma adla doldur.
-- Bittiğinde COMMIT et.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_55_hasta PURGE;
DROP TABLE IF EXISTS odev_55_randevu PURGE;
DROP TABLE IF EXISTS odev_55_esleme PURGE;
CREATE TABLE odev_55_hasta (tc VARCHAR2(20), ad VARCHAR2(40));
CREATE TABLE odev_55_randevu (tc VARCHAR2(20), gun DATE);
INSERT INTO odev_55_hasta VALUES ('T-120', 'Zuhal'), ('T-900', 'Adem'), ('T-455', 'Mine'), ('T-310', 'Mine');
INSERT INTO odev_55_randevu VALUES ('T-120', DATE '2026-03-02'), ('T-900', DATE '2026-03-03'), ('T-120', DATE '2026-03-09'), ('T-455', DATE '2026-03-10'), ('T-310', DATE '2026-03-11');
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('55.3');
