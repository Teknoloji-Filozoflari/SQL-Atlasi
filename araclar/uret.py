#!/usr/bin/env python3
"""icerik/ ve uretim/ klasörlerinden öğrenme sayfasını ve SQL dosyalarını üretir.

Kullanım:  python3 araclar/uret.py
Çıktı:     index.html, kurulum/2-leylek.sql, alistirmalar/bolum-XX.sql
"""
import base64
import html
import json
import re
import sys

import icerik
import cizim

KOK = icerik.KOK
SAYFA = KOK / "araclar" / "sayfa"
PROJE = json.loads((KOK / "proje.json").read_text(encoding="utf-8"))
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
SABIT = {"TRUE", "FALSE", "NULL", "SYSDATE", "SYSTIMESTAMP", "ROWNUM", "USER", "SQLCODE", "SQLERRM"}

BELIRT = re.compile(r"""(?P<y>--[^\n]*|/\*.*?\*/)|(?P<m>n?q'\[.*?\]'|n?q'\{.*?\}'|n?q'\(.*?\)'|n?q'(?P<qq>[^\s\[\{\(<]).*?(?P=qq)'|'(?:[^']|'')*')
|(?P<t>"[^"]*")|(?P<s>\b\d+(?:\.\d+)?\b)|(?P<b>:\w+)|(?P<w>[^\W\d][\w$#]*)|(?P<o>[^\w\s]|\s+|\w+)""", re.S | re.I | re.X)


def belirtecler(kod):
    """(sınıf, metin) çiftleri: a=anahtar, f=fonksiyon, t=tür, m=metin, s=sayı, y=yorum"""
    son = []
    for m in BELIRT.finditer(kod):
        x, g = m.group(0), m.lastgroup
        if g == "qq":
            g = "m"
        c = ""
        if g == "w":
            u = x.upper()
            sonra = kod[m.end():m.end() + 1]
            if u in SABIT:
                c = "s"
            elif u in TURLER and u not in ("DATE", "TIMESTAMP"):
                c = "t"
            elif u in ANAHTAR and not kod[:m.start()].endswith("."):
                c = "a"
            elif sonra == "(":
                c = "f"
        elif g in ("y", "m", "s"):
            c = g
        elif g == "b":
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
# [[12]] "12. bölüm" olur, [[12]]. bölümde "12. bölümde" olur, [[12|başka söz]] yazılan sözü gösterir
BAG = re.compile(r"\[\[(\d+)(?:\|([^\]]+))?\]\](\. bölüm\w*)?")


def bag_adi(e):
    return e.group(2) + (e.group(3) or "") if e.group(2) else e.group(1) + (e.group(3) or ". bölüm")


def satir_ici(m):
    sakla = []

    def koy(x):
        sakla.append(x)
        return f"\x00{len(sakla) - 1}\x00"

    m = re.sub(r"`([^`]+)`", lambda e: koy(f"<code>{k(e.group(1))}</code>"), m)
    m = k(m, quote=False)
    m = BAG.sub(lambda e: koy(f'<a href="#bolum-{e.group(1)}">{bag_adi(e)}</a>'), m)
    m = re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", lambda e: koy(f'<a href="{e.group(2)}" target="_blank" rel="noopener">{e.group(1)}</a>'), m)
    m = re.sub(r"\{(\d+[a-z]*)\+\}", lambda e: koy(f'<span class="surum" title="Oracle {e.group(1)} ve sonrasında var">{e.group(1)}+</span>'), m)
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
            kimlik = f' id="b{no}-{kisalt(m.group(2))}"' if d == 2 else ""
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
    if s["kolon"] == ["PLAN_TABLE_OUTPUT"]:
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
    ch = f'<span class="surum" title="Oracle {surum} ve sonrasında çalışır">{surum}+</span>' if surum else ""
    if etiket:
        ch = f'<span class="nerede">{satir_ici(etiket)}</span>' + ch
        ek += " etiketli"
    return (f'<div class="kod {ek}"><div class="kod-ust">{ch}<button type="button" class="kopya">Kopyala</button></div>'
            f"<pre><code>{k(kod) if duz else renkli(kod)}</code></pre></div>")


