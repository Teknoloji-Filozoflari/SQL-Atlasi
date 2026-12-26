"""MySQL bağlantısı: calistir.py ve saglamlik.py bunun üstünden konuşur. Ayarlar calistir.py'nin başında."""
import decimal
import os
import re

import pymysql
from pymysql.constants import FIELD_TYPE as T
from pymysql.converters import encoders

import icerik

SUNUCU = os.environ.get("ATLAS_MYSQL_SUNUCU", "localhost:3306")
KUL = os.environ.get("ATLAS_KULLANICI", "ogren")
PAR = os.environ.get("ATLAS_PAROLA", "ogren")
YONETICI = ("root", os.environ.get("ATLAS_YONETICI_PAROLA", "atlas"))
KUTU = os.environ.get("ATLAS_MYSQL_KUTU", "sql-atlasi-mysql")
Hata = pymysql.MySQLError

TAM = {T.TINY, T.SHORT, T.INT24, T.LONG, T.LONGLONG, T.YEAR}
ONDALIK = {T.DECIMAL, T.NEWDECIMAL, T.FLOAT, T.DOUBLE}


class Baglanti:
    """DBeaver'ın Auto kipi gibi: her komut kendi başına işlenir, transaction yalnızca START TRANSACTION yazınca açılır."""

    def __init__(self, kul, par):
        ad, _, kapi = SUNUCU.partition(":")
        # conv: gelen değer Python türüne çevrilmesin, sunucunun yolladığı yazıyla kalsın
        self.c = pymysql.connect(host="127.0.0.1" if ad == "localhost" else ad, port=int(kapi or 3306), user=kul, password=par, database="atlas",
                                 charset="utf8mb4", collation="utf8mb4_0900_ai_ci", autocommit=True, conv=encoders,
                                 init_command="SET time_zone = '+03:00'")

    def cursor(self):
        return self.c.cursor()

    def commit(self):
        self.c.commit()

    def rollback(self):
        self.c.rollback()

    def close(self):
        self.c.close()


def sunucu(b):
    return SUNUCU


def baglan(kul=KUL, par=PAR):
    return Baglanti(kul, par)


def basla(c):
    c.c.begin()


def yaz(m, tur):
    """Sunucunun yolladığı metni DBeaver'ın gösterdiği biçime çevirir."""
    if m is None:
        return None
    if isinstance(m, bytes):
        return "0x" + m.hex().upper()
    if tur in ONDALIK:
        s = format(decimal.Decimal(m).normalize(), "f")
        if "." in s:
            tam, kes = s.split(".")
            s = tam + "," + kes[:6]
        return s
    if tur in (T.DATETIME, T.TIMESTAMP):
        e = re.match(r"(\d+-\d\d-\d\d \d\d:\d\d)(:\d\d)(\.\d+)?$", m)
        if e:
            kesir = (e.group(3) or "")[:4]
            return e.group(1) + (e.group(2) if e.group(2) != ":00" or kesir else "") + kesir
    return m


def hata_metni(h):
    return f"[{h.args[0]}] {h.args[1]}" if len(h.args) > 1 else str(h)


def kos(c, komut, azami=None):
    """Tek komutu çalıştırır; sonucu sözlük olarak verir."""
    with c.cursor() as k:
        try:
            k.execute(komut)
            if k.description:
                r, tur = k.fetchall(), [d[1] for d in k.description]
                s = dict(kolon=[d[0] for d in k.description], tip=["s" if t in TAM | ONDALIK else "m" for t in tur], toplam=len(r),
                         satir=[[yaz(x, t) for x, t in zip(y, tur)] for y in r[:azami]])
            elif re.match(r"(?i)(INSERT|UPDATE|DELETE|REPLACE|WITH)\b", icerik._yorumsuz_bas(komut)):
                s = dict(adet=k.rowcount)
            else:
                s = dict(tamam=True)
            while k.nextset():
                pass
        except Hata as h:
            return dict(hata=hata_metni(h))
        return s


def fazlalar(k):
    """atlas veritabanındaki, Leylek Kargo ve kontrol sistemi dışında kalan her şey: (tür, ad)."""
    k.execute(r"""
        SELECT IF(TABLE_TYPE = 'VIEW', 'VIEW', 'TABLE'), TABLE_NAME FROM information_schema.TABLES
        WHERE  TABLE_SCHEMA = DATABASE() AND TABLE_NAME NOT LIKE 'kontrol\_%'
        AND    TABLE_NAME NOT IN ('sube', 'calisan', 'musteri', 'tarife', 'gonderi', 'hareket', 'odeme', 'sikayet', 'ilerleme')
        UNION ALL
        SELECT ROUTINE_TYPE, ROUTINE_NAME FROM information_schema.ROUTINES WHERE ROUTINE_SCHEMA = DATABASE() AND ROUTINE_NAME NOT LIKE 'kontrol%'
        ORDER BY 1, 2""")
    return k.fetchall()


def sifirla():
    """atlas veritabanını boşaltıp örnek veriyi yeniden kurar."""
    c = baglan(*YONETICI)   # kurulumda root'un oluşturduğu prosedürleri ogren silemez
    with c.cursor() as k:
        k.execute("SET FOREIGN_KEY_CHECKS = 0")
        for tur, ad in fazlalar(k):
            k.execute(f"DROP {tur} `{ad}`")
        k.execute("DROP TABLE IF EXISTS kontrol_gunluk")
        k.execute("SET FOREIGN_KEY_CHECKS = 1")
        for ad in ("1-tablolar.sql", "2-veri.sql", "3-kontrol.sql"):
            for komut in icerik.komutlara_bol(icerik.kaynak(ad)):
                k.execute(komut)
        k.execute("ANALYZE TABLE sube, calisan, musteri, tarife, gonderi, hareket, odeme, sikayet")
    c.close()


def kontrol_sor(c, no):
    with c.cursor() as k:
        try:
            k.execute("CALL kontrol(%s)", [no])
        except Hata as h:
            return [("KONTROL HATASI", hata_metni(h))]
        r = k.fetchall()
        while k.nextset():
            pass
        return r


def kontrol_et(c, no):
    r = kontrol_sor(c, no)
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
    return r


def derleme_bozuk(c, nesne):
    return False


def sure_siniri(c, saniye):
    with c.cursor() as k:
        k.execute(f"SET max_execution_time = {saniye * 1000}")


def _yok(*_):
    raise NotImplementedError("iz, plan ve CIKTI blokları MySQL için henüz yok")


iz_kos = plan_kos = cikti_kos = _yok
