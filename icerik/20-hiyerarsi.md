---
no: 20
ad: Hiyerarşi: ağaç gibi veriyi gezmek
kisim: 3
ozet: Kim kime bağlı? CONNECT BY ile patrondan kuryeye inmek, kuryeden patrona çıkmak.
---
Bazı tablolar kendine bakar. `calisan` tablosunda her kişinin `yonetici_id` değeri, yine aynı tabloda bir `calisan_id`'dir. `sube` tablosunda `ust_sube_id` da öyle. Bu, bir **ağaç** demektir: tepede bir kişi, altında dallar.

`JOIN` ile bir kat inersin. Kaç kat olduğunu bilmiyorsan? O zaman `CONNECT BY`.

```sahne Tarık Bozdağ'ın ekibi, kat kat
SELECT LEVEL AS kat, calisan_id, ad, gorev, yonetici_id
FROM   calisan
START WITH calisan_id = 101
CONNECT BY PRIOR calisan_id = yonetici_id
=== Nereden başlıyoruz?
isik: START WITH calisan_id = 101
`START WITH` kökü seçer. Bölge müdürü Tarık, 1. kat.
--- 1. kat
SELECT calisan_id AS "_k", 'g1' AS "_t", LEVEL AS kat, calisan_id, ad, gorev, yonetici_id FROM calisan WHERE LEVEL = 1 START WITH calisan_id = 101 CONNECT BY PRIOR calisan_id = yonetici_id
=== Ona bağlı olanlar
isik: CONNECT BY PRIOR calisan_id = yonetici_id
`PRIOR` "bir üst kattaki satırın" demek. **Üsttekinin** `calisan_id`'si, **bu satırın** `yonetici_id`'sine eşitse alta eklenir. Yöneticisi 101 olanlar: 2. kat.
--- 2. kat eklendi
SELECT calisan_id AS "_k", 'g' || LEVEL AS "_t", LEVEL AS kat, calisan_id, ad, gorev, yonetici_id FROM calisan WHERE LEVEL <= 2 START WITH calisan_id = 101 CONNECT BY PRIOR calisan_id = yonetici_id ORDER BY LEVEL, calisan_id
=== Aynı kural tekrar işler
isik: CONNECT BY PRIOR calisan_id = yonetici_id
Şimdi 2. kattakiler "üst" oldu. Yöneticisi 105, 106 ya da 107 olanlar gelir: 3. kat. Kimse bulunamayınca durur.
--- 3. kat eklendi
SELECT calisan_id AS "_k", 'g' || LEVEL AS "_t", LEVEL AS kat, calisan_id, ad, gorev, yonetici_id FROM calisan START WITH calisan_id = 101 CONNECT BY PRIOR calisan_id = yonetici_id ORDER BY LEVEL, calisan_id
=== Sonuç ağaç sırasıyla gelir
Oracle bir dalı sonuna kadar iner, sonra yanındakine geçer. Herkes yöneticisinin hemen altındadır.
--- Sonuç
SELECT calisan_id AS "_k", 'g' || LEVEL AS "_t", LEVEL AS kat, calisan_id, ad, gorev, yonetici_id FROM calisan START WITH calisan_id = 101 CONNECT BY PRIOR calisan_id = yonetici_id
```

## Ağaç gibi göstermek

`LEVEL` kaçıncı katta olduğunu söyler. Onunla girinti yaparsan sonuç gerçek bir ağaca benzer:

```sql satir=12
SELECT LPAD(' ', 4 * (LEVEL - 1)) || ad || ' ' || soyad AS kisi,
       gorev,
       SYS_CONNECT_BY_PATH(ad, ' / ')                   AS yol,
       CONNECT_BY_ISLEAF                                AS en_alt_mi
FROM   calisan
START  WITH yonetici_id IS NULL
CONNECT BY PRIOR calisan_id = yonetici_id
ORDER  SIBLINGS BY ad;
```

- `SYS_CONNECT_BY_PATH` kökten buraya kadar olan yolu yazar.
- `CONNECT_BY_ISLEAF`, altında kimse yoksa 1'dir.
- `ORDER SIBLINGS BY` yalnızca **kardeşleri** sıralar. Düz `ORDER BY` yazarsan ağaç bozulur.
- `CONNECT_BY_ROOT ad` satırın hangi kökten geldiğini verir.

## Yukarı çıkmak

`PRIOR` kelimesini diğer tarafa koyarsan yön değişir: "üstteki satırın yöneticisi, bu satırın kendisi".

```sql
SELECT LEVEL AS kat, ad, soyad, gorev
FROM   calisan
START  WITH calisan_id = 112
CONNECT BY calisan_id = PRIOR yonetici_id;
```

