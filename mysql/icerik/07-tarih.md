---
no: 7
ad: Tarih ve zaman
kisim: 1
ozet: date yalnızca gündür, datetime saati de taşır. Gün çıkarma, ay ekleme, aralık seçme ve o bildik "ayın son günü eksik" hatası.
---
MySQL'de gün ile an ayrı türlerdir. `date` yalnızca **gündür**, içinde saat yoktur. `datetime` ise günü ve **saati** birlikte tutar. Tarihle ilgili hataların yarısı bu ikisini karıştırmaktan çıkar.

`gonderi` tablosunda ikisi de var: `soz_tarihi` bir gün (`date`), `kabul_tarihi` ve `teslim_tarihi` birer an (`datetime`).

```sql satir=4
SELECT gonderi_id, soz_tarihi, teslim_tarihi
FROM   gonderi
ORDER  BY gonderi_id;
```

> [!bilgi] Leylek Kargo'da bugün
> Örnek veri 26 Mart 2026 tarihine göre hazırlandı. Sorularda "bugün" geçince `CURRENT_DATE` yerine `DATE '2026-03-26'` yaz, yoksa sonuçlar her gün değişir.

## Tarih yazmak

| Yazım | Ne verir |
|---|---|
| `DATE '2026-03-26'` | Gün |
| `TIMESTAMP '2026-03-26 14:30'` | Gün ve saat |
| `STR_TO_DATE('26.03.2026', '%d.%m.%Y')` | Biçimini senin söylediğin gün |
| `STR_TO_DATE('26.03.2026 14:30', '%d.%m.%Y %H:%i')` | Biçimini senin söylediğin an |
| `CURRENT_DATE` | Bugün |
| `NOW()` | Şu an. Sorgu boyunca aynı kalır |
| `SYSDATE()` | Çalıştığı satırdaki an. Uzun sorguda satırdan satıra değişebilir |

Oracle'dan geliyorsan dikkat: `SYSDATE` MySQL'de parantezle yazılır.

Yıl-ay-gün sırası (`'2026-03-26'`) her zaman doğru anlaşılır. MySQL başka bir sırayı tahmin etmeye çalışmaz: `'03.04.26'` yazarsan ilk sayıyı yıl sanır, `'03.04.2026'` yazarsan anlamaz, boş verir ve yalnızca uyarır. Gün-ay-yıl gelen bir metnin biçimini `STR_TO_DATE` ile söyle:

```sql
SELECT CAST('03.04.26' AS DATE)                 AS yanlis_anlasilan,
       CAST('03.04.2026' AS DATE)               AS anlasilmayan,
       STR_TO_DATE('03.04.2026', '%d.%m.%Y')    AS soylenmis;
```

## Tarihten istediğin parçayı almak

`EXTRACT` bir parçayı sayı olarak verir, `YEAR(t)`, `MONTH(t)`, `DAY(t)`, `HOUR(t)` da aynı işi yapar. `DATE_FORMAT(tarih, biçim)` tarihi istediğin görünümde metne çevirir. `DATE(t)` ve `TIME(t)` ise anın gün ve saat kısmını ayırır.

```sql satir=4
SELECT gonderi_id,
       DATE_FORMAT(kabul_tarihi, '%d.%m.%Y %H:%i')  AS tam,
       EXTRACT(MONTH FROM kabul_tarihi)             AS ay,
       DATE(kabul_tarihi)                           AS gun,
       TIME(kabul_tarihi)                           AS saat
FROM   gonderi
ORDER  BY gonderi_id;
```

| Biçim | Anlamı | Biçim | Anlamı |
|---|---|---|---|
| `%Y` | Yıl (`%y` son iki hane) | `%H` | Saat (0-23) |
| `%m` | Ay numarası | `%i` | **Dakika** (`%m` değil!) |
| `%M` | Ay adı | `%s` | Saniye |
| `%d` | Ayın günü, iki hane | `%e` | Ayın günü, baştaki sıfır olmadan |
| `%W` | Gün adı | `%v` | Yılın haftası |

Büyük küçük harf önemlidir: `%m` 03 verir, `%M` ise ayın adını. Çeyreğin biçimi yoktur, `QUARTER(tarih)` fonksiyonu vardır.

