---
no: 23
ad: MATCH_RECOGNIZE: satırlar arasında desen aramak
kisim: 3
ozet: Düzenli ifade gibi, ama harflerde değil satırlarda: "üç kere üst üste artan", "aktarmada takılan".
---
[[21]]. bölümde harflerin içinde desen aradın. Şimdi aynı fikir **satırlar** için: "ücreti üst üste artan müşteriler", "iki gecikme peş peşe", "önce düşüp sonra çıkan". `LAG` ile de yazılır ama kaç satır süreceğini bilmediğinde içinden çıkılmaz. `MATCH_RECOGNIZE` tam bunun için.

```sahne Ücreti üst üste artan kargolar
SELECT *
FROM  (SELECT gonderi_id, kabul_tarihi, ucret
       FROM   gonderi
       WHERE  gonderen_id = 4)
MATCH_RECOGNIZE (
  ORDER BY kabul_tarihi
  MEASURES FIRST(gonderi_id) AS ilk_kargo,
           LAST(gonderi_id)  AS son_kargo,
           FIRST(ucret)      AS ilk_ucret,
           LAST(ucret)       AS son_ucret
  ONE ROW PER MATCH
  PATTERN (basla artis{2,})
  DEFINE artis AS ucret > PREV(ucret))
=== Satırlar sıraya dizilir
isik: ORDER BY kabul_tarihi || WHERE  gonderen_id = 4
4 numaralı müşterinin kargoları, tarih sırasıyla. "Üst üste" demek için sıra şart.
--- Kargolar
SELECT gonderi_id AS "_k", gonderi_id, kabul_tarihi, ucret FROM gonderi WHERE gonderen_id = 4 ORDER BY kabul_tarihi
=== Her satıra bir harf verilir
isik: DEFINE artis AS ucret > PREV(ucret)
`DEFINE` harfleri tanımlar. Ücreti bir öncekinden büyük olan satır `artis` olabilir. `basla` tanımlanmadı, demek ki her satır `basla` olabilir.
--- Kim artış?
SELECT gonderi_id AS "_k", CASE WHEN ucret > LAG(ucret) OVER (ORDER BY kabul_tarihi) THEN 'isik' END AS "_t", gonderi_id, kabul_tarihi, ucret, CASE WHEN ucret > LAG(ucret) OVER (ORDER BY kabul_tarihi) THEN 'artis' END AS harf FROM gonderi WHERE gonderen_id = 4 ORDER BY kabul_tarihi
=== Desen aranır
isik: PATTERN (basla artis{2,})
"Bir satır, arkasından **en az iki** artış." Ocaktaki 85,5 ve 198 yetmez, tek artış var. Şubatta araya eşit ücret girmiş. Martta 85,5 – 126 – 189 uyar.
--- Uyan satırlar
SELECT gonderi_id AS "_k", CASE WHEN harf IS NOT NULL THEN 'tut' END AS "_t", gonderi_id, kabul_tarihi, ucret, LOWER(harf) AS harf FROM gonderi MATCH_RECOGNIZE (PARTITION BY gonderen_id ORDER BY kabul_tarihi MEASURES CLASSIFIER() AS harf ALL ROWS PER MATCH WITH UNMATCHED ROWS PATTERN (basla artis{2,}) DEFINE artis AS ucret > PREV(ucret)) WHERE gonderen_id = 4 ORDER BY kabul_tarihi
=== Bulunan her desen bir satır olur
isik: MEASURES || ONE ROW PER MATCH || FIRST(gonderi_id) AS ilk_kargo || LAST(gonderi_id)  AS son_kargo || FIRST(ucret)      AS ilk_ucret || LAST(ucret)       AS son_ucret
`MEASURES` ne göstereceğini söyler: desenin ilk ve son satırından ne istersen.
--- Sonuç
sonuc
```

## Parçaları tanı

| Parça | Ne der? |
|---|---|
| `PARTITION BY` | Her grupta ayrı ara. Pencere fonksiyonundakiyle aynı |
| `ORDER BY` | "Sonraki satır" hangisi? |
| `DEFINE` | Hangi satıra hangi harf denir? |
| `PATTERN` | Harfler hangi sırayla gelmeli? `*`, `+`, `?`, `{2,}`, `\|` regex'teki gibi |
| `MEASURES` | Bulununca ne gösterilsin? |
| `ONE ROW PER MATCH` | Desen başına tek satır. `ALL ROWS PER MATCH` hepsini gösterir |
| `AFTER MATCH SKIP ...` | Bulduktan sonra aramaya nereden devam? |