Oya Demirtaş'tan genel müdüre kadar bütün zincir.

> [!bilgi] PRIOR'u nasıl aklında tutarsın?
> `PRIOR` hangi sütunun yanındaysa, o değer **elindeki** satırdan alınır ve yeni satırlarda aranır. `PRIOR calisan_id`: elimdekinin numarası kimin yöneticisi? Aşağı. `PRIOR yonetici_id`: elimdekinin yöneticisi kim? Yukarı.

## Aynı iş, standart SQL ile

`CONNECT BY` yalnızca Oracle'da vardır (ve birkaç benzerinde). Bütün veritabanlarında çalışan yol, kendi kendini çağıran `WITH`'tir. İlk parça kökü verir, ikinci parça her turda bir kat ekler:

```sql
WITH ekip (calisan_id, ad, kat) AS (
  SELECT calisan_id, ad, 1
  FROM   calisan
  WHERE  calisan_id = 101
  UNION ALL
  SELECT c.calisan_id, c.ad, e.kat + 1
  FROM   calisan c
  JOIN   ekip e ON e.calisan_id = c.yonetici_id
)
SEARCH DEPTH FIRST BY ad SET sira
SELECT kat, LPAD(' ', 4 * (kat - 1)) || ad AS kisi
FROM   ekip
ORDER  BY sira;
```

Uzun görünür ama daha güçlüdür: inerken istediğin hesabı taşıyabilirsin. Kat numarası yerine toplam maliyet, çarpım, yol metni taşımak gibi.

## Satır üretmek

`CONNECT BY`'ın ağaçla ilgisi olmayan çok kullanılan bir numarası var: yoktan satır üretmek. Takvim çıkarırken, hareket olmayan günleri de göstermek için birebirdir.

```sql
SELECT gun, COUNT(g.gonderi_id) AS kargo
FROM  (SELECT DATE '2026-03-16' + LEVEL - 1 AS gun
       FROM   dual
       CONNECT BY LEVEL <= 7)
LEFT JOIN gonderi g ON TRUNC(g.kabul_tarihi) = gun
GROUP  BY gun
ORDER  BY gun;
```

Kargo gelmeyen günler de 0 ile listede. `gonderi` tablosundan başlasaydın o günler hiç görünmezdi.

> [!dikkat] Döngü
> Veri bozuksa (A'nın yöneticisi B, B'nin yöneticisi A) Oracle `ORA-01436` ile durur. `CONNECT BY NOCYCLE PRIOR ...` yazarsan döngüye girmeden devam eder, `CONNECT_BY_ISCYCLE` da döngünün nerede olduğunu gösterir.

```tahmin
`WHERE gorev <> 'Şube Müdürü'` yazarsan, şube müdürlerinin **altındaki** kuryeler ne olur?
* Kalırlar, yalnızca müdürlerin kendi satırı gider
- Müdürlerle birlikte bütün dal gider
- Oracle hata verir
> `WHERE` ağaç kurulduktan **sonra** süzer. Bütün dalı kesmek istiyorsan koşulu `CONNECT BY`'a yaz: `CONNECT BY PRIOR calisan_id = yonetici_id AND gorev <> 'Şube Müdürü'`.
```

```alistirma 20.1 Şube ağacı
Genel Merkez'den (üstü olmayan şube) başlayarak bütün şubelerin `ad` değerini ve kaçıncı katta olduğunu (`kat`) getir.
ipucu: Ağacın kökünü söyle, sonra her adımda aşağı in. Kök, üstü olmayan şubedir.
ipucu: `START WITH ust_sube_id IS NULL CONNECT BY PRIOR sube_id = ust_sube_id`, kat için `LEVEL`.
cozum:
SELECT ad, LEVEL AS kat
FROM   sube
START  WITH ust_sube_id IS NULL
CONNECT BY PRIOR sube_id = ust_sube_id;
ek:
sube sube_id=951 ad='Alt şube' ust_sube_id=10
sube sube_id=952 ad='Altın altı' ust_sube_id=951
yanlis: `START WITH` yazmayınca **her** şube kök sayılır ve satırlar katlanır.
SELECT ad, LEVEL AS kat FROM sube CONNECT BY PRIOR sube_id = ust_sube_id
yanlis: Yalnızca merkez geldi. `PRIOR` yanlış tarafta: yukarı çıkmaya çalışıyorsun ama en tepedesin.
SELECT ad, LEVEL AS kat FROM sube START WITH ust_sube_id IS NULL CONNECT BY sube_id = PRIOR ust_sube_id
```

