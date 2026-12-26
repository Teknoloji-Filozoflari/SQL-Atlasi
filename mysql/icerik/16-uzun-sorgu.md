---
no: 16
ad: Uzun bir sorguyu sökmek
kisim: 2
ozet: İş yerinde önüne kırk satırlık bir sorgu geldi. Korkmadan okumak, parçalara ayırmak ve hatasını bulmak için bir yöntem.
---
Uzun sorgu zor sorgu değildir. Çoğu, şimdiye kadar gördüğün parçaların üst üste konmuş halidir: iç içe `SELECT`, `LEFT JOIN`, `CASE WHEN`, birkaç `OR`. Zor görünmesinin nedeni yukarıdan aşağı okunmaya çalışılması. MySQL da öyle okumaz.

## MySQL hangi sırayla bakar

Yazdığın sıra ile çalışma sırası farklıdır:

```cizim Bir SELECT hangi sırayla işlenir
boyut: 900 190
kutu: a 10 20 130 k1 | 1. FROM, JOIN | satırları getir
kutu: b 165 20 125 k1 | 2. WHERE | satırları ele
kutu: c 315 20 135 k2 | 3. GROUP BY | grupla
kutu: d 475 20 125 k2 | 4. HAVING | grupları ele
kutu: e 625 20 125 k3 | 5. SELECT | hesapla
kutu: f 775 20 115 k3 | 6. ORDER BY | sırala
ok: a b
ok: b c
ok: c d
ok: d e
ok: e f
yazi: 12 130 | CASE ve SELECT satırındaki alt sorgular 5. adımda çalışır, bu yüzden SELECT'te verdiğin
yazi: 12 150 | takma adı WHERE içinde kullanamazsın: WHERE daha önce biter.
```

Okurken sen de `FROM`'dan başla.

## Kırk satırlık bir rapor

Diyelim birisi sana bu sorguyu gönderdi: "Şube raporu bu, bir bakar mısın?" Adım adım sök:

