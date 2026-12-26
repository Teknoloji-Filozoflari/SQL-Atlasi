---
no: 4
ad: NULL: bilinmeyen değer
kisim: 1
ozet: Boş hücre sıfır da değildir, boş metin de. Karşılaştırmaya girince sonucu belirsiz yapar ve sorgular sessizce satır kaybeder.
---
Bir hücre boşsa SQL Server orada `NULL` tutar. Bu "değer bilinmiyor ya da yok" demektir. Primi `NULL` olan kurye **sıfır prim almış değildir**, primi hakkında bilgi yoktur. Sorguların beklenmedik sonuç vermesinin en sık sebebi budur, o yüzden kendi bölümü var.

## Bilinmeyenle karşılaştırma

"Bu kargonun kuryesi 112 mi?" diye soruyorsun ama kargoya daha kurye atanmamış. Cevap evet de değil hayır da değil: **bilinmiyor**. `WHERE` yalnızca "evet" olanları bırakır, bilinmeyeni de hayır gibi eler.

```sahne 112 numaralı kurye dışındakiler
SELECT gonderi_id, kurye_id
FROM   gonderi
WHERE  kurye_id <> 112
=== Bazı kargoların kuryesi yok
isik: FROM   gonderi
Son günlerin kargolarında `kurye_id` boş olanlar var.
--- gonderi (1044 ve sonrası)
SELECT gonderi_id AS "_k", gonderi_id, kurye_id FROM gonderi WHERE gonderi_id >= 1044 ORDER BY gonderi_id
=== Her satıra soru sorulur
isik: WHERE  kurye_id <> 112
"Kuryen 112'den farklı mı?" Boş olanlarda cevap ne doğru ne yanlış.
--- gonderi (1044 ve sonrası)
SELECT gonderi_id AS "_k", CASE WHEN kurye_id IS NULL THEN 'isik' WHEN kurye_id <> 112 THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, kurye_id, CASE WHEN kurye_id IS NULL THEN 'bilinmiyor' WHEN kurye_id <> 112 THEN 'doğru' ELSE 'yanlış' END AS "112'den farklı mı?" FROM gonderi WHERE gonderi_id >= 1044 ORDER BY gonderi_id
=== Bilinmeyenler de elendi
"112 dışındaki kargolar" listesinde kuryesi atanmamış kargolar yok. Hata mesajı da yok, sadece eksik satır var.
--- Sonuç
SELECT gonderi_id AS "_k", gonderi_id, kurye_id FROM gonderi WHERE gonderi_id >= 1044 AND kurye_id <> 112 ORDER BY gonderi_id
```

Kuryesi olmayanları da istiyorsan söylemen gerekir:

```sql satir=5
SELECT gonderi_id, kurye_id
FROM   gonderi
WHERE  (kurye_id <> 112 OR kurye_id IS NULL)
ORDER  BY gonderi_id DESC;
```

## IS NULL ve IS NOT NULL

Boş olanı `= NULL` ile bulamazsın. "Bilinmeyen, bilinmeyene eşit mi?" sorusunun cevabı da bilinmiyordur, hiçbir satır geçmez.

```sql ad="Hiç satır gelmez"
SELECT ad, telefon FROM musteri WHERE telefon = NULL;
```

```sql ad="Doğrusu"
SELECT ad, telefon FROM musteri WHERE telefon IS NULL;
```

```tahmin
18 müşterinin 6'sının e-postası boş. Bu sorgunun sonucu kaç?
~~~
SELECT COUNT(*) FROM musteri
WHERE  eposta LIKE '%' OR eposta NOT LIKE '%'
~~~
- 18
* 12
- 6
kanit: SELECT COUNT(*) FROM musteri WHERE eposta LIKE '%' OR eposta NOT LIKE '%'
> "Ya böyledir ya da böyle değildir" cümlesi bile boş değerde tutmaz. İki yarı da bilinmiyor, bilinmiyor OR bilinmiyor yine bilinmiyor. 6 müşteri iki tarafa da giremez.
```

## AND ve OR içinde bilinmeyen

