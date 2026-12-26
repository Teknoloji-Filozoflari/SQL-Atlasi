---
no: 7
ad: Tarih ve zaman
kisim: 1
ozet: date yalnızca gündür, datetime2 saati de taşır. Gün farkı, ay ekleme, aralık seçme ve o bildik "ayın son günü eksik" hatası.
---
SQL Server'da gün ile an ayrı türlerdir. `date` yalnızca **gündür**, içinde saat yoktur. `datetime2` ise günü ve **saati** birlikte tutar. Tarihle ilgili hataların yarısı bu ikisini karıştırmaktan çıkar.

`gonderi` tablosunda ikisi de var: `soz_tarihi` bir gün (`date`), `kabul_tarihi` ve `teslim_tarihi` birer an (`datetime2(0)`, parantezdeki sayı saniyenin küsurat basamağı).

```sql satir=4
SELECT gonderi_id, soz_tarihi, teslim_tarihi
FROM   gonderi
ORDER  BY gonderi_id;
```

> [!bilgi] Leylek Kargo'da bugün
> Örnek veri 26 Mart 2026 tarihine göre hazırlandı. Sorularda "bugün" geçince `GETDATE()` yerine `'2026-03-26'` yaz, yoksa sonuçlar her gün değişir.

## Tarih yazmak

Tarih tırnak içinde yazılır. Bir tarih sütunuyla karşılaştırınca SQL Server onu kendisi tarihe çevirir: `WHERE soz_tarihi = '2026-03-26'`. Yanında sütun yoksa türünü `CAST` ile söylersin.

| Yazım | Ne verir |
|---|---|
| `CAST('2026-03-26' AS date)` | Gün |
| `CAST('2026-03-26 14:30' AS datetime2(0))` | Gün ve saat |
| `CONVERT(date, '26.03.2026', 104)` | Biçimini senin söylediğin gün. 104, gün.ay.yıl demektir |
| `DATEFROMPARTS(2026, 3, 26)` | Yıl, ay ve günden bir gün |
| `CAST(GETDATE() AS date)` | Bugün |
| `SYSDATETIME()` | Şu an |

Yıl-ay-gün sırası (`'2026-03-26'`) `date` ve `datetime2` için her yerde aynı anlaşılır. `'03.04.2026'` ise bağlantının diline göre 3 Nisan da olabilir 4 Mart da. Böyle bir metin geldiyse biçim numarasını söyle:

```sql
SELECT CAST('03.04.2026' AS date)         AS dile_kalmis,
       CONVERT(date, '03.04.2026', 104)   AS soylenmis;
```

> [!dikkat] Eski tablolarda `datetime` türü
> İş yerinde çoğu tarih sütunu eski `datetime` türündedir. O tür `'2026-03-26'` yazımını da dile göre okur: bağlantının dili Türkçe ise yılın arkasından **günü** bekler, 26'yı ay sanıp hata verir. Daha kötüsü, `'2026-03-04'` hata vermeden 3 Nisan olur. `datetime` ile çalışırken tiresiz yaz: `'20260326'` her dilde aynıdır.

```sql hata ad="Türkçe bağlantıda tireli yazım"
SET LANGUAGE Turkish;
SELECT CAST('2026-03-26' AS datetime) AS tireli;
```

```sql ad="Dili geri al"
SET LANGUAGE us_english;
SELECT CAST('20260326' AS datetime) AS tiresiz;
```

## Tarihten istediğin parçayı almak

`YEAR`, `MONTH` ve `DAY` sayı verir. Saat, hafta gibi öbür parçalar için `DATEPART(parça, tarih)` var. `FORMAT(tarih, biçim)` tarihi istediğin görünümde metne çevirir. `CAST` ise anın gün ve saat kısmını ayırır.

```sql satir=4
SELECT gonderi_id,
       FORMAT(kabul_tarihi, 'dd.MM.yyyy HH:mm')  AS tam,
       MONTH(kabul_tarihi)                       AS ay,
       DATEPART(hour, kabul_tarihi)              AS saat_sayi,
       CAST(kabul_tarihi AS date)                AS gun,
       CAST(kabul_tarihi AS time(0))             AS saat
FROM   gonderi
ORDER  BY gonderi_id;
```

