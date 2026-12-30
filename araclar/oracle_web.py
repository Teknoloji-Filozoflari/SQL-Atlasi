#!/usr/bin/env python3
"""SQL Atlası'nı ve yerel Oracle sorgu uç noktasını aynı adresten sunar."""
import argparse
from decimal import Decimal
from getpass import getpass
from hmac import compare_digest
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
import json
from math import isfinite
from pathlib import Path
import re
from secrets import token_urlsafe
import threading


KOK = Path(__file__).resolve().parents[1]
KULLANICI = "atlas_okuyucu"
# Derslerdeki sonuçlar Türkiye ayarlı bir bilgisayardaki DBeaver oturumuyla aynıdır.
OTURUM = (
    "ALTER SESSION SET CURRENT_SCHEMA = OGREN",
    "ALTER SESSION SET NLS_LANGUAGE = 'TURKISH'",
    "ALTER SESSION SET NLS_TERRITORY = 'TURKEY'",
    "ALTER SESSION SET TIME_ZONE = 'Europe/Istanbul'",
)
ISARET = '<meta name="atlas-oracle" content="">'
AZAMI_SQL = 50_000
AZAMI_ISTEK = AZAMI_SQL * 6 + 100
AZAMI_SATIR = 100
AZAMI_SUTUN = 64
AZAMI_HUCRE = 512
SOZCUK = re.compile(r"[\w$#]+")
SATIR_YORUMU = re.compile(r"--[^\r\n]*")
ALTERNATIF = re.compile(r"(?:n?q)'([^\s'])", re.IGNORECASE)
YAZMA = {
    "INSERT", "UPDATE", "DELETE", "MERGE", "CREATE", "ALTER", "DROP", "TRUNCATE",
    "COMMIT", "ROLLBACK", "LOCK", "GRANT", "REVOKE", "PROCEDURE", "FUNCTION", "PRAGMA",
}


def select_dogrula(sql):
    """Tek bir okuma deyimi bekle. Sözdiziminin asıl denetimini Oracle yapar."""
    if not isinstance(sql, str) or len(sql) > AZAMI_SQL:
        raise ValueError(f"En fazla {AZAMI_SQL:,} karakterlik bir SQL sorgusu gir.")
    kelimeler = []
    konum = 0
    sonlandirici = None
    while konum < len(sql):
        c = sql[konum]
        if sql.startswith("/*", konum):
            son = sql.find("*/", konum + 2)
            if son < 0:
                raise ValueError("Blok yorumu kapanmamış.")
            konum = son + 2
            continue
        if c.isspace():
            konum += 1
            continue
        if yorum := SATIR_YORUMU.match(sql, konum):
            konum = yorum.end()
            continue
        if sonlandirici is not None:
            raise ValueError("Her çalıştırmada tek bir SELECT sorgusu gir.")
        if c == ";":
            sonlandirici = konum
            konum += 1
            continue
        if c == "@":
            raise ValueError("Veritabanı bağlantısı içeren sorgular bu eğitim aracında çalışmaz.")
        if alternatif := ALTERNATIF.match(sql, konum):
            ac = alternatif[1]
            kapat = {"(": ")", "[": "]", "{": "}", "<": ">"}.get(ac, ac) + "'"
            son = sql.find(kapat, alternatif.end())
            if son < 0:
                raise ValueError("Metin sabiti kapanmamış.")
            konum = son + len(kapat)
        elif c in ("'", '"'):
            konum += 1
            while True:
                son = sql.find(c, konum)
                if son < 0:
                    raise ValueError("Tırnak kapanmamış.")
                konum = son + 1
                if sql[konum:konum + 1] != c:
                    break
                konum += 1
        elif eslesen := SOZCUK.match(sql, konum):
            kelimeler.append(eslesen[0].upper())
            konum = eslesen.end()
        else:
            konum += 1
    if not kelimeler or kelimeler[0] not in {"SELECT", "WITH"} or "SELECT" not in kelimeler:
        raise ValueError("Tek bir SELECT veya WITH … SELECT sorgusu gir.")
    if YAZMA.intersection(kelimeler):
        raise ValueError("Bu araç salt okunur sorgular içindir. Yazma komutları ve PL/SQL blokları desteklenmez.")
    return sql[:sonlandirici].strip()


