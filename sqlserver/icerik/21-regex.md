---
no: 21
ad: Düzenli ifadeler: metinde desen aramak
kisim: 3
ozet: LIKE'ın yetmediği yer: telefon temizlemek, e-posta denetlemek, uzun metinden numara çıkarmak.
---
`LIKE '%05%'` "içinde 05 geçiyor mu" der, o kadar. "Beş rakam, bir tire, iki harf" demek istersen **düzenli ifade** (regex) gerekir. Regex, aradığın metnin **şeklini** tarif eden küçük bir dildir. SQL Server'a 2025 sürümünde geldi {2025+}, daha eskideysen ne yapacağın bölümün sonuna doğru.

`musteri.telefon` sütununa bak. Yıllardır herkes başka türlü yazmış:

```sahne Karışık telefonları tek biçime sokmak
SELECT ad, telefon,
       REGEXP_REPLACE(
         REGEXP_REPLACE(telefon, '[^0-9]', ''),
         '^(90|0)', '') AS temiz
FROM   musteri
WHERE  musteri_id <= 7
=== Elimizdeki
isik: telefon
Boşluk, parantez, tire, artı, başta 0 ya da 90. Aynı telefonu ararken hiçbiri birbirini bulmaz.
--- musteri
SELECT musteri_id AS "_k", ad, telefon FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
=== Rakam olmayan her şey gider
isik: REGEXP_REPLACE(telefon, '[^0-9]', '')
`[0-9]` "bir rakam", başındaki `^` köşeli parantezin içindeyse "**değil**" demektir. Rakam olmayan her karakter, boş metinle değiştirildi.
--- musteri
SELECT musteri_id AS "_k", ad, telefon, REGEXP_REPLACE(telefon, '[^0-9]', '') AS rakamlar FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
=== Baştaki 90 ya da 0 gider
isik: '^(90|0)', ''
Parantezin dışındaki `^` "metnin **başı**" demek. `(90|0)` "ya 90 ya 0". Ortadaki sıfırlara dokunulmaz.
--- musteri
SELECT musteri_id AS "_k", 'tut' AS "_t", ad, telefon, REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', '') AS temiz FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
```

> [!bilgi] Yalnızca ilkini değiştirmek
> `REGEXP_REPLACE` uyan parçaların **hepsini** değiştirir. Yalnızca birini istersen başlangıç yerini ve kaçıncısı olduğunu ekle: `REGEXP_REPLACE(telefon, '[^0-9]', '', 1, 1)` ilkini siler. PostgreSQL'de tersidir, orada bayrak vermezsen yalnızca ilki değişir.

## Beş fonksiyon

| Fonksiyon | Ne yapar? |
|---|---|
| `REGEXP_LIKE(metin, desen)` | Uyuyor mu? `WHERE` ve `CASE` içinde kullanılır |
| `REGEXP_SUBSTR(metin, desen)` | Uyan parçayı verir |
| `REGEXP_REPLACE(metin, desen, yeni)` | Uyan parçaların hepsini değiştirir |
| `REGEXP_COUNT(metin, desen)` | Kaç tane uyan var? |
| `REGEXP_INSTR(metin, desen)` | Uyan parça kaçıncı karakterde başlıyor? |

`REGEXP_LIKE` bir **koşuldur**, `SELECT` listesine sütun gibi yazılmaz, `CASE WHEN` içine alırsın. Veritabanının uyumluluk düzeyi de 170 olmalı ([[0]]. bölümdeki kurulum böyle açar). Eski bir sunucudan taşınan veritabanında düzey düşük kalmış olabilir, o zaman yalnızca bu fonksiyon hata verir.

Bütün desenler büyük küçük harfe **bakar**. Tabloların harf ayrımı yapmasa da regex veritabanının dil ayarını dinlemez. Ayrım istemiyorsan sona `'i'` ekle: `REGEXP_LIKE(ad, 'kaya', 'i')`.

## Desenin alfabesi

