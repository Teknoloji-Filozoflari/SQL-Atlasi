"""icerik/*.md dosyalarını okur ve bölümlere ayırır.

Birden çok veritabanı var: Oracle repo kökünde durur, ötekiler kendi klasöründe (postgresql/icerik, postgresql/uretim ...).
Hangileri olduğu proje.json içindeki "veritabanlari" listesinde yazar. sec("postgresql") o veritabanına geçer.
"""
import json
import re
from pathlib import Path

KOK = Path(__file__).resolve().parent.parent
PROJE = json.loads((KOK / "proje.json").read_text(encoding="utf-8"))
VERITABANLARI = PROJE["veritabanlari"]
VT = VERITABANLARI[0]       # o an işlenen veritabanı


def sec(kod):
    global VT
    VT = next((v for v in VERITABANLARI if v["kod"] == kod), None)
    if VT is None:
        raise SystemExit(f"bilinmeyen veritabanı: {kod}. Olanlar: {', '.join(v['kod'] for v in VERITABANLARI)}")


def klasor():
    return KOK / VT["klasor"]


def oracle_mi():
    return VT["kod"] == "oracle"


def sqlserver_mi():
    return VT["kod"] == "sqlserver"


def mysql_mi():
    return VT["kod"] == "mysql"


def kaynak(ad):
    """kaynak/ altındaki dosya. Veritabanının kendi klasöründe yoksa ortak olan (kökteki) kullanılır."""
    yol = klasor() / "kaynak" / ad
    return (yol if yol.exists() else KOK / "kaynak" / ad).read_text(encoding="utf-8").rstrip() + "\n"


def yerel(sql):
    """Ortak dosyalardaki DATE '2026-03-01' yazılışını o veritabanının anladığı hâle getirir."""
    return re.sub(r"\b(?:DATE|TIMESTAMP) (?=')", "", sql) if sqlserver_mi() else sql


def cevap_komutu(sorgu, sutunlar=""):
    """Bir sorguyu "cevap" adıyla kuran komut. sutunlar: takma adı olmayan sütunlar için "(s0, s1)" listesi."""
    if sqlserver_mi():      # görünüm ORDER BY kabul etmez, bu yüzden prosedür
        return f"CREATE OR ALTER PROCEDURE cevap AS\n{sorgu}"
    return f"CREATE OR REPLACE VIEW cevap {sutunlar} AS\n{sorgu}"


def kontrol_komutu(no):
    if mysql_mi():
        return f"CALL kontrol('{no}');"
    return f"EXEC kontrol '{no}';" if sqlserver_mi() else f"SELECT * FROM kontrol('{no}');"

PLSQL_BAS = re.compile(
    r"^\s*(DECLARE\b|BEGIN\b|<<|CREATE\s+(OR\s+REPLACE\s+)?(IF\s+NOT\s+EXISTS\s+)?((NON)?EDITIONABLE\s+)?"
    r"(PROCEDURE|FUNCTION|PACKAGE|TRIGGER|TYPE|LIBRARY)\b|WITH\s+(FUNCTION|PROCEDURE)\b)", re.I)


def _yorumsuz_bas(metin):
    """Baştaki yorum ve boşlukları atar."""
    while True:
        m = re.match(r"\s*(--[^\n]*(\n|$)|/\*.*?\*/)", metin, re.S)
        if not m:
            return metin.lstrip()
        metin = metin[m.end():]


def _dolarli_bol(metin):
    """PostgreSQL: komutlar ; ile biter, $$ ... $$ arasındaki ; sayılmaz."""
    komutlar, bas = [], 0
    for m in re.finditer(r"--[^\n]*|/\*.*?\*/|'[^']*'|\"[^\"]*\"|(?<!\w)(\$\w*\$).*?\1|;", metin + ";", re.S):
        if m.group(0) == ";":
            k = metin[bas:m.start()].strip()
            if _yorumsuz_bas(k):
                komutlar.append(k)
            bas = m.end()
    return komutlar


# SQL Server: bu sözlerle başlayan parça programdır, içindeki ; komutu bitirmez, GO satırına kadar bütündür
TSQL_BAS = re.compile(r"(DECLARE\b|BEGIN\b(?!\s+TRAN)|IF\b|WHILE\b|SET\s+@)", re.I)
TSQL_KUR = re.compile(r"CREATE\s+(OR\s+ALTER\s+)?(PROC|FUNCTION|TRIGGER)", re.I)
TSQL_SOZ = re.compile(r"--[^\n]*|/\*.*?\*/|'[^']*'|\"[^\"]*\"|\[[^\]]*\]|;", re.S)


