---
no: 64
ad: MODEL: satırlar arasında formül
kisim: 10
ozet: Sorgunun sonucunu bir hesap tablosu gibi düşünmek. Olmayan satırı formülle üretmek, bir satırı başka satırlara bakarak hesaplamak.
---
Bir hesap tablosunda "Nisan = Mart × 1,1" yazmak çok kolaydır: hücreye gidersin, formülü yazarsın. SQL'de zordur. Çünkü Nisan satırı **yok**. `SELECT` var olan satırları süzer, gruplar, birleştirir ama kendiliğinden yeni satır yazmaz.

`MODEL`, sorgunun sonucunu hücrelere bölüp üzerine formül yazmanı sağlar. Sık göreceğin bir şey değil. Bütçe, tahmin ve prim raporlarında karşına çıkar, çıktığında da okuması yabancı gelir. Bu bölümün amacı okuyabilmen, gerçekten gerektiğinde de yazabilmen.

Elimizdeki veri üç aylık gelir:

```sql ad="Aylık gelir"
SELECT EXTRACT(MONTH FROM kabul_tarihi) AS ay,
       SUM(ucret)                       AS gelir
FROM   gonderi
GROUP  BY EXTRACT(MONTH FROM kabul_tarihi)
ORDER  BY ay;
```

## Olmayan satırı yazmak

Nisan için "Marttan yüzde 10 fazla" diyelim:

```sql ad="İlk MODEL sorgusu"
SELECT ay, gelir
FROM   (SELECT EXTRACT(MONTH FROM kabul_tarihi) AS ay,
               SUM(ucret)                       AS gelir
        FROM   gonderi
        GROUP  BY EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  DIMENSION BY (ay)
  MEASURES (gelir)
  RULES (
    gelir[4] = gelir[3] * 1.1
  )
ORDER  BY ay;
```

Sonuçta dördüncü satır var, `gonderi` tablosunda ise Nisan'a ait tek kargo bile yok. Tabloya bir şey yazılmadı, satır yalnızca bu sonuçta duruyor.

Üç parçayı hesap tablosuna benzeterek oku:

| Parça | Hesap tablosunda | Burada |
|---|---|---|
| `DIMENSION BY (ay)` | Satırın adı | Hücreyi neyle bulacağım? |
| `MEASURES (gelir)` | Hücrenin içindeki değer | Neyi hesaplayacağım? |
| `RULES (...)` | Formüller | `gelir[4]` "ay değeri 4 olan satırın geliri" demek |

```cizim Köşeli parantez satırı adresler
boyut: 900 250
kutu: a 30 90 150 k1 | ay = 1 | gelir[1]
kutu: b 210 90 150 k1 | ay = 2 | gelir[2]
kutu: c 390 90 150 k1 | ay = 3 | gelir[3]
kutu: d 700 90 170 k2 | ay = 4 | gelir[4]
ok: c d | × 1,1
yazi: 30 40 | Tabloda olan satırlar
yazi: 700 40 | Formülün yazdığı satır
```

Köşeli parantezin içi **sıra numarası değildir**, boyutun değeridir. `gelir[3]` üçüncü satır değil, `ay = 3` olan satır. O yüzden boyut değerleri bir satırı tek başına göstermek zorunda. Göstermezse:

```sql hata ad="Aynı hizmetten onlarca satır var"
SELECT hizmet, ucret
FROM   gonderi
MODEL
  DIMENSION BY (hizmet)
  MEASURES (ucret)
  RULES (ucret['HIZLI'] = 0);
```

"HIZLI satırının ücreti" deyince hangi satır? Oracle bilemez. İçeride `GROUP BY` yapmamızın sebebi bu.

## Her hizmet için ayrı ayrı

Pencere fonksiyonlarındaki `PARTITION BY` burada da var ve aynı işi görüyor: her parça ayrı bir hesap tablosu olur, formüller hepsinde ayrı çalışır.

