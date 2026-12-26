---
no: 6
ad: Metin ve sayı fonksiyonları
kisim: 1
ozet: Fonksiyona değer verirsin, değer alırsın. İç içe yazılanlar içten dışa okunur.
---
Fonksiyon, parantez içinde verdiğin değeri alıp yeni bir değer döndürür: `UPPER('ankara')` sonucu `ANKARA`'dır. Buradakiler her satır için ayrı çalışır, 60 satır varsa 60 kere. Tabloda hiçbir şeyi değiştirmezler, yalnızca ekranda gördüğünü değiştirirler.

## İç içe fonksiyonlar içten dışa okunur

İş yerinde bir satırda dört beş fonksiyon iç içe görebilirsin. İç içe `SELECT`'teki kuralın aynısı geçerli: en içtekinden başla.

```sahne E-postanın hangi siteden olduğunu bulmak
SELECT ad,
       SUBSTRING(eposta, CHARINDEX('@', eposta) + 1, 100) AS site
FROM   musteri
WHERE  eposta IS NOT NULL
=== Elimizdeki değer
isik: FROM   musteri || WHERE  eposta IS NOT NULL
E-postası dolu olan on iki müşteri. `@` işaretinden sonrasını istiyoruz.
--- musteri
SELECT musteri_id AS "_k", ad, eposta FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== En içteki: CHARINDEX
isik: CHARINDEX('@', eposta)
`CHARINDEX` aradığın parçanın **kaçıncı harfte** olduğunu söyler. Bulamazsa 0 verir.
--- CHARINDEX('@', eposta)
SELECT musteri_id AS "_k", ad, eposta, CHARINDEX('@', eposta) AS yer FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Bir ekle
isik: + 1
`@` işaretinin kendisini istemiyoruz, bir sonraki harften başlayacağız.
--- CHARINDEX('@', eposta) + 1
SELECT musteri_id AS "_k", ad, eposta, CHARINDEX('@', eposta) + 1 AS basla FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Dıştaki: SUBSTRING
isik: SUBSTRING(eposta, || , 100) AS site
`SUBSTRING(metin, başla, kaç)` o harften başlayıp istediğin kadar harf alır. Metin daha kısaysa sonuna kadar olanı verir. 100 burada "sona kadar" demenin kısa yolu.
--- Sonuç
SELECT musteri_id AS "_k", ad, SUBSTRING(eposta, CHARINDEX('@', eposta) + 1, 100) AS site FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
```

## En çok kullanılan metin fonksiyonları

| Fonksiyon | Örnek | Sonuç |
|---|---|---|
| `LEN(m)` | `LEN('İzmir')` | 5 |
| `UPPER(m)`, `LOWER(m)` | `UPPER('kargo')` | KARGO |
| `SUBSTRING(m, başla, kaç)` | `SUBSTRING('LK2600418', 3, 2)` | 26 |
| `LEFT(m, kaç)`, `RIGHT(m, kaç)` | `RIGHT('LK2600418', 3)` | 418 |
| `CHARINDEX(parça, m)` | `CHARINDEX('@', 'a@b')` | 2 |
| `STUFF(m, başla, kaç, yeni)` | `STUFF('LK2600418', 1, 2, 'TR')` | TR2600418 |
| `REPLACE(m, eski, yeni)` | `REPLACE('0-5-3', '-', '')` | 053 |
| `TRIM(m)` | `TRIM('  ad  ')` | ad |
| `REPLICATE(m, kaç)` | `REPLICATE('0', 3)` | 000 |

Soldan sıfırla doldurmak için hazır bir fonksiyon yok. Bilinen kalıp, başa bolca sıfır koyup sağdan gerektiği kadar almaktır: `RIGHT('000' + '7', 3)` sonucu `007`'dir.

`CHARINDEX`'in üçüncü bir değeri de olabilir: aramaya kaçıncı harften başlayacağı. `CHARINDEX('.', eposta, CHARINDEX('@', eposta))` ilk noktayı `@` işaretinden **sonra** arar.

> [!dikkat] LEN sondaki boşlukları saymaz
> `LEN('ad  ')` 4 değil 2 verir. Karşılaştırma da sondaki boşluğa bakmaz: `'ad' = 'ad  '` doğrudur. Boşlukları da saymak için `DATALENGTH` var, ama o harf değil **bayt** sayar. `nvarchar` metinde her harf iki bayttır.

