---
no: 27
ad: Tablo kurmak: veri tipleri ve kurallar
kisim: 4
ozet: Doğru tipi seçmek, birincil anahtar, yabancı anahtar, CHECK. Bozuk veriyi kapıda durdurmak.
---
Tablo kurarken iki karar verirsin: her sütun **ne tür** değer tutacak ve hangi değerler **asla** giremeyecek. İkincisine kısıt (constraint) denir ve en çok atlanan odur. Kısıtı olmayan tablo, bir yıl sonra içinde ne olduğunu kimsenin bilmediği tablodur.

Leylek Kargo araç filosu almış. Tablosunu kuralım:

```sql
CREATE TABLE arac (
  arac_id      int IDENTITY(1, 1),
  plaka        nvarchar(10)  NOT NULL,
  sube_id      int           NOT NULL,
  tur          nvarchar(10)  NOT NULL CONSTRAINT arac_tur_df DEFAULT 'KAMYONET',
  kapasite     decimal(6,1)  NOT NULL,
  alis_tarihi  date          CONSTRAINT arac_alis_df DEFAULT GETDATE(),
  notlar       nvarchar(200),
  CONSTRAINT arac_pk        PRIMARY KEY (arac_id),
  CONSTRAINT arac_plaka_uk  UNIQUE (plaka),
  CONSTRAINT arac_sube_fk   FOREIGN KEY (sube_id) REFERENCES sube (sube_id),
  CONSTRAINT arac_tur_ck    CHECK (tur IN ('MOTOR', 'KAMYONET', 'KAMYON')),
  CONSTRAINT arac_kap_ck    CHECK (kapasite > 0)
);
```

## Hangi tip?

| Tip | Ne için? | Aklında kalsın |
|---|---|---|
| `int`, `bigint` | Numara, sayaç | `int` iki milyar küsura kadar. Aşabilecek tabloda baştan `bigint` seç |
| `decimal(8,2)` | Para, miktar | Toplam 8 basamak, 2'si virgülden sonra. Tam hesap yapar |
| `nvarchar(50)` | Metin | En çok 50 harf. Her dilin harfini tutar |
| `varchar(50)` | Metin | En çok 50 **bayt**. Hangi harfleri tutacağı collation'a bağlı |
| `nvarchar(max)` | Çok uzun metin | Sütunların hepsini böyle yapma, index anahtarı olamaz |
| `date` | Yalnızca gün | Saat **tutmaz** |
| `datetime2(0)` | Gün ve saat | Sayı, saniyenin kaç basamağını tutacağı. Eski `datetime` yerine bunu seç |
| `datetimeoffset` | Gün, saat ve saat dilimi | Dünyaya açık uygulamada |
| `bit` | Evet / hayır | 1 ya da 0. `WHERE aktif = 1` yazılır, tek başına `WHERE aktif` olmaz |
| `json` {2025+} | Belge | [[22]]. bölüm |
| `uniqueidentifier` | Tahmin edilemeyen anahtar | `DEFAULT NEWID()` ile kendiliğinden dolar |
| `varbinary(max)` | Dosya, resim | |

> [!dikkat] decimal yazıp bırakma
> Yalın `decimal`, SQL Server'da `decimal(18,0)` demektir: **virgülden sonrası yok**. 12.75 yazarsın, 13 olur, hata da çıkmaz. Basamakları her zaman yaz.

```sql
SELECT CAST(12.75 AS decimal)       AS yalin,
       CAST(12.75 AS decimal(8,2))  AS yazilmis,
       CAST('Kadıköy' AS nvarchar)  AS metin;
```

`nvarchar`'da da aynı huy var: `CAST` içinde uzunluk yazmazsan 30, tablo kurarken yazmazsan **1** harf olur.

> [!dikkat] float ve real para için değil
> İkisi yaklaşık sayı tutar: `CAST(0.1 AS float) + CAST(0.2 AS float)` tam `0.3` etmez. Kuruşu kuruşuna doğru olması gereken yerde `decimal`.

### Harf ve bayt

`LEN` harf, `DATALENGTH` bayt sayar. Aynı metin tipine göre farklı yer kaplar:

```sql
SELECT LEN(N'İşçibaşı')                             AS harf,
       DATALENGTH(N'İşçibaşı')                      AS nvarchar_bayt,
       DATALENGTH(CAST(N'İşçibaşı' AS varchar(20))) AS varchar_bayt,
       DATALENGTH(CAST(N'İşçibaşı' COLLATE Latin1_General_100_CI_AS_SC_UTF8
                       AS varchar(20)))             AS utf8_bayt;
```

