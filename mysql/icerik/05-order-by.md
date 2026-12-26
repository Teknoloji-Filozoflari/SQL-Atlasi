---
no: 5
ad: ORDER BY ve LIMIT: sırala, ilkleri al
kisim: 1
ozet: Sıra istemezsen sıra yoktur. İlk 5, sayfa sayfa listeleme, boş değerlerin yeri ve Türkçe harf sırası.
---
Tablodaki satırların bir sırası yoktur. Sorgu bugün numara sırasıyla geliyorsa bu bir tesadüftür, yarın değişebilir. Sıra önemliyse `ORDER BY` yazarsın. `ORDER BY` en son çalışan kısımdır ve sorgunun da en sonuna yazılır.

```sahne En pahalı üç kargo
SELECT   gonderi_id, hizmet, ucret
FROM     gonderi
WHERE    durum = 'YOLDA' OR durum = 'DAGITIMDA'
ORDER BY ucret DESC, gonderi_id
LIMIT    3
=== Satırlar seçilir
isik: FROM     gonderi || WHERE    durum = 'YOLDA' OR durum = 'DAGITIMDA'
Yolda ya da dağıtımda olan dokuz kargo.
--- Seçilenler
SELECT gonderi_id AS "_k", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY gonderi_id
=== Ücrete göre sıralanır
isik: ORDER BY ucret DESC
`DESC` büyükten küçüğe demek. Yazmazsan küçükten büyüğe (`ASC`) sıralar.
--- Ücrete göre
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN CONCAT('g', (DENSE_RANK() OVER (ORDER BY ucret DESC))) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
=== Eşitlik ikinci sütunla bozulur
isik: gonderi_id #2
Ücreti aynı olanlar var. Aralarındaki sırayı `gonderi_id` belirler. Bunu yazmasaydın eşit olanlar her seferinde başka sırada gelebilirdi.
--- Ücrete, sonra numaraya göre
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN CONCAT('g', (DENSE_RANK() OVER (ORDER BY ucret DESC))) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
=== İlk üçü kalır
isik: LIMIT    3
Sıralama bittikten sonra baştan üç satır alınır.
--- Sonuç
SELECT gonderi_id AS "_k", CASE WHEN ROW_NUMBER() OVER (ORDER BY ucret DESC, gonderi_id) <= 3 THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
```

## ORDER BY'a ne yazılır?

```sql satir=5 ad="Birkaç sütun, her birinin yönü ayrı"
SELECT hizmet, desi, ucret
FROM   gonderi
ORDER  BY hizmet, desi DESC;
```

- Sütun adı, `SELECT`'te verdiğin takma ad ya da bir hesap yazabilirsin.
- `ORDER BY 2` "ikinci sütuna göre" demektir. Kısa denemelerde rahattır, kalıcı sorguda sütun yeri değişince bozulur.
- `SELECT`'te olmayan bir sütuna göre de sıralayabilirsin.

```sql satir=4 ad="Kendi sıran: önce acil olanlar"
SELECT gonderi_id, hizmet, soz_tarihi
FROM   gonderi
WHERE  durum <> 'TESLIM'
ORDER  BY CASE hizmet WHEN 'AYNI_GUN' THEN 1 WHEN 'HIZLI' THEN 2 ELSE 3 END,
          soz_tarihi;
```

## Boş değerler nerede durur?

