"""Oracle bağlantısı: calistir.py ve saglamlik.py bunun üstünden konuşur. Ayarlar calistir.py'nin başında."""
import datetime
import decimal
import json
import os
import re

import oracledb

import icerik

oracledb.defaults.fetch_lobs = False
KOK = icerik.KOK
ASIL_DSN = os.environ.get("ATLAS_DSN", "localhost:1521/FREEPDB1")
DSN_TAM = os.environ.get("ATLAS_DSN_TAM", "localhost:1522/FREEPDB1")
DSN = ASIL_DSN
KUL = os.environ.get("ATLAS_KULLANICI", "ogren")
PAR = os.environ.get("ATLAS_PAROLA", "ogren")
YONETICI = ("system", os.environ.get("ATLAS_YONETICI_PAROLA", "atlas"))
KUTU = os.environ.get("ATLAS_KUTU", "sql-atlasi")
DIL = os.environ.get("ATLAS_NLS", "TURKISH/TURKEY")
NLS = [f"ALTER SESSION SET NLS_LANGUAGE='{DIL.split('/')[0]}'",
       f"ALTER SESSION SET NLS_TERRITORY='{DIL.split('/')[1]}'",
       "ALTER SESSION SET TIME_ZONE='Europe/Istanbul'"]    # Türkiye'deki bir bilgisayarda DBeaver'ın gönderdiği ayar
Hata = oracledb.Error


def sunucu(b):
    """Bölümün çalışacağı adresi seçer, sonraki bağlantılar oraya açılır."""
    global DSN
    DSN = DSN_TAM if b.get("kutu") == "tam" else ASIL_DSN
    return DSN


def basla(c):
    """Oracle'da transaction kendiliğinden başlar."""


def baglan(kul=KUL, par=PAR):
    # DBeaver gibi: kapanan sorgu sunucuda da kapanır (açık kalırsa database link kapatılamıyor)
    c = oracledb.connect(user=kul, password=par, dsn=DSN, stmtcachesize=0)
    with c.cursor() as k:
        for n in NLS:
            k.execute(n)
        k.callproc("dbms_output.enable", [None])
    return c


def yaz(v):
    if v is None:
        return None
    if isinstance(v, bool):
        return "TRUE" if v else "FALSE"
    if isinstance(v, (decimal.Decimal, float, int)):
        s = format(decimal.Decimal(str(v)).normalize(), "f")
        if "." in s:
            tam, kes = s.split(".")
            s = tam + "," + kes[:6]
        return s
    if isinstance(v, datetime.datetime):
        if v.microsecond:
            return v.strftime("%Y-%m-%d %H:%M:%S.%f")[:-3]
        return v.strftime("%Y-%m-%d") if (v.hour, v.minute, v.second) == (0, 0, 0) else v.strftime("%Y-%m-%d %H:%M" + (":%S" if v.second else ""))
    if isinstance(v, datetime.timedelta):
        t = int(v.total_seconds())
        isr = "-" if t < 0 else ""
        t = abs(t)
        return f"{isr}{t//86400} gün {t%86400//3600:02d}:{t%3600//60:02d}:{t%60:02d}"
    if isinstance(v, oracledb.IntervalYM):
        return f"{v.years} yıl {v.months} ay"
    if isinstance(v, (dict, list)):
        return json.dumps(v, ensure_ascii=False, default=str)
    if isinstance(v, oracledb.DbObject):
        return f"{v.type.name}({', '.join(str(yaz(x)) for x in (v.aslist() if v.type.iscollection else [getattr(v, a.name) for a in v.type.attributes]))})"
    if isinstance(v, bytes):
        return v.hex().upper()
    return str(v).rstrip("\x00")


def tip(d):
    if d.type_code in (oracledb.DB_TYPE_NUMBER, oracledb.DB_TYPE_BINARY_DOUBLE, oracledb.DB_TYPE_BINARY_FLOAT):
        return "s"
    return "m"