| Yazım | Anlamı | Örnek |
|---|---|---|
| `.` | Herhangi bir karakter | `K.rgo` |
| `[abc]`, `[0-9]` | Listeden biri | `[A-F0-9]` |
| `[^...]` | Listede **olmayan** biri | `[^0-9]` |
| `\d`, `\w`, `\s` | Rakam, harf-rakam-alt çizgi, boşluk | `\d\d` |
| `*`, `+`, `?` | 0 ya da çok, 1 ya da çok, 0 ya da 1 | `\d+` |
| `{3}`, `{2,4}` | Tam 3 kere, 2 ile 4 arası | `\d{4}` |
| `^`, `$` | Metnin başı, sonu | `^LK` |
| `(a\|b)` | Ya o ya bu | `(TL\|USD)` |
| `\.` | Gerçek nokta: ters bölü özel anlamı kaldırır | `\.com` |

`REGEXP_LIKE` desenin metnin **içinde bir yerde** geçmesine bakar. Tamamı uysun istiyorsan başına `^`, sonuna `$` koy.

```sql
SELECT ad, eposta,
       CASE WHEN REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+\.[a-z]+$') THEN 'düzgün'
            WHEN eposta IS NULL                                 THEN 'yok'
            ELSE 'bozuk'
       END AS durum
FROM   musteri
WHERE  musteri_id >= 14
ORDER  BY musteri_id;
```

Desen şöyle okunur: baştan başla, `@` ve boşluk olmayan bir ya da daha çok karakter, bir `@`, yine öyle karakterler, bir nokta, harfler, son.

## Uzun metinden parça çıkarmak

Müşteri bir mesajda birkaç takip numarası yazmış. `REGEXP_MATCHES`, uyan her parça için **bir satır** verir:

```sql
SELECT match_id AS sira, UPPER(match_value) AS takip_no
FROM   REGEXP_MATCHES('Merhaba, LK2600418 ile LK2600455 nerede? Bir de lk2600492 gelmedi.',
                      'LK\d{7}', 'i')
ORDER  BY match_id;
```

- `match_id` kaçıncı parça olduğunu, `match_value` parçanın kendisini verir.
- `'i'` büyük küçük harfe bakma demek. Olmasa üçüncü numara gelmezdi.

Tek bir parça yetiyorsa `REGEXP_SUBSTR(metin, 'LK\d{7}', 1, 2, 'i')` ikinci uyanı verir. Bir listeyi desene göre satırlara bölmek için `REGEXP_SPLIT_TO_TABLE(metin, ',\s*')` var. Ayraç tek bir karakterse 2016'dan beri olan `STRING_SPLIT(metin, ',')` yeter.

Sonucu `gonderi` ile birleştirirsen, müşterinin mesajından kargoların durumunu bulmuş olursun.

## Yakalanan parçaları kullanmak

Parantez içine aldığın her parça numaralanır. Yeni metinde `\1`, `\2` diye çağırırsın:

```sql
SELECT ad,
       REGEXP_REPLACE(
         REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', ''),
         '(\d{3})(\d{3})(\d{2})(\d{2})', '0 (\1) \2 \3 \4') AS duzgun
FROM   musteri
WHERE  musteri_id <= 4
ORDER  BY musteri_id;
```

> [!dikkat] Regex yavaştır
> Desen aramak, düz karşılaştırmadan çok daha fazla iş ister ve çoğu zaman index'i kullanamaz. `LIKE 'LK26%'` yetiyorsa `REGEXP_LIKE(takip_no, '^LK26')` yazma. Milyonlarca satırda fark saniyelerdir.

## [A-Z] hangi harfleri tutar?

Yalnızca 26 İngilizce harfi. Ç, Ğ, İ, Ö, Ş, Ü aralığın dışında kalır, veritabanının dil ayarı da bunu değiştirmez.

