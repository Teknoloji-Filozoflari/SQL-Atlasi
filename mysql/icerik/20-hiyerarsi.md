---
no: 20
ad: Hiyerarşi: ağaç gibi veriyi gezmek
kisim: 3
ozet: Kim kime bağlı? WITH RECURSIVE ile patrondan kuryeye inmek, kuryeden patrona çıkmak.
---
Bazı tablolar kendine bakar. `calisan` tablosunda her kişinin `yonetici_id` değeri, yine aynı tabloda bir `calisan_id`'dir. `sube` tablosunda `ust_sube_id` da öyle. Bu, bir **ağaç** demektir: tepede bir kişi, altında dallar.

`JOIN` ile bir kat inersin. Kaç kat olduğunu bilmiyorsan? O zaman kendi kendini çağıran bir `WITH` yazarsın: `WITH RECURSIVE`. İlk parça kökü verir, ikinci parça her turda bir kat ekler.

```sahne Tarık Bozdağ'ın ekibi, kat kat
WITH RECURSIVE ekip AS (
  SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat
  FROM   calisan
  WHERE  calisan_id = 101
  UNION ALL
  SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1
  FROM   calisan c
  JOIN   ekip e ON c.yonetici_id = e.calisan_id
)
SELECT kat, calisan_id, ad, gorev, yonetici_id
FROM   ekip
ORDER  BY kat, calisan_id
=== Nereden başlıyoruz?
isik: SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat || WHERE  calisan_id = 101
`UNION ALL`'un üstündeki parça bir kere çalışır ve kökü seçer. Bölge müdürü Tarık, 1. kat.
--- 1. kat
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", CONCAT('g', kat) AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip WHERE kat = 1 ORDER BY kat, calisan_id
=== Ona bağlı olanlar
isik: JOIN   ekip e ON c.yonetici_id = e.calisan_id || e.kat + 1
Alttaki parçada `ekip`, **son turda bulunan satırlar** demek. Şu an orada yalnızca Tarık var. Yöneticisi Tarık olanlar gelir: 2. kat.
--- 2. kat eklendi
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", CONCAT('g', kat) AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip WHERE kat <= 2 ORDER BY kat, calisan_id
=== Aynı kural tekrar işler
isik: JOIN   ekip e ON c.yonetici_id = e.calisan_id
Şimdi `ekip`'te 2. kattakiler var. Yöneticisi onlardan biri olanlar gelir: 3. kat.
--- 3. kat eklendi
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", CONCAT('g', kat) AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip  ORDER BY kat, calisan_id
=== Yeni satır gelmeyince durur
isik: FROM   ekip
Kuryelerin altında kimse yok, dördüncü tur boş döner ve iş biter. Bütün turların satırları `ekip` adıyla en alttaki sorguya kalır.
--- Sonuç
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", CONCAT('g', kat) AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip  ORDER BY kat, calisan_id
```

`RECURSIVE` kelimesini unutursan MySQL kutunun içinde kendi adını tanımaz:

```sql hata
WITH ekip AS (
  SELECT calisan_id, 1 AS kat FROM calisan WHERE calisan_id = 101
  UNION ALL
  SELECT c.calisan_id, e.kat + 1
  FROM   calisan c
  JOIN   ekip e ON c.yonetici_id = e.calisan_id
)
SELECT * FROM ekip;
```

## Ağaç gibi göstermek

Yukarıdaki sonuç kat kat dizildi: önce bütün 2. kat, sonra bütün 3. kat. Ağaç gibi göstermek için bir dalı sonuna kadar inip yanındakine geçmek gerekir. Her satıra kökten kendisine kadar olan **yolu** yazıp ona göre sıralarsan tam bu olur. Kat numarasıyla da girinti yaparsın:

```sql satir=12
WITH RECURSIVE ekip AS (
  SELECT calisan_id, ad, soyad, gorev, 1 AS kat, CAST(ad AS CHAR(200)) AS yol
  FROM   calisan
  WHERE  yonetici_id IS NULL
  UNION ALL
  SELECT c.calisan_id, c.ad, c.soyad, c.gorev, e.kat + 1, CONCAT(e.yol, ' / ', c.ad)
  FROM   calisan c
  JOIN   ekip e ON c.yonetici_id = e.calisan_id
)
SELECT CONCAT(REPEAT(' ', 4 * (kat - 1)), ad, ' ', soyad) AS kisi,
       gorev,
       yol,
       NOT EXISTS (SELECT 1 FROM calisan a
                   WHERE  a.yonetici_id = ekip.calisan_id) AS en_alt_mi
FROM   ekip
ORDER  BY yol;
```

- `yol` sütununu biz taşıdık: her turda üsttekinin yoluna kendi adını ekledik. İnerken istediğin hesabı böyle taşırsın: yol, çarpım, toplam maliyet.
- `ORDER BY yol`, bir dalı bitirmeden yanındakine geçmez. Aynı kişinin altındaki **kardeşler** ada göre dizilir.
- `ORDER BY kat, ad` yazarsan sıra kat kat olur.
- `en_alt_mi`, altında kimse yoksa 1'dir.

PostgreSQL ve Oracle'daki `SEARCH DEPTH FIRST` MySQL'de yok, bu sıralama onun yerini tutar.

> [!dikkat] Sütunun genişliğini ilk parça belirler
> `ad` sütunu 30 harflik. İlk parçada düz `ad AS yol` yazsaydın `yol` da 30 harflik olurdu, ikinci ya da üçüncü katta MySQL "Data too long for column 'yol'" diye dururdu. Taşıdığın metne ilk parçada `CAST(... AS CHAR(200))` ile yer aç.

## Yukarı çıkmak

Bağlantıyı ters çevirirsen yön değişir. Şimdi elindeki satırın **yöneticisini** arıyorsun:

```sql
WITH RECURSIVE zincir AS (
  SELECT ad, soyad, gorev, yonetici_id, 1 AS kat
  FROM   calisan
  WHERE  calisan_id = 112
  UNION ALL
  SELECT c.ad, c.soyad, c.gorev, c.yonetici_id, z.kat + 1
  FROM   calisan c
  JOIN   zincir z ON c.calisan_id = z.yonetici_id
)
SELECT kat, ad, soyad, gorev
FROM   zincir
ORDER  BY kat;
```

Oya Demirtaş'tan genel müdüre kadar bütün zincir.

> [!bilgi] Yönü nasıl aklında tutarsın?
> `ON` satırını "**yeni** satırın ... = **elimdekinin** ..." diye oku. `c.yonetici_id = e.calisan_id`: yöneticisi elimdeki kişi olanlar. Aşağı. `c.calisan_id = z.yonetici_id`: elimdekinin yöneticisi olan kişi. Yukarı.

## Satır üretmek

Takvim çıkarırken, hareket olmayan günleri de göstermek için yoktan satır üretmek gerekir. Aynı yöntem ağaç olmadan da çalışır, her turda bir öncekine bir gün eklersin:

```sql
WITH RECURSIVE gunler (gun) AS (
  SELECT DATE '2026-03-16'
  UNION ALL
  SELECT gun + INTERVAL 1 DAY FROM gunler
  WHERE  gun < DATE '2026-03-22'
)
SELECT d.gun, COUNT(g.gonderi_id) AS kargo
FROM   gunler d
LEFT   JOIN gonderi g ON DATE(g.kabul_tarihi) = d.gun
GROUP  BY d.gun
ORDER  BY d.gun;
```

Kargo gelmeyen günler de 0 ile listede. `gonderi` tablosundan başlasaydın o günler hiç görünmezdi.

Adımı sen seçersin. Aybaşları için `INTERVAL 1 MONTH` ekle:

```sql
WITH RECURSIVE aylar (ay) AS (
  SELECT DATE '2026-01-01'
  UNION ALL
  SELECT ay + INTERVAL 1 MONTH FROM aylar
  WHERE  ay < DATE '2026-04-01'
)
SELECT ay FROM aylar;
```

## Veri bozuksa: döngü

A'nın yöneticisi B, B'nin yöneticisi A yazılmışsa turlar hiç boş dönmez. MySQL 1000 turdan sonra "Recursive query aborted after 1001 iterations" hatasıyla keser, sen de hiçbir satır göremezsin. Döngüyü bulmak için geçtiğin yerleri bir sütunda taşı, aynı kişiye ikinci kere gelince işaretle ve o daldan vazgeç:

```sql
WITH RECURSIVE bag (kisi, amir) AS (
  VALUES ROW('Ali', 'Banu'), ROW('Banu', 'Cem'), ROW('Cem', 'Ali')
),
zincir AS (
  SELECT kisi, amir, 1 AS kat, CAST(kisi AS CHAR(200)) AS gecilen, 0 AS dongu
  FROM   bag
  WHERE  kisi = 'Ali'
  UNION ALL
  SELECT b.kisi, b.amir, z.kat + 1, CONCAT(z.gecilen, ',', b.kisi),
         FIND_IN_SET(b.kisi, z.gecilen) > 0
  FROM   bag b
  JOIN   zincir z ON b.kisi = z.amir
  WHERE  z.dongu = 0
)
SELECT kat, kisi, amir, dongu
FROM   zincir
ORDER  BY kat;
```

`FIND_IN_SET(kişi, liste)` virgüllü listede kişinin kaçıncı olduğunu söyler, yoksa 0 verir. Dördüncü satırda yine Ali'ye geldik, `dongu` 1 oldu ve `WHERE z.dongu = 0` o daldan devam etmedi. Uzun süren bir sorguyu DBeaver'da kırmızı kare düğmesiyle durdurursun.

> [!bilgi] CONNECT BY'dan geliyorsan
> Oracle'daki `CONNECT BY` MySQL'de yok. Karşılıkları:
>
> - `START WITH` koşulu: üst parçanın `WHERE`'i.
> - `CONNECT BY PRIOR`: alt parçanın `JOIN ... ON` satırı.
> - `LEVEL`: kendin taşıdığın `kat` sütunu.
> - `SYS_CONNECT_BY_PATH` ve `CONNECT_BY_ROOT`: taşıdığın `yol` ve `kok` sütunları.
> - `ORDER SIBLINGS BY`: `ORDER BY yol`.
> - `NOCYCLE`: taşıdığın `gecilen` listesi ve `dongu` işareti.
> - `CONNECT BY LEVEL <= 7` ile satır üretmek: bir sayıyı 1'den 7'ye kadar birer artıran `WITH RECURSIVE`.

```tahmin
En alttaki sorguya, yani `FROM ekip`'in arkasına `WHERE gorev <> 'Şube Müdürü'` yazarsan, şube müdürlerinin **altındaki** kuryeler ne olur?
* Kalırlar, yalnızca müdürlerin kendi satırı gider
- Müdürlerle birlikte bütün dal gider
- MySQL hata verir
> En alttaki `WHERE` ağaç kurulduktan **sonra** süzer. Bütün dalı kesmek istiyorsan koşulu kutunun içine, `UNION ALL`'un altındaki parçaya yaz: müdür hiç bulunmaz, altındakilere de inilmez.
```