```sahne Şube raporu
SELECT s.ad, t.toplam, t.teslim,
       CASE
         WHEN t.toplam IS NULL THEN 'Kargo yok'
         WHEN t.teslim / t.toplam >= 0.8 THEN 'İyi'
         ELSE 'Takip et'
       END AS durum,
       (SELECT COUNT(*)
        FROM   sikayet k
        JOIN   gonderi g ON g.gonderi_id = k.gonderi_id
        WHERE  g.cikis_sube_id = s.sube_id
        AND    k.kapanis IS NULL) AS acik_sikayet
FROM   sube s
LEFT   JOIN (SELECT cikis_sube_id, COUNT(*) AS toplam,
                    COUNT(CASE WHEN durum = 'TESLIM'
                               THEN 1 END) AS teslim
             FROM   gonderi
             GROUP  BY cikis_sube_id) t
       ON t.cikis_sube_id = s.sube_id
WHERE  s.sube_id IN (SELECT sube_id
                     FROM   calisan
                     WHERE  gorev = 'Kurye')
OR     s.acilis >= DATE '2026-03-01'
=== Önce kutuları say
Üç renkli kutu var, yani üç iç sorgu. Gerisi tek bir `SELECT ... FROM ... LEFT JOIN ... WHERE`. İçlerini okumadan önce her birinin **nerede** durduğuna bak: biri `SELECT` satırında, biri `FROM`'da, biri `WHERE`'de. İşlerini yerleri söyler.
--- Kutuların yeri
SELECT 'g1' AS "_t", '1' AS kutu, 'SELECT satırı' AS yeri, 'tek değer' AS verdigi UNION ALL SELECT 'g2', '2', 'LEFT JOIN', 'tablo' UNION ALL SELECT 'g3', '3', 'WHERE ... IN', 'liste'
=== FROM: ana tablo sube
koli: 0
isik: FROM   sube s
Sonuçtaki her satır bir şube olacak. Raporun "neyin listesi" olduğunu hep `FROM`'daki ilk tablo söyler.
--- sube s
SELECT CONCAT('s', sube_id) AS "_k", sube_id, ad, acilis FROM sube ORDER BY sube_id
=== LEFT JOIN kutusu: şube başına sayılar
koli: 2
isik: GROUP  BY cikis_sube_id || COUNT(*) AS toplam
Kutuyu seçip tek başına çalıştır. Kargoları çıkış şubesine göre gruplar: toplam ve teslim edilen. Adı `t`.
--- t
SELECT CONCAT('t', cikis_sube_id) AS "_k", cikis_sube_id, COUNT(*) AS toplam, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim FROM gonderi GROUP BY cikis_sube_id ORDER BY cikis_sube_id
=== Şubelere eklenir
koli: 0
isik: LEFT   JOIN || ON t.cikis_sube_id = s.sube_id
`LEFT JOIN` olduğu için kargosu olmayan şubeler de duruyor, sayıları boş.
--- sube ve t
SELECT CONCAT('s', s.sube_id) AS "_k", CASE WHEN t.toplam IS NULL THEN 'yok' END AS "_t", s.sube_id, s.ad, t.toplam, t.teslim FROM sube s LEFT JOIN (SELECT cikis_sube_id, COUNT(*) AS toplam, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim FROM gonderi GROUP BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id ORDER BY s.sube_id
=== WHERE: hangi şubeler kalıyor?
koli: 0
isik: WHERE  s.sube_id IN || OR     s.acilis >= DATE '2026-03-01'
Cümleye çevir: "kuryesi olan **ya da** bu ay açılan şubeler". Üç merkez elendi. Tepebaşı'nın kuryesi yok ama yeni açıldığı için kaldı.
--- sube ve t
SELECT CONCAT('s', s.sube_id) AS "_k", CASE WHEN s.sube_id IN (SELECT sube_id FROM calisan WHERE gorev = 'Kurye') THEN 'tut' WHEN s.acilis >= DATE '2026-03-01' THEN 'isik' ELSE 'sil' END AS "_t", s.sube_id, s.ad, t.toplam, t.teslim FROM sube s LEFT JOIN (SELECT cikis_sube_id, COUNT(*) AS toplam, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim FROM gonderi GROUP BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id ORDER BY s.sube_id
=== SELECT satırındaki kutu
koli: 1
isik: WHERE  g.cikis_sube_id = s.sube_id
İçinde `s.sube_id` var, yani dıştaki satıra bağlı. Kalan her şube için bir kere çalışır ve kapanmamış şikâyetleri sayar.
--- Her şube için
SELECT CONCAT('s', s.sube_id) AS "_k", s.sube_id, s.ad, (SELECT COUNT(*) FROM sikayet k JOIN gonderi g ON g.gonderi_id = k.gonderi_id WHERE g.cikis_sube_id = s.sube_id AND k.kapanis IS NULL) AS acik_sikayet FROM sube s WHERE s.sube_id IN (SELECT sube_id FROM calisan WHERE gorev = 'Kurye') OR s.acilis >= DATE '2026-03-01' ORDER BY s.sube_id
=== CASE son sözü söyler
koli: 0
isik: CASE || WHEN t.toplam IS NULL THEN 'Kargo yok' || WHEN t.teslim / t.toplam >= 0.8 THEN 'İyi' || ELSE 'Takip et' || END AS durum
Kargosu yoksa "Kargo yok", yüzde 80'i teslim edildiyse "İyi", değilse "Takip et". İlk satır boşları ayırdığı için ikincide boşla hesap yapılmıyor. O satır olmasaydı kargosu olmayan şubeler `ELSE`'e düşer, "Takip et" görünürdü.
--- Sonuç
SELECT CONCAT('s', s.sube_id) AS "_k", s.ad, t.toplam, t.teslim, CASE WHEN t.toplam IS NULL THEN 'Kargo yok' WHEN t.teslim / t.toplam >= 0.8 THEN 'İyi' ELSE 'Takip et' END AS durum, (SELECT COUNT(*) FROM sikayet k JOIN gonderi g ON g.gonderi_id = k.gonderi_id WHERE g.cikis_sube_id = s.sube_id AND k.kapanis IS NULL) AS acik_sikayet FROM sube s LEFT JOIN (SELECT cikis_sube_id, COUNT(*) AS toplam, COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) AS teslim FROM gonderi GROUP BY cikis_sube_id) t ON t.cikis_sube_id = s.sube_id WHERE s.sube_id IN (SELECT sube_id FROM calisan WHERE gorev = 'Kurye') OR s.acilis >= DATE '2026-03-01' ORDER BY s.sube_id
```

Artık raporu bir cümleyle anlatabilirsin: "Kuryesi olan ya da bu ay açılan her şubenin kargo sayısı, teslim oranı ve açık şikâyeti."

## Beş adımlık yöntem