`PREV(ucret)` bir önceki, `NEXT(ucret)` bir sonraki satır. `FIRST` ve `LAST` ise desenin içindeki ilk ve son satır.

## İş yerinden örnekler

**Hangi şube arka arkaya geç teslim etti?** Şube başına, teslim sırasıyla, en az iki geç teslim peş peşe:

```sql
SELECT *
FROM  (SELECT cikis_sube_id, gonderi_id, teslim_tarihi, soz_tarihi
       FROM   gonderi
       WHERE  durum = 'TESLIM')
MATCH_RECOGNIZE (
  PARTITION BY cikis_sube_id
  ORDER BY teslim_tarihi
  MEASURES FIRST(teslim_tarihi) AS ilk_teslim,
           LAST(teslim_tarihi)  AS son_teslim,
           COUNT(*)             AS kac_kargo
  ONE ROW PER MATCH
  PATTERN (gec{2,})
  DEFINE gec AS TRUNC(teslim_tarihi) > soz_tarihi)
ORDER  BY cikis_sube_id, ilk_teslim;
```

**Ciro ne zaman dip yaptı?** Düşüş, sonra yükseliş: grafikteki V harfi. Haftalık ciroda arayalım:

```sql
SELECT *
FROM  (SELECT TRUNC(kabul_tarihi, 'IW') AS hafta, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY TRUNC(kabul_tarihi, 'IW'))
MATCH_RECOGNIZE (
  ORDER BY hafta
  MEASURES FIRST(hafta)      AS basladi,
           LAST(dusus.hafta) AS dip,
           LAST(dusus.ciro)  AS dip_ciro,
           LAST(cikis.hafta) AS bitti
  AFTER MATCH SKIP TO LAST cikis
  PATTERN (once dusus+ cikis+)
  DEFINE dusus AS ciro < PREV(ciro),
         cikis AS ciro > PREV(ciro));
```

`AFTER MATCH SKIP TO LAST cikis` şunu der: aramaya bu V'nin son satırından devam et. Böylece bir V'nin bitişi, bir sonrakinin başlangıcı olabilir.

**Aynı oturum mu?** Web sitelerinde "30 dakikadan uzun ara verdiyse yeni ziyaret say" denir. Aynı düşünceyle, bir müşterinin en fazla 3 gün arayla gelen kargolarını tek "dalga" sayalım:

```sql satir=6
SELECT *
FROM  (SELECT gonderen_id, gonderi_id, kabul_tarihi FROM gonderi)
MATCH_RECOGNIZE (
  PARTITION BY gonderen_id
  ORDER BY kabul_tarihi
  MEASURES FIRST(kabul_tarihi) AS ilk,
           LAST(kabul_tarihi)  AS son,
           COUNT(*)            AS kargo
  PATTERN (basla devam*)
  DEFINE devam AS kabul_tarihi - PREV(kabul_tarihi) <= 3)
WHERE  kargo > 1
ORDER  BY kargo DESC, gonderen_id;
```

> [!bilgi] Neyi buldu, anlayamıyorum
> `MEASURES` içine `CLASSIFIER() AS harf, MATCH_NUMBER() AS desen_no` ekle ve `ALL ROWS PER MATCH` yaz. Her satırın yanına hangi harf sayıldığı gelir. Desenini böyle ayıklarsın.

```tahmin
`PATTERN (basla artis+)` ile 10, 20, 30, 15, 25 değerlerinde kaç desen bulunur?
- 1
* 2
- 4
> İlk desen 10, 20, 30: `+` alabildiği kadar alır. 15 artış değil, orada biter. Aramaya desenin bittiği yerden sonra devam eder: 15, 25 ikinci desendir.
```

