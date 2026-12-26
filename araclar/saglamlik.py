#!/usr/bin/env python3
"""Kontrol yanlış cevabı yakalıyor mu? Her çözümü küçük küçük bozar, kontrolden geçenleri listeler.

Kullanım:  python3 araclar/saglamlik.py [--vt=postgresql] [--evet] [bölüm ya da soru no ...]     örnek: saglamlik.py 3 11.2
Bağlantı ayarları calistir.py ile aynı. Bağlandığı kullanıcının tablolarını siler ve yeniden kurar, bu yüzden önce sorar.
--evet yazarsan sormaz.

Bir bozma kontrolden geçtiyse ya soru gerçekten ikisini de kabul ediyordur ya da veride o farkı
gösteren satır yoktur. İkincisiyse alıştırmaya "ek:" ile bir satır ya da "yanlis:" ile bir örnek ekle.
"dogru:" örneklerinin kabul edildiğini de dener.
"""
import datetime
import re
import sys

import calistir
import icerik
import uret

SAYI = re.compile(r"\d+(\.\d+)?$")


def parcala(kod):
    return list(uret.belirtecler(kod))


def birlestir(p):
    return "".join(x for _, x in p)


def kosul_parcalari(p):
    """Aynı parantezin içindeki AND/OR ile ayrılmış koşulların (başlangıç, bitiş, bağlaç yeri) aralıkları."""
    BAS, SON = {"WHERE", "ON", "HAVING", "QUALIFY", "WHEN", "IF", "ELSIF"}, {"GROUP", "ORDER", "HAVING", "UNION", "INTERSECT", "MINUS", "EXCEPT",
        "JOIN", "LEFT", "RIGHT", "FULL", "CROSS", "INNER", "THEN", "LOOP", "CONNECT", "START", "FETCH", "WHERE", "WINDOW", "QUALIFY", "RETURNING", "MODEL"}
    son = []
    for i, (c, x) in enumerate(p):
        if c == "a" and x.upper() in BAS:
            der, j, bas, bag, arada = 0, i + 1, i + 1, None, False
            parcalar = []
            while j < len(p):
                c2, y = p[j]
                u = y.upper()
                if y == "(":
                    der += 1
                elif y == ")":
                    der -= 1
                    if der < 0:
                        break
                elif der == 0 and c2 == "a" and u == "BETWEEN":
                    arada = True
                elif der == 0 and c2 == "a" and u in ("AND", "OR"):
                    if u == "AND" and arada:
                        arada = False
                    else:
                        parcalar.append((bas, j, bag))
                        bas, bag = j + 1, j
                elif der == 0 and (c2 == "a" and u in SON or y == ";"):
                    break
                j += 1
            parcalar.append((bas, j, bag))
            if len(parcalar) > 1:
                son += [(x.upper(), parcalar)]
            elif x.upper() in ("WHERE", "HAVING") :
                son += [(x.upper(), [(i + 1, j, i)])]
    return son