`nvarchar` harf başına 2 bayt tutar. `varchar` bu veritabanında 1 bayt tutar, çünkü collation'ı Türkçe. Collation'ın sonunda `UTF8` varsa Türkçe harfler 2, ötekiler 1 bayttır. Dosyayla ya da başka bir sistemle veri alıp verirken sınır çoğunlukla UTF-8 baytıdır.

> [!is] Soru işareti olan harfler
> İş yerindeki veritabanının collation'ı Türkçe değilse `varchar` sütununa yazdığın `ş` ve `ğ`, `s` ve `g` olur ya da `?` görünür. Bir daha da geri gelmez. Türkçe metin için sütunu `nvarchar` yap, sabit metnin başına `N` koy: `N'Şişli'`.

Sayıyı ve tarihi metin olarak saklama. `'2026-13-45'` yazan tarih sütunu ve içinde `'yok'` geçen fiyat sütunu hep böyle başlar.

## Kurallar kapıda durdurur

```sql
INSERT INTO arac (plaka, sube_id, kapasite)
VALUES ('34 LYK 01', 4, 800);

SELECT arac_id, plaka, tur, kapasite, notlar
FROM   arac;
```

`arac_id`'yi SQL Server verdi, `tur` varsayılanı aldı. `IDENTITY(1, 1)` "1'den başla, birer artır" demek. Şimdi kuralları zorlayalım:

```sql hata
INSERT INTO arac (plaka, sube_id, kapasite) VALUES ('34 LYK 01', 5, 900);
```

```sql hata
INSERT INTO arac (plaka, sube_id, kapasite) VALUES ('34 LYK 02', 77, 900);
```

```sql hata
INSERT INTO arac (plaka, sube_id, tur, kapasite) VALUES ('34 LYK 02', 4, 'UÇAK', 900);
```

```sql hata
INSERT INTO arac (plaka, sube_id) VALUES ('34 LYK 02', 4);
```

Hata mesajlarına bak: kısıta verdiğin ad (`arac_plaka_uk`) mesajda geçiyor. Ad vermezsen SQL Server `UQ__arac__3A1F0C5E8B7D2A46` gibi rastgele bir ad üretir ve bu ad test ile canlı ortamda **farklı** olur. Kuralı değiştirecek betiği yazarken pişman olursun. Varsayılan değerler (`DEFAULT`) için de aynısı geçerli, yukarıda onlara da ad verdik.

> [!is] Numaralar neden 2'den değil daha ileriden devam eder?
> Hata veren `INSERT` de numara harcar. Sıradaki aracın numarası 2 olmayacak. Bunda bir yanlışlık yok, sebebi [[28]]. bölümde.

```cizim Beş kural, beş soru
boyut: 760 300
kutu: pk 20 20 220 k1 | PRIMARY KEY | Hangi satır? | tek ve dolu
kutu: uk 270 20 220 k2 | UNIQUE | Aynısı var mı? | tek boş olabilir
kutu: nn 520 20 220 k3 | NOT NULL | Boş mu? | değer zorunlu
kutu: fk 145 170 220 k4 | FOREIGN KEY | Gerçekten var mı? | öteki tabloda aranır
kutu: ck 395 170 220 g1 | CHECK | Mantıklı mı? | senin yazdığın koşul
```

### UNIQUE ve boş değer

SQL Server'da `UNIQUE` iki tane `NULL` kabul etmez. Oracle ve PostgreSQL eder. E-postası olmayan ikinci müşteri burada takılır. Çözüm, boşları saymayan bir tekil index:

```sql
CREATE TABLE surucu (
  surucu_id int PRIMARY KEY,
  eposta    nvarchar(100)
);

CREATE UNIQUE INDEX surucu_eposta_uk
ON     surucu (eposta)
WHERE  eposta IS NOT NULL;

INSERT INTO surucu VALUES (1, NULL), (2, NULL), (3, 'oya@leylek.example');
```

Aynı `WHERE` "birden çok satıra bakan" kuralları da yazdırır. "Bir şubenin en çok bir kamyonu olur, öteki araçlara karışmam":

```sql
CREATE UNIQUE INDEX arac_tek_kamyon
ON     arac (sube_id)
WHERE  tur = 'KAMYON';
```

`CHECK` bunu yapamaz, o yalnızca yazılan satırı görür.

### Yabancı anahtar ve silme

