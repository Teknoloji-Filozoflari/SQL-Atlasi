---
no: 58
ad: Vektör arama
kisim: 8
ozet: Kelimesi değil anlamı benzeyeni bulmak. Metni sayılara çeviren fikri küçük bir örnekle kuruyor, uzaklığı ölçüyor, on binlerce vektörde index kullanıyoruz.
---
Müşteri hizmetleri soruyor: "Gecikmeden yakınan yorumları bul." İlk akla gelen `LIKE`:

```sql
CREATE TABLE yorum (
  yorum_id   NUMBER PRIMARY KEY,
  gonderi_id NUMBER NOT NULL REFERENCES gonderi,
  metin      VARCHAR2(200) NOT NULL
);

INSERT INTO yorum VALUES
  (1, 1001, 'Kargom üç gün geç geldi.'),
  (2, 1004, 'Söz verilen günde ortada yoktu, hâlâ bekliyorum.'),
  (3, 1012, 'Kutunun köşesi ezilmişti.'),
  (4, 1020, 'Fincanlardan ikisi kırık çıktı.'),
  (5, 1031, 'Kurye kapıyı çalmadan gitmiş.'),
  (6, 1005, 'Kurye çok nazikti, paketi yukarı kadar taşıdı.'),
  (7, 1023, 'Hem geç geldi hem ıslanmıştı.'),
  (8, 1045, 'Telefonu açmadılar, saatlerce evde oturdum.'),
  (9, 1009, 'Paket yırtılmış, içinden parça düşmüş.');

COMMIT;

SELECT yorum_id, metin FROM yorum WHERE metin LIKE '%geç%';
```

2 numaralı yorum listede yok. İnsan okuyunca gecikme olduğunu hemen anlıyor ama içinde "geç" geçmiyor. **Vektör arama** {23ai+} bu boşluğu doldurur: metni, anlamını temsil eden bir sayı dizisine çevirir ve dizileri karşılaştırır.

## Anlamı sayıya çevirmek

Her yoruma üç soru soralım ve 0 ile 1 arasında puan verelim: ne kadar **gecikmeyle**, ne kadar **hasarla**, ne kadar **kuryeyle** ilgili? "Kargom üç gün geç geldi" için `[0.9, 0, 0.1]` makul. Bu diziye *embedding* denir.

> [!bilgi] Bu puanları biz elle verdik
> Gerçekte puanı bir yapay zekâ modeli verir. Dizi 3 değil, birkaç yüz sayıdan oluşur ve sayıların tek tek adı yoktur. Aramanın nasıl çalıştığı ise tamamen aynıdır. Modelin nereden geleceği bölümün sonunda.

```sql
ALTER TABLE yorum ADD (anlam VECTOR(3, FLOAT32));

UPDATE yorum
SET    anlam = TO_VECTOR(CASE yorum_id
                 WHEN 1 THEN '[0.9, 0,   0.1]'
                 WHEN 2 THEN '[0.8, 0,   0.2]'
                 WHEN 3 THEN '[0,   0.9, 0.1]'
                 WHEN 4 THEN '[0.1, 0.9, 0]'
                 WHEN 5 THEN '[0.3, 0,   0.8]'
                 WHEN 6 THEN '[0,   0.1, 0.9]'
                 WHEN 7 THEN '[0.7, 0.7, 0]'
                 WHEN 8 THEN '[0.6, 0,   0.6]'
                 WHEN 9 THEN '[0,   1,   0]'
               END);

COMMIT;
```

`VECTOR(3, FLOAT32)` üç boyutlu dizi demek. Boyut sayısı tutmayan kayıt giremez:

```sql hata
UPDATE yorum SET anlam = '[0.5, 0.5]' WHERE yorum_id = 1;
```

Benzer yorumlar birbirine yakın düşer:

```cizim Anlam haritası
boyut: 760 330
yazi: 40 24 | kuryeyle ilgili olanlar
kutu: a 40 40 230 bos | 6 | nazikti, yukarı taşıdı
kutu: b 40 125 230 bos | 5 | kapıyı çalmadan gitmiş
kutu: c 265 200 220 bos | 8 | telefonu açmadılar
yazi: 40 285 | gecikmeyle ilgili olanlar
kutu: d 40 215 180 k1 | 1 ve 2 | geç geldi, bekliyorum
kutu: e 400 100 200 k3 | 7 | hem geç hem ıslak
kutu: f 540 215 190 k2 | 3, 4 ve 9 | ezik, kırık, yırtık
yazi: 540 285 | hasarla ilgili olanlar
```

