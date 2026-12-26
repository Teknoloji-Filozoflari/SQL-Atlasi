#!/bin/bash
# Leylek Kargo verisini yükler ya da ilk haline döndürür. Konteyner ilk kez açılırken kendiliğinden çalışır.
sor() { /opt/mssql-tools18/bin/sqlcmd -S localhost -U sa -P "$MSSQL_SA_PASSWORD" -C -I -b "$@"; }

for i in $(seq 90); do                # sunucu bağlantı kabul edene kadar bekle
  sor -l 2 -Q "SET NOCOUNT ON" >/dev/null 2>&1 && break
  sleep 2
done

if sor -i /atlas/1-kullanici.sql && sor -d atlas -x -h -1 -W -i /atlas/2-leylek.sql
then echo "SQL Atlası hazır. DBeaver ile bağlan: localhost, ${ATLAS_MSSQL_PORT:-1433}, atlas, ogren / ogren"
else echo "SQL Atlası yüklenemedi. Üstteki hataya bak."; exit 1
fi