| İşlem | Sonuç | Neden |
|---|---|---|
| doğru AND bilinmiyor | bilinmiyor | Diğeri yanlış çıkabilir |
| yanlış AND bilinmiyor | yanlış | Biri zaten tutmadı |
| doğru OR bilinmiyor | doğru | Biri zaten tuttu |
| yanlış OR bilinmiyor | bilinmiyor | Diğeri doğru çıkabilir |
| NOT bilinmiyor | bilinmiyor | Tersi de belli değil |

Ezberlemene gerek yok. "Öteki ne olursa olsun sonuç değişir mi?" diye sorman yeter.

## Boşun yerine değer koymak

`COALESCE(a, b)`: `a` boşsa `b`, değilse `a`. İstediğin kadar değer alır ve soldan ilk dolu olanı verir. Bütün veritabanlarında vardır. SQL Server'ın bir de kendi `ISNULL(a, b)` fonksiyonu var, iş yerinde ikisini de görürsün.

```sql
SELECT TOP (5) ad,
       maas,
       prim,
       maas + prim               AS yanlis_toplam,
       maas + COALESCE(prim, 0)  AS dogru_toplam
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY CASE WHEN prim IS NULL THEN 0 ELSE 1 END, prim DESC;
```

> [!dikkat] ISNULL ile COALESCE aynı şey değildir
> `ISNULL` yalnızca iki değer alır ve sonucu **ilk değerin türüne** sığdırır. İlk sütun 5 harflikse yerine koyduğun yazı da 5 harften sonra sessizce kesilir. `COALESCE` kesmez.

```sql ad="ISNULL ilk değerin boyuna göre kesti"
SELECT ISNULL(CAST(NULL AS nvarchar(5)), 'telefon yok')   AS isnull_,
       COALESCE(CAST(NULL AS nvarchar(5)), 'telefon yok') AS coalesce_;
```

```sql satir=6 ad="Telefon yoksa e-posta, o da yoksa şehir"
SELECT ad, COALESCE(telefon, eposta, sehir) AS nasil_ulasilir
FROM   musteri
ORDER  BY musteri_id DESC;
```

İki kalıp daha:

| Yazım | Ne yapar | Nerede işe yarar |
|---|---|---|
| `NULLIF(a, b)` | İkisi eşitse `NULL`, değilse `a` | Sıfıra bölmeyi önlemek: `toplam / NULLIF(adet, 0)` |
| `CASE WHEN a IS NULL THEN x ELSE y END` | Boşsa `x`, doluysa `y` | Boş ile doluya ayrı yazı yazmak. `CASE`'i [[8]]. bölümde göreceksin |

```sql
SELECT gonderi_id,
       CASE WHEN kurye_id IS NULL THEN 'bekliyor' ELSE 'atandı' END AS kurye
FROM   gonderi
WHERE  gonderi_id >= 1056
ORDER  BY gonderi_id;
```

> [!dikkat] COALESCE her zaman doğru cevap değildir
> `COALESCE(puan, 0)` yazıp ortalama alırsan, puan vermemiş müşteriyi "0 puan verdi" saymış olursun. Boş yerine değer koymadan önce sor: "Bilinmiyor" ile "sıfır" bu soruda aynı şey mi?

## Boşu da hesaba katan karşılaştırma {2022+}

`<>` boşta "bilinmiyor" der. `IS DISTINCT FROM` ise boşu da bir değer gibi karşılaştırır: iki taraf farklıysa **doğru**, aynıysa ya da ikisi de boşsa **yanlış**. Bilinmiyor hiç çıkmaz.

```sql satir=5 ad="112 dışındakiler, kuryesi olmayanlar dahil"
SELECT gonderi_id, kurye_id
FROM   gonderi
WHERE  kurye_id IS DISTINCT FROM 112
ORDER  BY gonderi_id DESC;
```

Bölümün başındaki `kurye_id <> 112 OR kurye_id IS NULL` ile aynı işi görür. Tersi `IS NOT DISTINCT FROM`'dur, "eşit ya da ikisi de boş" demektir.

