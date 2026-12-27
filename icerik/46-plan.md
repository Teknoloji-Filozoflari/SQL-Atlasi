---
no: 46
ad: Çalışma planını okumak
kisim: 6
ozet: Oracle'ın sorgunu hangi yoldan çalıştırdığını görmek, planı doğru sırayla okumak ve işin nerede uzadığını bulmak.
---
SQL'de **ne** istediğini yazarsın, **nasıl** yapılacağını Oracle seçer. Bu seçimi yapan parçanın adı **optimizer**. Verdiği karar da **çalışma planı**dır (execution plan). Yavaş bir sorguya bakarken tahmin yürütme, planı oku.

Bu bölümde de 200 bin satırlık `arsiv` tablosunu kullanacağız. Önceki bölümden duruyorsa yine de aşağıdakini çalıştır ki index'lerimiz aynı olsun:

```sql ad="Arşiv tablosu ve iki index"
DROP TABLE IF EXISTS arsiv PURGE;

CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;

CREATE UNIQUE INDEX arsiv_takip_ux ON arsiv (takip_no);
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);
```

## Planı görmenin üç yolu

**DBeaver'da:** imleci sorgunun üstüne getir, `Ctrl+Shift+E`. Plan ağaç olarak açılır.

**SQL ile, çalıştırmadan:** `EXPLAIN PLAN` sorguyu çalıştırmaz, yalnızca planını hazırlar. İkinci satır da onu yazdırır.

```sql satir=40
EXPLAIN PLAN FOR
SELECT m.ad, a.takip_no, a.ucret
FROM   musteri m
JOIN   arsiv   a ON a.musteri_id = m.musteri_id
WHERE  m.sehir = 'Ankara';

SELECT * FROM DBMS_XPLAN.DISPLAY(format => 'BASIC +ROWS +COST +PREDICATE');
```

Bunların ikisi de **tahmindir**. `Rows` sütunu Oracle'ın beklediği satır sayısıdır, gerçekte gelen değil.

**SQL ile, çalıştırıp ölçerek:** asıl işe yarayan budur. Sorguya `gather_plan_statistics` ipucunu ve sonradan bulabilmek için bir işaret koyarsın, çalıştırırsın, sonra Oracle'ın belleğinden gerçek planı istersin:

```sql satir=40
SELECT /*+ gather_plan_statistics */ /* plan46 */
       m.ad, COUNT(*) AS adet, SUM(a.ucret) AS toplam
FROM   musteri m
JOIN   arsiv   a ON a.musteri_id = m.musteri_id
WHERE  m.sehir = 'Ankara'
GROUP  BY m.musteri_id, m.ad;

SELECT p.*
FROM   v$sql s
CROSS  APPLY DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST') p
WHERE  s.sql_text LIKE 'SELECT /*+ gather_plan_statistics */ /* plan46 */%';
```

`v$sql` sorgunun numarasını bulur, `CROSS APPLY` o numarayı fonksiyona verip dönen satırları yanına koyar ([[13]]. bölüm).

| Sütun | Anlamı | Bu sayfada |
|---|---|---|
| `Starts` | satır kaç kez çalıştı | Kez |
| `E-Rows` | **bir** çalışmada beklenen satır (estimated) | Tahmin |
| `A-Rows` | bütün çalışmalarda gelen satır (actual) | Gerçek |
| `Buffers` | okunan blok, altındakiler dahil | Blok |
| `A-Time` | geçen süre, altındakiler dahil | |

> [!bilgi] DBeaver yalnızca ilk 200 satırı çeker
> Uzun sonuçlu bir sorguda `A-Rows` bu yüzden eksik görünür. Ölçmek istediğin sorguyu `SELECT COUNT(*) FROM (…)` ile sarmak bir çözüm, ama planı değiştirebilir. Sonuç tablosunda `Ctrl+End` ile sona gitmek hepsini çeker.

## Hangi sırayla okunur?

Plan bir ağaçtır, girinti kimin kime çalıştığını gösterir. İki kural yeter:

1. **Çocuk, ebeveynden önce iş yapar.** İçerideki satır üretir, dıştaki alır.
2. **Kardeşlerde üstteki önce başlar.**

