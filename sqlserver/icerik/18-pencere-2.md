---
no: 18
ad: Pencere fonksiyonları: önceki satır ve çerçeve
kisim: 3
ozet: Bir önceki satırla karşılaştır, üst üste topla, son üç haftanın ortalamasını al.
---
Excel'de "bir üst hücre" demek kolaydır. SQL'de satırlar birbirini görmez, ama pencere içinde görür: `LAG` bir önceki satırı, `LEAD` bir sonrakini getirir.

```sahne Kargo her adımda ne kadar bekledi?
SELECT islem, zaman,
       LAG(zaman) OVER (ORDER BY zaman) AS onceki,
       CAST(DATEDIFF(second, LAG(zaman) OVER (ORDER BY zaman), zaman)
             / 3600.0 AS decimal(10,1)) AS saat
FROM   hareket
WHERE  gonderi_id = 1003
=== Kargonun hareketleri
isik: FROM   hareket || WHERE  gonderi_id = 1003
1003 numaralı kargo söz verilenden dört gün geç ulaştı. Nerede bekledi?
--- hareket
SELECT hareket_id AS "_k", islem, zaman FROM hareket WHERE gonderi_id = 1003 ORDER BY zaman
=== LAG bir üst satırı getirir
isik: LAG(zaman) OVER (ORDER BY zaman) AS onceki
"Önceki" sıraya göre belli olur, o yüzden `ORDER BY` şarttır. İlk satırın öncesi yoktur, `NULL` gelir.
--- hareket
SELECT hareket_id AS "_k", islem, zaman, LAG(zaman) OVER (ORDER BY zaman) AS onceki FROM hareket WHERE gonderi_id = 1003 ORDER BY zaman
=== Fark alınır
isik: DATEDIFF(second, LAG(zaman) OVER (ORDER BY zaman), zaman) || / 3600.0 AS decimal(10,1)) AS saat
`DATEDIFF(second, önce, sonra)` iki zaman arasındaki saniyeyi verir, 3600'e bölünce saat olur. `3600.0` yazdık, çünkü iki tam sayının bölümü tam sayı çıkar. Neden doğrudan `hour` değil? `DATEDIFF` geçen süreyi değil **aşılan sınırı** sayar: 08.59 ile 09.01 arası ona göre 1 saattir. Küçük birimle al, sonra böl.
--- hareket
SELECT hareket_id AS "_k", CASE WHEN islem = 'DAGITIM' THEN 'isik' END AS "_t", islem, zaman, LAG(zaman) OVER (ORDER BY zaman) AS onceki, CAST(DATEDIFF(second, LAG(zaman) OVER (ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat FROM hareket WHERE gonderi_id = 1003 ORDER BY zaman
=== Cevap
Kargo 9 Ocak sabahı varış şubesine ulaşmış, dağıtıma çıkması ise altı gün sürmüş. Sorun yolda değil, varış şubesinde.
--- Bekleyişler, uzundan kısaya
SELECT hareket_id AS "_k", islem AS "hangi adıma kadar", saat FROM (SELECT hareket_id, islem, CAST(DATEDIFF(second, LAG(zaman) OVER (ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat FROM hareket WHERE gonderi_id = 1003) t WHERE saat IS NOT NULL ORDER BY saat DESC
```

`LAG(zaman, 2)` iki öncekini verir. `LAG(zaman, 1, '2026-01-01')` öncesi yoksa kullanılacak değeri söyler. Bütün kargolar için aynı hesabı yaparken `PARTITION BY gonderi_id` eklemeyi unutma, yoksa bir kargonun ilk hareketi, başka kargonun son hareketine bakar.

## Üst üste toplam

`SUM(...) OVER (... ORDER BY ...)` yazınca toplam artık kovanın tamamı değil, **baştan o satıra kadar** olan kısımdır.

```sql
SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)                                    AS hafta,
       SUM(ucret)                                                   AS ciro,
       SUM(SUM(ucret)) OVER (ORDER BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date))    AS birikmis
FROM   gonderi
GROUP  BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)
ORDER  BY hafta;
```

İçteki `SUM` haftanın kovasını toplar, dıştaki `SUM ... OVER` haftaları üst üste ekler.

## Çerçeve: pencerenin ne kadarına bakayım?

`ORDER BY` yazdığında pencerenin sınırı kendiliğinden "baştan bu satıra kadar" olur. Sınırı kendin de çizebilirsin. Buna **çerçeve** denir.

