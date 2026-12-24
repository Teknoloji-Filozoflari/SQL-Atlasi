---
no: 4
ad: NULL: bilinmeyen değer
kisim: 1
ozet: Boş hücre sıfır da değildir, boş metin de. Karşılaştırmaya girince sonucu belirsiz yapar ve sorgular sessizce satır kaybeder.
---
Bir hücre boşsa Oracle orada `NULL` tutar. Bu "değer bilinmiyor ya da yok" demektir. Primi `NULL` olan kurye **sıfır prim almış değildir**, primi hakkında bilgi yoktur. Sorguların beklenmedik sonuç vermesinin en sık sebebi budur, o yüzden kendi bölümü var.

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

`NVL(a, b)`: `a` boşsa `b`, değilse `a`. `COALESCE(a, b, c, ...)`: soldan ilk dolu olan. `COALESCE` bütün veritabanlarında vardır ve istediğin kadar değer alır.

```sql
SELECT ad,
       maas,
       prim,
       maas + prim          AS yanlis_toplam,
       maas + NVL(prim, 0)  AS dogru_toplam
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC NULLS FIRST
FETCH  FIRST 5 ROWS ONLY;
```

```sql satir=6 ad="Telefon yoksa e-posta, o da yoksa şehir"
SELECT ad, COALESCE(telefon, eposta, sehir) AS nasil_ulasilir
FROM   musteri
ORDER  BY musteri_id DESC;
```

İki yardımcı daha var:

| Yazım | Ne yapar | Nerede işe yarar |
|---|---|---|
| `NULLIF(a, b)` | İkisi eşitse `NULL`, değilse `a` | Sıfıra bölmeyi önlemek: `toplam / NULLIF(adet, 0)` |
| `NVL2(a, dolu, bos)` | `a` doluysa ikinci, boşsa üçüncü | `NVL2(kurye_id, 'atandı', 'bekliyor')` |

```sql
SELECT gonderi_id, NVL2(kurye_id, 'atandı', 'bekliyor') AS kurye
FROM   gonderi
WHERE  gonderi_id >= 1056
ORDER  BY gonderi_id;
```

> [!dikkat] NVL her zaman doğru cevap değildir
> `NVL(puan, 0)` yazıp ortalama alırsan, puan vermemiş müşteriyi "0 puan verdi" saymış olursun. Boş yerine değer koymadan önce sor: "Bilinmiyor" ile "sıfır" bu soruda aynı şey mi?

## Oracle'a özel: boş metin NULL'dır

Birçok veritabanında `''` (hiç karakteri olmayan metin) ile `NULL` farklıdır. Oracle ikisini **aynı** sayar.

```sql
SELECT CASE WHEN '' IS NULL THEN 'boş metin NULL sayılır' ELSE 'farklı' END AS cevap FROM dual;
```

Bu yüzden Oracle'da `WHERE telefon = ''` hiçbir zaman satır getirmez, `telefon <> ''` de getirmez. İş yerinde böyle bir koşul görürsen büyük ihtimalle hatadır.

Metin birleştirmede ise boş, yokmuş gibi davranır: `'a' || NULL` sonucu `a`'dır. Toplama ve çıkarmada olduğu gibi her şeyi boşaltmaz.

## Toplarken boşlar atlanır

`SUM`, `AVG`, `COUNT(sütun)` boşları **görmezden gelir**. `COUNT(*)` ise satır sayar.

```sql
SELECT COUNT(*)            AS sikayet,
       COUNT(puan)         AS puan_veren,
       AVG(puan)           AS ortalama,
       AVG(NVL(puan, 0))   AS bossa_sifir
FROM   sikayet;
```

9 şikâyetin 6'sına puan verilmiş. `AVG(puan)` altı puanın ortalaması. Son sütun üç boşu sıfır sayıp ortalamayı düşürdü ve müşterilerin söylemediği bir şeyi söyledi.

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
ipucu: `NVL(prim, 0)`
cozum:
SELECT ad, maas, prim, maas + NVL(prim, 0) AS toplam
FROM   calisan
WHERE  gorev = 'Kurye';
yanlis: Primi boş olanların toplamı da boş kalmış.
SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = 'Kurye'
yanlis: Primi boş olan iki kurye listeden düşmüş, soru bütün kuryeleri istiyor.
SELECT ad, maas, prim, maas + prim AS toplam FROM calisan WHERE gorev = 'Kurye' AND prim IS NOT NULL
dogru: `COALESCE` de olur.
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
SELECT sikayet_id, konu, puan FROM sikayet WHERE NVL(puan, 0) <> 5
```

```alistirma 4.4 Kargo nerede?
Numarası 1045 ve üstü olan kargoların `gonderi_id` değerini ve `teslim_durumu` adında bir sütun getir: teslim tarihi doluysa `teslim edildi`, boşsa `teslim edilmedi` yazsın.
ipucu: `NVL2(teslim_tarihi, '...', '...')` ya da `CASE WHEN teslim_tarihi IS NULL THEN ...`
cozum:
SELECT gonderi_id,
       NVL2(teslim_tarihi, 'teslim edildi', 'teslim edilmedi') AS teslim_durumu
FROM   gonderi
WHERE  gonderi_id >= 1045;
yanlis: Dolu ile boşun yazısı yer değiştirmiş. `NVL2`'de ikinci değer dolu olan için.
SELECT gonderi_id, NVL2(teslim_tarihi, 'teslim edilmedi', 'teslim edildi') AS teslim_durumu FROM gonderi WHERE gonderi_id >= 1045
```
