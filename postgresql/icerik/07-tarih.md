---
no: 7
ad: Tarih ve zaman
kisim: 1
ozet: date yalnızca gündür, timestamp saati de taşır. Gün çıkarma, ay ekleme, aralık seçme ve o bildik "ayın son günü eksik" hatası.
---
PostgreSQL'de gün ile an ayrı türlerdir. `date` yalnızca **gündür**, içinde saat yoktur. `timestamp` ise günü ve **saati** birlikte tutar. Tarihle ilgili hataların yarısı bu ikisini karıştırmaktan çıkar.

`gonderi` tablosunda ikisi de var: `soz_tarihi` bir gün (`date`), `kabul_tarihi` ve `teslim_tarihi` birer an (`timestamp`).

```sql satir=4
SELECT gonderi_id, soz_tarihi, teslim_tarihi
FROM   gonderi
ORDER  BY gonderi_id;
```

> [!bilgi] Leylek Kargo'da bugün
> Örnek veri 26 Mart 2026 tarihine göre hazırlandı. Sorularda "bugün" geçince `current_date` yerine `DATE '2026-03-26'` yaz, yoksa sonuçlar her gün değişir.

## Tarih yazmak

| Yazım | Ne verir |
|---|---|
| `DATE '2026-03-26'` | Gün |
| `TIMESTAMP '2026-03-26 14:30'` | Gün ve saat |
| `TO_DATE('26.03.2026', 'DD.MM.YYYY')` | Biçimini senin söylediğin gün |
| `TO_TIMESTAMP('26.03.2026 14:30', 'DD.MM.YYYY HH24:MI')` | Biçimini senin söylediğin an |
| `current_date` | Bugün |
| `now()` | Şu an, saat dilimiyle birlikte |
| `localtimestamp` | Şu an, saat dilimi olmadan |

`current_date` ve `localtimestamp` parantezsiz yazılır. Oracle'daki `SYSDATE` PostgreSQL'de yoktur.

Yıl-ay-gün sırası (`'2026-03-26'`) her yerde aynı anlaşılır. `'03.04.2026'` ise bağlantının ayarına göre 3 Nisan da olabilir 4 Mart da. Böyle bir metin geldiyse biçimini `TO_DATE` ile söyle:

```sql
SELECT '03.04.2026'::date                  AS ayara_kalmis,
       TO_DATE('03.04.2026', 'DD.MM.YYYY') AS soylenmis;
```

## Tarihten istediğin parçayı almak

`EXTRACT` bir parçayı sayı olarak verir. `TO_CHAR(tarih, biçim)` tarihi istediğin görünümde metne çevirir. `::date` ve `::time` ise anın gün ve saat kısmını ayırır.

```sql satir=4
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi, 'DD.MM.YYYY HH24:MI')  AS tam,
       EXTRACT(MONTH FROM kabul_tarihi)             AS ay,
       kabul_tarihi::date                           AS gun,
       kabul_tarihi::time                           AS saat
FROM   gonderi
ORDER  BY gonderi_id;
```

| Biçim | Anlamı | Biçim | Anlamı |
|---|---|---|---|
| `YYYY` | Yıl | `HH24` | Saat (0-23) |
| `MM` | Ay numarası | `MI` | **Dakika** (`MM` değil!) |
| `Month` | Ay adı | `SS` | Saniye |
| `DD` | Ayın günü | `Q` | Çeyrek |
| `Day` | Gün adı | `IW` | Yılın haftası |

`FM` öne yazılınca ay ve gün adlarının sonuna eklenen boşlukları ve baştaki sıfırı atar.

### Ay adı neden İngilizce geliyor?

`TO_CHAR(..., 'Month')` her zaman İngilizce yazar. `TMMonth` yazınca `lc_time` ayarının dili kullanılır, ama bunun için sunucuda o dilin kurulu olması gerekir. Docker imajında Türkçe kurulu gelmez. Her yerde çalışan yol, adları kendin vermektir:

```sql satir=4
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi, 'FMDD Month, FMDay') AS ingilizce,
       EXTRACT(DAY FROM kabul_tarihi) || ' ' ||
       (ARRAY['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz',
              'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'])[EXTRACT(MONTH FROM kabul_tarihi)::int] AS turkce
FROM   gonderi
ORDER  BY gonderi_id;
```

`ARRAY[...]` sıralı bir listedir, `[3]` üçüncü elemanını verir.

## Tarihle hesap

| Hesap | Sonuç |
|---|---|
| `date + 3` | Üç gün sonrası (`date`) |
| `date - date` | Aradaki **gün sayısı** (tam sayı) |
| `timestamp + INTERVAL '3 days'` | Üç gün sonrası, aynı saat |
| `timestamp - timestamp` | Bir **süre** (`interval`): `6 days 02:00:00` |

`timestamp + 3` hata verir. Bir ana sayı eklenmez, süre eklenir:

```sql hata
SELECT TIMESTAMP '2026-03-26 14:30' + 3 AS uc_gun_sonra;
```

```sahne Kargolar kaç gün gecikti?
SELECT gonderi_id,
       teslim_tarihi::date - soz_tarihi AS gecikme
FROM   gonderi
WHERE  teslim_tarihi::date > soz_tarihi
=== İki sütun, iki tür
isik: FROM   gonderi
Söz verilen tarih yalnızca bir gün. Teslim ise gerçek saatiyle tutuluyor.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM') AS soz, TO_CHAR(teslim_tarihi, 'DD.MM HH24:MI') AS teslim FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Doğrudan karşılaştırsak ne olurdu?
Gün ile an karşılaştırılınca gün, **gece yarısı** sayılır. 1005, 1006 ve 1007 söz verilen gün teslim edilmiş ama saat 12.03, gece yarısından büyük. `teslim_tarihi > soz_tarihi` yazsaydık onları da gecikmiş sayardık.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN teslim_tarihi::date = soz_tarihi THEN 'isik' END AS "_t", gonderi_id, TO_CHAR(soz_tarihi::timestamp, 'DD.MM HH24:MI') AS "soz (an olarak)", TO_CHAR(teslim_tarihi, 'DD.MM HH24:MI') AS teslim, teslim_tarihi > soz_tarihi AS "teslim > soz" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== ::date saati atar
isik: teslim_tarihi::date
`teslim_tarihi::date` anın yalnızca gününü bırakır. Artık iki taraf da gün.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM') AS soz, TO_CHAR(teslim_tarihi::date, 'DD.MM') AS "teslim::date" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Gerçekten geciken kalır
isik: WHERE  teslim_tarihi::date > soz_tarihi
Söz verilen gün teslim edilenler elendi, listede yalnızca ertesi güne kalanlar var.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN teslim_tarihi::date > soz_tarihi THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM') AS soz, TO_CHAR(teslim_tarihi::date, 'DD.MM') AS "teslim::date" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Fark tam gün
isik: teslim_tarihi::date - soz_tarihi AS gecikme
İki günün farkı tam sayıdır.
--- Sonuç (ilk 8 kargo içinden)
SELECT gonderi_id AS "_k", gonderi_id, teslim_tarihi::date - soz_tarihi AS gecikme FROM gonderi WHERE gonderi_id <= 1008 AND teslim_tarihi::date > soz_tarihi ORDER BY gonderi_id
```

### Dönem başı, ay ekleme, yaş

`date_trunc` bir anı ayın, yılın, haftanın başına çeker. Sonucu bir andır, yalnızca günü istiyorsan `::date` ekle.

```sql
SELECT date_trunc('month', DATE '2026-03-26')::date   AS ay_basi,
       date_trunc('year',  DATE '2026-03-26')::date   AS yil_basi,
       date_trunc('week',  DATE '2026-03-26')::date   AS pazartesi,
       (date_trunc('month', DATE '2026-03-26')
          + INTERVAL '1 month - 1 day')::date         AS ay_sonu,
       (DATE '2026-01-31' + INTERVAL '1 month')::date AS bir_ay_sonra;
```