Bağlı satırı olan şubeyi silersen ne olsun? Varsayılan: hata. Bunu tabloyu kurarken değiştirebilirsin:

- `ON DELETE CASCADE`: şube silinince araçları da silinir. Dikkatli kullan.
- `ON DELETE SET NULL`: araç kalır, `sube_id` boşalır.

Bir şey daha: SQL Server yabancı anahtar sütununa **kendiliğinden index koymaz** (birincil anahtara ve `UNIQUE`'e koyar). `gonderi.gonderen_id` gibi büyük tablodaki bir sütunda index'i sen kurarsın: `CREATE INDEX gonderi_gonderen_ix ON gonderi (gonderen_id)`. Yoksa müşteri silmek bile bütün `gonderi`'yi okutur.

### Kural ne zaman denetlenir?

Her satırda değil, **komutun sonunda**. Yalnızca birkaç satır arasında geçici bir çakışma varsa tek komut yazman yeter. İki aracın plakasını değiştirelim:

```sql
INSERT INTO arac (plaka, sube_id, kapasite) VALUES ('06 LYK 07', 6, 650);

UPDATE arac
SET    plaka = CASE plaka WHEN '34 LYK 01' THEN '06 LYK 07'
                          ELSE '34 LYK 01' END
WHERE  plaka IN ('34 LYK 01', '06 LYK 07');

SELECT plaka, sube_id FROM arac ORDER BY plaka;
```

Aynı işi iki ayrı `UPDATE` ile yapsaydın ilki "bu plaka zaten var" diye dururdu.

Oracle ve PostgreSQL'de kısıt `COMMIT`'e kadar da bekletilebilir (`DEFERRABLE`). SQL Server'da bu **yok**. Birbirine bağlı iki tabloda (deponun sorumlusu, sorumlunun deposu) sütunlardan birini boş olabilir yaparsın: önce boş ekler, karşı satır oluşunca `UPDATE` ile doldurursun.

> [!dikkat] CHECK ve NULL
> `CHECK (kapasite > 0)`, `kapasite` `NULL` ise satırı **kabul eder**. Koşul "yanlış" değil "bilinmiyor" çıkar ve kısıt yalnızca yanlışa itiraz eder. Boş olmasın istiyorsan ayrıca `NOT NULL` yaz.

## Sorgudan tablo: SELECT INTO

```sql
SELECT cikis_sube_id AS sube_id,
       COUNT(*)      AS kargo,
       SUM(ucret)    AS ciro
INTO   mart_ozeti
FROM   gonderi
WHERE  kabul_tarihi >= '2026-03-01'
GROUP  BY cikis_sube_id;

SELECT * FROM mart_ozeti ORDER BY sube_id;
```

Hızlı kopya için çok kullanılır. Sütunlar, tipleri, `NOT NULL` ve `IDENTITY` gelir. Birincil anahtar, yabancı anahtar, `CHECK`, varsayılan değerler ve index'ler **gelmez**. Yalnızca boş bir kopya istiyorsan sonuna `WHERE 1 = 0` koyarsın.

Başkası görmesin, iş bitince de kalmasın istiyorsan adın başına `#` koy. **Geçici tablo** yalnızca senin bağlantında yaşar, [[25]]. bölümde kullanmıştın. Onu da `CREATE TABLE #ara (...)` diye kurallarıyla kurabilirsin. Herkesin gördüğü geçici tablo ise `##` ile başlar, nadiren gerekir.

## Varsa kurma, yoksa düşürme

```sql
DROP TABLE IF EXISTS olmayan_tablo;

IF OBJECT_ID('arac') IS NULL
  CREATE TABLE arac (arac_id int);
```

İkisi de hata vermeden geçti. `CREATE TABLE IF NOT EXISTS` SQL Server'da yok, onun yerine `OBJECT_ID` ile sorarsın: nesne yoksa `NULL` verir. Dikkat, yalnızca **ada** bakar, sütunlar aynı mı diye bakmaz.

Yabancı anahtarla bağlı olunan tabloyu düşüremezsin, önce o kısıtı kaldırırsın. Tabloyu kullanan **view'lar** ise seni durdurmaz: tablo gider, view ilk çağrıldığında hata verir.

```tahmin
`CHECK (prim >= 0)` olan bir tabloya `prim` sütunu `NULL` olan bir satır ekliyorsun. Ne olur?
- Kısıt hatası alırsın
* Satır eklenir
- `NULL` yerine 0 yazılır
> `NULL >= 0` "bilinmiyor"dur, "yanlış" değildir. `CHECK` yalnızca yanlış çıkan satırı reddeder.
```

```alistirma 27.1 İndirim kuponu tablosu
`kupon` adında bir tablo kur:
- `kupon_id`: sayı, birincil anahtar
- `kod`: en çok 20 harf, boş olamaz, aynısından iki tane olamaz
- `musteri_id`: `musteri` tablosunda gerçekten var olmalı (boş olabilir)
- `yuzde`: sayı, boş olamaz, 1 ile 50 arasında
- `bitis`: tarih, boş olamaz
tur: NESNE
nesne: kupon
hazirlik:
DROP TABLE IF EXISTS kupon;
ipucu: Her kuralın bir karşılığı var: birincil anahtar, `NOT NULL`, `UNIQUE`, `FOREIGN KEY`, `CHECK`. Sütunları yaz, kuralları altına ekle.
ipucu: `CHECK (yuzde BETWEEN 1 AND 50)`, `FOREIGN KEY (musteri_id) REFERENCES musteri (musteri_id)`. "20 harf" için `nvarchar(20)`.
baslangic:
CREATE TABLE kupon (
  kupon_id int,
  ...
);
cozum:
CREATE TABLE kupon (
  kupon_id    int,
  kod         nvarchar(20) NOT NULL,
  musteri_id  int,
  yuzde       int NOT NULL,
  bitis       date NOT NULL,
  CONSTRAINT kupon_pk         PRIMARY KEY (kupon_id),
  CONSTRAINT kupon_kod_uk     UNIQUE (kod),
  CONSTRAINT kupon_musteri_fk FOREIGN KEY (musteri_id) REFERENCES musteri (musteri_id),
  CONSTRAINT kupon_yuzde_ck   CHECK (yuzde BETWEEN 1 AND 50)
);
test:
INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (1, 'BAHAR10', 1, 10, '2026-04-30');
esit('Doğru bir satır eklenebilmeli', (SELECT COUNT(*) FROM kupon), 1);
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (2, 'GENEL5', 5, '2026-04-30');
esit('musteri_id boş olabilmeli', (SELECT COUNT(*) FROM kupon WHERE kupon_id = 2), 1);
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (1, 'BAHAR10', 10, '2026-04-30');
hata_bekle('Aynı kupon_id ikinci kez girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (1, ''BASKA'', 5, ''2026-04-30'')', 2627);
hata_bekle('Aynı kod ikinci kez girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (3, ''BAHAR10'', 5, ''2026-04-30'')', 2627);
---
hata_bekle('Olmayan müşteri girememeli', 'INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (4, ''A'', 999, 5, ''2026-04-30'')', 547);
---
hata_bekle('Yüzde 50''den büyük olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (5, ''B'', 60, ''2026-04-30'')', 547);
---
hata_bekle('Yüzde 1''den küçük olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (6, ''C'', 0, ''2026-04-30'')', 547);
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (11, N'ŞÜKRÜGÜNÜÇİĞÖŞÜÇĞIÖ1', 1, '2026-04-30');
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (12, 'SINIR', 50, '2026-04-30');
esit('20 Türkçe harflik kod, yüzde 1 ve yüzde 50 girebilmeli', (SELECT COUNT(*) FROM kupon WHERE kupon_id IN (11, 12)), 2);
---
hata_bekle('21 harflik kod girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (13, ''ABCDEFGHIJKLMNOPQRSTU'', 5, ''2026-04-30'')', 2628);
---
hata_bekle('Yüzde 51 olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (14, ''E'', 51, ''2026-04-30'')', 547);
---
hata_bekle('Kod boş olamaz', 'INSERT INTO kupon (kupon_id, yuzde, bitis) VALUES (8, 5, ''2026-04-30'')', 515);
---
hata_bekle('Bitiş boş olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde) VALUES (9, ''F'', 5)', 515);
---
hata_bekle('Yüzde boş olamaz', 'INSERT INTO kupon (kupon_id, kod, bitis) VALUES (7, ''D'', ''2026-04-30'')', 515);
yanlis: `CHECK` unutulmuş.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod nvarchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL, bitis date NOT NULL);
yanlis: Aynı kod iki kere girebiliyor, `UNIQUE` eksik.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod nvarchar(20) NOT NULL, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis date NOT NULL);
yanlis: `nvarchar(100)` çok geniş, 21 harflik kod da giriyor.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod nvarchar(100) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis date NOT NULL);
yanlis: `bitis` boş kalabiliyor.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod nvarchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis date);
dogru: Kurallar sütunun yanına, adsız da yazılabilir.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod nvarchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde >= 1 AND yuzde <= 50), bitis date NOT NULL);
```

```alistirma 27.2 Bozuk tabloyu onar
Birisi `servis_kaydi` tablosunu hiç kural koymadan kurmuş. Aynı adla, doğru tiplerle yeniden kur: `servis_id` birincil anahtar olsun ve numarayı SQL Server versin, `plaka` boş olmasın, `tarih` gerçek bir tarih olsun ve yazılmazsa bugünü alsın, `tutar` iki ondalıklı para olsun ve eksi olamasın.
tur: NESNE
nesne: servis_kaydi
hazirlik:
DROP TABLE IF EXISTS servis_kaydi;
CREATE TABLE servis_kaydi (servis_id nvarchar(50), plaka nvarchar(50), tarih nvarchar(50), tutar nvarchar(50));
ipucu: Önce eskisini düşür, sonra doğrusunu kur. Her sütun için sor: hangi tip, boş olabilir mi, yazılmazsa ne olsun?
ipucu: "Numarayı SQL Server versin" demek `IDENTITY(1, 1)`, "yazılmazsa bugünü alsın" demek `DEFAULT GETDATE()`, "eksi olamasın" demek `CHECK (tutar >= 0)`.
cozum:
DROP TABLE servis_kaydi;

CREATE TABLE servis_kaydi (
  servis_id int IDENTITY(1, 1),
  plaka     nvarchar(10) NOT NULL,
  tarih     date NOT NULL CONSTRAINT servis_kaydi_tarih_df DEFAULT GETDATE(),
  tutar     decimal(10,2),
  CONSTRAINT servis_kaydi_pk       PRIMARY KEY (servis_id),
  CONSTRAINT servis_kaydi_tutar_ck CHECK (tutar >= 0)
);
test:
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 1250.75);
esit('Numara kendiliğinden verilmeli', (SELECT COUNT(servis_id) FROM servis_kaydi), 1);
esit('Tarih kendiliğinden bugün olmalı', (SELECT COUNT(*) FROM servis_kaydi WHERE tarih >= CAST(GETDATE() AS date)), 1);
esit('Kuruşlar korunmalı', (SELECT tutar FROM servis_kaydi), 1250.75);
---
esit('tarih sütunu date (ya da datetime2) olmalı', (SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'servis_kaydi' AND COLUMN_NAME = 'tarih' AND DATA_TYPE IN ('date', 'datetime', 'datetime2', 'smalldatetime')), 1);
---
hata_bekle('Eksi tutar girememeli', 'INSERT INTO servis_kaydi (plaka, tutar) VALUES (''34 LYK 01'', -5)', 547);
---
hata_bekle('Plaka boş olamaz', 'INSERT INTO servis_kaydi (tutar) VALUES (5)', 515);
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 0);
esit('0 liralık kayıt girebilmeli', (SELECT COUNT(*) FROM servis_kaydi WHERE tutar = 0), 1);
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 10.129);
esit('Tutar iki ondalık tutmalı: 10,129 yazınca', (SELECT MAX(tutar) FROM servis_kaydi WHERE tutar BETWEEN 1 AND 20), 10.13);
---
esit('Birincil anahtar olmalı', (SELECT COUNT(*) FROM sys.key_constraints WHERE parent_object_id = OBJECT_ID('servis_kaydi') AND type = 'PK'), 1);
yanlis: `CHECK (tutar > 0)` ücretsiz servisi de reddeder. Eksi olmasın demek 0 olabilir demek.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int IDENTITY PRIMARY KEY, plaka nvarchar(10) NOT NULL, tarih date DEFAULT GETDATE(), tutar decimal(10,2) CHECK (tutar > 0));
yanlis: Yalın `decimal` ondalık tutmaz, kuruşlar kaybolur. `decimal(10,2)` yaz.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int IDENTITY PRIMARY KEY, plaka nvarchar(10) NOT NULL, tarih date DEFAULT GETDATE(), tutar decimal CHECK (tutar >= 0));
yanlis: Tarih yazılmazsa boş kalıyor, `DEFAULT GETDATE()` eksik.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int IDENTITY PRIMARY KEY, plaka nvarchar(10) NOT NULL, tarih date, tutar decimal(10,2) CHECK (tutar >= 0));
```

```alistirma 27.3 Hangisi sığmaz?
Müşteri adları, alanları **UTF-8 baytıyla** ölçen eski bir sisteme gönderilecek. Baytı harfinden çok olan adları bul: `ad`, harf sayısı (`harf`) ve bayt sayısı (`bayt`) getir. Yalnızca **harf olarak 14 ve altında** olanlara bak.
ipucu: Bir metnin uzunluğunu harf ve bayt olarak ölçen iki ayrı fonksiyon var. UTF-8 baytını saymak için metni önce UTF-8 bir collation ile `varchar`'a çevir.
ipucu: `DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200)))` baytı verir. İki yerde kullanacaksın, [[13|CROSS APPLY]] ile bir kere yazabilirsin.
cozum:
SELECT m.ad, LEN(m.ad) AS harf, u.bayt
FROM   musteri m
CROSS  APPLY (SELECT DATALENGTH(CAST(m.ad COLLATE Latin1_General_100_CI_AS_SC_UTF8
                                     AS varchar(200))) AS bayt) u
WHERE  LEN(m.ad) <= 14
AND    u.bayt > LEN(m.ad);
ek:
musteri ad='Gülşen Şentürk'
musteri ad='Gülizar Şentürk'
musteri ad='Kemal Soylular'
musteri ad='Gökçe Şentürk'
yanlis: Yalnızca harf sayısına bakılmış, içinde Türkçe harf olmayanlar da gelmiş.
SELECT ad, LEN(ad) AS harf, DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) AS bayt FROM musteri WHERE LEN(ad) <= 14
yanlis: Tam 14 harfli adlar kaybolmuş. "14 ve altı" için `<=`.
SELECT ad, LEN(ad) AS harf, DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) AS bayt FROM musteri WHERE LEN(ad) < 14 AND DATALENGTH(CAST(ad COLLATE Latin1_General_100_CI_AS_SC_UTF8 AS varchar(200))) > LEN(ad)
yanlis: Bu, `nvarchar`'ın kendi baytı: her harf 2 bayt, o yüzden bütün adlar geldi. UTF-8 baytı için metni önce çevir.
SELECT ad, LEN(ad) AS harf, DATALENGTH(ad) AS bayt FROM musteri WHERE LEN(ad) <= 14 AND DATALENGTH(ad) > LEN(ad)
```