```sql ad="Nisan = son iki ayın ortalaması, hizmet hizmet"
SELECT hizmet, ay, gelir
FROM   (SELECT hizmet,
               EXTRACT(MONTH FROM kabul_tarihi) AS ay,
               SUM(ucret)                       AS gelir
        FROM   gonderi
        GROUP  BY hizmet, EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  PARTITION BY (hizmet)
  DIMENSION BY (ay)
  MEASURES (gelir)
  RULES (
    gelir[4] = ROUND((gelir[2] + gelir[3]) / 2)
  )
ORDER  BY hizmet, ay;
```

AYNI_GUN hizmetinin Nisan'ı boş kaldı. Şubatta hiç aynı gün kargosu yok, yani `gelir[2]` diye bir hücre yok. Olmayan hücre `NULL` verir, `NULL` ile toplama da `NULL` ([[4]]. bölüm).

Olmayan hücreyi sıfır saymak istiyorsan `IGNORE NAV` de (NAV, "olmayan değer" demek):

```sql ad="Olmayan hücre sıfır sayılsın"
SELECT hizmet, ay, gelir
FROM   (SELECT hizmet,
               EXTRACT(MONTH FROM kabul_tarihi) AS ay,
               SUM(ucret)                       AS gelir
        FROM   gonderi
        GROUP  BY hizmet, EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  RETURN UPDATED ROWS
  PARTITION BY (hizmet)
  DIMENSION BY (ay)
  MEASURES (gelir)
  IGNORE NAV
  RULES (
    gelir[4] = ROUND((gelir[2] + gelir[3]) / 2)
  )
ORDER  BY hizmet, ay;
```

`RETURN UPDATED ROWS` da yeni: yalnızca formüllerin yazdığı satırları verir.

> [!dikkat] Sıfır saymak bir karardır
> Şubatta hiç kargo olmaması gerçekten sıfır gelir demek. Ama eksik olan şey bir **sıcaklık ölçümü** olsaydı, sıfır saymak yanlış olurdu. `IGNORE NAV`'ı hata vermesin diye ekleme, anlamı doğruysa ekle.

## Tek formülle çok hücre

Her ay için ayrı satır yazmak zorunda değilsin. `CV()`, formülün o anda yazdığı hücrenin boyut değeri. "Current value" sözünün kısası.

```sql ad="Nisan, mayıs, haziran: her ay bir öncekinin yüzde 10 fazlası"
SELECT ay, ROUND(gelir) AS gelir
FROM   (SELECT EXTRACT(MONTH FROM kabul_tarihi) AS ay,
               SUM(ucret)                       AS gelir
        FROM   gonderi
        GROUP  BY EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  DIMENSION BY (ay)
  MEASURES (gelir)
  RULES (
    gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = gelir[CV() - 1] * 1.1
  )
ORDER  BY ay;
```

Mayıs hesaplanırken `CV()` 5'tir, `gelir[CV() - 1]` de Nisan. Nisan'ın kendisi bir satır önce **aynı formülün** yazdığı değer. Pencere fonksiyonu `LAG` bunu yapamaz, çünkü `LAG` yalnızca var olan satırın değerini görür, az önce hesaplananı görmez.

```tahmin
Yukarıdaki sorguda formül `gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = gelir[3] * 1.1` olsaydı Haziran kaç olurdu?
- Nisanın 1,21 katı
* Nisanla aynı, çünkü hepsi Marta bakıyor
- Boş, çünkü Mayıs yok
> `gelir[3]` sabit bir adres. `CV()` kullanmayınca üç ay da aynı hücreye bakar ve üçü de Mart × 1,1 olur.
```

## Birden çok boyut ve toplam satırı

Boyut birden çok olabilir. Şehir ve ay ile adreslenen bir tabloya "Toplam" satırlarını yazalım:

```sql ad="Şehir şehir, altına toplam"
SELECT sehir, ay, gelir
FROM   (SELECT s.sehir,
               EXTRACT(MONTH FROM g.kabul_tarihi) AS ay,
               SUM(g.ucret)                       AS gelir
        FROM   gonderi g
        JOIN   sube    s ON s.sube_id = g.cikis_sube_id
        WHERE  s.sehir IN ('Ankara', 'İzmir')
        GROUP  BY s.sehir, EXTRACT(MONTH FROM g.kabul_tarihi))
MODEL
  DIMENSION BY (sehir, ay)
  MEASURES (gelir)
  RULES (
    gelir['Toplam', FOR ay FROM 1 TO 3 INCREMENT 1] = SUM(gelir)[ANY, CV(ay)]
  )
ORDER  BY ay, CASE sehir WHEN 'Toplam' THEN 2 ELSE 1 END, sehir;
```

