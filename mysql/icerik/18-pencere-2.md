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
       ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (ORDER BY zaman), zaman)
             / 3600, 1) AS saat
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
isik: ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (ORDER BY zaman), zaman) || / 3600, 1) AS saat
`TIMESTAMPDIFF(SECOND, eski, yeni)` iki zamanın farkını saniye olarak verir, 3600'e bölünce saat olur. Doğrudan `HOUR` isteseydin dolmamış saatleri atardı: 2 saat 45 dakika, 2 olurdu.
--- hareket
SELECT hareket_id AS "_k", CASE WHEN islem = 'DAGITIM' THEN 'isik' END AS "_t", islem, zaman, LAG(zaman) OVER (ORDER BY zaman) AS onceki, ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (ORDER BY zaman), zaman) / 3600, 1) AS saat FROM hareket WHERE gonderi_id = 1003 ORDER BY zaman
=== Cevap
Kargo 9 Ocak sabahı varış şubesine ulaşmış, dağıtıma çıkması ise altı gün sürmüş. Sorun yolda değil, varış şubesinde.
--- Bekleyişler, uzundan kısaya
SELECT hareket_id AS "_k", islem AS "hangi adıma kadar", saat FROM (SELECT hareket_id, islem, ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (ORDER BY zaman), zaman) / 3600, 1) AS saat FROM hareket WHERE gonderi_id = 1003) t WHERE saat IS NOT NULL ORDER BY saat DESC
```

`LAG(zaman, 2)` iki öncekini verir. `LAG(zaman, 1, TIMESTAMP '2026-01-01')` öncesi yoksa kullanılacak değeri söyler. Bütün kargolar için aynı hesabı yaparken `PARTITION BY gonderi_id` eklemeyi unutma, yoksa bir kargonun ilk hareketi, başka kargonun son hareketine bakar.

## Üst üste toplam

`SUM(...) OVER (... ORDER BY ...)` yazınca toplam artık kovanın tamamı değil, **baştan o satıra kadar** olan kısımdır.

```sql
SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY                                    AS hafta,
       SUM(ucret)                                                   AS ciro,
       SUM(SUM(ucret)) OVER (ORDER BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY)    AS birikmis
FROM   gonderi
GROUP  BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY
ORDER  BY hafta;
```

İçteki `SUM` haftanın kovasını toplar, dıştaki `SUM ... OVER` haftaları üst üste ekler.

## Çerçeve: pencerenin ne kadarına bakayım?

`ORDER BY` yazdığında pencerenin sınırı kendiliğinden "baştan bu satıra kadar" olur. Sınırı kendin de çizebilirsin. Buna **çerçeve** denir.

```sahne Üç haftalık hareketli ortalama
WITH haftalik AS
      (SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY AS hafta, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY)
SELECT hafta, ciro,
       ROUND(AVG(ciro) OVER (ORDER BY hafta
                             ROWS BETWEEN 2 PRECEDING
                                      AND CURRENT ROW)) AS ort3