```sql
SELECT LEN(N'ad  ')         AS len_,
       DATALENGTH(N'ad  ')  AS bayt,
       IIF('ad' = 'ad  ', 'eşit', 'farklı') AS karsilastirma;
```

> [!is] N'...' ne demek?
> SQL Server'da iki metin ailesi var. `varchar` tek bir dil ailesinin harflerini tutar, `nvarchar` bütün dillerinkini. Tırnağın önündeki `N` metni ikinci aileden yapar. `atlas` Türkçe kurulduğu için `'Işıl'` gibi yazılar `N`'siz de doğru gider. Ama Türkçe kurulmamış bir sunucuda `'ş'` ve `'ğ'` sessizce `s` ve `g` olur. İş yerinde Türkçe harf yazarken `N'Işıl'` alışkanlığı edin.

```sql satir=6 ad="Telefonları tek biçime sokmak"
SELECT ad,
       telefon,
       RIGHT(REPLACE(REPLACE(REPLACE(REPLACE(telefon, ' ', ''), '-', ''), '(', ''), ')', ''), 10) AS son_on
FROM   musteri
WHERE  telefon IS NOT NULL
ORDER  BY musteri_id;
```

Dört tane iç içe `REPLACE` boşluk, tire ve parantezleri tek tek temizliyor, en dıştaki `RIGHT` son on haneyi alıyor. `REPLACE` üç değer ister: silmek için üçüncüye `''` yazarsın. `TRANSLATE(telefon, '-()', '   ')` üç işareti tek seferde boşluğa çevirir, geriye boşlukları silecek tek bir `REPLACE` kalır. Düzenli ifadelerle olan yolu [[21]]. bölümde göreceksin.

### İ ve ı meselesi

Türkçede `i`'nin büyüğü `İ`, `ı`'nın büyüğü `I`'dır. `atlas` veritabanını Türkçe kuralla kurduğumuz için `UPPER` ve `LOWER` bunu bilir. İngilizce kuralla kurulmuş bir veritabanı ise bilmez. İki davranışı yan yana görelim, `COLLATE Latin1_General_100_CI_AS` "Türkçe değil genel Latin kuralını kullan" demektir:

```sql
SELECT UPPER('istanbul')                                   AS turkce_buyuk,
       UPPER('istanbul' COLLATE Latin1_General_100_CI_AS)  AS genel_buyuk,
       LOWER('ISPARTA')                                    AS turkce_kucuk,
       LOWER('ISPARTA' COLLATE Latin1_General_100_CI_AS)   AS genel_kucuk;
```

Aynı kural **karşılaştırmayı** da yönetir. Büyük küçük harfe bakılmadığı için `UPPER` yazmadan da bulur:

```sql
SELECT ad, sehir
FROM   musteri
WHERE  sehir = 'İZMİR';
```

Ama aynı kural **kodlarda** yanıltır. `TESLIM`, `BIREYSEL` gibi değerler Türkçe karakter olmadan yazılmış. Türkçe kurala göre `i`'nin büyüğü `I` olmadığı için `teslim` ile `TESLIM` eşit değildir:

```sql
SELECT IIF('kurye'  = 'KURYE',  'eşit', 'farklı')  AS kurye,
       IIF('teslim' = 'TESLIM', 'eşit', 'farklı')  AS turkce_kural,
       IIF('teslim' = 'TESLIM' COLLATE Latin1_General_100_CI_AS, 'eşit', 'farklı') AS genel_kural;
```

`IIF(koşul, a, b)` koşul tutarsa `a`, tutmazsa `b` verir. SQL Server'da doğru ya da yanlış diye bir sonuç sütunu olmaz, koşulu `SELECT`'e böyle yazarsın.

> [!is] Hangisini ne zaman?
> İnsan adı, şehir, adres: Türkçe kural. Durum kodu, e-posta, kullanıcı adı: `COLLATE Latin1_General_100_CI_AS`. Bağlandığın veritabanının hangi kuralla kurulduğunu `SELECT UPPER('i')` ile bir saniyede görürsün: `İ` geliyorsa Türkçe, `I` geliyorsa değil. Türkçe değilse `UPPER(sehir COLLATE Turkish_100_CI_AS)` yaz.

## Sayılar