Yani en üstten başlayıp hep ilk çocuğa inersin, inecek yer kalmayınca durduğun satır ilk çalışandır. İleri düğmesine bastıkça sırayı izle:

```plan Şube başına iade sayısı
SELECT s.ad, COUNT(*) AS adet, SUM(a.ucret) AS toplam
FROM   sube  s
JOIN   arsiv a ON a.sube_id = s.sube_id
WHERE  a.durum = 'IADE'
GROUP  BY s.ad
ORDER  BY adet DESC
===
5: En içteki ilk çocuk bu. On şube okunuyor.
4: `VIEW`, Oracle'ın kendi kurduğu ara sonuç. Adını da kendisi uydurdu. Böyle isimler görünce şaşırma, sorgunu kendi içinde yeniden yazmıştır.
6: Şimdi kardeşi: arşivin tamamı okunuyor, iadeler dışındakiler eleniyor. 200 bin satırdan 4 bini kaldı. Tahminle gerçeğin arasındaki farka dikkat et, birazdan döneceğiz.
3: İki liste `sube_id` üzerinden birleştiriliyor.
2: Şube adına göre gruplanıyor, 4 bin satır 6 satıra iniyor.
1: `ORDER BY`. Altı satırı sıralamak bedava sayılır.
```

```tahmin
Bu planda **ilk** satır üreten hangisidir?
~~~
0 SELECT STATEMENT
1   HASH JOIN
2     TABLE ACCESS FULL MUSTERI
3     TABLE ACCESS BY INDEX ROWID GONDERI
4       INDEX RANGE SCAN GONDERI_TARIH_IX
~~~
- 4, çünkü en içerideki o
* 2, çünkü ilk çocuk o
- 1, çünkü en üstte
> En içeriden başlanmaz, **ilk çocuktan** başlanır. 1 numaranın ilk çocuğu 2, onun da çocuğu yok. Önce müşteriler okunur. Sonra kardeşe geçilir, orada da önce 4, sonra 3 çalışır.
```

## Aranan ve elenen

Bir koşul planda iki yerden birinde görünür, farkı büyüktür:

- **Access** (sayfada "Aranan"): doğrudan o satırlara gidildi. Fazladan bir şey okunmadı.
- **Filter** (sayfada "Elenen"): satır önce okundu, sonra koşula uymadığı için atıldı.

"Elenen" kendi başına kötü değil. Ama binlerce satır okunup üç tanesi kalıyorsa, o koşulun bir index'te "aranan" olması gerekirdi.

## Birleştirmenin üç yolu

`JOIN` yazarsın, Oracle bunu üç yöntemden biriyle yapar. Hepsi aynı sonucu verir, masrafları çok farklıdır.

**Nested loops**, iç içe döngüdür: bir taraftan bir satır al, ötekinde karşılığını bul, sonrakine geç. Az satırla başlayıp karşı tarafta index varsa rakipsizdir.

```plan Nested loops: az satır, index'li karşı taraf
SELECT m.ad, a.takip_no, a.ucret
FROM   musteri m
JOIN   arsiv   a ON a.musteri_id = m.musteri_id
WHERE  m.sehir = 'Ankara'
===
3: Dış taraf: Ankara'daki üç müşteri.
4: **Kez** sütunu 3. Her müşteri için index'e bir kez girildi ve o müşterinin adresleri toplandı.
2: Müşteriler adreslerle eşleşti, tabloya henüz gidilmedi.
5: Şimdi her adres için tablodan satır alınıyor: 130 adres, 130 kez. İki tane `NESTED LOOPS` görmenin sebebi bu. Oracle adresleri önce toplayıp tabloya topluca gitmeyi seviyor.
1: Sonuç: 130 satır.
```

**Hash join**, küçük taraftan bellekte bir arama tablosu kurar, sonra büyük tarafı **bir kere** okuyup her satırı orada arar. Çok satır birleşecekse kazanan genellikle budur.

```plan Hash join: iki tarafı da birer kez oku
SELECT s.ad, a.takip_no
FROM   sube  s
JOIN   arsiv a ON a.sube_id = s.sube_id
===
2: Küçük taraf okunup bellekte `sube_id`'ye göre bir arama tablosu kuruluyor.
3: Büyük taraf baştan sona bir kere okunuyor.
1: Her satır bellekteki tabloda aranıyor. 200 bin satır için 200 bin index girişi yapmaktan çok daha ucuz.
```

