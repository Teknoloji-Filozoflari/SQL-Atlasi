"""SQL Server bağlantısı: calistir.py ve saglamlik.py bunun üstünden konuşur. Ayarlar calistir.py'nin başında."""
import datetime
import decimal
import os
import re

import pymssql

import icerik

SUNUCU, _, KAPI = os.environ.get("ATLAS_MSSQL_SUNUCU", "localhost:1433").partition(":")
KUL = os.environ.get("ATLAS_KULLANICI", "ogren")
PAR = os.environ.get("ATLAS_PAROLA", "ogren")
YONETICI = ("sa", os.environ.get("ATLAS_YONETICI_PAROLA", "Atlas_2026"))
KUTU = os.environ.get("ATLAS_MSSQL_KUTU", "sql-atlasi-sqlserver")
Hata = pymssql.Error


class Baglanti:
    """DBeaver'ın Auto kipi gibi: her komut kendi başına işlenir, transaction yalnızca BEGIN TRANSACTION yazınca açılır."""

    def __init__(self, kul, par):
        self.c = pymssql.connect(server=SUNUCU, port=KAPI or "1433", user=kul, password=par, database="atlas", autocommit=True,
                                 tds_version="7.4", charset="UTF-8", login_timeout=20, appname="SQL Atlasi")
        self.cikti, self.hatalar = [], []
        self.c._conn.set_msghandler(self._mesaj)
        with self.c.cursor() as k:
            k.execute("SET QUOTED_IDENTIFIER ON; SET ANSI_NULLS ON; SET ANSI_PADDING ON; SET ANSI_WARNINGS ON; SET ARITHABORT ON; "
                      "SET CONCAT_NULL_YIELDS_NULL ON; SET NUMERIC_ROUNDABORT OFF; SET ANSI_NULL_DFLT_ON ON")

    def _mesaj(self, durum, siddet, sunucu, prosedur, satir, metin):
        metin = metin.decode("utf-8", "replace") if isinstance(metin, bytes) else metin
        self.son = (siddet, metin)
        if siddet <= 10:
            self.cikti.append(metin)

    def cursor(self):
        return self.c.cursor()

    @property
    def acik(self):
        with self.c.cursor() as k:
            k.execute("SELECT @@TRANCOUNT")
            return k.fetchone()[0]

    def commit(self):
        while self.acik:
            with self.c.cursor() as k:
                k.execute("COMMIT")

    def rollback(self):
        if self.acik:
            with self.c.cursor() as k:
                k.execute("ROLLBACK")

    def close(self):
        self.c.close()


def sunucu(b):
    return f"{SUNUCU}:{KAPI or 1433}/atlas"


def baglan(kul=KUL, par=PAR):
    return Baglanti(kul, par)


def basla(c):
    if not c.acik:
        with c.cursor() as k:
            k.execute("BEGIN TRANSACTION")


def yaz(v):
    """Değeri DBeaver'ın gösterdiği biçime çevirir."""
    if v is None:
        return None
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (decimal.Decimal, float)):
        s = format(decimal.Decimal(repr(v) if isinstance(v, float) else v).normalize(), "f")
        if "." in s:
            tam, kes = s.split(".")
            s = tam + "," + kes[:6]
        return s
    if isinstance(v, datetime.datetime):
        kesir = f".{v.microsecond // 1000:03d}" if v.microsecond else ""
        saat = v.strftime("%H:%M:%S") if v.second or kesir else v.strftime("%H:%M")
        dilim = v.strftime(" %z") if v.tzinfo else ""
        return f"{v:%Y-%m-%d} {saat}{kesir}{dilim[:4] + ':' + dilim[4:] if dilim else ''}"
    if isinstance(v, datetime.time):
        return v.strftime("%H:%M:%S") if v.second else v.strftime("%H:%M")
    if isinstance(v, bytes):
        return "0x" + v.hex().upper()
    return str(v)


def hata_metni(h):
    """[numara] metin. Sürücünün eklediği 'DB-Lib error message' kuyruğu atılır."""
    no, metin = (h.args + ("",))[:2] if h.args and isinstance(h.args[0], int) else ("", h.args[0] if h.args else str(h))
    metin = metin.decode("utf-8", "replace") if isinstance(metin, bytes) else str(metin)
    metin = re.split(r"DB-Lib error message", metin)[0].strip()
    return f"[{no}] {metin}" if no else metin