def bozmalar(kod, plsql=False):
    """(ad, bozulmuş kod) çiftleri"""
    p = parcala(kod)
    cikti = []

    def koy(ad, i, yeni, son=None):
        q = p[:i] + ([("", yeni)] if yeni else []) + p[(son if son is not None else i) + 1:]
        cikti.append((ad, birlestir(q)))

    def sonraki(i, adim=1):
        j = i + adim
        while 0 <= j < len(p) and (p[j][1].isspace() or p[j][0] == "y"):
            j += adim
        return j if 0 <= j < len(p) else None

    def u(i):
        return p[i][1].upper() if i is not None else ""

    def satir(i):
        return birlestir(p[:i]).count("\n") + 1

    def kapanis(i):
        der = 0
        for j in range(i, len(p)):
            if p[j][0] not in ("y", "m"):
                der += (p[j][1] == "(") - (p[j][1] == ")")
                if der == 0:
                    return j
        return None

    n = len(p)
    for i, (c, x) in enumerate(p):
        U, s = x.upper(), satir(i)
        if c == "y" or x.isspace():
            continue
        # karşılaştırma işaretleri: belirteç çözücü tek tek karakter verir
        if x in "<>=" and c != "m":
            y = p[i + 1][1] if i + 1 < n else ""
            once = p[i - 1][1] if i else ""
            if once in ("<", ">", "=", ":", "!", "^") or once == "=":
                continue
            if x == ">" and y == "=":
                koy(f"s{s}: >= yerine >", i, ">", i + 1)
            elif x == "<" and y == "=":
                koy(f"s{s}: <= yerine <", i, "<", i + 1)
            elif x == "<" and y == ">":
                koy(f"s{s}: <> yerine =", i, "=", i + 1)
            elif x == "<" and y != "<":
                koy(f"s{s}: < yerine <=", i, "<=")
            elif x == ">" and y != ">":
                koy(f"s{s}: > yerine >=", i, ">=")
        onceki = u(sonraki(i, -1))
        if c == "s" and SAYI.match(x) and not (onceki == "SELECT" or onceki == "THEN" and u(sonraki(i)) == "END"):
            v = float(x) if "." in x else int(x)
            koy(f"s{s}: {x} yerine {v + 1}", i, str(v + 1))
            if v > 0:
                koy(f"s{s}: {x} yerine {v - 1}", i, str(v - 1))
        if c == "m" and i and u(sonraki(i, -1)) in ("DATE", "TIMESTAMP") and re.match(r"'\d{4}-\d\d-\d\d", x):
            for fark, ad in ((1, "bir gün sonrası"), (-1, "bir gün öncesi")):
                tur = u(sonraki(i, -1))
                koy(f"s{s}: {x} {ad}", i, f"{x} {'+' if fark > 0 else '-'} " + ("INTERVAL 1 DAY" if icerik.mysql_mi() else "1" if tur == "DATE" else "INTERVAL '1' DAY"))
        gun = re.fullmatch(r"'(\d{4}-\d\d-\d\d)(.*)'", x) if c == "m" and icerik.sqlserver_mi() else None     # SQL Server: DATE sözü yok
        if gun:
            for fark, ad in ((1, "bir gün sonrası"), (-1, "bir gün öncesi")):
                koy(f"s{s}: {x} {ad}", i, f"'{datetime.date.fromisoformat(gun.group(1)) + datetime.timedelta(fark)}{gun.group(2)}'")
        if U == "BETWEEN" and c == "a":
            der, j = 0, i + 1
            while j < n and not (der == 0 and p[j][0] == "a" and p[j][1].upper() == "AND"):
                der += (p[j][1] == "(") - (p[j][1] == ")")
                j += 1
            b = i                                   # soldaki ifade: satırın son kelimesi (basit)
            j0 = sonraki(i, -1)
            while j0 is not None and j0 > 0 and (p[j0 - 1][1] == "." or p[j0][1] == "."):
                j0 -= 1
            if p[j0][1] != ")" and u(j0) not in ("AND", "WHERE", "NOT"):
                sol = birlestir(p[j0:i]).strip()
                der, e = 0, j + 1
                while e < n:
                    if p[e][1] == "(":
                        der += 1
                    elif p[e][1] == ")":
                        der -= 1
                        if der < 0:
                            break
                    elif der == 0 and (p[e][0] == "a" and p[e][1].upper() in ("AND", "OR", "THEN", "GROUP", "ORDER", "LOOP", "FETCH", "HAVING", "UNION") or p[e][1] in (";", ",")):
                        break
                    e += 1
                alt, ust = birlestir(p[i + 1:j]).strip(), birlestir(p[j + 1:e]).strip()
                cikti.append((f"s{s}: BETWEEN alt sınır dışarıda", birlestir(p[:j0]) + f"{sol} > {alt} AND {sol} <= {ust} " + birlestir(p[e:])))
                cikti.append((f"s{s}: BETWEEN üst sınır dışarıda", birlestir(p[:j0]) + f"{sol} >= {alt} AND {sol} < {ust} " + birlestir(p[e:])))
        if U == "DESC" and c == "a":
            koy(f"s{s}: DESC yok", i, "")
        if U == "NULLS" and c == "a":
            koy(f"s{s}: NULLS {u(sonraki(i))} yok", i, "", sonraki(i))
        if U == "JOIN" and c == "a":
            o = sonraki(i, -1)
            if u(o) == "OUTER":
                o = sonraki(o, -1)
            if u(o) in ("LEFT", "RIGHT", "FULL"):
                koy(f"s{s}: {u(o)} JOIN yerine JOIN", o, "JOIN", i)
            elif u(o) not in ("CROSS", "NATURAL", "INNER"):
                koy(f"s{s}: JOIN yerine LEFT JOIN", i, "LEFT JOIN")
                koy(f"s{s}: JOIN yerine RIGHT JOIN", i, "RIGHT JOIN")
        if U == "DISTINCT":
            koy(f"s{s}: DISTINCT yok", i, "")
        if U == "ALL" and u(sonraki(i, -1)) == "UNION":
            koy(f"s{s}: UNION ALL yerine UNION", i, "")
        if U == "UNION" and u(sonraki(i)) != "ALL":
            koy(f"s{s}: UNION yerine UNION ALL", i, "UNION ALL")
        if U in ("MINUS", "EXCEPT"):
            koy(f"s{s}: {U} yerine INTERSECT", i, "INTERSECT")
        if U in ("RANK", "DENSE_RANK", "ROW_NUMBER"):
            for y in ("RANK", "DENSE_RANK", "ROW_NUMBER"):
                if y != U:
                    koy(f"s{s}: {U} yerine {y}", i, y)
        if U == "TIES" and u(sonraki(i, -1)) == "WITH":
            koy(f"s{s}: WITH TIES yerine ONLY", sonraki(i, -1), "ONLY", i)
        if U == "ONLY" and u(sonraki(i, -1)) in ("ROW", "ROWS"):
            koy(f"s{s}: ONLY yerine WITH TIES", i, "WITH TIES")
        if U in ("ROWS", "RANGE") and u(sonraki(i)) in ("BETWEEN", "UNBOUNDED") or U == "ROWS" and SAYI.match(u(sonraki(i)) or "") and u(sonraki(sonraki(i))) == "PRECEDING":
            koy(f"s{s}: {U} yerine {'RANGE' if U == 'ROWS' else 'ROWS'}", i, "RANGE" if U == "ROWS" else "ROWS")
        if U == "PARTITION" and u(sonraki(i)) == "BY":
            der, j = 0, sonraki(i) + 1
            while j < n and not (der == 0 and (p[j][1] == ")" or p[j][1].upper() == "ORDER")):
                der += (p[j][1] == "(") - (p[j][1] == ")")
                j += 1
            koy(f"s{s}: PARTITION BY yok", i, "", j - 1)
        if U == "EXISTS" and u(sonraki(i, -1)) == "NOT":
            koy(f"s{s}: NOT EXISTS yerine EXISTS", sonraki(i, -1), "")
        if U == "NOT" and u(sonraki(i)) in ("IN", "LIKE", "BETWEEN", "NULL"):
            koy(f"s{s}: NOT yok", i, "")
        if U in ("AND", "OR") and c == "a":
            koy(f"s{s}: {U} yerine {'OR' if U == 'AND' else 'AND'}", i, "OR" if U == "AND" else "AND")
        if U in ("MAX", "MIN", "SUM", "AVG") and u(sonraki(i)) == "(":
            for y in dict(MAX=["MIN"], MIN=["MAX"], SUM=["AVG"], AVG=["SUM", "MEDIAN"])[U]:
                koy(f"s{s}: {U} yerine {y}", i, y)
        if U in ("CEIL", "FLOOR", "ROUND", "TRUNC") and u(sonraki(i)) == "(":
            for y in ("CEIL", "FLOOR", "ROUND", "TRUNC"):
                if y != U and {y, U} != {"TRUNC", "FLOOR"}:        # artı sayılarda aynı sonuç
                    koy(f"s{s}: {U} yerine {y}", i, y)
        if U in ("LAG", "LEAD") and u(sonraki(i)) == "(":
            koy(f"s{s}: {U} tersi", i, "LEAD" if U == "LAG" else "LAG")
        if U in ("NVL", "COALESCE", "ROUND", "TRUNC", "UPPER", "LOWER", "ABS", "TRIM") and u(sonraki(i)) == "(":
            j = sonraki(i)
            kap = kapanis(j)
            if kap:
                der, v = 0, None
                for e in range(j + 1, kap):
                    der += (p[e][1] == "(") - (p[e][1] == ")")
                    if der == 0 and p[e][1] == "," and p[e][0] != "m":
                        v = e
                        break
                koy(f"s{s}: {U} yok", i, "(" + birlestir(p[j + 1:v or kap]) + ")", kap)
        if U == "COUNT" and u(sonraki(i)) == "(":
            j = sonraki(i)
            kap = kapanis(j)
            ic = birlestir(p[j + 1:kap]).strip()
            if ic != "*":
                koy(f"s{s}: COUNT({ic}) yerine COUNT(*)", i, "COUNT(*)", kap)
        if U == "ELSE" and c == "a" and not plsql:
            j, der = i + 1, 0
            while j < n and not (der == 0 and p[j][1].upper() == "END"):
                der += (p[j][1].upper() == "CASE") - (p[j][1].upper() == "END" and der > 0)
                j += 1
            koy(f"s{s}: ELSE yok", i, "", j - 1)
    for ad, parcalar in kosul_parcalari(p):
        for b, e, bag in parcalar:
            if bag is not None:
                t = birlestir(p[b:e]).strip()
                cikti.append((f"s{satir(b)}: koşul yok: {' '.join(t.split())[:50]}", birlestir(p[:bag] + ([("", " ")]) + p[e:])))
            else:                                   # ilk koşul: 1=1 ile değiştir
                t = birlestir(p[b:e]).strip()
                cikti.append((f"s{satir(b)}: koşul yok: {' '.join(t.split())[:50]}", birlestir(p[:b]) + " 1 = 1 " + birlestir(p[e:])))
        # LEFT JOIN ... ON a AND b  ->  WHERE b
    for m in re.finditer(r"(?is)\bLEFT\s+JOIN\s+\w+\s+\w+\s+ON\s+([^()]*?)\s+AND\s+(.*?)(?=\bWHERE\b|\bGROUP\b|\bORDER\b|\bLEFT\b|\bJOIN\b|$)", kod):
        kos = m.group(2).strip().rstrip(";")
        if re.search(r"(?i)\bWHERE\b", kod[m.end():]):
            a, b2 = kod[:m.start(1)] + m.group(1) + "\n", kod[m.end():]
            yeni = a + re.sub(r"(?i)\bWHERE\b", lambda _: f"WHERE {kos} AND", b2, count=1)
        else:
            a, b2 = kod[:m.start(1)] + m.group(1) + "\n", kod[m.end():]
            k = re.search(r"(?i)\b(GROUP|ORDER)\b", b2)
            yeni = a + (b2[:k.start()] + f"WHERE {kos}\n" + b2[k.start():] if k else b2.rstrip().rstrip(";") + f"\nWHERE {kos}")
        cikti.append((f"ON koşulu WHERE'e taşındı: {' '.join(kos.split())[:40]}", yeni))
    gorulen, son = {re.sub(r"\s+", " ", kod)}, []
    for ad, k in cikti:
        duz = re.sub(r"\s+", " ", k)
        if duz not in gorulen:
            gorulen.add(duz)
            son.append((ad, k))
    return son