**Merge join**, iki tarafı da sıralar ve fermuar gibi birleştirir. Taraflar zaten sıralıysa ya da koşul `=` değil de aralık ise karşına çıkar.

| | Nested loops | Hash join | Merge join |
|---|---|---|---|
| Ne zaman | az satır, karşıda index | çok satır, eşitlik koşulu | sıralı veri ya da aralık koşulu |
| Ne harcar | her satır için blok okuma | bellek | sıralama |
| Tehlikesi | az sanılan satır çok çıkarsa felaket | bellek yetmezse diske taşar | iki sıralama |

`LEFT JOIN` planda `OUTER`, `EXISTS` ve `IN` çoğu zaman `SEMI`, `NOT EXISTS` ise `ANTI` ekiyle görünür: `HASH JOIN OUTER`, `NESTED LOOPS SEMI`, `HASH JOIN ANTI`.

## İç içe SELECT planda ne olur?

İç içe yazdığın sorgunun gerçekten iç içe çalışacağını sanma. Optimizer elinden geliyorsa onu açar, düz bir birleştirmeye çevirir:

```plan NOT IN birleştirmeye dönüştü
SELECT ad
FROM   musteri
WHERE  musteri_id NOT IN (SELECT gonderen_id FROM gonderi)
===
3: Müşteriler, birincil anahtar index'i üzerinden **sıralı** okunuyor.
2: Adları için tabloya gidiliyor.
5: Kargolar bir kere okunuyor.
4: Gönderenler sıralanıp tekrarları atılıyor. **Kez** 18 görünüyor ama tablo yalnızca bir kere okundu, sonraki 17'sinde sıralanmış listeye bakıldı.
1: `ANTI`: karşılığı **olmayanlar** kalıyor. Alt sorgu ortada yok, birleştirmeye dönüştü.
```

Açamadığında ise alt sorgu dış satırlar için tekrar tekrar çalışır:

```plan Bağlı alt sorgu tekrar tekrar çalışıyor
SELECT ad, soyad, maas
FROM   calisan c
WHERE  maas > (SELECT AVG(maas)
               FROM   calisan
               WHERE  sube_id = c.sube_id)
===
2: 26 çalışan okunuyor.
4: Her şube için ortalama yeniden hesaplanıyor. **Kez** 9: Oracle aynı şubeyi ikinci kez sormuyor, sonucu aklında tutuyor. O yüzden 26 değil 9.
3: Ortalama.
1: `FILTER`: dış satır, alt sorgunun cevabıyla karşılaştırılıyor. `FILTER` altında iki çocuk görürsen ikincisi döngüdedir.
```

26 satırda bunun önemi yok. Dış taraf milyon satır ve milyon farklı değer olsaydı alt sorgu bir milyon kez çalışırdı. Böyle bir planda çare, alt sorguyu gruplanmış bir `JOIN`'e ya da `AVG(…) OVER (PARTITION BY …)`'e çevirmektir ([[18]]. bölüm). Oracle'ın bu tür çevirileri ne zaman yapıp ne zaman yapamadığı [[75]]. bölümün konusu.

## OR planda ne olur?

`OR`'un iki yanı da index'le aranabiliyorsa Oracle ikisini ayrı ayrı arayıp birleştirebilir:

```plan İki index birden
SELECT * FROM arsiv
WHERE  takip_no = 'AR00000001'
OR     musteri_id = 42
===
5: Müşterinin adresleri bir index'ten geliyor.
4: Adresler bitmap'e, yani "bu satır var, bu satır yok" listesine çevriliyor.
7: Takip numarasının adresi öteki index'ten.
6: O da listeye çevriliyor.
3: İki liste `OR`'lanıyor. İkisinde de olan satır bir kez sayılıyor.
2: Liste yeniden adrese dönüyor.
1: Tabloya yalnızca bu adresler için gidiliyor.
```

Yanlardan **birinin** index'i yoksa bütün tablo okunur, ötekinin index'i de boşa gider:

```plan Bir yanı index'siz OR
SELECT * FROM arsiv
WHERE  musteri_id = 42
OR     fis_no = '623456'
===
1: `fis_no` için index yok. Onu bulmak zaten bütün tabloyu okumayı gerektiriyor, o arada müşteri koşuluna da bakılıyor.
```

## Sorunu nerede ararsın?

Plana bakarken şu üç soruyu sor:

1. **Tahmin ile gerçek nerede ayrılıyor?** Yukarıdaki iade sorgusunda Oracle 66.667 satır bekledi, 4 bin geldi. Optimizer bütün kararlarını bu tahminlere göre verir. Tahmin yüz kat yanılıyorsa seçtiği yol da büyük ihtimalle yanlıştır. Sebebi ve çaresi [[47]]. ve [[76]]. bölümlerde.
2. **Çok okunup az kalan bir yer var mı?** Bir satır 200 bin okuyup 5 veriyorsa orada bir index düşün.
3. **Kez sütunu nerede büyük?** Tek başına ucuz bir iş, yüz bin kez yapılınca pahalıdır.

> [!dikkat] Cost sütununa takılma
> `Cost`, optimizer'ın kendi içinde seçenekleri kıyaslamak için kullandığı bir puandır. İki farklı sorgunun `Cost`'unu karşılaştırıp "bu daha hızlı" diyemezsin. Karşılaştıracaksan okunan bloğa ve süreye bak.