`SUM(gelir)[ANY, CV(ay)]` "bütün şehirler, bu ay" demek. `ANY` her değeri kabul eder.

> [!is] Bunu ROLLUP da yapardı
> Alt toplam için `ROLLUP` ([[19]]. bölüm) hem daha kısa hem daha hızlı. `MODEL`'i toplam için değil, toplamın üstüne **başka formül** yazacaksan kullan.

## Formüllerin sırası

Bir fatura düşün: ara toplam kalemlerden, KDV ara toplamdan, genel toplam ikisinden çıkıyor. Formülleri ters sırayla yazarsak:

```sql ad="Yazıldığı sırayla çalışır"
SELECT kalem, tutar
FROM   (SELECT 'navlun' AS kalem, 1000 AS tutar FROM dual
        UNION ALL
        SELECT 'sigorta', 50 FROM dual)
MODEL
  DIMENSION BY (kalem)
  MEASURES (tutar)
  RULES (
    tutar['toplam'] = tutar['ara'] + tutar['kdv'],
    tutar['kdv']    = tutar['ara'] * 0.2,
    tutar['ara']    = tutar['navlun'] + tutar['sigorta']
  );
```

Toplam hesaplanırken ara toplam henüz yazılmamıştı. Hesap tablosu programı bunu kendisi çözer, `MODEL` ise istersen çözer:

```sql ad="AUTOMATIC ORDER: kim kime bağlıysa ona göre"
SELECT kalem, tutar
FROM   (SELECT 'navlun' AS kalem, 1000 AS tutar FROM dual
        UNION ALL
        SELECT 'sigorta', 50 FROM dual)
MODEL
  DIMENSION BY (kalem)
  MEASURES (tutar)
  RULES AUTOMATIC ORDER (
    tutar['toplam'] = tutar['ara'] + tutar['kdv'],
    tutar['kdv']    = tutar['ara'] * 0.2,
    tutar['ara']    = tutar['navlun'] + tutar['sigorta']
  );
```

## Bitene kadar tekrarla: ITERATE

12.000 liralık borç, aylık yüzde 3 faiz, her ay 2.500 lira ödeme. Kaç ayda biter? Kaç satır çıkacağını baştan bilmiyoruz:

```sql ad="Borç bitene kadar"
SELECT ay, faiz, kalan
FROM   dual
MODEL
  DIMENSION BY (0 AS ay)
  MEASURES (0 AS faiz, 12000 AS kalan)
  RULES ITERATE (60) UNTIL (kalan[ITERATION_NUMBER + 1] = 0) (
    faiz[ITERATION_NUMBER + 1]  = ROUND(kalan[ITERATION_NUMBER] * 0.03, 2),
    kalan[ITERATION_NUMBER + 1] = GREATEST(kalan[ITERATION_NUMBER] + faiz[ITERATION_NUMBER + 1] - 2500, 0)
  )
ORDER  BY ay;
```

`ITERATION_NUMBER` sıfırdan başlar. `ITERATE (60)` üst sınırdır: ödeme faizi karşılamıyorsa borç hiç bitmez, sorgu da bitmezdi.

Aynı hesap kendini çağıran `WITH` ile ([[14]]. bölüm):

```sql ad="Aynı sonuç, WITH ile"
WITH odeme_plani (ay, faiz, kalan) AS (
  SELECT 0, 0, 12000 FROM dual
  UNION ALL
  SELECT ay + 1,
         ROUND(kalan * 0.03, 2),
         GREATEST(kalan + ROUND(kalan * 0.03, 2) - 2500, 0)
  FROM   odeme_plani
  WHERE  kalan > 0
)
SELECT ay, faiz, kalan
FROM   odeme_plani
ORDER  BY ay;
```

İkisinden birini seçeceksen `WITH`'i seç. Daha çok kişi okuyabilir, başka veritabanlarında da çalışır.

