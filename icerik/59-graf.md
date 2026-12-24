---
no: 59
ad: Graf sorguları
kisim: 8
ozet: Şubeler ve aralarındaki hatlar bir ağdır. Kim kime bağlı, hangi yoldan gidilir, bir durak kapanırsa ne olur? Tabloları ağ gibi sorgulayan MATCH yazımı.
---
[[20]]. bölümde ağaçla çalıştık: herkesin tek yöneticisi vardı. Gerçek hayatta bağlar çoğu zaman ağaç değil **ağ**dır. Bir şubeden öbürüne birkaç yol olabilir, yollar başladığı yere dönebilir. Banka transferleri, arkadaşlıklar, bilgisayar ağları da böyledir.

Bunları JOIN'le sormak mümkün, ama her adım için bir JOIN daha yazarsın ve adım sayısını baştan bilmen gerekir. **SQL/PGQ** {23ai+} aynı soruyu çizer gibi yazdırır.

## Ağı kurmak

Hatları uydurmayalım. `hareket` tablosu her kargonun hangi şubeden sonra hangi şubeye vardığını zaten biliyor:

```sql
CREATE TABLE hat AS
SELECT ROW_NUMBER() OVER (ORDER BY onceki, sube_id) AS hat_id,
       onceki                                       AS nereden,
       sube_id                                      AS nereye,
       COUNT(*)                                     AS sefer,
       ROUND(AVG(zaman - onceki_zaman) * 24, 1)     AS saat
FROM  (SELECT gonderi_id, sube_id, zaman,
              LAG(sube_id) OVER (PARTITION BY gonderi_id ORDER BY zaman) AS onceki,
              LAG(zaman)   OVER (PARTITION BY gonderi_id ORDER BY zaman) AS onceki_zaman
       FROM   hareket)
WHERE  sube_id <> onceki
GROUP  BY onceki, sube_id;

ALTER TABLE hat ADD CONSTRAINT hat_pk PRIMARY KEY (hat_id);

SELECT * FROM hat ORDER BY hat_id;
```

`saat`, bir şubedeki son işlemden sonraki şubedeki ilk işleme kadar geçen ortalama süre. Tablo bu haliyle satır satır. Çizince ağ olduğu görünüyor:

```cizim Leylek Kargo'nun hatları
boyut: 780 270
kutu: kad 20 20 150 g2 | Kadıköy
kutu: nil 20 115 150 g2 | Nilüfer
kutu: kar 20 210 150 g2 | Karşıyaka
kutu: iki 240 105 130 k1 | İkitelli | aktarma
kutu: ost 440 105 130 k1 | Ostim | aktarma
kutu: can 610 20 150 g2 | Çankaya
kutu: sey 610 115 150 g2 | Seyhan
kutu: ort 610 210 150 g2 | Ortahisar
ok: kad iki cift
ok: nil iki cift
ok: kar iki cift
ok: iki ost cift
ok: ost can cift
ok: ost sey cift
ok: ost ort cift
```

Şimdi Oracle'a hangi tablonun **düğüm** (vertex), hangisinin **bağ** (edge) olduğunu söyleyelim:

```sql
CREATE OR REPLACE PROPERTY GRAPH kargo_agi
  VERTEX TABLES (
    sube KEY (sube_id)
      PROPERTIES (sube_id, ad, sehir)
  )
  EDGE TABLES (
    hat KEY (hat_id)
      SOURCE      KEY (nereden) REFERENCES sube (sube_id)
      DESTINATION KEY (nereye)  REFERENCES sube (sube_id)
      PROPERTIES (hat_id, sefer, saat)
  );
```

Property graph veriyi kopyalamaz. View gibi bir tanımdır, `hat` tablosuna eklediğin satır anında ağda görünür.

## MATCH: yolu çizerek sormak

Düğüm yuvarlak parantezle `( )`, bağ köşeli parantez ve okla `-[ ]->` yazılır. Ekrandaki şekil ağdaki şekle benzer:

