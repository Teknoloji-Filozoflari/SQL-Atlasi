-- 49. bölüm: Yavaş sorguyu bulmak
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 49.1  Listenin başı
--
-- odev_49_sql tablosu V$SQL'in sade bir kopyası: sql_id, is_adi, calisma, toplam_ms. En çok toplam
-- zamanı yiyen 3 cümleyi getir. Sütunlar: sql_id, tek çalışmanın süresi tek_ms (1 ondalık), bütün
-- cümlelerin toplamı içindeki yüzdesi pay (1 ondalık). En çok zaman yiyen üstte olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_49_sql PURGE;
CREATE TABLE odev_49_sql (sql_id VARCHAR2(13), is_adi VARCHAR2(30), calisma NUMBER, toplam_ms NUMBER);
INSERT INTO odev_49_sql VALUES
  ('7fk2m9xq41abc', 'takip ekranı',   48200, 361500),
  ('b1zz80ptr5w0n', 'ay sonu raporu',     2, 184000),
  ('3c9vyh6sjd72k', 'şube listesi',   91000,  18200),
  ('g4u1ndq8e0r5p', 'kurye ekranı',    6400, 243200),
  ('0xw6tb3ma9f1h', 'fatura kesme',    1250,  56250),
  ('9ahr5kcv27zqs', 'giriş ekranı',   15300,  30600);
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('49.1');

----------------------------------------------------------------------------------------------------
-- 49.2  Zincirin başı
--
-- odev_49_oturum tablosu o anki oturumları gösteriyor: sid, kim, engelleyen (kimi bekliyorsa onun
-- sid'i). Kilitler zincir olmuş: 31, 12'yi bekliyor, 12 de 47'yi. Kimseyi beklemeyen ama başkasını
-- bekleten oturumları bul. Sütunlar: sid, kim, doğrudan ya da dolaylı bekleyen oturum sayısı bekleyen.
-- En çok bekleten üstte olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_49_oturum PURGE;
CREATE TABLE odev_49_oturum (sid NUMBER, kim VARCHAR2(30), engelleyen NUMBER);
INSERT INTO odev_49_oturum VALUES
  (47, 'Gişe Kadıköy', NULL), (12, 'Gece işi', 47), (31, 'Kurye ekranı', 12), (58, 'Fatura servisi', 12),
  (9, 'Rapor', NULL), (22, 'Gişe Çankaya', NULL), (64, 'Takip ekranı', 22), (70, 'Yönetim', NULL);
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('49.2');

----------------------------------------------------------------------------------------------------
-- 49.3  Her cümle en çok neyi beklemiş?
--
-- odev_49_ornek tablosu ASH gibi: her satır bir cümlenin çalışırken geçirdiği bir saniye. olay boşsa
-- cümle o saniyede işlemcideydi. Her sql_id için en çok zaman harcanan yeri bul. Sütunlar: sql_id,
-- nerede (boş olay için işlemci), saniye, cümlenin kendi süresi içindeki yüzdesi pay (tam sayı).
-- sql_id sırasında olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_49_ornek PURGE;
CREATE TABLE odev_49_ornek AS
SELECT CASE WHEN level <= 40 THEN '7fk2m9xq41abc' WHEN level <= 65 THEN 'b1zz80ptr5w0n' ELSE 'g4u1ndq8e0r5p' END AS sql_id,
       CASE WHEN level <= 29 THEN NULL
            WHEN level <= 40 THEN 'db file sequential read'
            WHEN level <= 46 THEN NULL
            WHEN level <= 62 THEN 'direct path read temp'
            WHEN level <= 65 THEN 'direct path write temp'
            WHEN level <= 69 THEN 'log file sync'
            ELSE 'enq: TX - row lock contention' END AS olay
FROM   dual CONNECT BY level <= 80;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('49.3');

----------------------------------------------------------------------------------------------------
-- 49.4  İşine ad ver
--
-- Bundan sonra yazdığın işler V$SESSION'da adıyla görünsün. odev_49_is(p_is, p_adim) procedure'ünü
-- yaz: modül adını LEYLEK: ve ardından büyük harfle iş adı, action'ı da adım yapsın. p_is boş gelirse
-- ikisini de temizlesin. Yani odev_49_is('fatura', 'kdv') çağrısından sonra modül LEYLEK:FATURA,
-- action kdv olmalı.

-- Komutunu buraya yaz:


SELECT * FROM kontrol('49.4');