def _go_bol(metin):
    """SQL Server: GO satırı toplu işi bitirir. Toplu işin içinde düz komutlar ; ile ayrılır, program parçası bütün kalır."""
    komutlar = []
    for parca in re.split(r"(?im)^[ \t]*GO[ \t]*;?[ \t]*$", metin):
        bas = 0
        while _yorumsuz_bas(parca[bas:]):
            ilk = _yorumsuz_bas(parca[bas:])
            son = next((m for m in TSQL_SOZ.finditer(parca + ";", bas) if m.group(0) == ";"))
            govde = re.sub(r"--[^\n]*|/\*.*?\*/|'[^']*'", " ", parca[bas:son.start()], flags=re.S)
            if TSQL_BAS.match(ilk) or (TSQL_KUR.match(ilk) and re.search(r"(?i)\b(BEGIN|DECLARE|RETURNS)\b|\bSET\s+NOCOUNT", govde)):
                komutlar.append(parca[bas:].strip())
                break
            k = parca[bas:son.start()].strip()
            if _yorumsuz_bas(k):
                komutlar.append(k + (";" if re.match(r"(?is)(WITH\b.*\)\s*)?MERGE\b", _yorumsuz_bas(k)) else ""))   # MERGE sonunda ; ister
            bas = son.end()
    return komutlar


def _delimiter_bol(metin):
    """MySQL: komutlar ; ile biter. DELIMITER // satırından sonra bitiş işareti // olur, DELIMITER ; geri alır."""
    komutlar, bas, isaret = [], 0, ";"
    soz = re.compile(r"(?im)^[ \t]*DELIMITER[ \t]+(?P<d>\S+)[ \t]*$|--[^\n]*|#[^\n]*|/\*.*?\*/|'(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\"|`[^`]*`|//|\$\$|;", re.S)
    for m in soz.finditer(metin + "\n;"):
        if m.group("d") or m.group(0) == isaret or m.end() == len(metin) + 2:
            k = metin[bas:m.start()].strip()
            if _yorumsuz_bas(k):
                komutlar.append(k)
            bas = m.end()
            isaret = m.group("d") or isaret
    return komutlar


def komutlara_bol(metin):
    """SQL metnini tek tek çalıştırılacak komutlara böler."""
    if mysql_mi():
        return _delimiter_bol(metin)
    if not oracle_mi():
        return _go_bol(metin) if sqlserver_mi() else _dolarli_bol(metin)
    komutlar, bas, i, n = [], 0, 0, len(metin)
    plsql = None

    def ekle(son):
        k = metin[bas:son].strip()
        if _yorumsuz_bas(k):
            komutlar.append(k)

    while i < n:
        c = metin[i]
        if plsql is None and not c.isspace() and not metin.startswith(("--", "/*"), i):
            plsql = bool(PLSQL_BAS.match(metin[i:i + 200]))
            # CREATE TYPE x AS OBJECT/TABLE de / ile biter
        if metin.startswith("--", i):
            j = metin.find("\n", i)
            i = n if j < 0 else j
            continue
        if metin.startswith("/*", i):
            j = metin.find("*/", i + 2)
            i = n if j < 0 else j + 2
            continue
        m = re.compile(r"n?q'(.)", re.I | re.S).match(metin, i)
        if m and (i == 0 or not (metin[i - 1].isalnum() or metin[i - 1] == "_")):
            kapa = {"[": "]", "(": ")", "{": "}", "<": ">"}.get(m.group(1), m.group(1)) + "'"
            j = metin.find(kapa, m.end())
            i = n if j < 0 else j + 2
            continue
        if c == "'" or c == '"':
            j = metin.find(c, i + 1)
            i = n if j < 0 else j + 1
            continue
        if c == "/" and re.match(r"/[ \t]*(\n|$)", metin[i:]) and (i == 0 or metin[:i].rstrip(" \t").endswith("\n")):
            ekle(i)
            i += 1
            bas, plsql = i, None
            continue
        if c == ";" and not plsql:
            ekle(i)
            i += 1
            bas, plsql = i, None
            continue
        i += 1
    ekle(n)
    return komutlar


def plsql_mi(komut):
    return oracle_mi() and bool(PLSQL_BAS.match(_yorumsuz_bas(komut)))


def _anahtarlar(satir):
    """'sql satir=5 hata' -> ('sql', {'satir': '5', 'hata': True})"""
    parca = re.findall(r'(\w+)(?:=("[^"]*"|\S+))?', satir)
    return parca[0][0] if parca else "", {k: (v.strip('"') if v else True) for k, v in parca[1:]}


