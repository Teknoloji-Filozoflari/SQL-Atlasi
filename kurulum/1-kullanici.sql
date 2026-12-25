-- 1. adım. Bunu tek başına çalıştırman gerekmez: Docker'da kendiliğinden, Docker'sız kurulumda yukle.sql ile çalışır.
-- "ogren" adında, yalnızca bu çalışma için bir kullanıcı açar. Parolası da "ogren".
-- Bu veritabanı yalnızca kendi bilgisayarında dursun, dışarıya açma.

-- Doğru yere mi bağlandın? FREEPDB1 yerine FREE yazınca hata çıkmaz ama başka yere girersin.
BEGIN
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20000,
      'Yanlış yerdesin: bağlantı adresinin sonunda FREE yazıyor. FREEPDB1 yap ve komutu yeniden çalıştır.');
  END IF;
END;
/

CREATE USER IF NOT EXISTS ogren IDENTIFIED BY "ogren"
  DEFAULT TABLESPACE users
  QUOTA UNLIMITED ON users;

GRANT DB_DEVELOPER_ROLE, SELECT_CATALOG_ROLE TO ogren;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE MATERIALIZED VIEW,
      CREATE SEQUENCE, CREATE SYNONYM, CREATE PROCEDURE, CREATE TRIGGER,
      CREATE TYPE, CREATE JOB, CREATE DOMAIN, CREATE ROLE
   TO ogren;

-- Yönetim bölümlerinde Oracle'ın kendi görünümlerine bakabilmek için. Gerçek bir uygulama kullanıcısına verilmez.
GRANT SELECT ANY DICTIONARY TO ogren;

-- Tam kurulumda metin arama (Oracle Text) yetkisi, 60. bölüm için. Hafif kurulumda bu rol yoktur, atlanır.
BEGIN
  FOR r IN (SELECT role FROM dba_roles WHERE role = 'CTXAPP') LOOP
    EXECUTE IMMEDIATE 'GRANT CTXAPP TO ogren';
  END LOOP;
END;
/
