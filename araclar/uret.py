#!/usr/bin/env python3
"""icerik/ ve uretim/ klasörlerinden öğrenme sayfasını ve SQL dosyalarını üretir.

Kullanım:  python3 araclar/uret.py
Çıktı:     index.html, README'deki bölüm listeleri ve her veritabanı için kurulum/2-leylek.sql, alistirmalar/bolum-XX.sql
"""
import base64
import html
import json
import re
import sys

import icerik
import cizim
import sema

KOK = icerik.KOK
SAYFA = KOK / "araclar" / "sayfa"
PROJE = icerik.PROJE
k = html.escape

ANAHTAR = set("""
SELECT FROM WHERE AND OR NOT NULL IS IN LIKE BETWEEN EXISTS CASE WHEN THEN ELSE END AS ON USING JOIN LEFT RIGHT FULL OUTER INNER CROSS
NATURAL APPLY LATERAL GROUP BY HAVING ORDER ASC DESC NULLS FIRST LAST FETCH NEXT ROWS ROW ONLY TIES OFFSET PERCENT DISTINCT UNIQUE ALL ANY SOME
UNION INTERSECT MINUS EXCEPT WITH RECURSIVE INSERT INTO VALUES UPDATE SET DELETE MERGE MATCHED CREATE OR REPLACE TABLE VIEW MATERIALIZED
INDEX SEQUENCE SYNONYM DROP ALTER ADD MODIFY RENAME TO TRUNCATE COMMENT COLUMN CONSTRAINT PRIMARY KEY FOREIGN REFERENCES CHECK DEFAULT
CASCADE PURGE GRANT REVOKE COMMIT ROLLBACK SAVEPOINT TRANSACTION OVER PARTITION RANGE GROUPS UNBOUNDED PRECEDING FOLLOWING CURRENT WITHIN
FILTER QUALIFY ROLLUP CUBE GROUPING SETS PIVOT UNPIVOT CONNECT START PRIOR LEVEL NOCYCLE SIBLINGS SEARCH CYCLE DEPTH BREADTH ESCAPE DATE TIMESTAMP
INTERVAL YEAR MONTH DAY HOUR MINUTE SECOND IF BEGIN DECLARE EXCEPTION LOOP WHILE FOR EXIT CONTINUE RETURN RETURNING PROCEDURE FUNCTION
PACKAGE BODY TRIGGER TYPE OBJECT RECORD OF ROWTYPE CURSOR OPEN CLOSE BULK COLLECT FORALL SAVE EXCEPTIONS LIMIT EXECUTE IMMEDIATE RAISE
PRAGMA AUTONOMOUS_TRANSACTION EXCEPTION_INIT PIPELINED PIPE DETERMINISTIC RESULT_CACHE AUTHID CURRENT_USER DEFINER CONSTANT OUT NOCOPY
BEFORE AFTER INSTEAD EACH STATEMENT COMPOUND REFERENCING ELSIF GOTO REVERSE INDICES OTHERS IDENTITY GENERATED ALWAYS CACHE INCREMENT
DOMAIN ANNOTATIONS ENABLE DISABLE NOVALIDATE VALIDATE DEFERRABLE INITIALLY DEFERRED LOCAL GLOBAL ONLINE INVISIBLE VISIBLE HASH LIST
INTERVAL EXPLAIN PLAN USER IDENTIFIED QUOTA TABLESPACE DATAFILE SIZE AUTOEXTEND SESSION SYSTEM LOCK NOWAIT SKIP LOCKED WAIT FLASHBACK VERSIONS SCN
KEEP DENSE_RANK MATCH_RECOGNIZE PATTERN DEFINE MEASURES CLASSIFIER MATCH ONE PER PAST MULTISET SQL_MACRO SCALAR COLUMNS NESTED PATH
CONTENT EVALNAME PASSING POLICY AUDIT NOAUDIT ACCESSIBLE ROLE PROFILE BACKUP DATABASE PLUGGABLE CONTAINER TEMPORARY PRIVATE PRESERVE
REFRESH FAST COMPLETE DEMAND FORCE REPLACE BEFORE COMPRESS LOGGING NOLOGGING PARALLEL STORE UNDER FINAL MEMBER STATIC SELF ORGANIZATION EXTERNAL
LOCATION VECTOR DISTANCE EXACT APPROX APPROXIMATE TARGET ACCURACY PROPERTY GRAPH VERTEX EDGE TABLES SOURCE DESTINATION LABEL PROPERTIES GRAPH_TABLE JSON
DUALITY NOCHECK READ WRITE ISOLATION SERIALIZABLE COMMITTED OLD NEW ASSERTION
""".split())
TURLER = set("NUMBER VARCHAR2 NVARCHAR2 CHAR CLOB BLOB BOOLEAN PLS_INTEGER BINARY_INTEGER INTEGER BINARY_DOUBLE BINARY_FLOAT RAW ROWID XMLTYPE SYS_REFCURSOR LONG BFILE DATE TIMESTAMP FLOAT INT".split())
# Veritabanının kendine ait sözleri
EK_ANAHTAR = dict(postgresql=set("""
ILIKE SIMILAR CONFLICT DO NOTHING LANGUAGE ANALYZE VACUUM SCHEMA EXTENSION RETURNS IMMUTABLE STABLE VOLATILE INHERITS OWNER SHOW RESET
WINDOW EXCLUDE ORDINALITY TABLESAMPLE CONCURRENTLY INCLUDE STORED VIRTUAL AT TIME ZONE COLLATE COPY STDIN LISTEN NOTIFY SHARE REPACK RESPECT IGNORE
RESTRICT TEMP UNLOGGED USAGE PRIVILEGES CALL
""".split()), sqlserver=set("""
TOP GO EXEC PRINT TRAN TRY CATCH THROW RETURNS OUTPUT INSERTED DELETED NOCOUNT XACT_ABORT STATISTICS IO CLUSTERED NONCLUSTERED INCLUDE PERSISTED
AT TIME ZONE COLLATE SCHEMA LOGIN AUTHORIZATION SCHEMABINDING NOEXPAND SNAPSHOT UNCOMMITTED REPEATABLE USE OPENJSON OFF RESEED CHECKIDENT DBCC
MAXRECURSION OPTION PROC AUTO ROOT WITHOUT_ARRAY_WRAPPER INCLUDE_NULL_VALUES WINDOW RESPECT IGNORE MAX_DURATION SPARSE BREAK WAITFOR DELAY
SYSTEM_VERSIONING PERIOD HIDDEN
""".split()), mysql=set("""
LIMIT DUPLICATE AUTO_INCREMENT DELIMITER CALL MODIFY CHANGE COLUMN ENGINE CHARSET CHARACTER COLLATE SHOW DESCRIBE STORED VIRTUAL DIV MOD XOR
REGEXP RLIKE SEPARATOR DAY MONTH YEAR HOUR MINUTE SECOND WEEK QUARTER ANALYZE KEYS SCHEMA WARNINGS PREPARE EXECUTE DEALLOCATE RESTRICT IGNORE
LEAVE ITERATE UNTIL REPEAT SIGNAL SQLSTATE HANDLER CONDITION DIAGNOSTICS CONTINUE SECURITY INVOKER ENFORCED ORDINALITY ESCAPE BINARY RENAME STRAIGHT_JOIN
ALGORITHM INPLACE INSTANT TRANSACTION AUTOCOMMIT CONVERT USE DATABASES STATUS ROW
""".split()))
EK_TUR = dict(postgresql=set("VARCHAR TEXT NUMERIC BIGINT SMALLINT REAL JSONB JSON TIMESTAMPTZ UUID BYTEA REGCLASS BIGSERIAL SERIAL XML DATERANGE RECORD".split()),
              sqlserver=set("NVARCHAR VARCHAR NCHAR DECIMAL NUMERIC BIGINT SMALLINT TINYINT BIT MONEY REAL DATETIME DATETIME2 SMALLDATETIME DATETIMEOFFSET TIME UNIQUEIDENTIFIER VARBINARY XML SYSNAME SQL_VARIANT ROWVERSION".split()) - {"TIME"},
              mysql=set("VARCHAR TEXT LONGTEXT MEDIUMTEXT DECIMAL NUMERIC BIGINT SMALLINT TINYINT MEDIUMINT DATETIME JSON DOUBLE ENUM UNSIGNED SIGNED VARBINARY BINARY".split()))
YONETICI_ADI = dict(sqlserver="sa", mysql="root")
SABIT = {"TRUE", "FALSE", "NULL", "SYSDATE", "SYSTIMESTAMP", "ROWNUM", "USER", "SQLCODE", "SQLERRM"}

BELIRT = re.compile(r"""(?P<y>--[^\n]*|/\*.*?\*/)|(?P<m>n?q'\[.*?\]'|n?q'\{.*?\}'|n?q'\(.*?\)'|n?q'(?P<qq>[^\s\[\{\(<]).*?(?P=qq)'|'(?:[^']|'')*')
|(?P<t>"[^"]*")|(?P<s>\b\d+(?:\.\d+)?\b)|(?P<b>:\w+)|(?P<d>@@?\w+)|(?P<w>[^\W\d][\w$#]*)|(?P<o>[^\w\s]|\s+|\w+)""", re.S | re.I | re.X)