```alistirma 27.4 Durakların yerini değiştir
Kuryenin rotasını tutan `rota` tablosu hazır: `durak_id`, `sira`. Aynı sıra numarası iki durakta olamaz (`rota_sira_uk`). 1 ve 2 numaralı durakların sırasını **birbiriyle değiştir**. Kısıtı kaldırma.
tur: VERI
ipucu: Önce birini değiştirirsen o an iki durak aynı sırada olur ve kısıt itiraz eder. Kısıt ne zaman denetleniyordu?
ipucu: Tek `UPDATE`, içinde `CASE`: 1 numaralı durak 2'yi, öteki 1'i alsın.
hazirlik:
DROP TABLE IF EXISTS rota;
CREATE TABLE rota (durak_id int PRIMARY KEY, sira int NOT NULL CONSTRAINT rota_sira_uk UNIQUE);
INSERT INTO rota VALUES (1, 1), (2, 2), (3, 3);
baslangic:
UPDATE rota SET sira = 2 WHERE durak_id = 1;

UPDATE rota SET sira = 1 WHERE durak_id = 2;
cozum:
UPDATE rota
SET    sira = CASE durak_id WHEN 1 THEN 2 ELSE 1 END
WHERE  durak_id IN (1, 2);
test:
esit('1 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 1), 2);
esit('2 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 2), 1);
esit('3 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 3), 3);
esit('rota_sira_uk kısıtı yerinde olmalı', (SELECT COUNT(*) FROM sys.key_constraints WHERE name = 'rota_sira_uk' AND parent_object_id = OBJECT_ID('rota')), 1);
dogru: Geçici bir numara üzerinden üç adımda da olur.
UPDATE rota SET sira = -1 WHERE durak_id = 1;
UPDATE rota SET sira = 1 WHERE durak_id = 2;
UPDATE rota SET sira = 2 WHERE durak_id = 1;
yanlis: `WHERE` yok, üçüncü durak da 1'i almaya kalktı ve kısıt bütün komutu geri çevirdi.
UPDATE rota SET sira = CASE durak_id WHEN 1 THEN 2 ELSE 1 END;
```
