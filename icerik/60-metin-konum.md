---
no: 60
ad: Metin arama ve konum verisi
kisim: 8
kutu: tam
ozet: Binlerce yorumda doğru kelimeyi bulmak ve haritada en yakın şubeyi seçmek. İkisi de sıradan index ile olmaz, Oracle ikisine de özel index verir.
---
Şimdiye kadar aradığımız şeyler hep tam değerlerdi: bir takip numarası, bir tarih, bir tutar. Bu bölümde iki inatçı veri var. Birincisi serbest **metin**: "geç geldiğini söyleyen yorumları bul". İkincisi **konum**: "bu müşteriye en yakın şube hangisi?".

## Tam kurulumu aç

Metin arama (**Oracle Text**) ve konum (**Oracle Spatial**) hafif kurulumda yok. [[53]]. bölümdeki tam kurulumu aç:

```metin
docker compose --profile tam up -d tam
```

DBeaver'da `ogren` bağlantının bir kopyasını oluştur ve portunu **1522** yap. Kullanıcı ve parola yine `ogren`. Bu bölümün bütün komutları orada çalışır, eski bağlantında çalışmaz. Oracle'ı Windows'a doğrudan kurduysan ikisi de sende zaten var.

## Yorum kutusu

Müşterilerin yazdığı on yorum. Gerçek hayattaki gibi: biri büyük harfle bağırmış, biri telefondan Türkçe harf kullanmadan yazmış.

```sql ad="On yorum"
DROP TABLE IF EXISTS yorum PURGE;

CREATE TABLE yorum (
  yorum_id   NUMBER(6) PRIMARY KEY,
  gonderi_id NUMBER(8) NOT NULL REFERENCES gonderi,
  metin      VARCHAR2(400) NOT NULL
);

INSERT INTO yorum VALUES
  (1,  1001, 'Kargom üç gün geç geldi, üstelik kurye telefonu açmadı.'),
  (2,  1012, 'Paket ezilmişti, içindeki kupa kırık çıktı.'),
  (3,  1004, 'Gec geldi ama kurye cok kibardi.'),
  (4,  1023, 'ÇOK GEÇ GELDİ!!! Bir daha asla.'),
  (5,  1005, 'Geçen seferki gibi hızlı ve sorunsuz, teşekkürler.'),
  (6,  1032, 'Ücreti görünce vazgeçtim, sonra başka çarem kalmadı.'),
  (7,  1015, 'Kurye kapıyı çalmadan paketi komşuya bırakmış.'),
  (8,  1020, 'Paket hasarlıydı, İzmir şubesi paketi hemen geri aldı.'),
  (9,  1007, 'Kuryeniz çok nazikti, paketi üçüncü kata kadar çıkardı.'),
  (10, 1040, 'Tam on dakikada teslim aldım, şube çok düzenliydi.');

COMMIT;
```

"Geç geldi" diyen üç yorum var: 1, 3 ve 4. Bildiğimiz yolla arayalım:

```sql ad="LIKE ile"
SELECT yorum_id, metin
FROM   yorum
WHERE  metin LIKE '%geç%'
ORDER BY yorum_id;
```

Sonuç iki yönden de yanlış. "Geçen" büyük harfle başladığı için kurtuldu ama "vaz**geç**tim" listeye girdi. Aradığımız 3 ve 4 ise yok. Üstüne bir de [[45]]. bölümden bildiğimiz dert var: `%` ile başlayan `LIKE` index kullanamaz, her aramada bütün yorumlar baştan sona okunur.

## Kelimelerin index'i

Kitapların arkasındaki dizini düşün: her kelimenin yanında geçtiği sayfalar yazar. Oracle Text aynısını kurar. Metni kelimelere böler, her kelimenin yanına geçtiği satırları yazar.

```cizim Kelimeden satıra
boyut: 800 250
kutu: y1 20 20 300 bos | 1 | Kargom üç gün geç geldi…
kutu: y7 20 95 300 bos | 7 | Kurye kapıyı çalmadan paketi…
kutu: y9 20 170 300 bos | 9 | Kuryeniz çok nazikti, paketi…
kutu: g 540 20 230 k1 | GEÇ | 1, 4
kutu: k 540 95 230 k2 | KURYE | 1, 3, 7
kutu: p 540 170 230 k3 | PAKETI | 7, 8, 9
ok: y1 g
ok: y1 k
ok: y7 k
ok: y7 p
ok: y9 p
```