## Ne zaman MODEL?

| İstediğin | Kullan |
|---|---|
| Önceki satır, birikimli toplam, hareketli ortalama | Pencere fonksiyonu ([[17]] ve [[18]]) |
| Alt toplam, genel toplam | `ROLLUP`, `CUBE` ([[19]]. bölüm) |
| Boş günleri doldurmak | Takvim üretip `LEFT JOIN` ([[14]]. bölüm) |
| Bir sonuçtan sonrakini üretmek | Kendini çağıran `WITH` |
| Birbirine bağlı çok sayıda formül, olmayan satırlar, senaryo hesabı | `MODEL` |

> [!is] İş yerinde
> `MODEL`'li bir sorguyla karşılaşırsan önce en içteki `SELECT`'i tek başına çalıştır, sonra kuralları teker teker sil ve sonucun nasıl değiştiğine bak. Sıfırdan yazarken ise tablodaki ilk dört satır yetmiyorsa kullan. Bütün işi `MODEL` ile çözen sorguyu senden sonra gelen açamaz.

## Alıştırmalar

```alistirma 64.1 Nisan hedefi
Aylık gelirin altına, `MODEL` ile dördüncü ayı ekle: Mart gelirinin yüzde 20 fazlası. Sütunlar `ay` ve `gelir`, aya göre sıralı.
sirali: evet
sart: (^|\W)MODEL(\W|$) => Sonuç doğru ama bu soruda MODEL kullanman isteniyor.
ipucu: Önce ay başına geliri veren sorguyu yaz, onu `FROM` içine al. `MODEL` dışarıdaki sorguya eklenir.
ipucu: `DIMENSION BY (ay) MEASURES (gelir) RULES (gelir[4] = gelir[3] * 1.2)`
cozum:
SELECT ay, gelir
FROM   (SELECT EXTRACT(MONTH FROM kabul_tarihi) AS ay, SUM(ucret) AS gelir
        FROM   gonderi
        GROUP  BY EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  DIMENSION BY (ay)
  MEASURES (gelir)
  RULES (gelir[4] = gelir[3] * 1.2)
ORDER  BY ay;
yanlis: `CV()` yazılan hücrenin kendisi, yani 4. Henüz boş olan hücreye bakmış oldun.
SELECT ay, gelir FROM (SELECT EXTRACT(MONTH FROM kabul_tarihi) AS ay, SUM(ucret) AS gelir FROM gonderi GROUP BY EXTRACT(MONTH FROM kabul_tarihi)) MODEL DIMENSION BY (ay) MEASURES (gelir) RULES (gelir[4] = gelir[CV()] * 1.2) ORDER BY ay;
```

```alistirma 64.2 Hizmet hizmet üç ay
Her hizmet için 4, 5 ve 6. ayların gelirini tahmin et: her ay bir önceki ayın yüzde 5 fazlası, tam liraya yuvarlanmış. **Yalnızca tahmin satırları** gelsin. Sütunlar `hizmet`, `ay`, `gelir`. Hizmete, sonra aya göre sırala.
sirali: evet
sart: (^|\W)MODEL(\W|$) => Sonuç doğru ama bu soruda MODEL kullanman isteniyor.
ipucu: Hizmetleri birbirinden ayıran `PARTITION BY`, yalnızca yazılan satırları veren `RETURN UPDATED ROWS`.
ipucu: Tek kural yeter: `gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = ROUND(gelir[CV() - 1] * 1.05)`
cozum:
SELECT hizmet, ay, gelir
FROM   (SELECT hizmet, EXTRACT(MONTH FROM kabul_tarihi) AS ay, SUM(ucret) AS gelir
        FROM   gonderi
        GROUP  BY hizmet, EXTRACT(MONTH FROM kabul_tarihi))
MODEL
  RETURN UPDATED ROWS
  PARTITION BY (hizmet)
  DIMENSION BY (ay)
  MEASURES (gelir)
  RULES (gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = ROUND(gelir[CV() - 1] * 1.05))
ORDER  BY hizmet, ay;
yanlis: Üç ay da Marta bakıyor, o yüzden hepsi aynı çıkmış. Bir önceki ay için `CV() - 1` gerekir.
SELECT hizmet, ay, gelir FROM (SELECT hizmet, EXTRACT(MONTH FROM kabul_tarihi) AS ay, SUM(ucret) AS gelir FROM gonderi GROUP BY hizmet, EXTRACT(MONTH FROM kabul_tarihi)) MODEL RETURN UPDATED ROWS PARTITION BY (hizmet) DIMENSION BY (ay) MEASURES (gelir) RULES (gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = ROUND(gelir[3] * 1.05)) ORDER BY hizmet, ay;
yanlis: Mart'a kadarki satırlar da gelmiş. Soruda yalnızca tahminler isteniyor.
SELECT hizmet, ay, gelir FROM (SELECT hizmet, EXTRACT(MONTH FROM kabul_tarihi) AS ay, SUM(ucret) AS gelir FROM gonderi GROUP BY hizmet, EXTRACT(MONTH FROM kabul_tarihi)) MODEL PARTITION BY (hizmet) DIMENSION BY (ay) MEASURES (gelir) RULES (gelir[FOR ay FROM 4 TO 6 INCREMENT 1] = ROUND(gelir[CV() - 1] * 1.05)) ORDER BY hizmet, ay;
```