def _sahne(baslik, govde):
    parca = re.split(r"^=== ?", govde, flags=re.M)
    sorgu = parca[0].strip("\n")
    adimlar = []
    for p in parca[1:]:
        satirlar = p.split("\n")
        ad = satirlar[0].strip()
        adim = dict(ad=ad, isik=[], koli=None, anlat="", tablolar=[])
        govde2 = "\n".join(satirlar[1:])
        bolumler = re.split(r"^--- ?", govde2, flags=re.M)
        anlat = []
        for s in bolumler[0].split("\n"):
            if s.startswith("isik:"):
                adim["isik"] += [x.strip() for x in s[5:].split(" || ") if x.strip()]
            elif s.startswith("koli:"):
                adim["koli"] = int(s[5:])
            else:
                anlat.append(s)
        adim["anlat"] = "\n".join(anlat).strip()
        for b in bolumler[1:]:
            ilk, _, sql = b.partition("\n")
            m = re.match(r"(.*?)\s*(\[(.*)\])?\s*$", ilk)
            _, sec = _anahtarlar("x " + (m.group(3) or ""))
            adim["tablolar"].append(dict(ad=m.group(1).strip(), sec=sec, sql=sql.strip().rstrip(";")))
        adimlar.append(adim)
    return dict(tur="sahne", baslik=baslik, sorgu=sorgu.strip().rstrip(";"), adimlar=adimlar)


def _plan(baslik, govde):
    """Sorgu, ===, sonra çalışma sırasıyla 'plan satırı no: anlatım'."""
    sorgu, _, kalan = govde.partition("\n===")
    adimlar = []
    for s in kalan.split("\n")[1:]:
        m = re.match(r"(\d+): (.*)", s)
        if m:
            adimlar.append([int(m.group(1)), m.group(2)])
        elif s.strip():
            adimlar[-1][1] += "\n" + s
    return dict(tur="plan", baslik=baslik, sorgu=sorgu.strip().rstrip(";"), adimlar=adimlar)


def _tahmin(govde):
    soru, secenek, neden, kanit = [], [], [], None
    for s in govde.strip("\n").split("\n"):
        if s.startswith("- ") and not neden:
            secenek.append([s[2:].strip(), False])
        elif s.startswith("* ") and not neden:
            secenek.append([s[2:].strip(), True])
        elif s.startswith("> "):
            neden.append(s[2:])
        elif s.startswith("kanit:"):
            kanit = s[6:].strip().rstrip(";")
        else:
            soru.append(s)
    assert sum(x[1] for x in secenek) == 1, "tahminde tek doğru olmalı: " + govde[:80]
    return dict(tur="tahmin", soru="\n".join(soru).strip(), secenek=secenek, neden="\n".join(neden), kanit=kanit)


def _uygulama(baslik, govde):
    """uygulama bloğu: her satır "Etiket: ornekler/…" biçiminde bir program dosyası gösterir."""
    diller = []
    for s in govde.strip().split("\n"):
        ad, _, yol = s.partition(": ")
        diller.append(dict(ad=ad.strip(), yol=yol.strip(), kod=(KOK / yol.strip()).read_text(encoding="utf-8").rstrip("\n")))
    return dict(tur="uygulama", baslik=baslik, diller=diller)


ALAN = re.compile(r"^(soru|ipucu|sirali|sart|yasak|ek|baslangic|cozum|aciklama|yanlis|dogru|tur|nesne|test|hazirlik|temizlik|program):[ \t]*(.*)$")


