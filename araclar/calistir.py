#!/usr/bin/env python3
"""İçerikteki her sorguyu gerçek veritabanında çalıştırır, çıktısını uretim/ altına yazar.

Kullanım:  python3 araclar/calistir.py [--vt=postgresql|sqlserver|mysql] [--evet] [bölüm no ...]
--vt yazmazsan Oracle bölümleri çalışır. Ötekilerin içeriği ve çıktısı kendi klasöründedir: postgresql/, sqlserver/, mysql/.

DİKKAT: her bölümden önce bağlandığı kullanıcının (ogren) bütün tablolarını siler, örnek veriyi yeniden kurar.
Kendi açtığın tablolar ve çözdüğün soruların kaydı da gider. Bu yüzden önce sorar; --evet yazarsan sormaz.
Oracle'da 50. ve 53. bölüm veritabanını kapatıp açar.

Oracle:    ATLAS_DSN (varsayılan localhost:1521/FREEPDB1), ATLAS_KULLANICI, ATLAS_PAROLA
           ATLAS_OJDBC: ojdbc11.jar dosyasının yolu, 61. bölümdeki Java örnekleri için
           ATLAS_DSN_TAM (varsayılan localhost:1522/FREEPDB1): başında "kutu: tam" yazan bölüm burada çalışır
           ATLAS_YONETICI_PAROLA (SYSTEM parolası, varsayılan atlas): oturum=yonetici blokları için
           ATLAS_KUTU (Docker kutusunun adı, varsayılan sql-atlasi): komut blokları bunun içinde çalışır
           ATLAS_KUTU_TAM (varsayılan sql-atlasi-tam): kutu=tam yazan komut blokları bunun içinde çalışır
PostgreSQL: ATLAS_PG_DSN (varsayılan "host=localhost port=5432 dbname=atlas"), ATLAS_KULLANICI, ATLAS_PAROLA
           ATLAS_YONETICI_PAROLA (postgres parolası, varsayılan atlas), ATLAS_PG_KUTU (varsayılan sql-atlasi-postgresql)
SQL Server: ATLAS_MSSQL_SUNUCU (varsayılan localhost:1433), ATLAS_KULLANICI, ATLAS_PAROLA
           ATLAS_YONETICI_PAROLA (sa parolası, varsayılan Atlas_2026), ATLAS_MSSQL_KUTU (varsayılan sql-atlasi-sqlserver)
MySQL:     ATLAS_MYSQL_SUNUCU (varsayılan localhost:3306), ATLAS_KULLANICI, ATLAS_PAROLA
           ATLAS_YONETICI_PAROLA (root parolası, varsayılan atlas), ATLAS_MYSQL_KUTU (varsayılan sql-atlasi-mysql)
Gerekli:   python3 -m pip install ... Oracle için oracledb, PostgreSQL için "psycopg[binary]", SQL Server için pymssql, MySQL için "pymysql[rsa]"
"""
import hashlib
import importlib
import json
import os
import re
import subprocess
import sys

import icerik
import uret

KOK = icerik.KOK
S = None        # seçilen veritabanının sürücüsü: surucu_oracle, surucu_postgresql, surucu_sqlserver ya da surucu_mysql
hatalar = []


def secenekler():
    """Komut satırını okur, veritabanını seçer. Dönen: (sor, kalan sözler)"""
    global S
    kod, sor, kalan = icerik.VERITABANLARI[0]["kod"], True, []
    for x in sys.argv[1:]:
        if x == "--evet":
            sor = False
        elif x.startswith("--vt="):
            kod = x[5:]
        else:
            kalan.append(x)
    icerik.sec(kod)
    S = importlib.import_module("surucu_" + kod)
    return sor, kalan


def onay_al(bolumler):
    """Silmeden önce neyin gideceğini söyler ve sorar. --evet verilmişse çağrılmaz."""
    for dsn, b in {S.sunucu(b): b for b in bolumler}.items():
        S.sunucu(b)
        c = S.baglan()
        with c.cursor() as k:
            adlar = [ad for _, ad in S.fazlalar(k)]
            try:
                k.execute("SELECT COUNT(*) FROM kontrol_gunluk")
                kayit = k.fetchone()[0]
            except S.Hata:
                kayit = 0
        c.close()
        print(f"{S.KUL} kullanıcısının {dsn} adresindeki tabloları silinip yeniden kurulacak.")
        print(f"  Leylek Kargo dışında silinecekler: {', '.join(adlar[:12]) + (f' ve {len(adlar) - 12} nesne daha' if len(adlar) > 12 else '') if adlar else 'yok'}")
        print(f"  Silinecek alıştırma kaydı: {kayit}")
    if not sys.stdin.isatty():
        sys.exit("Soracak kimse yok, bir şey silinmedi. Eminsen komuta --evet ekle.")
    if input("Devam etmek için evet yaz: ").strip().lower() != "evet":
        sys.exit("Vazgeçildi, bir şey silinmedi.")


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


