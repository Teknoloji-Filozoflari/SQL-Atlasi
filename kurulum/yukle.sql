-- Docker kullanmadan kurulan Oracle'a örnek veriyi yükler. sqlplus ile çalışır, DBeaver ile değil.
-- SQL Atlası klasöründe:   sqlplus system@localhost:1521/FREEPDB1 @kurulum/yukle.sql
-- Yeniden çalıştırınca tablolar ilk haline döner, çözdüğün soruların kaydı silinmez.
-- Önce NLS_LANG ayarını yaz; komutların tamamı Kurulum bölümünde.
SET SQLBLANKLINES ON FEEDBACK OFF ECHO OFF VERIFY OFF DEFINE OFF
WHENEVER SQLERROR EXIT FAILURE
WHENEVER OSERROR EXIT FAILURE

-- Harf ayarı yanlışsa Türkçe harfler bozuk yüklenir. Hiçbir şeye dokunmadan dur.
BEGIN
  IF LENGTH('ğ') <> 1 THEN
    RAISE_APPLICATION_ERROR(-20000, 'NLS_LANG ayari eksik. Once NLS_LANG satirini calistir, sonra bu komutu yeniden yaz.');
  END IF;
END;
/

@@1-kullanici.sql

SET DEFINE ON
CONNECT ogren/ogren@&_CONNECT_IDENTIFIER
SET DEFINE OFF

@@2-leylek.sql

EXIT