## Uzaklığı ölçmek

`VECTOR_DISTANCE` iki dizinin ne kadar ayrı olduğunu söyler. 0 aynı yön demektir, sayı büyüdükçe benzerlik azalır.

```sahne "Paketim nerede kaldı?" sorusuna en yakın üç yorum
SELECT   yorum_id,
         ROUND(VECTOR_DISTANCE(anlam,
               VECTOR('[1, 0, 0.1]'), COSINE), 3) AS uzaklik,
         metin
FROM     yorum
ORDER BY uzaklik
FETCH FIRST 3 ROWS ONLY
=== Sorunun vektörü
isik: VECTOR('[1, 0, 0.1]')
Soru da aynı yolla sayıya çevrilir. Bu soru gecikmeyle ilgili, biraz da kuryeyle.
--- Aranan
SELECT 'Paketim nerede kaldı?' AS soru, 1 AS gecikme, 0 AS hasar, 0.1 AS kurye
=== Her satırla uzaklık
isik: ROUND(VECTOR_DISTANCE(anlam, || VECTOR('[1, 0, 0.1]'), COSINE), 3) AS uzaklik
Sorunun vektörü dokuz yorumun her biriyle karşılaştırılır. 9 numara yalnızca hasarla ilgili, uzaklığı 1.
--- Uzaklıklar
SELECT yorum_id, ROUND(VECTOR_DISTANCE(anlam, VECTOR('[1, 0, 0.1]'), COSINE), 3) AS uzaklik, metin FROM yorum ORDER BY yorum_id
=== En yakınlar
isik: ORDER BY uzaklik || FETCH FIRST 3 ROWS ONLY
Küçükten büyüğe sıralanır, ilk üçü alınır. "Geç" kelimesi hiç geçmeyen 2 ve 8 de listede.
--- Sonuç
sonuc
```

Üç ölçü en çok kullanılanlar:

| Ölçü | Kısa yazımı | Neye bakar |
|---|---|---|
| `COSINE` | `a <=> b` | yalnızca yöne. Metin için olağan seçim |
| `EUCLIDEAN` | `a <-> b` | iki nokta arasındaki düz mesafeye |
| `DOT` | `a <#> b` | yön ve büyüklüğe birlikte |

```sql ad="Aynı yön, farklı büyüklük"
SELECT ROUND(VECTOR('[1, 0]') <=> VECTOR('[5, 0]'), 3) AS cosine,
       ROUND(VECTOR('[1, 0]') <-> VECTOR('[5, 0]'), 3) AS euclidean;
```

Hangisini kullanacağını embedding modelinin belgesi söyler. Bilmiyorsan metinde `COSINE` ile başla.

```tahmin
5 numara "Kurye kapıyı çalmadan gitmiş" diyor, 6 numara "Kurye çok nazikti". Biri şikâyet, öbürü teşekkür. 5'e en yakın yorumlar arasında 6 çıkar mı?
- Hayır, anlamları birbirinin tersi
* Evet, ikisi de kuryeden söz ediyor
- Sorgu hata verir, zıt anlamlar karşılaştırılamaz
> Vektör arama "aynı konudan söz edeni" bulur. Övgüyü yergiden ayırmak ayrı bir iştir. Gerçek modellerde de zıt cümleler sık sık birbirine yakın çıkar.
```

```sql ad="5 numaraya en yakın üç yorum"
SELECT yorum_id,
       ROUND(anlam <=> (SELECT anlam FROM yorum WHERE yorum_id = 5), 3) AS uzaklik,
       metin
FROM   yorum
WHERE  yorum_id <> 5
ORDER  BY uzaklik
FETCH  FIRST 3 ROWS ONLY;
```

## Filtre ve JOIN ile birlikte

Vektörü ayrı bir üründe değil Oracle'da tutmanın asıl kazancı bu: arama, bildiğin SQL'in bir parçası. "Gecikmeden yakınanlar kim, kargoları gerçekten geç mi kalmış?"