def soru_dene(c, b, a):
    """Kontrolden geçen bozmaların listesi"""
    def calis(kod):
        with c.cursor() as k:
            k.execute(kod)

    def hazirla():
        for komut in icerik.komutlara_bol(a["hazirlik"]):
            try:
                calis(komut)
            except calistir.S.Hata:
                pass
        c.commit()

    def dene(kod):
        """True: kabul, False: ret, None: çalışmıyor"""
        try:
            if a["ctur"] == "SORGU":
                kod = kod.rstrip().rstrip(";")
                liste = ""
                if not icerik.sqlserver_mi():
                    with c.cursor() as k:
                        k.execute(kod)
                        liste = "(" + ", ".join(f"s{i}" for i in range(len(k.description))) + ")"
                calis(icerik.cevap_komutu(kod, liste))
            else:
                if not (icerik.sqlserver_mi() and re.search(r"(?i)\bBEGIN TRAN", a["cozum"])):      # calistir.py'deki gibi
                    calistir.S.basla(c)
                for komut in icerik.komutlara_bol(kod):
                    calis(komut)
                if a["nesne"]:
                    if calistir.S.derleme_bozuk(c, a["nesne"]):
                        return None
            r = calistir.S.kontrol_et(c, a["no"]) if a["ctur"] != "VERI" else calistir.S.kontrol_sor(c, a["no"])
            return any(d == "DOĞRU" for d, _ in r)
        except calistir.S.Hata:
            return None

    hazirla()
    gecen, ret, bos = [], 0, 0
    kod = a["cozum"]
    for ad, y in bozmalar(kod, a["ctur"] != "SORGU"):
        if a["ctur"] != "SORGU":
            c.rollback()
            hazirla()
        s = dene(y)
        if s:
            gecen.append(ad)
        elif s is None:
            bos += 1
        else:
            ret += 1
    if a["ctur"] != "SORGU":
        c.rollback()
        hazirla()
    for y in a["dogru"]:
        if not dene(y["sql"]):
            gecen.append(f"!!! DOĞRU YAZIM REDDEDİLDİ: {y['aciklama']}")
        if a["ctur"] != "SORGU":
            c.rollback()
            hazirla()
    dene(kod)
    if a["ctur"] == "VERI":
        c.rollback()
    return gecen, ret, bos