```alistirma 20.2 Oya'nın patronları
112 numaralı çalışanın **üstlerini** getir (kendisi hariç): `ad`, `soyad`, `gorev`.
ipucu: Bu sefer aşağı değil **yukarı** çıkıyorsun: `PRIOR` öbür tarafa geçer. Kendisi birinci katta.
ipucu: `START WITH calisan_id = 112 CONNECT BY calisan_id = PRIOR yonetici_id`, kendisini atmak için `LEVEL > 1`.
cozum:
SELECT ad, soyad, gorev
FROM   calisan
WHERE  LEVEL > 1
START  WITH calisan_id = 112
CONNECT BY calisan_id = PRIOR yonetici_id;
ek:
UPDATE calisan SET yonetici_id = 106 WHERE calisan_id IN (111, 113);
UPDATE calisan SET yonetici_id = 104 WHERE calisan_id = 105
yanlis: Oya'nın kendisi de listede. `WHERE LEVEL > 1` ekle.
SELECT ad, soyad, gorev FROM calisan START WITH calisan_id = 112 CONNECT BY calisan_id = PRIOR yonetici_id
yanlis: Yalnızca bir üstü gelmiş, sonuna kadar çıkman gerekiyor.
SELECT ad, soyad, gorev FROM calisan WHERE calisan_id = (SELECT yonetici_id FROM calisan WHERE calisan_id = 112)
```

```alistirma 20.3 Kimin altında kaç kişi?
İki bölge müdürünün (`gorev = 'Bölge Müdürü'`) `ad` değerini ve altlarında, bütün katlar dahil, kaç kişi çalıştığını (`ekip`) getir. Müdürün kendisi sayılmasın.
ipucu: İki müdürü kök yap, iki ağaç kurulsun. Her satırın hangi kökten geldiğini bilirsen kök başına sayabilirsin.
ipucu: `CONNECT_BY_ROOT ad AS kok` ve `LEVEL AS kat`, dışarıda `WHERE kat > 1 GROUP BY kok`.
cozum:
SELECT kok AS ad, COUNT(*) AS ekip
FROM  (SELECT CONNECT_BY_ROOT ad AS kok, LEVEL AS kat
       FROM   calisan
       START  WITH gorev = 'Bölge Müdürü'
       CONNECT BY PRIOR calisan_id = yonetici_id)
WHERE  kat > 1
GROUP  BY kok;
yanlis: Müdürlerin kendisi de sayılmış, sayılar birer fazla.
SELECT kok AS ad, COUNT(*) AS ekip FROM (SELECT CONNECT_BY_ROOT ad AS kok FROM calisan START WITH gorev = 'Bölge Müdürü' CONNECT BY PRIOR calisan_id = yonetici_id) GROUP BY kok
yanlis: Yalnızca doğrudan bağlı olanlar sayılmış. Alt katlar için `CONNECT BY` gerekir.
SELECT y.ad, COUNT(*) AS ekip FROM calisan y JOIN calisan c ON c.yonetici_id = y.calisan_id WHERE y.gorev = 'Bölge Müdürü' GROUP BY y.ad
```

```alistirma 20.4 Boş günler
Mart 2026'nın 1'inden 26'sına kadar, **hiç kargo kabul edilmemiş** günleri (`gun`) getir.
ipucu: Önce 26 günü üret, sonra her gün için sor: o gün kabul edilmiş kargo var mı?
ipucu: Günler: `SELECT DATE '2026-03-01' + LEVEL - 1 AS gun FROM dual CONNECT BY LEVEL <= 26`. Karşılaştırırken `TRUNC(g.kabul_tarihi)`.
cozum:
SELECT gun
FROM  (SELECT DATE '2026-03-01' + LEVEL - 1 AS gun
       FROM   dual
       CONNECT BY LEVEL <= 26) t
WHERE  NOT EXISTS (SELECT 1 FROM gonderi g WHERE TRUNC(g.kabul_tarihi) = t.gun);
yanlis: Saatler yüzünden hiçbir gün eşleşmemiş, bütün günler boş görünüyor. `TRUNC(g.kabul_tarihi)` kullan.
SELECT gun FROM (SELECT DATE '2026-03-01' + LEVEL - 1 AS gun FROM dual CONNECT BY LEVEL <= 26) t WHERE NOT EXISTS (SELECT 1 FROM gonderi g WHERE g.kabul_tarihi = t.gun)
yanlis: Tam tersi: kargo **olan** günler.
SELECT gun FROM (SELECT DATE '2026-03-01' + LEVEL - 1 AS gun FROM dual CONNECT BY LEVEL <= 26) t WHERE EXISTS (SELECT 1 FROM gonderi g WHERE TRUNC(g.kabul_tarihi) = t.gun)
```