def plan_yaz(p):
    return "\n".join(f"      {x['no']:>2} {'  ' * x['d']}{x['islem']} {x['nesne'] or ''}  tah={x['tah']} ger={x['ger']} kez={x['kez']} blok={x['blok']}"
                     f"  {x['erisim'] or ''} | {x['suzgec'] or ''} {x['bol'] or ''}" for x in p)


def alistirma_kos(c, b, a):
    son = {}
    for komut in icerik.komutlara_bol(a["hazirlik"]):
        s = S.kos(c, komut)
        if "hata" in s or "derleme" in s:
            bildir(b, a, f"{a['no']} hazırlık: {s}")
    if a["hazirlik"]:
        c.commit()

    def dene(kod, adla=False):
        # SQL Server'da ROLLBACK iç içe açılmış her şeyi geri alır: transaction'ını kendi açan çözüme dıştan bir tane daha açılmaz
        if a["ctur"] != "SORGU" and not (icerik.sqlserver_mi() and re.search(r"(?i)\bBEGIN TRAN", a["cozum"])):
            S.basla(c)
        if a["ctur"] == "SORGU":
            kod, liste = kod.rstrip().rstrip(";"), ""
            if adla and not icerik.sqlserver_mi():    # takma adı olmayan sütunlar görünüm oluşturmayı engellemesin
                with c.cursor() as k:
                    try:
                        k.execute(kod)
                        liste = "(" + ", ".join(f"s{i}" for i in range(len(k.description))) + ")"
                    except S.Hata as h:
                        return dict(hata=S.hata_metni(h))
            return S.kos(c, icerik.cevap_komutu(kod, liste))
        s = {}
        komutlar = icerik.komutlara_bol(kod)
        for komut, sonraki in zip(komutlar, komutlar[1:] + [""]):
            s = S.kos(c, komut)
            if ("hata" in s or "derleme" in s) and not re.match(r"(?i)ROLLBACK\b", sonraki):    # savepoint'e dönen çözümde hata beklenir
                return s
        return s

    # ikinci denemenin satırları gerçekten eklenebiliyor mu? (kontrol, eklenemeyen satırı sessizce geçer)
    if a["ctur"] in ("SORGU", "CIKTI") and a["ek"].strip() != "yok":
        S.basla(c)
        for komut in uret.deneme_komutlari(icerik.kaynak("4-deneme.sql")) + uret.deneme_komutlari(a["ek"]):
            s = S.kos(c, komut)
            if "hata" in s:
                bildir(b, a, f"{a['no']} deneme satırı eklenemedi: {s['hata']}\n    {komut}")
        c.rollback()

    # yanlış cevaplar gerçekten yakalanıyor mu?
    for y in a["yanlis"]:
        s = dene(y["sql"], True)
        if a["ctur"] == "SORGU" and "hata" in s:
            bildir(b, a, f"{a['no']} yanlış örnek çalışmadı: {s['hata']}")
            continue
        r = S.kontrol_et(c, a["no"])
        if a["ctur"] == "SORGU":
            beklenen = uret.duz_metin(y["aciklama"])      # NEDEN satırında ya da sart/yasak mesajında
            if not any(d in ("NEDEN", "SONUÇ DOĞRU, AMA") and m == beklenen for d, m in r):
                bildir(b, a, f"{a['no']} yanlış örnek beklenen açıklamayı vermedi: {r}")
        elif any(d == "DOĞRU" for d, _ in r):
            bildir(b, a, f"{a['no']} yanlış örnek doğru sayıldı")
        c.rollback()
        if a["ctur"] != "SORGU" and a["hazirlik"]:
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                S.kos(c, komut)
            c.commit()
    for y in a["dogru"]:         # başka türlü yazılmış doğru cevaplar kabul ediliyor mu?
        s = dene(y["sql"], True)
        r = S.kontrol_et(c, a["no"])
        if "hata" in s or not any(d == "DOĞRU" for d, _ in r):
            bildir(b, a, f"{a['no']} doğru yazım kabul edilmedi ({y['aciklama']}): {s.get('hata') or r}")
        c.rollback()
        if a["ctur"] != "SORGU" and a["hazirlik"]:
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                S.kos(c, komut)
            c.commit()
    if a["program"]:
        son["program"] = {}
        for d in a["program"]:    # her dildeki çözüm ayrı ayrı denenir
            for komut in icerik.komutlara_bol(a["hazirlik"]):
                S.kos(c, komut)
            c.commit()
            son["program"] |= uygulama_kos(b, a, [d])
            r = S.kontrol_et(c, a["no"])
            if not r or r[0][0] != "DOĞRU":
                bildir(b, a, f"{a['no']} {d['yol']} doğru sayılmadı: {r}")
        s = {}
    else:
        s = dene(a["cozum"])
    if "hata" in s or "derleme" in s:
        bildir(b, a, f"{a['no']} çözüm: {s}")
        return son
    r = S.kontrol_et(c, a["no"])
    if not r or r[0][0] != "DOĞRU":
        bildir(b, a, f"{a['no']} çözüm doğru sayılmadı: {r}")
    if a["ctur"] == "SORGU":
        t = S.kos(c, a["cozum"].rstrip().rstrip(";"))
        son["sonuc"] = dict(kolon=t["kolon"], tip=t["tip"], toplam=t["toplam"], satir=t["satir"][:8])
        if t["toplam"] == 0:
            bildir(b, a, f"{a['no']} çözüm hiç satır döndürmüyor")
    elif a["ctur"] == "CIKTI":
        t = S.cikti_kos(c, a["nesne"])
        son["cikti"] = t.get("cikti", [])[:60]
    son["mesaj"] = r[0][1] if r else ""
    if a["ctur"] == "VERI":
        c.rollback()
    else:
        c.commit()
    for komut in icerik.komutlara_bol(a["temizlik"]):
        s = S.kos(c, komut)
        if "hata" in s:
            bildir(b, a, f"{a['no']} temizlik: {s}")
    return son


