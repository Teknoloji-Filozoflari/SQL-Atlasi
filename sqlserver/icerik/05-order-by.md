---
no: 5
ad: ORDER BY ve TOP: sırala, ilkleri al
kisim: 1
ozet: Sıra istemezsen sıra yoktur. İlk 5, sayfa sayfa listeleme, boş değerlerin yeri ve Türkçe harf sırası.
---
Tablodaki satırların bir sırası yoktur. Sorgu bugün numara sırasıyla geliyorsa bu bir tesadüftür, yarın değişebilir. Sıra önemliyse `ORDER BY` yazarsın. `ORDER BY` en son çalışan kısımdır ve sorgunun da en sonuna yazılır.

```sahne En pahalı üç kargo
SELECT TOP (3) gonderi_id, hizmet, ucret
FROM     gonderi
WHERE    durum = 'YOLDA' OR durum = 'DAGITIMDA'
ORDER BY ucret DESC, gonderi_id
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
isik: TOP (3)
`TOP` sorgunun başına yazılır ama **en son** çalışır: sıralama bittikten sonra baştan üç satır alınır.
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

SQL Server boşları **en küçük** sayar: küçükten büyüğe sıralarken en **başta**, `DESC` derken en sonda gelirler. Oracle ve PostgreSQL tam tersini yapar, oradan gelen bir raporun sırası burada değişir.

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim;
```

Öbür veritabanlarındaki `NULLS LAST` yazımı SQL Server'da yok. Yerlerini değiştirmek için önce "boş mu?" sorusuna göre sıralarsın:

```sql satir=4 ad="Boşlar sona"
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY CASE WHEN prim IS NULL THEN 1 ELSE 0 END, prim;
```

`CASE` dolulara 0, boşlara 1 verir. 0'lar önce geldiği için boşlar sona kalır. `CASE`'in kendisi [[8]]. bölümde.

## İlk N satır

SQL Server'da iki yazım var. `TOP` kısadır, `SELECT`'in hemen arkasına gelir ve en çok onu görürsün. `OFFSET ... FETCH` SQL standardındadır, `ORDER BY`'ın arkasına yazılır ve baştan satır atlayabilir.

| Yazım | Nereye yazılır | Anlamı |
|---|---|---|
| `TOP (5)` | `SELECT`'in arkasına | İlk 5 satır |
| `TOP (5) WITH TIES` | `SELECT`'in arkasına | İlk 5 ve beşinciyle eşit olanlar |
| `TOP (10) PERCENT` | `SELECT`'in arkasına | Satırların ilk yüzde 10'u |
| `OFFSET 10 ROWS FETCH NEXT 5 ROWS ONLY` | `ORDER BY`'ın arkasına | 10 satır atla, sonraki 5 |

`OFFSET ... FETCH` için `ORDER BY` şarttır, `TOP` ile aynı sorguda kullanılmaz. Eski sorgularda `TOP 5` diye parantezsiz de görürsün.

```tahmin
Kuryelerin primleri 7200, 6500, 6100, 5800, 5200, 4300, 3900, 3600 ve ikisi boş. Bu sorgunun **ilk** satırında kim var?
~~~
SELECT TOP (3) ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim, ad
~~~
- Primi 7200 olan Oya
* Primi boş olan Kaan
- Primi 3600 olan Tuncay
kanit: SELECT CASE WHEN ad = 'Kaan' THEN 'Primi boş olan Kaan' END FROM (SELECT TOP (1) ad FROM calisan WHERE gorev = 'Kurye' ORDER BY prim, ad) x
> Boşlar en küçük sayıldığı için artan sırada başa gelir. İki boş kuryeden adı önce gelen Kaan birinci, Sibel ikinci, Tuncay ancak üçüncü olur.
```

`WITH TIES` haksızlığı önler: üçüncü ile dördüncü aynı ücretteyse ikisi de gelir. Üç satır istedik, dört geldi:

```sql
SELECT TOP (3) WITH TIES gonderi_id, ucret
FROM   gonderi
WHERE  durum = 'TESLIM'
ORDER  BY ucret DESC;
```

> [!dikkat] TOP'u ORDER BY olmadan yazma
> `SELECT TOP (3) * FROM gonderi` "herhangi üç satır" demektir. Tabloyu tanırken işe yarar. Raporda ise sıra yazılmadıkça hangi üç satırın geleceği belli değildir.

Büyük tablolarda sayfa sayfa gezerken `OFFSET` pahalıdır: 100.000 satır atlamak için o satırların hepsi yine okunur. Son gördüğün satırdan devam etmek daha hızlıdır:

```sql satir=5 ad="1050 numaradan sonrası"
SELECT TOP (5) gonderi_id, durum
FROM   gonderi
WHERE  gonderi_id > 1050
ORDER  BY gonderi_id;
```

## Türkçe harfler doğru sırada mı?

Türkçede Ç harfi C'den, İ harfi I'dan hemen sonra gelir. SQL Server'da harf sırasını **collation** (harf sırası kuralı) belirler. Her veritabanının bir kuralı vardır, kurulurken seçilir. `atlas` veritabanını Türkçe kuralla (`Turkish_100_CI_AS`) kurduk, o yüzden şehirler doğru sırada gelir:

```sql
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY sehir;
```

Kuralı tek bir sorguda değiştirmek için `COLLATE` yazılır. Sonu `BIN2` ile biten kurallar harf koduna göre sıralar, Türkçe harfleri listenin sonuna atar:

```sql ad="Harf koduna göre: İ harfi T'den sonra"
SELECT sehir
FROM   musteri
GROUP  BY sehir
ORDER  BY sehir COLLATE Latin1_General_BIN2;
```

Veritabanın Türkçe kurulmadıysa sorguya `ORDER BY sehir COLLATE Turkish_100_CI_AS` yazarsın. Kuralın adı ne yaptığını söyler: `CI` büyük küçük harfe bakmaz (`CS` bakar), `AS` ise `c` ile `ç`'yi ayrı sayar. Hangi kuralla kurulduğunu şöyle görürsün:

```sql
SELECT CAST(DATABASEPROPERTYEX('atlas', 'Collation') AS nvarchar(60)) AS veritabani,
       CAST(SERVERPROPERTY('Collation') AS nvarchar(60))              AS sunucu;
```

> [!is] "Cannot resolve the collation conflict"
> Veritabanı ile sunucunun kuralı farklıysa, geçici tabloyla (`#tablo`) kendi tablonu birleştirirken bu hatayı alabilirsin: geçici tablolar sunucunun kuralıyla açılır. Çözümü karşılaştırmanın bir yanına `COLLATE DATABASE_DEFAULT` yazmaktır.

> [!bilgi] Neden DISTINCT yerine GROUP BY?
> `SELECT DISTINCT` ile birlikte yalnızca `SELECT`'te yazdığın şeye göre sıralayabilirsin. `sehir COLLATE ...` artık başka bir ifade sayılır ve hata verir. `GROUP BY sehir` de şehirleri teke indirir, sıralamaya karışmaz.

```alistirma 5.1 En yeni müşteriler
En son kaydolan **beş** müşterinin `ad` ve `kayit_tarihi` değerlerini, en yeniden eskiye getir.
sirali: evet
ipucu: Önce tarihe göre yeniden eskiye sırala, sonra ilk beşini al.
ipucu: `ORDER BY kayit_tarihi DESC`, `SELECT`'in arkasına da `TOP (5)`.
cozum:
SELECT TOP (5) ad, kayit_tarihi
FROM   musteri
ORDER  BY kayit_tarihi DESC;
yanlis: En eskiler gelmiş. Yeniden eskiye için DESC gerekir.
SELECT TOP (5) ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi
dogru: Standart yazım.
SELECT ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi DESC OFFSET 0 ROWS FETCH NEXT 5 ROWS ONLY
```

```alistirma 5.2 Prim sıralaması
Kuryeleri primi **az** olandan çok olana sırala. Primi boş olanlar en sonda dursun. Primi aynı ya da boş olanları ada göre diz. Sütunlar: `ad`, `prim`.
sirali: evet
ipucu: Üç sıralama ölçütü var, virgülle ayrılır. İlki boşları sona atmak için: boş olana büyük, dolu olana küçük bir sayı ver.
ipucu: `ORDER BY CASE WHEN prim IS NULL THEN 1 ELSE 0 END, prim, ad`
cozum:
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY CASE WHEN prim IS NULL THEN 1 ELSE 0 END, prim, ad;
ek:
calisan ad='Ali' prim=5000
calisan ad='Zeki' prim=5000
yanlis: Primi boş olanlar en başta. SQL Server boşu en küçük sayar, önce boş olup olmadığına göre sırala.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim, ad
yanlis: Primi çok olan başa gelmiş, azdan çoğa isteniyordu.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim DESC, ad
dogru: Boşun yerine çok büyük bir sayı koyarak sıralamak da olur.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY COALESCE(prim, 99999999), ad
```

```alistirma 5.3 İkinci sayfa
Şikâyetler sayfa sayfa, 4'er 4'er gösteriliyor. En yeni açılandan eskiye doğru sıralanınca **ikinci** sayfada görünecek şikâyetlerin `sikayet_id`, `konu`, `acilis` değerlerini getir. Aynı gün açılanlarda numarası büyük olan önce gelsin.
sirali: evet
ipucu: İki sıralama ölçütü yaz. İlk sayfadaki satırları atlamak için `OFFSET` var.
ipucu: `OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY`
cozum:
SELECT sikayet_id, konu, acilis
FROM   sikayet
ORDER  BY acilis DESC, sikayet_id DESC
OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY;
ek:
sikayet sikayet_id=9510 acilis='2026-02-08'
sikayet sikayet_id=9511 acilis='2026-02-08'
yanlis: Bu ilk sayfa. İlk 4 satırı atlaman gerekiyor.
SELECT TOP (4) sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id DESC
yanlis: Aynı gün açılanlarda küçük numara önce gelmiş. `sikayet_id` için de `DESC` yaz.
SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY
```

```alistirma 5.4 Eşitleri de al
Desisi en büyük üç kargonun `gonderi_id` ve `desi` değerlerini getir. Üçüncüyle aynı desiye sahip başka kargo varsa o da listede olsun.
ipucu: `TOP (3)`'ün arkasına eşitlikleri de getiren iki kelime yazılır.
ipucu: `TOP (3) WITH TIES`
cozum:
SELECT TOP (3) WITH TIES gonderi_id, desi
FROM   gonderi
ORDER  BY desi DESC;
ek:
gonderi desi=90
gonderi desi=88
gonderi desi=85
gonderi desi=85
gonderi desi=80
yanlis: Tam üç satır gelmiş, ama üçüncüyle eşit bir kargo dışarıda kalmış.
SELECT TOP (3) gonderi_id, desi FROM gonderi ORDER BY desi DESC, gonderi_id
```