```sahne Karşıyaka'dan iki adımda nereye gidilir?
SELECT *
FROM   GRAPH_TABLE (kargo_agi
         MATCH (a IS sube)
               -[h1 IS hat]-> (b IS sube)
               -[h2 IS hat]-> (c IS sube)
         WHERE a.ad = 'Karşıyaka'
         COLUMNS (a.ad AS ilk, b.ad AS ara,
                  c.ad AS son))
ORDER  BY son
=== Başlangıç düğümü
isik: (a IS sube) || WHERE a.ad = 'Karşıyaka'
`a`, `sube` tablosundan bir satır. Koşul onu Karşıyaka'ya sabitliyor.
--- a
SELECT sube_id, ad, 'isik' AS "_t" FROM sube WHERE ad = 'Karşıyaka'
=== Birinci bağ
isik: -[h1 IS hat]-> (b IS sube)
Karşıyaka'dan **çıkan** hatlar izlenir. Tek hat var, İkitelli'ye gidiyor.
--- a, h1, b
SELECT a.ad AS a, h.hat_id AS h1, b.ad AS b FROM sube a JOIN hat h ON h.nereden = a.sube_id JOIN sube b ON b.sube_id = h.nereye WHERE a.ad = 'Karşıyaka'
=== İkinci bağ
isik: -[h2 IS hat]-> (c IS sube)
İkitelli'den çıkan her hat ayrı bir yol açar. Biri geldiği yere dönüyor, bunu yasaklamadık.
--- a, b, h2, c
SELECT a.ad AS a, b.ad AS b, h2.hat_id AS h2, c.ad AS c, CASE WHEN a.sube_id = c.sube_id THEN 'isik' END AS "_t" FROM sube a JOIN hat h ON h.nereden = a.sube_id JOIN sube b ON b.sube_id = h.nereye JOIN hat h2 ON h2.nereden = b.sube_id JOIN sube c ON c.sube_id = h2.nereye WHERE a.ad = 'Karşıyaka' ORDER BY c.ad
=== Sütunlar
isik: COLUMNS (a.ad AS ilk, b.ad AS ara, || c.ad AS son)
`GRAPH_TABLE` ağdan düz bir tablo çıkarır. Dışarıda `ORDER BY`, `GROUP BY`, `JOIN` her zamanki gibi çalışır.
--- Sonuç
sonuc
```

Arka planda yine JOIN çalışıyor. Ok yönünün ve köşeli parantezin anlamı:

| Yazım | Anlamı |
|---|---|
| `(a IS sube)` | `sube` düğümü, adına `a` dedik |
| `(a IS sube WHERE a.sehir = 'Bursa')` | koşulu düğümün içinde |
| `(a) -[h IS hat]-> (b)` | `a`'dan `b`'ye giden bağ |
| `(a) <-[h IS hat]- (b)` | `b`'den `a`'ya gelen bağ |
| `(a) -[h IS hat]- (b)` | yön önemsiz |
| `-[h IS hat WHERE h.sefer > 10]->` | koşulu bağın içinde |

## Kaç adım olduğunu bilmiyorsan

Bağın ardına `{1,4}` yaz: "en az 1, en çok 4 adım". Sabit sayıda JOIN bunu yapamaz, [[20]]. bölümdeki kendini çağıran `WITH` yapar ama çok daha uzundur. Kadıköy'den Seyhan'a giden yol:

```sql
SELECT *
FROM   GRAPH_TABLE (kargo_agi
         MATCH (a IS sube) (-[h IS hat]-> (d IS sube)){1,4}
         WHERE a.ad = 'Kadıköy'
         COLUMNS (COUNT(h.hat_id)        AS adim,
                  SUM(h.saat)            AS toplam_saat,
                  LISTAGG(d.ad, ' > ')   AS yol))
WHERE  yol LIKE '%Seyhan'
ORDER  BY adim;
```

Tekrarlanan bağ ve düğüm artık tek değer değil bir listedir. Bu yüzden `COUNT`, `SUM`, `LISTAGG` ile toplanır.

Yolu satır satır görmek istersen `ONE ROW PER STEP`:

```sql
SELECT nereden, nereye, saat
FROM   GRAPH_TABLE (kargo_agi
         MATCH (a IS sube) -[h IS hat]->{1,4} (b IS sube)
         WHERE a.ad = 'Kadıköy' AND b.ad = 'Seyhan'
         ONE ROW PER STEP (x, e, y)
         COLUMNS (ELEMENT_NUMBER(e) AS sira, x.ad AS nereden, y.ad AS nereye, e.saat AS saat))
ORDER  BY sira;
```

```tahmin
Aynı sorguda `{1,4}` yerine `{1,8}` yazarsan kaç yol çıkar?
- Yine bir tane, çünkü Seyhan'a tek yol var
* Birden çok, çünkü İkitelli ile Ostim arasında gidip gelen yollar da sayılır
- Hata verir, en çok 5 adıma izin var
kanit: SELECT CASE WHEN COUNT(*) > 1 THEN 'Birden çok, çünkü İkitelli ile Ostim arasında gidip gelen yollar da sayılır' END FROM GRAPH_TABLE (kargo_agi MATCH (a IS sube) -[h IS hat]->{1,8} (b IS sube) WHERE a.ad = 'Kadıköy' AND b.ad = 'Seyhan' COLUMNS (COUNT(h.hat_id) AS adim))
> `MATCH` geçtiği yerden yeniden geçmeyi serbest bırakır. Üst sınırı ihtiyacın kadar tut, en kısasını istiyorsan adıma ya da süreye göre sırala. Üst sınır yazmamak zaten yasak: ORA-40984.
```

## Bir durak kapanırsa

Ostim'de kar var, aktarma merkezi bir gün kapalı. Kadıköy'den hâlâ nerelere ulaşılır? Koşulu ara düğümün içine yazıyoruz:

```sql
SELECT s.ad AS sube,
       CASE WHEN u.ad IS NULL THEN 'ulaşılamıyor' ELSE 'açık' END AS durum
FROM   sube s
LEFT   JOIN (SELECT DISTINCT ad
             FROM   GRAPH_TABLE (kargo_agi
                      MATCH (a IS sube)
                            (-[h IS hat]-> (d IS sube WHERE d.ad <> 'Ostim Aktarma')){1,4}
                            (b IS sube)
                      WHERE a.ad = 'Kadıköy'
                      COLUMNS (b.ad AS ad))) u ON u.ad = s.ad
WHERE  s.sube_id BETWEEN 4 AND 9
ORDER  BY s.sube_id;
```

Yönetim tek noktaya bağlı kalmamak için İkitelli'den Çankaya'ya doğrudan hat açmayı düşünüyor, 11 saat sürecek. Denemesi bir `INSERT`:

```sql
INSERT INTO hat VALUES (15, 2, 6, 0, 11);

SELECT *
FROM   GRAPH_TABLE (kargo_agi
         MATCH (a IS sube) (-[h IS hat]-> (d IS sube)){1,3}
         WHERE a.ad = 'Kadıköy'
         COLUMNS (COUNT(h.hat_id) AS adim, SUM(h.saat) AS toplam_saat, LISTAGG(d.ad, ' > ') AS yol))
WHERE  yol LIKE '%Çankaya'
ORDER  BY toplam_saat;

ROLLBACK;
```

Yeni hat hem yedek hem daha hızlı. `ROLLBACK` ile hat tablosu eski haline döndü, ağ da.

## İki tür düğüm: ortak alıcılar

Düğümler aynı tablodan olmak zorunda değil. Müşteriler bir yanda, alıcılar öbür yanda. Alıcıların tablosu yok ama bir view yeter:

```sql
CREATE OR REPLACE VIEW alici AS
SELECT DISTINCT alici_ad FROM gonderi;

CREATE OR REPLACE PROPERTY GRAPH tanidiklar
  VERTEX TABLES (
    musteri KEY (musteri_id) PROPERTIES (musteri_id, ad),
    alici   KEY (alici_ad)   PROPERTIES (alici_ad)
  )
  EDGE TABLES (
    gonderi AS yolladi KEY (gonderi_id)
      SOURCE      KEY (gonderen_id) REFERENCES musteri (musteri_id)
      DESTINATION KEY (alici_ad)    REFERENCES alici (alici_ad)
      PROPERTIES (gonderi_id)
  );
```