def hucre(deger, lob_tipi):
    if isinstance(deger, float) and not isfinite(deger):
        return str(deger)
    if deger is None or isinstance(deger, (int, bool)):
        return deger
    if isinstance(deger, (float, Decimal)):
        return str(deger).replace(".", ",")
    if isinstance(deger, lob_tipi):
        deger = deger.read(1, AZAMI_HUCRE + 1)
    if isinstance(deger, bytes):
        return deger[:256].hex() + ("…" if len(deger) > 256 else "")
    metin = str(deger)
    return metin[:AZAMI_HUCRE] + ("…" if len(metin) > AZAMI_HUCRE else "")


def sorgula(oracledb, baglan, sql):
    with baglan() as baglanti:
        baglanti.call_timeout = 5000
        with baglanti.cursor() as imlec:
            imlec.arraysize = 20
            imlec.prefetchrows = 0
            for ayar in OTURUM:
                imlec.execute(ayar)
            imlec.execute("SET TRANSACTION READ ONLY")
            imlec.execute(sql, fetch_decimals=True)
            sutunlar = [s.name for s in imlec.description]
            if len(sutunlar) > AZAMI_SUTUN:
                raise ValueError(f"En fazla {AZAMI_SUTUN} sütun gösterilebilir. SELECT listesini daralt.")
            satirlar = imlec.fetchmany(AZAMI_SATIR + 1)
            return {
                "sutunlar": sutunlar,
                "satirlar": [[hucre(d, oracledb.LOB) for d in s] for s in satirlar[:AZAMI_SATIR]],
                "sinirlandi": len(satirlar) > AZAMI_SATIR,
            }


