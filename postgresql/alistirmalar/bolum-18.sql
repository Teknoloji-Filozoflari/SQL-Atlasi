-- PostgreSQL, 18. bölüm: Pencere fonksiyonları: önceki satır ve çerçeve
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 18.1  Kargolar arası gün
--
-- 4 numaralı müşterinin (gonderen_id = 4) kargolarını kabul sırasıyla getir. Yanına bir önceki
-- kargosuyla arasında takvimde kaç gün olduğunu (ara) yaz. Saate bakma: salı akşamı ile çarşamba
-- sabahı arası 1 gündür. İlk kargoda ara boş kalsın. Sütunlar: gonderi_id, kabul_tarihi, ara.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('18.1');

----------------------------------------------------------------------------------------------------
-- 18.2  Birikmiş ödeme
--
-- Mart 2026'daki ödemeleri odeme_tarihi sırasıyla listele ve o ana kadar biriken tutarı birikmis
-- adıyla yaz. Aynı anda yapılmış iki ödeme varsa odeme_id küçük olan önce sayılsın. Sütunlar:
-- odeme_id, odeme_tarihi, tutar, birikmis.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('18.2');

----------------------------------------------------------------------------------------------------
-- 18.3  Geçen aya göre
--
-- Her çıkış şubesi ve ay için ciroyu (ciro), o şubenin kargo çıkardığı bir önceki ayın cirosunu
-- (onceki) ve farkı (fark) getir. Ay, ayın ilk günü olsun. Sütunlar: cikis_sube_id, ay, ciro, onceki,
-- fark.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('18.3');

----------------------------------------------------------------------------------------------------
-- 18.4  En uzun bekleyiş
--
-- Bütün kargolar içinde, iki hareket arasında en uzun bekleyen beş adımı getir: gonderi_id, islem
-- (bekleyişin bittiği adım) ve saat (bir basamağa yuvarlanmış). Uzundan kısaya sırala, eşitlikte
-- numarası küçük olan önce gelsin.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('18.4');

----------------------------------------------------------------------------------------------------
-- 18.5  Aralıksız teslim günleri
--
-- En az üç gün üst üste teslimat yapılan dönemleri bul: baslangic, bitis, kac_gun. Başlangıca göre
-- sırala.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('18.5');