```sql
CREATE SEARCH INDEX yorum_ara ON yorum (metin);
```

Aramak için `CONTAINS` kullanılır. Bulduğu satırda 0'dan büyük bir puan döndürür, bu yüzden hep `> 0` ile yazılır:

```sql ad="Kelime olarak geç"
SELECT yorum_id, metin
FROM   yorum
WHERE  CONTAINS(metin, 'geç') > 0
ORDER BY yorum_id;
```

"Vazgeçtim" gitti, çünkü artık harf değil **kelime** arıyoruz. Bağıran 4 numara da geldi, kelimeler index'e büyük harfle yazılıyor. Plan da değişti:

```plan Metin index'i planda
SELECT yorum_id, metin
FROM   yorum
WHERE  CONTAINS(metin, 'geç') > 0
===
2: `DOMAIN INDEX`, Oracle'ın sıradan index'leri dışındaki özel index'lere verdiği ad. Kelime listesinden iki satırın adresi geldi.
1: O iki satır tablodan alındı. Öbür sekizine hiç bakılmadı.
```

> [!bilgi] İş yerinde başka bir yazım görebilirsin
> Eski kodlarda aynı index `CREATE INDEX … INDEXTYPE IS CTXSYS.CONTEXT` diye kurulur. Hâlâ çalışır, `CONTAINS` ile arama da aynıdır.

Index'in kendisi de tablolarda durur. Kelime listesini merak edersen:

```sql ad="En çok geçen kelimeler"
SELECT token_text, token_count
FROM   dr$yorum_ara$i
ORDER BY token_count DESC, token_text
FETCH FIRST 8 ROWS ONLY;
```

## Arama dili

`CONTAINS`'in ikinci parçası bir metin ama içinde küçük bir dil var. Hepsini aynı on yorumda deneyelim:

```sql ad="Dokuz arama"
SELECT s.aranan,
       (SELECT LISTAGG(y.yorum_id, ', ') WITHIN GROUP (ORDER BY y.yorum_id)
        FROM   yorum y
        WHERE  CONTAINS(y.metin, s.aranan) > 0) AS bulunan
FROM   (VALUES ('kurye'),
               ('kurye%'),
               ('kurye% AND paket%'),
               ('kurye% NOT paket%'),
               ('hasar% OR kırık'),
               ('kurye telefonu'),
               ('NEAR((geç, kurye), 5)'),
               ('fuzzy(telefn)'),
               ('%di')) s (aranan);
```

| Yazım | Anlamı |
|---|---|
| `kurye%` | kurye ile başlayan her kelime. Türkçe ekler için en çok bunu kullanacaksın |
| `AND`, `OR`, `NOT` | ikisi de, herhangi biri, birincisi olsun ikincisi olmasın |
| `kurye telefonu` | iki kelime yan yana ve bu sırada |
| `NEAR((a, b), 5)` | aralarında en fazla 5 kelime olsun |
| `fuzzy(…)` | yazımı benzeyen kelimeler, yanlış yazılmış aramalar için |
| `%di` | sonu di ile bitenler. Çalışır ama kelime listesinin tamamını tarar |

> [!bilgi] Kök bulma Türkçe bilmiyor
> `$` işareti kelimenin çekimli hallerini de arar: `$run`, running'i de bulur. Hazır kurulumda bunun Türkçesi yok. "Paketi, pakete, paketim" için `paket%` yazmak hem yeterli hem öngörülebilir.

## Puan: hangisi daha ilgili?

Arama kutusu yalnızca bulmaz, en ilgilisini üste koyar. `CONTAINS`'e üçüncü parça olarak bir numara ver, `SCORE` aynı numarayla puanı getirsin:

```sahne Kurye ya da paketten söz eden yorumlar
SELECT   yorum_id,
         SCORE(1) AS puan,
         metin
FROM     yorum
WHERE    CONTAINS(metin,
           'kurye% OR paket%', 1) > 0
ORDER BY puan DESC, yorum_id
=== Kelime listesi
isik: 'kurye% OR paket%'
Önce kelime listesine bakılır. İki kalıba dört ayrı kelime uyuyor.
--- Kelime listesinde
SELECT token_text AS kelime, token_count AS satir_sayisi FROM dr$yorum_ara$i WHERE token_text LIKE 'KURYE%' OR token_text LIKE 'PAKET%' ORDER BY 1
=== Satırlar
isik: WHERE    CONTAINS(metin, || 'kurye% OR paket%', 1) > 0
O kelimelerin adresleri toplanır. `OR` dediğimiz için birinden biri yeter.
--- Yorumlar
SELECT yorum_id, metin, CASE WHEN CONTAINS(metin, 'kurye% OR paket%') > 0 THEN 'tut' ELSE 'sil' END AS "_t" FROM yorum ORDER BY yorum_id
=== Puan ve sıra
isik: SCORE(1) AS puan || , 1) > 0 || ORDER BY puan DESC, yorum_id
Puan 0 ile 100 arasındadır. Kelime o yorumda ne kadar çok, bütün yorumlarda ne kadar az geçiyorsa puan o kadar yükselir. "Paket" 8 numarada iki kez geçiyor.
--- Sonuç
sonuc
```

Puanın tek başına bir anlamı yok, 8 puan "yüzde 8 ilgili" demek değildir. Yalnızca aynı aramanın sonuçlarını sıralamaya yarar.

Aranan kelimeyi metnin içinde göstermek de hazır:

```sql ad="Bulunan yeri işaretle"
SELECT yorum_id,
       CTX_DOC.SNIPPET('YORUM_ARA', yorum_id, 'kurye%', '[', ']') AS parca
FROM   yorum
WHERE  CONTAINS(metin, 'kurye%') > 0
ORDER BY yorum_id;
```

## Türkçe harfler

Şimdi asıl aramamızı yapalım, yan yana iki kelime olarak:

```tahmin
Yorumların üçü geç geldiğini söylüyor: "geç geldi" (1), "Gec geldi" (3), "GEÇ GELDİ" (4). `CONTAINS(metin, 'geç geldi')` hangilerini bulur?
- Üçünü de
* Yalnızca 1
- 1 ve 4
kanit: SELECT 'Yalnızca ' || LISTAGG(yorum_id, ', ') FROM yorum WHERE CONTAINS(metin, 'geç geldi') > 0
> 3'te ç yerine c var. 4'te ise sorun son harfte: index kelimeleri büyütürken Türkçe kuralını bilmiyor, `geldi` onun için `GELDI`. Bağıran müşterinin yazdığı `GELDİ` başka bir kelime sayılıyor.
```

[[6]]. bölümdeki `UPPER('i')` derdinin aynısı. Çözüm, index'e harfleri şapkasız ve noktasız haline indirmesini söylemek. Bunun için bir **lexer** (metni kelimelere bölen parça) ayarı yapılır:

```sql ad="ç ile c, İ ile i aynı sayılsın"
BEGIN
  CTX_DDL.CREATE_PREFERENCE('harf_ayari', 'BASIC_LEXER');
  CTX_DDL.SET_ATTRIBUTE('harf_ayari', 'BASE_LETTER', 'YES');
END;
/

DROP INDEX yorum_ara;

CREATE SEARCH INDEX yorum_ara ON yorum (metin)
  PARAMETERS ('LEXER harf_ayari
               STOPLIST CTXSYS.EMPTY_STOPLIST
               SYNC (ON COMMIT)');

SELECT yorum_id, metin
FROM   yorum
WHERE  CONTAINS(metin, 'geç geldi') > 0
ORDER BY yorum_id;
```

