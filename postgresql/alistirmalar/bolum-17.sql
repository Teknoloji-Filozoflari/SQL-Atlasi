-- PostgreSQL, 17. bölüm: Pencere fonksiyonları: sıra numarası ve toplam
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 17.1  Son hareket
--
-- Her kargonun en son hareketini getir: gonderi_id, islem, zaman. Yalnızca numarası 1050 ve üstü olan
-- kargolar.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('17.1');

----------------------------------------------------------------------------------------------------
-- 17.2  Görevinde en çok kazananlar
--
-- Her görevde en yüksek maaşı alan herkesin gorev, ad, maas değerlerini getir. Eşitlik varsa hepsi
-- gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('17.2');

----------------------------------------------------------------------------------------------------
-- 17.3  Müşterinin payı
--
-- Kargo göndermiş her müşterinin gonderen_id değerini, toplam ücretini (toplam) ve bunun şirketin
-- bütün cirosu içindeki yüzdesini (yuzde, bir basamak) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('17.3');

----------------------------------------------------------------------------------------------------
-- 17.4  İlk kargosu neydi?
--
-- Her müşterinin ilk kargosunun gonderen_id, gonderi_id, kabul_tarihi ve müşterinin toplam kargo
-- sayısını (toplam) getir.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('17.4');