FROM   haftalik
ORDER  BY hafta
=== Haftalık ciro
koli: 1
`haftalik`, yukarıdaki gibi hafta hafta toplanmış ciro. Sayılar inip çıkıyor.
--- haftalik
SELECT DATE_FORMAT(hafta, '%Y%m%d') AS "_k", hafta, ciro FROM (SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY) t ORDER BY hafta
=== 26 Ocak haftasının çerçevesi
koli: 0
isik: ROWS BETWEEN 2 PRECEDING || AND CURRENT ROW
"İki öncekinden bu satıra kadar": üç satır. Ortalamaları bu haftanın yanına yazılır.
--- haftalik
SELECT DATE_FORMAT(hafta, '%Y%m%d') AS "_k", CASE WHEN hafta BETWEEN DATE '2026-01-12' AND DATE '2026-01-26' THEN 'isik' END AS "_t", hafta, ciro, CASE WHEN hafta = DATE '2026-01-26' THEN ort3 END AS ort3 FROM (SELECT hafta, ciro, ROUND(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS ort3 FROM (SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY) t) t ORDER BY hafta
=== Çerçeve bir satır kayar
koli: 0
isik: ROWS BETWEEN 2 PRECEDING || AND CURRENT ROW
2 Şubat haftasında en üstteki satır çıkar, yenisi girer. Bu yüzden adı **hareketli** ortalama.
--- haftalik
SELECT DATE_FORMAT(hafta, '%Y%m%d') AS "_k", CASE WHEN hafta BETWEEN DATE '2026-01-19' AND DATE '2026-02-02' THEN 'isik' END AS "_t", hafta, ciro, CASE WHEN hafta BETWEEN DATE '2026-01-26' AND DATE '2026-02-02' THEN ort3 END AS ort3 FROM (SELECT hafta, ciro, ROUND(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS ort3 FROM (SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY) t) t ORDER BY hafta
=== Hepsi
koli: 0
İlk iki haftada üç satır yok, eldeki kadarının ortalaması alınır. Ortalama sütunu cirodan daha sakin: haftalık iniş çıkışlar yumuşadı, gidiş görünür oldu.
--- Sonuç
SELECT DATE_FORMAT(hafta, '%Y%m%d') AS "_k", hafta, ciro, ROUND(AVG(ciro) OVER (ORDER BY hafta ROWS BETWEEN 2 PRECEDING AND CURRENT ROW)) AS ort3 FROM (SELECT DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY AS hafta, SUM(ucret) AS ciro FROM gonderi GROUP BY DATE(kabul_tarihi) - INTERVAL WEEKDAY(kabul_tarihi) DAY) t ORDER BY hafta
```

| Çerçeve | Nereden nereye |
|---|---|
| `ROWS BETWEEN 2 PRECEDING AND CURRENT ROW` | İki önceki satırdan buraya |
| `ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING` | Bir önceki, bu, bir sonraki |
| `ROWS UNBOUNDED PRECEDING` | Baştan buraya |
| `ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING` | Kovanın tamamı |
| `RANGE BETWEEN INTERVAL 7 DAY PRECEDING AND CURRENT ROW` | Son 7 gün (satır sayısı değil, zaman) |

## ROWS ile RANGE farkı

Çerçeve yazmazsan MySQL `RANGE UNBOUNDED PRECEDING` kullanır. `RANGE`, sıralama değeri **eşit** olan satırları birlikte alır. Sonuç bazen şaşırtır:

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

Aynı pencereyi birkaç fonksiyonda kullanıyorsan sorgunun sonunda ona ad verebilirsin: `... OVER p ... WINDOW p AS (PARTITION BY sube_id ORDER BY ay)`.

Bu çerçeve bazen tam istediğindir: boş kalan bir sütunu yukarıdaki son dolu değerle doldurmak gibi. Başka veritabanlarında bunun için `IGNORE NULLS` var, MySQL onu desteklemez. Aynı işi iki adımda yapmanın yolu [[70]]. bölümde.

## Aralıksız günler: adalar

"Kaç gün üst üste kargo geldi?", "sistem saat kaçtan kaça kapalıydı?", "hangi haftalar boş geçti?" Hepsi aynı soru: art arda gelen satırları bir grup saymak. Grupta ortak bir sütun yok, onu biz üreteceğiz.

```sahne Mart'ta kargo gelen aralıksız günler
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun
FROM  (SELECT gun, gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada
       FROM  (SELECT DISTINCT DATE(kabul_tarihi) AS gun
              FROM   gonderi
              WHERE  kabul_tarihi >= DATE '2026-03-01') t) t
GROUP  BY ada
ORDER  BY baslangic
=== Günler
isik: SELECT DISTINCT DATE(kabul_tarihi) AS gun
Aynı günde iki kargo gelmiş olabilir. Önce her günü bir kez yaz.
--- Kargo gelen günler
SELECT DISTINCT DATE(kabul_tarihi) AS gun FROM gonderi WHERE kabul_tarihi >= DATE '2026-03-01' ORDER BY gun LIMIT 9
=== Günden sıra numarasını çıkar
isik: gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada
Günler art arda giderken sıra numarası da birer artar, fark **değişmez**. Araya boş gün girince fark atlar. İşte ortak sütun. Çıkarmayı `INTERVAL ... DAY` ile yaz: düz `gun - 3` MySQL'de tarihi 20260302 gibi bir sayıya çevirir, ay sonunda seri bozulur.
--- Fark
SELECT gun, sira, gun - INTERVAL sira DAY AS ada, CONCAT('g', DENSE_RANK() OVER (ORDER BY gun - INTERVAL sira DAY)) AS "_t"
FROM (SELECT gun, ROW_NUMBER() OVER (ORDER BY gun) AS sira
      FROM (SELECT DISTINCT DATE(kabul_tarihi) AS gun FROM gonderi WHERE kabul_tarihi >= DATE '2026-03-01') t) t
ORDER BY gun LIMIT 9
=== Farka göre grupla
isik: GROUP  BY ada
`ada` sütunundaki tarihin bir anlamı yoktur, yalnızca grupları ayırır. Başı, sonu ve uzunluğu alıp onu atıyoruz.
--- Seriler
sonuc
```

Aynı yöntem saat, dakika ya da numara için de çalışır. Yeter ki sıra numarasıyla aynı hızda artan bir değer çıkarabilesin. Daha karışık desenler için Oracle'da `MATCH_RECOGNIZE` var ([[oracle:23]]), MySQL'de yok: burada bu yöntemle ya da `LAG` ile ilerlersin.

> [!is] NTILE ile dilimlere ayırmak
> `NTILE(4) OVER (ORDER BY ucret DESC)` satırları eşit büyüklükte dört gruba böler. "En çok kazandıran yüzde 25'lik müşteri dilimi" raporları böyle hazırlanır.

```alistirma 18.1 Kargolar arası gün
4 numaralı müşterinin (`gonderen_id = 4`) kargolarını kabul sırasıyla getir. Yanına bir önceki kargosuyla arasında takvimde kaç gün olduğunu (`ara`) yaz. Saate bakma: salı akşamı ile çarşamba sabahı arası 1 gündür. İlk kargoda `ara` boş kalsın. Sütunlar: `gonderi_id`, `kabul_tarihi`, `ara`.
ipucu: Bir önceki satırın değerini `LAG` getirir. Aradaki günü, saate bakmadan sayan fonksiyon `DATEDIFF`.
ipucu: `DATEDIFF(kabul_tarihi, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi)) AS ara`
cozum:
SELECT gonderi_id, kabul_tarihi,
       DATEDIFF(kabul_tarihi, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi)) AS ara
FROM   gonderi
WHERE  gonderen_id = 4;
ek:
gonderi gonderen_id=4 kabul_tarihi=TIMESTAMP '2026-03-28 23:30:00'
gonderi gonderen_id=4 kabul_tarihi=TIMESTAMP '2026-03-29 00:30:00'
gonderi gonderen_id=4 kabul_tarihi=TIMESTAMP '2026-03-29 23:00:00'
yanlis: Bir **sonraki** kargoya bakmışsın. `LEAD` değil `LAG`.
SELECT gonderi_id, kabul_tarihi, DATEDIFF(LEAD(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara FROM gonderi WHERE gonderen_id = 4
yanlis: Bütün müşterilerin kargoları üzerinden hesaplanmış: önceki kargo başka müşterinin olabilir.
SELECT gonderi_id, kabul_tarihi, ara FROM (SELECT gonderen_id, gonderi_id, kabul_tarihi, DATEDIFF(kabul_tarihi, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi)) AS ara FROM gonderi) t WHERE gonderen_id = 4
yanlis: `TIMESTAMPDIFF(DAY, ...)` dolmuş 24 saatleri sayar, saatler işe karışmış. Akşam 23.30 ile ertesi gün 00.30 arası 0 çıkıyor. Takvim günü için `DATEDIFF` yaz.
SELECT gonderi_id, kabul_tarihi, TIMESTAMPDIFF(DAY, LAG(kabul_tarihi) OVER (ORDER BY kabul_tarihi), kabul_tarihi) AS ara FROM gonderi WHERE gonderen_id = 4
```

```alistirma 18.2 Birikmiş ödeme
Mart 2026'daki ödemeleri `odeme_tarihi` sırasıyla listele ve o ana kadar biriken tutarı `birikmis` adıyla yaz. Aynı anda yapılmış iki ödeme varsa `odeme_id` küçük olan önce sayılsın. Sütunlar: `odeme_id`, `odeme_tarihi`, `tutar`, `birikmis`.
ipucu: Pencereye `ORDER BY` yazınca toplam o satıra **kadar** olanları sayar. Aynı andaki iki ödeme için sıraya bir sütun daha gerek.
ipucu: `SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id)`, Mart için de iki uçlu bir tarih aralığı.
cozum:
SELECT odeme_id, odeme_tarihi, tutar,
       SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis
FROM   odeme
WHERE  odeme_tarihi >= DATE '2026-03-01'
AND    odeme_tarihi <  DATE '2026-04-01';
ek:
odeme odeme_tarihi=TIMESTAMP '2026-03-01 00:00:00'
odeme odeme_tarihi=TIMESTAMP '2026-04-01 00:00:00'
odeme odeme_tarihi=TIMESTAMP '2026-04-05 10:00:00'
odeme odeme_tarihi=TIMESTAMP '2026-03-31 14:00:00'
odeme odeme_tarihi=TIMESTAMP '2026-03-31 14:00:00'
yanlis: Her satırda ayın genel toplamı var. Birikmesi için pencereye `ORDER BY` gerekir.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER () AS birikmis FROM odeme WHERE odeme_tarihi >= DATE '2026-03-01' AND odeme_tarihi < DATE '2026-04-01'
yanlis: Üst sınır yok: Nisan'ın ödemeleri de listeye girer. Bugünkü tabloda Nisan olmadığı için fark etmedin.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme WHERE odeme_tarihi >= DATE '2026-03-01'
yanlis: Aynı anda yapılmış iki ödemede ikisine de aynı toplam yazılıyor. Sıranın sonuna `odeme_id` ekle.
SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi) AS birikmis FROM odeme WHERE odeme_tarihi >= DATE '2026-03-01' AND odeme_tarihi < DATE '2026-04-01'
yanlis: Biriken tutar Ocak'tan başlıyor. Önce Mart'ı süz, pencere yalnızca kalan satırları görsün.
SELECT * FROM (SELECT odeme_id, odeme_tarihi, tutar, SUM(tutar) OVER (ORDER BY odeme_tarihi, odeme_id) AS birikmis FROM odeme) t WHERE odeme_tarihi >= DATE '2026-03-01' AND odeme_tarihi < DATE '2026-04-01'
```

```alistirma 18.3 Geçen aya göre
Her çıkış şubesi ve ay için ciroyu (`ciro`), o şubenin kargo çıkardığı bir **önceki ayın** cirosunu (`onceki`) ve farkı (`fark`) getir. Ay, ayın ilk günü olsun. Sütunlar: `cikis_sube_id`, `ay`, `ciro`, `onceki`, `fark`.
ipucu: Önce şube ve ay başına ciroyu bulan kutuyu yaz. Önceki ayı dışarıda, her şubeyi kendi içinde sıralayarak ara.
ipucu: `LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay)`, içeride `GROUP BY cikis_sube_id, DATE_FORMAT(kabul_tarihi, '%Y-%m-01')`.
cozum:
SELECT cikis_sube_id, ay, ciro,
       LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay)        AS onceki,
       ciro - LAG(ciro) OVER (PARTITION BY cikis_sube_id ORDER BY ay) AS fark
