"""Küçük bir çizim dili: kutular ve oklar. icerik dosyalarındaki ```cizim blokları bununla SVG olur.

boyut: 900 420
kutu: kimlik x y genişlik [renk] | Başlık | satır | satır     (renk: k1..k4, g1..g6, bos)
kap: x y genişlik yükseklik [renk] | Başlık                   (arkadaki çerçeve)
ok: kimlik kimlik [cift|duz|kesik] | etiket
yazi: x y | metin
"""
from html import escape

SATIR, UST, DOLGU = 21, 27, 12


def ciz(baslik, metin, no):
    en, boy, arka, on, ok, kutu = 900, 300, [], [], [], {}
    satirlar = [s for s in metin.splitlines() if s.strip()]
    for s in satirlar:
        ad, _, kalan = s.partition(":")
        bol = [x.strip() for x in kalan.split("|")]
        p = bol[0].split()
        if ad == "boyut":
            en, boy = map(int, p)
        elif ad == "kap":
            x, y, w, h = map(int, p[:4])
            r = p[4] if len(p) > 4 else "bos"
            arka.append(f'<rect class="z-{r} z-kap" x="{x}" y="{y}" width="{w}" height="{h}" rx="14"/>'
                        + (f'<text class="z-ad" x="{x + 14}" y="{y + 24}">{escape(bol[1])}</text>' if len(bol) > 1 else ""))
        elif ad == "kutu":
            kimlik, x, y, w = p[0], *map(int, p[1:4])
            r = p[4] if len(p) > 4 else "k1"
            ic = bol[2:]
            h = UST + (len(ic) * SATIR + 8 if ic else 6)
            kutu[kimlik] = (x, y, w, h)
            g = [f'<rect class="z-{r}" x="{x}" y="{y}" width="{w}" height="{h}" rx="9"/>',
                 f'<text class="z-ad" x="{x + DOLGU}" y="{y + 21}">{escape(bol[1])}</text>']
            g += [f'<text x="{x + DOLGU}" y="{y + 21 + (n + 1) * SATIR}">{escape(t)}</text>' for n, t in enumerate(ic)]
            on.append("".join(g))
        elif ad == "yazi":
            on.append(f'<text class="z-not" x="{p[0]}" y="{p[1]}">{escape(bol[1])}</text>')
        elif ad == "ok":
            ok.append((p[0], p[1], p[2] if len(p) > 2 else "", bol[1] if len(bol) > 1 else ""))
        else:
            raise ValueError("çizimde bilinmeyen satır: " + s)
    yol = []
    for a, b, tip, etiket in ok:
        ax, ay, aw, ah = kutu[a]
        bx, by, bw, bh = kutu[b]
        if bx >= ax + aw or ax >= bx + bw:      # yan yana
            saga = bx >= ax + aw
            x1, x2 = (ax + aw, bx) if saga else (ax, bx + bw)
            ort1, ort2 = max(ay, by), min(ay + ah, by + bh)
            if ort2 - ort1 > 10:
                y1 = y2 = (ort1 + ort2) / 2
            else:
                y1, y2 = ay + ah / 2, by + bh / 2
            d = (x2 - x1) / 2
            cizgi = f"M{x1} {y1}C{x1 + d} {y1} {x2 - d} {y2} {x2} {y2}"
        else:                                    # alt alta
            asagi = by >= ay + ah
            y1, y2 = (ay + ah, by) if asagi else (ay, by + bh)
            ort1, ort2 = max(ax, bx), min(ax + aw, bx + bw)
            x1 = x2 = (ort1 + ort2) / 2
            cizgi = f"M{x1} {y1}L{x2} {y2}"
        isaret = "" if tip == "duz" else f' marker-end="url(#z{no})"' + (f' marker-start="url(#z{no})"' if tip == "cift" else "")
        yol.append(f'<path class="z-ok{" z-kesik" if tip == "kesik" else ""}" d="{cizgi}"{isaret}/>')
        if etiket:
            mx, my = (x1 + x2) / 2, (y1 + y2) / 2
            yan = x1 == x2
            on.append(f'<text class="z-etiket" x="{mx + (8 if yan else 0)}" y="{my + (4 if yan else -7)}"{"" if yan else " text-anchor=\"middle\""}>{escape(etiket)}</text>')
    return (f'<figure class="cizim"><figcaption>{escape(baslik)}</figcaption><div class="kaydir"><svg viewBox="0 0 {en} {boy}" style="min-width:{min(en, 640)}px" role="img" aria-label="{escape(baslik)}">'
            f'<defs><marker id="z{no}" viewBox="0 0 8 8" refX="7" refY="4" markerWidth="7" markerHeight="7" orient="auto-start-reverse"><path class="z-uc" d="M0 0L8 4L0 8z"/></marker></defs>'
            f'{"".join(arka)}{"".join(yol)}{"".join(on)}</svg></div></figure>')