`FORMAT` biçimlerinde büyük küçük harf **fark eder**:

| Biçim | Anlamı | Biçim | Anlamı |
|---|---|---|---|
| `yyyy` | Yıl | `HH` | Saat (00-23) |
| `MM` | Ay numarası | `mm` | **Dakika** (`MM` değil!) |
| `MMMM` | Ay adı | `ss` | Saniye |
| `dd` | Ayın günü | `hh` | Saat (01-12), öğleden sonrası karışır |
| `dddd` | Gün adı | `d` | Baştaki sıfır olmadan gün |

### Türkçe ay adı

Üçüncü değer dildir. Bağlantının ayarı ne olursa olsun istediğin dilde yazar:

```sql satir=4
SELECT gonderi_id,
       FORMAT(kabul_tarihi, 'd MMMM, dddd', 'en-US') AS ingilizce,
       FORMAT(kabul_tarihi, 'd MMMM, dddd', 'tr-TR') AS turkce
FROM   gonderi
ORDER  BY gonderi_id;
```

Eski sorgularda `FORMAT` yerine `CONVERT(nvarchar(10), kabul_tarihi, 104)` görürsün. `26.03.2026` verir, çok satırda daha hızlıdır.

## Tarihle hesap

Tarihe sayı eklenmez, tarihten tarih çıkarılmaz. İkisinin de birer fonksiyonu var:

| Hesap | Sonuç |
|---|---|
| `DATEADD(day, 3, tarih)` | Üç gün sonrası. Geri gitmek için eksi sayı yaz |
| `DATEADD(month, 1, tarih)` | Bir ay sonrası |
| `DATEDIFF(day, önceki, sonraki)` | Aradaki gün sayısı |
| `DATEDIFF(minute, önceki, sonraki)` | Aradaki dakika sayısı |

```sql hata
SELECT CAST('2026-03-26' AS date) + 3 AS uc_gun_sonra;
```

Eski `datetime` türünde `+ 3` çalışır, o yüzden iş yerinde görebilirsin. `DATEADD` ikisinde de çalışır, onu yaz.

`DATEDIFF` farkı saat 00.00'dan kaç kere geçildiğine göre sayar. Yani `day` derken saatlere bakmaz, `year` derken de günlere:

```sql ad="Bir gece, ama bir yıl"
SELECT DATEDIFF(day,  '2026-03-25 23:50', '2026-03-26 00:10') AS gun,
       DATEDIFF(year, '2025-12-31', '2026-01-01')             AS yil;
```

Aradan 20 dakika geçti ama gün değişti, sonuç 1. Bir gece geçti ama yıl değişti, sonuç yine 1. Gün farkında bu tam istediğimiz şeydir, yaş ya da kıdem hesabında ise yanıltır.