FROM  (SELECT cikis_sube_id, DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, SUM(ucret) AS ciro
       FROM   gonderi
       GROUP  BY cikis_sube_id, DATE_FORMAT(kabul_tarihi, '%Y-%m-01')) t;
yanlis: Şubeler birbirine karışmış: bir şubenin ilk ayı, başka şubenin son ayıyla karşılaştırılıyor. `PARTITION BY` ekle.
SELECT cikis_sube_id, ay, ciro, LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS onceki, ciro - LAG(ciro) OVER (ORDER BY cikis_sube_id, ay) AS fark FROM (SELECT cikis_sube_id, DATE_FORMAT(kabul_tarihi, '%Y-%m-01') AS ay, SUM(ucret) AS ciro FROM gonderi GROUP BY cikis_sube_id, DATE_FORMAT(kabul_tarihi, '%Y-%m-01')) t
```

```alistirma 18.4 En uzun bekleyiş
Bütün kargolar içinde, iki hareket arasında **en uzun** bekleyen beş adımı getir: `gonderi_id`, `islem` (bekleyişin bittiği adım) ve `saat` (bir basamağa yuvarlanmış). Uzundan kısaya sırala, eşitlikte numarası küçük olan önce gelsin.
sirali: evet
ipucu: Her hareketin yanına aynı kargonun bir önceki hareketini getir ve farkı saate çevir. İlk hareketlerin öncesi yok, onları listeden çıkar.
ipucu: `ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600, 1) AS saat`, dışarıda `WHERE saat IS NOT NULL`.
cozum:
SELECT gonderi_id, islem, saat
FROM  (SELECT gonderi_id, islem,
              ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600, 1) AS saat
       FROM   hareket) t
