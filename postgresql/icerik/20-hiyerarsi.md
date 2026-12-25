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
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", 'g' || kat AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip WHERE kat = 1 ORDER BY kat, calisan_id
=== Ona bağlı olanlar
isik: JOIN   ekip e ON c.yonetici_id = e.calisan_id || e.kat + 1
Alttaki parçada `ekip`, **son turda bulunan satırlar** demek. Şu an orada yalnızca Tarık var. Yöneticisi Tarık olanlar gelir: 2. kat.
--- 2. kat eklendi
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", 'g' || kat AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip WHERE kat <= 2 ORDER BY kat, calisan_id
=== Aynı kural tekrar işler
isik: JOIN   ekip e ON c.yonetici_id = e.calisan_id
Şimdi `ekip`'te 2. kattakiler var. Yöneticisi onlardan biri olanlar gelir: 3. kat.
--- 3. kat eklendi
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", 'g' || kat AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip  ORDER BY kat, calisan_id
=== Yeni satır gelmeyince durur
isik: FROM   ekip
Kuryelerin altında kimse yok, dördüncü tur boş döner ve iş biter. Bütün turların satırları `ekip` adıyla en alttaki sorguya kalır.
--- Sonuç
WITH RECURSIVE ekip AS (SELECT calisan_id, ad, gorev, yonetici_id, 1 AS kat FROM calisan WHERE calisan_id = 101 UNION ALL SELECT c.calisan_id, c.ad, c.gorev, c.yonetici_id, e.kat + 1 FROM calisan c JOIN ekip e ON c.yonetici_id = e.calisan_id) SELECT calisan_id AS "_k", 'g' || kat AS "_t", kat, calisan_id, ad, gorev, yonetici_id FROM ekip  ORDER BY kat, calisan_id
```

`RECURSIVE` kelimesini unutursan PostgreSQL kutunun içinde kendi adını tanımaz:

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

Yukarıdaki sonuç kat kat dizildi: önce bütün 2. kat, sonra bütün 3. kat. Ağaç gibi göstermek için bir dalı sonuna kadar inip yanındakine geçmek gerekir. `SEARCH DEPTH FIRST` bu sırayı senin için bir sütuna yazar. Kat numarasıyla da girinti yaparsın:

```sql satir=12
WITH RECURSIVE ekip AS (
  SELECT calisan_id, ad, soyad, gorev, 1 AS kat, ad::text AS yol
  FROM   calisan
  WHERE  yonetici_id IS NULL
  UNION ALL
  SELECT c.calisan_id, c.ad, c.soyad, c.gorev, e.kat + 1, e.yol || ' / ' || c.ad
  FROM   calisan c
  JOIN   ekip e ON c.yonetici_id = e.calisan_id
)
SEARCH DEPTH FIRST BY ad SET sira
SELECT REPEAT(' ', 4 * (kat - 1)) || ad || ' ' || soyad AS kisi,
       gorev,
       yol,
       NOT EXISTS (SELECT 1 FROM calisan a
                   WHERE  a.yonetici_id = ekip.calisan_id) AS en_alt_mi