```sahne Kargolar kaç gün gecikti?
SELECT gonderi_id,
       DATEDIFF(day, soz_tarihi, teslim_tarihi) AS gecikme
FROM   gonderi
WHERE  CAST(teslim_tarihi AS date) > soz_tarihi
=== İki sütun, iki tür
isik: FROM   gonderi
Söz verilen tarih yalnızca bir gün. Teslim ise gerçek saatiyle tutuluyor.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, FORMAT(soz_tarihi, 'dd.MM') AS soz, FORMAT(teslim_tarihi, 'dd.MM HH:mm') AS teslim FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Doğrudan karşılaştırsak ne olurdu?
Gün ile an karşılaştırılınca gün, **gece yarısı** sayılır. 1005, 1006 ve 1007 söz verilen gün teslim edilmiş ama saat 12.03, gece yarısından büyük. `teslim_tarihi > soz_tarihi` yazsaydık onları da gecikmiş sayardık.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN CAST(teslim_tarihi AS date) = soz_tarihi THEN 'isik' END AS "_t", gonderi_id, FORMAT(CAST(soz_tarihi AS datetime2(0)), 'dd.MM HH:mm') AS "soz (an olarak)", FORMAT(teslim_tarihi, 'dd.MM HH:mm') AS teslim, IIF(teslim_tarihi > soz_tarihi, 'evet', 'hayır') AS "teslim > soz" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== CAST saati atar
isik: CAST(teslim_tarihi AS date)
`CAST(teslim_tarihi AS date)` anın yalnızca gününü bırakır. Artık iki taraf da gün.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, FORMAT(soz_tarihi, 'dd.MM') AS soz, FORMAT(CAST(teslim_tarihi AS date), 'dd.MM') AS "teslim (gün)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Gerçekten geciken kalır
isik: WHERE  CAST(teslim_tarihi AS date) > soz_tarihi
Söz verilen gün teslim edilenler elendi, listede yalnızca ertesi güne kalanlar var.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN CAST(teslim_tarihi AS date) > soz_tarihi THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, FORMAT(soz_tarihi, 'dd.MM') AS soz, FORMAT(CAST(teslim_tarihi AS date), 'dd.MM') AS "teslim (gün)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Fark tam gün
isik: DATEDIFF(day, soz_tarihi, teslim_tarihi) AS gecikme
`DATEDIFF` önce **önceki** tarihi ister. Sırayı ters yazarsan sonuç eksi çıkar. Saatlere bakmadığı için burada `CAST` gerekmez.
--- Sonuç (ilk 8 kargo içinden)
SELECT gonderi_id AS "_k", gonderi_id, DATEDIFF(day, soz_tarihi, teslim_tarihi) AS gecikme FROM gonderi WHERE gonderi_id <= 1008 AND CAST(teslim_tarihi AS date) > soz_tarihi ORDER BY gonderi_id
```

### Dönem başı, ay ekleme, yaş

`DATETRUNC` bir tarihi ayın, yılın, haftanın başına çeker. {2022+} `EOMONTH` ayın son gününü verir.

```sql
SELECT DATETRUNC(month,    CAST('2026-03-26' AS date)) AS ay_basi,
       DATETRUNC(year,     CAST('2026-03-26' AS date)) AS yil_basi,
       DATETRUNC(iso_week, CAST('2026-03-26' AS date)) AS pazartesi,
       EOMONTH('2026-03-26')                           AS ay_sonu,
       DATEADD(month, 1, CAST('2026-01-31' AS date))   AS bir_ay_sonra;
```

31 Ocak'a bir ay ekleyince 28 Şubat gelir, 3 Mart'a taşmaz. Ay sonlarıyla uğraşırken 30 gün eklemek yerine `DATEADD(month, 1, ...)` yaz.

> [!dikkat] Hafta pazar günü mü başlar?
> `week` haftayı bağlantının diline göre başlatır, İngilizcede **pazar** günü. `iso_week` her zaman pazartesiyi verir.

**Tamamlanan** yılı bulmak için iki adım gerekir. Önce `DATEDIFF(year, ...)` ile yılların farkını al. Sonra yıl dönümü bu yıl henüz gelmediyse bir çıkar:

```sql satir=4
SELECT ad, ise_giris,
       DATEDIFF(year, ise_giris, '2026-03-26') AS yil_farki,
       DATEDIFF(year, ise_giris, '2026-03-26')
         - CASE WHEN DATEADD(year, DATEDIFF(year, ise_giris, '2026-03-26'), ise_giris) > '2026-03-26'
                THEN 1 ELSE 0 END AS tam_yil
FROM   calisan
WHERE  gorev = 'Şube Müdürü'
ORDER  BY ise_giris;
```

`DATEADD(year, fark, ise_giris)` bu yılki yıl dönümüdür. Bugünden sonraysa o yıl henüz dolmamıştır.

## Bir ayı seçmek: son günün saatleri

"Şubat ayının teslimleri" sorusu çok masum görünür.

```sql ad="Bir teslim eksik"
SELECT COUNT(*) AS adet
FROM   gonderi
WHERE  teslim_tarihi BETWEEN '2026-02-01' AND '2026-02-28';
```

