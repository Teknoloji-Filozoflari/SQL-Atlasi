-- 24. bölüm: INSERT, UPDATE, DELETE
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 24.1  Yeni şube
--
-- Aşağıdaki şubeyi deneme_sube tablosuna ekle: numarası 20, adı Kaleiçi, şehri Antalya, bölgesi
-- Akdeniz, açılışı 1 Haziran 2026, bağlı olduğu şube 3.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_sube PURGE;
CREATE TABLE deneme_sube AS SELECT * FROM sube WHERE sube_id <= 10;

INSERT INTO deneme_sube ( )
VALUES ( );

SELECT * FROM kontrol('24.1');

----------------------------------------------------------------------------------------------------
-- 24.2  Az kazanana zam
--
-- deneme_calisan tablosunda, hâlâ çalışan (ayrilis boş) ve maaşı 50000'in altında olan herkese yüzde 8
-- zam yap.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_calisan PURGE;
CREATE TABLE deneme_calisan AS SELECT * FROM calisan;

UPDATE deneme_calisan
SET    maas = 
WHERE  ;

SELECT * FROM kontrol('24.2');

----------------------------------------------------------------------------------------------------
-- 24.3  Hiç göndermeyenleri sil
--
-- deneme_musteri tablosundan, hiç kargo göndermemiş müşterileri sil.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_musteri PURGE;
CREATE TABLE deneme_musteri AS SELECT * FROM musteri;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('24.3');

----------------------------------------------------------------------------------------------------
-- 24.4  Ücreti tarifeden al
--
-- deneme_gonderi tablosunda, bireysel müşterilerin kargolarının ücretini tarifedeki fiyata eşitle.
-- Kurumsal müşterilere dokunma.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_gonderi PURGE;
CREATE TABLE deneme_gonderi AS SELECT g.gonderi_id, g.gonderen_id, g.hizmet, g.desi, 1 AS ucret FROM gonderi g;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('24.4');