```alistirma 20.1 Şube ağacı
Genel Merkez'den (üstü olmayan şube) başlayarak bütün şubelerin `ad` değerini ve kaçıncı katta olduğunu (`kat`) getir.
ipucu: Önce kökü veren parçayı yaz, sonra `UNION ALL` ile bir kat inen parçayı. Kök, üstü olmayan şubedir.
ipucu: Üst parça: `SELECT sube_id, ad, 1 AS kat FROM sube WHERE ust_sube_id IS NULL`. Alt parça: `JOIN agac a ON s.ust_sube_id = a.sube_id`, kat için `a.kat + 1`.
cozum:
WITH RECURSIVE agac AS (
  SELECT sube_id, ad, 1 AS kat
  FROM   sube
  WHERE  ust_sube_id IS NULL
  UNION ALL
  SELECT s.sube_id, s.ad, a.kat + 1
  FROM   sube s
  JOIN   agac a ON s.ust_sube_id = a.sube_id
)
SELECT ad, kat
FROM   agac;
ek:
sube sube_id=951 ad='Alt şube' ust_sube_id=10
sube sube_id=952 ad='Altın altı' ust_sube_id=951
yanlis: Üst parçada koşul olmayınca **her** şube kök sayılır ve satırlar katlanır.
WITH RECURSIVE agac AS (SELECT sube_id, ad, 1 AS kat FROM sube UNION ALL SELECT s.sube_id, s.ad, a.kat + 1 FROM sube s JOIN agac a ON s.ust_sube_id = a.sube_id) SELECT ad, kat FROM agac
yanlis: Yalnızca merkez geldi. `ON` ters: yukarı çıkmaya çalışıyorsun ama en tepedesin.
WITH RECURSIVE agac AS (SELECT sube_id, ust_sube_id, ad, 1 AS kat FROM sube WHERE ust_sube_id IS NULL UNION ALL SELECT s.sube_id, s.ust_sube_id, s.ad, a.kat + 1 FROM sube s JOIN agac a ON s.sube_id = a.ust_sube_id) SELECT ad, kat FROM agac
yanlis: Kat hep 1 kalmış. Alt parçada üsttekinin katına bir ekle: `a.kat + 1`.
WITH RECURSIVE agac AS (SELECT sube_id, ad, 1 AS kat FROM sube WHERE ust_sube_id IS NULL UNION ALL SELECT s.sube_id, s.ad, 1 FROM sube s JOIN agac a ON s.ust_sube_id = a.sube_id) SELECT ad, kat FROM agac
```

```alistirma 20.2 Oya'nın patronları
112 numaralı çalışanın **üstlerini** getir (kendisi hariç): `ad`, `soyad`, `gorev`.
ipucu: Bu sefer aşağı değil **yukarı** çıkıyorsun: elindeki satırın yöneticisini arıyorsun. Kendisi birinci katta.
ipucu: Alt parça `JOIN zincir z ON c.calisan_id = z.yonetici_id`. Kendisini atmak için en altta `WHERE kat > 1`.
cozum:
WITH RECURSIVE zincir AS (
  SELECT ad, soyad, gorev, yonetici_id, 1 AS kat
  FROM   calisan
  WHERE  calisan_id = 112
  UNION ALL
  SELECT c.ad, c.soyad, c.gorev, c.yonetici_id, z.kat + 1
  FROM   calisan c
  JOIN   zincir z ON c.calisan_id = z.yonetici_id
)
SELECT ad, soyad, gorev
FROM   zincir
WHERE  kat > 1;
ek:
UPDATE calisan SET yonetici_id = 106 WHERE calisan_id IN (111, 113);
UPDATE calisan SET yonetici_id = 104 WHERE calisan_id = 105
yanlis: Oya'nın kendisi de listede. En altta `WHERE kat > 1` ekle.
WITH RECURSIVE z AS (SELECT ad, soyad, gorev, yonetici_id FROM calisan WHERE calisan_id = 112 UNION ALL SELECT c.ad, c.soyad, c.gorev, c.yonetici_id FROM calisan c JOIN z ON c.calisan_id = z.yonetici_id) SELECT ad, soyad, gorev FROM z
yanlis: Yalnızca bir üstü gelmiş, sonuna kadar çıkman gerekiyor.
SELECT ad, soyad, gorev FROM calisan WHERE calisan_id = (SELECT yonetici_id FROM calisan WHERE calisan_id = 112)
```