```sql
SELECT m.ad AS musteri, y.metin,
       ROUND(y.anlam <=> VECTOR('[1, 0, 0]'), 3) AS uzaklik,
       CASE WHEN g.teslim_tarihi IS NULL                THEN g.durum
            WHEN TRUNC(g.teslim_tarihi) > g.soz_tarihi  THEN 'geç teslim'
            ELSE 'zamanında' END AS gercekte
FROM   yorum y
JOIN   gonderi g ON g.gonderi_id = y.gonderi_id
JOIN   musteri m ON m.musteri_id = g.gonderen_id
WHERE  y.anlam <=> VECTOR('[1, 0, 0]') < 0.4
ORDER  BY uzaklik;
```

> [!dikkat] FETCH FIRST her zaman bir şey getirir
> Sorunla ilgisiz bile olsa en yakın 3 satır vardır. `WHERE uzaklık < eşik` koymazsan "en az kötü olanı" cevap diye gösterirsin. Eşik modele göre değişir, kendi verinde deneyerek bulunur.

## Yapay zekâ olmadan: benzer müşteriler

Vektör yalnızca metin için değildir. Bir şeyi birkaç sayıyla anlatabiliyorsan benzerini de bulabilirsin. Müşterinin kargo alışkanlığı üç oran olsun: standart, hızlı, aynı gün.

```sql
CREATE TABLE aliskanlik AS
SELECT t.*, TO_VECTOR(JSON_ARRAY(standart, hizli, ayni_gun), 3, FLOAT32) AS oranlar
FROM  (SELECT gonderen_id AS musteri_id,
              ROUND(AVG(CASE hizmet WHEN 'STANDART' THEN 1 ELSE 0 END), 2) AS standart,
              ROUND(AVG(CASE hizmet WHEN 'HIZLI'    THEN 1 ELSE 0 END), 2) AS hizli,
              ROUND(AVG(CASE hizmet WHEN 'AYNI_GUN' THEN 1 ELSE 0 END), 2) AS ayni_gun
       FROM   gonderi
       GROUP  BY gonderen_id
       HAVING COUNT(*) >= 3) t;

SELECT m.ad, a.standart, a.hizli, a.ayni_gun,
       ROUND(a.oranlar <-> d.oranlar, 3) AS uzaklik
FROM   aliskanlik d
JOIN   aliskanlik a ON a.musteri_id <> d.musteri_id
JOIN   musteri m    ON m.musteri_id = a.musteri_id
WHERE  d.musteri_id = 1
ORDER  BY uzaklik
FETCH  FIRST 4 ROWS ONLY;
```

Defne Kitabevi'ne hızlı kargo kampanyası tuttuysa sırada kimin olduğunu gördün. `JSON_ARRAY` burada küçük bir hile: ondalık ayracını oturumun dilinden bağımsız olarak hep nokta yazar.

Sayılar aynı ölçekte olmalı. Oranların yanına kilogramı ham haliyle koysaydın uzaklığı tek başına kilogram belirlerdi.

## On binlerce vektör: index

Dokuz yorumda her satıra bakmak bedava. Elli bin satır üretelim:

```sql
CREATE TABLE yigin (no NUMBER PRIMARY KEY, v VECTOR(8, FLOAT32));

BEGIN DBMS_RANDOM.SEED(26); END;
/

INSERT INTO yigin
SELECT no, TO_VECTOR(JSON_ARRAYAGG(x))
FROM  (SELECT CEIL(LEVEL / 8) AS no, ROUND(DBMS_RANDOM.VALUE(-1, 1), 3) AS x
       FROM dual CONNECT BY LEVEL <= 400000)
GROUP  BY no;

COMMIT;

CREATE VECTOR INDEX yigin_v_ix ON yigin (v)
  ORGANIZATION NEIGHBOR PARTITIONS
  DISTANCE COSINE
  WITH TARGET ACCURACY 90;
```

[[45]]. bölümdeki index değerleri sıraya dizerdi. Vektörlerin sırası olmaz, o yüzden bu index onları **kümelere** ayırır ve her kümenin merkezini saklar:

```cizim Yalnızca yakın kümelere bakmak
boyut: 760 250
kutu: s 20 95 150 k1 | aranan vektör
kutu: m 250 70 190 k4 | merkezler | her kümeden bir nokta | hepsine bakılır
kutu: k1 530 20 200 g2 | küme 12 | okunur
kutu: k2 530 95 200 g2 | küme 87 | okunur
kutu: k3 530 170 200 bos | öbür kümeler | hiç açılmaz
ok: s m
ok: m k1
ok: m k2
ok: m k3 kesik
```