BELIRT_MYSQL = re.compile(BELIRT.pattern.replace("--[^\\n]*|", r"--[^\n]*|\#[^\n]*|", 1).replace('"[^"]*"', '"[^"]*"|`[^`]*`', 1), BELIRT.flags)


def belirtecler(kod):
    """(sınıf, metin) çiftleri: a=anahtar, f=fonksiyon, t=tür, m=metin, s=sayı, y=yorum"""
    son, anahtar, turler = [], ANAHTAR | EK_ANAHTAR.get(icerik.VT["kod"], set()), TURLER | EK_TUR.get(icerik.VT["kod"], set())
    for m in (BELIRT_MYSQL if icerik.mysql_mi() else BELIRT).finditer(kod):
        x, g = m.group(0), m.lastgroup
        if g == "qq":
            g = "m"
        c = ""
        if g == "w":
            u = x.upper()
            sonra = kod[m.end():m.end() + 1]
            if u in SABIT:
                c = "s"
            elif u in turler and u not in ("DATE", "TIMESTAMP"):
                c = "t"
            elif u in anahtar and not kod[:m.start()].endswith("."):
                c = "a"
            elif sonra == "(":
                c = "f"
        elif g in ("y", "m", "s"):
            c = g
        elif g == "b" or g == "d" and (icerik.sqlserver_mi() or icerik.mysql_mi()):
            c = "b"
        son.append((c, x))
    return son


def renkli(kod):
    return "".join(f'<i class="{c}">{k(x)}</i>' if c else k(x) for c, x in belirtecler(kod))


DIL_ANAHTAR = dict(
    cs="using var new string int decimal object bool void foreach for in if else while return try catch null out const true false this class static await async",
    java="import public class static void throws var new try catch for while if else return int long null true false final String",
    py="import from with as for in def return if else try except finally not and or None True False lambda class while print")
DIL_BELIRT = dict(
    c=re.compile(r'(?P<y>//[^\n]*|^#:[^\n]*)|(?P<m>\$?"""(?:.|\n)*?"""|\$?"(?:[^"\\\n]|\\.)*")|(?P<s>\b\d+\b)|(?P<w>[^\W\d]\w*)|(?P<o>[^\w\s]|\s+|\w+)', re.M),
    py=re.compile(r'(?P<y>\#[^\n]*)|(?P<m>f?"""(?:.|\n)*?"""|f?"(?:[^"\\\n]|\\.)*")|(?P<s>\b\d+\b)|(?P<w>[^\W\d]\w*)|(?P<o>[^\w\s]|\s+|\w+)', re.M))


def renkli_dil(kod, uzanti):
    """C#, Java ve Python örneklerini renklendirir."""
    anahtar, p = set(DIL_ANAHTAR[uzanti].split()), []
    for m in DIL_BELIRT["py" if uzanti == "py" else "c"].finditer(kod):
        x, g = m.group(0), m.lastgroup
        c = g if g in ("y", "m", "s") else "a" if g == "w" and x in anahtar else "f" if g == "w" and kod[m.end():m.end() + 1] == "(" else ""
        p.append(f'<i class="{c}">{k(x)}</i>' if c else k(x))
    return "".join(p)


# --------------------------------------------------------------- koliler
def kolileri_bul(sorgu):
    """Parantez içindeki SELECT'lerin (başlangıç, bitiş) aralıkları."""
    yigin, son, i = [], [], 0
    for c, x in belirtecler(sorgu):
        if c not in ("y", "m"):
            if x == "(":
                yigin.append(i)
            elif x == ")" and yigin:
                bas = yigin.pop()
                if re.match(r"\(\s*(--[^\n]*\n\s*)*(SELECT|WITH)\b", sorgu[bas:], re.I):
                    son.append((bas, i + 1))
        i += len(x)
    return sorted(son, key=lambda t: (t[0], -t[1]))


def parca_bul(sorgu, parca):
    m = re.match(r"(.*) #(\d)$", parca, re.S)
    n = 1
    if m:
        parca, n = m.group(1), int(m.group(2))
    i = -1
    for _ in range(n):
        i = sorgu.find(parca, i + 1)
    return (i, i + len(parca)) if i >= 0 else None


def sorgu_ciz(sorgu, adimlar):
    """Sorguyu iç içe koliler halinde çizer. Dönen: (html, her adımın etkin kolisi)"""
    koliler = kolileri_bul(sorgu)
    isikli = [[parca_bul(sorgu, f) for f in a] for a in adimlar]
    isikli = [[x for x in a if x] for a in isikli]
    sinif = []
    for c, x in belirtecler(sorgu):
        sinif += [c] * len(x)

    def adim(i):
        return tuple(n for n, a in enumerate(isikli) if any(b <= i < s for b, s in a))

    def duz(b, s, girinti):
        """[b, s) aralığını satır başı boşlukları 'girinti' kadar kısaltarak yazar."""
        cikti, i, onceki, tampon = [], b, None, ""

        def bosalt():
            nonlocal tampon
            if tampon:
                c, ad = onceki
                ek = (f' class="{c}"' if c else "") + (f' data-a="{" ".join(map(str, ad))}"' if ad else "")
                cikti.append(f"<i{ek}>{k(tampon)}</i>" if ek else k(tampon))
                tampon = ""

        while i < s:
            bas = sorgu[i].isspace() and not sorgu[sorgu.rfind("\n", 0, i) + 1:i].strip()
            imza = (sinif[i], () if sorgu[i] == "\n" or bas else adim(i))
            if imza != onceki:
                bosalt()
                onceki = imza
            tampon += sorgu[i]
            if sorgu[i] == "\n":
                j = i + 1
                while j < s and sorgu[j] == " " and j - i <= girinti:
                    j += 1
                i = j
                continue
            i += 1
        bosalt()
        return f'<span class="duz">{"".join(cikti)}</span>' if cikti else ""

    def sutun(i):
        return i - (sorgu.rfind("\n", 0, i) + 1)

    def ciz(b, s, derinlik, girinti):
        cikti, i = [], b

        def yaz(b, s):
            if cikti and sorgu[b:b + 1] == "\n":      # koliden sonra satır sonu: boş satır açılmasın
                cikti.append("<br>")
                b += 1
                while b < s and sorgu[b] == " " and sutun(b) < girinti:
                    b += 1
            cikti.append(duz(b, s, girinti))
        cocuk = [(n, x) for n, x in enumerate(koliler) if b <= x[0] and x[1] <= s and (x[0], x[1]) != (b, s)
                 and not any(y != x and y != (b, s) and y[0] <= x[0] and x[1] <= y[1] and b <= y[0] and y[1] <= s for y in koliler)]
        while cocuk:
            n, (kb, ks) = cocuk.pop(0)
            yaz(i, kb)
            satir_sonu = sorgu.find("\n", ks)
            satir_sonu = s if satir_sonu < 0 or satir_sonu > s else satir_sonu
            if cocuk and cocuk[0][1][0] < satir_sonu:
                satir_sonu = ks
            sut = sutun(kb)
            ic = ciz(kb, ks, derinlik + 1, sut)
            cikti.append(f'<wbr><span class="sar"><span class="koli d{min(derinlik + 1, 4)}" data-n="{n}">{ic}</span>{duz(ks, satir_sonu, sut)}</span>')
            i = satir_sonu
        yaz(i, s)
        return "".join(cikti)

    etkin = []
    for a in isikli:
        aday = [n for n, (b, s) in enumerate(koliler) if a and all(b <= x and y <= s for x, y in a)]
        etkin.append(max(aday, key=lambda n: koliler[n][0]) if aday else -1)
    return ciz(0, len(sorgu), 0, 0), etkin


# --------------------------------------------------------------- metin
def onek(kod=None):
    """Sayfadaki kimliklerin başı. Oracle'ınki boş: eski bağlantılar ve işaretler aynı kalsın."""
    kod = kod or icerik.VT["kod"]
    return "" if kod == "oracle" else kod + "-"


def soru_anahtari(no):
    """Çözdüm işaretinin adı: Oracle'da 12.1, ötekilerde postgresql:12.1"""
    return no if icerik.oracle_mi() else f"{icerik.VT['kod']}:{no}"


# [[12]] "12. bölüm" olur, [[12]]. bölümde "12. bölümde" olur, [[12|başka söz]] yazılan sözü gösterir,
# [[oracle:23|söz]] başka veritabanının bölümüne gider
BAG = re.compile(r"\[\[(?:(?P<vt>[a-z]+):)?(?P<no>\d+)(?:\|(?P<soz>[^\]]+))?\]\](?P<ek>\. bölüm\w*)?")


def bag_adi(e):
    return e["soz"] + (e["ek"] or "") if e["soz"] else e["no"] + (e["ek"] or ". bölüm")


def satir_ici(m):
    sakla = []

    def koy(x):
        sakla.append(x)
        return f"\x00{len(sakla) - 1}\x00"

    m = re.sub(r"`([^`]+)`", lambda e: koy(f"<code>{k(e.group(1))}</code>"), m)
    m = k(m, quote=False)
    m = BAG.sub(lambda e: koy(f'<a href="#{onek(e["vt"])}bolum-{e["no"]}">{bag_adi(e)}</a>'), m)
    m = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", lambda e: koy(f'<a href="{e.group(2)}" target="_blank" rel="noopener">{e.group(1)}</a>'), m)
    m = re.sub(r"\{(\d+[a-z]*)\+\}", lambda e: koy(f'<span class="surum" title="{icerik.VT["ad"]} {e.group(1)} ve sonrasında var">{e.group(1)}+</span>'), m)
    m = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", m)
    m = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<em>\1</em>", m)
    return re.sub(r"\x00(\d+)\x00", lambda e: sakla[int(e.group(1))], m)


