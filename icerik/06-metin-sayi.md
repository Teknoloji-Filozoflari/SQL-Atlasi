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
       SUBSTR(eposta, INSTR(eposta, '@') + 1) AS site
FROM   musteri
WHERE  eposta IS NOT NULL
=== Elimizdeki değer
isik: FROM   musteri || WHERE  eposta IS NOT NULL
E-postası dolu olan on iki müşteri. `@` işaretinden sonrasını istiyoruz.
--- musteri
SELECT musteri_id AS "_k", ad, eposta FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== En içteki: INSTR
isik: INSTR(eposta, '@')
`INSTR` aradığın parçanın **kaçıncı harfte** olduğunu söyler. Bulamazsa 0 verir.
--- INSTR(eposta, '@')
SELECT musteri_id AS "_k", ad, eposta, INSTR(eposta, '@') AS yer FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Bir ekle
isik: + 1
`@` işaretinin kendisini istemiyoruz, bir sonraki harften başlayacağız.
--- INSTR(eposta, '@') + 1
SELECT musteri_id AS "_k", ad, eposta, INSTR(eposta, '@') + 1 AS basla FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
=== Dıştaki: SUBSTR
isik: SUBSTR(eposta, || AS site
`SUBSTR(metin, başla)` o harften sona kadar olan parçayı alır.
--- Sonuç
SELECT musteri_id AS "_k", ad, SUBSTR(eposta, INSTR(eposta, '@') + 1) AS site FROM musteri WHERE eposta IS NOT NULL ORDER BY musteri_id
```

## En çok kullanılan metin fonksiyonları

| Fonksiyon | Örnek | Sonuç |
|---|---|---|
| `LENGTH(m)` | `LENGTH('İzmir')` | 5 |
| `UPPER(m)`, `LOWER(m)` | `UPPER('kargo')` | KARGO |
| `SUBSTR(m, başla, kaç)` | `SUBSTR('LK2600418', 3, 2)` | 26 |
| `SUBSTR(m, -3)` | `SUBSTR('LK2600418', -3)` | 418 |
| `INSTR(m, parça)` | `INSTR('a@b', '@')` | 2 |
| `REPLACE(m, eski, yeni)` | `REPLACE('0-5-3', '-', '')` | 053 |
| `TRIM(m)` | `TRIM('  ad  ')` | ad |
| `LPAD(m, uzunluk, dolgu)` | `LPAD('7', 3, '0')` | 007 |

```sql satir=6 ad="Telefonları tek biçime sokmak"
SELECT ad,
       telefon,
       SUBSTR(REPLACE(REPLACE(REPLACE(REPLACE(telefon, ' '), '-'), '('), ')'), -10) AS son_on
FROM   musteri
WHERE  telefon IS NOT NULL
ORDER  BY musteri_id;
```

`REPLACE`'e üçüncü değer vermezsen bulduğunu siler. Dört tane iç içe `REPLACE` boşluk, tire ve parantezleri tek tek temizliyor, en dıştaki `SUBSTR` son on haneyi alıyor. Bunun daha kısa yolunu [[21]]. bölümde düzenli ifadelerle göreceksin.

### İ ve ı meselesi

Türkçede `i`'nin büyüğü `İ`, `ı`'nın büyüğü `I`'dır. `UPPER` ve `LOWER` bunu bilmez:

```sql
SELECT UPPER('istanbul')                             AS upper_,
       NLS_UPPER('istanbul', 'NLS_SORT = XTURKISH')  AS turkce_buyuk,
       LOWER('ISPARTA')                              AS lower_,
       NLS_LOWER('ISPARTA', 'NLS_SORT = XTURKISH')   AS turkce_kucuk
FROM   dual;
```

`WHERE UPPER(sehir) = 'İSTANBUL'` neden satır getirmiyor diye saatlerce uğraşan çoktur. Türkçe veride arama yaparken iki tarafı da `NLS_UPPER(..., 'NLS_SORT = XTURKISH')` ile çevir.

```sql
SELECT ad, sehir
FROM   musteri
WHERE  NLS_UPPER(sehir, 'NLS_SORT = XTURKISH') = 'İZMİR';
```

## Sayılar

| Fonksiyon | Ne yapar | Örnek |
|---|---|---|
| `ROUND(s, n)` | Yuvarlar | `ROUND(12.567, 1)` → 12,6 |
| `TRUNC(s, n)` | Keser, yuvarlamaz | `TRUNC(12.567, 1)` → 12,5 |
| `CEIL(s)`, `FLOOR(s)` | Yukarı, aşağı tamsayı | `CEIL(12.1)` → 13 |
| `MOD(a, b)` | Bölümden kalan | `MOD(17, 5)` → 2 |
| `ABS(s)`, `SIGN(s)` | Mutlak değer, işaret | `ABS(-4)` → 4 |

`n` eksi de olabilir: `ROUND(1234, -2)` yüzlüğe yuvarlar, sonuç 1200'dür.

```sql satir=5 ad="35 desilik kolilerden kaç tane gerekir?"
SELECT cikis_sube_id,
       SUM(desi)             AS toplam_desi,
       CEIL(SUM(desi) / 35)  AS koli
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

```tahmin
`ROUND(-2.5)` ile `TRUNC(-2.5)` toplanırsa sonuç ne olur?
- -4
* -5
- -6
kanit: SELECT ROUND(-2.5) + TRUNC(-2.5) FROM dual
> `ROUND` tam yarıyı sıfırdan uzağa yuvarlar: -3. `TRUNC` ise sadece keser: -2. Toplamları -5.
```

## Sayıyı metne, metni sayıya çevirmek

`TO_CHAR(sayı, biçim)` sayıyı istediğin görünüme sokar. Biçimde `9` "varsa göster", `0` "yoksa da sıfır yaz", `G` binlik ayırıcı, `D` ondalık ayırıcı demektir. `FM` baştaki boşlukları atar.

```sql
SELECT TO_CHAR(1234.5, 'FM999G999D00')  AS tutar,
       TO_CHAR(7, 'FM000')              AS uc_hane,
       TO_NUMBER('42') + 1              AS sayi
FROM   dual;
```

Biçime sığmayan sayı yerine `#` işaretleri gelir. Ekranda `####` görürsen biçimdeki `9` sayısını artır.

Çevrilemeyen metin hata verir. Tek bir bozuk satır bütün sorguyu düşürür:

```sql hata
SELECT TO_NUMBER('12 kg') AS kilo FROM dual;
```

Bozuk verinin olduğu yerde hataya düşmeden denemek için:

```sql
SELECT TO_NUMBER('12 kg' DEFAULT NULL ON CONVERSION ERROR) AS kilo,
       VALIDATE_CONVERSION('12 kg' AS NUMBER)              AS cevrilir_mi
FROM   dual;
```

> [!is] Kendiliğinden çevirme
> `WHERE takip_kodu = 5` yazdığında sütun metinse Oracle her satırı gizlice `TO_NUMBER`'dan geçirir. İçinde harf olan ilk satırda sorgu düşer, düşmese bile index kullanılamadığı için yavaşlar. Metin sütununu metinle karşılaştır: `takip_kodu = '5'`.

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
ipucu: `INSTR` `@` işaretinin kaçıncı harf olduğunu söyler. Baştan başlayıp ondan bir eksik kadar harf al.
ipucu: `SUBSTR(eposta, 1, INSTR(eposta, '@') - 1)`
cozum:
SELECT ad, SUBSTR(eposta, 1, INSTR(eposta, '@') - 1) AS kullanici
FROM   musteri
WHERE  eposta IS NOT NULL;
yanlis: `@` işareti de gelmiş. Uzunluğu bir azalt.
SELECT ad, SUBSTR(eposta, 1, INSTR(eposta, '@')) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: Bu, `@`'ten sonrası. Öncesi isteniyor.
SELECT ad, SUBSTR(eposta, INSTR(eposta, '@') + 1) AS kullanici FROM musteri WHERE eposta IS NOT NULL
yanlis: E-postası olmayanlar da gelmiş.
SELECT ad, SUBSTR(eposta, 1, INSTR(eposta, '@') - 1) AS kullanici FROM musteri
dogru: Düzenli ifadeyle.
SELECT ad, REGEXP_SUBSTR(eposta, '^[^@]+') AS kullanici FROM musteri WHERE eposta IS NOT NULL
```

```alistirma 6.3 Dört haneli şube kodu
Her şube için `ad` ve `kod` getir. Kod, `S` harfi ile başlayıp şube numarasını üç haneye tamamlasın: 4 numaralı şube `S004` olsun.
ipucu: Sayıyı soldan sıfırla doldurup üç haneye tamamlayan fonksiyon `LPAD`.
ipucu: `LPAD(sube_id, 3, '0')`
cozum:
SELECT ad, 'S' || LPAD(sube_id, 3, '0') AS kod
FROM   sube;
ek:
sube sube_id=104
sube sube_id=100
yanlis: Sayılar üç haneye tamamlanmamış.
SELECT ad, 'S' || sube_id AS kod FROM sube
```

```alistirma 6.4 Bozuk e-postalar
E-postası dolu olduğu halde `@` işaretinden sonra hiç nokta geçmeyen müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: `INSTR(metin, '.', başla)` aramaya verdiğin yerden başlar. Bulamazsa 0 verir. Başlangıç yeri `@`'in yeri olmalı.
ipucu: `INSTR(eposta, '.', INSTR(eposta, '@')) = 0`
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  eposta IS NOT NULL
AND    INSTR(eposta, '.', INSTR(eposta, '@')) = 0;
ek:
musteri eposta='ad.soyad@posta'
yanlis: E-postası boş olanlar gelmiş, soru dolu olanları istiyor.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL
yanlis: `@`'ten önce nokta geçen bozuk adres kaçmış. Aramaya `@`'in yerinden başla.
SELECT ad, eposta FROM musteri WHERE eposta IS NOT NULL AND INSTR(eposta, '.') = 0
dogru: `LIKE` ile.
SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE '%@%.%'
```
