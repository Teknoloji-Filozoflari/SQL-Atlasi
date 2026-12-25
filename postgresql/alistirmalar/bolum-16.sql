-- PostgreSQL, 16. bölüm: Uzun bir sorguyu sökmek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 16.1  OR'u düzelt
--
-- Aşağıdaki sorgu "İstanbul ya da Ankara'daki, kargosu olan kurumsal müşteriler" için yazılmış ama
-- yanlış kişileri getiriyor. Düzelt.

CREATE OR REPLACE VIEW cevap AS
SELECT m.ad, m.sehir
FROM   musteri m
WHERE  m.sehir = 'İstanbul'
OR     m.sehir = 'Ankara'
AND    m.tip = 'KURUMSAL'
AND    EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id)
;

SELECT * FROM kontrol('16.1');

----------------------------------------------------------------------------------------------------
-- 16.2  Şişen toplamı düzelt
--
-- Her müşterinin toplam ücretini ve toplam ödemesini isteyen bu sorgu, iki parçada ödenen kargoların
-- ücretini iki kere sayıyor. Düzelt: sütunlar ad, ucret, odenen. Kargosu olmayan müşteriler gelmesin,
-- ödemesi olmayan 0 görünsün.

CREATE OR REPLACE VIEW cevap AS
SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad
;

SELECT * FROM kontrol('16.2');

----------------------------------------------------------------------------------------------------
-- 16.3  Raporu sen yaz
--
-- Her kurye için tek satır: ad, taşıdığı kargo sayısı (toplam), söz verilen günden sonra teslim ettiği
-- kargo sayısı (gec) ve bir yorum. Hiç kargosu yoksa Yeni, geç teslimi hiç yoksa Hep zamanında,
-- toplamın yarısından fazlası geçse Görüş, diğerleri Normal. Kargosu olmayan kuryeler de gelsin,
-- sayıları 0 olsun.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('16.3');