Defne Kitabevi'yle **aynı kişilere** kargo yollayan müşteriler. Okların ikisi de alıcıya bakıyor:

```sql
SELECT diger, COUNT(DISTINCT ortak) AS ortak_alici
FROM   GRAPH_TABLE (tanidiklar
         MATCH (m IS musteri) -[IS yolladi]-> (a IS alici) <-[IS yolladi]- (d IS musteri)
         WHERE m.ad = 'Defne Kitabevi' AND d.musteri_id <> m.musteri_id
         COLUMNS (a.alici_ad AS ortak, d.ad AS diger))
GROUP  BY diger
ORDER  BY ortak_alici DESC, diger
FETCH  FIRST 5 ROWS ONLY;
```

"Bunu alan şunu da aldı" önerileri tam olarak bu kalıptır. Müşteri yerine sepet, alıcı yerine ürün koy.

> [!is] Banka ve sigortada halkalar
> Para A'dan B'ye, B'den C'ye, C'den yeniden A'ya dönüyorsa bir gariplik olabilir. Bunu `(a) -[]-> (b) -[]-> (c) -[]-> (a)` diye yazarsın: aynı ad iki yerde geçince ikisinin aynı düğüm olması istenir. İkinci alıştırma bu.

> [!dikkat] Bağların iki ucunda index olsun
> Her adım, bağ tablosunda `nereden` (ya da ters yönde `nereye`) sütununa göre bir arama demek. Küçük tabloda fark etmez. Milyonlarca bağda bu iki sütuna index koymazsan ([[45]]. bölüm) her adım tabloyu baştan sona okur.

## Ne zaman hangisi

| Soru | Araç |
|---|---|
| Tek üstü olan ağaç: yönetici, kategori | `CONNECT BY` ya da `WITH`, [[20]]. bölüm |
| Adım sayısı belli, bir iki JOIN | düz JOIN |
| Adım sayısı belirsiz, yol önemli, düğüm türleri karışık | `GRAPH_TABLE` |
| Bütün ağın hesabı: en merkezi düğüm, topluluklar | graf algoritmaları, ayrı bir araç (Oracle Graph Server) ister |

## Alıştırmalar

