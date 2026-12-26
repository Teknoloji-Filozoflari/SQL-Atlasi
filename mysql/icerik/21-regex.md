---
no: 21
ad: Düzenli ifadeler: metinde desen aramak
kisim: 3
ozet: LIKE'ın yetmediği yer: telefon temizlemek, e-posta denetlemek, uzun metinden numara çıkarmak.
---
`LIKE '%05%'` "içinde 05 geçiyor mu" der, o kadar. "Beş rakam, bir tire, iki harf" demek istersen **düzenli ifade** (regex) gerekir. Regex, aradığın metnin **şeklini** tarif eden küçük bir dildir.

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

> [!bilgi] Hepsi değişir
> MySQL'de `REGEXP_REPLACE` uyan **bütün** parçaları değiştirir, Oracle'da da öyledir. PostgreSQL'den gelen sorgularda sona eklenmiş `'g'` görürsün: orada o olmadan yalnızca ilki değişir. Burada `'g'` yazarsan hata alırsın, sil.

## Dört fonksiyon

| Fonksiyon | Ne yapar? |
|---|---|
| `REGEXP_LIKE(metin, desen)` | Uyuyor mu? `WHERE` ve `CASE` içinde kullanılır |
| `REGEXP_SUBSTR(metin, desen)` | Uyan parçayı verir |
| `REGEXP_REPLACE(metin, desen, yeni)` | Uyan bütün parçaları değiştirir |
| `REGEXP_INSTR(metin, desen)` | Uyan parça kaçıncı karakterde başlıyor? |

`REGEXP_LIKE` yerine kısa yazımını da çok göreceksin: `ad REGEXP 'desen'` uyuyor, `ad NOT REGEXP 'desen'` uymuyor. `RLIKE` de aynı şeydir.

Büyük küçük harf ayrımı, `=` gibi, sütunun harf düzenine bağlıdır: Atlas'ta `REGEXP_LIKE('abc', 'ABC')` doğrudur. Harfin büyüklüğü önemliyse sona `'c'` ekle: `REGEXP_LIKE('abc', 'ABC', 'c')`.

> [!dikkat] Ters bölüyü iki kere yaz
> MySQL'de `'...'` içindeki tek `\` metnin kendi kaçış işaretidir ve yutulur: `'\d'` regex'e yalnızca `d` olarak ulaşır, hata da vermez. Başka yerden aldığın desendeki her `\`'yi ikile: `'\\d'`. Aşağıdaki alfabe tablosu desenin kendisini gösterir, tırnağın içine yazarken ikilersin. Rakam için `[0-9]`, nokta için `[.]` yazmak bu derdi ortadan kaldırır.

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
       CASE WHEN REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][a-z]+$') THEN 'düzgün'
            WHEN eposta IS NULL                                  THEN 'yok'
            ELSE 'bozuk'
       END AS durum
FROM   musteri
WHERE  musteri_id >= 14
ORDER  BY musteri_id;
```

Desen şöyle okunur: baştan başla, `@` ve boşluk olmayan bir ya da daha çok karakter, bir `@`, yine öyle karakterler, bir nokta, harfler, son.

## Uzun metinden parça çıkarmak

Müşteri bir mesajda birkaç takip numarası yazmış. `REGEXP_SUBSTR(metin, desen, 1, 2)` metnin başından bakıp **ikinci** uyanı verir. Kaç tane olduğunu bilmiyorsan [[20|önceki bölümdeki]] gibi sırayı birer artırır, bulamayınca durursun:

```sql
WITH RECURSIVE mesaj (metin) AS (
  SELECT 'Merhaba, LK2600418 ile LK2600455 nerede? Bir de lk2600492 gelmedi.'
),
parcalar AS (
  SELECT 1 AS sira, REGEXP_SUBSTR(metin, 'LK[0-9]{7}') AS parca
  FROM   mesaj
  UNION ALL
  SELECT p.sira + 1, REGEXP_SUBSTR(m.metin, 'LK[0-9]{7}', 1, p.sira + 1)
  FROM   parcalar p
  CROSS  JOIN mesaj m
  WHERE  p.parca IS NOT NULL
)
SELECT sira, UPPER(parca) AS takip_no
FROM   parcalar
WHERE  parca IS NOT NULL;
```

Küçük harfle yazılmış `lk2600492` de bulundu, çünkü desen harf büyüklüğüne bakmıyor. Bu iş PostgreSQL'de `REGEXP_MATCHES` ile tek satırdır, MySQL'de hazır bir fonksiyonu yok.

Virgülle ayrılmış bir listeyi satırlara bölmenin kısa bir yolu ise var: listeyi JSON dizisine çevirip açmak. [[22|Sonraki bölümde]].

Sonucu `gonderi` ile birleştirirsen, müşterinin mesajından kargoların durumunu bulmuş olursun.

## Yakalanan parçaları kullanmak