def sunucu_kur(port, sayfa, calistir, db_hatasi):
    anahtar = token_urlsafe(32)
    if sayfa.count(ISARET) != 1:
        raise ValueError("index.html sürümü eski. Önce python3 araclar/uret.py çalıştır.")
    sayfa = sayfa.replace(ISARET, f'<meta name="atlas-oracle" content="{anahtar}">').encode()
    kilit = threading.Lock()

    class Istek(BaseHTTPRequestHandler):
        timeout = 8

        def yaz(self, kod, tur, icerik):
            self.send_response(kod)
            self.send_header("Content-Type", tur)
            self.send_header("Content-Length", str(len(icerik)))
            self.send_header("Cache-Control", "no-store")
            self.send_header("X-Content-Type-Options", "nosniff")
            self.send_header("X-Frame-Options", "DENY")
            self.send_header("Connection", "close")
            self.end_headers()
            try:
                self.wfile.write(icerik)
            except (BrokenPipeError, ConnectionResetError):
                pass

        def json_yaz(self, kod, sonuc):
            self.yaz(kod, "application/json; charset=utf-8",
                     json.dumps(sonuc, ensure_ascii=False, allow_nan=False).encode())

        def hata(self, kod, metin):
            self.json_yaz(kod, {"hata": metin})

        def yerel(self):
            return self.headers.get("Host") == f"127.0.0.1:{self.server.server_port}"

        def do_GET(self):
            if not self.yerel():
                return self.hata(HTTPStatus.FORBIDDEN, "Yerel adresi kullan.")
            if self.path not in ("/", "/index.html"):
                return self.hata(HTTPStatus.NOT_FOUND, "Bu adres bulunamadı.")
            self.yaz(HTTPStatus.OK, "text/html; charset=utf-8", sayfa)

        def do_POST(self):
            if self.path != "/api/oracle/sorgu":
                return self.hata(HTTPStatus.NOT_FOUND, "Bu adres bulunamadı.")
            origin = f"http://127.0.0.1:{self.server.server_port}"
            yetki = self.headers.get("X-Atlas-Oracle", "").encode("utf-8")
            if not self.yerel() or self.headers.get("Origin") != origin or not compare_digest(yetki, anahtar.encode()):
                return self.hata(HTTPStatus.FORBIDDEN, "SQL Atlası sayfasını yerel sunucudan aç.")
            if self.headers.get_content_type() != "application/json" or self.headers.get("Transfer-Encoding"):
                return self.hata(HTTPStatus.UNSUPPORTED_MEDIA_TYPE, "JSON isteği gerekli.")
            try:
                uzunluk = int(self.headers.get("Content-Length", 0))
                if not 0 < uzunluk <= AZAMI_ISTEK:
                    return self.hata(HTTPStatus.REQUEST_ENTITY_TOO_LARGE, "İstek boyutu sınır dışında.")
                veri = json.loads(self.rfile.read(uzunluk))
                sql = select_dogrula(veri.get("sql") if isinstance(veri, dict) else None)
            except (json.JSONDecodeError, UnicodeError, TimeoutError, RecursionError):
                return self.hata(HTTPStatus.BAD_REQUEST, "İstek okunamadı.")
            except ValueError as e:
                return self.hata(HTTPStatus.BAD_REQUEST, str(e))
            if not kilit.acquire(blocking=False):
                return self.hata(HTTPStatus.TOO_MANY_REQUESTS, "Bir sorgu çalışıyor. Bitmesini bekle.")
            try:
                self.json_yaz(HTTPStatus.OK, calistir(sql))
            except db_hatasi as e:
                self.hata(HTTPStatus.UNPROCESSABLE_ENTITY, str(e).strip())
            except ValueError as e:
                self.hata(HTTPStatus.UNPROCESSABLE_ENTITY, str(e))
            finally:
                kilit.release()

    return ThreadingHTTPServer(("127.0.0.1", port), Istek)


def main():
    secenek = argparse.ArgumentParser(description=__doc__)
    secenek.add_argument("--port", type=int, default=8760, help="Web sunucusunun yerel portu")
    secenek.add_argument("--oracle-port", type=int, default=1521)
    secenek.add_argument("--servis", default="FREEPDB1", help="Yerel Oracle servis adı")
    args = secenek.parse_args()
    if not 1 <= args.port <= 65535 or not 1 <= args.oracle_port <= 65535:
        secenek.error("Port numaraları 1–65535 arasında olmalı.")
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", args.servis):
        secenek.error("Geçersiz servis adı.")

    try:
        import oracledb
    except ImportError:
        secenek.exit(1, "Oracle sürücüsü bulunamadı. README'deki kurulum adımıyla sanal ortamı aç "
                        "ve oracledb paketini kur.\n")
    parola = getpass(f"Oracle {KULLANICI} parolası: ")
    ayar = oracledb.ConnectParams(
        host="127.0.0.1", port=args.oracle_port, service_name=args.servis,
        tcp_connect_timeout=5, retry_count=0,
    )

    def baglan():
        return oracledb.connect(user=KULLANICI, password=parola, params=ayar)

    def calistir(sql):
        return sorgula(oracledb, baglan, sql)

    try:
        calistir("SELECT COUNT(*) FROM gonderi")
        sayfa = (KOK / "index.html").read_text(encoding="utf-8")
        with sunucu_kur(args.port, sayfa, calistir, oracledb.Error) as sunucu:
            print(f"SQL Atlası → http://127.0.0.1:{args.port}/#canli-oracle", flush=True)
            try:
                sunucu.serve_forever()
            except KeyboardInterrupt:
                pass
    except (OSError, ValueError, oracledb.Error) as e:
        secenek.exit(1, f"Sunucu başlatılamadı. {e}\n")


if __name__ == "__main__":
    main()