```sahne Üç haftalık hareketli ortalama
WITH haftalik AS
      (SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date) AS hafta, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date))
SELECT hafta, ciro,
       CAST(AVG(ciro) OVER (ORDER BY hafta
                             ROWS BETWEEN 2 PRECEDING
                                      AND CURRENT ROW) AS decimal(10,0)) AS ort3
FROM   haftalik
ORDER  BY hafta
=== Haftalık ciro
koli: 1
`haftalik`, yukarıdaki gibi hafta hafta toplanmış ciro. Sayılar inip çıkıyor.
--- haftalik
SELECT FORMAT(hafta, 'yyyyMMdd') AS "_k", hafta, ciro FROM (SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date) AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)) t ORDER BY hafta
=== 26 Ocak haftasının çerçevesi
koli: 0
isik: ROWS BETWEEN 2 PRECEDING || AND CURRENT ROW
"İki öncekinden bu satıra kadar": üç satır. Ortalamaları bu haftanın yanına yazılır.
--- haftalik
SELECT FORMAT(hafta, 'yyyyMMdd') AS "_k", CASE WHEN hafta BETWEEN '2026-01-12' AND '2026-01-26' THEN 'isik' END AS "_t", hafta, ciro, CASE WHEN hafta = '2026-01-26' THEN ort3 END AS ort3 FROM (SELECT hafta, ciro, CAST(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS decimal(10,0)) AS ort3 FROM (SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date) AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)) t) t ORDER BY hafta
=== Çerçeve bir satır kayar
koli: 0
isik: ROWS BETWEEN 2 PRECEDING || AND CURRENT ROW
2 Şubat haftasında en üstteki satır çıkar, yenisi girer. Bu yüzden adı **hareketli** ortalama.
--- haftalik
SELECT FORMAT(hafta, 'yyyyMMdd') AS "_k", CASE WHEN hafta BETWEEN '2026-01-19' AND '2026-02-02' THEN 'isik' END AS "_t", hafta, ciro, CASE WHEN hafta BETWEEN '2026-01-26' AND '2026-02-02' THEN ort3 END AS ort3 FROM (SELECT hafta, ciro, CAST(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS decimal(10,0)) AS ort3 FROM (SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date) AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)) t) t ORDER BY hafta
=== Hepsi
koli: 0
İlk iki haftada üç satır yok, eldeki kadarının ortalaması alınır. Ortalama sütunu cirodan daha sakin: haftalık iniş çıkışlar yumuşadı, gidiş görünür oldu.
--- Sonuç
SELECT FORMAT(hafta, 'yyyyMMdd') AS "_k", hafta, ciro, CAST(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW) AS decimal(10,0)) AS ort3 FROM (SELECT CAST(DATETRUNC(iso_week, kabul_tarihi) AS date) AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY CAST(DATETRUNC(iso_week, kabul_tarihi) AS date)) t ORDER BY hafta
```

| Çerçeve | Nereden nereye |
|---|---|
| `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` | İki önceki satırdan buraya |
| `ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING` | Bir önceki, bu, bir sonraki |
| `ROWS UNBOUNDED PRECEDING` | Baştan buraya |
| `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING` | Kovanın tamamı |
| `RANGE UNBOUNDED PRECEDING` | Baştan buraya, sıralaması eşit olanlar birlikte |

"Son 7 gün" gibi zamana bağlı bir çerçeve SQL Server'da yazılamaz, `RANGE` yanına sayı ya da süre almaz. Bunun için bağlı bir `OUTER APPLY` kurar ya da önce boş günleri üretip `ROWS` kullanırsın.

## ROWS ile RANGE farkı

Çerçeve yazmazsan SQL Server `RANGE UNBOUNDED PRECEDING` kullanır. `RANGE`, sıralama değeri **eşit** olan satırları birlikte alır. Sonuç bazen şaşırtır:

```sql
SELECT gonderi_id, ucret,
       SUM(ucret) OVER (ORDER BY ucret)                                        AS cerceve_yazmadan,
       SUM(ucret) OVER (ORDER BY ucret, gonderi_id ROWS UNBOUNDED PRECEDING)   AS satir_satir
FROM   gonderi
WHERE  hizmet = 'AYNI_GUN'
ORDER  BY ucret, gonderi_id;
```

198 olan iki kargo ilk sütunda tek seferde eklendi, ikisi de 396 gösteriyor. Üst üste toplamda satır satır ilerlemek istiyorsan `ORDER BY`'ı eşitlik kalmayacak şekilde yaz ve `ROWS` kullan.

## FIRST_VALUE, LAST_VALUE ve bir tuzak

