#!/usr/bin/env python3
"""İçerikteki her sorguyu gerçek Oracle'da çalıştırır, çıktısını uretim/ altına yazar.

Kullanım:  python3 araclar/calistir.py [--evet] [bölüm no ...]

DİKKAT: her bölümden önce bağlandığı kullanıcının (ogren) bütün tablolarını siler, örnek veriyi yeniden kurar.
Kendi açtığın tablolar ve çözdüğün soruların kaydı da gider. Bu yüzden önce sorar; --evet yazarsan sormaz.
50. ve 53. bölüm veritabanını kapatıp açar.

Bağlantı:  ATLAS_DSN (varsayılan localhost:1521/FREEPDB1), ATLAS_KULLANICI, ATLAS_PAROLA
           ATLAS_OJDBC: ojdbc11.jar dosyasının yolu, 61. bölümdeki Java örnekleri için
           ATLAS_DSN_TAM (varsayılan localhost:1522/FREEPDB1): başında "kutu: tam" yazan bölüm burada çalışır
           ATLAS_YONETICI_PAROLA (SYSTEM parolası, varsayılan atlas): oturum=yonetici blokları için
           ATLAS_KUTU (Docker kutusunun adı, varsayılan sql-atlasi): komut blokları bunun içinde çalışır
           ATLAS_KUTU_TAM (varsayılan sql-atlasi-tam): kutu=tam yazan komut blokları bunun içinde çalışır
Gerekli:   python3 -m pip install oracledb
"""
import datetime
import decimal
import hashlib
import json
import os
import re
import subprocess
import sys

import oracledb

import icerik
import uret

oracledb.defaults.fetch_lobs = False
KOK = icerik.KOK
DSN = os.environ.get("ATLAS_DSN", "localhost:1521/FREEPDB1")
DSN_TAM = os.environ.get("ATLAS_DSN_TAM", "localhost:1522/FREEPDB1")
KUL = os.environ.get("ATLAS_KULLANICI", "ogren")
PAR = os.environ.get("ATLAS_PAROLA", "ogren")
DIL = os.environ.get("ATLAS_NLS", "TURKISH/TURKEY")
NLS = [f"ALTER SESSION SET NLS_LANGUAGE='{DIL.split('/')[0]}'",
       f"ALTER SESSION SET NLS_TERRITORY='{DIL.split('/')[1]}'",
       "ALTER SESSION SET TIME_ZONE='Europe/Istanbul'"]    # Türkiye'deki bir bilgisayarda DBeaver'ın gönderdiği ayar

ASIL_DSN = DSN
hatalar = []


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
    """Şemadaki, Leylek Kargo ve kontrol sistemi dışında kalan her şey: (tür, ad)."""
    k.execute("""
          SELECT object_type, object_name FROM user_objects
          WHERE object_type IN ('TABLE','VIEW','MATERIALIZED VIEW','SEQUENCE','PROCEDURE','FUNCTION','PACKAGE','TRIGGER','TYPE','SYNONYM','DOMAIN','JOB','SCHEDULE','PROGRAM','PROPERTY GRAPH')
          AND NOT REGEXP_LIKE(object_name, '^(KONTROL|ILERLEME$|SYS_|BIN\\$|ISEQ\\$|MLOG|RUPD|ORA\\$|AQ\\$)')
          AND object_name NOT IN ('SUBE','CALISAN','MUSTERI','TARIFE','GONDERI','HAREKET','ODEME','SIKAYET')
          ORDER BY DECODE(object_type,'JOB',0,'PROPERTY GRAPH',0,'MATERIALIZED VIEW',1,'VIEW',2,'TRIGGER',3,'TABLE',4,5)""")
    return k.fetchall()


def temizle(c):
    """Bölümün bıraktığı her şeyi siler (Leylek Kargo ve kontrol sistemi dışında)."""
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
                    k.execute(f'DROP {t} "{ad}"' + {"TABLE": " CASCADE CONSTRAINTS PURGE", "TYPE": " FORCE", "DOMAIN": " FORCE"}.get(t, ""))
            except oracledb.Error:
                pass
        try:  # metin arama ayarları (yalnızca Oracle Text olan kurulumda)
            k.execute("SELECT pre_name FROM ctxsys.ctx_user_preferences")
            for (ad,) in k.fetchall():
                k.execute("BEGIN ctx_ddl.drop_preference(:1); END;", [ad])
        except oracledb.Error:
            pass