```alistirma 46.1 Üç tarama yerine bir
soru:
Şu rapor şube başına kayıp, iade ve toplam ciroyu gösteriyor. Planına bakarsan `arsiv` tablosunun **üç kere** baştan sona okunduğunu görürsün:

~~~
SELECT s.sube_id, s.ad,
       (SELECT COUNT(*) FROM arsiv a
        WHERE  a.sube_id = s.sube_id AND a.durum = 'KAYIP') AS kayip,
       (SELECT COUNT(*) FROM arsiv a
        WHERE  a.sube_id = s.sube_id AND a.durum = 'IADE')  AS iade,
       (SELECT SUM(a.ucret) FROM arsiv a
        WHERE  a.sube_id = s.sube_id)                       AS ciro
FROM   sube s;
~~~

Aynı sonucu `arsiv`'i **bir kere** okuyarak veren görünümü `sube_ozeti` adıyla kaydet. Arşivde hiç kaydı olmayan şubeler de listede kalsın: `kayip` ve `iade` 0 olsun, `ciro` boş kalabilir.
ipucu: Tabloyu bir kere `LEFT JOIN` ile bağla, sonra şubeye göre grupla. Kayıp ve iadeyi aynı gruptan ayrı ayrı say.
ipucu: `COUNT(CASE WHEN a.durum = 'KAYIP' THEN 1 END)`, iade için bir tane daha, ciro için `SUM(a.ucret)`
tur: NESNE
nesne: sube_ozeti
baslangic:
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad,
       ... AS kayip,
       ... AS iade,
       ... AS ciro
FROM   sube s
...
;
hazirlik:
DROP TABLE IF EXISTS arsiv PURGE;

CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
cozum:
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad,
       COUNT(CASE WHEN a.durum = 'KAYIP' THEN 1 END) AS kayip,
       COUNT(CASE WHEN a.durum = 'IADE'  THEN 1 END) AS iade,
       SUM(a.ucret)                                  AS ciro
FROM   sube s
LEFT   JOIN arsiv a ON a.sube_id = s.sube_id
GROUP  BY s.sube_id, s.ad;
aciklama:
SELECT listesine alt sorgu eklemek kolaydır, o yüzden iş yerindeki raporlarda sık görürsün. Aynı tabloya giden ikinci alt sorguyu yazarken dur ve bunu düşün.
yanlis: Kaydı olmayan şubeler kayboldu
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad,
       COUNT(CASE WHEN a.durum = 'KAYIP' THEN 1 END) AS kayip,
       COUNT(CASE WHEN a.durum = 'IADE'  THEN 1 END) AS iade,
       SUM(a.ucret) AS ciro
FROM   sube s JOIN arsiv a ON a.sube_id = s.sube_id
GROUP  BY s.sube_id, s.ad;
yanlis: Hâlâ üç tarama
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad,
       (SELECT COUNT(*) FROM arsiv a WHERE a.sube_id = s.sube_id AND a.durum = 'KAYIP') AS kayip,
       (SELECT COUNT(*) FROM arsiv a WHERE a.sube_id = s.sube_id AND a.durum = 'IADE') AS iade,
       (SELECT SUM(a.ucret) FROM arsiv a WHERE a.sube_id = s.sube_id) AS ciro
FROM   sube s;
yanlis: Kaydı olmayan şubelerde sayı 0 değil, boş
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad, a.kayip, a.iade, a.ciro
FROM   sube s
LEFT   JOIN (SELECT sube_id, COUNT(CASE WHEN durum = 'KAYIP' THEN 1 END) AS kayip,
                    COUNT(CASE WHEN durum = 'IADE' THEN 1 END) AS iade, SUM(ucret) AS ciro
             FROM arsiv GROUP BY sube_id) a ON a.sube_id = s.sube_id;
test:
esit('Satır sayısı (her şube bir satır)', say('SELECT COUNT(*) FROM sube_ozeti'), say('SELECT COUNT(*) FROM sube'));
esit('Toplam kayıp', say('SELECT SUM(kayip) FROM sube_ozeti'), say(q'[SELECT COUNT(*) FROM arsiv WHERE durum = 'KAYIP']'));
esit('Toplam iade', say('SELECT SUM(iade) FROM sube_ozeti'), say(q'[SELECT COUNT(*) FROM arsiv WHERE durum = 'IADE']'));
esit('Kaydı olmayan şubelerde kayip ve iade 0 olmalı', say('SELECT COUNT(*) FROM sube_ozeti o WHERE o.kayip = 0 AND o.iade = 0 AND NOT EXISTS (SELECT 1 FROM arsiv a WHERE a.sube_id = o.sube_id)'), say('SELECT COUNT(*) FROM sube s WHERE NOT EXISTS (SELECT 1 FROM arsiv a WHERE a.sube_id = s.sube_id)'));
esit('Üç sayısı da doğru olan şube', say(q'[SELECT COUNT(*) FROM sube_ozeti o JOIN (SELECT s.sube_id, COUNT(CASE WHEN a.durum = 'KAYIP' THEN 1 END) k, COUNT(CASE WHEN a.durum = 'IADE' THEN 1 END) i, NVL(SUM(a.ucret), 0) c FROM sube s LEFT JOIN arsiv a ON a.sube_id = s.sube_id GROUP BY s.sube_id) d ON d.sube_id = o.sube_id AND d.k = o.kayip AND d.i = o.iade AND d.c = NVL(o.ciro, 0)]'), say('SELECT COUNT(*) FROM sube'));
esit('ARSIV kaç kez taranıyor', REGEXP_COUNT(plan_metni('SELECT * FROM sube_ozeti'), 'TABLE ACCESS FULL ARSIV'), 1);
dogru: Önce toplayıp sonra bağlamak
CREATE OR REPLACE VIEW sube_ozeti AS
SELECT s.sube_id, s.ad, NVL(a.kayip, 0) AS kayip, NVL(a.iade, 0) AS iade, NVL(a.ciro, 0) AS ciro
FROM   sube s
LEFT   JOIN (SELECT sube_id, SUM(CASE WHEN durum = 'KAYIP' THEN 1 ELSE 0 END) AS kayip,
                    SUM(DECODE(durum, 'IADE', 1, 0)) AS iade, SUM(ucret) AS ciro
             FROM arsiv GROUP BY sube_id) a ON a.sube_id = s.sube_id;
```