def ciktiyi_al(k):
    satirlar = []
    dizi, adet = k.arrayvar(str, 200, 32767), k.var(int)
    while True:
        adet.setvalue(0, 200)
        k.callproc("dbms_output.get_lines", (dizi, adet))
        n = adet.getvalue()
        satirlar += [x or "" for x in dizi.getvalue()[:n]]
        if n < 200:
            return satirlar


def hata_metni(h):
    return re.sub(r"\n?Help: https?://\S+", "", str(h.args[0].message if hasattr(h.args[0], "message") else h)).strip()


def kos(c, komut, azami=None):
    """Tek komutu çalıştırır; sonucu sözlük olarak verir."""
    with c.cursor() as k:
        k.arraysize = 500
        k.setinputsizes()
        try:
            metin = komut if not icerik.plsql_mi(komut) or komut.rstrip().endswith(";") else komut + ";"
            if re.match(r"(?i)\s*WITH\s+FUNCTION", komut):
                metin = komut.rstrip().rstrip(";")
            k.parse(metin) if False else None
            k.execute(metin)
        except oracledb.Error as h:
            return dict(hata=hata_metni(h))
        if k.description:
            satirlar = k.fetchall()
            s = dict(kolon=[d.name for d in k.description], tip=[tip(d) for d in k.description],
                     toplam=len(satirlar), satir=[[yaz(x) for x in r] for r in (satirlar[:azami] if azami else satirlar)])
        else:
            s = dict(adet=k.rowcount) if re.match(r"(?i)\s*(insert|update|delete|merge)", icerik._yorumsuz_bas(komut)) else dict(tamam=True)
        if k.warning:
            with c.cursor() as k2:
                k2.execute("SELECT name, line, text FROM user_errors ORDER BY sequence")
                s["derleme"] = [f"{n} {l}. satır: {t}" for n, l, t in k2.fetchall()][:4]
        c_yaz = ciktiyi_al(k)
        if c_yaz:
            s["cikti"] = c_yaz
        return s


def dosya_kos(c, yol):
    for komut in icerik.komutlara_bol(yol.read_text(encoding="utf-8")):
        s = kos(c, komut)
        if "hata" in s or "derleme" in s:
            raise SystemExit(f"{yol.name}: {s}\n{komut[:400]}")


def fazlalar(k):
    """Şemadaki, Leylek Kargo, personel verisi (ik_) ve kontrol sistemi dışında kalan her şey: (tür, ad)."""
    k.execute("""
          SELECT object_type, object_name FROM user_objects
          WHERE object_type IN ('TABLE','VIEW','MATERIALIZED VIEW','SEQUENCE','PROCEDURE','FUNCTION','PACKAGE','TRIGGER','TYPE','SYNONYM','DOMAIN','JOB','SCHEDULE','PROGRAM','PROPERTY GRAPH','CLUSTER')
          AND NOT REGEXP_LIKE(object_name, '^(KONTROL|IK_|ILERLEME$|SYS_|BIN\\$|ISEQ\\$|MLOG|RUPD|ORA\\$|AQ\\$)')
          AND object_name NOT IN ('SUBE','CALISAN','MUSTERI','TARIFE','GONDERI','HAREKET','ODEME','SIKAYET')
          ORDER BY DECODE(object_type,'JOB',0,'PROPERTY GRAPH',0,'MATERIALIZED VIEW',1,'VIEW',2,'TRIGGER',3,'TABLE',4,'CLUSTER',6,5)""")
    return k.fetchall()