### Ay adı neden İngilizce geliyor?

Ay ve gün adlarının dilini `lc_time_names` ayarı belirler, kurulumda İngilizcedir. Ayar yalnızca senin bağlantını etkiler, sunucuya bir şey yüklemen gerekmez:

```sql satir=3
SET lc_time_names = 'tr_TR';

SELECT gonderi_id,
       DATE_FORMAT(kabul_tarihi, '%e %M, %W') AS turkce
FROM   gonderi
ORDER  BY gonderi_id;

SET lc_time_names = 'en_US';

SELECT gonderi_id,
       DATE_FORMAT(kabul_tarihi, '%e %M, %W') AS ingilizce
FROM   gonderi
ORDER  BY gonderi_id;
```

## Tarihle hesap

| Hesap | Sonuç |
|---|---|
| `tarih + INTERVAL 3 DAY` | Üç gün sonrası, saat varsa aynı kalır |
| `DATEDIFF(sonraki, önceki)` | Aradaki **gün sayısı**. Saatlere bakmaz, yalnızca günleri çıkarır |
| `TIMESTAMPDIFF(birim, önceki, sonraki)` | Aradaki **tamamlanmış** saat, gün, ay ya da yıl |
| `TIMEDIFF(sonraki, önceki)` | Aradaki süre, saat:dakika:saniye olarak |

Sıraya dikkat: `DATEDIFF`'te büyük tarih önce, `TIMESTAMPDIFF`'te sonra yazılır.

> [!dikkat] Tarihe düz sayı ekleme, tarihleri eksiyle çıkarma
> Oracle ve PostgreSQL'de `tarih + 3` üç gün sonrasıdır. MySQL'de hata çıkmaz ama sonuç **tarih değildir**: tarih önce `20260326` gibi bir sayıya döner, sonra toplanır ya da çıkarılır.

```sql
SELECT DATE '2026-03-30' + 3                               AS yanlis,
       DATE '2026-03-30' + INTERVAL 3 DAY                  AS dogru,
       DATE '2026-04-02' - DATE '2026-03-30'               AS yanlis_fark,
       DATEDIFF(DATE '2026-04-02', DATE '2026-03-30')      AS dogru_fark;
```

```sahne Kargolar kaç gün gecikti?
SELECT gonderi_id,
       DATEDIFF(DATE(teslim_tarihi), soz_tarihi) AS gecikme
FROM   gonderi
WHERE  DATE(teslim_tarihi) > soz_tarihi
=== İki sütun, iki tür
isik: FROM   gonderi
Söz verilen tarih yalnızca bir gün. Teslim ise gerçek saatiyle tutuluyor.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, DATE_FORMAT(soz_tarihi, '%d.%m') AS soz, DATE_FORMAT(teslim_tarihi, '%d.%m %H:%i') AS teslim FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Doğrudan karşılaştırsak ne olurdu?
Gün ile an karşılaştırılınca gün, **gece yarısı** sayılır. 1005, 1006 ve 1007 söz verilen gün teslim edilmiş ama saat 12.03, gece yarısından büyük. `teslim_tarihi > soz_tarihi` yazsaydık onları da gecikmiş sayardık.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN DATE(teslim_tarihi) = soz_tarihi THEN 'isik' END AS "_t", gonderi_id, DATE_FORMAT(soz_tarihi, '%d.%m %H:%i') AS "soz (an olarak)", DATE_FORMAT(teslim_tarihi, '%d.%m %H:%i') AS teslim, teslim_tarihi > soz_tarihi AS "teslim > soz" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== DATE( ) saati atar
isik: DATE(teslim_tarihi)
`DATE(teslim_tarihi)` anın yalnızca gününü bırakır. Artık iki taraf da gün.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", gonderi_id, DATE_FORMAT(soz_tarihi, '%d.%m') AS soz, DATE_FORMAT(DATE(teslim_tarihi), '%d.%m') AS "DATE(teslim)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Gerçekten geciken kalır
isik: WHERE  DATE(teslim_tarihi) > soz_tarihi
Söz verilen gün teslim edilenler elendi, listede yalnızca ertesi güne kalanlar var.
--- gonderi (ilk 8)
SELECT gonderi_id AS "_k", CASE WHEN DATE(teslim_tarihi) > soz_tarihi THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, DATE_FORMAT(soz_tarihi, '%d.%m') AS soz, DATE_FORMAT(DATE(teslim_tarihi), '%d.%m') AS "DATE(teslim)" FROM gonderi WHERE gonderi_id <= 1008 ORDER BY gonderi_id
=== Fark tam gün
isik: DATEDIFF(DATE(teslim_tarihi), soz_tarihi) AS gecikme
İki günün farkı tam sayıdır.
--- Sonuç (ilk 8 kargo içinden)
SELECT gonderi_id AS "_k", gonderi_id, DATEDIFF(DATE(teslim_tarihi), soz_tarihi) AS gecikme FROM gonderi WHERE gonderi_id <= 1008 AND DATE(teslim_tarihi) > soz_tarihi ORDER BY gonderi_id
```