```sql
SELECT h AS harf,
       CASE WHEN REGEXP_LIKE(h, '^[A-Z]$')       THEN 'tutar' END AS aralikla,
       CASE WHEN REGEXP_LIKE(h, '^[[:upper:]]$') THEN 'tutar' END AS upper_yazinca,
       CASE WHEN REGEXP_LIKE(h, '^\p{Lu}$')      THEN 'tutar' END AS lu_yazinca
FROM  (VALUES (N'A'), (N'Ç'), (N'İ'), (N'c'), (N'7')) harfler (h);
```

`[[:upper:]]` da kurtarmaz, o da İngilizce harfleri bilir. Türkçe harf ararken `\p{L}` harf, `\p{Lu}` büyük harf, `\p{Ll}` küçük harf demek. `[0-9]` için bir sorun yok.

## 2025'ten eski bir sunucudaysan

İş yerindeki sunucu büyük olasılıkla daha eski. Regex yok ama `LIKE` SQL Server'da başka veritabanlarındakinden güçlüdür, köşeli parantezi anlar:

| Yazım | Anlamı |
|---|---|
| `LIKE 'LK[0-9][0-9]%'` | LK, arkasından iki rakam |
| `LIKE '%[^0-9]%'` | İçinde rakam **olmayan** bir şey var |
| `PATINDEX('%[0-9]%', metin)` | İlk rakam kaçıncı karakterde? |

Tekrar (`+`, `{3}`) ve "ya da" yoktur, her karakteri tek tek yazarsın. Belli karakterleri silmek için de `TRANSLATE` hepsini boşluğa çevirir, `REPLACE` boşlukları atar {2017+}:

```sql
SELECT ad, telefon,
       REPLACE(TRANSLATE(telefon, '()+-', '    '), ' ', '') AS rakamlar
FROM   musteri
WHERE  telefon LIKE '%[^0-9]%'
AND    musteri_id <= 7;
```

```tahmin
`REGEXP_LIKE('A1234', '\d{3}')` ne verir?
- Yanlış, çünkü dört rakam var
- Yanlış, çünkü başında harf var
* Doğru
> Başında ve sonunda `^` ile `$` yok. "Bir yerinde üç rakam yan yana geçiyor mu?" diye soruyorsun, geçiyor. Tam olarak üç rakam istesen `^\d{3}$` yazardın.
```

