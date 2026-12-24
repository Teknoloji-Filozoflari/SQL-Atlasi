-- 68. bölüm: Şemayı sürümlemek: Liquibase ve Flyway
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 68.1  Bu veritabanında ne eksik?
--
-- dosya tablosu Git'teki değişiklik dosyalarını (surum, ozet), uygulanan tablosu bu veritabanında
-- çalışanları (surum, ozet) tutuyor. Her sürüm için surum ve durum göster. Dosyası var, uygulanmamışsa
-- BEKLIYOR. Uygulanmış ama dosyası yoksa DOSYASI YOK. İkisi de var, ozet farklıysa DEGISMIS. İkisi de
-- var ve aynıysa TAMAM. Sürüme göre sırala.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS dosya PURGE;
DROP TABLE IF EXISTS uygulanan PURGE;
CREATE TABLE dosya (surum NUMBER PRIMARY KEY, ozet VARCHAR2(8) NOT NULL);
CREATE TABLE uygulanan (surum NUMBER PRIMARY KEY, ozet VARCHAR2(8) NOT NULL);
INSERT INTO dosya VALUES (1, 'a91f03c2');
INSERT INTO dosya VALUES (2, '77be10d4');
INSERT INTO dosya VALUES (3, '0c5529ab');
INSERT INTO dosya VALUES (5, 'e2184f60');
INSERT INTO uygulanan VALUES (1, 'a91f03c2');
INSERT INTO uygulanan VALUES (2, '51aa93fe');
INSERT INTO uygulanan VALUES (4, '9d3307bc');
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('68.1');

----------------------------------------------------------------------------------------------------
-- 68.2  İkinci kez çalışınca patlamayan betik
--
-- Araç yoksa betiğin kendisi dikkatli olmalı. sutun_ekle(p_tablo VARCHAR2, p_sutun VARCHAR2, p_tip
-- VARCHAR2) prosedürünü yaz: sütun yoksa eklesin, zaten varsa sessizce geçsin. Tablo yoksa ya da tip
-- yanlışsa hata eskisi gibi görünmeli.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('68.2');