WHERE  saat IS NOT NULL
ORDER  BY saat DESC, gonderi_id
LIMIT  5;
ek:
hareket gonderi_id=9006 islem='VARIS' zaman=TIMESTAMP '2026-04-20 00:00:00'
hareket gonderi_id=9002 islem='IADE' zaman=TIMESTAMP '2026-02-27 09:00:00'
yanlis: Bekleyişleri kısadan uzuna sıralamışsın, başa boşlar gelmiş. `DESC` yaz ve `WHERE saat IS NOT NULL` ekle.
SELECT gonderi_id, islem, saat FROM (SELECT gonderi_id, islem, ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 3600, 1) AS saat FROM hareket) t ORDER BY saat, gonderi_id LIMIT 5
yanlis: Fark gün olarak çıkmış. Saniyeyi 86400'e değil 3600'e böl.
SELECT gonderi_id, islem, saat FROM (SELECT gonderi_id, islem, ROUND(TIMESTAMPDIFF(SECOND, LAG(zaman) OVER (PARTITION BY gonderi_id ORDER BY zaman), zaman) / 86400, 1) AS saat FROM hareket) t WHERE saat IS NOT NULL ORDER BY saat DESC, gonderi_id LIMIT 5
```

```alistirma 18.5 Aralıksız teslim günleri
En az **üç gün** üst üste teslimat yapılan dönemleri bul: `baslangic`, `bitis`, `kac_gun`. Başlangıca göre sırala.
sirali: evet
ipucu: Bölümdeki "ada" hesabı: üst üste günlerde, günden sıra numarasını çıkarınca hep aynı tarih kalır. Önce günleri tekille.
ipucu: İçten dışa: `SELECT DISTINCT DATE(teslim_tarihi)`, sonra `gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada`, en dışta `GROUP BY ada HAVING ...`.
cozum:
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun
FROM  (SELECT gun, gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada
       FROM  (SELECT DISTINCT DATE(teslim_tarihi) AS gun
              FROM   gonderi
              WHERE  teslim_tarihi IS NOT NULL) t) t
GROUP  BY ada
HAVING COUNT(*) >= 3
ORDER  BY baslangic;
yanlis: Aynı gün iki teslimat varsa o gün iki kez sayılıyor ve seri bölünüyor. Önce `DISTINCT` ile günleri tekille.
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada FROM (SELECT DATE(teslim_tarihi) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada HAVING COUNT(*) >= 3 ORDER BY baslangic
yanlis: Üç günden kısa seriler de gelmiş. `HAVING COUNT(*) >= 3` ekle.
SELECT MIN(gun) AS baslangic, MAX(gun) AS bitis, COUNT(*) AS kac_gun FROM (SELECT gun, gun - INTERVAL ROW_NUMBER() OVER (ORDER BY gun) DAY AS ada FROM (SELECT DISTINCT DATE(teslim_tarihi) AS gun FROM gonderi WHERE teslim_tarihi IS NOT NULL) t) t GROUP BY ada ORDER BY baslangic
```