def kos(c, komut, azami=None):
    """Tek komutu çalıştırır; sonucu sözlük olarak verir."""
    c.cikti.clear()
    if re.match(r"(?is)(WITH\b.*\)\s*)?MERGE\b", icerik._yorumsuz_bas(komut)):
        komut = komut.rstrip().rstrip(";") + ";"      # MERGE sonunda ; ister
    with c.cursor() as k:
        try:
            k.execute(komut)
            if k.description:
                hepsi = k.fetchall()
                sayisal = [any(isinstance(r[j], (int, float, decimal.Decimal)) and not isinstance(r[j], bool) for r in hepsi)
                           or (d[1] in (3, 5) and not any(r[j] is not None for r in hepsi)) for j, d in enumerate(k.description)]
                s = dict(kolon=[d[0] or "" for d in k.description], tip=["s" if x else "m" for x in sayisal], toplam=len(hepsi),
                         satir=[[yaz(v) for v in r] for r in hepsi[:azami]])
            elif re.match(r"(?i)(INSERT|UPDATE|DELETE|MERGE|TRUNCATE)\b|SELECT\b.*\bINTO\b", icerik._yorumsuz_bas(komut)) or \
                    re.match(r"(?is)WITH\b.*\)\s*(INSERT|UPDATE|DELETE|MERGE)\b", icerik._yorumsuz_bas(komut)):
                s = dict(adet=max(k.rowcount, 0))
            else:
                s = dict(tamam=True)
            while k.nextset():
                pass
        except Hata as h:
            return dict(hata=hata_metni(h), **(dict(cikti=list(c.cikti)) if c.cikti else {}))
        if c.cikti:
            s["cikti"] = list(c.cikti)
        return s


def fazlalar(k):
    """atlas veritabanında Leylek Kargo ve kontrol sistemi dışında kalan her şey: (tür, ad)."""
    k.execute(r"""
        SELECT type_desc, name FROM sys.objects
        WHERE  is_ms_shipped = 0 AND parent_object_id = 0 AND SCHEMA_NAME(schema_id) <> 'kontrol_motor'
        AND    name NOT IN ('sube', 'calisan', 'musteri', 'tarife', 'gonderi', 'hareket', 'odeme', 'sikayet', 'ilerleme', 'kontrol') AND name NOT LIKE 'kontrol[_]%'
        ORDER BY 1, 2""")
    return k.fetchall()


def sifirla():
    """atlas veritabanını silip yeniden açar, örnek veriyi kurar."""
    c = pymssql.connect(server=SUNUCU, port=KAPI or "1433", user=YONETICI[0], password=YONETICI[1], autocommit=True)
    kur = (icerik.klasor() / "kurulum" / "1-kullanici.sql").read_text(encoding="utf-8")
    with c.cursor() as k:
        k.execute("IF DB_ID(N'atlas') IS NOT NULL ALTER DATABASE atlas SET SINGLE_USER WITH ROLLBACK IMMEDIATE")
        k.execute("DROP DATABASE IF EXISTS atlas")
        for komut in re.split(r"(?m)^GO$", kur):
            if icerik._yorumsuz_bas(komut):
                k.execute(komut)
    c.close()
    c = baglan()
    with c.cursor() as k:
        for ad in ("1-tablolar.sql", "2-veri.sql", "3-kontrol.sql"):
            for komut in re.split(r"(?m)^GO$", icerik.yerel(icerik.kaynak(ad)).replace("\nCOMMIT;", "\n")):
                if icerik._yorumsuz_bas(komut):
                    k.execute(komut)
                    while k.nextset():
                        pass
    c.close()


def kontrol_sor(c, no):
    with c.cursor() as k:
        k.execute(f"EXEC kontrol '{no}'")
        return k.fetchall()


def kontrol_et(c, no):
    r = kontrol_sor(c, no)
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
    return r


def derleme_bozuk(c, nesne):
    return False


def sure_siniri(c, saniye):
    c.c._conn.query_timeout = saniye


def _yok(*_):
    raise NotImplementedError("iz, plan ve CIKTI blokları SQL Server için henüz yok")


iz_kos = plan_kos = cikti_kos = _yok
