#!/bin/bash
# Konteynerin başlangıcı: SQL Server'ı açar. İlk açılışta arka planda veriyi de yükler.
[ -e /var/opt/mssql/data/atlas.mdf ] || bash /atlas/docker/yukle.sh &
exec /opt/mssql/bin/sqlservr