31 Ocak'a bir ay ekleyince 28 Şubat gelir, 3 Mart'a taşmaz. Ay sonlarıyla uğraşırken `+ 30` yazmak yerine `INTERVAL '1 month'` kullan.

`AGE` iki tarih arasını yıl, ay ve gün olarak verir. Tamamlanan yılı içinden `EXTRACT` ile alırsın:

```sql
SELECT AGE(DATE '2026-03-26', DATE '2019-04-02')                     AS yas,
       EXTRACT(YEAR FROM AGE(DATE '2026-03-26', DATE '2019-04-02'))  AS tam_yil,
       DATE '2026-03-26' - DATE '2019-04-02'                         AS gun;
```

## Bir ayı seçmek: son günün saatleri

"Şubat ayının teslimleri" sorusu çok masum görünür.

```sql ad="Bir teslim eksik"
SELECT COUNT(*) AS adet
FROM   gonderi
WHERE  teslim_tarihi BETWEEN DATE '2026-02-01' AND DATE '2026-02-28';
```

```sql ad="Doğrusu"
SELECT COUNT(*) AS adet
FROM   gonderi
WHERE  teslim_tarihi >= DATE '2026-02-01'
AND    teslim_tarihi <  DATE '2026-03-01';
```

`teslim_tarihi` bir an olduğu için `DATE '2026-02-28'` o günün **gece yarısı** sayıldı. 28 Şubat öğleden sonra yapılan teslim bundan büyük, dışarıda kaldı. Aralığı her zaman şöyle kur: **başlangıç dahil, bir sonraki dönemin başı hariç.** Sütun `date` ise `BETWEEN` güvenlidir, ama bu kalıp ikisinde de çalışır.

> [!is] Sütunu WHERE içinde çevirmek
> `WHERE teslim_tarihi::date = DATE '2026-02-26'` doğru sonuç verir. Ama tablo milyonlarca satırsa ve o sütunda index varsa, sütunu çevirdiğin için index işe yaramaz. `>= DATE '2026-02-26' AND < DATE '2026-02-27'` aynı sonucu index'le verir.

```tahmin
`kabul_tarihi` içinde saat var. 17 Mart'ta iki kargo kabul edildi. Bu sorgu kaç satır getirir?
~~~
SELECT gonderi_id FROM gonderi
WHERE  kabul_tarihi = DATE '2026-03-17'
~~~
* 0
- 1
- 2
kanit: SELECT COUNT(*) FROM gonderi WHERE kabul_tarihi = DATE '2026-03-17'
> Kabuller 09.50 ve 13.20'de yapılmış. Karşılaştırmada `DATE '2026-03-17'` tam gece yarısı sayılır. Hiçbiri eşit değil.
```

## Süreler: INTERVAL

Süre tek tırnak içinde, okunduğu gibi yazılır: `INTERVAL '90 minutes'`, `INTERVAL '1 month 3 days'`.

```sql
SELECT TIMESTAMP '2026-03-26 09:00' + INTERVAL '90 minutes'                AS bir_bucuk_saat,
       TIMESTAMP '2026-03-26 17:00' - TIMESTAMP '2026-03-26 09:30'         AS fark,
       EXTRACT(EPOCH FROM TIMESTAMP '2026-03-27 11:00'
                        - TIMESTAMP '2026-03-26 09:30') / 3600             AS saat;
```

Süreyi tek bir sayıya çevirmenin yolu `EXTRACT(EPOCH FROM ...)`: sürenin **toplam saniyesini** verir. 3600'e bölersen saat, 86400'e bölersen gün olur.

> [!dikkat] EXTRACT(HOUR FROM süre) toplam saat değildir
> `1 day 01:30:00` süresinden `EXTRACT(HOUR ...)` **1** verir, 25 değil: günler ayrı durur. Toplam için `EPOCH` kullan.

