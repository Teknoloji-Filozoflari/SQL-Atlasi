-- SQL Server, 0. bölüm: Kurulum: SQL Server, DBeaver ve örnek veri
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 0.1  İlk kontrol
--
-- Örnek veride kaç kargo olduğunu tek sayı olarak getir. Sütunun adı adet olsun. Bu sefer cevabı
-- veriyorum, olduğu gibi yaz.

CREATE OR ALTER PROCEDURE cevap AS
SELECT COUNT(*) AS adet
FROM   gonderi
;

EXEC kontrol '0.1';
