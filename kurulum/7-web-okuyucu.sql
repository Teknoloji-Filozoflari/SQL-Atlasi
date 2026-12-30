-- Yerel eğitim veritabanının FREEPDB1 servisine yönetici olarak bağlan.
-- PAROLAYI_DEGISTIR metninin yerine kendi parolanı yaz ve dosyanın tamamını bir kez çalıştır.
-- Eğitim tablolarını sonradan ilk haline döndürürsen okuma izinleri kendiliğinden geri verilir.
CREATE USER atlas_okuyucu IDENTIFIED BY "PAROLAYI_DEGISTIR";
GRANT CREATE SESSION TO atlas_okuyucu;

-- Leylek Kargo'nun sekiz tablosu ve Martı Belediyesi'nin IK_ tabloları yalnızca okunur.
BEGIN
  FOR t IN (SELECT table_name FROM all_tables
            WHERE  owner = 'OGREN'
            AND   (table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'TARIFE', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET')
                   OR table_name LIKE 'IK\_%' ESCAPE '\')) LOOP
    EXECUTE IMMEDIATE 'GRANT READ ON ogren.' || t.table_name || ' TO atlas_okuyucu';
  END LOOP;
END;
/