`FIRST_VALUE` çerçevenin ilk, `LAST_VALUE` son satırındaki değeri verir. `LAST_VALUE` çoğu kişiyi şaşırtır, çünkü çerçeve kendiliğinden **bu satırda** biter:

```sql
SELECT islem, zaman,
       FIRST_VALUE(islem) OVER (ORDER BY zaman) AS ilk,
       LAST_VALUE(islem)  OVER (ORDER BY zaman) AS son_yanlis,
       LAST_VALUE(islem)  OVER (ORDER BY zaman
                                ROWS BETWEEN UNBOUNDED PRECEDING
                                         AND UNBOUNDED FOLLOWING) AS son_dogru
FROM   hareket
WHERE  gonderi_id = 1003
ORDER  BY zaman;
```

```tahmin
Şubelerin aylık cirosunu **bir önceki ayla** karşılaştıracaksın. `LAG(ciro) OVER (...)` içine ne yazarsın?
- `ORDER BY ay`
- `PARTITION BY ay ORDER BY sube_id`
* `PARTITION BY sube_id ORDER BY ay`
> Kova şubedir: her şube yalnızca kendi geçmişine bakar. Kovanın içi aya göre sıralanır. Birincisinde şubeler birbirine karışır.
```

Aynı pencereyi birkaç fonksiyonda kullanıyorsan sorgunun sonunda ona ad verebilirsin {2022+}: `... OVER p ... WINDOW p AS (PARTITION BY sube_id ORDER BY ay)`.

Bu çerçeve bazen tam istediğindir: {2022+} `LAST_VALUE(sütun) IGNORE NULLS OVER (...)` ile boş kalan sütunu yukarıdaki son dolu değerle doldurursun. Örneği [[70]]. bölümde.

## Aralıksız günler: adalar

"Kaç gün üst üste kargo geldi?", "sistem saat kaçtan kaça kapalıydı?", "hangi haftalar boş geçti?" Hepsi aynı soru: art arda gelen satırları bir grup saymak. Grupta ortak bir sütun yok, onu biz üreteceğiz.

```sahne Mart'ta kargo gelen aralıksız günler
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun
FROM  (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada
       FROM  (SELECT DISTINCT CAST(kabul_tarihi AS date) AS gun
              FROM   gonderi
              WHERE  kabul_tarihi >= '2026-03-01') t) t
GROUP  BY ada
ORDER  BY baslangic
=== Günler
isik: SELECT DISTINCT CAST(kabul_tarihi AS date) AS gun
Aynı günde iki kargo gelmiş olabilir. Önce her günü bir kez yaz.
--- Kargo gelen günler
SELECT DISTINCT TOP (9) CAST(kabul_tarihi AS date) AS gun FROM gonderi WHERE kabul_tarihi >= '2026-03-01' ORDER BY gun
=== Günden sıra numarasını çıkar
isik: DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada
Günler art arda giderken sıra numarası da birer artar, fark **değişmez**. Araya boş gün girince fark atlar. İşte ortak sütun. `DATEADD`'in önündeki eksi, günü ileri değil geri götürür. Tarihten doğrudan sayı çıkaramazsın: `gun - 3` yazarsan "Operand type clash: date is incompatible with int" hatası alırsın.
--- Fark
SELECT TOP (9) gun, sira, DATEADD(day, -sira, gun) AS ada, CONCAT('g', DENSE_RANK() OVER (ORDER BY DATEADD(day, -sira, gun))) AS "_t"
FROM (SELECT gun, ROW_NUMBER() OVER (ORDER BY gun) AS sira
      FROM (SELECT DISTINCT CAST(kabul_tarihi AS date) AS gun FROM gonderi WHERE kabul_tarihi >= '2026-03-01') t) t
ORDER BY gun
=== Farka göre grupla
isik: GROUP  BY ada
`ada` sütunundaki tarihin bir anlamı yoktur, yalnızca grupları ayırır. Başı, sonu ve uzunluğu alıp onu atıyoruz.
--- Seriler
sonuc
```

Aynı yöntem saat, dakika ya da numara için de çalışır. Yeter ki sıra numarasıyla aynı hızda artan bir değer çıkarabilesin. Daha karışık desenler için Oracle'da `MATCH_RECOGNIZE` var ([[oracle:23]]), SQL Server'da yok: burada bu yöntemle ya da `LAG` ile ilerlersin.

> [!is] NTILE ile dilimlere ayırmak
> `NTILE(4) OVER (ORDER BY ucret DESC)` satırları eşit büyüklükte dört gruba böler. "En çok kazandıran yüzde 25'lik müşteri dilimi" raporları böyle hazırlanır.

