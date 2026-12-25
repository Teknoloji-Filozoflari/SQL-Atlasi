-- PostgreSQL, 11. bölüm: LEFT JOIN: eşi olmayanı da tutmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 11.1  Bütün kuryeler ve kargo sayıları
--
-- Her kuryenin ad, soyad ve taşıdığı kargo sayısını (adet) getir. Hiç kargo taşımamış kuryeler de 0
-- ile görünsün.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('11.1');

----------------------------------------------------------------------------------------------------
-- 11.2  Ödemesi gelmemiş kargolar
--
-- odeme tablosunda hiç kaydı olmayan kargoların gonderi_id, durum ve ucret değerlerini getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('11.2');

----------------------------------------------------------------------------------------------------
-- 11.3  Açık şikâyetler
--
-- Bütün kargo durumlarını listelemek yerine şunu istiyoruz: Nilüfer'den (cikis_sube_id = 5) çıkan her
-- kargonun gonderi_id değeri ve yanında, varsa, hâlâ kapanmamış şikâyetinin konusu. Kapanmış
-- şikâyetler görünmesin ama kargosu listede kalsın.
-- Kapanmamış şikâyetin kapanis değeri boştur.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('11.3');

----------------------------------------------------------------------------------------------------
-- 11.4  Müşteri özeti
--
-- Her müşteri için musteri_id, ad, toplam kargo sayısı (toplam) ve teslim edilmiş kargo sayısı
-- (teslim) getir. Kargosu olmayan müşteriler de 0, 0 ile gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('11.4');

----------------------------------------------------------------------------------------------------
-- 11.5  Tahsilat durumu
--
-- Müşteri numarası 5 olan firmanın her kargosu için gonderi_id, ucret ve o ana kadar ödenen toplam
-- tutarı (odenen) getir. Ödeme yoksa 0 yazsın. Bir kargonun birden çok ödemesi olabilir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('11.5');
