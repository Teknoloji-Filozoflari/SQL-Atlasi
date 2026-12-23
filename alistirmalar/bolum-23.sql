-- 23. bölüm: MATCH_RECOGNIZE: satırlar arasında desen aramak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 23.1  Artışlar, bütün müşteriler
--
-- Bütün müşterilerde ücreti en az iki kere üst üste artan kargo dizilerini bul. Sütunlar: gonderen_id,
-- ilk_ucret, son_ucret.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('23.1');

----------------------------------------------------------------------------------------------------
-- 23.2  Varış şubesinde takılanlar
--
-- hareket tablosunda, VARIS'tan hemen sonraki hareketi DAGITIM olan ve arası 96 saatten uzun süren
-- kargoları bul. Sütunlar: gonderi_id, geldi (varış zamanı), cikti (dağıtım zamanı).

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('23.2');