```sql ad="Doğrusu"
SELECT COUNT(*) AS adet
FROM   gonderi
WHERE  teslim_tarihi >= '2026-02-01'
AND    teslim_tarihi <  '2026-03-01';
```

`teslim_tarihi` bir an olduğu için `'2026-02-28'` o günün **gece yarısı** sayıldı. 28 Şubat öğleden sonra yapılan teslim bundan büyük, dışarıda kaldı. Aralığı her zaman şöyle kur: **başlangıç dahil, bir sonraki dönemin başı hariç.** Sütun `date` ise `BETWEEN` güvenlidir, ama bu kalıp ikisinde de çalışır.

> [!is] Sütunu WHERE içinde çevirmek
> `WHERE YEAR(teslim_tarihi) = 2026 AND MONTH(teslim_tarihi) = 2` doğru sonuç verir. Ama tablo milyonlarca satırsa ve o sütunda index varsa, sütunu fonksiyona soktuğun için index işe yaramaz. `>= '2026-02-01' AND < '2026-03-01'` aynı sonucu index'le verir. `CAST(teslim_tarihi AS date)` bunun bir istisnası, SQL Server onu aralığa kendisi çevirir.

```tahmin
`kabul_tarihi` içinde saat var. 17 Mart'ta iki kargo kabul edildi. Bu sorgu kaç satır getirir?
~~~
SELECT gonderi_id FROM gonderi
WHERE  kabul_tarihi = '2026-03-17'
~~~
* 0
- 1
- 2
kanit: SELECT COUNT(*) FROM gonderi WHERE kabul_tarihi = '2026-03-17'
> Kabuller 09.50 ve 13.20'de yapılmış. Karşılaştırmada `'2026-03-17'` tam gece yarısı sayılır. Hiçbiri eşit değil.
```

## Süreler

SQL Server'da "90 dakika" diye bir süre türü yok. Süre bir sayıdır, birimini `DATEDIFF`'e sen söylersin:

```sql
SELECT DATEADD(minute, 90, CAST('2026-03-26 09:00' AS datetime2(0)))       AS bir_bucuk_saat,
       DATEDIFF(minute, '2026-03-26 09:30', '2026-03-27 11:00')            AS dakika,
       DATEDIFF(minute, '2026-03-26 09:30', '2026-03-27 11:00') / 60.0     AS saat,
       DATEDIFF(hour,   '2026-03-26 09:30', '2026-03-27 11:00')            AS saat_yanlis;
```

Gerçek fark 25,5 saat. `DATEDIFF(hour, ...)` saat başlarını saydığı için 26 verir. Küsuratı istiyorsan küçük birimde say, sonra böl. `60` değil `60.0` yaz, yoksa tam sayı bölmesi küsuratı atar.

> [!is] "The datediff function resulted in an overflow"
> `DATEDIFF` bir `int` verir. Yılları saniye ya da milisaniye olarak saymaya kalkarsan sığmaz. `DATEDIFF_BIG` aynı işi büyük sayıyla yapar.

## Saat hangi ülkenin saati?

- `datetime2`: duvar saati. "26 Mart 14.30" der, hangi ülkede olduğunu söylemez.
- `datetimeoffset`: duvar saati ve UTC'ye uzaklığı. `2026-03-26 14:30 +03:00` dünyadaki tek bir andır.

`GETDATE()` ve `SYSDATETIME()` **sunucunun** saatini verir, senin bilgisayarınınkini değil. Bağlantıya özel bir saat dilimi ayarı da yoktur:

```sql
SELECT SYSDATETIME()        AS sunucu_saati,
       SYSUTCDATETIME()     AS utc,
       SYSDATETIMEOFFSET()  AS farkiyla;
```

> [!dikkat] Bulutta GETDATE() üç saat geri kalabilir
> Azure'daki ve Docker'daki sunucular çoğunlukla UTC ile çalışır. Türkiye'de gece 03.00'e kadar orada `CAST(GETDATE() AS date)` **dünü** verir. Türkiye saatini açıkça istemek için: `SYSDATETIMEOFFSET() AT TIME ZONE 'Turkey Standard Time'`.

