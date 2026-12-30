#!/usr/bin/env bash
# Örnek verisi yüklenmiş, bu teste ayrılmış Oracle Compose oturumu gerekir.
set -euo pipefail
cd "$(dirname "$0")/.."
: "${ATLAS_TEST_ORACLE_PASSWORD:?Geçici test hesabı için parola gir.}"
if [[ ! "$ATLAS_TEST_ORACLE_PASSWORD" =~ ^[a-zA-Z0-9_]+$ ]]; then
  echo "Test parolası harf, sayı ve alt çizgiden oluşmalı." >&2
  exit 1
fi
oracle_port="${ATLAS_PORT:-1521}"
web_port="${ATLAS_TEST_WEB_PORT:-8760}"
export ATLAS_TEST_URL="http://127.0.0.1:$web_port/"
export ATLAS_TEST_ORACLE_LIVE=1
export ATLAS_PORT="$oracle_port"

# Yeni, boş test oturumunda kurulum dosyasının aynısını kullan.
{
  printf 'WHENEVER SQLERROR EXIT FAILURE\nSET DEFINE OFF\n'
  sed "s/PAROLAYI_DEGISTIR/$ATLAS_TEST_ORACLE_PASSWORD/" kurulum/7-web-okuyucu.sql
  printf '\nEXIT\n'
} | docker compose exec -T oracle bash -c 'sqlplus -s "system/\"$ORACLE_PASSWORD\"@//localhost:1521/FREEPDB1"'

# Tabloları ilk haline döndürmek okuma izinlerini silmemeli.
docker compose exec -T oracle bash /atlas/docker/yukle.sh

python3 - <<'PY'
import os
import oracledb

with oracledb.connect(
    user="atlas_okuyucu",
    password=os.environ["ATLAS_TEST_ORACLE_PASSWORD"],
    host="127.0.0.1", port=int(os.environ["ATLAS_PORT"]), service_name="FREEPDB1",
    tcp_connect_timeout=5, retry_count=0,
) as baglanti, baglanti.cursor() as imlec:
    imlec.execute("SELECT COUNT(*) FROM ogren.gonderi")
    assert imlec.fetchone() == (60,), "Örnek gönderi sayısı beklenenden farklı."
    imlec.execute("SELECT COUNT(*) FROM ogren.ik_personel")
    assert imlec.fetchone() == (48,), "Örnek personel sayısı beklenenden farklı."
    # Sıfır satırı hedefleyen deyim, izin kontrolünü veri değiştirmeden sınar.
    try:
        imlec.execute("UPDATE ogren.gonderi SET ucret = ucret WHERE 1 = 0")
    except oracledb.DatabaseError as hata:
        # Oracle 26ai ayrıntılı yetki hatası verir. Önceki sürümlerde kod ORA-01031 olabilir.
        assert hata.args[0].code in (1031, 41900), str(hata)
    else:
        raise AssertionError("Okuyucu hesabı yazma iznine sahip.")
PY

atlas_log="$(mktemp)"
# CLI parolayı normalde terminalden alır. Testte stdin üzerinden geçir.
printf '%s\n' "$ATLAS_TEST_ORACLE_PASSWORD" |
  python3 araclar/oracle_web.py --port "$web_port" --oracle-port "$oracle_port" >"$atlas_log" 2>&1 &
atlas_pid=$!
temizle() {
  sonuc=$?
  kill "$atlas_pid" 2>/dev/null || true
  if (( sonuc != 0 )); then cat "$atlas_log" >&2; fi
}
trap temizle EXIT
hazir=0
for deneme in $(seq 1 30); do
  if curl --fail --silent --max-time 2 "$ATLAS_TEST_URL" --output /dev/null; then
    hazir=1
    break
  fi
  if ! kill -0 "$atlas_pid" 2>/dev/null; then break; fi
  sleep 1
done
if (( ! hazir )); then
  echo "Oracle çalışma alanı başlamadı." >&2
  exit 1
fi
node araclar/oracle_web_test.cjs