def sql_html(blok, r, surum):
    ic = "".join(sonuc_html(s) for s in (r or {}).get("sonuc", []))
    oturum = str(blok["sec"].get("oturum", "2"))
    ust = kod_kutusu(blok["kod"], "", surum, "" if oturum == "2" else ("SYSTEM" if oturum == "yonetici" else oturum.split(":")[0]) + " bağlantısında")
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
        return "CREATE OR REPLACE VIEW cevap AS\nSELECT ...\n;"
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
    cozum = a["cozum"]
    ac = metin_html(a["aciklama"]) if a["aciklama"] else ""
    return (f'<section class="soru" id="soru-{a["no"].replace(".", "-")}" data-soru="{a["no"]}"><h3><span class="soru-no">{a["no"]}</span> {satir_ici(a["baslik"])}</h3>'
            f'{metin_html(a["soru"])}{haz}{kod_kutusu(basla) if basla else ""}{bek}{ip}'
            f'<details><summary>Çözüm</summary>{uygulama_html(a["program"], r.get("program")) if a["program"] else kod_kutusu(cozum)}{ac}</details>'
            f'<div class="soru-alt"><code class="kontrol">SELECT * FROM kontrol(\'{a["no"]}\');</code><button type="button" class="kopya" data-metin="SELECT * FROM kontrol(\'{a["no"]}\');">Kopyala</button>'
            f'<label class="cozdum"><input type="checkbox"> Çözdüm</label></div></section>')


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
            p.append(dict(sahne=sahne_html, iz=iz_html, plan=plan_html)[t](blok, r, f"b{b['no']}-sahne{sahne}"))
        elif t == "cizim":
            p.append(cizim.ciz(blok["baslik"], blok["kod"], f"{b['no']}-{blok['sira']}"))
        elif t == "tahmin":
            p.append(tahmin_html(blok))
        elif t == "alistirma":
            if ilk_soru:
                p.append(f'<h2 id="b{b["no"]}-alistirmalar">Alıştırmalar</h2><p>Soruları DBeaver\'da <code>alistirmalar/bolum-{b["no"]:02d}.sql</code> dosyasını açarak ya da buradan kopyalayarak çözebilirsin.'
                         " Cevabını çalıştırdıktan sonra sorunun altındaki kontrol komutunu çalıştır.</p>")
                ilk_soru = False
            p.append(alistirma_html(b, blok, r))
    return "\n".join(p)


# --------------------------------------------------------------- SQL dosyaları
def tirnak(m):
    return "NULL" if m in (None, "") else "'" + m.replace("'", "''") + "'"


def cozum_deposu(a):
    c = a["cozum"].strip()
    if a["ctur"] == "SORGU":
        return c.rstrip(";").rstrip()
    if a["ctur"] == "CIKTI":
        c = re.sub(r"/\s*$", "", c).rstrip()
        c = re.sub(r"(?is)^\s*CREATE\s+(OR\s+REPLACE\s+)?PROCEDURE\s+\w+\s+(IS|AS)\b", "DECLARE", c)
        return re.sub(r"(?i)\bEND\s+\w+\s*;$", "END;", c)
    return None


def testler(a):
    return re.sub(r"(?<![\w.])(esit|dogru|hata_bekle|say|plan_metni)\s*\(", r"kontrol_motor.\1(", a["test"]) if a["test"] else None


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
    sikayet="sikayet_id=950{n} gonderi_id=1002 konu='Gecikme' acilis=DATE '2026-03-20'")
KISA_ALAN = re.compile(r"(\w+)=((?:(?:DATE|TIMESTAMP) )?'(?:[^']|'')*'|\S+)")


def deneme_komutlari(metin):
    komut, kalan, sayac = [], [], {}
    for satir in metin.splitlines():
        tablo, _, alan = satir.partition(" ")
        if tablo in KISA and "=" in alan:
            n = sayac[tablo] = sayac.get(tablo, 0) + 1
            assert not KISA_ALAN.sub("", alan).strip(), satir
            deger = dict(KISA_ALAN.findall(KISA[tablo].replace("{n}", str(n)))) | dict(KISA_ALAN.findall(alan))
            komut.append(f"INSERT INTO {tablo} ({', '.join(deger)}) VALUES ({', '.join(deger.values())})")
        else:
            kalan.append(satir)
    return komut + [x if icerik.plsql_mi(x) else x.rstrip().rstrip(";") for x in icerik.komutlara_bol("\n".join(kalan))]


