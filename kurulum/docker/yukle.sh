#!/bin/bash
# Konteyner ilk kez açılırken bir kere çalışır: ogren kullanıcısını açar, Leylek Kargo verisini yükler.
export NLS_LANG=AMERICAN_AMERICA.AL32UTF8

calistir() {  # kullanıcı, parola, dosya
  { printf 'WHENEVER SQLERROR EXIT FAILURE\nSET DEFINE OFF SQLBLANKLINES ON FEEDBACK OFF ECHO OFF\n'
    cat "$3"; printf '\nEXIT\n'; } | sqlplus -s "$1/\"$2\"@//localhost:1521/FREEPDB1"
}

if calistir system "$ORACLE_PASSWORD" /atlas/1-kullanici.sql && calistir ogren ogren /atlas/2-leylek.sql
then echo "SQL Atlası hazır. DBeaver ile bağlan: localhost, ${ATLAS_PORT:-1521}, FREEPDB1, ogren / ogren"
else echo "SQL Atlası yüklenemedi. Üstteki hataya bak."; exit 1
fi