```alistirma 20.3 Kimin altında kaç kişi?
İki bölge müdürünün (`gorev = 'Bölge Müdürü'`) `ad` değerini ve altlarında, bütün katlar dahil, kaç kişi çalıştığını (`ekip`) getir. Müdürün kendisi sayılmasın.
ipucu: İki müdürü kök yap, iki ağaç kurulsun. Kökün adını her turda aşağı taşırsan en sonda kök başına sayabilirsin.
ipucu: Üst parçada `ad AS kok, 1 AS kat`, alt parçada `a.kok, a.kat + 1`, en altta `WHERE kat > 1 GROUP BY kok`.
cozum:
WITH RECURSIVE agac AS (
  SELECT calisan_id, ad AS kok, 1 AS kat
  FROM   calisan
  WHERE  gorev = 'Bölge Müdürü'
  UNION ALL
  SELECT c.calisan_id, a.kok, a.kat + 1
  FROM   calisan c
  JOIN   agac a ON c.yonetici_id = a.calisan_id
)
SELECT kok AS ad, COUNT(*) AS ekip
FROM   agac
WHERE  kat > 1
GROUP  BY kok;
yanlis: Müdürlerin kendisi de sayılmış, sayılar birer fazla.
WITH RECURSIVE a AS (SELECT calisan_id, ad AS kok FROM calisan WHERE gorev = 'Bölge Müdürü' UNION ALL SELECT c.calisan_id, a.kok FROM calisan c JOIN a ON c.yonetici_id = a.calisan_id) SELECT kok AS ad, COUNT(*) AS ekip FROM a GROUP BY kok
yanlis: Yalnızca doğrudan bağlı olanlar sayılmış. Alt katlar için `WITH RECURSIVE` gerekir.
SELECT y.ad, COUNT(*) AS ekip FROM calisan y JOIN calisan c ON c.yonetici_id = y.calisan_id WHERE y.gorev = 'Bölge Müdürü' GROUP BY y.ad
```

```alistirma 20.4 Boş günler
Mart 2026'nın 1'inden 26'sına kadar, **hiç kargo kabul edilmemiş** günleri (`gun`) getir.
ipucu: Önce 26 günü üret, sonra her gün için sor: o gün kabul edilmiş kargo var mı?
ipucu: Günler: `SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM gunler WHERE gun < DATE '2026-03-26'`. Karşılaştırırken `DATE(g.kabul_tarihi)`.
cozum:
WITH RECURSIVE gunler (gun) AS (
  SELECT DATE '2026-03-01'
  UNION ALL
  SELECT gun + INTERVAL 1 DAY FROM gunler
  WHERE  gun < DATE '2026-03-26'
)
SELECT gun
FROM   gunler t
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE DATE(g.kabul_tarihi) = t.gun);
yanlis: Saatler yüzünden hiçbir gün eşleşmemiş, bütün günler boş görünüyor. `DATE(g.kabul_tarihi)` kullan.
WITH RECURSIVE t (gun) AS (SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM t WHERE gun < DATE '2026-03-26') SELECT gun FROM t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi = t.gun)
yanlis: Tam tersi: kargo **olan** günler.
WITH RECURSIVE t (gun) AS (SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM t WHERE gun < DATE '2026-03-26') SELECT gun FROM t WHERE EXISTS (SELECT 1 FROM gonderi g WHERE DATE(g.kabul_tarihi) = t.gun)
yanlis: 27 Mart da gelmiş. Durma koşulu, eklemeden **önceki** güne bakar: `gun < DATE '2026-03-26'` tam 26'sında durur, `<=` bir gün fazla üretir.
WITH RECURSIVE t (gun) AS (SELECT DATE '2026-03-01' UNION ALL SELECT gun + INTERVAL 1 DAY FROM t WHERE gun <= DATE '2026-03-26') SELECT gun FROM t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE DATE(g.kabul_tarihi) = t.gun)
```
