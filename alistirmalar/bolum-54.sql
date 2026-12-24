-- 54. bölüm: Veri taşımak: Data Pump, SQL*Loader, external table
-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak.

----------------------------------------------------------------------------------------------------
-- 54.1  Banka dosyasındaki temiz satırlar
--
-- Bankadan gelen odev_54_banka.csv dosyasını odev_54_banka external table'ı okuyor: dekont, tutar,
-- tarih, hepsi metin. Tutarlar 1.250,50, tarihler 26/03/2026 biçiminde. Yalnızca hem tutarı hem tarihi
-- geçerli olan satırları getir: dekont, sayı olarak tutar, tarih olarak tarih.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_54_banka PURGE;
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'odev_54_banka.csv', 'w', 32767);
  UTL_FILE.PUT_LINE(f, 'dekont;tutar;tarih');
  UTL_FILE.PUT_LINE(f, 'B-01;1.250,50;24/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-02;95;25/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-03;iptal;25/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-04;310,00;2026-03-25');
  UTL_FILE.PUT_LINE(f, 'B-05;;26/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-06;1.480,75;26/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-07;210;31/04/2026');
  UTL_FILE.PUT_LINE(f, 'B-08;400,00;');
  UTL_FILE.FCLOSE(f);
END;
/
CREATE TABLE odev_54_banka (dekont VARCHAR2(50), tutar VARCHAR2(50), tarih VARCHAR2(50))
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE CHARACTERSET AL32UTF8 SKIP 1 NOBADFILE NOLOGFILE
    FIELDS TERMINATED BY ';' MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('odev_54_banka.csv')
) REJECT LIMIT 0;

CREATE OR REPLACE VIEW cevap AS
SELECT ...
;

SELECT * FROM kontrol('54.1');

----------------------------------------------------------------------------------------------------
-- 54.2  Dosyanın tarifini sen yaz
--
-- Klasörde odev_54_kur.txt var. İlk satırı başlık, ayırıcı |, harfler UTF-8, satır sonu NEWLINE. Örnek
-- satır: USD|Amerikan Doları|41,20. Onu okuyan odev_54_kur external table'ını oluştur: kod
-- VARCHAR2(3), ad VARCHAR2(40), deger VARCHAR2(20).

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_54_kur PURGE;
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'odev_54_kur.txt', 'w', 32767);
  UTL_FILE.PUT_LINE(f, 'kod|ad|deger');
  UTL_FILE.PUT_LINE(f, 'USD|Amerikan Doları|41,20');
  UTL_FILE.PUT_LINE(f, 'EUR|Avro|47,85');
  UTL_FILE.PUT_LINE(f, 'GBP|İngiliz Sterlini|55,10');
  UTL_FILE.FCLOSE(f);
END;
/

-- Komutunu buraya yaz:


SELECT * FROM kontrol('54.2');

----------------------------------------------------------------------------------------------------
-- 54.3  Tekrar gelen dosya
--
-- Bayi listesi her gece baştan sona yeniden geliyor. odev_54_gelen bu geceki dosya (metin olarak
-- alınmış), odev_54_bayi ise gerçek tablo. Gelen satırları kod'a göre işle: varsa unvan ve limit_tl
-- güncellensin, yoksa eklensin. limit_tl sayıya çevrilemiyorsa o satıra hiç dokunma. Gelen dosyada
-- olmayan bayiler kalsın. İşin bitince COMMIT et.

-- Önce bunu çalıştır:
DROP TABLE IF EXISTS odev_54_gelen PURGE;
DROP TABLE IF EXISTS odev_54_bayi PURGE;
CREATE TABLE odev_54_bayi (kod VARCHAR2(5) PRIMARY KEY, unvan VARCHAR2(40), limit_tl NUMBER);
CREATE TABLE odev_54_gelen (kod VARCHAR2(50), unvan VARCHAR2(100), limit_tl VARCHAR2(50));
INSERT INTO odev_54_bayi VALUES ('B1', 'Ada Kırtasiye', 5000), ('B2', 'Boran Market', 7500), ('B3', 'Ceviz Kitap', 3000);
INSERT INTO odev_54_gelen VALUES ('B1', 'Ada Kırtasiye Ltd.', '6.500'), ('B2', 'Boran Market AŞ', 'sorulacak'), ('B4', 'Defne Büfe', '2.250,50');
COMMIT;

-- Komutunu buraya yaz:


SELECT * FROM kontrol('54.3');
