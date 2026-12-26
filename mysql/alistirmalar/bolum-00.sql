-- MySQL, 0. bölüm: Kurulum: MySQL, DBeaver ve örnek veri
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 0.1  İlk kontrol
--
-- Örnek veride kaç kargo olduğunu tek sayı olarak getir. Sütunun adı adet olsun. Bu sefer cevabı
-- veriyorum, olduğu gibi yaz.

CREATE OR REPLACE VIEW cevap AS
SELECT COUNT(*) AS adet
FROM   gonderi
;

CALL kontrol('0.1');