def main():
    sor, istenen = calistir.secenekler()
    S = calistir.S
    toplam = [0, 0, 0]
    if sor:
        calistir.onay_al([{}])
    for b in icerik.hepsi():
        sorular = [x for x in b["bloklar"] if x["tur"] == "alistirma" and not x["program"]
                   and (not istenen or str(b["no"]) in istenen or x["no"] in istenen)]
        if not sorular:
            continue
        S.sunucu(b)
        S.sifirla()
        c = S.baglan()
        with c.cursor() as k:
            for komut in icerik.komutlara_bol(uret.katalog_sql([b])):
                k.execute(komut)
        c.commit()
        S.sure_siniri(c, 20)
        for a in sorular:
            gecen, ret, bos = soru_dene(c, b, a)
            toplam[0] += len(gecen)
            toplam[1] += ret
            toplam[2] += bos
            print(f"{a['no']:>5} {a['ctur']:<6} yakalanan {ret:>3}, çalışmayan {bos:>3}, geçen {len(gecen)}")
            for g in gecen:
                print(f"        {g}")
            sys.stdout.flush()
        c.close()
    print(f"toplam: yakalanan {toplam[1]}, çalışmayan {toplam[2]}, geçen {toplam[0]}")


if __name__ == "__main__":
    sys.exit(main())
