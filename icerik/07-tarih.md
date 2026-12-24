---
no: 7
ad: Tarih ve zaman
kisim: 1
ozet: Oracle'ın DATE tipi saati de taşır. Gün çıkarma, ay ekleme, aralık seçme ve o bildik "ayın son günü eksik" hatası.
---
Oracle'da `DATE` yalnızca gün değildir, içinde **saat, dakika ve saniye de vardır**. Ekranda saat görünmüyorsa gizlenmiştir, yok değildir. Tarihle ilgili hataların yarısı bundan çıkar.

> [!bilgi] Leylek Kargo'da bugün
> Örnek veri 26 Mart 2026 tarihine göre hazırlandı. Sorularda "bugün" geçince `SYSDATE` yerine `DATE '2026-03-26'` yaz, yoksa sonuçlar her gün değişir.

## Tarih yazmak

| Yazım | Ne verir |
|---|---|
| `DATE '2026-03-26'` | O günün gece yarısı (00:00:00) |
| `TO_DATE('26.03.2026 14:30', 'DD.MM.YYYY HH24:MI')` | Biçimini senin söylediğin tarih |
| `SYSDATE` | Sunucunun şu anki tarihi ve saati. Sunucu başka bir saat diliminde olabilir, aşağıda anlatılıyor |
| `TIMESTAMP '2026-03-26 14:30:00.25'` | Saniyenin kesirleriyle |

`'26.03.2026'` gibi çıplak bir metni tarih yerine kullanma. Oracle bunu bağlantının biçim ayarına göre çevirmeye çalışır, senin bilgisayarında çalışan sorgu başkasında hata verir ya da gün ile ayı karıştırır.

## Tarihten istediğin parçayı almak

`TO_CHAR(tarih, biçim)` tarihi istediğin görünümde metne çevirir.

```sql satir=4
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi, 'DD.MM.YYYY HH24:MI')  AS tam,
       TO_CHAR(kabul_tarihi, 'fmDD Month, Day', 'NLS_DATE_LANGUAGE = TURKISH') AS okunur,
       EXTRACT(MONTH FROM kabul_tarihi)             AS ay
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

`fm`, ay ve gün adlarının sonuna eklenen boşlukları atar.

## Tarihle hesap

Tarihe sayı eklersen **gün** eklemiş olursun. Yarım gün 0.5, bir saat 1/24'tür. İki tarihi çıkarırsan aradaki gün sayısını kesirli verir.

```sahne Kargolar kaç gün gecikti?
SELECT gonderi_id,
       TRUNC(teslim_tarihi) - soz_tarihi AS gecikme
FROM   gonderi
WHERE  TRUNC(teslim_tarihi) > soz_tarihi
=== Saat de var
isik: FROM   gonderi
Söz verilen tarih gece yarısı olarak tutuluyor, teslim ise gerçek saatiyle.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM HH24:MI') AS soz, TO_CHAR(teslim_tarihi, 'DD.MM HH24:MI') AS teslim FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Doğrudan karşılaştırsak ne olurdu?
1005, 1006 ve 1007 söz verilen gün teslim edilmiş. Ama saat 12.03, gece yarısından **büyük**. `teslim_tarihi > soz_tarihi` yazsaydık onları da gecikmiş sayardık.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN TRUNC(teslim_tarihi) = soz_tarihi THEN 'isik' END AS "_t", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM HH24:MI') AS soz, TO_CHAR(teslim_tarihi, 'DD.MM HH24:MI') AS teslim, ROUND(teslim_tarihi - soz_tarihi, 2) AS "saatli fark" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== TRUNC saati siler
isik: TRUNC(teslim_tarihi)
`TRUNC(tarih)` günü bırakır, saati gece yarısına çeker. Artık iki taraf da aynı ölçüde.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM HH24:MI') AS soz, TO_CHAR(TRUNC(teslim_tarihi), 'DD.MM HH24:MI') AS "trunc(teslim)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Gerçekten geciken kalır
isik: WHERE  TRUNC(teslim_tarihi) > soz_tarihi
Söz verilen gün teslim edilenler elendi, listede yalnızca ertesi güne kalanlar var.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN TRUNC(teslim_tarihi) > soz_tarihi THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, TO_CHAR(soz_tarihi, 'DD.MM') AS soz, TO_CHAR(TRUNC(teslim_tarihi), 'DD.MM') AS "trunc(teslim)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Fark tam gün
isik: TRUNC(teslim_tarihi) - soz_tarihi AS gecikme
Saatler gittiği için çıkarma da tam sayı verir.
--- Sonuç (ilk 8 kargo içinden)
SELECT gonderi_id AS "_k", gonderi_id, TRUNC(teslim_tarihi) - soz_tarihi AS gecikme FROM gonderi WHERE gonderi_id <= 1008 AND TRUNC(teslim_tarihi) > soz_tarihi ORDER BY gonderi_id
```

`TRUNC`'a ikinci bir değer vererek ayın, yılın, haftanın başına da gidebilirsin:

```sql
SELECT TRUNC(DATE '2026-03-26', 'MM')        AS ay_basi,
       TRUNC(DATE '2026-03-26', 'YYYY')      AS yil_basi,
       TRUNC(DATE '2026-03-26', 'IW')        AS pazartesi,
       LAST_DAY(DATE '2026-03-26')           AS ay_sonu,
       ADD_MONTHS(DATE '2026-01-31', 1)      AS bir_ay_sonra,
       TRUNC(MONTHS_BETWEEN(DATE '2026-03-26', DATE '2019-04-02') / 12) AS tam_yil