### Dönem başı, ay ekleme, yaş

Ayın son gününü `LAST_DAY` verir. Ay başının hazır fonksiyonu yoktur: tarihi `%Y-%m-01` biçimiyle yazınca günün yerine 01 geçer. Hafta başı için `WEEKDAY` işe yarar, pazartesi 0, pazar 6'dır: bugünden o kadar gün geri gidersen pazartesiye varırsın.

```sql
SELECT DATE_FORMAT(DATE '2026-03-26', '%Y-%m-01')   AS ay_basi,
       LAST_DAY(DATE '2026-03-26')                  AS ay_sonu,
       DATE_FORMAT(DATE '2026-03-26', '%Y-01-01')   AS yil_basi,
       DATE '2026-03-26'
         - INTERVAL WEEKDAY(DATE '2026-03-26') DAY  AS pazartesi,
       DATE '2026-01-31' + INTERVAL 1 MONTH         AS bir_ay_sonra;
```

`DATE_FORMAT` metin verir. Sonucu tarih olarak kullanacaksan `CAST(... AS DATE)` içine al.

31 Ocak'a bir ay ekleyince 28 Şubat gelir, 3 Mart'a taşmaz. Ay sonlarıyla uğraşırken 30 gün eklemek yerine `INTERVAL 1 MONTH` kullan.

Yaş ve kıdem için `TIMESTAMPDIFF(YEAR, ...)`: yıl dönümü gelmediyse o yılı saymaz.

```sql
SELECT TIMESTAMPDIFF(YEAR,  DATE '2019-04-02', DATE '2026-03-26')  AS tam_yil,
       TIMESTAMPDIFF(MONTH, DATE '2019-04-02', DATE '2026-03-26')  AS tam_ay,
       DATEDIFF(DATE '2026-03-26', DATE '2019-04-02')              AS gun;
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
> `WHERE DATE(teslim_tarihi) = DATE '2026-02-26'` doğru sonuç verir. Ama tablo milyonlarca satırsa ve o sütunda index varsa, sütunu çevirdiğin için index işe yaramaz. `>= DATE '2026-02-26' AND < DATE '2026-02-27'` aynı sonucu index'le verir.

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

## Süreler: saat, dakika

Eklerken `INTERVAL 90 MINUTE`, `INTERVAL 2 HOUR` gibi tırnaksız yazılır. İki birimi birden ekleyeceksen arka arkaya yaz: `+ INTERVAL 1 MONTH + INTERVAL 3 DAY`. MySQL'de süre diye ayrı bir tür yoktur. İki an arasını ya `TIMEDIFF` ile `saat:dakika:saniye` olarak alırsın, ya da `TIMESTAMPDIFF` ile tek bir sayı olarak:

```sql
SELECT TIMESTAMP '2026-03-26 09:00' + INTERVAL 90 MINUTE                AS bir_bucuk_saat,
       TIMEDIFF('2026-03-27 11:00:00', '2026-03-26 09:30:00')           AS fark,
       TIMESTAMPDIFF(HOUR,   '2026-03-26 09:30', '2026-03-27 11:00')    AS tam_saat,
       TIMESTAMPDIFF(MINUTE, '2026-03-26 09:30', '2026-03-27 11:00') / 60 AS kusuratli_saat;