```alistirma 18.1 Kargolar arası gün
4 numaralı müşterinin (`gonderen_id = 4`) kargolarını kabul sırasıyla getir. Yanına bir önceki kargosuyla arasında takvimde kaç gün olduğunu (`ara`) yaz. Saate bakma: salı akşamı ile çarşamba sabahı arası 1 gündür. İlk kargoda `ara` boş kalsın. Sütunlar: `gonderi_id`, `kabul_tarihi`, `ara`.
ipucu: Bir önceki satırın değerini `LAG` getirir. `DATEDIFF(day, ...)` aradaki gece yarılarını sayar, yani tam istediğin şeyi.
ipucu: `DATEDIFF(day, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara`
cozum:
SELECT gonderi_id, kabul_tarihi,
       DATEDIFF(day, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara
FROM   gonderi
WHERE  gonderen_id = 4;
ek:
gonderi gonderen_id=4 kabul_tarihi='2026-03-28 23:30:00'
gonderi gonderen_id=4 kabul_tarihi='2026-03-29 00:30:00'
gonderi gonderen_id=4 kabul_tarihi='2026-03-29 23:00:00'
yanlis: Bir **sonraki** kargoya bakmışsın. `LEAD` değil `LAG`.
SELECT gonderi_id, kabul_tarihi, DATEDIFF(day, kabul_tarihi, LEAD(kabul_tarihi) OVER (ORDER BY kabul_tarihi)) AS ara FROM gonderi WHERE gonderen_id = 4
yanlis: Bütün müşterilerin kargoları üzerinden hesaplanmış: önceki kargo başka müşterinin olabilir.
SELECT gonderi_id, kabul_tarihi, ara FROM (SELECT gonderen_id, gonderi_id, kabul_tarihi, DATEDIFF(day, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara FROM gonderi) t WHERE gonderen_id = 4
yanlis: Geçen saati 24'e bölmüşsün, saatler işe karışmış. Akşam 23.30 ile ertesi gün 00.30 arası 0 çıkıyor. Takvim gününü `DATEDIFF(day, ...)` sayar.
SELECT gonderi_id, kabul_tarihi, DATEDIFF(hour, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) / 24 AS ara FROM gonderi WHERE gonderen_id = 4
```

```alistirma 18.2 Birikmiş ödeme
Mart 2026'daki ödemeleri `odeme_tarihi` sırasıyla listele ve o ana kadar biriken tutarı `birikmis` adıyla yaz. Aynı anda yapılmış iki ödeme varsa `odeme_id` küçük olan önce sayılsın. Sütunlar: `odeme_id`, `odeme_tarihi`, `tutar`, `birikmis`.
ipucu: Pencereye `ORDER BY` yazınca toplam o satıra **kadar** olanları sayar. Aynı andaki iki ödeme için sıraya bir sütun daha gerek.
ipucu: `SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id)`, Mart için de iki uçlu bir tarih aralığı.
cozum:
SELECT odeme_id, odeme_tarihi, tutar,
       SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis
FROM   odeme
WHERE  odeme_tarihi >= '2026-03-01'
AND    odeme_tarihi <  '2026-04-01';
ek:
odeme odeme_tarihi='2026-03-01 00:00:00'
odeme odeme_tarihi='2026-04-01 00:00:00'
odeme odeme_tarihi='2026-04-05 10:00:00'
odeme odeme_tarihi='2026-03-31 14:00:00'
odeme odeme_tarihi='2026-03-31 14:00:00'
yanlis: Her satırda ayın genel toplamı var. Birikmesi için pencereye `ORDER BY` gerekir.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER () AS birikmis FROM odeme WHERE odeme_tarihi >= '2026-03-01' AND odeme_tarihi < '2026-04-01'
yanlis: Üst sınır yok: Nisan'ın ödemeleri de listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme WHERE odeme_tarihi >= '2026-03-01'
yanlis: Aynı anda yapılmış iki ödemede ikisine de aynı toplam yazılıyor. Sıranın sonuna `odeme_id` ekle.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi) AS birikmis FROM odeme WHERE odeme_tarihi >= '2026-03-01' AND odeme_tarihi < '2026-04-01'
yanlis: Biriken tutar Ocak'tan başlıyor. Önce Mart'ı süz, pencere yalnızca kalan satırları görsün.
SELECT * FROM (SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme) t WHERE odeme_tarihi >= '2026-03-01' AND odeme_tarihi < '2026-04-01'
```