def onay_al(dsnler):
    """Silmeden önce neyin gideceğini söyler ve sorar. --evet verilmişse çağrılmaz."""
    for dsn in dsnler:
        c = oracledb.connect(user=KUL, password=PAR, dsn=dsn)
        with c.cursor() as k:
            adlar = [ad for _, ad in fazlalar(k)]
            try:
                k.execute("SELECT COUNT(*) FROM kontrol_gunluk")
                kayit = k.fetchone()[0]
            except oracledb.Error:
                kayit = 0
        c.close()
        print(f"{KUL} kullanıcısının {dsn} adresindeki tabloları silinip yeniden kurulacak.")
        print(f"  Leylek Kargo dışında silinecekler: {', '.join(adlar[:12]) + (f' ve {len(adlar) - 12} nesne daha' if len(adlar) > 12 else '') if adlar else 'yok'}")
        print(f"  Silinecek alıştırma kaydı: {kayit}")
    if not sys.stdin.isatty():
        sys.exit("Soracak kimse yok, bir şey silinmedi. Eminsen komuta --evet ekle.")
    if input("Devam etmek için evet yaz: ").strip().lower() != "evet":
        sys.exit("Vazgeçildi, bir şey silinmedi.")


def sifirla():
    c = baglan()
    temizle(c)
    dosya_kos(c, KOK / "kaynak" / "1-tablolar.sql")
    dosya_kos(c, KOK / "kaynak" / "2-veri.sql")
    dosya_kos(c, KOK / "kaynak" / "3-kontrol.sql")
    with c.cursor() as k:
        k.execute("DELETE FROM kontrol_gunluk")
        for t in ("SUBE", "CALISAN", "MUSTERI", "TARIFE", "GONDERI", "HAREKET", "ODEME", "SIKAYET"):
            k.execute("BEGIN dbms_stats.gather_table_stats(USER, :1); END;", [t])
    c.commit()
    c.close()


def bildir(b, blok, mesaj):
    yer = f"bölüm {b['no']}, blok {blok['sira']} ({blok['tur']})"
    hatalar.append(f"{yer}: {mesaj}")
    print("  HATA", yer, mesaj)


def tablo_topla(s):
    """'_k', '_t', '_b' sütunlarını satır özelliklerine çevirir."""
    ozel = {ad: i for i, ad in enumerate(s["kolon"]) if ad in ("_k", "_t", "_b")}
    kalan = [i for i in range(len(s["kolon"])) if i not in ozel.values()]
    satir = []
    for r in s["satir"]:
        o = {"h": [r[i] for i in kalan]}
        for ad, i in ozel.items():
            if r[i] is not None:
                o[ad[1]] = r[i]
        satir.append(o)
    return dict(kolon=[s["kolon"][i] for i in kalan], tip=[s["tip"][i] for i in kalan], satir=satir, toplam=s["toplam"])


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


def plan_yaz(p):
    return "\n".join(f"      {x['no']:>2} {'  ' * x['d']}{x['islem']} {x['nesne'] or ''}  tah={x['tah']} ger={x['ger']} kez={x['kez']} blok={x['blok']}"
                     f"  {x['erisim'] or ''} | {x['suzgec'] or ''} {x['bol'] or ''}" for x in p)


def kontrol_et(c, no):
    with c.cursor() as k:
        k.execute("SELECT durum, aciklama FROM TABLE(kontrol(:1))", [no])
        r = k.fetchall()
        k.execute("DELETE FROM kontrol_gunluk")
        c.commit()
        return r