`AT TIME ZONE` iki yönde çalışır. Duvar saatine uygulanınca "bu şu ülkenin saati" der, `datetimeoffset`'e uygulanınca "bunu şu ülkenin saatiyle göster" der. Türkiye saatini başka bir ülkenin saatine çevirmek için ikisi arka arkaya yazılır:

```sql satir=4
SELECT gonderi_id,
       FORMAT(kabul_tarihi, 'dd.MM HH:mm') AS istanbul,
       FORMAT(kabul_tarihi AT TIME ZONE 'Turkey Standard Time'
                           AT TIME ZONE 'UTC', 'dd.MM HH:mm') AS utc
FROM   gonderi
ORDER  BY gonderi_id;
```

SQL Server bölge adlarını Windows'tan alır: `Avrupa/İstanbul` benzeri adlar değil `Turkey Standard Time` yazarsın. Bildiği adların listesi `sys.time_zone_info` görünümündedir:

```sql
SELECT name, current_utc_offset
FROM   sys.time_zone_info
WHERE  name IN ('Turkey Standard Time', 'W. Europe Standard Time', 'UTC')
ORDER  BY name;
```

Adındaki "Standard" seni yanıltmasın, yaz saatini de bilir. Saat dilimini `+03:00` gibi sayıyla yazarsan bunu bilemez. Almanya 2026'da saatini 29 Mart'ta değiştiriyor:

```sql
SELECT CAST('2026-03-28 12:00' AS datetime2(0)) AT TIME ZONE 'Turkey Standard Time' AT TIME ZONE 'W. Europe Standard Time' AS mart_28,
       CAST('2026-03-30 12:00' AS datetime2(0)) AT TIME ZONE 'Turkey Standard Time' AT TIME ZONE 'W. Europe Standard Time' AS mart_30;
```

> [!is] Yeni tabloda hangisini seçmeli?
> Bir şeyin **ne zaman olduğunu** birden çok ülke için tutuyorsan `datetimeoffset` seç. Leylek Kargo tek ülkede çalıştığı için `datetime2` kullanıyor.

```alistirma 7.1 Mart ayının teslimleri
Teslim tarihi 2026 Mart ayında olan kargoların `gonderi_id` ve `teslim_tarihi` değerlerini getir.
ipucu: `BETWEEN` yazma. Ayın ilk günü dahil, sonraki ayın ilk günü hariç bir aralık kur.
ipucu: `teslim_tarihi >= '2026-03-01' AND teslim_tarihi < ...` diye başla, üst sınırı sen koy.
cozum:
SELECT gonderi_id, teslim_tarihi
FROM   gonderi
WHERE  teslim_tarihi >= '2026-03-01'
AND    teslim_tarihi <  '2026-04-01';
ek:
gonderi durum='TESLIM' teslim_tarihi='2026-03-01 00:00:00'
gonderi durum='TESLIM' teslim_tarihi='2026-02-28 23:59:59'
gonderi durum='TESLIM' teslim_tarihi='2026-03-31 18:20:00'
gonderi durum='TESLIM' teslim_tarihi='2026-04-01 00:00:00'
gonderi durum='TESLIM' teslim_tarihi='2026-04-02 09:00:00'
gonderi durum='TESLIM' teslim_tarihi='2025-03-12 09:00:00'
yanlis: Bu, Mart'ta **kabul edilen** kargolar. Teslim tarihi isteniyor.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE kabul_tarihi >= '2026-03-01' AND kabul_tarihi < '2026-04-01'
yanlis: Üst sınır yok: Nisan'da teslim edilen kargolar da listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi >= '2026-03-01'
yanlis: `BETWEEN` ile 31 Mart'ın yalnızca gece yarısı alınıyor, o gün saat 18.20'de teslim edilen kargo dışarıda kalıyor. Üst sınırı `< '2026-04-01'` yaz.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi BETWEEN '2026-03-01' AND '2026-03-31'
yanlis: Yalnızca aya bakmışsın, geçen yılın Mart'ı da gelir.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE MONTH(teslim_tarihi) = 3
dogru: Ayın başına çekip eşitlik sormak da doğru.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE DATETRUNC(month, teslim_tarihi) = '2026-03-01'
```