## Saat hangi ülkenin saati?

- `timestamp`: duvar saati. "26 Mart 14.30" der, hangi ülkede olduğunu söylemez.
- `timestamp with time zone`, kısa adıyla `timestamptz`: dünyadaki tek bir an. İçeride UTC olarak tutulur, sana **bağlantının** saatiyle gösterilir.

`now()` ikinci türdendir. Aynı an, bağlantının ayarı değişince başka saat gibi görünür:

```sql
SET TIME ZONE 'Europe/Istanbul';
SELECT TIMESTAMPTZ '2026-03-26 12:00+00' AS ayni_an;

SET TIME ZONE 'Asia/Tokyo';
SELECT TIMESTAMPTZ '2026-03-26 12:00+00' AS ayni_an;

SET TIME ZONE 'Europe/Istanbul';
```

> [!dikkat] current_date de bağlantıya bağlıdır
> Bağlantının saat dilimi UTC ise Türkiye'de gece 03.00'e kadar `current_date` **dünü** verir. Ayarını `SHOW timezone` ile görürsün. DBeaver bilgisayarının saat dilimini kendisi ayarlar. Uygulama ve zamanlanmış işler ise çoğu zaman sunucunun ayarıyla çalışır.

`AT TIME ZONE` iki yönde çalışır. Duvar saatine uygulanınca "bu şu ülkenin saati" der, ana uygulanınca "bunu şu ülkenin saatiyle göster" der. Türkiye saatini başka bir ülkenin saatine çevirmek için ikisi arka arkaya yazılır:

```sql satir=4
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi, 'DD.MM HH24:MI') AS istanbul,
       TO_CHAR(kabul_tarihi AT TIME ZONE 'Europe/Istanbul'
                            AT TIME ZONE 'UTC', 'DD.MM HH24:MI') AS utc
FROM   gonderi
ORDER  BY gonderi_id;
```

Saat dilimini `+03:00` gibi sayıyla değil, bölge adıyla yaz. Birçok ülke yazın saatini ileri alır, ad bunu bilir, sayı bilmez. Almanya 2026'da saatini 29 Mart'ta değiştiriyor:

```sql
SELECT TIMESTAMP '2026-03-28 12:00' AT TIME ZONE 'Europe/Istanbul' AT TIME ZONE 'Europe/Berlin' AS mart_28,
       TIMESTAMP '2026-03-30 12:00' AT TIME ZONE 'Europe/Istanbul' AT TIME ZONE 'Europe/Berlin' AS mart_30;
```

> [!is] Yeni tabloda hangisini seçmeli?
> Bir şeyin **ne zaman olduğunu** tutuyorsan `timestamptz` seç, ülkeler ve yaz saati arasında karışmaz. Leylek Kargo'nun tabloları tek ülkede çalıştığı için `timestamp` kullanıyor.

```alistirma 7.1 Mart ayının teslimleri
Teslim tarihi 2026 Mart ayında olan kargoların `gonderi_id` ve `teslim_tarihi` değerlerini getir.
ipucu: `BETWEEN` yazma. Ayın ilk günü dahil, sonraki ayın ilk günü hariç bir aralık kur.
ipucu: `teslim_tarihi >= DATE '2026-03-01' AND teslim_tarihi < ...` diye başla, üst sınırı sen koy.
cozum:
SELECT gonderi_id, teslim_tarihi
FROM   gonderi
WHERE  teslim_tarihi >= DATE '2026-03-01'
AND    teslim_tarihi <  DATE '2026-04-01';
ek:
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-01 00:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-02-28 23:59:59'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-31 18:20:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-04-01 00:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-04-02 09:00:00'
gonderi durum='TESLIM' teslim_tarihi=TIMESTAMP '2025-03-12 09:00:00'
yanlis: Bu, Mart'ta **kabul edilen** kargolar. Teslim tarihi isteniyor.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE kabul_tarihi >= DATE '2026-03-01' AND kabul_tarihi < DATE '2026-04-01'
yanlis: Üst sınır yok: Nisan'da teslim edilen kargolar da listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi >= DATE '2026-03-01'
yanlis: `BETWEEN` ile 31 Mart'ın yalnızca gece yarısı alınıyor, o gün saat 18.20'de teslim edilen kargo dışarıda kalıyor. Üst sınırı `< DATE '2026-04-01'` yaz.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE teslim_tarihi BETWEEN DATE '2026-03-01' AND DATE '2026-03-31'
yanlis: Yalnızca aya bakmışsın, geçen yılın Mart'ı da gelir.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE EXTRACT(MONTH FROM teslim_tarihi) = 3
dogru: Ayın başına çekip eşitlik sormak da doğru.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE date_trunc('month', teslim_tarihi) = DATE '2026-03-01'
```

