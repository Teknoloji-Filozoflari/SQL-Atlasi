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
| `CONCAT(a, b, ...)` | `CONCAT('LK', '26')` | LK26 |
| `CHAR_LENGTH(m)` | `CHAR_LENGTH('İzmir')` | 5 |
| `UPPER(m)`, `LOWER(m)` | `UPPER('kargo')` | KARGO |
| `SUBSTR(m, başla, kaç)` | `SUBSTR('LK2600418', 3, 2)` | 26 |
| `LEFT(m, kaç)`, `RIGHT(m, kaç)` | `RIGHT('LK2600418', 3)` | 418 |
| `INSTR(m, parça)` | `INSTR('a@b', '@')` | 2 |
| `SUBSTRING_INDEX(m, ayraç, kaç)` | `SUBSTRING_INDEX('a@b', '@', -1)` | b |
| `REPLACE(m, eski, yeni)` | `REPLACE('0-5-3', '-', '')` | 053 |
| `TRIM(m)` | `TRIM('  ad  ')` | ad |
| `LPAD(m, uzunluk, dolgu)` | `LPAD('7', 3, '0')` | 007 |

Yukarıdaki sahnenin işini `SUBSTRING_INDEX` tek başına yapar. Metni ayraçtan böler: `1` ilk ayracın solunda kalanı, `-1` son ayracın sağında kalanı verir. `SUBSTRING_INDEX(eposta, '@', -1)` sitenin adıdır. Kısa yolu bilmek iyidir, ama iç içe okumayı da öğrenmek gerekir: her iş için hazır fonksiyon yoktur.

`SUBSTR`'e eksi sayı verirsen sondan sayar: `SUBSTR('LK2600418', -3)` da `RIGHT` gibi 418 verir.

> [!dikkat] LENGTH harf saymaz
> MySQL'de `LENGTH(m)` harf değil **bayt** sayar. Türkçe harfler iki bayttır, `LENGTH('İzmir')` 6 verir. Harf saymak için hep `CHAR_LENGTH` yaz.

> [!dikkat] LPAD keser de
> `LPAD('1234', 3, '0')` sonucu `123`'tür. Metin istediğin uzunluktan uzunsa fazlası sessizce atılır.

```sql satir=6 ad="Telefonları tek biçime sokmak"
SELECT ad,
       telefon,
       RIGHT(REPLACE(REPLACE(REPLACE(REPLACE(telefon, ' ', ''), '-', ''), '(', ''), ')', ''), 10) AS son_on
FROM   musteri
WHERE  telefon IS NOT NULL
ORDER  BY musteri_id;
```

Dört tane iç içe `REPLACE` boşluk, tire ve parantezleri tek tek temizliyor, en dıştaki `RIGHT` son on haneyi alıyor. `REPLACE` üç değer ister: silmek için üçüncüye `''` yazarsın. Rakam olmayan her şeyi tek seferde silen yol düzenli ifadedir, [[21]]. bölümde göreceksin.

### İ ve ı meselesi

Türkçede `i`'nin büyüğü `İ`, `ı`'nın büyüğü `I`'dır. MySQL hangi harf kuralını kullanacağına metnin **nereden geldiğine** bakarak karar verir:

- **Sütunlar** kendi kuralını taşır. `atlas` veritabanını Türkçe kuralla (`utf8mb4_turkish_ci`) kurduğumuz için `sehir` ve `ad` Türkçe bilir.
- **Tırnak içinde elle yazdığın metin** bağlantının kuralını kullanır. O da çoğu zaman her dile ortak olan `utf8mb4_0900_ai_ci`'dir, `İ` ile `I`'yı ayırmaz.

Bir metne kural vermek için arkasına `COLLATE` yazarsın:

```sql
SELECT UPPER('istanbul' COLLATE utf8mb4_turkish_ci)  AS turkce_buyuk,
       UPPER('istanbul' COLLATE utf8mb4_0900_ai_ci)  AS ortak_buyuk,
       LOWER('ISPARTA' COLLATE utf8mb4_turkish_ci)   AS turkce_kucuk,
       LOWER('ISPARTA' COLLATE utf8mb4_0900_ai_ci)   AS ortak_kucuk;
```

Sütunla karşılaştırırken sütunun kuralı kazanır. Üstelik adı `_ci` ile biten kurallar büyük küçük harfe bakmaz, `UPPER` yazmana bile gerek kalmaz:

```sql
SELECT ad, sehir
FROM   musteri
WHERE  sehir = 'izmir';
```

Ama aynı kural **kodlarda** yanıltır. `TESLIM`, `BIREYSEL` gibi değerler Türkçe karakter olmadan yazılmış. Türkçe kurala göre `teslim`'in büyüğü `TESLİM`'dir, `TESLIM` değil:

```sql
SELECT 'teslim' = 'TESLIM' COLLATE utf8mb4_turkish_ci                AS turkce_kural,
       'teslim' = 'TESLIM' COLLATE utf8mb4_0900_ai_ci                AS ortak_kural,
       (SELECT COUNT(*) FROM gonderi WHERE durum = 'teslim')         AS kucuk_yazinca,
       (SELECT COUNT(*) FROM gonderi WHERE durum = 'TESLIM')         AS buyuk_yazinca;
```

> [!is] Hangisini ne zaman?
> İnsan adı, şehir, adres: `utf8mb4_turkish_ci`. Durum kodu, e-posta, kullanıcı adı: `utf8mb4_0900_ai_ci`, ya da harfi harfine karşılaştırmak için `utf8mb4_bin`. Bir sütunun kuralını `SHOW FULL COLUMNS FROM musteri` listesindeki `Collation` sütununda görürsün.

## Sayılar

| Fonksiyon | Ne yapar | Örnek |
|---|---|---|
| `ROUND(s, n)` | Yuvarlar | `ROUND(12.567, 1)` → 12,6 |
| `TRUNCATE(s, n)` | Keser, yuvarlamaz | `TRUNCATE(12.567, 1)` → 12,5 |
| `CEIL(s)`, `FLOOR(s)` | Yukarı, aşağı tamsayı | `CEIL(12.1)` → 13 |
| `MOD(a, b)` | Bölümden kalan | `MOD(17, 5)` → 2 |
| `ABS(s)`, `SIGN(s)` | Mutlak değer, işaret | `ABS(-4)` → 4 |

`n` eksi de olabilir: `ROUND(1234, -2)` yüzlüğe yuvarlar, sonuç 1200'dür. Kalan için `MOD(17, 5)` yerine `17 % 5` de yazılır.

```sql satir=5 ad="35 desilik kolilerden kaç tane gerekir?"
SELECT cikis_sube_id,
       SUM(desi)                 AS toplam_desi,
       SUM(desi) DIV 35          AS dolu_koli,
       SUM(desi) / 35            AS bolum,
       CEIL(SUM(desi) / 35)      AS koli
FROM   gonderi
GROUP  BY cikis_sube_id
ORDER  BY cikis_sube_id;
```

`DIV` küsuratı atar, yarım dolu son koli hesaba girmez. Yarım koli de bir kolidir: küsuratlı böl, sonra `CEIL` ile yukarı yuvarla. `/` ile `DIV` farkını [[2]]. bölümde görmüştün.

```tahmin
`ROUND(-2.5)` ile `TRUNCATE(-2.5, 0)` toplanırsa sonuç ne olur?
- -4
* -5
- -6
kanit: SELECT ROUND(-2.5) + TRUNCATE(-2.5, 0)
> `ROUND` tam yarıyı sıfırdan uzağa yuvarlar: -3. `TRUNCATE` ise sadece keser: -2. Toplamları -5. (`decimal` sayılarda böyledir. `double` türünde yarılar çoğu sunucuda en yakın çift sayıya gider, sonuç -2 olurdu.)
```

## Sayıyı metne, metni sayıya çevirmek

Türü `CAST(x AS tür)` ile değiştirirsin. MySQL burada tür adlarının hepsini kabul etmez: tam sayı için `SIGNED`, küsuratlı sayı için `DECIMAL(10,2)`, metin için `CHAR` yazılır.

Sayıyı belli bir **görünüme** sokmak için `FORMAT(sayı, kaç küsurat, dil)` kullanılır. Dil vermezsen binlik ayırıcı virgül, ondalık ayırıcı nokta olur.

```sql
SELECT FORMAT(1234.5, 2, 'tr_TR')  AS tutar,
       FORMAT(1234.5, 2)           AS ingilizce,
       LPAD(7, 3, '0')             AS uc_hane,
       '42' + 1                    AS sayi,
       CAST(12.7 AS SIGNED)        AS yuvarlanir;
```

`FORMAT`'ın sonucu artık metindir, onunla hesap yapma, sıralama da yapma. Küsuratlı sayıyı `SIGNED`'a çevirmek kesmez, **yuvarlar**: 12.7, 13 oldu.

Diğer veritabanlarında çevrilemeyen metin hata verir. MySQL ise baştaki rakamları alır, gerisini atar, hiç rakam yoksa 0 der:

```sql
SELECT CAST('12 kg' AS DECIMAL(10,2))      AS kilo,
       CAST('12,5' AS DECIMAL(10,2))       AS virgullu,
       CAST('bilinmiyor' AS DECIMAL(10,2)) AS bilinmeyen;
```