Üçü de geldi. (Bloğu ikinci kez çalıştırırsan "ayar zaten var" hatası alırsın, önce `CTX_DDL.DROP_PREFERENCE('harf_ayari')` ile sil.) Aynı ayar aranan kelimeye de uygulanır, yani "gec geldi" yazan kullanıcı da aynı sonucu görür. Bedeli: "on" ile "ön", "oldu" ile "öldü" artık aynı kelime. Arama kutusunda bu genellikle kabul edilir, birkaç fazla sonuç hiç sonuç bulamamaktan iyidir.

Index'e iki şey daha söyledik:

**STOPLIST:** her metinde geçtiği için index'e yazılmayan kelimelerin listesi. Hazır liste İngilizcedir ve içinde `on`, `at`, `an` var. Bizim için bunlar gerçek kelimeler. Hazır listeyle "on dakika" aramasındaki "on" sayılmazdı. `EMPTY_STOPLIST` ile listeyi boşalttık.

**SYNC:** yeni satırın aramada ne zaman görüneceği. Bunu hemen deneyelim.

## Yeni yorum ne zaman aranabilir?

Sıradan index, satırla aynı anda güncellenir. Metin index'i öyle değil, çünkü kelime listesini her satırda yeniden düzenlemek pahalıdır.

```sql ad="COMMIT öncesi ve sonrası"
INSERT INTO yorum VALUES (11, 1041, 'Geç kaldı ama özür dilediler.');

SELECT COUNT(*) AS commit_oncesi FROM yorum WHERE CONTAINS(metin, 'özür') > 0;

COMMIT;

SELECT COUNT(*) AS commit_sonrasi FROM yorum WHERE CONTAINS(metin, 'özür') > 0;
```

İlk sorgu 0 dedi. Kendi eklediğin satırı bile göremedin, çünkü `SYNC (ON COMMIT)` seçtik. Seçenekler şunlar:

| Ayar | Yeni satır ne zaman bulunur |
|---|---|
| hiçbir şey yazmazsan | Oracle arka planda kendisi günceller. Bizim denememizde birkaç saniye sürdü {23ai+} |
| `SYNC (ON COMMIT)` | `COMMIT` ile birlikte. `COMMIT` biraz uzar |
| `SYNC (EVERY "…")` | verdiğin aralıkla, örneğin her beş dakikada bir |

"Ekledim ama aramada çıkmıyor" şikâyeti geldiğinde ilk bakacağın yer burası.

## Kullanıcının yazdığını olduğu gibi verme

Arama kutusuna yazılan metin, bu küçük dilin bir cümlesi gibi okunur. Kullanıcı farkında olmadan işaret kullanır:

```sql hata
SELECT yorum_id FROM yorum WHERE CONTAINS(metin, 'kurye (geç') > 0;
```

Kapanmayan parantez yüzünden arama hata verdi. Metni süslü parantez içine alırsan içindeki hiçbir şey işaret sayılmaz:

```sql
SELECT yorum_id, metin
FROM   yorum
WHERE  CONTAINS(metin, '{geç geldi!}') > 0
ORDER BY yorum_id;
```

Kullanıcının metninde `}` varsa iki kez yaz: `'{' || REPLACE(:aranan, '}', '}}') || '}'`. Bu, [[41]]. bölümdeki injection'ın küçük kardeşi. Veri çalınmaz ama arama bozulur.

> [!is] Hangi arama ne zaman?
> Kod, takip no gibi değerler için `=` ve sıradan index. Birkaç bin satırlık tabloda ara sıra bir arama için `LIKE` yeter, index kurmaya değmez. Kelime arıyorsan Oracle Text. Kelime değil anlam arıyorsan [[58]]. bölümdeki vektörler. Büyük bir ürün araması çoğu zaman son ikisini birlikte kullanır.

## Konum

İkinci konu: yer. Bir noktayı iki sayıyla yazarız, **boylam** ve **enlem**. İki `NUMBER` sütunu yeter gibi görünür, ama dünya düz değil. Türkiye'de bir derece boylam 85 km kadardır, bir derece enlem 111 km. Yani iki noktanın farkının karekökü sana kilometreyi vermez.

Oracle'da konumun kendi tipi var: `SDO_GEOMETRY`. Şubelerimizi haritaya koyalım. Koordinatlar ilçelerin yaklaşık merkezi:

```sql ad="Şubelerin yeri"
DROP TABLE IF EXISTS sube_konum PURGE;

CREATE TABLE sube_konum (
  sube_id NUMBER(4) PRIMARY KEY REFERENCES sube,
  yer     SDO_GEOMETRY NOT NULL
);

INSERT INTO sube_konum VALUES
  (4,  SDO_GEOMETRY(29.03, 40.99)),   -- Kadıköy
  (5,  SDO_GEOMETRY(28.96, 40.22)),   -- Nilüfer
  (6,  SDO_GEOMETRY(32.86, 39.89)),   -- Çankaya
  (7,  SDO_GEOMETRY(27.11, 38.46)),   -- Karşıyaka
  (8,  SDO_GEOMETRY(35.32, 36.99)),   -- Seyhan
  (9,  SDO_GEOMETRY(39.72, 41.00)),   -- Ortahisar
  (10, SDO_GEOMETRY(30.50, 39.79));   -- Tepebaşı

COMMIT;
```

Şimdi kilometreyle konuşabiliriz:

```sql ad="Kadıköy'den ne kadar uzak?"
SELECT s.ad,
       ROUND(SDO_GEOM.SDO_DISTANCE(kadikoy.yer, k.yer, 0.05, 'unit=KM')) AS km
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
CROSS JOIN (SELECT yer FROM sube_konum WHERE sube_id = 4) kadikoy
WHERE  k.sube_id <> 4
ORDER BY km;
```

Bunlar kuş uçuşu mesafeler. Yol mesafesi için yol verisi gerekir. `0.05` ise tolerans: birbirine 5 santimden yakın noktalar aynı sayılsın.

```tahmin
Haritalar koordinatı genellikle "40.99, 29.03" diye verir, yani önce enlem. Kadıköy'ü `SDO_GEOMETRY(40.99, 29.03)` diye bu sırayla kaydedersen Karşıyaka'ya uzaklığı ne olur? (Doğrusu 326 km.)
- Yine 326 km, iki sayı aynı
- Hata verir, böyle bir nokta olamaz
* 1654 km, nokta başka bir ülkeye gider
kanit: SELECT ROUND(SDO_GEOM.SDO_DISTANCE(SDO_GEOMETRY(40.99, 29.03), SDO_GEOMETRY(27.11, 38.46), 0.05, 'unit=KM')) || ' km, nokta başka bir ülkeye gider' FROM dual
> Oracle önce **boylamı** ister. 41 boylam, 29 enlem Arabistan Yarımadası'nda bir yer. Oracle uyarmaz, çünkü geçerli bir nokta.
```

> [!dikkat] İkisini birden ters yazmak daha tehlikeli
> Bütün koordinatlarını ters kaydettiysen mesafeler doğruya **benzer** çıkar. Kadıköy ile Karşıyaka arası bu durumda 327 km oluyor, doğrusu 326. Doğu batı yönünde fark büyür ve kimse fark etmez. Bildiğin iki noktanın yerini mutlaka bir haritada kontrol et.

## En yakın şube

İzmit'te bir müşteri var. Yedi şubede sorun yok, hepsine uzaklığı hesaplayıp sıralarız. Yedi yüz bin adreste olmaz. Konumun da kendi index'i var, bir bölgeyi iç içe dikdörtgenlere böler ve uzaktakileri hiç hesaplamadan eler:

```cizim Üç yakın şube
boyut: 780 235
kutu: m 300 85 180 k1 | İzmit'teki müşteri | 29.92, 40.77
kutu: a 20 10 160 g2 | Kadıköy | 79 km
kutu: b 20 85 160 g2 | Nilüfer | 102 km
kutu: c 20 160 160 g2 | Tepebaşı | 119 km
kutu: d 600 40 160 bos | Çankaya | hesaplanmaz
kutu: e 600 125 160 bos | öbür üç şube | hesaplanmaz
ok: m a
ok: m b
ok: m c
ok: m d kesik
ok: m e kesik
```

