-- SQL Server, 24. bölüm: INSERT, UPDATE, DELETE
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 24.1  Yeni şube
--
-- Aşağıdaki şubeyi deneme_sube tablosuna ekle: numarası 20, adı Kaleiçi, şehri Antalya, bölgesi
-- Akdeniz, açılışı 1 Haziran 2026, bağlı olduğu şube 3.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_sube;
SELECT * INTO deneme_sube FROM sube WHERE sube_id <= 10;

INSERT INTO deneme_sube ( )
VALUES ( );

EXEC kontrol '24.1';

----------------------------------------------------------------------------------------------------
-- 24.2  Az kazanana zam
--
-- deneme_calisan tablosunda, hâlâ çalışan (ayrilis boş) ve maaşı 50000'in altında olan herkese yüzde 8
-- zam yap.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_calisan;
SELECT * INTO deneme_calisan FROM calisan;

UPDATE deneme_calisan
SET    maas = 
WHERE  ;

EXEC kontrol '24.2';

----------------------------------------------------------------------------------------------------
-- 24.3  Hiç göndermeyenleri sil
--
-- deneme_musteri tablosundan, hiç kargo göndermemiş müşterileri sil.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_musteri;
SELECT * INTO deneme_musteri FROM musteri;

-- Komutunu buraya yaz:


EXEC kontrol '24.3';

----------------------------------------------------------------------------------------------------
-- 24.4  Ücreti tarifeden al
--
-- deneme_gonderi tablosunda, bireysel müşterilerin kargolarının ücretini tarifedeki fiyata eşitle.
-- Kurumsal müşterilere dokunma.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_gonderi;
SELECT gonderi_id, gonderen_id, hizmet, desi, CAST(1 AS decimal(8,2)) AS ucret INTO deneme_gonderi FROM gonderi;
INSERT INTO deneme_gonderi VALUES (2001, 4, 'STANDART', 6, 1), (2002, 4, 'HIZLI', 30, 1), (2003, 10, 'STANDART', 6, 1), (2004, 10, 'HIZLI', 30, 1);

-- Komutunu buraya yaz:


EXEC kontrol '24.4';

----------------------------------------------------------------------------------------------------
-- 24.5  Gelen listeyi yükle
--
-- Bir müşteri ücret listesini gelen_ucret tablosuna koydu. İçinde bozuk satırlar var. Listeyi yükle:
-- müşterisi dolu ve ücreti 0'dan büyük satırlar yeni_ucret tablosuna, kalanlar bozuk_ucret tablosuna
-- gitsin. Aynı müşteri listede ikinci kez geçiyorsa ucuz olanı yükle, ötekini atla. Üç tablo da hazır.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS yeni_ucret;
DROP TABLE IF EXISTS gelen_ucret;
DROP TABLE IF EXISTS bozuk_ucret;
CREATE TABLE gelen_ucret (musteri_id int, ucret decimal(8,2));
INSERT INTO gelen_ucret VALUES (1, 120), (2, -5), (3, 97), (3, 95), (4, 150), (NULL, 80), (6, 60);
CREATE TABLE yeni_ucret (musteri_id int NOT NULL CONSTRAINT yeni_ucret_uk UNIQUE, ucret decimal(8,2) CONSTRAINT yeni_ucret_ck CHECK (ucret > 0));
CREATE TABLE bozuk_ucret (musteri_id int, ucret decimal(8,2));

INSERT INTO yeni_ucret (musteri_id, ucret)
SELECT musteri_id, ucret
FROM   gelen_ucret
;

EXEC kontrol '24.5';