UYARI = {"is": "İş yerinde karşına çıkar", "dikkat": "Dikkat", "bilgi": "Bilmen iyi olur"}


def bolme(h):
    """Tablo hücresinde boşluksuz kısa kod (ORA-01536 gibi) tireden bölünmesin."""
    return re.sub(r"<code>([^\s<]{1,24})</code>", r'<code class="butun">\1</code>', h)


def metin_html(metin, no=None):
    cikti, satirlar, i = [], metin.split("\n"), 0
    while i < len(satirlar):
        s = satirlar[i]
        if not s.strip():
            i += 1
            continue
        if s.startswith("~~~"):    # ~~~ SQL, ~~~py başka dil
            son, kod_dili = satirlar.index("~~~", i + 1), s.strip()[3:]
            kod = chr(10).join(satirlar[i + 1:son])
            cikti.append(f'<pre class="tek"><code>{renkli_dil(kod, kod_dili) if kod_dili else renkli(kod)}</code></pre>')
            i = son + 1
            continue
        m = re.match(r"(#{2,4}) (.*)", s)
        if m:
            d = len(m.group(1))
            kimlik = f' id="{onek()}b{no}-{kisalt(m.group(2))}"' if d == 2 else ""
            cikti.append(f"<h{d}{kimlik}>{satir_ici(m.group(2))}</h{d}>")
            i += 1
        elif s.startswith("> "):
            g = []
            while i < len(satirlar) and satirlar[i].startswith(">"):
                g.append(satirlar[i][1:].removeprefix(" "))
                i += 1
            m = re.match(r"\[!(\w+)\]\s*(.*)", g[0])
            tur, ad = (m.group(1), m.group(2)) if m else ("bilgi", "")
            ic = metin_html("\n".join(g[1:] if m else g))
            cikti.append(f'<aside class="not {tur}"><p class="not-ad">{satir_ici(ad or UYARI[tur])}</p>{ic}</aside>')
        elif s.startswith("|"):
            t = []
            while i < len(satirlar) and satirlar[i].startswith("|"):
                t.append([x.strip().replace("\\|", "|") for x in re.split(r"(?<!\\)\|", satirlar[i].strip().strip("|"))])
                i += 1
            bas, govde = t[0], [r for r in t[1:] if not all(re.fullmatch(r":?-+:?", x) for x in r)]
            cikti.append('<div class="kaydir"><table class="duz"><thead><tr>' + "".join(f"<th>{satir_ici(x)}</th>" for x in bas) + "</tr></thead><tbody>"
                         + "".join("<tr>" + "".join(f"<td>{bolme(satir_ici(x))}</td>" for x in r) + "</tr>" for r in govde) + "</tbody></table></div>")
        elif re.match(r"(- |\d+\. )", s):
            sirali = s[0].isdigit()
            maddeler = []
            while i < len(satirlar) and (re.match(r"(- |\d+\. )", satirlar[i]) or (satirlar[i].startswith("  ") and satirlar[i].strip())):
                m = re.match(r"(?:- |\d+\. )(.*)", satirlar[i])
                if m:
                    maddeler.append(m.group(1))
                else:
                    maddeler[-1] += " " + satirlar[i].strip()
                i += 1
            e = "ol" if sirali else "ul"
            cikti.append(f"<{e}>" + "".join(f"<li>{satir_ici(x)}</li>" for x in maddeler) + f"</{e}>")
        else:
            p = []
            while i < len(satirlar) and satirlar[i].strip() and not re.match(r"(#{2,4} |> |\||- |\d+\. |~~~)", satirlar[i]):
                p.append(satirlar[i].strip())
                i += 1
            cikti.append(f"<p>{satir_ici(' '.join(p))}</p>")
    return "\n".join(cikti)


def kisalt(m):
    m = re.sub(r"[`*{}\[\]]", "", m).replace("İ", "i").replace("I", "ı").lower().translate(str.maketrans("çğıöşüâî", "cgiosuai"))
    return re.sub(r"[^a-z0-9]+", "-", m).strip("-")[:50]


# --------------------------------------------------------------- bloklar
def hucre(v, t):
    if v is None:
        return '<td class="bos">[NULL]</td>'
    v = str(v)
    if len(v) > 400:
        v = v[:400] + " …"
    return f'<td class="{t}">{k(v)}</td>' if t == "s" else f"<td>{k(v)}</td>"


def sonuc_tablo(s):
    if not s.get("kolon"):
        return ""
    if s["kolon"] in (["PLAN_TABLE_OUTPUT"], ["QUERY PLAN"], ["StmtText"]):
        return '<pre class="cikti plan-cikti">' + k("\n".join(r[0] or "" for r in s["satir"]).strip("\n")) + "</pre>"
    g = "".join("<tr>" + "".join(hucre(v, t) for v, t in zip(r, s["tip"])) + "</tr>" for r in s["satir"])
    kalan = s["toplam"] - len(s["satir"])
    alt = f"<p class=\"adet\">{s['toplam']} satırın ilk {len(s['satir'])} tanesi</p>" if kalan > 0 else (
        '<p class="adet">Hiç satır yok</p>' if s["toplam"] == 0 else f"<p class=\"adet\">{s['toplam']} satır</p>")
    return ('<div class="kaydir"><table class="veri"><thead><tr>'
            + "".join(f'<th class="{t}">{k(a)}</th>' for a, t in zip(s["kolon"], s["tip"])) + f"</tr></thead><tbody>{g}</tbody></table></div>{alt}")


def sonuc_html(s):
    p = []
    if s.get("cikti"):
        p.append('<pre class="cikti">' + k("\n".join(s["cikti"])) + "</pre>")
    if s.get("hata"):
        p.append(f'<pre class="hata">{k(s["hata"])}</pre>')
    if s.get("derleme"):
        p.append('<pre class="hata">Derleme hatası\n' + k("\n".join(s["derleme"])) + "</pre>")
    if s.get("kolon"):
        p.append(sonuc_tablo(s))
    if s.get("adet") is not None:
        p.append(f'<p class="adet">{s["adet"]} satır etkilendi</p>')
    return "".join(p)


def kod_kutusu(kod, ek="", surum=None, etiket="", duz=False):
    ch = f'<span class="surum" title="{icerik.VT["ad"]} {surum} ve sonrasında çalışır">{surum}+</span>' if surum else ""
    if etiket:
        ch = f'<span class="nerede">{satir_ici(etiket)}</span>' + ch
        ek += " etiketli"
    return (f'<div class="kod {ek}"><div class="kod-ust">{ch}<button type="button" class="kopya">Kopyala</button></div>'
            f"<pre><code>{k(kod) if duz else renkli(kod)}</code></pre></div>")


def sql_html(blok, r, surum):
    ic = "".join(sonuc_html(s) for s in (r or {}).get("sonuc", []))
    oturum = str(blok["sec"].get("oturum", "2"))
    ust = kod_kutusu(blok["kod"], "", surum, "" if oturum == "2" else (YONETICI_ADI.get(icerik.VT["kod"], "SYSTEM") if oturum == "yonetici" else oturum.split(":")[0]) + " bağlantısında")
    ad = blok["sec"].get("ad")
    bas = f'<p class="kod-ad">{satir_ici(ad)}</p>' if ad else ""
    return f'<div class="calisan">{bas}{ust}{f"<div class=sonuc>{ic}</div>" if ic else ""}</div>'


def komut_html(blok, r):
    ad = blok["sec"].get("ad")
    bas = f'<p class="kod-ad">{satir_ici(ad)}</p>' if ad else ""
    cikti = (r or {}).get("cikti")
    ic = f'<div class="sonuc"><pre class="cikti komut-cikti">{k(chr(10).join(cikti))}</pre></div>' if cikti else ""
    return f'<div class="calisan">{bas}{kod_kutusu(blok["kod"], "", None, "tam kurulumun komut satırında" if blok["sec"].get("kutu") == "tam" else "komut satırında", True)}{ic}</div>'


def uygulama_html(diller, cikti, baslik=""):
    """Aynı programın dillerini sekmelerle gösterir."""
    dugme, panel = [], []
    for i, d in enumerate(diller):
        dugme.append(f'<button type="button" data-dil="{k(d["ad"], True)}" aria-pressed="{"false" if i else "true"}">{k(d["ad"])}</button>')
        ic = (cikti or {}).get(d["ad"])
        ic = f'<div class="sonuc"><pre class="cikti">{k(chr(10).join(ic))}</pre></div>' if ic and ic != [""] else ""
        kod = renkli_dil(d["kod"], d["yol"].rsplit(".", 1)[1])
        panel.append(f'<div data-dil="{k(d["ad"], True)}"{" hidden" if i else ""}><div class="kod etiketli"><div class="kod-ust"><span class="nerede">{k(d["yol"])}</span>'
                     f'<button type="button" class="kopya">Kopyala</button></div><pre><code>{kod}</code></pre></div>{ic}</div>')
    bas = f'<p class="kod-ad">{satir_ici(baslik)}</p>' if baslik else ""
    if len(diller) > 1:
        bas += f'<div class="diller" role="group" aria-label="Programlama dili">{"".join(dugme)}</div>'
    return f'<div class="calisan uygulama">{bas}{"".join(panel)}</div>'


