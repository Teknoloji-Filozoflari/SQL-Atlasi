-- Örnek veriyi yükler. psql ile çalışır, DBeaver ile değil.
-- SQL Atlası klasöründe:   psql -U postgres -h localhost -f postgresql/kurulum/yukle.sql
-- Yeniden çalıştırınca tablolar ilk haline döner, çözdüğün soruların kaydı silinmez.
\set ON_ERROR_STOP on
\set QUIET on
\encoding UTF8
SET client_min_messages = warning;

\ir 1-kullanici.sql

-- Buradan sonrası ogren adına çalışır, tabloların sahibi o olur.
SET client_min_messages = warning;
SET ROLE ogren;
\ir 2-leylek.sql