```

> [!dikkat] TIMESTAMPDIFF küsuratı atar, TIMEDIFF'in de sınırı var
> `TIMESTAMPDIFF(HOUR, ...)` 25 buçuk saate 25 der. Küsurat gerekiyorsa daha küçük birimle ölçüp böl. `TIMEDIFF` ise en fazla 838 saat gösterebilir, 35 günden uzun aralıklarda yanlış sonuç verir.

## Saat hangi ülkenin saati?

- `datetime`: duvar saati. "26 Mart 14.30" der, hangi ülkede olduğunu söylemez.
- `timestamp`: dünyadaki tek bir an. İçeride UTC olarak tutulur, sana **bağlantının** saatiyle gösterilir. Yalnızca 1970 ile 2038 arasını tutabilir.

`NOW()` da bağlantının saatini verir. Aynı an, bağlantının ayarı değişince başka saat gibi görünür:

```sql
SET time_zone = 'Europe/Istanbul';
SELECT FROM_UNIXTIME(1774526400) AS ayni_an;

SET time_zone = 'Asia/Tokyo';
SELECT FROM_UNIXTIME(1774526400) AS ayni_an;

SET time_zone = DEFAULT;
```

`FROM_UNIXTIME` 1970'ten beri geçen saniyeyi ana çevirir, yani dünyadaki tek bir anı söylemenin yoludur.

> [!dikkat] CURRENT_DATE de bağlantıya bağlıdır
> Bağlantının saat dilimi UTC ise Türkiye'de gece 03.00'e kadar `CURRENT_DATE` **dünü** verir. Ayarını `SELECT @@time_zone` ile görürsün, `SYSTEM` yazıyorsa sunucunun kurulu olduğu bilgisayarın saati kullanılıyordur.

Bir duvar saatini başka ülkenin saatine `CONVERT_TZ(an, nereden, nereye)` çevirir:

```sql satir=4
SELECT gonderi_id,
       DATE_FORMAT(kabul_tarihi, '%d.%m %H:%i') AS istanbul,
       DATE_FORMAT(CONVERT_TZ(kabul_tarihi, 'Europe/Istanbul', 'UTC'), '%d.%m %H:%i') AS utc
FROM   gonderi
ORDER  BY gonderi_id;
```

Saat dilimini `+03:00` gibi sayıyla değil, bölge adıyla yaz. Birçok ülke yazın saatini ileri alır, ad bunu bilir, sayı bilmez. Almanya 2026'da saatini 29 Mart'ta değiştiriyor:

```sql
SELECT CONVERT_TZ('2026-03-28 12:00', 'Europe/Istanbul', 'Europe/Berlin') AS mart_28,
       CONVERT_TZ('2026-03-30 12:00', 'Europe/Istanbul', 'Europe/Berlin') AS mart_30;
```

> [!dikkat] CONVERT_TZ boş dönüyorsa
> Bölge adlarını MySQL kendi tablolarından okur. Windows kurulumunda bu tablolar boş gelir ve `CONVERT_TZ` hata vermeden `NULL` döndürür. Buradaki kurulum, derslerde geçen dört bölgeyi senin için ekledi: İstanbul, Berlin, Tokyo ve UTC. İş yerindeki sunucuda boş görürsen sunucuya bakan kişiden saat dilimi tablolarını yüklemesini iste.

> [!is] Yeni tabloda hangisini seçmeli?
> Bir kaydın **ne zaman oluştuğunu** tutuyorsan `timestamp` ülkeler ve yaz saati arasında karışmaz. 2038'den sonrasını da tutabilecek sütunda `datetime` seç ve saatin hangi ülkenin saati olduğunu ekipçe kararlaştır. Leylek Kargo'nun tabloları tek ülkede çalıştığı için `datetime` kullanıyor.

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
SELECT gonderi_id, teslim_tarihi FROM gonderi WHERE DATE_FORMAT(teslim_tarihi, '%Y-%m-01') = DATE '2026-03-01'
```