```alistirma 46.2 Sıralamadan kurtul
soru:
Şube ekranı, son beş kargoyu gösteriyor:

~~~
SELECT arsiv_id, takip_no, kabul_tarihi
FROM   arsiv
WHERE  sube_id = 5
ORDER  BY kabul_tarihi DESC
FETCH  FIRST 5 ROWS ONLY;
~~~

Beş satır için 33 bin satır okunup sıralanıyor. Doğru index'le Oracle listenin sonundan beş satır alıp durabilir. Index'in adı `odev_46_son_ix` olsun.
ipucu: Index zaten sıralıdır. Şubeyi bulduktan sonra o şubenin tarihleri yan yana ve sıralı dursun.
ipucu: Önce eşitlikle aranan sütun, sonra sıralanan sütun: `(sube_id, kabul_tarihi)`
tur: NESNE
nesne: odev_46_son_ix
hazirlik:
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
DROP INDEX IF EXISTS odev_46_son_ix;
cozum:
CREATE INDEX odev_46_son_ix ON arsiv (sube_id, kabul_tarihi);
aciklama:
Planda `SORT` kalmadı, `INDEX RANGE SCAN DESCENDING` var: şube 5'in bölümünün sonundan geriye doğru okunuyor ve beşinci satırda duruluyor. 3 binden fazla blok yerine 7 blok.
yanlis: Yalnızca tarih
CREATE INDEX odev_46_son_ix ON arsiv (kabul_tarihi);
yanlis: Yalnızca şube
CREATE INDEX odev_46_son_ix ON arsiv (sube_id);
test:
dogru('Bu index aralık olarak taranmalı', plan_metni('SELECT arsiv_id, takip_no, kabul_tarihi FROM arsiv WHERE sube_id = 5 ORDER BY kabul_tarihi DESC FETCH FIRST 5 ROWS ONLY') LIKE '%INDEX RANGE SCAN%ODEV_46_SON_IX%');
dogru('Planda sıralama olmamalı', plan_metni('SELECT arsiv_id, takip_no, kabul_tarihi FROM arsiv WHERE sube_id = 5 ORDER BY kabul_tarihi DESC FETCH FIRST 5 ROWS ONLY') NOT LIKE '%SORT%');
dogru: Tarihi index'te tersten sıralamak
CREATE INDEX odev_46_son_ix ON arsiv (sube_id, kabul_tarihi DESC);
```

```alistirma 46.3 OR'un eksik ayağı
soru:
Arama kutusu ya müşteri numarasına ya da fiş numarasına bakıyor:

~~~
SELECT * FROM arsiv
WHERE  musteri_id = 42
OR     fis_no = '623456';
~~~

`musteri_id` üzerinde index var ama plan yine de bütün tabloyu okuyor. `odev_46_or_ix` adında **tek** bir index daha kurarak bunu düzelt.
ipucu: `OR`'un iki yanının da index'i olmalı. Biri hazır, ötekinin yok.
ipucu: Aranan sütun `fis_no`, index'in başında olmalı.
tur: NESNE
nesne: odev_46_or_ix
hazirlik:
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
DROP INDEX IF EXISTS odev_46_or_ix;
DROP INDEX IF EXISTS arsiv_musteri_ix;
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);
cozum:
CREATE INDEX odev_46_or_ix ON arsiv (fis_no);
aciklama:
Sorguyu iki parçaya bölüp `UNION` ile birleştirmek de aynı kapıya çıkar. Eski sürümlerde bunu elle yapmak gerekirdi, bugün optimizer çoğu zaman kendisi halleder.

İki sütunu tek index'e koysaydın tablo taraması kalkardı ama planda `INDEX SKIP SCAN` görürdün: `fis_no` ikinci sırada olduğu için Oracle onu her müşteri numarasının altında ayrı ayrı arar. Burada 600 küsur blok, doğru index'te 2.
yanlis: İki sütunu tek index'e koymak
CREATE INDEX odev_46_or_ix ON arsiv (musteri_id, fis_no);
test:
dogru('Tablo da index de baştan sona okunmamalı', plan_metni(q'[SELECT * FROM arsiv WHERE musteri_id = 42 OR fis_no = '623456']') NOT LIKE '%FULL%');
dogru('Index atlanarak da taranmamalı (SKIP SCAN)', plan_metni(q'[SELECT * FROM arsiv WHERE musteri_id = 42 OR fis_no = '623456']') NOT LIKE '%SKIP%');
dogru('Yeni index kullanılmalı', plan_metni(q'[SELECT * FROM arsiv WHERE musteri_id = 42 OR fis_no = '623456']') LIKE '%ODEV_46_OR_IX%');
dogru: Fiş numarası başta, arkasında bir sütun daha
CREATE INDEX odev_46_or_ix ON arsiv (fis_no, musteri_id);
```
