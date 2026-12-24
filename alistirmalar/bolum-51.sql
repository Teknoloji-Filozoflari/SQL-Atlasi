-- 51. bölüm: Kullanıcı, yetki, rol ve profil
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 51.1  Gişe rolü
--
-- odev_51_gise adında bir rol aç. Gişe görevlisi gonderi tablosunu okuyabilsin (kilitlemeden), yeni
-- kayıt ekleyebilsin ve yalnızca durum sütununu güncelleyebilsin. Silemesin.

-- Önce bunu çalıştır:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'ODEV_51_GISE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('51.1');

----------------------------------------------------------------------------------------------------
-- 51.2  Telefonu göstermeden rehber
--
-- Kuryeler müşteriyi arayabilmeli ama numaranın tamamını görmemeli. odev_51_rehber view'ı musteri_id,
-- ad, sehir ve telefon versin; telefonun yalnızca son 2 hanesi görünsün, önündeki her karakter *
-- olsun. Telefonu olmayanlarda NULL kalsın. View'a READ yetkisini odev_51_kurye rolüne ver. musteri
-- tablosuna kimse yetki almasın.

-- Önce bunu çalıştır:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'ODEV_51_KURYE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/
DROP VIEW IF EXISTS odev_51_rehber;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('51.2');

----------------------------------------------------------------------------------------------------
-- 51.3  İç içe roller
--
-- Roller başka rollerin içinde olabilir. odev_51_verilen (alan, rol) kime hangi rolün verildiğini,
-- odev_51_icerik (rol, yetki) rolün içindeki yetkileri tutuyor. BURAK kullanıcısının dolaylı yollar
-- dahil bütün yetkilerini bul. Sütunlar: yetki, yol (roller > ile birleşik, örneğin SUBE_MUDURU>GISE).
-- Aynı yetki iki yoldan geliyorsa iki satır olsun. yetki, sonra yol sırasında.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_51_verilen PURGE;
DROP TABLE IF EXISTS odev_51_icerik PURGE;
CREATE TABLE odev_51_verilen (alan VARCHAR2(20), rol VARCHAR2(20));
CREATE TABLE odev_51_icerik (rol VARCHAR2(20), yetki VARCHAR2(40));
INSERT INTO odev_51_verilen VALUES
  ('BURAK', 'SUBE_MUDURU'), ('SUBE_MUDURU', 'GISE'), ('SUBE_MUDURU', 'RAPOR'), ('GISE', 'TEMEL'),
  ('RAPOR', 'TEMEL'), ('SELIN', 'YONETIM'), ('YONETIM', 'SUBE_MUDURU');
INSERT INTO odev_51_icerik VALUES
  ('TEMEL', 'CREATE SESSION'), ('GISE', 'INSERT ON GONDERI'), ('RAPOR', 'READ ON GONDERI'),
  ('SUBE_MUDURU', 'UPDATE ON CALISAN'), ('YONETIM', 'DELETE ON GONDERI');
COMMIT;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('51.3');