```alistirma 21.1 Cep telefonu olanlar
Temizlenmiş telefonu (yalnızca rakamlar, baştaki 90 ya da 0 atılmış) **5 ile başlayan** müşterilerin `ad` ve `telefon` değerlerini getir.
ipucu: Karşılaştırmadan önce numarayı temizle: önce rakam olmayanları sil, sonra baştaki 90'ı ya da 0'ı.
ipucu: `REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', '')`, ardından `LIKE '5%'`.
cozum:
SELECT ad, telefon
FROM   musteri
WHERE  REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', '') LIKE '5%';
ek:
musteri ad='Parantezli' telefon='+90 (555) 000 00 00'
musteri ad='Sabit hat' telefon='0312 555 00 00'
musteri ad='Bitişik' telefon='905420000000'
yanlis: Başında 0 ya da +90 olanları kaçırmışsın. Önce temizle.
SELECT ad, telefon FROM musteri WHERE telefon LIKE '5%'
yanlis: İçinde 5 geçen bütün numaralar gelmiş, sabit hatlar da var. Desenin **başa** bağlı olmalı.
SELECT ad, telefon FROM musteri WHERE REGEXP_LIKE(telefon, '5')
yanlis: `+90` ile ya da parantezli yazılanlar eksik. Karşılaştırmadan önce bütün işaretleri sil: `REGEXP_REPLACE`'in sonunda `1, 1` varsa yalnızca ilki silinir.
SELECT ad, telefon FROM musteri WHERE REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', '', 1, 1), '^(90|0)', '') LIKE '5%'
```

```alistirma 21.2 Bozuk e-postalar
E-postası yazılmış ama `isim@alan.uzantı` biçimine **uymayan** müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: Düzgün adresi tarif eden deseni yaz, sonra "uymayanlar" için tersini al. İki ucu da bağlamayı unutma.
ipucu: `NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+\.[^@ ]+$')`. E-postası boş olanlar karşılaştırmada zaten elenir.
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+\.[^@ ]+$');
ek:
musteri ad='İki kuyruklu' eposta='iki@@posta.example'
musteri ad='Boşluklu' eposta='bos luk@posta.example'
musteri ad='Adsız' eposta='@posta.example'
musteri ad='Düzgün' eposta='duz.gun@alt.posta.example'
yanlis: Bunlar düzgün olanlar. Başa `NOT` koy.
SELECT ad, eposta FROM musteri WHERE REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+\.[^@ ]+$')
yanlis: E-postası hiç olmayanlar da gelmiş. İstenen yalnızca yazılmış ama bozuk olanlar.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL OR NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+\.[^@ ]+$')
yanlis: Desenin başını `^`, sonunu `$` ile bağlamamışsın. İçinde doğru bir parça bulunan bozuk adresler de düzgün sayılıyor.
SELECT ad, eposta FROM musteri WHERE NOT REGEXP_LIKE(eposta, '[^@ ]+@[^@ ]+\.[^@ ]+')
yanlis: Yalnızca `@` ve noktaya bakmak yetmez: `iki@@posta.example` ya da boşluklu bir adres de geçer. Parçaların içinde `@` ve boşluk olmasın: `[^@ ]+`.
SELECT ad, eposta FROM musteri WHERE eposta NOT LIKE '%@%.%'
```

```alistirma 21.3 Alan adları
E-postası olan her müşterinin `@` işaretinden **sonraki** kısmını (`alan`) ve o alanı kaç müşterinin kullandığını (`kac`) getir.
ipucu: Alan adı, metnin sonundaki `@` olmayan karakterlerin tamamı. Aynı hesabı `GROUP BY`'a da yaz.
ipucu: `REGEXP_SUBSTR(eposta, '[^@]+$')`
cozum:
SELECT REGEXP_SUBSTR(eposta, '[^@]+$') AS alan, COUNT(*) AS kac
FROM   musteri
WHERE  eposta IS NOT NULL
GROUP  BY REGEXP_SUBSTR(eposta, '[^@]+$');
yanlis: `@` işareti de gelmiş. Desene onu koyma.
SELECT REGEXP_SUBSTR(eposta, '@.+$') AS alan, COUNT(*) AS kac FROM musteri WHERE eposta IS NOT NULL GROUP BY REGEXP_SUBSTR(eposta, '@.+$')
yanlis: E-postası olmayanlar da bir satır olmuş.
SELECT REGEXP_SUBSTR(eposta, '[^@]+$') AS alan, COUNT(*) AS kac FROM musteri GROUP BY REGEXP_SUBSTR(eposta, '[^@]+$')
```

```alistirma 21.4 Mesajdaki kargolar
Şu metindeki takip numaralarının `gonderi` tablosundaki `takip_no` ve `durum` değerlerini getir: `'LK2600418, LK2600455 ve LK2600492 nerede kaldı?'`
ipucu: Metindeki her numara ayrı bir satır olsun, sonra kargolarla birleştir. Daha kısa bir yol da var: numarası bu metnin içinde geçen kargoları iste.
ipucu: Uzun yol: `REGEXP_MATCHES(metin, 'LK\d{7}') m`, sonra `m.match_value`. Kısa yol: `CHARINDEX(takip_no, metin) > 0`.
cozum:
SELECT g.takip_no, g.durum
FROM   REGEXP_MATCHES('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}') m
JOIN   gonderi g ON g.takip_no = m.match_value;
yanlis: Yalnızca ilk numara bulunmuş. Hepsi için `REGEXP_SUBSTR` değil `REGEXP_MATCHES` kullan.
SELECT takip_no, durum FROM gonderi WHERE takip_no = REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}')
dogru: `CHARINDEX` ile kısa yol.
SELECT takip_no, durum FROM gonderi WHERE CHARINDEX(takip_no, 'LK2600418, LK2600455 ve LK2600492 nerede kaldı?') > 0
```
