#!/usr/bin/env python3
"""Bölümlerdeki sorguları eski bir Oracle'da dener ve orada çalışmayanları listeler.

Kullanım:  python3 araclar/surum.py localhost:1621/XEPDB1 [bölüm no ...]
Kullanıcı: ogren/ogren. Yetkileri kurulum/1-kullanici.sql ile aynı olmalı (eski sürümde DB_DEVELOPER_ROLE yoktur).

Sayfadaki küçük sürüm etiketleri içerikte durur: metinde {23ai+}, sorgu kutusunda ```sql surum=23ai.
Bu araç yalnızca neye bakılacağını söyler. Etiketi Oracle belgesiyle karşılaştırıp sen koyarsın.
"""
import json
import re
import sys

import calistir
import icerik

# tablo, view ya da fonksiyon daha önceki bir blokta oluşmadıysa çıkan hatalar: asıl sebep o blok
ZINCIR = re.compile(r"ORA-00942|ORA-04043|ORA-04063|ORA-02289|ORA-01418|ORA-06512|ORA-06575|PLS-00201|PLS-00905|ORA-04080|ORA-02443|ORA-01917|ORA-01919|ORA-01918")


def kos(c, komut):
    """Çok satırlı VALUES eski sürümde yok: hatayı verir ama satırları tek tek ekler, sonraki sorgular tabloyu dolu bulsun."""
    s = calistir.kos(c, komut, 5)
    m = re.match(r"(?is)\s*(insert\s+into\s+.*?\bvalues)\s*(\(.*)", icerik._yorumsuz_bas(komut))
    if "hata" in s and m:
        derin, tirnak, bas = 0, False, 0
        for i, h in enumerate(m.group(2)):
            if h == "'":
                tirnak = not tirnak
            elif not tirnak and h in "()":
                derin += 1 if h == "(" else -1
                if h == "(" and derin == 1:
                    bas = i
                elif h == ")" and derin == 0:
                    calistir.kos(c, f"{m.group(1)} {m.group(2)[bas:i + 1]}")
    return s


def dene(c, kod):
    son = None
    for komut in icerik.komutlara_bol(kod):
        s = kos(c, komut)
        h = s.get("hata") or (" / ".join(s["derleme"]) if "derleme" in s else None)
        if h and (son is None or ZINCIR.search(son[0])):
            son = (h, komut)
    return son


def bolum(b):
    c = calistir.baglan()
    calistir.temizle(c)
    for ad in ("1-tablolar.sql", "2-veri.sql"):
        for komut in icerik.komutlara_bol((icerik.KOK / "kaynak" / ad).read_text(encoding="utf-8")):
            kos(c, komut)
    c.commit()
    n = calistir.kos(c, "SELECT (SELECT COUNT(*) FROM gonderi), (SELECT COUNT(*) FROM hareket) FROM dual")
    if n.get("satir") != [["60", "281"]]:
        raise SystemExit(f"örnek veri yüklenemedi: {n}")
    cikti = []
    for blok in b["bloklar"]:
        sec = blok.get("sec", {})
        if blok["tur"] == "sql":
            if "goster" in sec or "hata" in sec or "oturum" in sec:
                continue
            h = dene(c, blok["kod"])
        elif blok["tur"] == "sahne":
            h = dene(c, blok["sorgu"])
        elif blok["tur"] == "iz":
            h = dene(c, "\n".join(calistir.IZ.sub("", x) for x in blok["kod"].split("\n")))
        elif blok["tur"] == "plan":
            h = dene(c, blok["sorgu"])
        elif blok["tur"] == "alistirma" and not blok["program"]:
            h = dene(c, blok["hazirlik"]) or dene(c, blok["cozum"])
            if blok["ctur"] == "VERI":
                c.rollback()
            dene(c, blok["temizlik"])
        else:
            continue
        if h:
            cikti.append(dict(yer=f"{b['no']}.{blok['sira']}", tur=blok["tur"], no=blok.get("no"), zincir=bool(ZINCIR.search(h[0])), hata=h[0], komut=h[1]))
    c.close()
    return cikti


if __name__ == "__main__":
    calistir.DSN = sys.argv[1]
    secim = [int(x) for x in sys.argv[2:]]
    for b in icerik.hepsi():
        if secim and b["no"] not in secim:
            continue
        for h in bolum(b):
            print(json.dumps(h, ensure_ascii=False), flush=True)
        print(f"# {b['no']}", file=sys.stderr, flush=True)