```alistirma 23.1 Artışlar, bütün müşteriler
Bütün müşterilerde ücreti en az iki kere **üst üste** artan kargo dizilerini bul. Sütunlar: `gonderen_id`, `ilk_ucret`, `son_ucret`.
ipucu: Bölümde tek müşteri için yazdığımız sorguyu al. Her müşteriyi kendi içinde ayrı bir sıra yap.
ipucu: `PARTITION BY gonderen_id` ekle, `WHERE`'i kaldır, `PATTERN (basla artis{2,})` kalsın.
cozum:
SELECT gonderen_id, ilk_ucret, son_ucret
FROM  (SELECT gonderen_id, kabul_tarihi, ucret FROM gonderi)
MATCH_RECOGNIZE (
  PARTITION BY gonderen_id
  ORDER BY kabul_tarihi
  MEASURES FIRST(ucret) AS ilk_ucret, LAST(ucret) AS son_ucret
  PATTERN (basla artis{2,})
  DEFINE artis AS ucret > PREV(ucret));
yanlis: Tek artış da sayılmış. `+` yerine `{2,}` yaz.
SELECT gonderen_id, ilk_ucret, son_ucret FROM (SELECT gonderen_id, kabul_tarihi, ucret FROM gonderi) MATCH_RECOGNIZE (PARTITION BY gonderen_id ORDER BY kabul_tarihi MEASURES FIRST(ucret) AS ilk_ucret, LAST(ucret) AS son_ucret PATTERN (basla artis+) DEFINE artis AS ucret > PREV(ucret))
yanlis: Eşit kalanlar da artış sayılmış. `>=` değil `>`.
SELECT gonderen_id, ilk_ucret, son_ucret FROM (SELECT gonderen_id, kabul_tarihi, ucret FROM gonderi) MATCH_RECOGNIZE (PARTITION BY gonderen_id ORDER BY kabul_tarihi MEASURES FIRST(ucret) AS ilk_ucret, LAST(ucret) AS son_ucret PATTERN (basla artis{2,}) DEFINE artis AS ucret >= PREV(ucret))
```

```alistirma 23.2 Varış şubesinde takılanlar
`hareket` tablosunda, `VARIS`'tan hemen sonraki hareketi `DAGITIM` olan ve arası **96 saatten uzun** süren kargoları bul. Sütunlar: `gonderi_id`, `geldi` (varış zamanı), `cikti` (dağıtım zamanı).
ipucu: İki satırlık bir desen ara: önce varış, hemen ardından dağıtım. Süre koşulu ikinci satırın tanımına yazılır.
ipucu: `PATTERN (v d)`. İki tarihin farkı gün verir, 96 saat 4 gündür: `d.zaman - v.zaman > 4`.
cozum:
SELECT gonderi_id, geldi, cikti
FROM   hareket
MATCH_RECOGNIZE (
  PARTITION BY gonderi_id
  ORDER BY zaman
  MEASURES v.zaman AS geldi, d.zaman AS cikti
  PATTERN (v d)
  DEFINE v AS islem = 'VARIS',
         d AS islem = 'DAGITIM' AND d.zaman - v.zaman > 4);
ek:
hareket gonderi_id=9001 islem='VARIS' zaman=TIMESTAMP '2026-02-01 10:00:00'
hareket gonderi_id=9001 islem='DAGITIM' zaman=TIMESTAMP '2026-02-05 10:00:00'
hareket gonderi_id=9003 islem='VARIS' zaman=TIMESTAMP '2026-02-02 10:00:00'
hareket gonderi_id=9003 islem='AKTARMA' zaman=TIMESTAMP '2026-02-05 10:00:00'
hareket gonderi_id=9003 islem='DAGITIM' zaman=TIMESTAMP '2026-02-12 10:00:00'
yanlis: Süre koşulu yok, bütün kargolar gelmiş.
SELECT gonderi_id, geldi, cikti FROM hareket MATCH_RECOGNIZE (PARTITION BY gonderi_id ORDER BY zaman MEASURES v.zaman AS geldi, d.zaman AS cikti PATTERN (v d) DEFINE v AS islem = 'VARIS', d AS islem = 'DAGITIM')
yanlis: 96 gün beklemişsin: tarih farkı **gün** verir, 96'yı 24'e böl.
SELECT gonderi_id, geldi, cikti FROM hareket MATCH_RECOGNIZE (PARTITION BY gonderi_id ORDER BY zaman MEASURES v.zaman AS geldi, d.zaman AS cikti PATTERN (v d) DEFINE v AS islem = 'VARIS', d AS islem = 'DAGITIM' AND d.zaman - v.zaman > 96)
dogru: LAG ile de çözülür.
SELECT gonderi_id, geldi, cikti FROM (SELECT gonderi_id, islem, zaman AS cikti, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman) AS geldi, LAG(islem) OVER (PARTITION BY gonderi_id ORDER BY zaman) AS once FROM hareket) WHERE islem = 'DAGITIM' AND once = 'VARIS' AND cikti - geldi > 4
```