| Fonksiyon | Ne yapar | Örnek |
|---|---|---|
| `ROUND(s, n)` | Yuvarlar | `ROUND(12.567, 1)` → 12,6 |
| `ROUND(s, n, 1)` | Keser, yuvarlamaz | `ROUND(12.567, 1, 1)` → 12,5 |
| `CEILING(s)`, `FLOOR(s)` | Yukarı, aşağı tamsayı | `CEILING(12.1)` → 13 |
| `a % b` | Bölümden kalan | `17 % 5` → 2 |
| `ABS(s)`, `SIGN(s)` | Mutlak değer, işaret | `ABS(-4)` → 4 |

`n` eksi de olabilir: `ROUND(1234, -2)` yüzlüğe yuvarlar, sonuç 1200'dür. `ROUND` en az iki değer ister, tam sayıya yuvarlamak için `ROUND(x, 0)` yazarsın.

```sql satir=5 ad="35 desilik kolilerden kaç tane gerekir?"
SELECT cikis_sube_id,
       SUM(desi)                 AS toplam_desi,
       SUM(desi) / 35            AS tam_sayi,
       CEILING(SUM(desi) / 35.0)    AS koli
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

`desi` tam sayı olduğu için `SUM(desi) / 35` küsuratı atar ve kolilerden biri eksik çıkar. `CEILING`'e iş kalması için bölmenin küsuratlı yapılması gerekir: `35.0`. Bunu [[2]]. bölümde görmüştün.

```tahmin
`ROUND(-2.5, 0)` ile `ROUND(-2.5, 0, 1)` toplanırsa sonuç ne olur?
- -4
* -5
- -6
kanit: SELECT CAST(ROUND(-2.5, 0) + ROUND(-2.5, 0, 1) AS int)
> `ROUND` tam yarıyı sıfırdan uzağa yuvarlar: -3. Üçüncü değer 1 olunca yuvarlamaz, keser: -2. Toplamları -5.
```

## Sayıyı metne, metni sayıya çevirmek

Türü değiştirmenin iki yazımı var: standart olan `CAST(x AS int)` ve SQL Server'a özgü `CONVERT(int, x)`. İkisi aynı işi yapar, `CONVERT` tarihlerde bir de biçim numarası alır ([[7]]. bölüm).

Sayıyı belli bir **görünüme** sokmak için `FORMAT(sayı, biçim, dil)` kullanılır. `N2` binlik ayırıcılı ve iki basamaklı demektir, `000` ise üç haneye tamamlar:

```sql
SELECT FORMAT(1234.5, 'N2', 'tr-TR')  AS tutar,
       FORMAT(7, '000')               AS uc_hane,
       CAST('42' AS int) + 1          AS sayi,
       CAST(12.7 AS int)              AS kesilir;