def alistirma_kos(c, b, a):
    son = {}
    for komut in icerik.komutlara_bol(a["hazirlik"]):
        s = kos(c, komut)
        if "hata" in s or "derleme" in s:
            bildir(b, a, f"{a['no']} hazırlık: {s}")
    if a["hazirlik"]:
        c.commit()

    def dene(kod, adla=False):
        if a["ctur"] == "SORGU":
            kod, liste = kod.rstrip().rstrip(";"), ""
            if adla:    # takma adı olmayan sütunlar görünüm oluşturmayı engellemesin
                with c.cursor() as k:
                    try:
                        k.execute(kod)
                        liste = "(" + ", ".join(f"s{i}" for i in range(len(k.description))) + ")"
                    except oracledb.Error as h:
                        return dict(hata=hata_metni(h))
            return kos(c, f"CREATE OR REPLACE VIEW cevap {liste} AS\n{kod}")
        s = {}
        for komut in icerik.komutlara_bol(kod):
            s = kos(c, komut)
            if "hata" in s or "derleme" in s:
                return s
        return s

    # ikinci denemenin satırları gerçekten eklenebiliyor mu? (kontrol, eklenemeyen satırı sessizce geçer)
    if a["ctur"] in ("SORGU", "CIKTI") and a["ek"].strip() != "yok":
        for komut in uret.deneme_komutlari(uret.kaynak("4-deneme.sql")) + uret.deneme_komutlari(a["ek"]):
            s = kos(c, komut)
            if "hata" in s:
                bildir(b, a, f"{a['no']} deneme satırı eklenemedi: {s['hata']}\n    {komut}")
        c.rollback()

    # yanlış cevaplar gerçekten yakalanıyor mu?
    for y in a["yanlis"]:
        s = dene(y["sql"], True)
        if a["ctur"] == "SORGU" and "hata" in s:
            bildir(b, a, f"{a['no']} yanlış örnek çalışmadı: {s['hata']}")
            continue
        r = kontrol_et(c, a["no"])
        if a["ctur"] == "SORGU":
            beklenen = uret.duz_metin(y["aciklama"])      # NEDEN satırında ya da sart/yasak mesajında
            if not any(d in ("NEDEN", "SONUÇ DOĞRU, AMA") and m == beklenen for d, m in r):
                bildir(b, a, f"{a['no']} yanlış örnek beklenen açıklamayı vermedi: {r}")
        elif any(d == "DOĞRU" for d, _ in r):
            bildir(b, a, f"{a['no']} yanlış örnek doğru sayıldı")
        c.rollback()
        if a["ctur"] != "SORGU" and a["hazirlik"]:
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                kos(c, komut)
            c.commit()
    for y in a["dogru"]:         # başka türlü yazılmış doğru cevaplar kabul ediliyor mu?
        s = dene(y["sql"], True)
        r = kontrol_et(c, a["no"])
        if "hata" in s or not any(d == "DOĞRU" for d, _ in r):
            bildir(b, a, f"{a['no']} doğru yazım kabul edilmedi ({y['aciklama']}): {s.get('hata') or r}")
        c.rollback()
        if a["ctur"] != "SORGU" and a["hazirlik"]:
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                kos(c, komut)
            c.commit()
    if a["program"]:
        son["program"] = {}
        for d in a["program"]:    # her dildeki çözüm ayrı ayrı denenir
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                kos(c, komut)
            c.commit()
            son["program"] |= uygulama_kos(b, a, [d])
            r = kontrol_et(c, a["no"])
            if not r or r[0][0] != "DOĞRU":
                bildir(b, a, f"{a['no']} {d['yol']} doğru sayılmadı: {r}")
        s = {}
    else:
        s = dene(a["cozum"])
    if "hata" in s or "derleme" in s:
        bildir(b, a, f"{a['no']} çözüm: {s}")
        return son
    r = kontrol_et(c, a["no"])
    if not r or r[0][0] != "DOĞRU":
        bildir(b, a, f"{a['no']} çözüm doğru sayılmadı: {r}")
    if a["ctur"] == "SORGU":
        t = kos(c, a["cozum"].rstrip().rstrip(";"))
        son["sonuc"] = dict(kolon=t["kolon"], tip=t["tip"], toplam=t["toplam"], satir=t["satir"][:8])
        if t["toplam"] == 0:
            bildir(b, a, f"{a['no']} çözüm hiç satır döndürmüyor")
    elif a["ctur"] == "CIKTI":
        t = kos(c, f"BEGIN {a['nesne']}; END;")
        son["cikti"] = t.get("cikti", [])[:60]
    son["mesaj"] = r[0][1] if r else ""
    if a["ctur"] == "VERI":
        c.rollback()
    for komut in icerik.komutlara_bol(a["temizlik"]):
        s = kos(c, komut)
        if "hata" in s:
            bildir(b, a, f"{a['no']} temizlik: {s}")
    return son