1. **Düzenle.** Sorgu tek satırda geldiyse DBeaver'da Ctrl+Shift+F ile biçimlendir. Girintiler kutuları ortaya çıkarır.
2. **`FROM`'daki ilk tabloyu bul.** Sonuç neyin listesi?
3. **Kutuları işaretle.** Her `(SELECT` bir kutu. Tek değer mi, liste mi, tablo mu verdiğini yerinden anla.
4. **İçten dışa çalıştır.** Kutuyu seç, Ctrl+Enter. İçinde dıştaki takma ad varsa yerine elle bir değer yaz.
5. **Satır sayısını izle.** Her `JOIN` eklediğinde satır sayısı neden arttı ya da azaldı, söyleyebiliyor musun?

## Satır sayısı neden önemli: çift sayma

Beşinci adım en pahalı hatayı yakalar. Şu soru masum görünür: "1006, 1034 ve 1040 numaralı kargolar için kaç hareket var ve ne kadar ödenmiş?"

```sahne İki tabloyu birden eklemek toplamı şişirir
SELECT g.gonderi_id, g.ucret, COUNT(*) AS hareket,
       SUM(o.tutar) AS odenen
FROM   gonderi g
JOIN   odeme o   ON o.gonderi_id = g.gonderi_id
JOIN   hareket h ON h.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id = 1006
GROUP  BY g.gonderi_id, g.ucret
=== Kargo ile ödemeler
isik: JOIN   odeme o   ON o.gonderi_id = g.gonderi_id
1006 iki parçada ödenmiş. Bir kargo satırı iki satır oldu. Şu ana kadar toplam doğru.
--- gonderi ve odeme
SELECT CONCAT('o', o.odeme_id) AS "_k", CASE ROW_NUMBER() OVER (ORDER BY o.odeme_id) WHEN 1 THEN 'g1' ELSE 'g2' END AS "_t", g.gonderi_id, g.ucret, o.odeme_id, o.tutar FROM gonderi g JOIN odeme o ON o.gonderi_id = g.gonderi_id WHERE g.gonderi_id = 1006 ORDER BY o.odeme_id
=== Hareketler de eklenince
isik: JOIN   hareket h ON h.gonderi_id = g.gonderi_id
Her ödeme satırı, **her** hareketle ayrı ayrı eşleşir. Aynı ödeme artık defalarca yazıyor.
--- Üçü birden
SELECT CONCAT(DENSE_RANK() OVER (ORDER BY o.odeme_id), '-', h.hareket_id) AS "_k", CASE DENSE_RANK() OVER (ORDER BY o.odeme_id) WHEN 1 THEN 'g1' ELSE 'g2' END AS "_t", o.odeme_id, o.tutar, h.islem FROM gonderi g JOIN odeme o ON o.gonderi_id = g.gonderi_id JOIN hareket h ON h.gonderi_id = g.gonderi_id WHERE g.gonderi_id = 1006 ORDER BY o.odeme_id, h.hareket_id
=== Toplam yanlış
isik: SUM(o.tutar) AS odenen
Ücreti 198 olan kargo için bunun kat kat fazlası ödenmiş görünüyor. Hareket sayısı da iki katı.
--- Sonuç
sonuc
```

Çare: çoğalan tabloları **birleştirmeden önce** kendi kutusunda tek satıra indirmek.

```sql
SELECT g.gonderi_id, g.ucret, h.adet AS hareket, o.odenen
FROM   gonderi g
JOIN   (SELECT gonderi_id, SUM(tutar) AS odenen
        FROM   odeme
        GROUP  BY gonderi_id) o ON o.gonderi_id = g.gonderi_id
JOIN   (SELECT gonderi_id, COUNT(*) AS adet
        FROM   hareket
        GROUP  BY gonderi_id) h ON h.gonderi_id = g.gonderi_id
WHERE  g.gonderi_id IN (1006, 1034, 1040)
ORDER  BY g.gonderi_id;
```

> [!is] DISTINCT ile kapatma
> Çoğalan satırları görünce `SELECT DISTINCT` ekleyip geçen sorgular göreceksin. `DISTINCT` tekrarları gizler ama `SUM` çoktan yanlış hesaplanmıştır. Bir sorguda gereksiz görünen `DISTINCT` varsa altında genellikle yanlış bir `JOIN` vardır.

## Şüpheli yerler listesi

Başkasının sorgusunda yanlış sonuç ararken önce bunlara bak:

| Gördüğün | Sor |
|---|---|
| `AND` ile `OR` yan yana, parantez yok | Gerçekten istenen gruplama bu mu? [[3]] |
| `LEFT JOIN` tablosunun sütunu `WHERE` içinde | `LEFT` boşa mı gitti? [[11]] |
| `NOT IN (SELECT ...)` | İçerideki sütun boş olabiliyor mu? [[13]] |
| `= (SELECT ...)` | Bir gün iki satır dönerse? [[12]] |
| `x IN (SELECT y ...)` hiç eşleşmiyor | `x` ile `y` aynı şeyin numarası mı? [[70]] |
| Aynı satırda birkaç tarihi karşılaştıran `CASE` | Biri boşsa ne olur? [[70]] |
| Birkaç `JOIN` ve `SUM` | Satırlar çoğalıyor mu? |
| `SELECT DISTINCT` | Neyi gizliyor? |
| İki sayımın bölümü: `a / b` | `b` sıfır olabilir mi? MySQL hata vermez, `NULL` yazar. [[2]] |

İş yerindeki sorgu beş, altı kat iç içeyse aynı yöntem işler, sadece katları kaybetmemek için bir harita gerekir. [[70|Çok katlı sorgular]] bölümünde böyle bir sorguyu baştan sona söküyoruz.

```alistirma 16.1 OR'u düzelt
Aşağıdaki sorgu "İstanbul ya da Ankara'daki, kargosu olan **kurumsal** müşteriler" için yazılmış ama yanlış kişileri getiriyor. Düzelt.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT m.ad, m.sehir
FROM   musteri m
WHERE  m.sehir = 'İstanbul'
OR     m.sehir = 'Ankara'
AND    m.tip = 'KURUMSAL'
AND    EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id)
;
ipucu: `AND`, `OR`'dan önce çalışır. Şu anki yazımda "kurumsal olsun" koşulu hangi şehre uygulanıyor?
ipucu: İki şehri tek parça yap: `(m.sehir = 'İstanbul' OR m.sehir = 'Ankara')` ya da `m.sehir IN (...)`.
cozum:
SELECT m.ad, m.sehir
FROM   musteri m
WHERE  (m.sehir = 'İstanbul' OR m.sehir = 'Ankara')
AND    m.tip = 'KURUMSAL'
AND    EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id);
ek:
musteri musteri_id=951 sehir='İstanbul' tip='BIREYSEL'
gonderi gonderen_id=951
musteri musteri_id=952 sehir='Ankara' tip='KURUMSAL'
musteri musteri_id=953 sehir='İstanbul' tip='KURUMSAL'
yanlis: İstanbul'daki müşterilerin hepsi geliyor, tip ve kargo koşulu onlara uygulanmıyor. OR'lu iki koşulu paranteze al.
SELECT m.ad, m.sehir FROM musteri m WHERE m.sehir = 'İstanbul' OR m.sehir = 'Ankara' AND m.tip = 'KURUMSAL' AND EXISTS (SELECT 1 FROM gonderi g WHERE g.gonderen_id = m.musteri_id)
```

```alistirma 16.2 Şişen toplamı düzelt
Her müşterinin toplam ücretini ve toplam ödemesini isteyen bu sorgu, iki parçada ödenen kargoların ücretini iki kere sayıyor. Düzelt: sütunlar `ad`, `ucret`, `odenen`. Kargosu olmayan müşteriler gelmesin, ödemesi olmayan 0 görünsün.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT   JOIN odeme o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad
;
ipucu: Bir kargonun iki ödemesi varsa birleştirince kargo iki satır olur. Ödemeyi birleştirmeden **önce** kargo başına tek satıra indir.
ipucu: `LEFT JOIN (SELECT gonderi_id, SUM(tutar) AS tutar FROM odeme GROUP BY gonderi_id) o`
cozum:
SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
LEFT   JOIN (SELECT gonderi_id, SUM(tutar) AS tutar
             FROM   odeme
             GROUP  BY gonderi_id) o ON o.gonderi_id = g.gonderi_id
GROUP  BY m.musteri_id, m.ad;
yanlis: İki parçada ödenen 1006 ve 1034 numaralı kargoların ücreti iki kere toplanıyor. Ödemeleri birleştirmeden önce kargo başına topla.
SELECT m.ad, SUM(g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad
yanlis: `SUM(DISTINCT ...)` farklı değerleri toplar. Müşterinin aynı ücretli iki kargosu varsa biri kaybolur. Çoğalmayı en baştan önle.
SELECT m.ad, SUM(DISTINCT g.ucret) AS ucret, COALESCE(SUM(o.tutar), 0) AS odenen FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id LEFT JOIN odeme o ON o.gonderi_id = g.gonderi_id GROUP BY m.musteri_id, m.ad
```

