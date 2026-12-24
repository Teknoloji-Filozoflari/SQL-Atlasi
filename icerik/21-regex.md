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

## Beş fonksiyon

| Fonksiyon | Ne yapar? |
|---|---|
| `REGEXP_LIKE(metin, desen)` | Uyuyor mu? `WHERE` ve `CASE` içinde kullanılır |
| `REGEXP_SUBSTR(metin, desen)` | Uyan parçayı verir |
| `REGEXP_REPLACE(metin, desen, yeni)` | Uyan parçaları değiştirir |
| `REGEXP_COUNT(metin, desen)` | Kaç tane uyan var? |
| `REGEXP_INSTR(metin, desen)` | Uyan parça kaçıncı karakterde başlıyor? |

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

Müşteri bir mesajda birkaç takip numarası yazmış. Dördüncü sayı "kaçıncı uyan parça" demek:

```sql
WITH mesaj AS (
  SELECT 'Merhaba, LK2600418 ile LK2600455 nerede? Bir de lk2600492 gelmedi.' AS metin
  FROM   dual
)
SELECT LEVEL AS sira,
       UPPER(REGEXP_SUBSTR(metin, 'LK\d{7}', 1, LEVEL, 'i')) AS takip_no
FROM   mesaj
CONNECT BY LEVEL <= REGEXP_COUNT(metin, 'LK\d{7}', 1, 'i');
```

- `1` aramaya 1. karakterden başla demek.
- `LEVEL` kaçıncı parça. [[20]]. bölümdeki satır üretme numarası burada işe yaradı.
- `'i'` büyük küçük harfe bakma demek.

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
> Desen aramak, düz karşılaştırmadan çok daha fazla iş ister ve normal index'i kullanamaz. `LIKE 'LK26%'` yetiyorsa `REGEXP_LIKE(takip_no, '^LK26')` yazma. Milyonlarca satırda fark saniyelerdir.

## [A-Z] hangi harfleri tutar?

Bağlantının dil ayarına göre değişir. Türkçe Windows'ta çalışan DBeaver'da `[A-Z]` Ç'yi, İ'yi, hatta küçük harfleri de tutar, çünkü aralığa alfabe sırasıyla bakılır. İngilizce ayarlı bir bilgisayarda ya da sunucudaki bir işte aynı desen yalnızca 26 büyük harfi tutar. `COLLATE` ile iki ayarı yan yana deneyelim:

```sql
WITH harfler (h) AS (
  SELECT 'A' FROM dual UNION ALL SELECT 'Ç' FROM dual UNION ALL SELECT 'İ' FROM dual UNION ALL
  SELECT 'c' FROM dual UNION ALL SELECT '7' FROM dual
)
SELECT h AS harf,
       CASE WHEN REGEXP_LIKE(h COLLATE BINARY,  '^[A-Z]$') THEN 'tutar' END  AS ingilizce_ayar,
       CASE WHEN REGEXP_LIKE(h COLLATE TURKISH, '^[A-Z]$') THEN 'tutar' END  AS turkce_ayar,
       CASE WHEN REGEXP_LIKE(h, '^[[:upper:]]$')           THEN 'tutar' END  AS upper_yazinca
FROM   harfler;
```

Harf ararken aralık yerine sınıf adı yaz: `[[:alpha:]]` harf, `[[:upper:]]` büyük harf, `[[:lower:]]` küçük harf demek. Türkçe harfleri de tanırlar ve her bilgisayarda aynı sonucu verirler. `[0-9]` için bir sorun yok.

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
yanlis: `0` ile başlayanları yakalamışsın ama `+90` ile yazılanlar eksik.
SELECT ad, telefon FROM musteri WHERE REGEXP_LIKE(telefon, '^0?5')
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
ipucu: Uzun yol: `REGEXP_SUBSTR(metin, 'LK\d{7}', 1, LEVEL)` ile `CONNECT BY LEVEL <= 3`. Kısa yol: `INSTR(metin, takip_no) > 0`.
cozum:
SELECT g.takip_no, g.durum
FROM  (SELECT REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}', 1, LEVEL) AS no
       FROM   dual
       CONNECT BY LEVEL <= 3) t
JOIN   gonderi g ON g.takip_no = t.no;
yanlis: Yalnızca ilk numara bulunmuş. Dördüncü değere `LEVEL` yaz.
SELECT takip_no, durum FROM gonderi WHERE takip_no = REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}')
dogru: INSTR ile kısa yol.
SELECT takip_no, durum FROM gonderi WHERE INSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', takip_no) > 0
```