```

`FORMAT` okunaklıdır ama yavaştır, yüz binlerce satırda hissedilir. Küsuratlı sayıyı `int`'e çevirmek yuvarlamaz, **keser**: 12.7, 12 oldu. Oysa `CAST(12.75 AS decimal(5,1))` yuvarlar ve 12.8 verir.

Çevrilemeyen metin hata verir. Tek bir bozuk satır bütün sorguyu düşürür:

```sql hata
SELECT CAST('12 kg' AS decimal(10,2)) AS kilo;
```

Bozuk verinin olduğu yerde `TRY_CAST` kullan. Çeviremediğine hata vermez, `NULL` verir:

```sql
SELECT deger, TRY_CAST(deger AS decimal(10,2)) AS kilo
FROM   (VALUES ('12'), ('12 kg'), ('7.5')) AS v(deger);
```

> [!dikkat] Kendiliğinden çevirme
> `WHERE telefon = 5` yazdığında sütun metinse SQL Server her satırı gizlice sayıya çevirmeyi dener. İlk çevrilemeyen telefonda sorgu yarıda kalır. Bütün telefonlar rakam olsaydı hata da çıkmazdı, ama sütunun index'i işe yaramazdı. Metin sütununu metinle karşılaştır: `telefon = '5'`.

```sql hata
SELECT ad FROM musteri WHERE telefon = 5;
```

```alistirma 6.1 Baş harfler
Şube müdürlerinin adının ilk harfini, bir nokta, bir boşluk ve soyadını birleştirip `kisa_ad` adıyla getir: `H. ...` gibi.
ipucu: Bir metnin başından harf almak için `SUBSTRING(metin, nereden, kaç harf)`. Parçaları `+` ile birleştir.
ipucu: `SUBSTRING(ad, 1, 1) + '. ' + soyad`
cozum:
SELECT SUBSTRING(ad, 1, 1) + '. ' + soyad AS kisa_ad
FROM   calisan
WHERE  gorev = 'Şube Müdürü';
yanlis: Adın tamamı gelmiş, sadece ilk harfi gerekiyor.
SELECT ad + '. ' + soyad AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
yanlis: Noktadan sonra bir boşluk olmalı.
SELECT SUBSTRING(ad, 1, 1) + '.' + soyad AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
```

```alistirma 6.2 E-posta kullanıcı adı
E-postası dolu olan müşterilerin `ad` değerini ve e-postasında `@` işaretinden **önceki** kısmı `kullanici` adıyla getir.
ipucu: `CHARINDEX` `@` işaretinin kaçıncı harf olduğunu söyler. Baştan başlayıp ondan bir eksik kadar harf al.
ipucu: `SUBSTRING(eposta, 1, CHARINDEX('@', eposta) - 1)`
cozum:
SELECT ad, SUBSTRING(eposta, 1, CHARINDEX('@', eposta) - 1) AS kullanici
FROM   musteri
WHERE  eposta IS NOT NULL;
yanlis: `@` işareti de gelmiş. Uzunluğu bir azalt.
SELECT ad, SUBSTRING(eposta, 1, CHARINDEX('@', eposta)) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: Bu, `@`'ten sonrası. Öncesi isteniyor.
SELECT ad, SUBSTRING(eposta, CHARINDEX('@', eposta) + 1, 100) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: E-postası olmayanlar da gelmiş.
SELECT ad, SUBSTRING(eposta, 1, CHARINDEX('@', eposta) - 1) AS kullanici FROM musteri
dogru: `LEFT` ile, en kısası.
SELECT ad, LEFT(eposta, CHARINDEX('@', eposta) - 1) AS kullanici FROM musteri WHERE eposta IS NOT NULL
```

```alistirma 6.3 Dört haneli şube kodu
Her şube için `ad` ve `kod` getir. Kod, `S` harfi ile başlayıp şube numarasını üç haneye tamamlasın: 4 numaralı şube `S004` olsun.
ipucu: Başına üç sıfır koy, sonra sağdan üç harf al. Sayıyı metinle birleştirmeden önce metne çevirmen gerekir.
ipucu: `RIGHT('000' + CAST(sube_id AS nvarchar(10)), 3)`
cozum:
SELECT ad, 'S' + RIGHT('000' + CAST(sube_id AS nvarchar(10)), 3) AS kod
FROM   sube;
ek:
sube sube_id=104
sube sube_id=100
yanlis: Sayılar üç haneye tamamlanmamış.
SELECT ad, CONCAT('S', sube_id) AS kod FROM sube
yanlis: Başa hep iki sıfır koymuşsun. Numarası iki haneli olan şubelerin kodu bir hane uzun oluyor.
SELECT ad, CONCAT('S00', sube_id) AS kod FROM sube
dogru: `FORMAT` ile.
SELECT ad, 'S' + FORMAT(sube_id, '000') AS kod FROM sube
```

```alistirma 6.4 Bozuk e-postalar
E-postası dolu olduğu halde `@` işaretinden sonra hiç nokta geçmeyen müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: Noktayı metnin başından değil, `@` işaretinden itibaren ara. `CHARINDEX`'in üçüncü değeri aramanın nereden başlayacağını söyler, bulamazsa 0 verir.
ipucu: `CHARINDEX('.', eposta, CHARINDEX('@', eposta)) = 0`
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  eposta IS NOT NULL
AND    CHARINDEX('.', eposta, CHARINDEX('@', eposta)) = 0;
ek:
musteri eposta='ad.soyad@posta'
yanlis: E-postası boş olanlar gelmiş, soru dolu olanları istiyor.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL
yanlis: `@`'ten önce nokta geçen bozuk adres kaçmış. Yalnızca `@`'ten sonrasında ara.
SELECT ad, eposta FROM musteri WHERE eposta IS NOT NULL AND CHARINDEX('.', eposta) = 0
dogru: `LIKE` ile.
SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE '%@%.%'
```