MySQL boşları **en küçük** sayar: küçükten büyüğe sıralarken en **başta**, `DESC` derken en sonda gelirler. "En az prim alan kurye" listesinin tepesinde primi boş olanları görmek bu yüzdendir.

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim;
```

Oracle ve PostgreSQL'de yerlerini `NULLS LAST` ile söylersin, MySQL'de bu yazım yoktur. Onun yerine önce boş olup olmadığına göre sıralarsın: `prim IS NULL` dolu satırda 0, boş satırda 1 verir, 0 önce gelir.

```sql satir=4 ad="Az primden çoğa, boşlar en sonda"
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim IS NULL, prim;
```

## İlk N satır

| Yazım | Anlamı |
|---|---|
| `LIMIT 5` | İlk 5 satır |
| `LIMIT 5 OFFSET 10` | 10 satır atla, sonraki 5 |
| `LIMIT 10, 5` | Aynı şeyin eski yazımı. Dikkat: önce atlanan, sonra alınan |

SQL standardındaki `FETCH FIRST 5 ROWS ONLY` MySQL'de yoktur.

```tahmin
Kuryelerin primleri 7200, 6500, 6100, 5800, 5200, 4300, 3900, 3600 ve ikisi boş. Bu sorgunun **ilk** satırında kim var?
~~~
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim, ad
LIMIT  3
~~~
- Primi 3600 olan Tuncay
* Primi boş olan Kaan
- Primi 7200 olan Oya
kanit: SELECT CASE WHEN ad = 'Kaan' THEN 'Primi boş olan Kaan' END FROM (SELECT ad FROM calisan WHERE gorev = 'Kurye' ORDER BY prim, ad LIMIT 1) x
> Boşlar küçükten büyüğe sıralamada başa gelir. İki boş kuryeden adı önce gelen Kaan birinci, Sibel ikinci, Tuncay ancak üçüncü olur.
```

### Eşitleri de almak

`LIMIT 3` acımasızdır: üçüncü ile dördüncü aynı ücretteyse biri dışarıda kalır. Öbür veritabanlarında bunun için `WITH TIES` vardır, MySQL'de yoktur. Aynı işi iki adımda yaparsın: önce üçüncünün ücretini bul, sonra o ücretten **aşağı olmayan** herkesi getir. Parantez içindeki sorgu tek bir sayı verir, dıştaki onu kullanır:

```sql
SELECT gonderi_id, ucret
FROM   gonderi
WHERE  durum = 'TESLIM'
AND    ucret >= (SELECT ucret
                 FROM   gonderi
                 WHERE  durum = 'TESLIM'
                 ORDER  BY ucret DESC
                 LIMIT  1 OFFSET 2)
