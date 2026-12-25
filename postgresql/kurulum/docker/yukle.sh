#!/bin/bash
# Konteyner ilk kez açılırken bir kere çalışır: ogren kullanıcısını ve atlas veritabanını açar, Leylek Kargo verisini yükler.
if psql -X -q -U postgres -d postgres -f /atlas/yukle.sql
then echo "SQL Atlası hazır. DBeaver ile bağlan: localhost, ${ATLAS_PG_PORT:-5432}, atlas, ogren / ogren"
else echo "SQL Atlası yüklenemedi. Üstteki hataya bak."; exit 1
fi