def _alistirma(baslik, govde):
    """Alıştırma bloğu. Birden çok kez yazılabilenler: ipucu (ilki yön gösterir, ikincisi kod verir), sart, yasak, yanlis, dogru.

    sart / yasak   desen => mesaj: cevabın metninde bulunmalı / bulunmamalı
    ek             ikinci denemede tablolara geçici eklenecek satırlar (kaynak/4-deneme.sql her soruda eklenir); "yok" ikinci denemeyi kapatır
    yanlis         ilk satır açıklama, altı kod: kontrolün yakalaması gereken cevap
    dogru          ilk satır açıklama, altı kod: başka türlü yazılmış, kontrolün kabul etmesi gereken cevap (sayfada görünmez)
    """
    no, _, ad = baslik.partition(" ")
    a = dict(tur="alistirma", no=no, baslik=ad.strip(), soru="", ipucu=[], sirali=False, kosul=[], ek="", baslangic="",
             cozum="", aciklama="", yanlis=[], dogru=[], ctur="SORGU", nesne=None, test="", hazirlik="", temizlik="", program=None)
    alan, tampon = "soru", []

    def bosalt():
        metin = "\n".join(tampon).strip("\n")
        if alan in ("yanlis", "dogru"):
            ilk, _, kod = metin.partition("\n")
            a[alan].append(dict(aciklama=ilk.strip(), sql=kod.strip()))
        elif alan == "ipucu":
            a["ipucu"].append(metin)
        elif alan == "sirali":
            a["sirali"] = metin.strip().lower().startswith("e")
        elif alan in ("sart", "yasak"):
            d, _, m = metin.partition(" => ")
            assert m, f"{no}: '{alan}' için 'desen => mesaj' yaz"
            a["kosul"].append([alan == "sart", d.strip(), m.strip()])
        elif alan == "tur":
            a["ctur"] = metin.strip().upper()
        elif alan == "nesne":
            a["nesne"] = metin.strip().upper() if oracle_mi() else metin.strip().lower()
        elif alan == "program":   # çözümü SQL değil, bir uygulama olan sorular
            a["program"] = _uygulama("", metin)["diller"]
            a["cozum"] = a["program"][0]["kod"]
        else:
            a[alan] = (a[alan] + "\n" + metin).strip("\n") if a[alan] else metin

    for s in govde.split("\n"):
        m = ALAN.match(s)
        if m:
            bosalt()
            alan, tampon = m.group(1), [m.group(2)] if m.group(2) else ([""] if m.group(1) in ("yanlis", "dogru") else [])
        else:
            tampon.append(s)
    bosalt()
    a["cozum"] = a["cozum"].strip()
    assert a["cozum"], "çözüm yok: " + no
    return a


def bolum_oku(yol):
    metin = yol.read_text(encoding="utf-8")
    m = re.match(r"---\n(.*?)\n---\n", metin, re.S)
    ust = dict(re.findall(r"^(\w+):\s*(.*)$", m.group(1), re.M))
    b = dict(no=int(ust["no"]), ad=ust["ad"], kisim=int(ust["kisim"]), ozet=ust.get("ozet", ""), kutu=ust.get("kutu", ""), dosya=yol.name, bloklar=[])
    kalan = metin[m.end():]
    i = 0
    for f in re.finditer(r"^```([^\n]*)\n(.*?)^```[ \t]*$", kalan, re.S | re.M):
        if kalan[i:f.start()].strip():
            b["bloklar"].append(dict(tur="metin", metin=kalan[i:f.start()].strip("\n")))
        i = f.end()
        ilk, govde = f.group(1).strip(), f.group(2)
        dil, _, kalan_ilk = ilk.partition(" ")
        if dil == "sahne":
            b["bloklar"].append(_sahne(kalan_ilk.strip(), govde))
        elif dil == "iz":
            b["bloklar"].append(dict(tur="iz", baslik=kalan_ilk.strip(), kod=govde.rstrip("\n")))
        elif dil == "cizim":
            b["bloklar"].append(dict(tur="cizim", baslik=kalan_ilk.strip(), kod=govde))
        elif dil == "plan":
            b["bloklar"].append(_plan(kalan_ilk.strip(), govde))
        elif dil == "tahmin":
            b["bloklar"].append(_tahmin(govde))
        elif dil == "alistirma":
            b["bloklar"].append(_alistirma(kalan_ilk.strip(), govde))
        elif dil == "uygulama":
            b["bloklar"].append(_uygulama(kalan_ilk.strip(), govde))
        elif dil in ("sql", "plsql"):
            _, sec = _anahtarlar(ilk)
            b["bloklar"].append(dict(tur="sql", dil=dil, sec=sec, kod=govde.rstrip("\n")))
        elif dil == "komut":
            _, sec = _anahtarlar(ilk)
            b["bloklar"].append(dict(tur="komut", sec=sec, kod=govde.rstrip("\n")))
        elif dil in ("metin", ""):
            b["bloklar"].append(dict(tur="duz", kod=govde.rstrip("\n")))
        else:
            raise ValueError(f"{yol.name}: bilinmeyen blok '{ilk}'")
    if kalan[i:].strip():
        b["bloklar"].append(dict(tur="metin", metin=kalan[i:].strip("\n")))
    for sira, blok in enumerate(b["bloklar"]):
        blok["sira"] = sira
    return b


def hepsi():
    bolumler = [bolum_oku(p) for p in sorted((klasor() / "icerik").glob("[0-9]*.md"))]
    bolumler.sort(key=lambda b: b["no"])
    return bolumler
