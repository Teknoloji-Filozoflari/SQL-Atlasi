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
         REGEXP_REPLACE(telefon, '[^0-9]', '', 'g'),
         '^(90|0)', '') AS temiz
FROM   musteri
WHERE  musteri_id <= 7
=== Elimizdeki
isik: telefon
Boşluk, parantez, tire, artı, başta 0 ya da 90. Aynı telefonu ararken hiçbiri birbirini bulmaz.
--- musteri
SELECT musteri_id AS "_k", ad, telefon FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
=== Rakam olmayan her şey gider
isik: REGEXP_REPLACE(telefon, '[^0-9]', '', 'g')
`[0-9]` "bir rakam", başındaki `^` köşeli parantezin içindeyse "**değil**" demektir. Rakam olmayan her karakter, boş metinle değiştirildi. Sondaki `'g'` "**hepsini**" demek (global).
--- musteri
SELECT musteri_id AS "_k", ad, telefon, REGEXP_REPLACE(telefon, '[^0-9]', '', 'g') AS rakamlar FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
=== Baştaki 90 ya da 0 gider
isik: '^(90|0)', ''
Parantezin dışındaki `^` "metnin **başı**" demek. `(90|0)` "ya 90 ya 0". Ortadaki sıfırlara dokunulmaz.
--- musteri
SELECT musteri_id AS "_k", 'tut' AS "_t", ad, telefon, REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', '', 'g'), '^(90|0)', '') AS temiz FROM musteri WHERE musteri_id <= 7 ORDER BY musteri_id
```

> [!dikkat] 'g' yazmazsan yalnızca ilki değişir
> PostgreSQL'de `REGEXP_REPLACE` bayrak verilmezse metindeki **ilk** uyan parçayı değiştirir. Oracle'da ise hepsini değiştirir. Oracle'dan taşınan bir sorguda en kolay kaçan fark budur, çünkü hata vermez.

## Beş fonksiyon

| Fonksiyon | Ne yapar? |
|---|---|
| `REGEXP_LIKE(metin, desen)` | Uyuyor mu? `WHERE` ve `CASE` içinde kullanılır |
| `REGEXP_SUBSTR(metin, desen)` | Uyan parçayı verir |
| `REGEXP_REPLACE(metin, desen, yeni, 'g')` | Uyan parçaları değiştirir, `'g'` yoksa yalnızca ilkini |
| `REGEXP_COUNT(metin, desen)` | Kaç tane uyan var? |
| `REGEXP_INSTR(metin, desen)` | Uyan parça kaçıncı karakterde başlıyor? |

`REGEXP_LIKE` yerine kısa işaretlerini de çok göreceksin: `ad ~ 'desen'` uyuyor, `ad !~ 'desen'` uymuyor, `ad ~* 'desen'` büyük küçük harfe bakmadan uyuyor. {15+} Tablodaki `LIKE`, `SUBSTR`, `COUNT` ve `INSTR` adlı olanlar 15. sürümde geldi. Daha eskide `~` ve aşağıdaki `REGEXP_MATCHES` kullanılır.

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
SELECT m.sira, UPPER(m.parca[1]) AS takip_no
FROM   REGEXP_MATCHES('Merhaba, LK2600418 ile LK2600455 nerede? Bir de lk2600492 gelmedi.',
                      'LK\d{7}', 'gi')
       WITH ORDINALITY AS m (parca, sira);
```

- `'gi'` iki bayrak: `g` hepsini bul, `i` büyük küçük harfe bakma. `g` olmazsa yalnızca ilk numara gelir.
- Sonuç bir dizi olarak gelir, `parca[1]` ilk elemanı alır.
- `WITH ORDINALITY`, `FROM`'daki bir fonksiyonun satırlarına sıra numarası ekler.

Tek bir parça yetiyorsa `REGEXP_SUBSTR(metin, 'LK\d{7}', 1, 2, 'i')` ikinci uyanı verir. Virgülle ayrılmış bir listeyi satırlara bölmek için de `REGEXP_SPLIT_TO_TABLE(metin, ',\s*')` var.

Sonucu `gonderi` ile birleştirirsen, müşterinin mesajından kargoların durumunu bulmuş olursun.

## Yakalanan parçaları kullanmak

Parantez içine aldığın her parça numaralanır. Yeni metinde `\1`, `\2` diye çağırırsın:

```sql
SELECT ad,
       REGEXP_REPLACE(
         REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', '', 'g'), '^(90|0)', ''),
         '(\d{3})(\d{3})(\d{2})(\d{2})', '0 (\1) \2 \3 \4') AS duzgun
FROM   musteri
WHERE  musteri_id <= 4
ORDER  BY musteri_id;
```

> [!dikkat] Regex yavaştır
> Desen aramak, düz karşılaştırmadan çok daha fazla iş ister ve çoğu zaman index'i kullanamaz. `LIKE 'LK26%'` yetiyorsa `REGEXP_LIKE(takip_no, '^LK26')` yazma. Milyonlarca satırda fark saniyelerdir.

## [A-Z] hangi harfleri tutar?

Yalnızca 26 İngilizce harfi. Ç, Ğ, İ, Ö, Ş, Ü aralığın dışında kalır, dil ayarı da bunu değiştirmez. Oracle'da ise sonuç bağlantının diline göre değişir ([[oracle:21]]).

```sql
SELECT h                                               AS harf,
       CASE WHEN h ~ '^[A-Z]$'         THEN 'tutar' END  AS aralikla,
       CASE WHEN h ~ '^[[:upper:]]$'   THEN 'tutar' END  AS upper_yazinca,
       CASE WHEN h COLLATE "C" ~ '^[[:upper:]]$' THEN 'tutar' END AS c_ayarinda
FROM  (VALUES ('A'), ('Ç'), ('İ'), ('c'), ('7')) AS harfler (h);
```

Harf ararken aralık yerine sınıf adı yaz: `[[:alpha:]]` harf, `[[:upper:]]` büyük harf, `[[:lower:]]` küçük harf demek. Atlas veritabanı Türkçe kurulduğu için bunlar Ç'yi ve İ'yi tanır. Son sütun uyarı olsun: `C` ayarıyla kurulmuş bir veritabanında onlar da yalnızca İngilizce harfleri bilir. `[0-9]` için bir sorun yok.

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
ipucu: `REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', '', 'g'), '^(90|0)', '')`, ardından `LIKE '5%'`.
cozum:
SELECT ad, telefon
FROM   musteri
WHERE  REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', '', 'g'), '^(90|0)', '') LIKE '5%';
ek:
musteri ad='Parantezli' telefon='+90 (555) 000 00 00'
musteri ad='Sabit hat' telefon='0312 555 00 00'
musteri ad='Bitişik' telefon='905420000000'
yanlis: Başında 0 ya da +90 olanları kaçırmışsın. Önce temizle.
SELECT ad, telefon FROM musteri WHERE telefon LIKE '5%'
yanlis: İçinde 5 geçen bütün numaralar gelmiş, sabit hatlar da var. Desenin **başa** bağlı olmalı.
SELECT ad, telefon FROM musteri WHERE REGEXP_LIKE(telefon, '5')
yanlis: `+90` ile yazılanlar eksik. Temizlerken `'g'` bayrağını unuttuysan yalnızca ilk artı ya da boşluk silinmiştir.
SELECT ad, telefon FROM musteri WHERE REGEXP_REPLACE(REGEXP_REPLACE(telefon, '[^0-9]', ''), '^(90|0)', '') LIKE '5%'
yanlis: `+90` ile yazılanlar eksik. Temizlerken `'g'` bayrağını unuttuysan yalnızca ilk artı ya da boşluk silinmiştir.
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
ipucu: Uzun yol: `REGEXP_MATCHES(metin, 'LK\d{7}', 'g') AS m (parca)`, sonra `m.parca[1]`. Kısa yol: `STRPOS(metin, takip_no) > 0`.
cozum:
SELECT g.takip_no, g.durum
FROM   REGEXP_MATCHES('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}', 'g') AS m (parca)
JOIN   gonderi g ON g.takip_no = m.parca[1];
yanlis: Yalnızca ilk numara bulunmuş. Hepsi için `REGEXP_MATCHES`'e `'g'` bayrağını ver.
SELECT takip_no, durum FROM gonderi WHERE takip_no = REGEXP_SUBSTR('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', 'LK\d{7}')
dogru: STRPOS ile kısa yol.
SELECT takip_no, durum FROM gonderi WHERE STRPOS('LK2600418, LK2600455 ve LK2600492 nerede kaldı?', takip_no) > 0
```