Bu kısayolun bir bedeli var: aranan vektörün gerçek komşusu yan kümede kalmış olabilir. Bu yüzden index yalnızca sen **`APPROX`** (yaklaşık) dersen kullanılır:

```sql
SELECT no, ROUND(v <=> VECTOR('[1,0,0,0,0,0,0,0]'), 3) AS uzaklik
FROM   yigin
ORDER  BY v <=> VECTOR('[1,0,0,0,0,0,0,0]')
FETCH  APPROX FIRST 5 ROWS ONLY WITH TARGET ACCURACY 90;
```

Yaklaşık arama ne kadar kaçırıyor? En yakın 100 satırı iki yolla bulup ortak olanları sayalım:

```sql
WITH kesin AS (
  SELECT no FROM yigin
  ORDER  BY v <=> VECTOR('[1,0,0,0,0,0,0,0]')
  FETCH  FIRST 100 ROWS ONLY),
dusuk AS (
  SELECT no FROM yigin
  ORDER  BY v <=> VECTOR('[1,0,0,0,0,0,0,0]')
  FETCH  APPROX FIRST 100 ROWS ONLY WITH TARGET ACCURACY 20),
yuksek AS (
  SELECT no FROM yigin
  ORDER  BY v <=> VECTOR('[1,0,0,0,0,0,0,0]')
  FETCH  APPROX FIRST 100 ROWS ONLY WITH TARGET ACCURACY 95)
SELECT (SELECT COUNT(*) FROM kesin JOIN dusuk  USING (no)) AS "hedef 20",
       (SELECT COUNT(*) FROM kesin JOIN yuksek USING (no)) AS "hedef 95";
```

Sendeki sayılar biraz farklı çıkabilir, çünkü kümeler index her kurulduğunda yeniden seçilir. Hedef de bir söz değil, Oracle'ın kaç küme açacağını belirleyen bir tahmindir.

Hedefi düşürünce daha az küme açılır, daha hızlı biter ve daha çok komşu kaçar. Hangi noktada duracağın bir iş kararı: "benzer ürünler" kutusunda 80 yeter, sahtekârlık aramasında yetmez.

> [!bilgi] Bellekte çalışan ikinci index türü: HNSW
> `ORGANIZATION INMEMORY NEIGHBOR GRAPH` vektörleri bir komşuluk ağı olarak **bellekte** tutar. Çoğu zaman daha hızlıdır ama yer ayrılmasını ister ve bunun için veritabanı yeniden başlar. Aşağıdaki komutları ayrı bir kurulumda denedik, kendi kurulumunda çalıştırmak zorunda değilsin.

```sql goster
-- SYS ile, CDB'de. Sonra veritabanı yeniden başlatılır.
ALTER SYSTEM SET vector_memory_size = 200M SCOPE = SPFILE;

CREATE VECTOR INDEX yigin_v_hnsw ON yigin (v)
  ORGANIZATION INMEMORY NEIGHBOR GRAPH
  DISTANCE COSINE
  WITH TARGET ACCURACY 95;
```

## Embedding nereden gelir

Üç yol var. Hepsinde kural aynı: **satırları ve soruyu aynı model** çevirir. İki ayrı modelin sayıları karşılaştırılamaz.

| Yol | Nasıl |
|---|---|
| Model veritabanının içinde | ONNX biçimindeki model `DBMS_VECTOR.LOAD_ONNX_MODEL` ile yüklenir, `VECTOR_EMBEDDING` ile çağrılır. Metin dışarı çıkmaz |
| Dışarıdaki bir servis | `DBMS_VECTOR.UTL_TO_EMBEDDING`, servisin adresi ve anahtarıyla çağrılır |
| Uygulaman | Modeli .NET ya da Python tarafında çalıştırır, sonucu parametre olarak yollarsın |

```sql goster
-- Model yüklendikten sonra. Bu adımı burada çalıştırmadık, bir model dosyası ister.
SELECT   yorum_id, metin
FROM     yorum
ORDER BY VECTOR_DISTANCE(anlam, VECTOR_EMBEDDING(modelim USING :soru AS data), COSINE)
FETCH FIRST 3 ROWS ONLY;
```