```sql
CREATE INDEX sube_konum_ix ON sube_konum (yer)
  INDEXTYPE IS MDSYS.SPATIAL_INDEX_V2;

SELECT s.ad, ROUND(SDO_NN_DISTANCE(1)) AS km
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_NN(k.yer, SDO_GEOMETRY(29.92, 40.77),
              'sdo_num_res=3 unit=KM', 1) = 'TRUE'
ORDER BY km;
```

`SDO_NN` en yakın komşuları (*nearest neighbor*) getirir, `sdo_num_res` kaç tane istediğindir. Sondaki `1`, `SCORE`'daki gibi `SDO_NN_DISTANCE`'ı bu aramaya bağlar.

> [!bilgi] Eski sürümde bir adım daha var
> Konum index'i kurmadan önce sütunun sınırlarını `user_sdo_geom_metadata` görünümüne elle yazmak gerekirdi. Şimdi yazmazsan Oracle kendisi dolduruyor. İş yerinde index kurulurken "ORA-13203" ya da "metadata" sözü geçen bir hata alırsan sebebi budur.

"En yakın üç" değil "150 km içindekiler" gerekiyorsa:

```sql
SELECT s.ad
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_WITHIN_DISTANCE(k.yer, SDO_GEOMETRY(29.92, 40.77),
                           'distance=150 unit=KM') = 'TRUE'
ORDER BY s.ad;
```

Nokta yalnızca başlangıç. Aynı tip çizgi ve alan da tutar: bir kuryenin dağıtım bölgesi, bir yol, bir mahalle sınırı. "Bu adres hangi bölgeye düşüyor?" sorusu da aynı yolla sorulur:

```sql ad="Dikdörtgen bir bölgenin içindekiler"
SELECT s.ad
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_ANYINTERACT(
         k.yer,
         SDO_UTIL.FROM_WKTGEOMETRY(
           'POLYGON((26 38, 31 38, 31 42, 26 42, 26 38))', 4326)) = 'TRUE'
ORDER BY s.ad;
```

`POLYGON((…))` yazımına **WKT** denir, harita programlarının ortak dilidir. `4326` ise bildiğimiz boylam enlem sisteminin numarası. İki geometrinin numarası farklıysa Oracle karşılaştırmaz, hata verir. Ekranda haritaya koymak içinse GeoJSON hazır:

```sql
SELECT sube_id, SDO_UTIL.TO_GEOJSON(yer) AS geojson
FROM   sube_konum
WHERE  sube_id IN (4, 7);
```

```alistirma 60.1 Geç kaldığını söyleyenler
soru: Yorumunda "geç geldi" ya da "geç kaldı" diyenlerin kargolarını bul. Harf yazımı fark etmesin. `takip_no`, `kurye` (kuryenin adı) ve `metin` gelsin, takip numarasına göre sıralı olsun.
ipucu: Harf yazımı fark etmeyen aramayı metin index'i yapar. İki kelimeyi yan yana yazarsan yan yana arar, iki aramayı `OR` ile bağlayabilirsin.
ipucu: `CONTAINS(y.metin, 'geç geldi OR geç kaldı') > 0`. `yorum`dan `gonderi`ye, oradan `calisan`a JOIN.
sirali: evet
cozum:
SELECT g.takip_no, c.ad AS kurye, y.metin
FROM   yorum y
JOIN   gonderi g ON g.gonderi_id = y.gonderi_id
JOIN   calisan c ON c.calisan_id = g.kurye_id
WHERE  CONTAINS(y.metin, 'geç geldi OR geç kaldı') > 0
ORDER BY g.takip_no
aciklama: `geç%` yazsaydın "geçen seferki gibi hızlı" diyen memnun müşteri de listeye girerdi. İki kelimeyi yan yana aramak kapıyı daraltır.
yanlis: Kelimenin başıyla aramak memnun müşteriyi de getirir
SELECT g.takip_no, c.ad AS kurye, y.metin
FROM   yorum y
JOIN   gonderi g ON g.gonderi_id = y.gonderi_id
JOIN   calisan c ON c.calisan_id = g.kurye_id
WHERE  CONTAINS(y.metin, 'geç%') > 0
ORDER BY g.takip_no
yanlis: `LIKE` hem fazlasını hem eksiğini getirir
SELECT g.takip_no, c.ad AS kurye, y.metin
FROM   yorum y
JOIN   gonderi g ON g.gonderi_id = y.gonderi_id
JOIN   calisan c ON c.calisan_id = g.kurye_id
WHERE  y.metin LIKE '%geç%'
ORDER BY g.takip_no
dogru: İki ayrı CONTAINS
SELECT g.takip_no, c.ad AS kurye, y.metin
FROM   yorum y
JOIN   gonderi g ON g.gonderi_id = y.gonderi_id
JOIN   calisan c ON c.calisan_id = g.kurye_id
WHERE  CONTAINS(y.metin, 'geç geldi', 1) > 0 OR CONTAINS(y.metin, 'geç kaldı', 2) > 0
ORDER BY g.takip_no
```