def komut_kos(b, blok):
    """komut bloğu: Docker kutusunun içindeki kabukta çalışır, ekrana yazdığı kaydedilir."""
    sec = blok["sec"]
    if "goster" in sec:
        return dict(calismadi=True)
    kutu = os.environ.get("ATLAS_KUTU_TAM", "sql-atlasi-tam") if sec.get("kutu") == "tam" else os.environ.get("ATLAS_KUTU", "sql-atlasi")
    s = subprocess.run(["docker", "exec", "-i", kutu, "bash", "-l"], input=blok["kod"] + "\n",
                       capture_output=True, text=True, timeout=600)
    cikti = [x.expandtabs().rstrip() for x in (s.stdout + s.stderr).split("\n")]
    if s.returncode and "hata" not in sec:
        bildir(b, blok, f"komut {s.returncode} ile bitti:\n" + "\n".join(cikti[-15:]))
    if "atla" in sec:
        cikti = [x for x in cikti if not re.search(sec["atla"], x)]
    while cikti and not cikti[-1]:
        cikti.pop()
    while cikti and not cikti[0]:
        cikti.pop(0)
    n = int(sec.get("satir", 40))
    return dict(cikti=cikti[:n] + (["..."] if len(cikti) > n else []))


def uygulama_kos(b, blok, diller):
    """Örnek programları gerçekten çalıştırır: .cs (dotnet), .java (java ve ojdbc), .py (bu Python)."""
    ortam = {k: v for k, v in os.environ.items() if k != "JAVA_TOOL_OPTIONS"} | dict(LANG="C.UTF-8", DOTNET_NOLOGO="1")
    son = {}
    for d in diller:
        yol = str(KOK / d["yol"])
        komut = dict(cs=["dotnet", "run", yol], java=["java", "-cp", os.environ.get("ATLAS_OJDBC", "ojdbc11.jar"), yol],
                     py=[sys.executable, yol])[yol.rsplit(".", 1)[1]]
        s = subprocess.run(komut, capture_output=True, text=True, timeout=300, env=ortam, cwd=KOK)
        if s.returncode or s.stderr.strip():
            bildir(b, blok, f"{d['yol']}:\n{s.stdout[-600:]}{s.stderr[-900:]}")
        son[d["ad"]] = s.stdout.rstrip().split("\n")
    return son


def blok_kos(b, blok, c, c2):
    """Bir bloğu çalıştırır; sayfada gösterilecek sonucu verir."""
    if blok["tur"] == "sql":
        sec = blok["sec"]
        if "goster" in sec:
            return dict(calismadi=True)
        sonuclar = []
        if "kapat" in sec:
            c2.kapat(sec["kapat"])
        bag = c2(sec["oturum"]) if "oturum" in sec else c
        komutlar = icerik.komutlara_bol(blok["kod"])
        for i, komut in enumerate(komutlar):
            s = kos(bag, komut, int(sec.get("satir", 10)))
            if "hata" in s and "hata" not in sec:
                bildir(b, blok, f"{s['hata']}\n      {komut[:200]}")
            if "derleme" in s and "hata" not in sec:
                bildir(b, blok, f"derleme: {s['derleme']}")
            sonuclar.append(s)
        if "hata" in sec and not any("hata" in s or "derleme" in s for s in sonuclar):
            bildir(b, blok, "hata bekleniyordu, çıkmadı: " + blok["kod"][:100])
        return dict(sonuc=sonuclar)
    if blok["tur"] == "komut":
        return komut_kos(b, blok)
    if blok["tur"] == "uygulama":
        c.commit()
        return dict(cikti=uygulama_kos(b, blok, blok["diller"]))
    if blok["tur"] == "sahne":
        ana = kos(c, blok["sorgu"])
        if "hata" in ana:
            bildir(b, blok, ana["hata"])
            return {}
        adimlar = []
        for a in blok["adimlar"]:
            for f in a["isik"]:
                if uret.parca_bul(blok["sorgu"], f) is None:
                    bildir(b, blok, f"'{f}' sorguda yok")
            tablolar = []
            for t in a["tablolar"]:
                # [once]: ana komut henüz COMMIT edilmediği için ikinci oturum tablonun eski hâlini görür
                s = ana if t["sql"] == "sonuc" else kos(c2() if "once" in t["sec"] else c, t["sql"])
                if "hata" in s:
                    bildir(b, blok, f"{a['ad']} / {t['ad']}: {s['hata']}")
                    continue
                if t["sql"] != "sonuc" and s["toplam"] > 24:
                    print(f"  not: {b['no']} / {a['ad']} / {t['ad']}: {s['toplam']} satır")
                tablolar.append(dict(tablo_topla(s), ad=t["ad"], sec=t["sec"]))
            adimlar.append(tablolar)
        if "adet" in ana:
            c.rollback()
        return dict(adimlar=adimlar)
    if blok["tur"] == "iz":
        s, ham, gercek = iz_kos(c, blok)
        if "hata" in ham or "derleme" in ham:
            if "--hata" not in blok["baslik"]:
                bildir(b, blok, str(ham.get("hata") or ham.get("derleme")))
        if not s["adimlar"]:
            bildir(b, blok, "iz adımı yok")
        return s
    if blok["tur"] == "plan":
        s = plan_kos(c, blok)
        if "hata" in s:
            bildir(b, blok, s["hata"])
            return {}
        if os.environ.get("ATLAS_PLAN") or sorted(x[0] for x in blok["adimlar"]) != sorted(x["no"] for x in s["plan"] if x["no"]):
            print(f"  plan: {blok['baslik']}\n{plan_yaz(s['plan'])}")
        if sorted(x[0] for x in blok["adimlar"]) != sorted(x["no"] for x in s["plan"] if x["no"]):
            bildir(b, blok, "plan adımları anlatımla tutmuyor")
        return s
    if blok["tur"] == "tahmin" and blok["kanit"]:
        s = kos(c, blok["kanit"])
        dogru = next(x[0] for x in blok["secenek"] if x[1])
        deger = s.get("hata") or str(s["satir"][0][0])
        if deger not in dogru and not (s.get("hata") and "hata" in dogru.lower()):
            bildir(b, blok, f"kanıt '{deger}', doğru seçenek '{dogru}'")
        return dict(kanit=deger)
    if blok["tur"] == "alistirma":
        return alistirma_kos(c, b, blok)
    return None


