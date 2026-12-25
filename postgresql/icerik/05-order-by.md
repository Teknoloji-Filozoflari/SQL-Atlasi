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
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN 'g' || (DENSE_RANK() OVER (ORDER BY ucret DESC)) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
=== Eşitlik ikinci sütunla bozulur
isik: gonderi_id #2
Ücreti aynı olanlar var. Aralarındaki sırayı `gonderi_id` belirler. Bunu yazmasaydın eşit olanlar her seferinde başka sırada gelebilirdi.
--- Ücrete, sonra numaraya göre
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN 'g' || (DENSE_RANK() OVER (ORDER BY ucret DESC)) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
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

PostgreSQL boşları **en büyük** sayar: küçükten büyüğe sıralarken en sonda, `DESC` derken en **başta** gelirler. "En çok prim alan kurye" listesinin tepesinde primi boş olanları görmek bu yüzdendir.

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC;
```

`NULLS LAST` ya da `NULLS FIRST` ile yerlerini sen söylersin:

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC NULLS LAST;
```

## İlk N satır

PostgreSQL'de iki yazım var. `LIMIT` kısadır ve en çok onu görürsün. `FETCH FIRST` SQL standardındadır, Oracle'da da aynen çalışır.

| Kısa yazım | Standart yazım | Anlamı |
|---|---|---|
| `LIMIT 5` | `FETCH FIRST 5 ROWS ONLY` | İlk 5 satır |
| `LIMIT 5 OFFSET 10` | `OFFSET 10 ROWS FETCH NEXT 5 ROWS ONLY` | 10 satır atla, sonraki 5 |
| yok | `FETCH FIRST 5 ROWS WITH TIES` | İlk 5 ve beşinciyle eşit olanlar |

```tahmin
Kuryelerin primleri 7200, 6500, 6100, 5800, 5200, 4300, 3900, 3600 ve ikisi boş. Bu sorgunun **ilk** satırında kim var?
~~~
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC, ad
LIMIT  3
~~~
- Primi 7200 olan Oya
* Primi boş olan Kaan
- Primi 3600 olan Tuncay
> Boşlar `DESC` sıralamada başa gelir. İki boş kuryeden adı önce gelen Kaan birinci, Sibel ikinci, Oya ancak üçüncü olur.
```

`WITH TIES` haksızlığı önler: üçüncü ile dördüncü aynı ücretteyse ikisi de gelir. Üç satır istedik, dört geldi:

```sql
SELECT gonderi_id, ucret
FROM   gonderi
WHERE  durum = 'TESLIM'
ORDER  BY ucret DESC
FETCH  FIRST 3 ROWS WITH TIES;
```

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

Türkçede Ç harfi C'den, İ harfi I'dan hemen sonra gelir. PostgreSQL'de harf sırasını **collation** (harf sırası kuralı) belirler. Her veritabanının bir kuralı vardır, kurulurken seçilir. `atlas` veritabanını Türkçe kuralla (`tr-TR`) kurduk, o yüzden şehirler doğru sırada gelir:

```sql
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY sehir;
```

Kuralı tek bir sorguda değiştirmek için `COLLATE` yazılır. `"C"` harf koduna göre sıralar, Türkçe harfleri listenin sonuna atar:

```sql ad="Harf koduna göre: İ harfi T'den sonra"
SELECT sehir
FROM   musteri
GROUP  BY sehir
ORDER  BY sehir COLLATE "C";
```

Veritabanın Türkçe kurulmadıysa sorguya `ORDER BY sehir COLLATE "tr-x-icu"` yazarsın. Hangi kuralla kurulduğunu şöyle görürsün (16'da sütunun adı `daticulocale`):

```sql
SELECT datname, datlocale
FROM   pg_database
WHERE  datname = current_database();
```

> [!bilgi] Neden DISTINCT yerine GROUP BY?
> `SELECT DISTINCT` ile birlikte yalnızca `SELECT`'te yazdığın şeye göre sıralayabilirsin. `sehir COLLATE "C"` artık başka bir ifade sayılır ve hata verir. `GROUP BY sehir` de şehirleri teke indirir, sıralamaya karışmaz.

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
dogru: Standart yazım.
SELECT ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi DESC FETCH FIRST 5 ROWS ONLY
```

```alistirma 5.2 Prim sıralaması
Kuryeleri primi çok olandan az olana sırala. Primi boş olanlar en sonda dursun. Primi aynı ya da boş olanları ada göre diz. Sütunlar: `ad`, `prim`.
sirali: evet
ipucu: İki sıralama ölçütü var, virgülle ayrılır. Boşların yerini söyleyen `NULLS` ile başlayan iki kelimelik bir ek var.
ipucu: `ORDER BY prim DESC NULLS LAST, ad`
cozum:
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC NULLS LAST, ad;
ek:
calisan ad='Ali' prim=5000
calisan ad='Zeki' prim=5000
yanlis: Primi boş olanlar en başta. PostgreSQL boşu en büyük sayar, `NULLS LAST` ekle.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim DESC, ad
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
ipucu: `LIMIT` bunu yapamaz. `FETCH FIRST 3 ROWS`'un sonuna eşitlikleri de getiren iki kelime yazılır.
ipucu: `ONLY` yerine `WITH TIES`.
cozum:
SELECT gonderi_id, desi
FROM   gonderi
ORDER  BY desi DESC
FETCH  FIRST 3 ROWS WITH TIES;
ek:
gonderi desi=90
gonderi desi=88
gonderi desi=85
gonderi desi=85
gonderi desi=80
yanlis: Tam üç satır gelmiş, ama üçüncüyle eşit bir kargo dışarıda kalmış.
SELECT gonderi_id, desi FROM gonderi ORDER BY desi DESC, gonderi_id LIMIT 3
```