```alistirma 7.2 Söz geçti, kargo gelmedi
Bugün 26 Mart 2026. Söz tarihi bugünden **önce** olduğu halde teslim tarihi boş olan ve iade de olmamış kargoların `gonderi_id`, `durum`, `soz_tarihi` ve kaç gün geçtiğini (`gecen_gun`) getir.
ipucu: Üç koşul var: söz geçmiş, teslim boş, iade değil. Geçen gün için iki tarihi `DATEDIFF` ile çıkar.
ipucu: `DATEDIFF(DATE '2026-03-26', soz_tarihi) AS gecen_gun`, süzmede `teslim_tarihi IS NULL` ve `durum <> 'IADE'`.
cozum:
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(DATE '2026-03-26', soz_tarihi) AS gecen_gun
FROM   gonderi
WHERE  soz_tarihi < DATE '2026-03-26'
AND    teslim_tarihi IS NULL
AND    durum <> 'IADE';
ek:
gonderi soz_tarihi=DATE '2026-03-25'
gonderi soz_tarihi=DATE '2026-03-26'
gonderi durum='KABUL' soz_tarihi=DATE '2026-03-24'
yanlis: İade edilmiş kargolar da listede.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(DATE '2026-03-26', soz_tarihi) AS gecen_gun FROM gonderi WHERE soz_tarihi < DATE '2026-03-26' AND teslim_tarihi IS NULL
yanlis: Çıkarmanın yönü ters, sayılar eksi çıkmış. `DATEDIFF`'te sonraki tarih önce yazılır.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(soz_tarihi, DATE '2026-03-26') AS gecen_gun FROM gonderi WHERE soz_tarihi < DATE '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
yanlis: Sözü bugün olan kargo henüz gecikmedi, sınır bugünden **önce** olmalı: `<`, `<=` değil.
SELECT gonderi_id, durum, soz_tarihi, DATEDIFF(DATE '2026-03-26', soz_tarihi) AS gecen_gun FROM gonderi WHERE soz_tarihi <= DATE '2026-03-26' AND teslim_tarihi IS NULL AND durum <> 'IADE'
```

```alistirma 7.3 Kıdem
Kuryelerin `ad`, `ise_giris` değerlerini ve 26 Mart 2026 itibarıyla **tamamladığı** yıl sayısını `kidem` adıyla getir.
ipucu: Yıl dönümü henüz gelmemişse o yıl sayılmaz. İki tarih arasında **tamamlanmış** yılları sayan bir fonksiyon var.
ipucu: `TIMESTAMPDIFF(YEAR, ise_giris, DATE '2026-03-26')`
cozum:
SELECT ad, ise_giris,
       TIMESTAMPDIFF(YEAR, ise_giris, DATE '2026-03-26') AS kidem
FROM   calisan
WHERE  gorev = 'Kurye';
ek:
calisan ad='Tam' ise_giris=DATE '2023-03-26'
calisan ad='Birgün' ise_giris=DATE '2023-03-27'
calisan ad='Dün' ise_giris=DATE '2023-03-25'
calisan ad='Yılbaşı' ise_giris=DATE '2020-12-31'
yanlis: İki yılın farkı kıdem değildir. Yıl dönümü henüz gelmemiş olanlar bir fazla çıkıyor.
SELECT ad, ise_giris, 2026 - EXTRACT(YEAR FROM ise_giris) AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Yılda 365 gün yok, dört yılda bir fazladan gün var. Yıl dönümü bugüne yakın olan kuryelerde bir yıl fazla çıkar, `TIMESTAMPDIFF` kullan.
SELECT ad, ise_giris, DATEDIFF(DATE '2026-03-26', ise_giris) DIV 365 AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Sayılar eksi çıkmış. `TIMESTAMPDIFF`'te önceki tarih önce yazılır.
SELECT ad, ise_giris, TIMESTAMPDIFF(YEAR, DATE '2026-03-26', ise_giris) AS kidem FROM calisan WHERE gorev = 'Kurye'
yanlis: Tarihleri eksiyle çıkarmışsın, MySQL onları önce sayıya çevirdi. `TIMESTAMPDIFF` kullan.
SELECT ad, ise_giris, DATE '2026-03-26' - ise_giris AS kidem FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 7.4 Akşam kabulleri
Saat 17.00 ya da sonrasında kabul edilen kargoların `gonderi_id` değerini ve kabul saatini `saat` adıyla `17:25` biçiminde getir.
ipucu: Tarihin saat kısmını iki kere kullanacaksın: süzerken sayı olarak, gösterirken metin olarak.
ipucu: `EXTRACT(HOUR FROM kabul_tarihi)` saati, `DATE_FORMAT(kabul_tarihi, '%H:%i')` saati ve dakikayı verir.
cozum:
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%H:%i') AS saat
FROM   gonderi
WHERE  EXTRACT(HOUR FROM kabul_tarihi) >= 17;
ek:
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 17:00:00'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 16:59:59'
gonderi kabul_tarihi=TIMESTAMP '2026-03-20 05:30:00'
yanlis: Dakika yerine ay yazmışsın. `%m` ay, `%i` dakika.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%H:%m') AS saat FROM gonderi WHERE EXTRACT(HOUR FROM kabul_tarihi) >= 17
yanlis: Saat 17.00 ile 17.59 arası eksik kalmış. `> 17` değil `>= 17`.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%H:%i') AS saat FROM gonderi WHERE EXTRACT(HOUR FROM kabul_tarihi) > 17
dogru: Saati `TIME()` ile ayırıp karşılaştırmak da olur.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%H:%i') AS saat FROM gonderi WHERE TIME(kabul_tarihi) >= TIME '17:00'
dogru: Metin olarak karşılaştırmak da burada doğru sonuç verir, çünkü saat hep iki haneli.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%H:%i') AS saat FROM gonderi WHERE DATE_FORMAT(kabul_tarihi, '%H:%i') >= '17:00'
```