def ozut(blok):
    v = {k: x for k, x in blok.items() if k != "sira"}
    return hashlib.sha1(json.dumps(v, sort_keys=True, ensure_ascii=False).encode()).hexdigest()[:12]


def bolum_kos(b):
    sifirla()
    c, baska = baglan(), {}

    def c2(ad="2"):
        if ad not in baska:
            if ad not in ("2", "yonetici") and ":" not in ad:
                raise ValueError(f"bilinmeyen oturum: {ad}")
            baska[ad] = baglan() if ad == "2" else baglan("system", os.environ.get("ATLAS_YONETICI_PAROLA", "atlas")) if ad == "yonetici" else baglan(*ad.split(":", 1))
        return baska[ad]

    def kapat(kullanicilar):
        # sql kapat=ali,veli: bu kullanıcıların açık bağlantılarını kapatır (DBeaver'da bağlantıyı kapatmanın karşılığı)
        for ad in [x for x in baska if x.split(":")[0] in kullanicilar.split(",")]:
            baska.pop(ad).close()
    c2.kapat = kapat

    def birak():
        for x in [c, *baska.values()]:
            try:
                x.rollback()
                x.close()
            except oracledb.Error:
                pass
        baska.clear()

    with c.cursor() as k:
        for komut in icerik.komutlara_bol(uret.katalog_sql([b])):
            k.execute(komut if not icerik.plsql_mi(komut) else komut)
    c.commit()
    sonuc = {}
    for blok in b["bloklar"]:
        s = blok_kos(b, blok, c, c2)
        if s is not None:
            sonuc[str(blok["sira"])] = dict(s, ozut=ozut(blok))
        if "yeniden" in blok.get("sec", {}):      # veritabanı kapanıp açıldı, eski bağlantılar ölü
            birak()
            c = baglan()
    birak()
    return sonuc


def main():
    global DSN
    asil = DSN
    istenen = {int(x) for x in sys.argv[1:] if x != "--evet"}
    sayac = 0
    bolumler = [b for b in icerik.hepsi() if not istenen or b["no"] in istenen]
    if "--evet" not in sys.argv:
        onay_al(sorted({DSN_TAM if b.get("kutu") == "tam" else asil for b in bolumler}))
    for b in bolumler:
        print(f"{b['no']:>2} {b['ad']}")
        DSN = DSN_TAM if b.get("kutu") == "tam" else asil
        s = bolum_kos(b)
        sayac += len(s)
        yol = KOK / "uretim" / f"bolum-{b['no']:02d}.json"
        yol.write_text(json.dumps(s, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{sayac} blok, {len(hatalar)} hata")
    for h in hatalar:
        print(" -", h)
    return 1 if hatalar else 0


if __name__ == "__main__":
    sys.exit(main())