def komut_kos(b, blok):
    """komut bloğu: Docker kutusunun içindeki kabukta çalışır, ekrana yazdığı kaydedilir."""
    sec = blok["sec"]
    if "goster" in sec:
        return dict(calismadi=True)
    kutu = os.environ.get("ATLAS_KUTU_TAM", "sql-atlasi-tam") if sec.get("kutu") == "tam" else S.KUTU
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
            s = S.kos(bag, komut, int(sec.get("satir", 10)))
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
        if not re.match(r"(?i)\s*(select|with|values|table)\b", icerik._yorumsuz_bas(blok["sorgu"])):
            S.basla(c)
        # [once]: tablonun ana komuttan önceki hâli. Baştan okunur, çünkü SQL Server'da ikinci oturum COMMIT'i beklerdi
        onceki = {t["sql"]: S.kos(c2(), t["sql"]) for a in blok["adimlar"] for t in a["tablolar"] if "once" in t["sec"]}
        ana = S.kos(c, blok["sorgu"])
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
                s = ana if t["sql"] == "sonuc" else onceki[t["sql"]] if "once" in t["sec"] else S.kos(c, t["sql"])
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
        s, ham, gercek = S.iz_kos(c, blok)
        if "hata" in ham or "derleme" in ham:
            if "--hata" not in blok["baslik"]:
                bildir(b, blok, str(ham.get("hata") or ham.get("derleme")))
        if not s["adimlar"]:
            bildir(b, blok, "iz adımı yok")
        return s
    if blok["tur"] == "plan":
        s = S.plan_kos(c, blok)
        if "hata" in s:
            bildir(b, blok, s["hata"])
            return {}
        if os.environ.get("ATLAS_PLAN") or sorted(x[0] for x in blok["adimlar"]) != sorted(x["no"] for x in s["plan"] if x["no"]):
            print(f"  plan: {blok['baslik']}\n{plan_yaz(s['plan'])}")
        if sorted(x[0] for x in blok["adimlar"]) != sorted(x["no"] for x in s["plan"] if x["no"]):
            bildir(b, blok, "plan adımları anlatımla tutmuyor")
        return s
    if blok["tur"] == "tahmin" and blok["kanit"]:
        s = S.kos(c, blok["kanit"])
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
    S.sifirla()
    c, baska = S.baglan(), {}

    def c2(ad="2"):
        if ad not in baska:
            if ad not in ("2", "yonetici") and ":" not in ad:
                raise ValueError(f"bilinmeyen oturum: {ad}")
            baska[ad] = S.baglan() if ad == "2" else S.baglan(*S.YONETICI) if ad == "yonetici" else S.baglan(*ad.split(":", 1))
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
            except S.Hata:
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
            c = S.baglan()
    birak()
    return sonuc


def main():
    sor, kalan = secenekler()
    istenen = {int(x) for x in kalan}
    sayac = 0
    bolumler = [b for b in icerik.hepsi() if not istenen or b["no"] in istenen]
    if sor:
        onay_al(bolumler)
    for b in bolumler:
        print(f"{b['no']:>2} {b['ad']}")
        S.sunucu(b)
        s = bolum_kos(b)
        sayac += len(s)
        yol = icerik.klasor() / "uretim" / f"bolum-{b['no']:02d}.json"
        yol.write_text(json.dumps(s, ensure_ascii=False, indent=0, sort_keys=True), encoding="utf-8")
    print(f"{sayac} blok, {len(hatalar)} hata")
    for h in hatalar:
        print(" -", h)
    return 1 if hatalar else 0


if __name__ == "__main__":
    sys.exit(main())
