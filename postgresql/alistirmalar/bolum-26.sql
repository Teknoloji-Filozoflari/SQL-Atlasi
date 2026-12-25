-- PostgreSQL, 26. bölüm: Transaction ve kilit
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 26.1  Yalnızca silmeyi geri al
--
-- deneme_tarife üzerinde sırayla: bir transaction aç, bütün HIZLI fiyatları 20 artır, on_silme adında
-- bir savepoint koy, bütün AYNI_GUN satırlarını sil, savepoint'e dön, COMMIT et. DBeaver'da hepsini
-- seçip birlikte çalıştır (Alt+X). "SAVEPOINT can only be used in transaction blocks" çıkarsa BEGIN'i
-- unutmuşsundur.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_tarife;
CREATE TABLE deneme_tarife AS SELECT * FROM tarife;

BEGIN;

UPDATE deneme_tarife SET ;

SAVEPOINT ;

SELECT * FROM kontrol('26.1');

----------------------------------------------------------------------------------------------------
-- 26.2  Hata çıksa da bitir
--
-- deneme_sube2 tablosuna tek transaction içinde iki şube eklenecek: 21 numaralı Lara ve 4 numaralı
-- Moda. 4 numara zaten dolu, ikinci ekleme hata verecek. Yine de Lara kalıcı olsun. İki INSERT'i de
-- çalıştır, hatalı olanı savepoint ile geri al, sonunda COMMIT et. ON CONFLICT kullanma. Hata verince
-- DBeaver durur: kalan komutları seçip ayrıca çalıştır.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS deneme_sube2;
CREATE TABLE deneme_sube2 (sube_id integer PRIMARY KEY, ad varchar(40) NOT NULL);
INSERT INTO deneme_sube2 SELECT sube_id, ad FROM sube WHERE sube_id <= 10;

BEGIN;

INSERT INTO deneme_sube2 VALUES (21, 'Lara');

INSERT INTO deneme_sube2 VALUES (4, 'Moda');

SELECT * FROM kontrol('26.2');