```alistirma 64.3 Ödeme planı
Leylek Kargo 9.000 liralık bir borcu aylık yüzde 1,9 faizle, ayda 2.000 lira ödeyerek kapatacak. Ay ay kalan borcu göster. İlk satır `ay = 0`, `kalan = 9000` olsun, son satırda kalan 0 olsun. Her ay önce faiz eklenir (kuruşa yuvarla), sonra ödeme düşülür. Sütunlar `ay`, `kalan`. `MODEL` ya da kendini çağıran `WITH`, hangisi kolayına gelirse.
sirali: evet
ek: yok
ipucu: Bir satır bir öncekinden çıkıyor. `MODEL` için `ITERATE ... UNTIL`, `WITH` için "kalan > 0 olduğu sürece devam et".
ipucu: Yeni kalan: `GREATEST(kalan + ROUND(kalan * 0.019, 2) - 2000, 0)`
cozum:
WITH odeme_plani (ay, kalan) AS (
  SELECT 0, 9000 FROM dual
  UNION ALL
  SELECT ay + 1, GREATEST(kalan + ROUND(kalan * 0.019, 2) - 2000, 0)
  FROM   odeme_plani
  WHERE  kalan > 0
)
SELECT ay, kalan
FROM   odeme_plani
ORDER  BY ay;
dogru: MODEL ile
SELECT ay, kalan FROM dual MODEL DIMENSION BY (0 AS ay) MEASURES (9000 AS kalan) RULES ITERATE (60) UNTIL (kalan[ITERATION_NUMBER + 1] = 0) (kalan[ITERATION_NUMBER + 1] = GREATEST(kalan[ITERATION_NUMBER] + ROUND(kalan[ITERATION_NUMBER] * 0.019, 2) - 2000, 0)) ORDER BY ay;
yanlis: Borç sıfırın altına inmiş. Son ay yalnızca kalan kadar ödenir.
WITH odeme_plani (ay, kalan) AS (SELECT 0, 9000 FROM dual UNION ALL SELECT ay + 1, kalan + ROUND(kalan * 0.019, 2) - 2000 FROM odeme_plani WHERE kalan > 0) SELECT ay, kalan FROM odeme_plani ORDER BY ay;
```

## Özet

- `MODEL`, sonucu hücrelere böler: `DIMENSION BY` adres, `MEASURES` değer, `RULES` formül.
- `gelir[3]` üçüncü satır değil, boyutu 3 olan satırdır. Olmayan hücre `NULL` verir.
- `CV()` o anda yazılan hücrenin boyut değeridir. `gelir[CV() - 1]` bir öncekine bakar.
- Formüller yazıldığı sırayla çalışır, `AUTOMATIC ORDER` bağımlılığa göre sıralar.
- Pencere fonksiyonu, `ROLLUP` ya da `WITH` yetiyorsa onu kullan.