```alistirma 7.5 Berlin'deki ortağa
Almanya'daki ortağın, 1001 ile 1010 arasındaki kargoların kabul saatini **kendi saatiyle** görmek istiyor. `gonderi_id` ve Berlin saatiyle kabul zamanını (`berlin`, `26.03.2026 14:30` biçiminde) getir. Tablodaki saatler Türkiye saatidir.
sart: Europe/Berlin => Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
ipucu: Önce saati bir ülkeden ötekine çevir, sonra istenen biçimde yaz. Çeviren fonksiyon saatin **nereden** geldiğini de sorar.
ipucu: `CONVERT_TZ(kabul_tarihi, 'Europe/Istanbul', 'Europe/Berlin')` sonucunu `DATE_FORMAT` ile `'%d.%m.%Y %H:%i'` biçiminde yaz.
cozum:
SELECT gonderi_id,
       DATE_FORMAT(CONVERT_TZ(kabul_tarihi, 'Europe/Istanbul', 'Europe/Berlin'),
                   '%d.%m.%Y %H:%i') AS berlin
FROM   gonderi
WHERE  gonderi_id BETWEEN 1001 AND 1010;
ek:
UPDATE gonderi SET kabul_tarihi = TIMESTAMP '2026-07-01 00:30:00' WHERE gonderi_id = 1010
gonderi gonderi_id=1000
yanlis: Saatler hâlâ Türkiye saati. `CONVERT_TZ` ile çevirmemişsin.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi, '%d.%m.%Y %H:%i') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Ters yönde çevirmişsin. Tablodaki saat Berlin'in değil İstanbul'un saati, önce o yazılmalı.
SELECT gonderi_id, DATE_FORMAT(CONVERT_TZ(kabul_tarihi, 'Europe/Berlin', 'Europe/Istanbul'), '%d.%m.%Y %H:%i') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Sonuç boş geldi: bölge adı yanlış yazılınca `CONVERT_TZ` hata vermez, `NULL` döner.
SELECT gonderi_id, DATE_FORMAT(CONVERT_TZ(kabul_tarihi, 'Europe/Istanbul', 'Europe/Berlim'), '%d.%m.%Y %H:%i') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
yanlis: Sonuç tutuyor ama farkı elle yazmışsın. Almanya yazın saatini değiştirince sonuç bir saat kayar. Bölge adını kullan: `Europe/Berlin`.
SELECT gonderi_id, DATE_FORMAT(kabul_tarihi - INTERVAL 2 HOUR, '%d.%m.%Y %H:%i') AS berlin FROM gonderi WHERE gonderi_id BETWEEN 1001 AND 1010
```