```alistirma 60.2 Müşteri arama kutusu
soru: Gişedekiler müşteriyi adının bir kelimesiyle arıyor ve Türkçe harf kullanmıyor: "isil" yazınca Işıl Tekin çıkmalı. `musteri` tablosunun `ad` sütununa, bölümde kurduğumuz `harf_ayari` ile `odev_60_ara` adında bir metin index'i kur. Yeni müşteri `COMMIT` ile birlikte aranabilsin.
ipucu: Bölümdeki ikinci `CREATE SEARCH INDEX` komutunun aynısı, tablo ve sütun değişik.
ipucu: `PARAMETERS ('LEXER harf_ayari STOPLIST CTXSYS.EMPTY_STOPLIST SYNC (ON COMMIT)')`
tur: NESNE
nesne: ODEV_60_ARA
hazirlik:
DROP INDEX IF EXISTS odev_60_ara;
cozum:
CREATE SEARCH INDEX odev_60_ara ON musteri (ad)
  PARAMETERS ('LEXER harf_ayari
               STOPLIST CTXSYS.EMPTY_STOPLIST
               SYNC (ON COMMIT)');
test:
esit('isil araması', say(q'[SELECT COUNT(*) FROM musteri WHERE CONTAINS(ad, 'isil') > 0]'), 1);
---
esit('ayse tunali araması', say(q'[SELECT COUNT(*) FROM musteri WHERE CONTAINS(ad, 'ayse tunali') > 0]'), 1);
---
esit('FINDIK araması', say(q'[SELECT COUNT(*) FROM musteri WHERE CONTAINS(ad, 'FINDIK') > 0]'), 1);
---
esit('COMMIT ile güncellenme', say(q'[SELECT COUNT(*) FROM ctx_user_indexes WHERE idx_name = 'ODEV_60_ARA' AND idx_sync_type = 'ON COMMIT']'), 1);
aciklama: Aynı lexer ayarını birden çok index kullanabilir. Ayar `ogren` kullanıcısında duruyor, index'ler onu kurulurken okuyor. Sonradan ayarı değiştirirsen index'i yeniden kurman gerekir.
yanlis: Hazır ayarlarla kurulan index "isil" yazınca Işıl'ı bulamaz
CREATE SEARCH INDEX odev_60_ara ON musteri (ad) PARAMETERS ('SYNC (ON COMMIT)');
```