def temizle(c):
    """Bölümün bıraktığı her şeyi siler (Leylek Kargo, personel verisi ve kontrol sistemi dışında)."""
    with c.cursor() as k:
        # Assertion ve kuyruk DROP TABLE ile silinmez, önce onlar (yoksa ya da eski sürümse geç)
        for sorgu, sil in (("SELECT assertion_name FROM user_assertions", 'DROP ASSERTION "{}"'),
                           ("SELECT name FROM user_queues WHERE queue_type LIKE 'NORMAL%'",
                            "BEGIN dbms_aqadm.stop_queue('{0}'); dbms_aqadm.drop_transactional_event_queue('{0}'); END;")):
            try:
                k.execute(sorgu)
                for (ad,) in k.fetchall():
                    k.execute(sil.format(ad))
            except oracledb.Error:
                pass
        for t, ad in fazlalar(k):
            try:
                if t == "JOB":
                    k.execute("BEGIN dbms_scheduler.drop_job(:1, force=>TRUE); END;", [ad])
                elif t in ("SCHEDULE", "PROGRAM"):
                    k.execute(f"BEGIN dbms_scheduler.drop_{t.lower()}(:1, force=>TRUE); END;", [ad])
                else:
                    k.execute(f'DROP {t} "{ad}"' + {"TABLE": " CASCADE CONSTRAINTS PURGE", "TYPE": " FORCE", "DOMAIN": " FORCE", "CLUSTER": " INCLUDING TABLES CASCADE CONSTRAINTS"}.get(t, ""))
            except oracledb.Error:
                pass
        try:  # metin arama ayarları (yalnızca Oracle Text olan kurulumda)
            k.execute("SELECT pre_name FROM ctxsys.ctx_user_preferences")
            for (ad,) in k.fetchall():
                k.execute("BEGIN ctx_ddl.drop_preference(:1); END;", [ad])
        except oracledb.Error:
            pass


def sifirla():
    c = baglan()
    temizle(c)
    dosya_kos(c, KOK / "kaynak" / "1-tablolar.sql")
    dosya_kos(c, KOK / "kaynak" / "2-veri.sql")
    dosya_kos(c, KOK / "kaynak" / "3-kontrol.sql")
    dosya_kos(c, KOK / "kaynak" / "5-personel-tablolar.sql")
    dosya_kos(c, KOK / "kaynak" / "6-personel-veri.sql")
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
        k.execute("SELECT table_name FROM user_tables WHERE table_name LIKE 'IK\\_%' ESCAPE '\\'")
        personel = [t for (t,) in k.fetchall()]
        for t in ["SUBE", "CALISAN", "MUSTERI", "TARIFE", "GONDERI", "HAREKET", "ODEME", "SIKAYET"] + personel:
            k.execute("BEGIN dbms_stats.gather_table_stats(USER, :1); END;", [t])
    c.commit()
    c.close()


IZ = re.compile(r"[ \t]*--@(<?)[ \t]*([^|\n]*?)[ \t]*(?:\|[ \t]*(.*))?$")



def iz_kos(c, blok):
    yeni, notlar, satirlar = [], {}, blok["kod"].split("\n")
    for no, s in enumerate(satirlar):
        m = IZ.search(s)
        if not m:
            yeni.append(s)
            continue
        govde = s[:m.start()]
        ifade = [x.strip() for x in m.group(2).split(",") if x.strip()]
        parca = " || CHR(31) || ".join([f"'{no}'"] + [f"'{x.replace(chr(39), chr(39)*2)}=' || {x}" for x in ifade])
        iz = f"DBMS_OUTPUT.PUT_LINE('@@' || {parca});"
        yeni += [iz, govde] if m.group(1) else [govde, iz]
        notlar[no] = m.group(3) or ""
    s = kos(c, "\n".join(yeni))
    temiz = [IZ.sub("", x) for x in satirlar]
    gercek = kos(c, "\n".join(temiz))
    adimlar, cikti = [], []
    for x in s.get("cikti", []):
        if x.startswith("@@"):
            p = x[2:].split(chr(31))
            adimlar.append(dict(satir=int(p[0]), deger=[q.split("=", 1) for q in p[1:]], cikti=len(cikti), n=notlar[int(p[0])]))
        else:
            cikti.append(x)
    return dict(kod="\n".join(temiz), adimlar=adimlar, cikti=cikti, hata=gercek.get("hata")), s, gercek