`12,5` sessizce 12 oldu, `bilinmiyor` da 0. Bunu söyleyen tek şey bir **uyarıdır**. Aynı bağlantıda hemen arkasından `SHOW WARNINGS` çalıştırırsan görürsün. Bozuk verinin olduğu yerde çevirmeden önce metnin biçimine bak:

```sql
SELECT deger,
       CASE WHEN deger REGEXP '^[0-9]+([.][0-9]+)?$'
            THEN CAST(deger AS DECIMAL(10,2)) END AS kilo
FROM   (VALUES ROW('12'), ROW('12 kg'), ROW('7.5')) AS v(deger);
```

`REGEXP` metnin bir kalıba uyup uymadığını sorar. Buradaki kalıp "yalnızca rakam, istersen bir nokta ve yine rakam" diyor. Kalıpları [[21]]. bölümde okumayı öğreneceksin. `(VALUES ROW(...))` ise elle yazılmış küçük bir tablodur.

> [!dikkat] Kendiliğinden çevirme
> `WHERE telefon = 5` yazdığında sütun metinse MySQL **her satırı gizlice sayıya çevirir**. Hata vermez, ama hem yanlış satır getirebilir hem de index işe yaramaz. Aşağıdaki sorgu `0216 000 00 01` numarasını 216 olarak okuyor. Metin sütununu metinle karşılaştır: `telefon = '216'`.

```sql
SELECT ad, telefon
FROM   musteri
WHERE  telefon = 216;
```

```alistirma 6.1 Baş harfler
Şube müdürlerinin adının ilk harfini, bir nokta, bir boşluk ve soyadını birleştirip `kisa_ad` adıyla getir: `H. ...` gibi.
ipucu: Bir metnin başından harf almak için `SUBSTR(metin, nereden, kaç harf)`. Parçaları `CONCAT` ile birleştir.
ipucu: `CONCAT(SUBSTR(ad, 1, 1), '. ', soyad)`
cozum:
SELECT CONCAT(SUBSTR(ad, 1, 1), '. ', soyad) AS kisa_ad
FROM   calisan
WHERE  gorev = 'Şube Müdürü';
yanlis: Adın tamamı gelmiş, sadece ilk harfi gerekiyor.
SELECT CONCAT(ad, '. ', soyad) AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
yanlis: Noktadan sonra bir boşluk olmalı.
SELECT CONCAT(SUBSTR(ad, 1, 1), '.', soyad) AS kisa_ad FROM calisan WHERE gorev = 'Şube Müdürü'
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
dogru: `SUBSTRING_INDEX` ile, en kısası.
SELECT ad, SUBSTRING_INDEX(eposta, '@', 1) AS kullanici FROM musteri WHERE eposta IS NOT NULL
```

```alistirma 6.3 Dört haneli şube kodu
Her şube için `ad` ve `kod` getir. Kod, `S` harfi ile başlayıp şube numarasını üç haneye tamamlasın: 4 numaralı şube `S004` olsun.
ipucu: Sayıyı soldan sıfırla doldurup üç haneye tamamlayan fonksiyon `LPAD`.
ipucu: `LPAD(sube_id, 3, '0')`, başına da `CONCAT` ile `S`.
cozum:
SELECT ad, CONCAT('S', LPAD(sube_id, 3, '0')) AS kod
FROM   sube;
ek:
sube sube_id=104
sube sube_id=100
yanlis: Sayılar üç haneye tamamlanmamış.
SELECT ad, CONCAT('S', sube_id) AS kod FROM sube
yanlis: Numara zaten üç haneli olunca başına yine sıfır gelmiş. `LPAD` eksik olanı tamamlar.
SELECT ad, CONCAT('S00', sube_id) AS kod FROM sube
dogru: Sağdan üç harf almak da olur.
SELECT ad, CONCAT('S', RIGHT(CONCAT('00', sube_id), 3)) AS kod FROM sube
```

```alistirma 6.4 Bozuk e-postalar
E-postası dolu olduğu halde `@` işaretinden sonra hiç nokta geçmeyen müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: Önce `@`'ten sonraki parçayı al, sonra o parçada nokta ara. `INSTR` bulamazsa 0 verir.
ipucu: `INSTR(SUBSTRING_INDEX(eposta, '@', -1), '.') = 0`
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  eposta IS NOT NULL
AND    INSTR(SUBSTRING_INDEX(eposta, '@', -1), '.') = 0;
ek:
musteri eposta='ad.soyad@posta'
yanlis: E-postası boş olanlar gelmiş, soru dolu olanları istiyor.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL
yanlis: `@`'ten önce nokta geçen bozuk adres kaçmış. Yalnızca `@`'ten sonrasında ara.
SELECT ad, eposta FROM musteri WHERE eposta IS NOT NULL AND INSTR(eposta, '.') = 0
dogru: `LIKE` ile.
SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE '%@%.%'
```
