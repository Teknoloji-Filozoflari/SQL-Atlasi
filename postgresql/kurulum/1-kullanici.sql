-- 1. adım. Bunu tek başına çalıştırman gerekmez: Docker'da kendiliğinden, Docker'sız kurulumda yukle.sql ile çalışır.
-- "ogren" adında bir kullanıcı ve onun sahibi olduğu "atlas" veritabanını açar. Parolası da "ogren".
-- Bu sunucu yalnızca kendi bilgisayarında dursun, dışarıya açma.

SELECT 'CREATE ROLE ogren LOGIN PASSWORD ''ogren'' CREATEROLE'
WHERE  NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'ogren') \gexec

-- ICU ve tr-TR: metinler Windows'ta da Linux'ta da Türkçe alfabeyle sıralansın diye (c, ç, d ... ı, i).
SELECT $$CREATE DATABASE atlas OWNER ogren TEMPLATE template0 ENCODING 'UTF8'
         LOCALE_PROVIDER icu ICU_LOCALE 'tr-TR' LC_COLLATE 'C' LC_CTYPE 'C'$$
WHERE  NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'atlas') \gexec

-- Hata mesajları her bilgisayarda İngilizce gelsin: sayfadakiyle karşılaştırması ve internette araması kolay olur.
ALTER ROLE ogren IN DATABASE atlas SET lc_messages = 'C';

\connect atlas
SET client_min_messages = warning;

-- Alıştırmalarda her cevap "cevap" adlı görünüme yazılır. PostgreSQL, CREATE OR REPLACE VIEW ile sütunları
-- değişen bir görünümü yenilemez, hata verir. Bu iki tetikleyici yalnızca "cevap" için araya girer:
-- ilki eski görünümü siler, ikincisi yazdığın metni saklar (bazı sorular yazılışa da bakar).
CREATE SCHEMA IF NOT EXISTS atlas;
GRANT USAGE ON SCHEMA atlas TO ogren;

CREATE OR REPLACE FUNCTION atlas.cevap_once() RETURNS event_trigger LANGUAGE plpgsql AS $$
BEGIN
  IF current_query() ~* '\mCREATE\s+OR\s+REPLACE\s+VIEW\s+(public\.)?cevap\M' AND to_regclass('public.cevap') IS NOT NULL THEN
    DROP VIEW public.cevap;
  END IF;
EXCEPTION
  WHEN OTHERS THEN NULL;      -- silinemiyorsa karışma, asıl komut kendi hatasını versin
END $$;

CREATE OR REPLACE FUNCTION atlas.gorunum_sonra() RETURNS event_trigger LANGUAGE plpgsql AS $$
DECLARE
  n  record;
BEGIN
  IF to_regclass('public.kontrol_metin') IS NULL THEN
    RETURN;
  END IF;
  FOR n IN SELECT * FROM pg_event_trigger_ddl_commands() WHERE schema_name = 'public' LOOP
    INSERT INTO public.kontrol_metin VALUES (split_part(n.object_identity, '.', 2), current_query())
    ON CONFLICT (ad) DO UPDATE SET metin = excluded.metin;
  END LOOP;
EXCEPTION
  WHEN OTHERS THEN NULL;
END $$;

DROP EVENT TRIGGER IF EXISTS atlas_cevap_once;
CREATE EVENT TRIGGER atlas_cevap_once ON ddl_command_start WHEN TAG IN ('CREATE VIEW') EXECUTE FUNCTION atlas.cevap_once();
DROP EVENT TRIGGER IF EXISTS atlas_gorunum_sonra;
CREATE EVENT TRIGGER atlas_gorunum_sonra ON ddl_command_end WHEN TAG IN ('CREATE VIEW') EXECUTE FUNCTION atlas.gorunum_sonra();