ORDER  BY ucret DESC;
```

Üç satır istedik, dört geldi. `OFFSET 2` ilk ikisini atlar, geriye üçüncü kalır. Sorgu içinde sorguyu [[12]]. bölümde, aynı işin `RANK` ile yapılışını [[17]]. bölümde göreceksin.

> [!dikkat] LIMIT'i ORDER BY olmadan yazma
> `SELECT * FROM gonderi LIMIT 3` "herhangi üç satır" demektir. Tabloyu tanırken işe yarar. Raporda ise sıra yazılmadıkça hangi üç satırın geleceği belli değildir.

Büyük tablolarda sayfa sayfa gezerken `OFFSET` pahalıdır: 100.000 satır atlamak için o satırların hepsi yine okunur. Son gördüğün satırdan devam etmek daha hızlıdır:

```sql satir=5 ad="1050 numaradan sonrası"
SELECT gonderi_id, durum
FROM   gonderi
WHERE  gonderi_id > 1050
ORDER  BY gonderi_id
LIMIT  5;
```

## Türkçe harfler doğru sırada mı?

Türkçede Ç harfi C'den, İ harfi I'dan hemen sonra gelir. MySQL'de harf sırasını **collation** (harf sırası kuralı) belirler. Her metin sütununun bir kuralı vardır, söylemezsen veritabanınınkini alır. `atlas` veritabanını Türkçe kuralla (`utf8mb4_turkish_ci`) kurduk, o yüzden şehirler doğru sırada gelir:

```sql
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY sehir;
```

Kuralı tek bir sorguda değiştirmek için `COLLATE` yazılır. `utf8mb4_bin` harf koduna göre sıralar, Türkçe harfleri listenin sonuna atar:

```sql ad="Harf koduna göre: İ harfi T'den sonra"
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY sehir COLLATE utf8mb4_bin;
```

MySQL'in hazır gelen kuralı `utf8mb4_0900_ai_ci`'dir ve Türkçe değildir: `Ç` ile `C`'yi, `ş` ile `s`'yi **aynı harf** sayar, `WHERE soyad = 'Şen'` dediğinde Sen soyadlılar da gelir. Veritabanın böyle kurulduysa sorguya `ORDER BY sehir COLLATE utf8mb4_turkish_ci` yazarsın. Hangi kuralla kurulduğunu şöyle görürsün:

```sql
SELECT schema_name, default_collation_name
FROM   information_schema.schemata
WHERE  schema_name = DATABASE();
```

Adın sonundaki `ci` "case insensitive", yani büyük küçük harfe bakmaz demektir. [[3]]. bölümdeki `'İzmir' = 'İZMİR'` eşitliği de bu iki harften gelir.

```alistirma 5.1 En yeni müşteriler
En son kaydolan **beş** müşterinin `ad` ve `kayit_tarihi` değerlerini, en yeniden eskiye getir.
sirali: evet
ipucu: Önce tarihe göre yeniden eskiye sırala, sonra ilk beşini al.
ipucu: `ORDER BY kayit_tarihi DESC`, ardından `LIMIT 5`.
cozum:
SELECT ad, kayit_tarihi
FROM   musteri
ORDER  BY kayit_tarihi DESC
LIMIT  5;
yanlis: En eskiler gelmiş. Yeniden eskiye için DESC gerekir.
SELECT ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi LIMIT 5
dogru: `LIMIT`'in iki sayılı yazımı: hiç atlama, beş al.
SELECT ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi DESC LIMIT 0, 5
```

```alistirma 5.2 Prim sıralaması
Kuryeleri primi **az** olandan çok olana sırala. Primi boş olanlar en sonda dursun. Primi aynı ya da boş olanları ada göre diz. Sütunlar: `ad`, `prim`.
sirali: evet
ipucu: Üç sıralama ölçütü var, virgülle ayrılır. İlki yalnızca boş olup olmadığına bakar.
ipucu: `ORDER BY prim IS NULL, prim, ad`
cozum:
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim IS NULL, prim, ad;
ek:
calisan ad='Ali' prim=5000
calisan ad='Zeki' prim=5000
yanlis: Primi boş olanlar en başta. MySQL boşu en küçük sayar, öne `prim IS NULL` ölçütünü ekle.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim, ad
yanlis: Çok prim alan önce gelmiş, soru azdan çoğa istiyor.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim DESC, ad
dogru: Boşlara en büyük primden de büyük bir sayı vermek.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY COALESCE(prim, 999999), ad
```

```alistirma 5.3 İkinci sayfa
Şikâyetler sayfa sayfa, 4'er 4'er gösteriliyor. En yeni açılandan eskiye doğru sıralanınca **ikinci** sayfada görünecek şikâyetlerin `sikayet_id`, `konu`, `acilis` değerlerini getir. Aynı gün açılanlarda numarası büyük olan önce gelsin.
sirali: evet
ipucu: İki sıralama ölçütü yaz. İlk sayfadaki satırları atlamak için `OFFSET` var.
ipucu: `LIMIT 4 OFFSET 4`
cozum:
SELECT sikayet_id, konu, acilis
FROM   sikayet
ORDER  BY acilis DESC, sikayet_id DESC
LIMIT  4 OFFSET 4;
ek:
sikayet sikayet_id=9510 acilis=DATE '2026-02-08'
sikayet sikayet_id=9511 acilis=DATE '2026-02-08'
yanlis: Bu ilk sayfa. İlk 4 satırı atlaman gerekiyor.
SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id DESC LIMIT 4
yanlis: Aynı gün açılanlarda küçük numara önce gelmiş. `sikayet_id` için de `DESC` yaz.
SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id LIMIT 4 OFFSET 4
```

```alistirma 5.4 Eşitleri de al
Desisi en büyük üç kargonun `gonderi_id` ve `desi` değerlerini getir. Üçüncüyle aynı desiye sahip başka kargo varsa o da listede olsun.
ipucu: `LIMIT 3` tek başına bunu yapamaz. Önce sıralamada üçüncü olan desiyi bul, sonra ondan küçük olmayanları getir.
ipucu: Üçüncünün desisi: `(SELECT desi FROM gonderi ORDER BY desi DESC LIMIT 1 OFFSET 2)`
cozum:
SELECT gonderi_id, desi
FROM   gonderi
WHERE  desi >= (SELECT desi
                FROM   gonderi
                ORDER  BY desi DESC
                LIMIT  1 OFFSET 2);
ek:
gonderi desi=90
gonderi desi=88
gonderi desi=85
gonderi desi=80
yanlis: Tam üç satır gelmiş, ama üçüncüyle eşit bir kargo dışarıda kalmış.
SELECT gonderi_id, desi FROM gonderi ORDER BY desi DESC, gonderi_id LIMIT 3
yanlis: Beşincinin desisini almışsın, fazla satır gelir. `OFFSET 2` iki satır atlar ve üçüncüyü verir.
SELECT gonderi_id, desi FROM gonderi WHERE desi >= (SELECT desi FROM gonderi ORDER BY desi DESC LIMIT 1 OFFSET 4)
dogru: `RANK` ile. [[17]]. bölümün konusu.
SELECT gonderi_id, desi FROM (SELECT gonderi_id, desi, RANK() OVER (ORDER BY desi DESC) AS sira FROM gonderi) t WHERE sira <= 3
```