Türkçe metin için modelin Türkçe bildiğinden emin ol. Yalnızca İngilizceyle eğitilmiş model hata vermez, kötü sonuç verir.

Uzun belge tek vektöre sığmaz, önce parçalanır. Bunu `VECTOR_CHUNKS` yapar:

```sql
SELECT chunk_offset AS yer, chunk_text AS parca
FROM   VECTOR_CHUNKS('Paket ezik ya da ıslaksa kuryenin yanında tutanak tutulur ve fotoğraf çekilir. Söz verilen günü geçen kargonun ücreti müşteri isterse iade edilir.'
                     BY WORDS MAX 12 OVERLAP 0 SPLIT BY SPACE);
```

Kendi belgelerinden cevap veren sohbet robotlarının (**RAG**) veritabanı tarafı budur:

```cizim Belgeden cevap
boyut: 860 130
kutu: a 10 35 160 k1 | soru | kullanıcıdan
kutu: b 235 35 160 k2 | vektör | aynı modelle
kutu: c 460 35 170 k4 | en yakın parçalar | bu bölümdeki sorgu
kutu: d 695 35 155 k3 | dil modeli | cevabı yazar
ok: a b
ok: b c
ok: c d
```

> [!is] Yetki burada da geçerli
> Robotun bulduğu parça, soruyu soranın görmemesi gereken bir belgeden gelebilir. Arama sorgusu Oracle'da çalıştığı için [[55]]. bölümdeki satır güvenliği ona da uygulanır. Belgeleri ayrı bir vektör ürününe kopyalarsan bu korumayı orada baştan kurman gerekir.

## Alıştırmalar

```alistirma 58.1 Kırık fincana benzeyenler
soru:
Hazır `odev_58_yorum(yorum_id, metin, anlam)` tablosunda, **4 numaralı yoruma** anlamca en yakın 3 yorumu getir. Uzaklık ölçüsü `COSINE`. 4'ün kendisi listede olmasın. Sütunlar: `yorum_id`, `metin`. En yakın en üstte.
ipucu: Yorumları 4 numaranın vektörüne uzaklığa göre sırala, ilk üçü al. 4'ün kendisini sıralamadan önce çıkar.
ipucu: `ORDER BY VECTOR_DISTANCE(anlam, (SELECT anlam FROM odev_58_yorum WHERE yorum_id = 4), COSINE) FETCH FIRST 3 ROWS ONLY`
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_58_yorum PURGE;
CREATE TABLE odev_58_yorum (yorum_id NUMBER PRIMARY KEY, metin VARCHAR2(200), anlam VECTOR(3, FLOAT32));
INSERT INTO odev_58_yorum VALUES
  (1, 'Kargom üç gün geç geldi.', '[0.9,0,0.1]'),
  (2, 'Söz verilen günde ortada yoktu, hâlâ bekliyorum.', '[0.8,0,0.2]'),
  (3, 'Kutunun köşesi ezilmişti.', '[0,0.9,0.1]'),
  (4, 'Fincanlardan ikisi kırık çıktı.', '[0.1,0.9,0]'),
  (5, 'Kurye kapıyı çalmadan gitmiş.', '[0.3,0,0.8]'),
  (6, 'Kurye çok nazikti, paketi yukarı kadar taşıdı.', '[0,0.1,0.9]'),
  (7, 'Hem geç geldi hem ıslanmıştı.', '[0.7,0.7,0]'),
  (8, 'Telefonu açmadılar, saatlerce evde oturdum.', '[0.6,0,0.6]'),
  (9, 'Paket yırtılmış, içinden parça düşmüş.', '[0,1,0]');
COMMIT;
cozum:
SELECT yorum_id, metin
FROM   odev_58_yorum
WHERE  yorum_id <> 4
ORDER  BY VECTOR_DISTANCE(anlam, (SELECT anlam FROM odev_58_yorum WHERE yorum_id = 4), COSINE)
FETCH  FIRST 3 ROWS ONLY;
aciklama:
Bir satırın en yakını her zaman kendisidir, uzaklığı 0 olur. "Buna benzeyenler" sorgularında kendisini dışarıda bırakmayı unutma.
ek:
INSERT INTO odev_58_yorum VALUES (10, 'Bardak çatlamış geldi.', '[0.12,0.9,0]');
INSERT INTO odev_58_yorum VALUES (11, 'Tabaklar tuzla buz, vazo da kırık.', '[0.3,2.7,0]');
yanlis: Yorumun kendisini de getirmek
SELECT yorum_id, metin FROM odev_58_yorum ORDER BY VECTOR_DISTANCE(anlam, (SELECT anlam FROM odev_58_yorum WHERE yorum_id = 4), COSINE) FETCH FIRST 3 ROWS ONLY;
yanlis: En uzakları getirmek
SELECT yorum_id, metin FROM odev_58_yorum WHERE yorum_id <> 4 ORDER BY VECTOR_DISTANCE(anlam, (SELECT anlam FROM odev_58_yorum WHERE yorum_id = 4), COSINE) DESC FETCH FIRST 3 ROWS ONLY;
dogru: Kısa işaretle ve kendisiyle birleştirerek
SELECT y.yorum_id, y.metin
FROM   odev_58_yorum y JOIN odev_58_yorum d ON d.yorum_id = 4 AND y.yorum_id <> d.yorum_id
ORDER  BY y.anlam <=> d.anlam
FETCH  FIRST 3 ROWS ONLY;
```

