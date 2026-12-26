#!/bin/bash
# Konteyner ilk kez açılırken bir kere çalışır: atlas veritabanını ve ogren kullanıcısını açar, Leylek Kargo verisini yükler.
if cat /atlas/1-kullanici.sql /atlas/2-leylek.sql /atlas/3-saat-dilimi.sql | MYSQL_PWD="$MYSQL_ROOT_PASSWORD" mysql -u root --default-character-set=utf8mb4
then echo "SQL Atlası hazır. DBeaver ile bağlan: localhost, ${ATLAS_MYSQL_PORT:-3306}, atlas, ogren / ogren"
else echo "SQL Atlası yüklenemedi. Üstteki hataya bak."; exit 1
fi
