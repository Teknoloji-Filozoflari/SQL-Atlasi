---
no: 2
ad: SELECT: hangi sütunlar?
kisim: 1
ozet: Sütun seçmek, ad vermek, hesap yapmak, metin birleştirmek ve tekrarları atmak.
---
`FROM` tabloyu getirir, `WHERE` satırları eler, `SELECT` ise **ekranda ne göreceğine** karar verir. `SELECT` satırına yazdığın her şey sonuçta bir sütun olur. Bu bir tablo sütunu olabilir, bir hesap olabilir, sabit bir yazı bile olabilir.

```sahne Kuryelerin aylık toplam kazancı
SELECT ad + ' ' + soyad AS kurye,
       maas,
       maas + prim        AS toplam
FROM   calisan
WHERE  gorev = 'Kurye'
=== Tablo ve süzgeç
isik: FROM   calisan || WHERE  gorev = 'Kurye'
Önce satırlar belli olur. On kurye var, tablonun bütün sütunları elimizde.
--- calisan (kuryeler, sütunların bir kısmı)
SELECT calisan_id AS "_k", calisan_id, ad, soyad, sube_id, maas, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== İki sütundan bir sütun
isik: ad + ' ' + soyad AS kurye
`+` metinlerin arasına gelince onları uç uca ekler. Ad, bir boşluk, soyad. `AS kurye` yeni sütuna ad verir.
--- Kurulan sonuç
SELECT calisan_id AS "_k", ad + ' ' + soyad AS kurye FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== Olduğu gibi
isik: maas,
`maas` tablodaki gibi gelir.
--- Kurulan sonuç
SELECT calisan_id AS "_k", ad + ' ' + soyad AS kurye, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== Her satırda bir hesap
isik: maas + prim        AS toplam
Hesap her satır için ayrı yapılır. Primi boş olan iki kuryenin toplamı da **boş** çıktı: bilinmeyen bir şeyle toplama yapılınca sonuç bilinmez. Bunu [[4]]. bölümde çözeceğiz.
--- Sonuç
SELECT calisan_id AS "_k", CASE WHEN prim IS NULL THEN 'isik' END AS "_t", ad + ' ' + soyad AS kurye, maas, maas + prim AS toplam FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
```

## Yıldız ne zaman kullanılır?

`SELECT *` bütün sütunları getirir. Tabloyu tanırken çok işe yarar. Kalıcı bir sorguda ise sütunları tek tek yaz: tabloya yarın yeni bir sütun eklenirse sorgunun sonucu da değişir, hem de gereksiz veri taşırsın.

```sql satir=3
SELECT *
FROM   sube;
```

Yıldızın yanına başka bir sütun eklemek istersen önüne tablonun kısa adını koy:

```sql satir=3
SELECT s.*, s.ad + ' / ' + s.sehir AS tam_ad
FROM   sube s;
```

`sube s` yazınca tabloya kısa bir ad vermiş olursun. `sube AS s` de aynı şeydir. SQL Server `SELECT *, ad ...` yazımını da kabul eder. Tablo adıyla yazılan `s.*` ise her veritabanında çalışır ve birden çok tablo varken hangisinin sütunlarını istediğini de söyler.

## Sütuna ad vermek

`AS toplam` yazmazsan SQL Server hesaba ad vermez, sütunun başı boş kalır. Birkaç kural:

| Yazım | Ekranda |
|---|---|
| `maas + prim` | adsız |
| `maas + prim AS toplam` | `toplam` |
| `maas + prim toplam` | `toplam` (`AS` yazmasan da olur, ama yaz) |
| `maas + prim AS [Aylık toplam]` | `Aylık toplam` (boşluk varsa köşeli parantez) |
| `toplam = maas + prim` | `toplam` (yalnızca SQL Server'da olan yazım, eski sorgularda çok görürsün) |

> [!dikkat] Tek tırnak ile çift tırnak
> Tek tırnak **veri** içindir: `'Kurye'`. Çift tırnak, köşeli parantez gibi, **ad** içindir: `"Aylık toplam"`. İkisini karıştırmak en sık yapılan hatalardan biridir.

Unuttuğun bir virgül de takma ada dönüşür ve hata bile vermez:

```sql satir=3 ad="Virgül unutulmuş"
SELECT ad soyad, gorev
FROM   calisan;
```

Burada `soyad` sütunu gelmedi. SQL Server `ad` sütununu gösterip başına `soyad` yazdı.

## Hesap yapmak

Dört işlem bildiğin gibi: `+ - * /`. Çarpma ve bölme önce yapılır, emin değilsen parantez koy.

```sql satir=5
SELECT gonderi_id,
       ucret,
       ucret * 0.20             AS kdv,
       ucret + ucret * 0.20     AS kdvli,
       ROUND(ucret / desi, 2)   AS desi_basi
FROM   gonderi;
```

`ROUND(x, 2)` sayıyı iki basamağa yuvarlar, ama ekranda sondaki sıfırları bırakır: `17.140000` gibi. Yalnızca iki basamak görünsün istersen türünü değiştir: `CAST(ucret / desi AS decimal(10,2))`. O da yuvarlar.

Sıfıra bölmek hatadır:

```sql hata
SELECT 10 / 0 AS sonuc;
```

Gördüğün gibi tabloya ihtiyacın olmayan hesaplarda `FROM` hiç yazılmaz. SQL Server'da hesap makinesi gibi yalnızca `SELECT` yeter.

### Tam sayı bölmesi

İki **tam sayıyı** bölersen sonuç da tam sayı olur, küsurat atılır:

```sql
SELECT 10 / 4       AS tam,
       10 / 4.0     AS kusuratli,
       1 / 2        AS yarim_mi;
```

Taraflardan biri küsuratlı sayıysa sonuç da küsuratlıdır. `ucret / desi` bu yüzden doğru çıktı: `ucret` küsuratlı (`decimal`), `desi` tam sayı (`int`). İki tam sayı sütununu bölerken birini çevir: `CAST(desi AS decimal(10,2)) / 35`. `CAST(x AS tür)` "şu türe çevir" demektir.

```sql satir=4
SELECT gonderi_id, desi,
       desi / 35                       AS yanlis,
       ROUND(CAST(desi AS decimal(10,2)) / 35, 2)    AS dogru
FROM   gonderi
ORDER  BY gonderi_id;
```

> [!dikkat] Yüzde hesabı hep 0 çıkıyorsa
> `COUNT(...) / COUNT(*)` iki tam sayının bölümüdür ve neredeyse her zaman 0 verir. Önce 100.0 ile çarp: `100.0 * COUNT(...) / COUNT(*)`.

## Metin birleştirmenin öbür yolu: CONCAT

`+` iki tarafa da bakar: ikisi de metinse birleştirir, biri sayıysa **toplamaya** kalkar. `'S' + 4` bu yüzden hata verir:

```sql hata
SELECT 'S' + 4 AS kod;
```

`CONCAT` her değeri önce metne çevirir, böyle bir derdi yoktur:

```sql
SELECT CONCAT('S', 4) AS kod, 'S' + CAST(4 AS nvarchar(10)) AS ayni_is;
```

Standart SQL'deki `||` işareti SQL Server'a 2025 sürümüyle geldi, eskisinde çalışmaz.

## Tekrarları atmak: DISTINCT

"Hangi şehirlerde müşterimiz var?" diye sorunca aynı şehri dört kere görmek istemezsin.

```sql
SELECT DISTINCT sehir
FROM   musteri;
```

`DISTINCT` **bütün satıra** bakar, yanındaki tek sütuna değil. İki sütun yazarsan ikisi birden aynı olan satırlar teke iner:

```sql
SELECT DISTINCT sehir, tip
FROM   musteri
ORDER  BY sehir, tip;
```

```tahmin
`gonderi` tablosunda 60 kargo ve 3 farklı hizmet var. Bu sorgu kaç satır getirir?
~~~
SELECT DISTINCT gonderi_id, hizmet
FROM   gonderi
~~~
- 3
* 60
- 63
kanit: SELECT COUNT(*) FROM (SELECT DISTINCT gonderi_id, hizmet FROM gonderi) t
> `gonderi_id` her satırda farklı. Satırın tamamına bakıldığı için hiçbir satır diğerinin aynısı değil, 60 satır da kalır.
```

> [!is] DISTINCT bir yara bandı olabilir
> İş yerinde uzun bir sorgunun başında `DISTINCT` görürsen sor: "Neden tekrar vardı?" Çoğu zaman sebep, bir `JOIN`'in satırları çoğaltmasıdır ve `DISTINCT` sadece belirtiyi gizler. [[11]]. bölümde bunun nasıl olduğunu görebilirsin.

```alistirma 2.1 Şube tabelaları
Şubelerin adını ve şehrini tek sütunda, `Kadıköy (İstanbul)` biçiminde getir. Sütunun adı `tabela` olsun.
ipucu: Metinler `+` ile birleşir. Boşluk ve parantezler de tırnak içinde birer metindir.
ipucu: `ad + ' (' + sehir + ')'`
cozum:
SELECT ad + ' (' + sehir + ')' AS tabela
FROM   sube;
yanlis: Adla parantez arasında bir boşluk olmalı.
SELECT ad + '(' + sehir + ')' AS tabela FROM sube
```

```alistirma 2.2 Zam hesabı
Kuryelerin `ad`, `soyad`, `maas` değerlerini ve yüzde 12 zamlı maaşını getir. Yeni sütunun adı `yeni_maas` olsun.
ipucu: Yüzde 12 zam, 1.12 ile çarpmak demektir. Sayılarda virgül değil nokta kullanılır.
cozum:
SELECT ad, soyad, maas, maas * 1.12 AS yeni_maas
FROM   calisan
WHERE  gorev = 'Kurye';
yanlis: Bu sadece zam tutarı. Yeni maaş için eskisini de eklemen gerekir.
SELECT ad, soyad, maas, maas * 0.12 AS yeni_maas FROM calisan WHERE gorev = 'Kurye'
yanlis: Bütün çalışanlar gelmiş, soru sadece kuryeleri istiyor.
SELECT ad, soyad, maas, maas * 1.12 AS yeni_maas FROM calisan
dogru: Zammı ayrıca eklemek de olur.
SELECT ad, soyad, maas, maas + maas * 12 / 100 AS yeni_maas FROM calisan WHERE gorev = 'Kurye'
```

```alistirma 2.3 Hangi yollar kullanılıyor?
Kargoların gittiği **farklı** çıkış ve varış şubesi çiftlerini getir: `cikis_sube_id`, `varis_sube_id`.
ipucu: `DISTINCT` bir kere, `SELECT`'in hemen ardına yazılır.
cozum:
SELECT DISTINCT cikis_sube_id, varis_sube_id
FROM   gonderi;
yanlis: Aynı yol birden çok kere gelmiş.
SELECT cikis_sube_id, varis_sube_id FROM gonderi
```

```alistirma 2.4 Kilo başına ücret
Desisi 30'dan büyük kargoların `gonderi_id` değerini ve kilogram başına ücretini (`ucret / agirlik`), iki basamağa yuvarlayıp `kilo_basi` adıyla getir.
ipucu: Önce bölmeyi yaz, sonra sonucu `ROUND` ile yuvarla. `ROUND`'un ikinci değeri basamak sayısı.
ipucu: `ROUND(ucret / agirlik, 2)`
cozum:
SELECT gonderi_id, ROUND(ucret / agirlik, 2) AS kilo_basi
FROM   gonderi
WHERE  desi > 30;
ek:
gonderi desi=31 agirlik=7 ucret=340
yanlis: Yuvarlama yok. İki basamak için `ROUND(..., 2)` yaz.
SELECT gonderi_id, ucret / agirlik AS kilo_basi FROM gonderi WHERE desi > 30
yanlis: Ücreti desiye bölmüşsün, soru ağırlığı istiyor.
SELECT gonderi_id, ROUND(ucret / desi, 2) AS kilo_basi FROM gonderi WHERE desi > 30
yanlis: Desisi tam 30 olanlar da gelmiş. "30'dan büyük" 30'u içermez, `>` yaz.
SELECT gonderi_id, ROUND(ucret / agirlik, 2) AS kilo_basi FROM gonderi WHERE desi >= 30
```

```alistirma 2.5 Kolinin ne kadarı?
Kargoların `gonderi_id`, `desi` değerlerini ve 35 desilik bir kolinin ne kadarını doldurduklarını `koli_orani` adıyla getir. Oran küsuratlı olsun, iki basamağa yuvarla: 12 desilik kargo `0.34`.
ipucu: `desi` de 35 de tam sayı. İki tam sayının bölümü tam sayı olur.
ipucu: `ROUND(desi / 35.0, 2)`
cozum:
SELECT gonderi_id, desi, ROUND(desi / 35.0, 2) AS koli_orani
FROM   gonderi;
yanlis: Oranların hepsi tam sayı çıkmış. İki tam sayıyı bölünce SQL Server küsuratı atar, taraflardan birini küsuratlı yaz: `35.0`.
SELECT gonderi_id, desi, ROUND(desi / 35, 2) AS koli_orani FROM gonderi
yanlis: Yuvarlama yok. İki basamak için `ROUND(..., 2)` yaz.
SELECT gonderi_id, desi, desi / 35.0 AS koli_orani FROM gonderi
dogru: Sütunu `decimal` türüne çevirmek de olur.
SELECT gonderi_id, desi, ROUND(CAST(desi AS decimal(10,2)) / 35, 2) AS koli_orani FROM gonderi
```