```alistirma 7.2 Söz geçti, kargo gelmedi
Bugün 26 Mart 2026. Söz tarihi bugünden **önce** olduğu halde teslim tarihi boş olan ve iade de olmamış kargoların `gonderi_id`, `durum`, `soz_tarihi` ve kaç gün geçtiğini (`gecen_gun`) getir.
ipucu: Üç koşul var: söz geçmiş, teslim boş, iade değil. Geçen gün için iki tarihi birbirinden çıkarman yeter.
ipucu: `DATE '2026-03-26' - soz_tarihi AS gecen_gun`, süzmede `teslim_tarihi IS NULL` ve `durum <> 'IADE'`.
cozum:
SELECT gonderi_id, durum, soz_tarihi, DATE '2026-03-26' - soz_tarihi AS gecen_gun
FROM   gonderi
WHERE  soz_tarihi < DATE '2026-03-26'
AND    teslim_tarihi IS NULL
AND    durum <> 'IADE';
ek:
gonderi soz_tarihi=DATE '2026-03-25'
gonderi soz_tarihi=DATE '2026-03-26'
gonderi durum='KABUL' soz_tarihi=DATE '2026-03-24'
yanlis: İade edilmiş kargolar da listede.
SELECT gonderi_id, durum, soz_tarihi, DATE '2026-03-26' - soz_tarihi AS gecen_gun FROM gonderi WHERE soz_tarihi < DATE '2026-03-26' AND teslim_tarihi IS NULL
yanlis: Çıkarmanın yönü ters, sayılar eksi çıkmış. Sonraki tarihten öncekini çıkar.
SELECT gonderi_id, durum, soz_tarihi, soz_tarihi - DATE '2026-03-26' AS gecen_gun FROM gonderi WHERE soz_tarihi < DATE '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
yanlis: Sözü bugün olan kargo henüz gecikmedi, sınır bugünden **önce** olmalı: `<`, `<=` değil.
SELECT gonderi_id, durum, soz_tarihi, DATE '2026-03-26' - soz_tarihi AS gecen_gun FROM gonderi WHERE soz_tarihi <= DATE '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
```