```alistirma 18.3 Geçen aya göre
Her çıkış şubesi ve ay için ciroyu (`ciro`), o şubenin kargo çıkardığı bir **önceki ayın** cirosunu (`onceki`) ve farkı (`fark`) getir. Ay, ayın ilk günü olsun. Sütunlar: `cikis_sube_id`, `ay`, `ciro`, `onceki`, `fark`.
ipucu: Önce şube ve ay başına ciroyu bulan kutuyu yaz. Önceki ayı dışarıda, her şubeyi kendi içinde sıralayarak ara.
ipucu: `LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay)`, içeride `GROUP BY cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date)`.
cozum:
SELECT cikis_sube_id, ay, ciro,
       LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay)        AS onceki,
       ciro - LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay) AS fark
FROM  (SELECT cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date) AS ay, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date)) t;
yanlis: Şubeler birbirine karışmış: bir şubenin ilk ayı, başka şubenin son ayıyla karşılaştırılıyor. `PARTITION BY` ekle.
SELECT cikis_sube_id, ay, ciro, LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS onceki, ciro - LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS fark FROM (SELECT cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date) AS ay, SUM(ucret) AS ciro FROM gonderi GROUP BY cikis_sube_id, CAST(DATETRUNC(month, kabul_tarihi) AS date)) t
```

```alistirma 18.4 En uzun bekleyiş
Bütün kargolar içinde, iki hareket arasında **en uzun** bekleyen beş adımı getir: `gonderi_id`, `islem` (bekleyişin bittiği adım) ve `saat` (bir basamağa yuvarlanmış). Uzundan kısaya sırala, eşitlikte numarası küçük olan önce gelsin.
sirali: evet
ipucu: Her hareketin yanına aynı kargonun bir önceki hareketini getir ve farkı saate çevir. İlk hareketlerin öncesi yok, onları listeden çıkar.
ipucu: `CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat`, dışarıda `WHERE saat IS NOT NULL`.
cozum:
SELECT TOP (5) gonderi_id, islem, saat
FROM  (SELECT gonderi_id, islem,
              CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat
       FROM   hareket) t
WHERE  saat IS NOT NULL
ORDER  BY saat DESC, gonderi_id;
ek:
hareket gonderi_id=9006 islem='VARIS' zaman='2026-04-20 00:00:00'
hareket gonderi_id=9002 islem='IADE' zaman='2026-02-27 09:00:00'
dogru: Boşları elemeden de olur. SQL Server `NULL`'ı en küçük sayar, `DESC` sıralamada sona düşerler.
SELECT TOP (5) gonderi_id, islem, saat FROM (SELECT gonderi_id, islem, CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600.0 AS decimal(10,1)) AS saat FROM hareket) t ORDER BY saat DESC, gonderi_id
yanlis: Fark gün olarak çıkmış. Saniyeyi 86400'e değil 3600'e böl.
SELECT TOP (5) gonderi_id, islem, saat FROM (SELECT gonderi_id, islem, CAST(DATEDIFF(second, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 86400.0 AS decimal(10,1)) AS saat FROM hareket) t WHERE saat IS NOT NULL ORDER BY saat DESC, gonderi_id
```

```alistirma 18.5 Aralıksız teslim günleri
En az **üç gün** üst üste teslimat yapılan dönemleri bul: `baslangic`, `bitis`, `kac_gun`. Başlangıca göre sırala.
sirali: evet
ipucu: Bölümdeki "ada" hesabı: üst üste günlerde, günden sıra numarasını çıkarınca hep aynı tarih kalır. Önce günleri tekille.
ipucu: İçten dışa: `SELECT DISTINCT CAST(teslim_tarihi AS date)`, sonra `DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada`, en dışta `GROUP BY ada HAVING ...`.
cozum:
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun
FROM  (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada
       FROM  (SELECT DISTINCT CAST(teslim_tarihi AS date) AS gun
              FROM   gonderi
              WHERE  teslim_tarihi IS NOT NULL) t) t
GROUP  BY ada
HAVING COUNT(*) >= 3
ORDER  BY baslangic;
yanlis: Aynı gün iki teslimat varsa o gün iki kez sayılıyor ve seri bölünüyor. Önce `DISTINCT` ile günleri tekille.
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada FROM (SELECT CAST(teslim_tarihi AS date) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada HAVING COUNT(*) >= 3 ORDER BY baslangic
yanlis: Üç günden kısa seriler de gelmiş. `HAVING COUNT(*) >= 3` ekle.
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, DATEADD(day, -ROW_NUMBER() OVER (ORDER BY gun), gun) AS ada FROM (SELECT DISTINCT CAST(teslim_tarihi AS date) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada ORDER BY baslangic
```