def plan_kos(c, blok):
    """Sorguyu ölçerek çalıştırır, gerçek planını satır satır verir."""
    with c.cursor() as k:
        k.execute("ALTER SESSION SET statistics_level = ALL")
        # yoksa ikinci çalıştırma ilkinden öğrenir ve sayfada okuyanın ilk seferde göreceği tahmin çıkmaz
        k.execute('ALTER SESSION SET "_optimizer_use_feedback" = FALSE')
        try:
            k.arraysize = 1000
            for _ in range(2):      # ikinci çalıştırma: bloklar bellekte, ölçüm kararlı
                k.execute(blok["sorgu"])
                n = len(k.fetchall())
                k.execute("SELECT prev_sql_id, prev_child_number FROM v$session WHERE sid = SYS_CONTEXT('USERENV','SID')")
                sid, cocuk = k.fetchone()
            k.execute("""SELECT id, parent_id, depth, operation, options, object_name, cardinality, last_output_rows,
                                last_starts, last_cr_buffer_gets, access_predicates, filter_predicates, partition_start, partition_stop
                         FROM v$sql_plan_statistics_all WHERE sql_id = :1 AND child_number = :2 ORDER BY id""", [sid, cocuk])
            satir = k.fetchall()
            k.execute("SELECT other_xml FROM v$sql_plan WHERE sql_id = :1 AND child_number = :2 AND other_xml IS NOT NULL", [sid, cocuk])
            xml = (k.fetchone() or [""])[0] or ""
        except oracledb.Error as h:
            return dict(hata=hata_metni(h))
        finally:
            k.execute("ALTER SESSION SET statistics_level = TYPICAL")
            k.execute('ALTER SESSION SET "_optimizer_use_feedback" = TRUE')
    # uyarlanabilir planlarda kullanılmayan satırlar gösterilmez
    harita = {}
    for m in re.finditer(r"<row ([^>]*)/>", xml.split("<display_map>")[1].split("</display_map>")[0] if "<display_map>" in xml else ""):
        o = {a: int(v) for a, v in re.findall(r'(\w+)="(\d+)"', m.group(1))}
        harita[o["op"]] = o
    cikti = []
    for (no, ust, der, islem, sec, nesne, tah, ger, kez, blk, eri, sz, pb, ps) in satir:
        o = harita.get(no)
        if o:
            if o.get("skp"):
                continue
            no, ust, der = o["dis"], (o.get("par", 0) if no else None), o["dep"]
        temiz = lambda x: re.sub(r"TO_DATE\(' ([\d-]+) 00:00:00', 'syyyy-mm-dd hh24:mi:ss'\)", r"DATE '\1'", x.replace('"', "")) if x else None
        cikti.append(dict(no=no, ust=ust, d=der, islem=(islem + " " + (sec or "")).strip(), nesne=nesne, tah=tah, ger=ger, kez=kez, blok=blk,
                          erisim=temiz(eri), suzgec=temiz(sz), bol=(f"{pb} - {ps}" if pb and pb != ps else pb)))
    cikti = [x for x in cikti if x["no"] is not None]
    return dict(plan=cikti, satir=n)


def kontrol_sor(c, no):
    with c.cursor() as k:
        k.execute("SELECT durum, aciklama FROM TABLE(kontrol(:1))", [no])
        return k.fetchall()


def kontrol_et(c, no):
    r = kontrol_sor(c, no)
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
    c.commit()
    return r


def cikti_kos(c, nesne):
    return kos(c, f"BEGIN {nesne}; END;")


def derleme_bozuk(c, nesne):
    with c.cursor() as k:
        k.execute("SELECT COUNT(*) FROM user_errors WHERE name = :1 AND attribute = 'ERROR'", [nesne])
        return bool(k.fetchone()[0])


def sure_siniri(c, saniye):
    c.call_timeout = saniye * 1000