## Boş metin NULL değildir

`''` hiç karakteri olmayan bir **metindir**, uzunluğu bellidir: 0. `NULL` ise metnin ne olduğunu bilmediğindir. SQL Server ikisini ayrı tutar.

```sql
SELECT CASE WHEN '' IS NULL THEN 'boş metin NULL sayılır' ELSE 'boş metin NULL değildir' END AS cevap,
       LEN('')    AS bos_metin,
       LEN(CAST(NULL AS nvarchar(10)))  AS bilinmeyen;
```

Bu yüzden bir sütunda iki türlü "boş" bulunabilir: bir ekran telefonu `NULL` kaydeder, başka bir ekran `''`. `WHERE telefon IS NULL` ikincisini kaçırır. İkisini birden yakalamak için boş metni önce `NULL`'a çevir:

```sql satir=5
SELECT ad, telefon
FROM   musteri
WHERE  NULLIF(TRIM(telefon), '') IS NULL
ORDER  BY musteri_id;
```

> [!bilgi] Oracle'da öyle değildi
> Oracle boş metni `NULL` sayar. Oradan taşınan bir sorguda `telefon IS NULL` koşulu SQL Server'da eksik satır getirebilir, `telefon = ''` ise orada hiç satır getirmezken burada getirir.

## Metin birleştirirken boş

`+` ile birleştirirken bir parça bile boşsa sonucun **tamamı** boş olur. Toplama gibi davranır. `CONCAT` ve `CONCAT_WS` ise boşları atlar:

```sql satir=5
SELECT ad,
       ad + ' / ' + telefon              AS artiyla,
       CONCAT(ad, ' / ', telefon)        AS concat_,
       CONCAT_WS(' / ', ad, telefon)     AS concat_ws_
FROM   musteri
ORDER  BY CASE WHEN musteri_id > 12 THEN 0 ELSE 1 END, musteri_id;
```

`CONCAT_WS`'in ilk değeri ayraçtır. Boş parçayı atlarken ayracını da yazmaz, bu yüzden adres gibi parçalı metinlerde en temizi odur.

## Toplarken boşlar atlanır

`SUM`, `AVG`, `COUNT(sütun)` boşları **görmezden gelir**. `COUNT(*)` ise satır sayar.

```sql
SELECT COUNT(*)            AS sikayet,
       COUNT(puan)         AS puan_veren,
       AVG(1.0 * puan)     AS ortalama,
       AVG(1.0 * COALESCE(puan, 0)) AS bossa_sifir
FROM   sikayet;
```

9 şikâyetin 6'sına puan verilmiş. `ortalama` altı puanın ortalaması. `puan` tam sayı olduğu için `AVG(puan)` da tam sayı verir ve küsuratı atardı, `1.0 *` bunu önler. Son sütun üç boşu sıfır sayıp ortalamayı düşürdü ve müşterilerin söylemediği bir şeyi söyledi.

> [!is] NOT IN tuzağı
> `NOT IN (SELECT ...)` içindeki listede tek bir `NULL` varsa sorgu **hiç satır vermez**. Bu, `NULL`'ın iş yerinde en çok can yakan hâlidir. Nedenini [[13]]. bölümde adım adım izleyeceksin.

```alistirma 4.1 Kuryesi atanmamış kargolar
Kuryesi henüz atanmamış kargoların `gonderi_id`, `durum` ve `kabul_tarihi` değerlerini getir.
ipucu: Boş olup olmadığı `=` ile sorulmaz.
ipucu: `= NULL` değil, `IS NULL`.
cozum:
SELECT gonderi_id, durum, kabul_tarihi
FROM   gonderi
WHERE  kurye_id IS NULL;
yanlis: Bu, kuryesi olanları getirir.
SELECT gonderi_id, durum, kabul_tarihi FROM gonderi WHERE kurye_id IS NOT NULL
```