```alistirma 16.3 Raporu sen yaz
Her **kurye** için tek satır: `ad`, taşıdığı kargo sayısı (`toplam`), söz verilen günden sonra teslim ettiği kargo sayısı (`gec`) ve bir `yorum`. Hiç kargosu yoksa `Yeni`, geç teslimi hiç yoksa `Hep zamanında`, toplamın yarısından fazlası geçse `Görüş`, diğerleri `Normal`. Kargosu olmayan kuryeler de gelsin, sayıları 0 olsun.
ipucu: Önce kurye başına iki sayıyı veren bir kutu yaz ve tek başına dene. Kuryeleri sonra bu kutuya `LEFT JOIN` ile bağla.
ipucu: Kutunun sayıları `COUNT(*)` ve `COUNT(CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN 1 END)`. Dışarıda boşlar için `COALESCE`, yorum için `CASE`.
cozum:
SELECT c.ad,
       COALESCE(t.toplam, 0) AS toplam,
       COALESCE(t.gec, 0)    AS gec,
       CASE
         WHEN t.toplam IS NULL      THEN 'Yeni'
         WHEN t.gec = 0             THEN 'Hep zamanında'
         WHEN t.gec * 2 > t.toplam THEN 'Görüş'
         ELSE 'Normal'
       END AS yorum
FROM   calisan c
LEFT   JOIN (SELECT kurye_id,
                    COUNT(*) AS toplam,
                    COUNT(CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN 1 END) AS gec
             FROM   gonderi
             GROUP  BY kurye_id) t ON t.kurye_id = c.calisan_id
WHERE  c.gorev = 'Kurye';
aciklama: "Yarısından fazlası" `gec * 2 > toplam` diye yazıldı. `gec > toplam / 2` de burada doğru çalışır, çünkü MySQL'de 3 / 2 = 1,5'tir. PostgreSQL ve SQL Server'da ise 3 / 2 = 1 olur. İki tarafı ikiyle çarpınca bölme kalmaz, sorgu her yerde aynı sonucu verir.
ek:
calisan calisan_id=951 ad='Yarı'
gonderi kurye_id=951 durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-10 18:00:00'
gonderi kurye_id=951 durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-11 09:00:00'
calisan calisan_id=952 ad='Çoğu'
gonderi kurye_id=952 durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-10 18:00:00'
gonderi kurye_id=952 durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-11 09:00:00'
gonderi kurye_id=952 durum='TESLIM' soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-12 09:00:00'
yanlis: Kargosu olmayan kuryelerde sayılar boş. COALESCE ile 0 yap.
SELECT c.ad, t.toplam, t.gec, CASE WHEN t.toplam IS NULL THEN 'Yeni' WHEN t.gec = 0 THEN 'Hep zamanında' WHEN t.gec * 2 > t.toplam THEN 'Görüş' ELSE 'Normal' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = 'Kurye'
yanlis: Kargolarının tam yarısı geç olan kurye `Görüş` çıkıyor. "Yarısından **fazlası**" dediği için `>` olmalı.
SELECT c.ad, COALESCE(t.toplam, 0) AS toplam, COALESCE(t.gec, 0) AS gec, CASE WHEN t.toplam IS NULL THEN 'Yeni' WHEN t.gec = 0 THEN 'Hep zamanında' WHEN t.gec * 2 >= t.toplam THEN 'Görüş' ELSE 'Normal' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = 'Kurye'
yanlis: Söz verilen gün teslim edilenler de geç sayılmış. `teslim_tarihi` içinde saat var, `DATE()` ile güne indir.
SELECT c.ad, COALESCE(t.toplam, 0) AS toplam, COALESCE(t.gec, 0) AS gec, CASE WHEN t.toplam IS NULL THEN 'Yeni' WHEN t.gec = 0 THEN 'Hep zamanında' WHEN t.gec * 2 > t.toplam THEN 'Görüş' ELSE 'Normal' END AS yorum FROM calisan c LEFT JOIN (SELECT kurye_id, COUNT(*) AS toplam, COUNT(CASE WHEN teslim_tarihi > soz_tarihi THEN 1 END) AS gec FROM gonderi GROUP BY kurye_id) t ON t.kurye_id = c.calisan_id WHERE c.gorev = 'Kurye'
```