def sahne_html(blok, r, kimlik):
    govde, etkin = sorgu_ciz(blok["sorgu"], [a["isik"] for a in blok["adimlar"]])
    adimlar = []
    for i, a in enumerate(blok["adimlar"]):
        adimlar.append(dict(ad=satir_ici(a["ad"]), anlat=metin_html(a["anlat"]), koli=etkin[i] if a["koli"] is None else a["koli"] - 1, tablo=(r or {}).get("adimlar", [[]] * 99)[i]))
    veri = json.dumps(adimlar, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    ilk = "".join(f"<li>{x['ad']}</li>" for x in adimlar)
    return (f'<figure class="sahne" id="{kimlik}" tabindex="0" aria-label="{k(blok["baslik"], True)}">'
            f'<figcaption>{satir_ici(blok["baslik"])}</figcaption>'
            f'<div class="sahne-ic"><div class="sahne-kod"><button type="button" class="kopya" data-metin="{k(blok["sorgu"] + ";", True)}">Kopyala</button><pre>{govde}</pre></div>'
            f'<div class="sahne-sag"><div class="sahne-adim"></div><div class="sahne-tablo"></div></div></div>'
            f'<div class="sahne-alt"><ol class="noktalar">{ilk}</ol></div>'
            f'<script type="application/json">{veri}</script></figure>')


def iz_html(blok, r, kimlik):
    r = r or dict(kod=blok["kod"], adimlar=[], cikti=[])
    satirlar = renkli(r["kod"]).split("\n")
    # satır sonlarını aşan yorumları kapat
    duzgun, acik = [], ""
    for s in satirlar:
        s = acik + s
        acik = ""
        a, b = s.count("<i"), s.count("</i>")
        if a > b:
            acik = re.findall(r'<i class="\w">', s)[-1]
            s += "</i>"
        duzgun.append(s)
    kod = "".join(f'<li data-s="{i}">{s or " "}</li>' for i, s in enumerate(duzgun))
    adimlar = [dict(a, n=satir_ici(a["n"])) if a.get("n") else a for a in r["adimlar"]]
    veri = json.dumps(dict(adim=adimlar, cikti=r["cikti"], hata=r.get("hata")), ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    baslik = blok["baslik"].replace("--hata", "").strip()
    return (f'<figure class="sahne iz" id="{kimlik}" tabindex="0" aria-label="{k(baslik, True)}"><figcaption>{satir_ici(baslik)}</figcaption>'
            f'<div class="sahne-ic"><div class="sahne-kod"><button type="button" class="kopya" data-metin="{k(r["kod"], True)}">Kopyala</button><ol class="izkod">{kod}</ol></div>'
            '<div class="sahne-sag"><div class="iz-deg"></div><div class="iz-cikti"></div></div></div>'
            f'<div class="sahne-alt"></div><script type="application/json">{veri}</script></figure>')


def bin_ayir(n):
    return "" if n is None else f"{int(n):,}".replace(",", ".")


def plan_html(blok, r, kimlik):
    plan = (r or {}).get("plan", [])
    sira = {no: i + 1 for i, (no, _) in enumerate(blok["adimlar"])}
    g = ""
    for x in plan:
        bol = {"ROW LOCATION": "", "1 - 1048575": "hepsi"}.get(x.get("bol"), x.get("bol"))
        ek = f' <span class="plan-bol">parça {k(bol)}</span>' if bol else ""
        g += (f'<tr data-n="{x["no"]}"><td class="plan-sira">{sira.get(x["no"], "")}</td>'
              f'<td class="plan-islem"><span style="padding-left:{x["d"] * 1.25:g}em">{k(x["islem"])}{" <b>" + k(x["nesne"]) + "</b>" if x["nesne"] else ""}{ek}</span></td>'
              + "".join(f'<td class="s">{bin_ayir(x[a])}</td>' for a in ("tah", "ger", "kez", "blok")) + "</tr>")
    bul = {x["no"]: x for x in plan}
    adimlar = []
    for no, m in blok["adimlar"]:
        x = bul.get(no, {})
        kosul = "".join(f'<p class="plan-kosul">{ad}: <code>{k(re.sub(r"([<>=])$", r"\1 (alt sorgu)", x[a]))}</code></p>' for a, ad in (("erisim", "Aranan"), ("suzgec", "Elenen")) if x.get(a))
        adimlar.append(dict(no=no, ad=k((x.get("islem") or "") + (" " + x["nesne"] if x.get("nesne") else "")), m=metin_html(m) + kosul + (
            f'<p class="plan-sayi">{"Tahmin " + bin_ayir(x["tah"]) + " satır, gerçek" if x["tah"] is not None else "Gerçek"} {bin_ayir(x["ger"])} satır, {bin_ayir(x["kez"])} kez, {bin_ayir(x["blok"])} blok</p>' if x else "")))
    veri = json.dumps(adimlar, ensure_ascii=False, separators=(",", ":")).replace("</", "<\\/")
    bas = "".join(f"<th{c}>{a}</th>" for a, c in (("Sıra", ""), ("İşlem", ""), ("Tahmin", ' class="s"'), ("Gerçek", ' class="s"'), ("Kez", ' class="s"'), ("Blok", ' class="s"')))
    return (f'<figure class="sahne plan" id="{kimlik}" tabindex="0" aria-label="{k(blok["baslik"], True)}"><figcaption>{satir_ici(blok["baslik"])}</figcaption>'
            f'<div class="sahne-kod"><button type="button" class="kopya" data-metin="{k(blok["sorgu"] + ";", True)}">Kopyala</button><pre>{renkli(blok["sorgu"])}</pre></div>'
            f'<div class="plan-ic"><div class="kaydir"><table class="veri"><thead><tr>{bas}</tr></thead><tbody>{g}</tbody></table></div><div class="sahne-adim"></div></div>'
            f'<div class="sahne-alt"><ol class="noktalar"></ol></div><script type="application/json">{veri}</script></figure>')


def tahmin_html(blok):
    s = "".join(f'<li><button type="button" data-d="{int(d)}">{satir_ici(m)}</button></li>' for m, d in blok["secenek"])
    return (f'<div class="tahmin"><p class="tahmin-ad">Çalıştırmadan önce tahmin et</p>{metin_html(blok["soru"])}<ul>{s}</ul>'
            f'<div class="neden" hidden>{metin_html(blok["neden"])}</div></div>')


def baslangic(a):
    if a["baslangic"]:
        return a["baslangic"]
    if a["ctur"] == "SORGU":
        return icerik.cevap_komutu("SELECT ...\n;").replace("cevap  AS", "cevap AS")
    if a["ctur"] == "CIKTI":
        return f"CREATE OR REPLACE PROCEDURE {a['nesne'].lower()} IS\nBEGIN\n  ...\nEND;\n/"
    return ""


def alistirma_html(b, a, r):
    r = r or {}
    bek = ""
    if r.get("sonuc"):
        bek = f'<details class="beklenen"><summary>Beklenen sonuç</summary>{sonuc_tablo(r["sonuc"])}</details>'
    elif r.get("cikti"):
        bek = f'<details class="beklenen"><summary>Beklenen çıktı</summary><pre class="cikti">{k(chr(10).join(r["cikti"]))}</pre></details>'
    ip = "".join(f'<details><summary>{"Bir ipucu daha" if i else "İpucu"}</summary>{metin_html(x)}</details>' for i, x in enumerate(a["ipucu"]))
    haz = f'<p>Önce bunu çalıştır:</p>{kod_kutusu(a["hazirlik"])}' if a["hazirlik"] else ""
    if a["hazirlik"].count("\n") > 9:
        haz = f'<details><summary>Önce bunu çalıştır</summary>{kod_kutusu(a["hazirlik"])}</details>'
    basla = baslangic(a)
    baslangic_html = kod_kutusu(basla, "baslangic") if basla else ""
    cozum = a["cozum"]
    ac = metin_html(a["aciklama"]) if a["aciklama"] else ""
    return (f'<section class="soru" id="{onek()}soru-{a["no"].replace(".", "-")}" data-soru="{soru_anahtari(a["no"])}"><h3><span class="soru-no">{a["no"]}</span> {satir_ici(a["baslik"])}</h3>'
            f'{metin_html(a["soru"])}{haz}{baslangic_html}{bek}{ip}'
            f'<details><summary>Çözüm</summary>{uygulama_html(a["program"], r.get("program")) if a["program"] else kod_kutusu(cozum)}{ac}</details>'
            f'<div class="soru-alt"><code class="kontrol">{icerik.kontrol_komutu(a["no"])}</code><button type="button" class="kopya" data-metin="{icerik.kontrol_komutu(a["no"])}">Kopyala</button>'
            f'<label class="cozdum"><input type="checkbox"> Çözdüm</label></div></section>')


def alistirma_yolu(b):
    return ("" if icerik.oracle_mi() else icerik.VT["klasor"] + "/") + f"alistirmalar/bolum-{b['no']:02d}.sql"


def bolum_html(b, uretim):
    p, sahne = [], 0
    ilk_soru = True
    for blok in b["bloklar"]:
        r = uretim.get(str(blok["sira"]))
        t = blok["tur"]
        if t == "metin":
            p.append(metin_html(blok["metin"], b["no"]))
        elif t == "duz":
            p.append(f'<pre class="tek">{k(blok["kod"])}</pre>')
        elif t == "sql":
            p.append(sql_html(blok, r, blok["sec"].get("surum")))
        elif t == "komut":
            p.append(komut_html(blok, r))
        elif t == "uygulama":
            p.append(uygulama_html(blok["diller"], (r or {}).get("cikti"), blok["baslik"]))
        elif t in ("sahne", "iz", "plan"):
            sahne += 1
            p.append(dict(sahne=sahne_html, iz=iz_html, plan=plan_html)[t](blok, r, f"{onek()}b{b['no']}-sahne{sahne}"))
        elif t == "cizim":
            p.append(cizim.ciz(blok["baslik"], blok["kod"], f"{onek()}{b['no']}-{blok['sira']}"))
        elif t == "tahmin":
            p.append(tahmin_html(blok))
        elif t == "alistirma":
            if ilk_soru:
                p.append(f'<h2 id="{onek()}b{b["no"]}-alistirmalar">Alıştırmalar</h2><p>Soruları DBeaver\'da <code>{alistirma_yolu(b)}</code> dosyasını açarak ya da buradan kopyalayarak çözebilirsin.'
                         " Cevabını çalıştırdıktan sonra sorunun altındaki kontrol komutunu çalıştır.</p>")
                ilk_soru = False
            p.append(alistirma_html(b, blok, r))
    return "\n".join(p)


# --------------------------------------------------------------- SQL dosyaları
def tirnak(m):
    if m and icerik.mysql_mi():      # MySQL'de \\ kaçış işaretidir
        m = m.replace("\\", "\\\\")
    return "NULL" if m in (None, "") else ("N'" if icerik.sqlserver_mi() else "'") + m.replace("'", "''") + "'"


def cozum_deposu(a):
    c = a["cozum"].strip()
    if a["ctur"] == "SORGU":
        return c.rstrip(";").rstrip()
    if a["ctur"] == "CIKTI":
        c = re.sub(r"/\s*$", "", c).rstrip()
        c = re.sub(r"(?is)^\s*CREATE\s+(OR\s+REPLACE\s+)?PROCEDURE\s+\w+\s+(IS|AS)\b", "DECLARE", c)
        return re.sub(r"(?i)\bEND\s+\w+\s*;$", "END;", c)
    return None


def tsql_test(blok):
    """SQL Server'da prosedüre değer olarak alt sorgu verilemez: esit('ad', (SELECT ...), 5) değişkenlerle açılır."""
    son = []
    for komut in icerik.komutlara_bol(blok):
        m = re.match(r"(?s)(esit|dogru|hata_bekle)\s*\((.*)\)$", komut)
        if not m:
            son.append(komut.rstrip(";") + ";")
            continue
        arg, derin, bas = [], 0, 0
        govde = m.group(2) + ","
        for b in re.finditer(r"'(?:[^']|'')*'|[(),]", govde):
            x = b.group(0)
            derin += (x == "(") - (x == ")")
            if x == "," and derin == 0:
                arg.append(govde[bas:b.start()].strip())
                bas = b.end()
        arg[0] = "N" + arg[0]
        if m.group(1) == "esit":
            son.append(f"SET @a = {arg[1]}; SET @b = {arg[2]}; EXEC kontrol_motor.esit {arg[0]}, @a, @b;")
        elif m.group(1) == "dogru":
            son.append(f"SET @d = CASE WHEN {arg[1]} THEN 1 ELSE 0 END; EXEC kontrol_motor.dogru {arg[0]}, @d;")
        else:
            son.append(f"EXEC kontrol_motor.hata_bekle {arg[0]}, N{arg[1]}, {arg[2]};")
    return "\n".join(son)


def testler(a):
    if not a["test"]:
        return None
    if icerik.sqlserver_mi():
        return "\n---\n".join(tsql_test(x) for x in re.split(r"\n---\n", a["test"]))
    if icerik.mysql_mi():       # her blok bir komut dizisi, hepsi birlikte JSON
        return json.dumps([[re.sub(r"^(esit|dogru|hata_bekle)\s*\(", r"CALL kontrol_\1(", y) for y in icerik.komutlara_bol(x)]
                           for x in re.split(r"\n---\n", a["test"])], ensure_ascii=False)
    t = a["test"] if icerik.oracle_mi() else re.sub(r"(?m)^(\s*)(esit|dogru|hata_bekle)\(", r"\1PERFORM \2(", a["test"])
    return re.sub(r"(?<![\w.])(esit|dogru|hata_bekle|say|plan_metni)\s*\(", r"kontrol_motor.\1(", t)


# "ek:" altında "gonderi desi=5 ucret=250" gibi kısa yazılan satırlar: yazılmayan sütunlar buradan gelir, {n} satırın sırasıdır.
KISA = dict(
    sube="sube_id=95{n} ad='Deneme {n}' sehir='Konya' bolge='İç Anadolu' acilis=DATE '2021-06-07'",
    calisan="calisan_id=95{n} ad='Deneme' soyad='Kişi {n}' gorev='Kurye' sube_id=4 yonetici_id=105 maas=51000 ise_giris=DATE '2023-05-08'",
    musteri="musteri_id=95{n} ad='Deneme {n}' tip='BIREYSEL' sehir='Konya' telefon='0533 000 95 0{n}' kayit_tarihi=DATE '2023-05-08'",
    tarife="hizmet='EKONOMIK' desi_alt=0 desi_ust=5 fiyat=60",
    gonderi="gonderi_id=950{n} takip_no='LK2695{n}' gonderen_id=4 alici_ad='Deneme {n}' cikis_sube_id=4 varis_sube_id=6 hizmet='STANDART' "
            "agirlik=10 desi=10 durum='YOLDA' kabul_tarihi=TIMESTAMP '2026-03-20 10:00:00' soz_tarihi=DATE '2026-03-27' ucret=140",
    hareket="hareket_id=950{n} gonderi_id=1001 sube_id=4 islem='AKTARMA' zaman=TIMESTAMP '2026-03-20 10:00:00'",
    odeme="odeme_id=950{n} gonderi_id=1002 yontem='KART' tutar=50 odeme_tarihi=TIMESTAMP '2026-03-20 10:00:00'",
    sikayet="sikayet_id=950{n} gonderi_id=1002 konu='Gecikme' acilis=DATE '2026-03-20'",
    ik_personel="personel_id=95{n} sicil_no='MB-95{n}' ad='Deneme' soyad='Kişi {n}' dogum_tarihi=DATE '1990-05-08' giris=DATE '2020-06-01'",
    ik_atama="atama_id=950{n} personel_id=951 birim_id=211 unvan_id=13 atama_tur_id=1 baslama=DATE '2020-06-01'",
    ik_gorevlendirme="gorevlendirme_id=950{n} personel_id=951 birim_id=23 unvan_id=2 vekalet='E' baslama=DATE '2026-03-02'",
    ik_terfi="personel_id=951 tarih=DATE '2020-06-01' derece=7",
    ik_ogrenim="ogrenim_id=950{n} personel_id=951 okul_id=6 duzey_id=3 bolum='İktisat' mezuniyet_yili=2012",
    ik_izin="izin_id=950{n} personel_id=951 izin_tur_id=1 baslama=DATE '2025-06-02' bitis=DATE '2025-06-06'",
    ik_egitim_kaydi="kayit_id=950{n} personel_id=951 egitim_id=1 tarih=DATE '2025-02-03' puan=80",
    ik_odul="odul_id=950{n} personel_id=951 odul_tur_id=1 tarih=DATE '2024-03-04'",
    ik_ceza="ceza_id=950{n} personel_id=951 ceza_tur_id=2 tarih=DATE '2025-03-03'",
    ik_degerlendirme="personel_id=951 yil=2025 puan=80",
    ik_birim="birim_id=95{n} ad='Deneme {n} Şefliği' ust_birim_id=21 acilis=DATE '2020-06-01'",
    ik_birim_ad="birim_id=951 ad='Deneme Şefliği' baslama=DATE '2020-06-01'")
KISA_ALAN = re.compile(r"(\w+)=((?:(?:DATE|TIMESTAMP) )?'(?:[^']|'')*'|\S+)")


def deneme_komutlari(metin):
    komut, kalan, sayac = [], [], {}
    metin = icerik.yerel(metin)
    for satir in metin.splitlines():
        tablo, _, alan = satir.partition(" ")
        if tablo in KISA and "=" in alan:
            n = sayac[tablo] = sayac.get(tablo, 0) + 1
            assert not KISA_ALAN.sub("", alan).strip(), satir
            deger = dict(KISA_ALAN.findall(KISA[tablo].replace("{n}", str(n)))) | dict(KISA_ALAN.findall(alan))
            komut.append(f"INSERT INTO {tablo} ({', '.join(deger)}) VALUES ({', '.join(deger.values())})")
        else:
            kalan.append(satir)
    komut = [icerik.yerel(x) for x in komut]
    return komut + [x if icerik.plsql_mi(x) else x.rstrip().rstrip(";") for x in icerik.komutlara_bol("\n".join(kalan))]


def deneme_ekle(soru, metin):
    """kontrol_ek tablosunu dolduran çağrılar: ikinci denemede tablolara geçici eklenecek satırlar."""
    return [f"  ek({tirnak(soru)}, {i}, {tirnak(x)});" for i, x in enumerate(deneme_komutlari(metin), 1)]


def katalog_duz(bolumler):
    """Oracle dışındakiler için soru kataloğu: düz INSERT'ler."""
    dogru, yanlis_ = ("1", "0") if icerik.sqlserver_mi() else ("true", "false")

    def ekle(tablo, satirlar):
        return [f"INSERT INTO {tablo} VALUES\n" + ",\n".join("  (" + ", ".join(x) + ")" for x in satirlar) + ";"] if satirlar else []

    def ev(x):
        return dogru if x else yanlis_

    def ekler(no, metin):
        return [(tirnak(no), str(i), tirnak(x)) for i, x in enumerate(deneme_komutlari(metin), 1)]

    p = ["-- Kontrolün ikinci denemede ekleyip geri aldığı satırlar"] + ekle("kontrol_ek", ekler("*", icerik.kaynak("4-deneme.sql")))
    for b in bolumler:
        soru, sart, ek, yanlis = [], [], [], []
        for a in (x for x in b["bloklar"] if x["tur"] == "alistirma"):
            ek_yok, no = a["ek"].strip() == "yok", tirnak(a["no"])
            soru.append((no, str(b["no"]), tirnak(a["baslik"]), tirnak(a["ctur"]), ev(a["sirali"]), tirnak(cozum_deposu(a)), tirnak(a["nesne"]),
                         tirnak(testler(a)), ev(not ek_yok)))
            sart += [(no, str(i), ev(gerekli), tirnak(desen), tirnak(duz_metin(mesaj))) for i, (gerekli, desen, mesaj) in enumerate(a["kosul"], 1)]
            if not ek_yok:
                ek += ekler(a["no"], a["ek"])
            if a["ctur"] == "SORGU":
                yanlis += [(no, str(i), tirnak(y["sql"].rstrip().rstrip(";")), tirnak(duz_metin(y["aciklama"]))) for i, y in enumerate(a["yanlis"], 1)]
        if soru:
            p += [f"\n-- {b['no']}. bölüm"] + ekle("kontrol_soru", soru) + ekle("kontrol_sart", sart) + ekle("kontrol_ek", ek) + ekle("kontrol_yanlis", yanlis)
    return "\n".join(p) + "\n"


def katalog_sql(bolumler):
    return katalog_plsql(bolumler) if icerik.oracle_mi() else katalog_duz(bolumler)


def katalog_plsql(bolumler):
    """Soru kataloğunu dolduran PL/SQL blokları (deneme satırları, sonra bölüm başına bir tane)."""
    ek_yordam = ["  PROCEDURE ek(p_no VARCHAR2, p_sira NUMBER, p_komut VARCHAR2) IS",
                 "  BEGIN",
                 "    INSERT INTO kontrol_ek VALUES (p_no, p_sira, p_komut);",
                 "  END;"]
    cikti = ["-- Kontrolün ikinci denemede ekleyip geri aldığı satırlar\n" + "\n".join(
        ["DECLARE"] + ek_yordam + ["BEGIN"] + deneme_ekle("*", icerik.kaynak("4-deneme.sql")) + ["  COMMIT;", "END;", "/", ""])]
    for b in bolumler:
        sorular = [x for x in b["bloklar"] if x["tur"] == "alistirma"]
        if not sorular:
            continue
        s = ["DECLARE",
             "  PROCEDURE soru(p_no VARCHAR2, p_baslik VARCHAR2, p_tur VARCHAR2, p_sirali VARCHAR2, p_nesne VARCHAR2,",
             "                 p_ek VARCHAR2, p_cozum VARCHAR2, p_test VARCHAR2) IS",
             "  BEGIN",
             f"    INSERT INTO kontrol_soru VALUES (p_no, {b['no']}, p_baslik, p_tur, p_sirali, p_cozum, p_nesne, p_test, p_ek);",
             "  END;",
             "  PROCEDURE yanlis(p_no VARCHAR2, p_sira NUMBER, p_aciklama VARCHAR2, p_sorgu VARCHAR2) IS",
             "  BEGIN",
             "    INSERT INTO kontrol_yanlis VALUES (p_no, p_sira, p_sorgu, p_aciklama);",
             "  END;",
             "  PROCEDURE kosul(p_no VARCHAR2, p_sira NUMBER, p_gerekli VARCHAR2, p_desen VARCHAR2, p_mesaj VARCHAR2) IS",
             "  BEGIN",
             "    INSERT INTO kontrol_sart VALUES (p_no, p_sira, p_gerekli, p_desen, p_mesaj);",
             "  END;",
             *ek_yordam,
             "BEGIN"]
        for a in sorular:
            ek_yok = a["ek"].strip() == "yok"
            s.append(f"  soru('{a['no']}', {tirnak(a['baslik'])}, '{a['ctur']}', '{'E' if a['sirali'] else 'H'}', {tirnak(a['nesne'])}, "
                     f"'{'H' if ek_yok else 'E'}', {tirnak(cozum_deposu(a))}, {tirnak(testler(a))});")
            for i, (gerekli, desen, mesaj) in enumerate(a["kosul"], 1):
                s.append(f"  kosul('{a['no']}', {i}, '{'E' if gerekli else 'H'}', {tirnak(desen)}, {tirnak(duz_metin(mesaj))});")
            if not ek_yok:
                s += deneme_ekle(a["no"], a["ek"])
            if a["ctur"] == "SORGU":
                for i, y in enumerate(a["yanlis"], 1):
                    s.append(f"  yanlis('{a['no']}', {i}, {tirnak(duz_metin(y['aciklama']))}, {tirnak(y['sql'].rstrip().rstrip(';'))});")
        s += ["  COMMIT;", "END;", "/", ""]
        metin = "\n".join(s)
        assert "\n/\n" not in metin[:-3].rstrip("/\n") and "&" not in metin, f"bölüm {b['no']}: katalogda / satırı ya da & var"
        cikti.append(metin)
    return "\n".join(cikti)


def kurulum_yaz(bolumler):
    metin = dict(oracle=oracle_kurulum, postgresql=postgresql_kurulum, sqlserver=sqlserver_kurulum, mysql=mysql_kurulum)[icerik.VT["kod"]](bolumler)
    (icerik.klasor() / "kurulum" / "2-leylek.sql").write_bytes(metin.encode("utf-8"))


def postgresql_kurulum(bolumler):
    bas = f"""-- {PROJE['ad']}: Leylek Kargo tabloları, verisi ve kontrol sistemi (PostgreSQL).
-- Veriyi yüklemek ya da ilk haline döndürmek için:
--   Docker:      docker exec sql-atlasi-postgresql bash /atlas/docker/yukle.sh
--   Docker'sız:  psql -h localhost -U postgres -f postgresql/kurulum/yukle.sql
-- Çözdüğün soruların kaydı silinmez. Yarıda hata çıkarsa hiçbir şey değişmez, her şey tek transaction içinde.
-- Bu dosya araclar/uret.py tarafından üretildi; değişikliği kaynak/, postgresql/kaynak/ ve postgresql/icerik/ klasörlerinde yap.

BEGIN;

"""
    son = "SELECT 'Kurulum tamam: ' || (SELECT COUNT(*) FROM gonderi) || ' gönderi, ' || (SELECT COUNT(*) FROM kontrol_soru) || ' soru hazır.' AS durum;\n"
    veri = re.sub(r"(?m)^COMMIT;\n", "", icerik.kaynak("2-veri.sql"))
    return (bas + icerik.kaynak("1-tablolar.sql") + "\n" + veri + "\n" + icerik.kaynak("3-kontrol.sql") + "\n" + katalog_sql(bolumler)
            + "\nCOMMIT;\n\nANALYZE sube, calisan, musteri, tarife, gonderi, hareket, odeme, sikayet;\n\n" + son)


def mysql_kurulum(bolumler):
    bas = f"""-- {PROJE['ad']}: Leylek Kargo tabloları, verisi ve kontrol sistemi (MySQL).
-- Bunu tek başına çalıştırma. Veriyi yüklemek ya da ilk haline döndürmek için:
--   Docker:      docker exec sql-atlasi-mysql bash /atlas/docker/yukle.sh
--   Docker'sız:  mysql -u root -p --default-character-set=utf8mb4 --commands -e "source mysql/kurulum/yukle.sql"
-- Çözdüğün soruların kaydı silinmez. Yarıda hata çıkarsa düzeltip baştan çalıştır, her seferinde temiz başlar.
-- Bu dosya araclar/uret.py tarafından üretildi; değişikliği kaynak/, mysql/kaynak/ ve mysql/icerik/ klasörlerinde yap.

"""
    son = "SELECT CONCAT('Kurulum tamam: ', (SELECT COUNT(*) FROM gonderi), ' gönderi, ', (SELECT COUNT(*) FROM kontrol_soru), ' soru hazır.') AS durum;\n"
    veri = re.sub(r"(?m)^COMMIT;\n", "", icerik.kaynak("2-veri.sql"))
    return (bas + icerik.kaynak("1-tablolar.sql") + "\nSTART TRANSACTION;\n\n" + veri + "\nCOMMIT;\n\n" + icerik.kaynak("3-kontrol.sql")
            + "\nSTART TRANSACTION;\n\n" + katalog_sql(bolumler) + "\nCOMMIT;\n\n" + son)


def sqlserver_kurulum(bolumler):
    bas = f"""-- {PROJE['ad']}: Leylek Kargo tabloları, verisi ve kontrol sistemi (SQL Server).
-- Bunu tek başına çalıştırma. Veriyi yüklemek ya da ilk haline döndürmek için:
--   Docker:      docker exec sql-atlasi-sqlserver bash /atlas/docker/yukle.sh
--   Docker'sız:  sqlcmd -S localhost -E -C -i sqlserver/kurulum/yukle.sql
-- Çözdüğün soruların kaydı silinmez. Yarıda hata çıkarsa hiçbir şey değişmez, her şey tek transaction içinde.
-- Bu dosya araclar/uret.py tarafından üretildi; değişikliği kaynak/, sqlserver/kaynak/ ve sqlserver/icerik/ klasörlerinde yap.

SET NOCOUNT ON;
SET XACT_ABORT ON;
BEGIN TRANSACTION;
GO

"""
    son = "SELECT CONCAT(N'Kurulum tamam: ', (SELECT COUNT(*) FROM gonderi), N' gönderi, ', (SELECT COUNT(*) FROM kontrol_soru), N' soru hazır.') AS durum;\nGO\n"
    veri = icerik.yerel(re.sub(r"(?m)^COMMIT;\n", "", icerik.kaynak("2-veri.sql")))
    return (bas + icerik.kaynak("1-tablolar.sql") + "GO\n\n" + veri + "GO\n\n" + icerik.kaynak("3-kontrol.sql") + "GO\n\n" + katalog_sql(bolumler)
            + "\nCOMMIT;\nGO\n\n" + son)


def oracle_kurulum(bolumler):
    bas = f"""-- {PROJE['ad']}: Leylek Kargo ve Martı Belediyesi personel tabloları, verileri ve kontrol sistemi.
-- Bunu DBeaver'da Alt+X ile çalıştırma, yarıda kalır. Veriyi yüklemek ya da ilk haline döndürmek için:
--   Docker:      docker exec sql-atlasi bash /atlas/docker/yukle.sh
--   Docker'sız:  sqlplus system@localhost:1521/FREEPDB1 @kurulum/yukle.sql   (önce NLS_LANG, 0. bölümde)
-- Çözdüğün soruların kaydı silinmez.
-- Bu dosya araclar/uret.py tarafından üretildi; değişikliği kaynak/ ve icerik/ klasörlerinde yap.

-- DBeaver'da açıldıysa hiçbir şeyi silmeden dur.
BEGIN
  IF SYS_CONTEXT('USERENV', 'MODULE') LIKE 'DBeaver%' THEN
    RAISE_APPLICATION_ERROR(-20000,
      'Bu dosya DBeaver ile yüklenmez. Stop düğmesine bas, hiçbir şey değişmedi. Komutu 0. bölümde: "Veriyi ilk haline döndürmek".');
  END IF;
END;
/

"""
    son = "SELECT 'Kurulum tamam: ' || (SELECT COUNT(*) FROM gonderi) || ' gönderi, ' || (SELECT COUNT(*) FROM ik_personel) || ' personel, ' || (SELECT COUNT(*) FROM kontrol_soru) || ' soru hazır.' AS durum FROM dual;\n"
    parcalar = "\n".join(icerik.kaynak(x) for x in ("1-tablolar.sql", "2-veri.sql", "5-personel-tablolar.sql", "6-personel-veri.sql", "3-kontrol.sql"))
    # Tablolar yeniden kurulunca izinleri de silinir. Canlı sorgu alanının hesabı varsa izinleri geri ver.
    okuyucu = """DECLARE
  adet NUMBER;
BEGIN
  SELECT COUNT(*) INTO adet FROM all_users WHERE username = 'ATLAS_OKUYUCU';
  IF adet > 0 THEN
    FOR t IN (SELECT table_name FROM user_tables
              WHERE  table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'TARIFE', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET')
              OR     table_name LIKE 'IK\\_%' ESCAPE '\\') LOOP
      EXECUTE IMMEDIATE 'GRANT READ ON ' || t.table_name || ' TO atlas_okuyucu';
    END LOOP;
  END IF;
END;
/

"""
    return bas + parcalar + "\n" + katalog_sql(bolumler) + "\n" + okuyucu + son


def duz_metin(m):
    """İşaretleri atar: `kod`, **kalın**, *eğik*, [ad](adres) ve [[12]] düz yazı olur. Kod içindeki * kalır."""
    def duz(x):
        x = re.sub(r"\[([^\]]+)\]\(https?://[^)]*\)", r"\1", BAG.sub(bag_adi, x))
        x = re.sub(r"\*\*(.+?)\*\*", r"\1", x)
        return re.sub(r"(?<![\w*(])\*(?!\s)(.+?)(?<!\s)\*(?![\w*)])", r"\1", x)
    return "".join(p[1:-1] if p[:1] == "`" and p[-1:] == "`" and len(p) > 1 else duz(p) for p in re.split(r"(`[^`]*`)", m))


def yorum(m, en=100):
    cikti = []
    kodda = False
    for paragraf in m.split("\n"):
        if paragraf.strip() == "~~~":
            kodda = not kodda
            continue
        if kodda:
            cikti.append(("--     " + paragraf).rstrip())
            continue
        paragraf = duz_metin(paragraf)
        satir = ""
        for s in paragraf.split(" "):
            if len(satir) + len(s) + 1 > en:
                cikti.append("-- " + satir)
                satir = ""
            satir = (satir + " " + s) if satir else s
        cikti.append(("-- " + satir).rstrip())
    return "\n".join(cikti)


def alistirma_yaz(b):
    sorular = [x for x in b["bloklar"] if x["tur"] == "alistirma"]
    if not sorular:
        return
    p = [f"-- {'' if icerik.oracle_mi() else icerik.VT['ad'] + ', '}{b['no']}. bölüm: {b['ad']}",
         "-- Komutun içine tıkla, Ctrl+Enter ile çalıştır. Takılırsan sayfadaki ipucuna bak."]
    if b["kutu"] == "tam":
        p.append("-- Bu bölümün soruları tam kurulumda çözülür (port 1522). Nasıl açılacağı bölümün başında.")
    for a in sorular:
        p.append("\n" + "-" * 100)
        p.append(f"-- {a['no']}  {duz_metin(a['baslik'])}\n--")
        p.append(yorum(a["soru"]))
        if a["hazirlik"]:
            p.append("\n-- Önce bunu çalıştır:\n" + a["hazirlik"])
        p.append("\n" + (baslangic(a) or "-- Komutunu buraya yaz:\n"))
        p.append("\n" + icerik.kontrol_komutu(a["no"]))
    (KOK / alistirma_yolu(b)).write_bytes(("\n".join(p) + "\n").encode("utf-8"))


# --------------------------------------------------------------- sayfa
def yazi_tipleri():
    p = []
    for ad, dosya in [("Atkinson Hyperlegible Next", "next"), ("Atkinson Hyperlegible Mono", "mono")]:
        for alt, aralik in [("latin-ext", "U+0100-02BA,U+1E00-1E9F,U+20A0-20C0"),
                            ("latin", "U+0000-00FF,U+0131,U+0152-0153,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+2000-206F,U+20AC,U+2122,U+2190-2193,U+2212,U+2215")]:
            yol = SAYFA / "yazi" / f"{dosya}-{alt}.woff2"
            v = base64.b64encode(yol.read_bytes()).decode()
            p.append(f"@font-face{{font-family:'{ad}';font-weight:200 800;font-display:swap;src:url(data:font/woff2;base64,{v}) format('woff2');unicode-range:{aralik}}}")
    return "\n".join(p)


def uretim_oku(no):
    yol = icerik.klasor() / "uretim" / f"bolum-{no:02d}.json"
    return json.loads(yol.read_text(encoding="utf-8")) if yol.exists() else {}


def yok_html(no):
    """Seçili veritabanında karşılığı olmayan bölümün gövdesi: nedenini söyler, Oracle'daki hâline bağlar."""
    vt, asil = icerik.VT, icerik.VERITABANLARI[0]
    neden = next((y["neden"] for y in vt.get("yok", []) if no in y["bolumler"]), "Bu bölüm hazırlanıyor.")
    return (f'<aside class="not dikkat"><p class="not-ad">Bu bölümün {k(vt["ad"])} hâli yok</p>{metin_html(neden)}'
            f'<p><a href="#{onek(asil["kod"])}bolum-{no}">{k(asil["ad"])} hâlini oku</a>. Oradaki komutlar {k(asil["ad"])} içindir, {k(vt["ad"])}\'{vt["ek"]} çalışmaz.</p></aside>')


def sayfa_parcalari(bolumler, asil):
    """Seçili veritabanının menüsü, haritası, bölümleri. asil: Oracle'ın bölümleri, burada olmayanın adı oradan gelir."""
    vt, kisimlar = icerik.VT, PROJE["kisimlar"]
    on, var = onek(), {b["no"]: b for b in bolumler}
    harita, menu, govde = [], [], []
    for ks in kisimlar:
        satir, msatir = [], []
        for x in ks["konular"]:
            no = x["no"]
            b = var.get(no) or asil[no]
            ad = satir_ici(x["ad"] if icerik.oracle_mi() else b["ad"])
            yok = "" if no in var else ' class="yok"'
            soru = [soru_anahtari(a["no"]) for a in b["bloklar"] if a["tur"] == "alistirma"] if no in var else []
            kac = f"yalnızca {k(icerik.VERITABANLARI[0]['ad'])}" if yok else ""
            satir.append(f'<li{yok}><a href="#{on}bolum-{no}" data-no="{no}"><span class="no">{no}</span><span>{ad}</span></a></li>')
            msatir.append(f'<li{yok}><a href="#{on}bolum-{no}" data-no="{no}" data-sorular="{" ".join(soru)}"><span class="no">{no}</span><span class="ad">{ad}<small>{satir_ici(b["ozet"])}</small></span><span class="kac">{kac}</span></a></li>')
        if any(x["no"] in var for x in ks["konular"]):      # hiç bölümü olmayan kısım menüyü uzatmasın, haritada duruyor
            menu.append(f'<section><h2>{k(ks["ad"])}</h2><ol>{"".join(satir)}</ol></section>')
        ozet = vt.get("kisim_ozet", {}).get(ks["ad"], ks["ozet"])
        harita.append(f'<section class="kisim"><h3>{k(ks["ad"])}</h3><p>{satir_ici(ozet)}</p><ol>{"".join(msatir)}</ol></section>')
    hepsi = [x["no"] for ks in kisimlar for x in ks["konular"]]
    sirali = [no for no in hepsi if no in var]
    for no in hepsi:
        b = var.get(no) or asil[no]
        i = sirali.index(no) if no in var else -1
        once = f'<a href="#{on}bolum-{sirali[i-1]}" class="onceki"><small>Önceki</small>{satir_ici(var[sirali[i-1]]["ad"])}</a>' if i > 0 else "<span></span>"
        sonra = f'<a href="#{on}bolum-{sirali[i+1]}" class="sonraki"><small>Sıradaki</small>{satir_ici(var[sirali[i+1]]["ad"])}</a>' if 0 <= i < len(sirali) - 1 else "<span></span>"
        kisim = next(ks["ad"] for ks in kisimlar if any(x["no"] == no for x in ks["konular"]))
        ic = bolum_html(b, uretim_oku(no)) + f'<nav class="gec">{once}{sonra}</nav>' if no in var else yok_html(no)
        govde.append(f'<article class="bolum" id="{on}bolum-{no}" data-vt="{vt["kod"]}" data-no="{no}" data-ad="{k(b["ad"], True)}" hidden><header><p class="yer"><a href="#ana">Konular</a> / {k(kisim)}</p>'
                     f'<h1>{satir_ici(b["ad"])}</h1><p class="ozet">{satir_ici(b["ozet"])}</p></header>{ic}</article>')
    vitrin, hb = "", var.get(PROJE.get("vitrin_bolum"))
    blok = next((x for x in hb["bloklar"] if x["tur"] == "sahne"), None) if hb else None
    if blok:
        vitrin = sahne_html(blok, uretim_oku(hb["no"]).get(str(blok["sira"])), on + "vitrin")
    sayi = f"{len(sirali)} bölüm ve {sum(1 for b in bolumler for x in b['bloklar'] if x['tur'] == 'alistirma')} alıştırma"
    print(f"{vt['ad']}: {sayi}")
    if len(sirali) < len(hepsi):
        sayi += f". Kalan {len(hepsi) - len(sirali)} bölümün {vt['ad']} hâli yok, yanlarında yazıyor"
    return dict(vt=vt, menu="\n".join(menu), harita=f"<p>{sayi}. Sırayla gidebilir ya da ihtiyacın olan konudan girebilirsin.</p>\n" + "\n".join(harita),
                bolumler="\n".join(govde), vitrin=vitrin, sayi=sayi.split(". ")[0],
                kurulum=f'<a class="dugme ana" href="#{on}bolum-{sirali[0]}">Kurulumla başla</a>')


def sayfa_yaz(parcalar):
    def hepsi(ad, etiket="div"):
        """Her veritabanının parçası kendi kabında. Hangisi görünecek, kod.js karar verir."""
        return "\n".join(f'<{etiket} data-yalniz="{p["vt"]["kod"]}"{" hidden" if i else ""}>{p[ad]}</{etiket}>' for i, p in enumerate(parcalar))

    secenek = "".join(f'<option value="{p["vt"]["kod"]}">{k(p["vt"]["ad"])}</option>' for p in parcalar)
    secim = "".join(f'<button type="button" data-vt="{p["vt"]["kod"]}" aria-pressed="{"false" if i else "true"}"><strong>{k(p["vt"]["ad"])}</strong>'
                    f'<span>{k(p["vt"]["ozet"])}</span><small>{p["sayi"]}. Denendiği sürüm: {k(p["vt"]["surum"])}.</small></button>' for i, p in enumerate(parcalar))
    bicim_dizini = SAYFA / "ucuncu-taraf"
    bicim_kodu = (bicim_dizini / "sql-formatter-15.10.1.min.cjs").read_text(encoding="utf-8")
    bicim_lisans = (bicim_dizini / "sql-formatter.LICENSE").read_text(encoding="utf-8")
    bicim_betik = "/*! sql-formatter 15.10.1\n" + bicim_lisans + "*/\n" + bicim_kodu.split("\n//# sourceMappingURL=")[0]
    if "</script" in bicim_betik.lower():
        raise ValueError("SQL biçimlendirici betiği HTML içinde güvenle gömülemiyor.")
    degisken = dict(BICIM_BETIK=bicim_betik, AD=k(PROJE["ad"]), ACIKLAMA=k(PROJE["aciklama"], True), YAZI=yazi_tipleri(), STIL=(SAYFA / "stil.css").read_text(encoding="utf-8"),
                    KOD=(SAYFA / "kod.js").read_text(encoding="utf-8"),
                    SEMA=json.dumps(sema.veriler(KOK), ensure_ascii=False).replace("<", "\\u003c"),
                    ARACLAR="\n".join((SAYFA / ad).read_text(encoding="utf-8") for ad in ("oracle.js", "lehceler.js", "performans.js", "karsilastirma.js", "mulakat-sorular.js", "mulakat.js", "ilerleme.js", "sema.js", "bicimlendirici.js", "sorgu-adimlari.js", "islem-lab.js", "yordam-lab.js", "sorgu-analizi.js", "canli-oracle.js", "calisma.js")),
                    MENU=hepsi("menu"), HARITA=hepsi("harita"), VITRIN=hepsi("vitrin"),
                    KURULUM=hepsi("kurulum", "span"), VT_SECENEK=secenek, VT_SECIM=secim, BOLUMLER="\n".join(p["bolumler"] for p in parcalar))
    kalip = re.sub(r"\{\{(\w+)\}\}", lambda m: degisken[m.group(1)], (SAYFA / "sayfa.html").read_text(encoding="utf-8"))
    (KOK / "index.html").write_text(kalip, encoding="utf-8")
    print(f"index.html {len(kalip.encode()) // 1024} KB")


def benioku_yaz(hepsi):
    """README içindeki bölüm listelerini tazeler: <!-- bölümler: oracle --> gibi iki işaretin arası."""
    yol = KOK / "README.md"
    if not yol.exists():
        return
    m = yol.read_text(encoding="utf-8")
    for kod, bolumler in hepsi.items():
        var, p = {b["no"]: b["ad"] for b in bolumler}, ["| Kısım | Bölümler |\n|---|---|"]
        for ks in PROJE["kisimlar"]:
            satir = [f"{x['no']}. {duz_metin(x['ad'] if kod == 'oracle' else var[x['no']]).replace('|', '/')}" for x in ks["konular"] if x["no"] in var]
            if satir:
                p.append(f"| **{ks['ad']}** | " + "<br>".join(satir) + " |")
        m = re.sub(rf"(<!-- bölümler: {kod} -->\n).*?(<!-- /bölümler -->)", lambda x: x[1] + "\n".join(p) + "\n" + x[2], m, flags=re.S)
    yol.write_text(m, encoding="utf-8")


def main():
    hepsi, parcalar, asil = {}, [], {}
    for vt in icerik.VERITABANLARI:
        icerik.sec(vt["kod"])
        bolumler = hepsi[vt["kod"]] = icerik.hepsi()
        asil = asil or {b["no"]: b for b in bolumler}
        for ad in ("kurulum", "alistirmalar"):
            (icerik.klasor() / ad).mkdir(exist_ok=True)
        kurulum_yaz(bolumler)
        for b in bolumler:
            alistirma_yaz(b)
        parcalar.append(sayfa_parcalari(bolumler, asil))
    sayfa_yaz(parcalar)
    benioku_yaz(hepsi)


if __name__ == "__main__":
    sys.exit(main())
