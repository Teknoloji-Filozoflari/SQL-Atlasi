"""SQL Atlası'nın satır başına bir tanım içeren eğitim DDL dosyalarını okur."""
import re


def adlar(metin):
    return [ad.strip().lower() for ad in metin.split(",")]


def oku(yol):
    metin = yol.read_text(encoding="utf-8")
    tablolar, iliskiler = {}, []
    desen = r"^CREATE TABLE (\w+) \(\n(.*?)^\)(?: COMMENT '[^\n]*')?;"
    for tablo, govde in re.findall(desen, metin, re.I | re.M | re.S):
        sutunlar, anahtar = {}, []
        tablo = tablo.lower()
        for satir in govde.splitlines():
            satir = satir.strip().rstrip(",")
            if not satir or satir.startswith("--"):
                continue
            satir = re.sub(r"\bCONSTRAINT\s+\w+\s+", "", satir, flags=re.I)
            if pk := re.fullmatch(r"PRIMARY KEY\s*\(([^)]+)\)", satir, re.I):
                anahtar = adlar(pk[1])
                continue
            if fk := re.fullmatch(r"FOREIGN KEY\s*\(([^)]+)\)\s+(.+)", satir, re.I):
                kaynak, kosullar = adlar(fk[1]), fk[2]
            elif re.match(r"(UNIQUE|CHECK)\b", satir, re.I):
                continue
            else:
                sutun = re.fullmatch(r"(\w+)\s+(\w+(?:\([^)]*\))?)\s*(.*)", satir)
                if not sutun:
                    raise ValueError(f"{yol}: {tablo} tanımı okunamadı: {satir}")
                ad, tur, kosullar = sutun.groups()
                ad = ad.lower()
                sutunlar[ad] = {"ad": ad, "tur": tur.upper(), "zorunlu": "NOT NULL" in kosullar.upper()}
                if "PRIMARY KEY" in kosullar.upper():
                    anahtar.append(ad)
                kaynak = [ad]
            if hedef := re.search(r"\bREFERENCES\s+(\w+)(?:\s*\(([^)]+)\))?", kosullar, re.I):
                iliskiler.append({
                    "kaynak": tablo, "sutunlar": kaynak, "hedef": hedef[1].lower(),
                    "hedefSutunlar": adlar(hedef[2]) if hedef[2] else [],
                })
        for ad in anahtar:
            sutunlar[ad]["zorunlu"] = True
        tablolar[tablo] = {"sutunlar": sutunlar, "anahtar": anahtar}

    if len(tablolar) != len(re.findall(r"^CREATE TABLE\b", metin, re.I | re.M)):
        raise ValueError(f"{yol}: En az bir tablo tanımı okunamadı.")
    for iliski in iliskiler:
        kaynak = tablolar[iliski["kaynak"]]["sutunlar"]
        hedef = tablolar[iliski["hedef"]]
        uzak = iliski["hedefSutunlar"] or hedef["anahtar"]
        yerel = iliski["sutunlar"]
        if not uzak or len(yerel) != len(uzak) or any(ad not in hedef["sutunlar"] for ad in uzak):
            raise ValueError(f"{yol}: Yabancı anahtar eşleşmesi geçersiz: {iliski}")
        iliski["hedefSutunlar"] = uzak
        iliski["istegeBagli"] = any(not kaynak[ad]["zorunlu"] for ad in yerel)
    return {"tablolar": tablolar, "iliskiler": iliskiler}


def veriler(kok):
    sonuc = {}
    for kod in ("oracle", "postgresql", "sqlserver", "mysql"):
        dizin = kok if kod == "oracle" else kok / kod
        sonuc[kod] = {"kargo": oku(dizin / "kaynak/1-tablolar.sql")}
    sonuc["oracle"]["personel"] = oku(kok / "kaynak/5-personel-tablolar.sql")
    return sonuc