```alistirma 59.1 En az kaç adım?
soru:
Hazır `odev_59_ag` grafında düğüm `sube` (`sube_id`, `ad`), bağ `hat`. Nilüfer'den çıkıp **en çok 4 adımda** ulaşılan her şubeyi ve ona en az kaç adımda ulaşıldığını getir. Sütunlar: `ad`, `adim`. Nilüfer'in kendisi listede olmasın.
ipucu: Önce 1 ile 4 adım arasındaki bütün yolları bul. Aynı şube birkaç yoldan gelir, her şube için en kısasını dışarıda seç.
ipucu: `(a IS sube) -[h IS hat]->{1,4} (b IS sube)`, `COLUMNS` içinde `COUNT(h.hat_id) AS adim`, dışarıda `GROUP BY ad` ve `MIN(adim)`
sart: GRAPH_TABLE => Bu alıştırmada GRAPH_TABLE kullan.
hazirlik:
DROP PROPERTY GRAPH IF EXISTS odev_59_ag;
DROP TABLE IF EXISTS odev_59_h PURGE;
CREATE TABLE odev_59_h (hat_id NUMBER PRIMARY KEY, nereden NUMBER NOT NULL, nereye NUMBER NOT NULL);
INSERT INTO odev_59_h VALUES (1,2,3),(2,3,2),(3,2,4),(4,4,2),(5,2,5),(6,5,2),(7,2,7),(8,7,2),(9,3,6),(10,6,3),(11,3,8),(12,8,3),(13,3,9),(14,9,3),(15,5,6),(16,6,10);
COMMIT;
CREATE PROPERTY GRAPH odev_59_ag VERTEX TABLES (sube KEY (sube_id) PROPERTIES (sube_id, ad)) EDGE TABLES (odev_59_h AS hat KEY (hat_id) SOURCE KEY (nereden) REFERENCES sube (sube_id) DESTINATION KEY (nereye) REFERENCES sube (sube_id) PROPERTIES (hat_id));
cozum:
SELECT ad, MIN(adim) AS adim
FROM   GRAPH_TABLE (odev_59_ag
         MATCH (a IS sube) -[h IS hat]->{1,4} (b IS sube)
         WHERE a.ad = 'Nilüfer' AND b.sube_id <> a.sube_id
         COLUMNS (b.ad AS ad, COUNT(h.hat_id) AS adim))
GROUP  BY ad;
aciklama:
Bu ağda Nilüfer'den Çankaya'ya doğrudan bir hat da var, o yüzden Çankaya bir adımda. Yolların hepsini üretip en kısasını seçtin.
ek:
INSERT INTO odev_59_h VALUES (17, 10, 91);
INSERT INTO odev_59_h VALUES (18, 91, 92);
INSERT INTO odev_59_h VALUES (19, 92, 1);
yanlis: En uzun yolu almak
SELECT ad, MAX(adim) AS adim FROM GRAPH_TABLE (odev_59_ag MATCH (a IS sube) -[h IS hat]->{1,4} (b IS sube) WHERE a.ad = 'Nilüfer' AND b.sube_id <> a.sube_id COLUMNS (b.ad AS ad, COUNT(h.hat_id) AS adim)) GROUP BY ad;
yanlis: Nilüfer'e geri dönmek
SELECT ad, MIN(adim) AS adim FROM GRAPH_TABLE (odev_59_ag MATCH (a IS sube) -[h IS hat]->{1,4} (b IS sube) WHERE a.ad = 'Nilüfer' COLUMNS (b.ad AS ad, COUNT(h.hat_id) AS adim)) GROUP BY ad;
yanlis: Üç adımda durmak
SELECT ad, MIN(adim) AS adim FROM GRAPH_TABLE (odev_59_ag MATCH (a IS sube) -[h IS hat]->{1,3} (b IS sube) WHERE a.ad = 'Nilüfer' AND b.sube_id <> a.sube_id COLUMNS (b.ad AS ad, COUNT(h.hat_id) AS adim)) GROUP BY ad;
```

