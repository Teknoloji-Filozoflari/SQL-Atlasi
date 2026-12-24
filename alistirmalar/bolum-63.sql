-- 63. bölüm: Yaklaşık ve hazır cevaplar
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 63.1  Yaklaşık müşteri sayısı
--
-- arsiv tablosunda, her şube için yaklaşık farklı müşteri sayısını bul. Sütunlar: sube_id, musteri.
-- Şube numarasına göre sırala.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS SELECT level AS arsiv_id, ORA_HASH(level, 4999) + 1 AS musteri_id, ORA_HASH(level, 5, 7) + 4 AS sube_id FROM dual CONNECT BY level <= 200000;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('63.1');

----------------------------------------------------------------------------------------------------
-- 63.2  Cevabı saklayan fonksiyon
--
-- Ana sayfa her açılışta "bu şehirde kaç şubemiz var?" diye soruyor, şubeler ise yılda bir değişiyor.
-- Şehir adını alıp şube sayısını döndüren sehir_sube fonksiyonunu yaz. Cevapları saklansın.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('63.2');

----------------------------------------------------------------------------------------------------
-- 63.3  İzleri birleştir
--
-- musteri_izi tablosunda her ay için bir iz duruyor (ay, iz). arsiv tablosuna hiç dokunmadan, bütün
-- ayların toplamında yaklaşık kaç farklı müşteri olduğunu bul. Tek satır, tek sütun: musteri.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS musteri_izi PURGE;
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS SELECT level AS arsiv_id, ORA_HASH(level, 4999) + 1 AS musteri_id, DATE '2024-01-01' + FLOOR(level / 400) AS kabul_tarihi FROM dual CONNECT BY level <= 60000;
CREATE TABLE musteri_izi AS SELECT TRUNC(kabul_tarihi, 'MM') AS ay, APPROX_COUNT_DISTINCT_DETAIL(musteri_id) AS iz FROM arsiv GROUP BY TRUNC(kabul_tarihi, 'MM');

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('63.3');
