"""PostgreSQL bağlantısı: calistir.py ve saglamlik.py bunun üstünden konuşur. Ayarlar calistir.py'nin başında."""
import decimal
import os
import re

import psycopg
from psycopg.pq import TransactionStatus

import icerik

DSN = os.environ.get("ATLAS_PG_DSN", "host=localhost port=5432 dbname=atlas")
KUL = os.environ.get("ATLAS_KULLANICI", "ogren")
PAR = os.environ.get("ATLAS_PAROLA", "ogren")
YONETICI = ("postgres", os.environ.get("ATLAS_YONETICI_PAROLA", "atlas"))
KUTU = os.environ.get("ATLAS_PG_KUTU", "sql-atlasi-postgresql")
Hata = psycopg.Error

BOOL, TAM, ONDALIK, TARIH, ZAMAN, ZAMAN_TZ = 16, {20, 21, 23, 26}, {700, 701, 1700}, 1082, 1114, 1184


class Baglanti:
    """DBeaver'ın Auto kipi gibi: her komut kendi başına işlenir, transaction yalnızca BEGIN yazınca açılır."""

    def __init__(self, kul, par):
        self.c = psycopg.connect(DSN, user=kul, password=par, autocommit=True, prepare_threshold=None)
        self.cikti = []
        self.c.add_notice_handler(lambda d: self.cikti.append(d.message_primary or ""))
        self.c.execute("SET TIME ZONE 'Europe/Istanbul'")

    def cursor(self):
        return self.c.cursor()

    @property
    def durum(self):
        return self.c.info.transaction_status

    def commit(self):
        if self.durum != TransactionStatus.IDLE:
            self.c.execute("COMMIT")

    def rollback(self):
        if self.durum != TransactionStatus.IDLE:
            self.c.execute("ROLLBACK")

    def close(self):
        self.c.close()


def sunucu(b):
    return DSN


def baglan(kul=KUL, par=PAR):
    return Baglanti(kul, par)


def basla(c):
    if c.durum == TransactionStatus.IDLE:
        c.c.execute("BEGIN")


def yaz(ham, oid):
    """Sunucunun yolladığı metni DBeaver'ın gösterdiği biçime çevirir."""
    if ham is None:
        return None
    m = ham.decode("utf-8")
    if oid == BOOL:
        return "true" if m == "t" else "false"
    if oid in TAM:
        return m
    if oid in ONDALIK:
        if m in ("NaN", "Infinity", "-Infinity"):
            return m
        s = format(decimal.Decimal(m).normalize(), "f")
        if "." in s:
            tam, kes = s.split(".")
            s = tam + "," + kes[:6]
        return s
    if oid in (ZAMAN, ZAMAN_TZ):
        e = re.match(r"(\d+-\d\d-\d\d \d\d:\d\d)(:\d\d)(\.\d+)?(.*)$", m)
        if e:
            kesir = (e.group(3) or "")[:4]
            return e.group(1) + (e.group(2) if e.group(2) != ":00" or kesir else "") + kesir + (" " + e.group(4) if e.group(4) else "")
    return m


def hata_metni(h):
    d = h.diag
    if not d.message_primary:
        return str(h).strip()
    p = [f"[{d.sqlstate}] {d.severity_nonlocalized}: {d.message_primary}"]
    p += [f"{ad}: {x}" for ad, x in (("Detail", d.message_detail), ("Hint", d.message_hint)) if x]
    return "\n".join(p)


def kos(c, komut, azami=None):
    """Tek komutu çalıştırır; sonucu sözlük olarak verir."""
    c.cikti.clear()
    with c.cursor() as k:
        try:
            k.execute(komut, prepare=False)
        except Hata as h:
            return dict(hata=hata_metni(h), **(dict(cikti=list(c.cikti)) if c.cikti else {}))
        if k.description:
            r, oid = k.pgresult, [d.type_code for d in k.description]
            n = r.ntuples if azami is None else min(azami, r.ntuples)
            s = dict(kolon=[d.name for d in k.description], tip=["s" if o in TAM | ONDALIK else "m" for o in oid], toplam=r.ntuples,
                     satir=[[yaz(r.get_value(i, j), oid[j]) for j in range(len(oid))] for i in range(n)])
        elif re.match(r"(INSERT|UPDATE|DELETE|MERGE|COPY) ", k.statusmessage or ""):
            s = dict(adet=k.rowcount)
        else:
            s = dict(tamam=True)
        if c.cikti:
            s["cikti"] = list(c.cikti)
        return s


def fazlalar(k):
    """public şemasındaki, Leylek Kargo ve kontrol sistemi dışında kalan her şey: (tür, ad)."""
    k.execute(r"""
        SELECT 'nesne', relname FROM pg_class
        WHERE  relnamespace = to_regnamespace('public') AND relkind IN ('r', 'v', 'm', 'S', 'p', 'f')
        AND    relname NOT IN ('sube', 'calisan', 'musteri', 'tarife', 'gonderi', 'hareket', 'odeme', 'sikayet', 'ilerleme') AND relname !~ '^kontrol_'
        UNION ALL
        SELECT 'fonksiyon', proname FROM pg_proc WHERE pronamespace = to_regnamespace('public') AND proname <> 'kontrol'
        ORDER BY 1, 2""")
    return k.fetchall()


def sifirla():
    """public şemasını boşaltıp örnek veriyi yeniden kurar."""
    c = baglan()
    with c.cursor() as k:
        k.execute("SET client_min_messages = warning")
        k.execute("SELECT nspname FROM pg_namespace WHERE nspowner = current_user::regrole AND nspname <> 'public'")
        for (ad,) in k.fetchall():
            k.execute(f'DROP SCHEMA "{ad}" CASCADE')
        k.execute("DROP SCHEMA IF EXISTS public CASCADE")
        k.execute("CREATE SCHEMA public")
        k.execute("ALTER SCHEMA public OWNER TO pg_database_owner")
        for ad in ("1-tablolar.sql", "2-veri.sql", "3-kontrol.sql"):
            for komut in icerik.komutlara_bol(icerik.kaynak(ad)):
                if komut.upper() != "COMMIT":
                    k.execute(komut, prepare=False)
        k.execute("ANALYZE sube, calisan, musteri, tarife, gonderi, hareket, odeme, sikayet")
    c.close()


def kontrol_sor(c, no):
    if c.durum == TransactionStatus.INERROR:
        c.rollback()
    with c.cursor() as k:
        k.execute("SELECT durum, aciklama FROM kontrol(%s)", [no])
        return k.fetchall()


def kontrol_et(c, no):
    r = kontrol_sor(c, no)
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
    return r


def derleme_bozuk(c, nesne):
    return False


def sure_siniri(c, saniye):
    c.c.execute(f"SET statement_timeout = '{saniye}s'")


def _yok(*_):
    raise NotImplementedError("iz, plan ve CIKTI blokları PostgreSQL için henüz yok")


iz_kos = plan_kos = cikti_kos = _yok