```alistirma 59.2 Para halkası
soru:
`odev_59_para` grafında düğüm `hesap` (`hesap_id`, `sahip`), bağ `transfer` (`tutar`). Paranın **üç farklı hesap** arasında dönüp başladığı yere geldiği halkaları bul: a → b → c → a. Sütunlar: `h1`, `h2`, `h3` (hesap numaraları). Her halka **bir kez** görünsün, en küçük numara `h1` olsun.
ipucu: Desenin iki ucuna da `a` yazarsan halka kapanır. Aynı halka üç ayrı yerden başlayarak üç kez gelir, birini bırakmak için numaraları karşılaştır.
ipucu: `(a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (a)` ve `a.hesap_id < b.hesap_id AND a.hesap_id < c.hesap_id`
sart: GRAPH_TABLE => Bu alıştırmada GRAPH_TABLE kullan.
hazirlik:
DROP PROPERTY GRAPH IF EXISTS odev_59_para;
DROP TABLE IF EXISTS odev_59_t PURGE;
DROP TABLE IF EXISTS odev_59_hs PURGE;
CREATE TABLE odev_59_hs (hesap_id NUMBER PRIMARY KEY, sahip VARCHAR2(30));
INSERT INTO odev_59_hs VALUES (1,'Lodos Ltd'),(2,'Poyraz AŞ'),(3,'Meltem Ticaret'),(4,'Karayel Yapı'),(5,'Samyeli Gıda'),(6,'Keşişleme Oto'),(7,'Yıldız Tekstil');
CREATE TABLE odev_59_t (transfer_id NUMBER PRIMARY KEY, kimden NUMBER NOT NULL, kime NUMBER NOT NULL, tutar NUMBER);
INSERT INTO odev_59_t VALUES (1,2,3,5000),(2,3,1,4900),(3,1,2,5100),(4,4,5,700),(5,5,4,650),(6,5,7,9000),(7,7,6,8900),(8,6,5,8800),(9,2,6,300),(10,3,4,1200),(11,1,4,80);
COMMIT;
CREATE PROPERTY GRAPH odev_59_para VERTEX TABLES (odev_59_hs AS hesap KEY (hesap_id) PROPERTIES (hesap_id, sahip)) EDGE TABLES (odev_59_t AS transfer KEY (transfer_id) SOURCE KEY (kimden) REFERENCES hesap (hesap_id) DESTINATION KEY (kime) REFERENCES hesap (hesap_id) PROPERTIES (transfer_id, tutar));
cozum:
SELECT h1, h2, h3
FROM   GRAPH_TABLE (odev_59_para
         MATCH (a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (a)
         WHERE a.hesap_id < b.hesap_id AND a.hesap_id < c.hesap_id
         COLUMNS (a.hesap_id AS h1, b.hesap_id AS h2, c.hesap_id AS h3));
aciklama:
4 ile 5 arasındaki gidiş geliş listede yok, çünkü iki adımda kapanıyor. JOIN'le yazsaydın `transfer` tablosunu üç kez kendisine bağlayıp son bağı ilk hesaba geri döndürmen gerekirdi.
ek:
INSERT INTO odev_59_t VALUES (12, 3, 2, 60);
INSERT INTO odev_59_t VALUES (13, 2, 1, 55);
INSERT INTO odev_59_t VALUES (14, 1, 3, 50);
INSERT INTO odev_59_t VALUES (15, 4, 4, 90);
yanlis: Aynı halkayı üç kez yazmak
SELECT h1, h2, h3 FROM GRAPH_TABLE (odev_59_para MATCH (a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (a) COLUMNS (a.hesap_id AS h1, b.hesap_id AS h2, c.hesap_id AS h3));
yanlis: Halkayı kapatmamak
SELECT h1, h2, h3 FROM GRAPH_TABLE (odev_59_para MATCH (a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (d IS hesap) WHERE a.hesap_id < b.hesap_id AND a.hesap_id < c.hesap_id COLUMNS (a.hesap_id AS h1, b.hesap_id AS h2, c.hesap_id AS h3));
yanlis: Numaraları baştan sona sıralı istemek, 5 → 7 → 6 → 5 halkası kaybolur
SELECT h1, h2, h3 FROM GRAPH_TABLE (odev_59_para MATCH (a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (a) WHERE a.hesap_id < b.hesap_id AND b.hesap_id < c.hesap_id COLUMNS (a.hesap_id AS h1, b.hesap_id AS h2, c.hesap_id AS h3));
dogru: Süzmeyi dışarıda yapmak
SELECT * FROM GRAPH_TABLE (odev_59_para
  MATCH (a IS hesap) -[IS transfer]-> (b IS hesap) -[IS transfer]-> (c IS hesap) -[IS transfer]-> (a)
  COLUMNS (a.hesap_id AS h1, b.hesap_id AS h2, c.hesap_id AS h3))
WHERE h1 = LEAST(h1, h2, h3) AND h1 <> h2 AND h2 <> h3 AND h1 <> h3;
```

```alistirma 59.3 Kendi grafın
soru:
"Arkadaşını getir" kampanyası için `odev_59_davet` adında bir property graph oluştur. Düğüm: `odev_59_uye` tablosu (anahtar `uye_id`, özellikler `uye_id`, `ad`), etiketi `uye`. Bağ: `odev_59_d` tablosu (anahtar `davet_id`, özellik `davet_id`), etiketi `davet`. Bağ, **davet edenden** (`eden`) **gelene** (`gelen`) baksın.
ipucu: Önce düğümü, sonra bağı tarif et. Bağın kaynağı davet eden, hedefi gelen. Tablo adı ile etiket farklı olduğu için etiketi ayrıca yaz.
ipucu: `odev_59_uye KEY (uye_id) LABEL uye PROPERTIES (uye_id, ad)` ve `SOURCE KEY (eden) REFERENCES … DESTINATION KEY (gelen) REFERENCES …`
tur: NESNE
nesne: ODEV_59_DAVET
hazirlik:
DROP PROPERTY GRAPH IF EXISTS odev_59_davet;
DROP TABLE IF EXISTS odev_59_d PURGE;
DROP TABLE IF EXISTS odev_59_uye PURGE;
CREATE TABLE odev_59_uye (uye_id NUMBER PRIMARY KEY, ad VARCHAR2(30));
INSERT INTO odev_59_uye VALUES (1,'Ayşe'),(2,'Burak'),(3,'Cansu'),(4,'Doruk'),(5,'Esra'),(6,'Ferit');
CREATE TABLE odev_59_d (davet_id NUMBER PRIMARY KEY, eden NUMBER NOT NULL REFERENCES odev_59_uye, gelen NUMBER NOT NULL REFERENCES odev_59_uye);
INSERT INTO odev_59_d VALUES (1,1,2),(2,1,3),(3,2,4),(4,4,5);
COMMIT;
cozum:
CREATE OR REPLACE PROPERTY GRAPH odev_59_davet
  VERTEX TABLES (
    odev_59_uye KEY (uye_id)
      LABEL uye PROPERTIES (uye_id, ad)
  )
  EDGE TABLES (
    odev_59_d KEY (davet_id)
      SOURCE      KEY (eden)  REFERENCES odev_59_uye (uye_id)
      DESTINATION KEY (gelen) REFERENCES odev_59_uye (uye_id)
      LABEL davet PROPERTIES (davet_id)
  );
aciklama:
Ayşe iki kişiyi doğrudan, iki kişiyi de onların üzerinden getirmiş oldu. Kampanyada "zincirdeki herkes için puan" istenirse `{1,5}` yetiyor.
yanlis: Okun yönünü ters kurmak
CREATE OR REPLACE PROPERTY GRAPH odev_59_davet
  VERTEX TABLES (odev_59_uye KEY (uye_id) LABEL uye PROPERTIES (uye_id, ad))
  EDGE TABLES (odev_59_d KEY (davet_id) SOURCE KEY (gelen) REFERENCES odev_59_uye (uye_id) DESTINATION KEY (eden) REFERENCES odev_59_uye (uye_id) LABEL davet PROPERTIES (davet_id));
yanlis: Etiketi vermemek
CREATE OR REPLACE PROPERTY GRAPH odev_59_davet
  VERTEX TABLES (odev_59_uye KEY (uye_id) PROPERTIES (uye_id, ad))
  EDGE TABLES (odev_59_d KEY (davet_id) SOURCE KEY (eden) REFERENCES odev_59_uye (uye_id) DESTINATION KEY (gelen) REFERENCES odev_59_uye (uye_id) PROPERTIES (davet_id));
test:
esit('Ayşe''nin doğrudan getirdikleri', say(q'[SELECT COUNT(*) FROM GRAPH_TABLE (odev_59_davet MATCH (a IS uye) -[d IS davet]-> (b IS uye) WHERE a.ad = 'Ayşe' COLUMNS (b.ad AS ad, d.davet_id AS no))]'), 2);
esit('Zincirdeki herkes', say(q'[SELECT COUNT(DISTINCT ad) FROM GRAPH_TABLE (odev_59_davet MATCH (a IS uye) -[d IS davet]->{1,5} (b IS uye) WHERE a.uye_id = 1 COLUMNS (b.ad AS ad))]'), 4);
---
esit('Esra''yı kim getirdi?', say(q'[SELECT uye_id FROM GRAPH_TABLE (odev_59_davet MATCH (a IS uye) -[d IS davet]-> (b IS uye) WHERE b.ad = 'Esra' COLUMNS (a.uye_id AS uye_id))]'), 4);
dogru: Etiketi AS ile vermek
CREATE OR REPLACE PROPERTY GRAPH odev_59_davet
  VERTEX TABLES (odev_59_uye AS uye KEY (uye_id) PROPERTIES (uye_id, ad))
  EDGE TABLES (odev_59_d AS davet KEY (davet_id) SOURCE KEY (eden) REFERENCES uye (uye_id) DESTINATION KEY (gelen) REFERENCES uye (uye_id) PROPERTIES (davet_id));
```