FROM   dual;
```

`ADD_MONTHS` 31 Ocak'a bir ay ekleyince 28 Şubat'ı verir, 3 Mart'a taşmaz. Ay sonlarıyla uğraşırken `+ 30` yazmak yerine bunu kullan.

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

`DATE '2026-02-28'` o günün **gece yarısı**dır. 28 Şubat öğleden sonra yapılan teslim bundan büyük olduğu için dışarıda kaldı. Aralığı her zaman şöyle kur: **başlangıç dahil, bir sonraki dönemin başı hariç.**

> [!is] TRUNC'ı WHERE içinde sütuna uygulamak
> `WHERE TRUNC(teslim_tarihi) = DATE '2026-02-26'` doğru sonuç verir. Ama tablo milyonlarca satırsa ve o sütunda index varsa, sütunu fonksiyona soktuğun için index işe yaramaz. `>= DATE '2026-02-26' AND < DATE '2026-02-27'` aynı sonucu index'le verir. Ayrıntısı [[45]]. bölümde.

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
> Kabuller 09.50 ve 13.20'de yapılmış. `DATE '2026-03-17'` ise tam gece yarısı. Hiçbiri eşit değil.
```

## INTERVAL ve TIMESTAMP

Saat ve dakika eklerken bölme işlemi yerine `INTERVAL` okunaklıdır:

```sql
SELECT TO_CHAR(DATE '2026-03-26' + INTERVAL '90' MINUTE, 'HH24:MI')  AS bir_bucuk_saat,
       DATE '2026-03-26' + INTERVAL '3' DAY                          AS uc_gun,
       TIMESTAMP '2026-03-26 17:00:00' - TIMESTAMP '2026-03-26 09:30:00' AS fark
FROM   dual;
```

- `DATE`: saniyeye kadar. Çoğu iş için yeter.
- `TIMESTAMP`: saniyenin milyarda birine kadar.
- `TIMESTAMP WITH TIME ZONE`: saat dilimini de saklar. Birden çok ülkede çalışan sistemlerde bunu kullan.

## Saat hangi ülkenin saati?

`SYSDATE` ve `SYSTIMESTAMP` **sunucunun** saatini verir. `CURRENT_DATE` ve `CURRENT_TIMESTAMP` ise **senin bağlantının** saatini. DBeaver bağlanırken bilgisayarının saat dilimini Oracle'a söyler. Onu Tokyo yapınca yalnızca ikincisi değişir:

```sql
SELECT SESSIONTIMEZONE AS baglanti,
       ROUND((CURRENT_DATE - SYSDATE) * 24) AS sunucudan_farki;

ALTER SESSION SET TIME_ZONE = 'Asia/Tokyo';

SELECT SESSIONTIMEZONE AS baglanti,
       ROUND((CURRENT_DATE - SYSDATE) * 24) AS sunucudan_farki;

ALTER SESSION SET TIME_ZONE = 'Europe/Istanbul';
```

> [!dikkat] Sunucunun saati 3 saat geri olabilir
> Buluttaki sunucular ve Docker, tersi söylenmezse UTC ile çalışır. Türkiye ondan 3 saat ileride. Böyle bir sunucuda gece 03.00'e kadar `TRUNC(SYSDATE)` **dünü** verir. SQL Atlası'nın Docker ayarı sunucuyu Türkiye saatine kurar. Yukarıdaki ilk sorgu sende 3 diyorsa eski bir ayarla kurmuşsun demektir: SQL Atlası'nı yeniden indir, klasöründe `docker compose up -d` yaz. Verin silinmez.

Bir anı başka bir ülkenin saatine çevirmek için `AT TIME ZONE` yazarsın. Tabloda saat dilimi yoksa (bir `DATE` sütununda hiç yoktur) hangi ülkenin saati olduğunu önce `FROM_TZ` ile söylersin:

```sql satir=4
SELECT gonderi_id,
       TO_CHAR(kabul_tarihi, 'DD.MM HH24:MI') AS istanbul,
       TO_CHAR(FROM_TZ(CAST(kabul_tarihi AS TIMESTAMP), 'Europe/Istanbul')
                 AT TIME ZONE 'UTC', 'DD.MM HH24:MI') AS utc
FROM   gonderi
ORDER  BY gonderi_id;
```

Saat dilimini `+03:00` gibi sayıyla değil, bölge adıyla yaz. Birçok ülke yazın saatini ileri alır, ad bunu bilir, sayı bilmez. Almanya 2026'da saatini 29 Mart'ta değiştiriyor:

```sql
SELECT TO_CHAR(TIMESTAMP '2026-03-28 12:00:00 Europe/Istanbul' AT TIME ZONE 'Europe/Berlin', 'HH24:MI') AS mart_28,
       TO_CHAR(TIMESTAMP '2026-03-30 12:00:00 Europe/Istanbul' AT TIME ZONE 'Europe/Berlin', 'HH24:MI') AS mart_30;
```

## Tarih farkı ve ekleme: yeni yazım

{26ai+} Son sürümde başka veritabanlarından tanıdık iki fonksiyon da var:

```sql
SELECT DATEDIFF(DAY, DATE '2026-03-01', DATE '2026-03-26') AS gun,
       DATEADD(MONTH, 1, DATE '2026-01-31')                AS bir_ay_sonra
FROM   dual;
```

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
dogru: Aya indirip eşitlik sormak da doğru.
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE TRUNC(teslim_tarihi, 'MM') = DATE '2026-03-01'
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
ipucu: Yıl dönümü henüz gelmemişse o yıl sayılmaz. İki tarih arasındaki **ayları** bul, on ikiye böl, küsuratı at.
ipucu: `TRUNC(MONTHS_BETWEEN(DATE '2026-03-26', ise_giris) / 12)`
cozum:
SELECT ad, ise_giris,
       TRUNC(MONTHS_BETWEEN(DATE '2026-03-26', ise_giris) / 12) AS kidem
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Tam' ise_giris=DATE '2023-03-26'
calisan ad='Birgün' ise_giris=DATE '2023-03-27'
calisan ad='Dün' ise_giris=DATE '2023-03-25'
calisan ad='Yılbaşı' ise_giris=DATE '2020-12-31'
yanlis: Yuvarlamışsın. Yedi buçuk yıl çalışan sekiz yılı tamamlamış sayılmaz, `TRUNC` kullan.
SELECT ad, ise_giris, ROUND(MONTHS_BETWEEN(DATE '2026-03-26', ise_giris) / 12) AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: İki yılın farkı kıdem değildir. Yıl dönümü henüz gelmemiş olanlar bir fazla çıkıyor.
SELECT ad, ise_giris, 2026 - EXTRACT(YEAR FROM ise_giris) AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Yılda 365 gün yok, dört yılda bir fazladan gün var. Yıl dönümü tam bugün olan bir kuryede kaysın istemiyorsan `MONTHS_BETWEEN` kullan.
SELECT ad, ise_giris, TRUNC((DATE '2026-03-26' - ise_giris) / 365) AS kidem FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 7.4 Akşam kabulleri
Saat 17.00 ya da sonrasında kabul edilen kargoların `gonderi_id` değerini ve kabul saatini `saat` adıyla `17:25` biçiminde getir.
ipucu: Tarihin saat kısmını iki kere kullanacaksın: süzerken sayı olarak, gösterirken metin olarak.
ipucu: `TO_CHAR(kabul_tarihi, 'HH24')` saati, `TO_CHAR(kabul_tarihi, 'HH24:MI')` saati ve dakikayı verir.
cozum:
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat
FROM   gonderi
WHERE  TO_NUMBER(TO_CHAR(kabul_tarihi, 'HH24')) >= 17;
ek:
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 17:00:00'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 16:59:59'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 05:30:00'
yanlis: Dakika yerine ay yazmışsın. `MM` ay, `MI` dakika.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MM') AS saat FROM gonderi WHERE TO_NUMBER(TO_CHAR(kabul_tarihi, 'HH24')) >= 17
yanlis: Saat 17.00 ile 17.59 arası eksik kalmış. `> 17` değil `>= 17`.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE TO_NUMBER(TO_CHAR(kabul_tarihi, 'HH24')) > 17
dogru: Saati EXTRACT ile almak da olur.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE EXTRACT(HOUR FROM CAST(kabul_tarihi AS TIMESTAMP)) >= 17
dogru: Metin olarak karşılaştırmak da burada doğru sonuç verir, çünkü saat hep iki haneli.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'HH24:MI') AS saat FROM gonderi WHERE TO_CHAR(kabul_tarihi, 'HH24:MI') >= '17:00'
```

```alistirma 7.5 Berlin'deki ortağa
Almanya'daki ortağın, 1001 ile 1010 arasındaki kargoların kabul saatini **kendi saatiyle** görmek istiyor. `gonderi_id` ve Berlin saatiyle kabul zamanını (`berlin`, `26.03.2026 14:30` biçiminde) getir. Tablodaki saatler Türkiye saatidir.
sart: Europe/Berlin => Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
ipucu: İki adım var: önce tarihin hangi ülkenin saati olduğunu söyle, sonra Berlin'e çevir. Yazmayı en sona bırak.
ipucu: `FROM_TZ(CAST(kabul_tarihi AS TIMESTAMP), 'Europe/Istanbul')` birinci adım, `AT TIME ZONE 'Europe/Berlin'` ikincisi. Sonucu `TO_CHAR` ile yaz.
cozum:
SELECT gonderi_id,
       TO_CHAR(FROM_TZ(CAST(kabul_tarihi AS TIMESTAMP), 'Europe/Istanbul')
                 AT TIME ZONE 'Europe/Berlin', 'DD.MM.YYYY HH24:MI') AS berlin
FROM   gonderi
WHERE  gonderi_id BETWEEN 1001 AND 1010;
ek:
UPDATE gonderi SET kabul_tarihi = TIMESTAMP '2026-07-01 00:30:00' WHERE gonderi_id = 1010
gonderi gonderi_id=1000
yanlis: Saatler hâlâ Türkiye saati. `AT TIME ZONE` ile çevirmemişsin.
SELECT gonderi_id, TO_CHAR(kabul_tarihi, 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Ters yönde çevirmişsin. Tablodaki saat Berlin'in değil İstanbul'un saati, `FROM_TZ` içine onu yaz.
SELECT gonderi_id, TO_CHAR(FROM_TZ(CAST(kabul_tarihi AS TIMESTAMP), 'Europe/Berlin') AT TIME ZONE 'Europe/Istanbul', 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
SELECT gonderi_id, TO_CHAR(kabul_tarihi - INTERVAL '2' HOUR, 'DD.MM.YYYY HH24:MI') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
```