FROM   ekip
ORDER  BY sira;
```

- `yol` sütununu biz taşıdık: her turda üsttekinin yoluna kendi adını ekledik. İnerken istediğin hesabı böyle taşırsın: yol, çarpım, toplam maliyet.
- `BY ad`, aynı kişinin altındaki **kardeşleri** ada göre dizer.
- `SEARCH BREADTH FIRST` yazarsan sıra kat kat olur.
- `en_alt_mi`, altında kimse yoksa doğrudur.

> [!dikkat] Üst ve alt parçanın tipi aynı olmalı
> `ad` sütunu `varchar(30)`, birleştirilmiş yol ise sınırsız metin. `ad::text` yazmasaydık PostgreSQL "recursive query column has type character varying(30) in non-recursive term but type character varying overall" diye durdururdu. Taşıdığın metni ilk parçada `::text` yap.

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

Takvim çıkarırken, hareket olmayan günleri de göstermek için yoktan satır üretmek gerekir. PostgreSQL'de bunun hazır fonksiyonu var: `generate_series(ilk, son)`.

```sql
SELECT DATE '2026-03-16' + n AS gun, COUNT(g.gonderi_id) AS kargo
FROM   generate_series(0, 6) AS n
LEFT JOIN gonderi g ON g.kabul_tarihi::date = DATE '2026-03-16' + n
GROUP  BY n
ORDER  BY gun;
```

Kargo gelmeyen günler de 0 ile listede. `gonderi` tablosundan başlasaydın o günler hiç görünmezdi.

Fonksiyon tarih ve adım da alır. Sonuç tarih değil, saatli gelir, `::date` ile kesersin:

```sql
SELECT gun::date
FROM   generate_series(DATE '2026-01-01', DATE '2026-04-01', INTERVAL '1 month') AS gun;
```

## Veri bozuksa: döngü

A'nın yöneticisi B, B'nin yöneticisi A yazılmışsa turlar hiç boş dönmez ve sorgu **kendiliğinden durmaz**. `CYCLE` geçtiği yerleri aklında tutar, aynı satıra ikinci kere gelince işaretleyip o daldan vazgeçer:

```sql
WITH RECURSIVE bag (kisi, amir) AS (
  VALUES ('Ali', 'Banu'), ('Banu', 'Cem'), ('Cem', 'Ali')
),
zincir AS (
  SELECT kisi, amir, 1 AS kat FROM bag WHERE kisi = 'Ali'
  UNION ALL
  SELECT b.kisi, b.amir, z.kat + 1
  FROM   bag b
  JOIN   zincir z ON b.kisi = z.amir
)
CYCLE kisi SET dongu USING gecilenler
SELECT kat, kisi, amir, dongu
FROM   zincir
ORDER  BY kat;
```

Dördüncü satırda yine Ali'ye geldik, `dongu` doğru oldu ve sorgu bitti. Takılan bir sorguyu DBeaver'da kırmızı kare düğmesiyle durdurursun.

> [!bilgi] CONNECT BY'dan geliyorsan
> Oracle'daki `CONNECT BY` PostgreSQL'de yok. Karşılıkları:
>
> - `START WITH` koşulu: üst parçanın `WHERE`'i.
> - `CONNECT BY PRIOR`: alt parçanın `JOIN ... ON` satırı.
> - `LEVEL`: kendin taşıdığın `kat` sütunu.
> - `SYS_CONNECT_BY_PATH` ve `CONNECT_BY_ROOT`: taşıdığın `yol` ve `kok` sütunları.
> - `ORDER SIBLINGS BY`: `SEARCH DEPTH FIRST BY`.
> - `NOCYCLE`: `CYCLE ... SET ... USING ...`.
> - `CONNECT BY LEVEL <= 7` ile satır üretmek: `generate_series(1, 7)`.

```tahmin
En alttaki sorguya, yani `FROM ekip`'in arkasına `WHERE gorev <> 'Şube Müdürü'` yazarsan, şube müdürlerinin **altındaki** kuryeler ne olur?
* Kalırlar, yalnızca müdürlerin kendi satırı gider
- Müdürlerle birlikte bütün dal gider
- PostgreSQL hata verir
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
ipucu: Günler: `SELECT DATE '2026-03-01' + n AS gun FROM generate_series(0, 25) AS n`. Karşılaştırırken `g.kabul_tarihi::date`.
cozum:
SELECT gun
FROM  (SELECT DATE '2026-03-01' + n AS gun
       FROM   generate_series(0, 25) AS n) t
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi::date = t.gun);
yanlis: Saatler yüzünden hiçbir gün eşleşmemiş, bütün günler boş görünüyor. `g.kabul_tarihi::date` kullan.
SELECT gun FROM (SELECT DATE '2026-03-01' + n AS gun FROM generate_series(0, 25) AS n) t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi = t.gun)
yanlis: Tam tersi: kargo **olan** günler.
SELECT gun FROM (SELECT DATE '2026-03-01' + n AS gun FROM generate_series(0, 25) AS n) t WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi::date = t.gun)
yanlis: 26 Mart eksik ya da bir gün fazla. `generate_series(0, 25)` tam 26 satır verir.
SELECT gun FROM (SELECT DATE '2026-03-01' + n AS gun FROM generate_series(0, 26) AS n) t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi::date = t.gun)
```