```alistirma 58.2 Yorumları etiketle
soru:
`odev_58_konu(konu, merkez)` tablosunda üç konunun merkezi var: Gecikme, Hasar, Kurye. `odev_58_y(yorum_id, anlam)` tablosundaki **her yorumu en yakın konuyla** etiketle. Uzaklık ölçüsü `COSINE`. Sütunlar: `yorum_id`, `konu`.
ipucu: Her yorumu bütün konularla eşleştir, yorum başına uzaklığa göre numarala, 1 numarayı al.
ipucu: `ROW_NUMBER() OVER (PARTITION BY y.yorum_id ORDER BY VECTOR_DISTANCE(k.merkez, y.anlam, COSINE))`. Bölümde gördüğün `CROSS APPLY` ile de olur.
hazirlik:
DROP TABLE IF EXISTS odev_58_y PURGE;
DROP TABLE IF EXISTS odev_58_konu PURGE;
CREATE TABLE odev_58_konu (konu VARCHAR2(20) PRIMARY KEY, merkez VECTOR(3, FLOAT32));
INSERT INTO odev_58_konu VALUES ('Gecikme', '[1,0,0.1]'), ('Hasar', '[0.1,1,0]'), ('Kurye', '[0.1,0,1]');
CREATE TABLE odev_58_y (yorum_id NUMBER PRIMARY KEY, anlam VECTOR(3, FLOAT32));
INSERT INTO odev_58_y VALUES (1,'[0.9,0,0.1]'), (2,'[0.8,0,0.2]'), (3,'[0,0.9,0.1]'), (4,'[0.1,0.9,0]'), (5,'[0.3,0,0.8]'), (6,'[0,0.1,0.9]'), (7,'[0.6,0.7,0]'), (8,'[0.6,0,0.5]'), (9,'[0,1,0]');
COMMIT;
cozum:
SELECT y.yorum_id, k.konu
FROM   odev_58_y y
CROSS  APPLY (SELECT konu
              FROM   odev_58_konu
              ORDER  BY VECTOR_DISTANCE(merkez, y.anlam, COSINE)
              FETCH  FIRST 1 ROW ONLY) k;
aciklama:
`CROSS APPLY`, içteki sorguyu her yorum için bir kere çalıştırdı ([[13]]. bölüm). Hiç kural yazmadan yorumları sınıflandırdın. 7 ve 8 numara iki konuya birden yakın. Gerçek bir işte ikinci sıradaki konu çok yakınsa ikisini de yazmak daha dürüst olur.
ek:
INSERT INTO odev_58_konu VALUES ('İade', '[1,1,0]');
INSERT INTO odev_58_y VALUES (10, '[0.1,0.2,0.9]');
INSERT INTO odev_58_y VALUES (11, '[0.5,0.5,0.1]');
yanlis: Bütün yorumlara aynı konuyu yazmak
SELECT yorum_id, (SELECT konu FROM odev_58_konu FETCH FIRST 1 ROW ONLY) AS konu FROM odev_58_y;
yanlis: Yorum başına bütün konuları getirmek
SELECT y.yorum_id, k.konu FROM odev_58_y y CROSS JOIN odev_58_konu k;
dogru: ROW_NUMBER ile
SELECT yorum_id, konu
FROM  (SELECT y.yorum_id, k.konu,
              ROW_NUMBER() OVER (PARTITION BY y.yorum_id ORDER BY VECTOR_DISTANCE(k.merkez, y.anlam, COSINE)) AS sira
       FROM odev_58_y y CROSS JOIN odev_58_konu k)
WHERE  sira = 1;
dogru: MIN … KEEP ile
SELECT y.yorum_id, MIN(k.konu) KEEP (DENSE_RANK FIRST ORDER BY y.anlam <=> k.merkez) AS konu
FROM odev_58_y y CROSS JOIN odev_58_konu k GROUP BY y.yorum_id;
```