```alistirma 4.2 Kimin primi eksik?
**Bütün** kuryelerin `ad`, `maas`, `prim` ve toplam kazancını (`toplam`) getir. Primi boş olanın toplamı maaşı kadar olsun.
ipucu: Boş primle toplamak sonucu da boş yapar. Boşun yerine 0 koyan bir fonksiyon var.
ipucu: `COALESCE(prim, 0)`
cozum:
SELECT ad, maas, prim, maas + COALESCE(prim, 0) AS toplam
FROM   calisan
WHERE  gorev = 'Kurye';
yanlis: Primi boş olanların toplamı da boş kalmış.
SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = 'Kurye'
yanlis: Primi boş olan iki kurye listeden düşmüş, soru bütün kuryeleri istiyor.
SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = 'Kurye' AND prim IS NOT NULL
dogru: `COALESCE`'i toplamın dışına koymak da olur.
SELECT ad, maas, prim, COALESCE(maas + prim, maas) AS toplam FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 4.3 5 puan almayanlar
Puanı 5 olmayan şikâyetlerin `sikayet_id`, `konu`, `puan` değerlerini getir. Henüz puan verilmemiş olanlar da listede olsun.
ipucu: `puan <> 5` boşları eler. Onları ayrı bir koşulla geri çağır.
ipucu: `OR puan IS NULL`
cozum:
SELECT sikayet_id, konu, puan
FROM   sikayet
WHERE  puan <> 5
OR     puan IS NULL;
yanlis: Puanı boş olan şikâyetler eksik. `puan <> 5` onlar için "bilinmiyor" sonucunu verir.
SELECT sikayet_id, konu, puan FROM sikayet WHERE puan <> 5
dogru: Boşun yerine başka bir sayı koymak.
SELECT sikayet_id, konu, puan FROM sikayet WHERE COALESCE(puan, 0) <> 5
dogru: `IS DISTINCT FROM` boşu da karşılaştırır.
SELECT sikayet_id, konu, puan FROM sikayet WHERE puan IS DISTINCT FROM 5
```

```alistirma 4.4 Kargo nerede?
Numarası 1045 ve üstü olan kargoların `gonderi_id` değerini ve `teslim_durumu` adında bir sütun getir: teslim tarihi doluysa `teslim edildi`, boşsa `teslim edilmedi` yazsın.
ipucu: `CASE WHEN teslim_tarihi IS NULL THEN '...' ELSE '...' END`
cozum:
SELECT gonderi_id,
       CASE WHEN teslim_tarihi IS NULL THEN 'teslim edilmedi' ELSE 'teslim edildi' END AS teslim_durumu
FROM   gonderi
WHERE  gonderi_id >= 1045;
yanlis: Dolu ile boşun yazısı yer değiştirmiş. `IS NULL` boş olanı yakalar, `ELSE` dolu olanı.
SELECT gonderi_id, CASE WHEN teslim_tarihi IS NULL THEN 'teslim edildi' ELSE 'teslim edilmedi' END AS teslim_durumu FROM gonderi WHERE gonderi_id >= 1045
```

```alistirma 4.5 Ulaşım satırı
Her müşteri için `ad` ve `ulasim` getir. `ulasim`, telefon ile e-postanın arasına ` / ` konmuş hâli olsun. Biri boşsa yalnızca dolu olan, ayraçsız yazılsın.
ipucu: `+` boş parçada her şeyi boşaltır. Ayracı kendisi koyan ve boşu atlayan bir fonksiyon var.
ipucu: `CONCAT_WS(' / ', telefon, eposta)`
cozum:
SELECT ad, CONCAT_WS(' / ', telefon, eposta) AS ulasim
FROM   musteri;
ek:
musteri telefon='0532 000 00 00' eposta=NULL
musteri telefon=NULL eposta='a@ornek.com'
yanlis: Telefonu ya da e-postası boş olan müşterilerde satırın tamamı boş kalmış. `+` bir parça boşsa sonucu da boş yapar.
SELECT ad, telefon + ' / ' + eposta AS ulasim FROM musteri
yanlis: Biri boş olunca ayraç tek başına kalmış.
SELECT ad, CONCAT(telefon, ' / ', eposta) AS ulasim FROM musteri
```