```alistirma 60.3 Samsun'a en yakın iki şube
soru: Samsun'da (boylam 36.33, enlem 41.29) yeni bir müşteri var. Ona en yakın iki şubenin adını (`ad`) ve kilometre olarak yuvarlanmış uzaklığını (`km`) getir, yakın olan üstte olsun.
ipucu: "En yakın şu kadar tane" sorusunun kendi operatörü var. Noktayı yazarken önce boylam, sonra enlem.
ipucu: `SDO_NN(k.yer, SDO_GEOMETRY(36.33, 41.29), 'sdo_num_res=2 unit=KM', 1) = 'TRUE'` ve `SDO_NN_DISTANCE(1)`. `SDO_GEOM.SDO_DISTANCE` ile hesaplayıp ilk iki satırı almak da olur.
sirali: evet
cozum:
SELECT s.ad, ROUND(SDO_NN_DISTANCE(1)) AS km
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_NN(k.yer, SDO_GEOMETRY(36.33, 41.29),
              'sdo_num_res=2 unit=KM', 1) = 'TRUE'
ORDER BY km
aciklama: Koordinatı ters yazınca da iki satır geliyor ve ilk bakışta sorun yok gibi. Mesafelere bakmadan "çalışıyor" deme.
yanlis: Enlem önce yazılınca nokta güneye, başka bir ülkeye kayar
SELECT s.ad, ROUND(SDO_NN_DISTANCE(1)) AS km
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_NN(k.yer, SDO_GEOMETRY(41.29, 36.33),
              'sdo_num_res=2 unit=KM', 1) = 'TRUE'
ORDER BY km
yanlis: Birim yazılmazsa uzaklık metre gelir
SELECT s.ad, ROUND(SDO_NN_DISTANCE(1)) AS km
FROM   sube_konum k
JOIN   sube s ON s.sube_id = k.sube_id
WHERE  SDO_NN(k.yer, SDO_GEOMETRY(36.33, 41.29),
              'sdo_num_res=2', 1) = 'TRUE'
ORDER BY km
dogru: Uzaklığı hesaplayıp ilk ikiyi almak
SELECT s.ad, ROUND(SDO_GEOM.SDO_DISTANCE(k.yer, SDO_GEOMETRY(36.33, 41.29), 0.05, 'unit=KM')) AS km
FROM   sube_konum k JOIN sube s ON s.sube_id = k.sube_id
ORDER BY SDO_GEOM.SDO_DISTANCE(k.yer, SDO_GEOMETRY(36.33, 41.29), 0.05)
FETCH FIRST 2 ROWS ONLY
```

```alistirma 60.4 Her şubenin en yakın komşusu
soru: Bir şube kapandığında yükünü en yakın şube alacak. Her şube için en yakın başka şubeyi bul: `sube`, `komsu`, `km` (yuvarlanmış). Şube adına göre sırala.
ipucu: `sube_konum`u kendisiyle birleştir, bir şubenin kendisiyle eşleşmesini engelle. Sonra her şube için en küçük mesafeyi seç.
ipucu: `ROW_NUMBER() OVER (PARTITION BY k1.sube_id ORDER BY SDO_GEOM.SDO_DISTANCE(k1.yer, k2.yer, 0.05))` ([[17]]. bölüm), dışarıda 1 numaralı olanlar
sirali: evet
cozum:
SELECT sube, komsu, km
FROM  (SELECT s1.ad AS sube, s2.ad AS komsu,
              ROUND(SDO_GEOM.SDO_DISTANCE(k1.yer, k2.yer, 0.05, 'unit=KM')) AS km,
              ROW_NUMBER() OVER (PARTITION BY k1.sube_id
                                 ORDER BY SDO_GEOM.SDO_DISTANCE(k1.yer, k2.yer, 0.05)) AS sira
       FROM   sube_konum k1
       JOIN   sube_konum k2 ON k2.sube_id <> k1.sube_id
       JOIN   sube s1 ON s1.sube_id = k1.sube_id
       JOIN   sube s2 ON s2.sube_id = k2.sube_id)
WHERE  sira = 1
ORDER BY sube
aciklama: Komşuluk her zaman karşılıklı değil. Trabzon'un en yakını Adana, ama Adana'nın en yakını Ankara.
yanlis: Kendisiyle eşleşmeyi engellemezsen herkesin en yakını kendisi olur
SELECT sube, komsu, km
FROM  (SELECT s1.ad AS sube, s2.ad AS komsu,
              ROUND(SDO_GEOM.SDO_DISTANCE(k1.yer, k2.yer, 0.05, 'unit=KM')) AS km,
              ROW_NUMBER() OVER (PARTITION BY k1.sube_id
                                 ORDER BY SDO_GEOM.SDO_DISTANCE(k1.yer, k2.yer, 0.05)) AS sira
       FROM   sube_konum k1
       CROSS JOIN sube_konum k2
       JOIN   sube s1 ON s1.sube_id = k1.sube_id
       JOIN   sube s2 ON s2.sube_id = k2.sube_id)
WHERE  sira = 1
ORDER BY sube
```