```alistirma 58.3 Yalnızca gerçekten benzeyenler
soru:
`odev_58_m(musteri_id, ad, oranlar)` tablosunda müşterilerin kargo alışkanlıkları var. Aralarındaki `EUCLIDEAN` uzaklık **0,15'ten küçük** olan müşteri çiftlerini getir. Her çift bir kez görünsün, küçük numaralı olan `ad1`, öbürü `ad2` olsun.
ipucu: Tabloyu kendisiyle birleştir ([[10]]. bölüm). Hem müşterinin kendisini hem ters çifti elemek için numaraları karşılaştır.
ipucu: `a.musteri_id < b.musteri_id` ve `VECTOR_DISTANCE(a.oranlar, b.oranlar, EUCLIDEAN) < 0.15`
hazirlik:
DROP TABLE IF EXISTS odev_58_m PURGE;
CREATE TABLE odev_58_m AS
SELECT g.gonderen_id AS musteri_id, m.ad, TO_VECTOR(JSON_ARRAY(ROUND(AVG(CASE hizmet WHEN 'STANDART' THEN 1 ELSE 0 END), 2), ROUND(AVG(CASE hizmet WHEN 'HIZLI' THEN 1 ELSE 0 END), 2), ROUND(AVG(CASE hizmet WHEN 'AYNI_GUN' THEN 1 ELSE 0 END), 2)), 3, FLOAT32) AS oranlar
FROM gonderi g JOIN musteri m ON m.musteri_id = g.gonderen_id GROUP BY g.gonderen_id, m.ad HAVING COUNT(*) >= 3;
cozum:
SELECT a.ad AS ad1, b.ad AS ad2
FROM   odev_58_m a
JOIN   odev_58_m b ON a.musteri_id < b.musteri_id
WHERE  VECTOR_DISTANCE(a.oranlar, b.oranlar, EUCLIDEAN) < 0.15;
aciklama:
Eşik sayesinde benzeri olmayan müşteri listeye hiç girmedi. `FETCH FIRST` ile yazsaydın herkese zorla bir benzer bulunurdu.
ek:
INSERT INTO odev_58_m VALUES (951, 'Zeynep Ak', '[0.5,0.1,0.4]');
INSERT INTO odev_58_m VALUES (952, 'Ali Zor', '[0.52,0.08,0.4]');
yanlis: Her çifti iki kez yazmak
SELECT a.ad AS ad1, b.ad AS ad2 FROM odev_58_m a JOIN odev_58_m b ON a.musteri_id <> b.musteri_id WHERE VECTOR_DISTANCE(a.oranlar, b.oranlar, EUCLIDEAN) < 0.15;
yanlis: COSINE ile ölçmek
SELECT a.ad AS ad1, b.ad AS ad2 FROM odev_58_m a JOIN odev_58_m b ON a.musteri_id < b.musteri_id WHERE VECTOR_DISTANCE(a.oranlar, b.oranlar, COSINE) < 0.15;
yanlis: Çiftleri numaraya değil ada göre dizmek
SELECT a.ad AS ad1, b.ad AS ad2 FROM odev_58_m a JOIN odev_58_m b ON a.ad < b.ad WHERE VECTOR_DISTANCE(a.oranlar, b.oranlar, EUCLIDEAN) < 0.15;
dogru: Kısa işaretle
SELECT a.ad AS ad1, b.ad AS ad2 FROM odev_58_m a, odev_58_m b WHERE b.musteri_id > a.musteri_id AND a.oranlar <-> b.oranlar < 0.15;
```