```alistirma 7.3 Kıdem
Kuryelerin `ad`, `ise_giris` değerlerini ve 26 Mart 2026 itibarıyla **tamamladığı** yıl sayısını `kidem` adıyla getir.
ipucu: Yıl dönümü henüz gelmemişse o yıl sayılmaz. İki tarih arasını yıl, ay, gün olarak veren bir fonksiyon var.
ipucu: `EXTRACT(YEAR FROM AGE(DATE '2026-03-26', ise_giris))`
cozum:
SELECT ad, ise_giris,
       EXTRACT(YEAR FROM AGE(DATE '2026-03-26', ise_giris)) AS kidem
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Tam' ise_giris=DATE '2023-03-26'
calisan ad='Birgün' ise_giris=DATE '2023-03-27'
calisan ad='Dün' ise_giris=DATE '2023-03-25'
calisan ad='Yılbaşı' ise_giris=DATE '2020-12-31'
yanlis: İki yılın farkı kıdem değildir. Yıl dönümü henüz gelmemiş olanlar bir fazla çıkıyor.
SELECT ad, ise_giris, 2026 - EXTRACT(YEAR FROM ise_giris) AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Yılda 365 gün yok, dört yılda bir fazladan gün var. Yıl dönümü bugüne yakın olan kuryelerde bir yıl fazla çıkar, `AGE` kullan.
SELECT ad, ise_giris, (DATE '2026-03-26' - ise_giris) / 365 AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: `AGE` sonucunun tamamı gelmiş. Yalnızca yıl isteniyor, `EXTRACT(YEAR FROM ...)` ile al.
SELECT ad, ise_giris, AGE(DATE '2026-03-26', ise_giris) AS kidem FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 7.4 Akşam kabulleri
Saat 17.00 ya da sonrasında kabul edilen kargoların `gonderi_id` değerini ve kabul saatini `saat` adıyla `17:25` biçiminde getir.
ipucu: Tarihin saat kısmını iki kere kullanacaksın: süzerken sayı olarak, gösterirken metin olarak.
ipucu: `EXTRACT(HOUR FROM kabul_tarihi)` saati, `TO_CHAR(kabul_tarihi, 'HH24:MI')` saati ve dakikayı verir.
cozum:
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat
FROM   gonderi
WHERE  EXTRACT(HOUR FROM kabul_tarihi) >= 17;
ek:
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 17:00:00'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 16:59:59'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 05:30:00'
yanlis: Dakika yerine ay yazmışsın. `MM` ay, `MI` dakika.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MM') AS saat FROM gonderi WHERE EXTRACT(HOUR FROM kabul_tarihi) >= 17
yanlis: Saat 17.00 ile 17.59 arası eksik kalmış. `> 17` değil `>= 17`.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE EXTRACT(HOUR FROM kabul_tarihi) > 17
dogru: Saati `::time` ile ayırıp karşılaştırmak da olur.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE kabul_tarihi::time >= TIME '17:00'
dogru: Metin olarak karşılaştırmak da burada doğru sonuç verir, çünkü saat hep iki haneli.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE TO_CHAR(kabul_tarihi, 'HH24:MI') >= '17:00'
```

```alistirma 7.5 Berlin'deki ortağa
Almanya'daki ortağın, 1001 ile 1010 arasındaki kargoların kabul saatini **kendi saatiyle** görmek istiyor. `gonderi_id` ve Berlin saatiyle kabul zamanını (`berlin`, `26.03.2026 14:30` biçiminde) getir. Tablodaki saatler Türkiye saatidir.
sart: Europe/Berlin => Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
ipucu: İki adım var: önce tarihin hangi ülkenin saati olduğunu söyle, sonra Berlin'e çevir. Yazmayı en sona bırak.
ipucu: `kabul_tarihi AT TIME ZONE 'Europe/Istanbul'` birinci adım, arkasına bir `AT TIME ZONE 'Europe/Berlin'` ikincisi. Sonucu `TO_CHAR` ile yaz.
cozum:
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi AT TIME ZONE 'Europe/Istanbul'
                            AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS berlin
FROM   gonderi
WHERE  gonderi_id BETWEEN 1001 AND 1010;
ek:
UPDATE gonderi SET kabul_tarihi = TIMESTAMP '2026-07-01 00:30:00' WHERE gonderi_id = 1010
gonderi gonderi_id=1000
yanlis: Saatler hâlâ Türkiye saati. `AT TIME ZONE` ile çevirmemişsin.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Ters yönde çevirmişsin. Tablodaki saat Berlin'in değil İstanbul'un saati, **ilk** `AT TIME ZONE` onu söylemeli. Tek `AT TIME ZONE 'Europe/Berlin'` yazarsan da aynı şey olur.
SELECT gonderi_id, TO_CHAR(kabul_tarihi AT TIME ZONE 'Europe/Berlin' AT TIME ZONE 'Europe/Istanbul', 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
SELECT gonderi_id, TO_CHAR(kabul_tarihi - INTERVAL '2 hours', 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
```