def deneme_ekle(soru, metin):
    """kontrol_ek tablosunu dolduran çağrılar: ikinci denemede tablolara geçici eklenecek satırlar."""
    return [f"  ek({tirnak(soru)}, {i}, {tirnak(x)});" for i, x in enumerate(deneme_komutlari(metin), 1)]


def katalog_sql(bolumler):
    """Soru kataloğunu dolduran PL/SQL blokları (deneme satırları, sonra bölüm başına bir tane)."""
    ek_yordam = ["  PROCEDURE ek(p_no VARCHAR2, p_sira NUMBER, p_komut VARCHAR2) IS",
                 "  BEGIN",
                 "    INSERT INTO kontrol_ek VALUES (p_no, p_sira, p_komut);",
                 "  END;"]
    cikti = ["-- Kontrolün ikinci denemede ekleyip geri aldığı satırlar\n" + "\n".join(
        ["DECLARE"] + ek_yordam + ["BEGIN"] + deneme_ekle("*", kaynak("4-deneme.sql")) + ["  COMMIT;", "END;", "/", ""])]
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


def kaynak(ad):
    return (KOK / "kaynak" / ad).read_text(encoding="utf-8").rstrip() + "\n"


def kurulum_yaz(bolumler):
    bas = f"""-- {PROJE['ad']}: Leylek Kargo tabloları, verisi ve kontrol sistemi.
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
    son = "SELECT 'Kurulum tamam: ' || (SELECT COUNT(*) FROM gonderi) || ' gönderi, ' || (SELECT COUNT(*) FROM kontrol_soru) || ' soru hazır.' AS durum FROM dual;\n"
    metin = bas + kaynak("1-tablolar.sql") + "\n" + kaynak("2-veri.sql") + "\n" + kaynak("3-kontrol.sql") + "\n" + katalog_sql(bolumler) + "\n" + son
    (KOK / "kurulum" / "2-leylek.sql").write_text(metin, encoding="utf-8")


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
    p = [f"-- {b['no']}. bölüm: {b['ad']}",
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
        p.append(f"\nSELECT * FROM kontrol('{a['no']}');")
    (KOK / "alistirmalar" / f"bolum-{b['no']:02d}.sql").write_text("\n".join(p) + "\n", encoding="utf-8")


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


def sayfa_yaz(bolumler):
    kisimlar = PROJE["kisimlar"]
    var = {b["no"]: b for b in bolumler}
    harita, menu, govde = [], [], []
    for ki, ks in enumerate(kisimlar):
        satir, msatir = [], []
        for x in ks["konular"]:
            no, ad = x["no"], x["ad"]
            b = var.get(no)
            if b:
                soru = [a["no"] for a in b["bloklar"] if a["tur"] == "alistirma"]
                satir.append(f'<li><a href="#bolum-{no}" data-no="{no}"><span class="no">{no}</span><span>{satir_ici(ad)}</span></a></li>')
                msatir.append(f'<li><a href="#bolum-{no}" data-no="{no}" data-sorular="{" ".join(soru)}"><span class="no">{no}</span><span class="ad">{satir_ici(ad)}<small>{satir_ici(b["ozet"])}</small></span><span class="kac"></span></a></li>')
            else:
                satir.append(f'<li class="yok"><span><span class="no">{no}</span><span>{satir_ici(ad)}</span></span></li>')
                msatir.append(f'<li class="yok"><span><span class="no">{no}</span><span class="ad">{satir_ici(ad)}</span><span class="kac">hazırlanıyor</span></span></li>')
        menu.append(f'<section><h2>{k(ks["ad"])}</h2><ol>{"".join(satir)}</ol></section>')
        harita.append(f'<section class="kisim"><h3>{k(ks["ad"])}</h3><p>{satir_ici(ks["ozet"])}</p><ol>{"".join(msatir)}</ol></section>')
    sirali = [x["no"] for ks in kisimlar for x in ks["konular"] if x["no"] in var]
    for i, no in enumerate(sirali):
        b = var[no]
        yol = KOK / "uretim" / f"bolum-{no:02d}.json"
        uretim = json.loads(yol.read_text(encoding="utf-8")) if yol.exists() else {}
        once = f'<a href="#bolum-{sirali[i-1]}" class="onceki"><small>Önceki</small>{satir_ici(var[sirali[i-1]]["ad"])}</a>' if i else "<span></span>"
        sonra = f'<a href="#bolum-{sirali[i+1]}" class="sonraki"><small>Sıradaki</small>{satir_ici(var[sirali[i+1]]["ad"])}</a>' if i + 1 < len(sirali) else "<span></span>"
        kisim = next(ks["ad"] for ks in kisimlar if any(x["no"] == no for x in ks["konular"]))
        govde.append(f'<article class="bolum" id="bolum-{no}" data-no="{no}" data-ad="{k(b["ad"], True)}" hidden><header><p class="yer"><a href="#ana">Konular</a> / {k(kisim)}</p>'
                     f'<h1>{satir_ici(b["ad"])}</h1><p class="ozet">{satir_ici(b["ozet"])}</p></header>{bolum_html(b, uretim)}<nav class="gec">{once}{sonra}</nav></article>')
    kahraman = ""
    hb = var.get(PROJE.get("vitrin_bolum"))
    if hb:
        blok = next((x for x in hb["bloklar"] if x["tur"] == "sahne"), None)
        yol = KOK / "uretim" / f"bolum-{hb['no']:02d}.json"
        r = json.loads(yol.read_text(encoding="utf-8")) if yol.exists() else {}
        if blok:
            kahraman = sahne_html(blok, r.get(str(blok["sira"])), "vitrin")
    sayi = dict(bolum=len(sirali), soru=sum(1 for b in bolumler for x in b["bloklar"] if x["tur"] == "alistirma"))
    kalip = (SAYFA / "sayfa.html").read_text(encoding="utf-8")
    degisken = dict(AD=k(PROJE["ad"]), ACIKLAMA=k(PROJE["aciklama"], True), YAZI=yazi_tipleri(), STIL=(SAYFA / "stil.css").read_text(encoding="utf-8"),
                    KOD=(SAYFA / "kod.js").read_text(encoding="utf-8"), MENU="\n".join(menu), HARITA="\n".join(harita), BOLUMLER="\n".join(govde),
                    VITRIN=kahraman, SAYI=f"{sayi['bolum']} bölüm ve {sayi['soru']} alıştırma")
    kalip = re.sub(r"\{\{(\w+)\}\}", lambda m: degisken[m.group(1)], kalip)
    (KOK / "index.html").write_text(kalip, encoding="utf-8")
    print(f"index.html {len(kalip.encode()) // 1024} KB, {sayi['bolum']} bölüm, {sayi['soru']} alıştırma")


def benioku_yaz(bolumler):
    """README içindeki bölüm listesini tazeler."""
    yol = KOK / "README.md"
    if not yol.exists():
        return
    proje = json.loads((KOK / "proje.json").read_text(encoding="utf-8"))
    hazir, p = {b["no"] for b in bolumler}, []
    toplam = sum(len(k["konular"]) for k in proje["kisimlar"])
    if len(hazir) < toplam:
        p.append(f"{toplam} bölümün {len(hazir)} tanesi hazır, kalanlar sırayla ekleniyor. Hazır olanların yanında ✅ var.\n")
    p.append("| Kısım | Bölümler |\n|---|---|")
    for k in proje["kisimlar"]:
        p.append(f"| **{k['ad']}** | " + "<br>".join(
            f"{k2['no']}. {k2['ad'].replace('|', '/')}" + (" ✅" if k2["no"] in hazir and len(hazir) < toplam else "") for k2 in k["konular"]) + " |")
    m = yol.read_text(encoding="utf-8")
    yol.write_text(re.sub(r"(<!-- bölümler -->\n).*?(<!-- /bölümler -->)", lambda x: x[1] + "\n".join(p) + "\n" + x[2], m, flags=re.S), encoding="utf-8")


def main():
    bolumler = icerik.hepsi()
    kurulum_yaz(bolumler)
    for b in bolumler:
        alistirma_yaz(b)
    sayfa_yaz(bolumler)
    benioku_yaz(bolumler)


if __name__ == "__main__":
    sys.exit(main())
