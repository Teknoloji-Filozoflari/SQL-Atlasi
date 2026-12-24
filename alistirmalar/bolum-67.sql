-- 67. bölüm: Çalışan sistemi durdurmadan değiştirmek
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 67.1  Geçiş trigger'ı
--
-- rehber tablosunda telefonlar telefon sütununda karışık yazılmış: 0532 000 10 01, (0322) 000 00 03.
-- Yeni telefon_sade sütunu yalnızca rakamları tutacak. rehber_gecis_trg trigger'ını yaz: satır
-- eklenince ya da telefon değişince telefon_sade, telefon içindeki rakamlardan oluşsun. telefon boşsa
-- o da boş olsun.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS rehber PURGE;
CREATE TABLE rehber (rehber_id NUMBER PRIMARY KEY, telefon VARCHAR2(30), telefon_sade VARCHAR2(15), aciklama VARCHAR2(30));
INSERT INTO rehber (rehber_id, telefon) VALUES (1, '0532 000 10 01');
INSERT INTO rehber (rehber_id, telefon) VALUES (2, '(0322) 000 00 03');
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('67.1');

----------------------------------------------------------------------------------------------------
-- 67.2  Parça parça doldur
--
-- Şimdi sıra eski satırlarda. rehber_doldur(p_kac NUMBER) RETURN NUMBER fonksiyonunu yaz: telefon
-- dolu, telefon_sade boş olan satırlardan en çok p_kac tanesini doldursun, kaç satır doldurduğunu
-- döndürsün. İş bitince 0 döndürmeli ki çağıran döngü durabilsin. COMMIT etme, her turdan sonra
-- çağıran edecek.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS rehber PURGE;
CREATE TABLE rehber (rehber_id NUMBER PRIMARY KEY, telefon VARCHAR2(30), telefon_sade VARCHAR2(15));
INSERT INTO rehber (rehber_id, telefon) SELECT level, '0532 ' || TO_CHAR(level, 'FM000') || ' 10 01' FROM dual CONNECT BY level <= 7;
INSERT INTO rehber (rehber_id, telefon) VALUES (8, NULL);
UPDATE rehber SET telefon_sade = '999' WHERE rehber_id = 7;
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('67.2');