Parantez içine aldığın her parça numaralanır. Yeni metinde `$1`, `$2` diye çağırırsın (Oracle ve PostgreSQL'de `\1`, `\2`):

```sql
SELECT ad,
       REGEXP_REPLACE(
         REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', ''),
         '([0-9]{3})([0-9]{3})([0-9]{2})([0-9]{2})', '0 ($1) $2 $3 $4') AS duzgun
FROM   musteri
WHERE  musteri_id <= 4
ORDER  BY musteri_id;
```

> [!dikkat] Regex yavaştır
> Desen aramak, düz karşılaştırmadan çok daha fazla iş ister ve çoğu zaman index'i kullanamaz. `LIKE 'LK26%'` yetiyorsa `REGEXP_LIKE(takip_no, '^LK26')` yazma. Milyonlarca satırda fark saniyelerdir.

## [A-Z] hangi harfleri tutar?

Yalnızca 26 İngilizce harfi. Ç, Ğ, İ, Ö, Ş, Ü aralığın dışında kalır, dil ayarı da bunu değiştirmez. Üstelik harf büyüklüğüne bakılmadığı için küçük `c` de tutar. Oracle'da ise sonuç bağlantının diline göre değişir ([[oracle:21]]).

```sql
SELECT h                                       AS harf,
       REGEXP_LIKE(h, '^[A-Z]$')               AS aralikla,
       REGEXP_LIKE(h, '^[A-Z]$', 'c')          AS buyukluge_bakinca,
       REGEXP_LIKE(h, '^[[:upper:]]$', 'c')    AS upper_yazinca
FROM  (VALUES ROW('A'), ROW('Ç'), ROW('İ'), ROW('c'), ROW('7')) AS harfler (h);
```

Harf ararken aralık yerine sınıf adı yaz: `[[:alpha:]]` harf, `[[:upper:]]` büyük harf, `[[:lower:]]` küçük harf demek. Bunlar Ç'yi ve İ'yi tanır. Büyük ile küçüğü ayırmaları için sona `'c'` yazmayı unutma. `[0-9]` için bir sorun yok.

```tahmin
`REGEXP_LIKE('A1234', '[0-9]{3}')` ne verir?
- 0, çünkü dört rakam var
- 0, çünkü başında harf var
* 1
> Başında ve sonunda `^` ile `$` yok. "Bir yerinde üç rakam yan yana geçiyor mu?" diye soruyorsun, geçiyor. Tam olarak üç rakam istesen `^[0-9]{3}$` yazardın.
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
yanlis: `+90` ile yazılanlar eksik. Artıyı, boşluğu ve parantezi önce sil, sonra baştaki 90'ı ya da 0'ı at.
SELECT ad, telefon FROM musteri WHERE REGEXP_LIKE(telefon, '^0?5')
```

```alistirma 21.2 Bozuk e-postalar
E-postası yazılmış ama `isim@alan.uzantı` biçimine **uymayan** müşterilerin `ad` ve `eposta` değerlerini getir.
ipucu: Düzgün adresi tarif eden deseni yaz, sonra "uymayanlar" için tersini al. İki ucu da bağlamayı unutma.
ipucu: `NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][^@ ]+$')`. E-postası boş olanlar karşılaştırmada zaten elenir.
cozum:
SELECT ad, eposta
FROM   musteri
WHERE  NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][^@ ]+$');
ek:
musteri ad='İki kuyruklu' eposta='iki@@posta.example'
musteri ad='Boşluklu' eposta='bos luk@posta.example'
musteri ad='Adsız' eposta='@posta.example'
musteri ad='Düzgün' eposta='duz.gun@alt.posta.example'
yanlis: Bunlar düzgün olanlar. Başa `NOT` koy.
SELECT ad, eposta FROM musteri WHERE REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][^@ ]+$')
yanlis: E-postası hiç olmayanlar da gelmiş. İstenen yalnızca yazılmış ama bozuk olanlar.
SELECT ad, eposta FROM musteri WHERE eposta IS NULL OR NOT REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][^@ ]+$')
yanlis: Desenin başını `^`, sonunu `$` ile bağlamamışsın. İçinde doğru bir parça bulunan bozuk adresler de düzgün sayılıyor.
SELECT ad, eposta FROM musteri WHERE NOT REGEXP_LIKE(eposta, '[^@ ]+@[^@ ]+[.][^@ ]+')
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
ipucu: Kısa yol: `INSTR(metin, takip_no) > 0`. Uzun yol bölümdeki `WITH RECURSIVE parcalar`.
cozum:
SELECT takip_no, durum
FROM   gonderi
WHERE  INSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', takip_no) > 0;
yanlis: Yalnızca ilk numara bulunmuş. `REGEXP_SUBSTR` tek parça verir, hepsi için sırayı artırman gerekir.
SELECT takip_no, durum FROM gonderi WHERE takip_no = REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK[0-9]{7}')
dogru: Numaraları tek tek çıkarıp birleştirmek de olur, metin çok uzunsa daha hızlıdır.
WITH RECURSIVE p AS (SELECT 1 AS sira, REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK[0-9]{7}') AS no UNION ALL SELECT sira + 1, REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK[0-9]{7}', 1, sira + 1) FROM p WHERE no IS NOT NULL) SELECT g.takip_no, g.durum FROM p JOIN gonderi g ON g.takip_no = p.no
```
