-- Yerel eğitim veritabanının FREEPDB1 servisine yönetici olarak bağlan.
-- PAROLAYI_DEGISTIR metninin yerine kendi parolanı yaz ve bu komutları bir kez çalıştır.
CREATE USER atlas_okuyucu IDENTIFIED BY "PAROLAYI_DEGISTIR";
GRANT CREATE SESSION TO atlas_okuyucu;

GRANT READ ON ogren.sube TO atlas_okuyucu;
GRANT READ ON ogren.calisan TO atlas_okuyucu;
GRANT READ ON ogren.musteri TO atlas_okuyucu;
GRANT READ ON ogren.tarife TO atlas_okuyucu;
GRANT READ ON ogren.gonderi TO atlas_okuyucu;
GRANT READ ON ogren.hareket TO atlas_okuyucu;
GRANT READ ON ogren.odeme TO atlas_okuyucu;
GRANT READ ON ogren.sikayet TO atlas_okuyucu;
