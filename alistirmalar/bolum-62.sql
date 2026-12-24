-- 62. bölüm: Bitirme projesi
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 62.1  Kural tablosu
--
-- tazminat_kural tablosunu kur: hizmet, gun_alt, gun_ust, oran. gun_ust boşsa "ve sonrası" demek,
-- diğerleri boş olamaz. Yanlış kural girilemesin:
--
-- - Aynı hizmet için aynı gun_alt iki kere olamaz.
-- - hizmet yalnızca STANDART, HIZLI ya da AYNI_GUN olabilir.
-- - oran 0'dan büyük, en çok 100.
-- - gun_alt en az 1, gun_ust ondan küçük olamaz.
--
-- Sonra e-postadaki kuralları gir: STANDART ve HIZLI için üçer satır, AYNI_GUN için bir satır.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS tazminat_kural CASCADE CONSTRAINTS PURGE;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.1');

----------------------------------------------------------------------------------------------------
-- 62.2  Geciken kargolar
--
-- geciken_kargo view'ını yaz. Geç teslim edilen her kargo için tek satır, şu sütunlarla:
--
-- - gonderi_id, takip_no, musteri_id (gönderen), hizmet, ucret
-- - gun: kaç gün geciktiği
-- - oran: kural tablosundan
-- - tutar: ücretin o yüzdesi, kuruşa yuvarlanmış, en çok 150
-- - sekil: ücretin tamamı ödenmediyse BEKLE, müşteri kurumsalsa MAHSUP, bireyselse GERI_ODE
--
-- Gereken: 62.1'deki tazminat_kural.

-- Önce bunu çalıştır:
DROP VIEW IF EXISTS geciken_kargo;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.2');

----------------------------------------------------------------------------------------------------
-- 62.3  Tazminat tablosu
--
-- tazminat tablosunu kur:
--
-- - tazminat_id: kendiliğinden artan birincil anahtar
-- - gonderi_id: gerçek bir kargo, boş olamaz, bir kargo için tek satır
-- - gun, oran, tutar: boş olamaz, tutar 0'dan büyük, en çok 150
-- - sekil: BEKLE, MAHSUP ya da GERI_ODE, boş olamaz
-- - durum: BEKLIYOR, ONAYLANDI ya da ODENDI. Verilmezse BEKLIYOR olsun
-- - kayit_tarihi: verilmezse o an

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS tazminat CASCADE CONSTRAINTS PURGE;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.3');

----------------------------------------------------------------------------------------------------
-- 62.4  tazminat_pkg
--
-- Üç iş yapan paketi yaz:
--
-- - olustur(p_adet OUT): geciken_kargodaki kargolardan tazminatta olmayanları ekler, kaç tane
-- eklediğini p_adete yazar. Eskiden BEKLE olanların ödemesi geldiyse sekillerini de günceller (bunlar
-- p_adete sayılmaz).
-- - onayla(p_tazminat_id): BEKLIYOR olanı ONAYLANDI yapar. Kayıt yoksa -20621, BEKLIYOR değilse ya da
-- şekli BEKLE ise -20620 hatası verir.
-- - bekleyen(p_musteri_id): o müşterinin henüz ODENDI olmamış tazminatlarının toplamını döndürür,
-- yoksa 0.
--
-- Paket COMMIT yazmasın, kaydetmek çağıranın işi. Gereken: 62.2'deki geciken_kargo ve 62.3'teki
-- tazminat.

CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur  (p_adet OUT NUMBER);
  PROCEDURE onayla   (p_tazminat_id IN NUMBER);
  FUNCTION  bekleyen (p_musteri_id  IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/

CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  ...
END tazminat_pkg;
/

SELECT * FROM kontrol('62.4');

----------------------------------------------------------------------------------------------------
-- 62.5  İz bırakan trigger
--
-- trg_tazminat trigger'ını yaz. tazminatta satır güncellenirken ya da silinirken çalışsın:
--
-- - Satırın eski durumu ODENDI ise -20622 hatası versin, değişiklik olmasın.
-- - durum değiştiyse tazminat_iz tablosuna tazminat_id, eski, yeni yazsın. kim ve zaman kendiliğinden
-- doluyor.
--
-- Gereken: 62.3'teki tazminat ve 62.4'teki tazminat_pkg.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS tazminat_iz PURGE;

CREATE TABLE tazminat_iz (
  tazminat_id NUMBER       NOT NULL,
  eski        VARCHAR2(10) NOT NULL,
  yeni        VARCHAR2(10) NOT NULL,
  kim         VARCHAR2(60) DEFAULT SYS_CONTEXT('USERENV', 'SESSION_USER') NOT NULL,
  zaman       DATE         DEFAULT SYSDATE NOT NULL
);

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.5');

----------------------------------------------------------------------------------------------------
-- 62.6  Şube raporu
--
-- Teslim edilen kargolar (durum = 'TESLIM') için çıkış şubesine göre bir rapor: sube, teslim (kaç
-- kargo), geciken (kaçı geç), yuzde (gecikme yüzdesi, bir ondalık), tazminat (toplam tutar). Hiç
-- gecikmesi olmayan şubede 0 yazsın. Tazminatı çok olan üstte, eşitse ada göre. En altta TOPLAM satırı
-- olsun.
--
-- Gereken: 62.2'deki geciken_kargo.

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('62.6');

----------------------------------------------------------------------------------------------------
-- 62.7  Gece işi
--
-- TAZMINAT_GECE adında bir scheduler işi kur. Türkiye saatiyle her gece 02:30'da tazminat_pkg.olusturu
-- çağırsın ve kaydetsin, açık olsun. Paket COMMIT yazmadığı için kaydetmeyi işin bloğuna yaz.
--
-- Gereken: 62.4'teki tazminat_pkg.

-- Önce bunu çalıştır:
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE') LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name);
  END LOOP;
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.7');

----------------------------------------------------------------------------------------------------
-- 62.8  Muhasebenin rolü
--
-- tazminat_muhasebe rolünü aç. Muhasebe tazminatları ve geciken kargoları okuyabilsin (kilitlemeden)
-- ve paketi çalıştırabilsin. Tabloya doğrudan yazamasın: bütün değişiklik paketten geçsin.
--
-- Gereken: 62.2, 62.3 ve 62.4'te kurduğun geciken_kargo, tazminat ve tazminat_pkg.

-- Önce bunu çalıştır:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'TAZMINAT_MUHASEBE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('62.8');