```alistirma 7.2 Söz geçti, kargo gelmedi
Bugün 26 Mart 2026. Söz tarihi bugünden **önce** olduğu halde teslim tarihi boş olan ve iade de olmamış kargoların `gonderi_id`, `durum`, `soz_tarihi` ve kaç gün geçtiğini (`gecen_gun`) getir.
ipucu: Üç koşul var: söz geçmiş, teslim boş, iade değil. Geçen günü `DATEDIFF` sayar, önce **önceki** tarihi ister.
ipucu: `DATEDIFF(day, soz_tarihi, '2026-03-26') AS gecen_gun`, süzmede `teslim_tarihi IS NULL` ve `durum <> 'IADE'`.
cozum:
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, '2026-03-26') AS gecen_gun
FROM   gonderi
WHERE  soz_tarihi < '2026-03-26'
AND    teslim_tarihi IS NULL
AND    durum <> 'IADE';
ek:
gonderi soz_tarihi='2026-03-25'
gonderi soz_tarihi='2026-03-26'
gonderi durum='KABUL' soz_tarihi='2026-03-24'
yanlis: İade edilmiş kargolar da listede.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, '2026-03-26') AS gecen_gun FROM gonderi WHERE soz_tarihi < '2026-03-26' AND teslim_tarihi IS NULL
yanlis: Tarihlerin sırası ters, sayılar eksi çıkmış. `DATEDIFF`'e önce önceki tarihi ver.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, '2026-03-26', soz_tarihi) AS gecen_gun FROM gonderi WHERE soz_tarihi < '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
yanlis: Sözü bugün olan kargo henüz gecikmedi, sınır bugünden **önce** olmalı: `<`, `<=` değil.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(day, soz_tarihi, '2026-03-26') AS gecen_gun FROM gonderi WHERE soz_tarihi <= '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
```

```alistirma 7.3 Kıdem
Kuryelerin `ad`, `ise_giris` değerlerini ve 26 Mart 2026 itibarıyla **tamamladığı** yıl sayısını `kidem` adıyla getir.
ipucu: Yıl dönümü bu yıl henüz gelmemişse o yıl sayılmaz. `DATEDIFF(year, ...)` ile başla, gerekirse bir çıkar.
ipucu: Bu yılki yıl dönümü: `DATEADD(year, DATEDIFF(year, ise_giris, '2026-03-26'), ise_giris)`. Bugünden büyükse farktan 1 çıkar.
cozum:
SELECT ad, ise_giris,
       DATEDIFF(year, ise_giris, '2026-03-26')
         - CASE WHEN DATEADD(year, DATEDIFF(year, ise_giris, '2026-03-26'), ise_giris) > '2026-03-26'
                THEN 1 ELSE 0 END AS kidem
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Tam' ise_giris='2023-03-26'
calisan ad='Birgün' ise_giris='2023-03-27'
calisan ad='Dün' ise_giris='2023-03-25'
calisan ad='Yılbaşı' ise_giris='2020-12-31'
yanlis: İki yılın farkı kıdem değildir. Yıl dönümü henüz gelmemiş olanlar bir fazla çıkıyor.
SELECT ad, ise_giris, DATEDIFF(year, ise_giris, '2026-03-26') AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Yılda hep 365 gün yok, dört yılda bir fazladan gün var. Yıl dönümü bugüne yakın olan kuryelerde bir yıl fazla çıkar.
SELECT ad, ise_giris, DATEDIFF(day, ise_giris, '2026-03-26') / 365 AS kidem FROM calisan WHERE gorev = 'Kurye'
dogru: Ayları sayıp 12'ye bölmek ve ayın gününü ayrıca kontrol etmek de olur.
SELECT ad, ise_giris, (DATEDIFF(month, ise_giris, '2026-03-26') - IIF(DAY(ise_giris) > 26, 1, 0)) / 12 AS kidem FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 7.4 Akşam kabulleri
Saat 17.00 ya da sonrasında kabul edilen kargoların `gonderi_id` değerini ve kabul saatini `saat` adıyla `17:25` biçiminde getir.
ipucu: Tarihin saat kısmını iki kere kullanacaksın: süzerken sayı olarak, gösterirken metin olarak.
ipucu: `DATEPART(hour, kabul_tarihi)` saati, `FORMAT(kabul_tarihi, 'HH:mm')` saati ve dakikayı verir.
cozum:
SELECT gonderi_id, FORMAT(kabul_tarihi, 'HH:mm') AS saat
FROM   gonderi
WHERE  DATEPART(hour, kabul_tarihi) >= 17;
ek:
gonderi kabul_tarihi='2026-03-20 17:00:00'
gonderi kabul_tarihi='2026-03-20 16:59:59'
gonderi kabul_tarihi='2026-03-20 05:30:00'
yanlis: Dakika yerine ay yazmışsın. Büyük `MM` ay, küçük `mm` dakika.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'HH:MM') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) >= 17
yanlis: Saatler 12'lik düzende çıkmış. `hh` yerine `HH` yaz.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'hh:mm') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) >= 17
yanlis: Saat 17.00 ile 17.59 arası eksik kalmış. `> 17` değil `>= 17`.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'HH:mm') AS saat FROM gonderi WHERE DATEPART(hour, kabul_tarihi) > 17
dogru: Saati `CAST(... AS time)` ile ayırıp karşılaştırmak da olur.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'HH:mm') AS saat FROM gonderi WHERE CAST(kabul_tarihi AS time(0)) >= '17:00'
dogru: Metin olarak karşılaştırmak da burada doğru sonuç verir, çünkü saat hep iki haneli.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'HH:mm') AS saat FROM gonderi WHERE FORMAT(kabul_tarihi, 'HH:mm') >= '17:00'
```

