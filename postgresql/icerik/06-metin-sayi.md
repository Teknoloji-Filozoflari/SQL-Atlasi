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
       SUBSTR(eposta, STRPOS(eposta, '@') + 1) AS site
FROM   musteri
WHERE  eposta IS NOT NULL
=== Elimizdeki değer
isik: FROM   musteri || WHERE  eposta IS NOT NULL
E-postası dolu olan on iki müşteri. `@` işaretinden sonrasını istiyoruz.
--- musteri
SELECT musteri_id AS "_k", ad, eposta FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== En içteki: STRPOS
isik: STRPOS(eposta, '@')
`STRPOS` aradığın parçanın **kaçıncı harfte** olduğunu söyler. Bulamazsa 0 verir.
--- STRPOS(eposta, '@')
SELECT musteri_id AS "_k", ad, eposta, STRPOS(eposta, '@') AS yer FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Bir ekle
isik: + 1
`@` işaretinin kendisini istemiyoruz, bir sonraki harften başlayacağız.
--- STRPOS(eposta, '@') + 1
SELECT musteri_id AS "_k", ad, eposta, STRPOS(eposta, '@') + 1 AS basla FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Dıştaki: SUBSTR
isik: SUBSTR(eposta, || AS site
`SUBSTR(metin, başla)` o harften sona kadar olan parçayı alır.
--- Sonuç
SELECT musteri_id AS "_k", ad, SUBSTR(eposta, STRPOS(eposta, '@') + 1) AS site FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
```

## En çok kullanılan metin fonksiyonları

| Fonksiyon | Örnek | Sonuç |
|---|---|---|
| `LENGTH(m)` | `LENGTH('İzmir')` | 5 |
| `UPPER(m)`, `LOWER(m)` | `UPPER('kargo')` | KARGO |
| `SUBSTR(m, başla, kaç)` | `SUBSTR('LK2600418', 3, 2)` | 26 |
| `LEFT(m, kaç)`, `RIGHT(m, kaç)` | `RIGHT('LK2600418', 3)` | 418 |
| `STRPOS(m, parça)` | `STRPOS('a@b', '@')` | 2 |
| `SPLIT_PART(m, ayraç, kaçıncı)` | `SPLIT_PART('a@b', '@', 2)` | b |
| `REPLACE(m, eski, yeni)` | `REPLACE('0-5-3', '-', '')` | 053 |
| `TRIM(m)` | `TRIM('  ad  ')` | ad |
| `LPAD(m, uzunluk, dolgu)` | `LPAD('7', 3, '0')` | 007 |

Yukarıdaki sahnenin işini `SPLIT_PART` tek başına yapar: `SPLIT_PART(eposta, '@', 2)` metni `@` işaretinden böler, ikinci parçayı verir. Kısa yolu bilmek iyidir, ama iç içe okumayı da öğrenmek gerekir: her iş için hazır fonksiyon yoktur.

> [!dikkat] SUBSTR'e eksi sayı verme
> Oracle'da `SUBSTR(m, -3)` son üç harfi verir. PostgreSQL'de eksi başlangıç "metnin üç harf öncesinden başla" demektir, sonuç metnin tamamı olur, hata da çıkmaz. Sondan almak için `RIGHT(m, 3)` yaz.

```sql satir=6 ad="Telefonları tek biçime sokmak"
SELECT ad,
       telefon,
       RIGHT(REPLACE(REPLACE(REPLACE(REPLACE(telefon, ' ', ''), '-', ''), '(', ''), ')', ''), 10) AS son_on
FROM   musteri
WHERE  telefon IS NOT NULL
ORDER  BY musteri_id;
```

Dört tane iç içe `REPLACE` boşluk, tire ve parantezleri tek tek temizliyor, en dıştaki `RIGHT` son on haneyi alıyor. `REPLACE` üç değer ister: silmek için üçüncüye `''` yazarsın. Karakterleri tek seferde silen `TRANSLATE(telefon, ' -()', '')` daha kısadır. Düzenli ifadelerle olan yolu [[21]]. bölümde göreceksin.

### İ ve ı meselesi

Türkçede `i`'nin büyüğü `İ`, `ı`'nın büyüğü `I`'dır. `atlas` veritabanını Türkçe kuralla kurduğumuz için `UPPER` ve `LOWER` bunu bilir. İngilizce kuralla kurulmuş bir veritabanı ise bilmez. İki davranışı yan yana görelim, `COLLATE "C"` "Türkçe kuralı kullanma" demektir:

```sql
SELECT UPPER('istanbul')              AS turkce_buyuk,
       UPPER('istanbul' COLLATE "C")  AS kuralsiz_buyuk,
       LOWER('ISPARTA')               AS turkce_kucuk,
       LOWER('ISPARTA' COLLATE "C")   AS kuralsiz_kucuk;
```

Türkçe kural şehirlerde doğruyu verir:

```sql
SELECT ad, sehir
FROM   musteri
WHERE  UPPER(sehir) = 'İZMİR';
```

Ama aynı kural **kodlarda** yanıltır. `TESLIM`, `BIREYSEL` gibi değerler Türkçe karakter olmadan yazılmış. `UPPER('teslim')` ise `TESLİM` verir, eşleşmez:

```sql
SELECT UPPER('teslim')                          AS sonuc,
       UPPER('teslim') = 'TESLIM'               AS turkce_kural,
       UPPER('teslim' COLLATE "C") = 'TESLIM'   AS kuralsiz;
```

> [!is] Hangisini ne zaman?
> İnsan adı, şehir, adres: Türkçe kural. Durum kodu, e-posta, kullanıcı adı: `COLLATE "C"`. Bağlandığın veritabanının hangi kuralla kurulduğunu `SELECT UPPER('i')` ile bir saniyede görürsün: `İ` geliyorsa Türkçe, `I` geliyorsa değil. Türkçe değilse `UPPER(sehir COLLATE "tr-x-icu")` yaz.

## Sayılar

| Fonksiyon | Ne yapar | Örnek |
|---|---|---|
| `ROUND(s, n)` | Yuvarlar | `ROUND(12.567, 1)` → 12,6 |
| `TRUNC(s, n)` | Keser, yuvarlamaz | `TRUNC(12.567, 1)` → 12,5 |
| `CEIL(s)`, `FLOOR(s)` | Yukarı, aşağı tamsayı | `CEIL(12.1)` → 13 |
| `MOD(a, b)` | Bölümden kalan | `MOD(17, 5)` → 2 |
| `ABS(s)`, `SIGN(s)` | Mutlak değer, işaret | `ABS(-4)` → 4 |

`n` eksi de olabilir: `ROUND(1234, -2)` yüzlüğe yuvarlar, sonuç 1200'dür. Kalan için `MOD(17, 5)` yerine `17 % 5` de yazılır.

```sql satir=5 ad="35 desilik kolilerden kaç tane gerekir?"
SELECT cikis_sube_id,
       SUM(desi)                 AS toplam_desi,
       SUM(desi) / 35            AS tam_sayi,
       CEIL(SUM(desi) / 35.0)    AS koli
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

`desi` tam sayı olduğu için `SUM(desi) / 35` küsuratı atar ve kolilerden biri eksik çıkar. `CEIL`'e iş kalması için bölmenin küsuratlı yapılması gerekir: `35.0`. Bunu [[2]]. bölümde görmüştün.

```tahmin
`ROUND(-2.5)` ile `TRUNC(-2.5)` toplanırsa sonuç ne olur?
- -4
* -5
- -6
kanit: SELECT ROUND(-2.5) + TRUNC(-2.5)
> `ROUND` tam yarıyı sıfırdan uzağa yuvarlar: -3. `TRUNC` ise sadece keser: -2. Toplamları -5. (`numeric` sayılarda böyledir. `double precision` türünde yarılar en yakın çift sayıya gider, sonuç -2 olurdu.)
```

## Sayıyı metne, metni sayıya çevirmek

Türü değiştirmenin iki yazımı var: standart olan `CAST(x AS integer)`, kısa olan `x::integer`. İkisi aynı işi yapar.

Sayıyı belli bir **görünüme** sokmak için `TO_CHAR(sayı, biçim)` kullanılır. Biçimde `9` "varsa göster", `0` "yoksa da sıfır yaz", `G` binlik ayırıcı, `D` ondalık ayırıcı demektir. `FM` baştaki boşlukları atar.

```sql
SELECT TO_CHAR(1234.5, 'FM999G999D00')  AS tutar,
       TO_CHAR(7, 'FM000')              AS uc_hane,
       '42'::integer + 1                AS sayi,
       CAST(12.7 AS integer)            AS yuvarlanir;
```

Ayırıcılar bağlantının diline göre değişir, dil ayarlı değilse binlikte virgül, ondalıkta nokta gelir. Biçime sığmayan sayı yerine `#` işaretleri çıkar, o zaman biçimdeki `9` sayısını artır. Küsuratlı sayıyı `integer`'a çevirmek kesmez, **yuvarlar**: 12.7, 13 oldu.

Çevrilemeyen metin hata verir. Tek bir bozuk satır bütün sorguyu düşürür:

```sql hata
SELECT '12 kg'::numeric AS kilo;
```

Bozuk verinin olduğu yerde çevirmeden önce sorabilirsin: {16+}

```sql
SELECT deger,
       CASE WHEN pg_input_is_valid(deger, 'numeric') THEN deger::numeric END AS kilo
FROM   (VALUES ('12'), ('12 kg'), ('7.5')) AS v(deger);
```

> [!dikkat] Kendiliğinden çevirme yok
> `WHERE telefon = 5` yazdığında sütun metinse Oracle her satırı gizlice sayıya çevirmeyi dener. PostgreSQL ise tür uymuyorsa sorguyu hiç başlatmaz. İlk başta can sıkar, ama hatayı gecenin bir yarısı değil yazarken görürsün. Metin sütununu metinle karşılaştır: `telefon = '5'`.

```sql hata
SELECT ad FROM musteri WHERE telefon = 5;
```

```alistirma 6.1 Baş harfler
Şube müdürlerinin adının ilk harfini, bir nokta, bir boşluk ve soyadını birleştirip `kisa_ad` adıyla getir: `H. ...` gibi.
ipucu: Bir metnin başından harf almak için `SUBSTR(metin, nereden, kaç harf)`. Parçaları `||` ile birleştir.
ipucu: `SUBSTR(ad, 1, 1) || '. ' || soyad`
cozum:
SELECT SUBSTR(ad, 1, 1) || '. ' || soyad AS kisa_ad
FROM   calisan
WHERE  gorev = 'Şube Müdürü';
yanlis: Adın tamamı gelmiş, sadece ilk harfi gerekiyor.
SELECT ad || '. ' || soyad AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
yanlis: Noktadan sonra bir boşluk olmalı.
SELECT SUBSTR(ad, 1, 1) || '.' || soyad AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
```

```alistirma 6.2 E-posta kullanıcı adı
E-postası dolu olan müşterilerin `ad` değerini ve e-postasında `@` işaretinden **önceki** kısmı `kullanici` adıyla getir.
ipucu: `STRPOS` `@` işaretinin kaçıncı harf olduğunu söyler. Baştan başlayıp ondan bir eksik kadar harf al.
ipucu: `SUBSTR(eposta, 1, STRPOS(eposta, '@') - 1)`
cozum:
SELECT ad, SUBSTR(eposta, 1, STRPOS(eposta, '@') - 1) AS kullanici
FROM   musteri
WHERE  eposta IS NOT NULL;
yanlis: `@` işareti de gelmiş. Uzunluğu bir azalt.
SELECT ad, SUBSTR(eposta, 1, STRPOS(eposta, '@')) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: Bu, `@`'ten sonrası. Öncesi isteniyor.
SELECT ad, SUBSTR(eposta, STRPOS(eposta, '@') + 1) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: E-postası olmayanlar da gelmiş.
SELECT ad, SUBSTR(eposta, 1, STRPOS(eposta, '@') - 1) AS kullanici FROM musteri
dogru: `SPLIT_PART` ile, en kısası.
SELECT ad, SPLIT_PART(eposta, '@', 1) AS kullanici FROM musteri WHERE eposta IS NOT NULL
```

```alistirma 6.3 Dört haneli şube kodu
Her şube için `ad` ve `kod` getir. Kod, `S` harfi ile başlayıp şube numarasını üç haneye tamamlasın: 4 numaralı şube `S004` olsun.
ipucu: Sayıyı soldan sıfırla doldurup üç haneye tamamlayan fonksiyon `LPAD`.
ipucu: `LPAD` metin ister: `LPAD(sube_id::text, 3, '0')`
cozum:
SELECT ad, 'S' || LPAD(sube_id::text, 3, '0') AS kod
FROM   sube;
ek:
sube sube_id=104
sube sube_id=100
yanlis: Sayılar üç haneye tamamlanmamış.
SELECT ad, 'S' || sube_id AS kod FROM sube
dogru: `TO_CHAR` biçimiyle.
SELECT ad, 'S' || TO_CHAR(sube_id, 'FM000') AS kod FROM sube
```

```alistirma 6.4 Bozuk e-postalar
E-postası dolu olduğu halde `@` işaretinden sonra hiç nokta geçmeyen müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: Önce `@`'ten sonraki parçayı al, sonra o parçada nokta ara. `STRPOS` bulamazsa 0 verir.
ipucu: `STRPOS(SPLIT_PART(eposta, '@', 2), '.') = 0`
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  eposta IS NOT NULL
AND    STRPOS(SPLIT_PART(eposta, '@', 2), '.') = 0;
ek:
musteri eposta='ad.soyad@posta'
yanlis: E-postası boş olanlar gelmiş, soru dolu olanları istiyor.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL
yanlis: `@`'ten önce nokta geçen bozuk adres kaçmış. Yalnızca `@`'ten sonrasında ara.
SELECT ad, eposta FROM musteri WHERE eposta IS NOT NULL AND STRPOS(eposta, '.') = 0
dogru: `LIKE` ile.
SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE '%@%.%'
```
