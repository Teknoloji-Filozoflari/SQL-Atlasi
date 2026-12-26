-- MySQL, 26. bölüm: Transaction ve kilit
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 26.1  Yalnızca silmeyi geri al
--
-- deneme_tarife üzerinde sırayla: bir transaction aç, bütün HIZLI fiyatları 20 artır, on_silme adında
-- bir savepoint koy, bütün AYNI_GUN satırlarını sil, savepoint'e dön, COMMIT et. DBeaver'da hepsini
-- seçip birlikte çalıştır (Alt+X). "SAVEPOINT on_silme does not exist" çıkarsa BEGIN'i unutmuşsundur.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_tarife;
CREATE TABLE deneme_tarife AS SELECT * FROM tarife;

BEGIN;

UPDATE deneme_tarife SET ;

SAVEPOINT ;

CALL kontrol('26.1');

----------------------------------------------------------------------------------------------------
-- 26.2  Ya ikisi ya hiçbiri
--
-- deneme_sube2 tablosunda iki iş var. Önce 21 numaralı Lara şubesini ekle ve kalıcı yap. Sonra ayrı
-- bir transaction'da 22 numaralı Side ile 4 numaralı Moda'yı iki ayrı INSERT ile ekle. 4 numara zaten
-- dolu, Moda hata verecek: o zaman Side da girmesin. Hata verince DBeaver durur: kalan komutu seçip
-- ayrıca çalıştır.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_sube2;
CREATE TABLE deneme_sube2 (sube_id int PRIMARY KEY, ad varchar(40) NOT NULL);
INSERT INTO deneme_sube2 SELECT sube_id, ad FROM sube WHERE sube_id <= 10;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

BEGIN;

INSERT INTO deneme_sube2 VALUES (22, 'Side');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

CALL kontrol('26.2');