```alistirma 7.5 Berlin'deki ortağa
Almanya'daki ortağın, 1001 ile 1010 arasındaki kargoların kabul saatini **kendi saatiyle** görmek istiyor. `gonderi_id` ve Berlin saatiyle kabul zamanını (`berlin`, `26.03.2026 14:30` biçiminde) getir. Tablodaki saatler Türkiye saatidir.
sart: W. Europe Standard Time => Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `W. Europe Standard Time`.
ipucu: Almanya'nın Windows'taki adı `W. Europe Standard Time`. İki adım var: önce tarihin hangi ülkenin saati olduğunu söyle, sonra Berlin'e çevir. Yazmayı en sona bırak.
ipucu: `kabul_tarihi AT TIME ZONE 'Turkey Standard Time'` birinci adım, arkasına bir `AT TIME ZONE 'W. Europe Standard Time'` ikincisi. Sonucu `FORMAT` ile yaz.
cozum:
SELECT gonderi_id,
       FORMAT(kabul_tarihi AT TIME ZONE 'Turkey Standard Time'
                            AT TIME ZONE 'W. Europe Standard Time', 'dd.MM.yyyy HH:mm') AS berlin
FROM   gonderi
WHERE  gonderi_id BETWEEN 1001 AND 1010;
ek:
UPDATE gonderi SET kabul_tarihi = '2026-07-01 00:30:00' WHERE gonderi_id = 1010
gonderi gonderi_id=1000
yanlis: Saatler hâlâ Türkiye saati. `AT TIME ZONE` ile çevirmemişsin.
SELECT gonderi_id, FORMAT(kabul_tarihi, 'dd.MM.yyyy HH:mm') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Ters yönde çevirmişsin. Tablodaki saat Berlin'in değil Türkiye'nin saati, **ilk** `AT TIME ZONE` onu söylemeli. Tek `AT TIME ZONE 'W. Europe Standard Time'` yazarsan da aynı şey olur.
SELECT gonderi_id, FORMAT(kabul_tarihi AT TIME ZONE 'W. Europe Standard Time' AT TIME ZONE 'Turkey Standard Time', 'dd.MM.yyyy HH:mm') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `W. Europe Standard Time`.
SELECT gonderi_id, FORMAT(DATEADD(hour, -2, kabul_tarihi), 'dd.MM.yyyy HH:mm') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
```
