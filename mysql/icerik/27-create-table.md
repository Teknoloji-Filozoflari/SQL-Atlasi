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
  arac_id      int           AUTO_INCREMENT,
  plaka        varchar(10)   NOT NULL,
  sube_id      int           NOT NULL,
  tur          varchar(10)   DEFAULT 'KAMYONET' NOT NULL,
  kapasite     decimal(6,1)  NOT NULL,
  alis_tarihi  date          DEFAULT (CURRENT_DATE),
  notlar       varchar(200),
  CONSTRAINT arac_pk        PRIMARY KEY (arac_id),
  CONSTRAINT arac_plaka_uk  UNIQUE (plaka),
  CONSTRAINT arac_sube_fk   FOREIGN KEY (sube_id) REFERENCES sube (sube_id),
  CONSTRAINT arac_tur_ck    CHECK (tur IN ('MOTOR', 'KAMYONET', 'KAMYON')),
  CONSTRAINT arac_kap_ck    CHECK (kapasite > 0)
);
```

Varsayılan değer bir **hesapsa** ayraç içine yazılır: `DEFAULT (CURRENT_DATE)`. Ayraçsız yazarsan söz dizimi hatası alırsın.

## Hangi tip?

| Tip | Ne için? | Aklında kalsın |
|---|---|---|
| `int`, `bigint` | Numara, sayaç | `int` iki milyar küsura kadar. Aşabilecek tabloda baştan `bigint` seç |
| `decimal(8,2)` | Para, miktar | Toplam 8 basamak, 2'si virgülden sonra. Tam hesap yapar |
| `varchar(50)` | Metin | 50 **harf**. `ş` ve `ğ` de bir harf sayılır |
| `text`, `longtext` | Uzun metin | `text` en çok 64 KB, `longtext` 4 GB. Üstüne `UNIQUE` ya da index koyarken kaç harfine bakılacağını yazman gerekir |
| `date` | Yalnızca gün | Saat **tutmaz**. Saat gerekiyorsa `datetime` |
| `datetime` | Gün ve saat | Yazdığını aynen saklar. Saniyenin kesri için `datetime(6)` |
| `timestamp` | Gün ve saat | Bağlantının saat dilimine çevirerek gösterir. 2038'den sonrasını tutamaz |
| `boolean` | Evet / hayır | Aslında `tinyint(1)`: 1 ve 0 saklar, `WHERE aktif` diye doğrudan yazılır |
| `enum('A', 'B')` | Birkaç sabit değerden biri | Listede olmayanı kabul etmez. Listeyi değiştirmek `ALTER TABLE` ister |
| `json` | Belge | [[22]]. bölüm |
| `blob`, `longblob` | Dosya, resim | |

> [!dikkat] float ve double para için değil
> İkisi yaklaşık sayı tutar: `double` sütunda 0,1 ile 0,2'nin toplamı tam 0,3 etmez. Kuruşu kuruşuna doğru olması gereken yerde `decimal`.

> [!is] Oracle'dan geliyorsan: harf ve bayt
> Oracle'da `VARCHAR2(10)` çoğu kurulumda 10 **bayt** demek ve Türkçe metin sığmayabiliyor. MySQL'de `varchar(10)` her zaman 10 harf. Bayt yine de önemli olur: dosyayla ya da başka bir sistemle veri alıp verirken sınır çoğunlukla bayttır.

```sql
SELECT CHAR_LENGTH('İşçibaşı')       AS harf,
       LENGTH('İşçibaşı') AS bayt;
```

Sayıyı ve tarihi metin olarak saklama. `'2026-13-45'` yazan tarih sütunu ve içinde `'yok'` geçen fiyat sütunu hep böyle başlar.

## Kurallar kapıda durdurur

```sql
INSERT INTO arac (plaka, sube_id, kapasite)
VALUES ('34 LYK 01', 4, 800);

SELECT arac_id, plaka, tur, kapasite, notlar
FROM   arac;
```

`arac_id`'yi MySQL verdi (`AUTO_INCREMENT`), `tur` varsayılanı aldı. Şimdi kuralları zorlayalım:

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

Hata mesajlarına bak: kısıta verdiğin ad (`arac_plaka_uk`) mesajda geçiyor. Ad vermezsen MySQL `plaka`, `arac_chk_1`, `arac_ibfk_1` gibi bir ad üretir, hangi kural olduğunu anlamak için tabloya bakman gerekir. Kendin adlandır: aynı kısıt test ve canlı ortamda aynı adla durur. Yalnızca birincil anahtara verdiğin ad işe yaramaz, MySQL'de onun adı her tabloda `PRIMARY`'dir.

> [!is] Sıradaki numara neden 2 değil?
> Tekrara takılan `INSERT` de bir numara harcadı. Sıradaki aracın numarası 3 olacak. Bunda bir yanlışlık yok, sebebi [[28]]. bölümde.

```cizim Beş kural, beş soru
boyut: 760 300
kutu: pk 20 20 220 k1 | PRIMARY KEY | Hangi satır? | tek ve dolu
kutu: uk 270 20 220 k2 | UNIQUE | Aynısı var mı? | boş olabilir
kutu: nn 520 20 220 k3 | NOT NULL | Boş mu? | değer zorunlu
kutu: fk 145 170 220 k4 | FOREIGN KEY | Gerçekten var mı? | öteki tabloda aranır
kutu: ck 395 170 220 g1 | CHECK | Mantıklı mı? | senin yazdığın koşul
```

### Yabancı anahtar ve silme

Bağlı satırı olan şubeyi silersen ne olsun? Varsayılan: hata. Bunu tabloyu kurarken değiştirebilirsin:

- `ON DELETE CASCADE`: şube silinince araçları da silinir. Dikkatli kullan.
- `ON DELETE SET NULL`: araç kalır, `sube_id` boşalır.

Bir şey daha: MySQL yabancı anahtar sütununa **kendiliğinden index koyar**, birincil anahtara ve `UNIQUE`'e koyduğu gibi. Oracle, PostgreSQL ve SQL Server'da o index'i sen kurarsın.

### Birbirini bekleyen iki tablo

Bir deponun sorumlusu olmalı, o sorumlu da bir depoya bağlı olmalı. İlk satırı hangisine ekleyeceksin? Hangisinden başlasan öteki henüz yok. Oracle ve PostgreSQL'de kısıt `COMMIT`'e kadar bekletilebilir (`DEFERRABLE`). MySQL'de bu **yok**, her kural o anda denetlenir. Çözüm, sütunlardan birinin boş kalmasına izin vermek:

```sql
CREATE TABLE depo (
  depo_id    int PRIMARY KEY,
  sorumlu_id int
);

CREATE TABLE depocu (
  depocu_id int PRIMARY KEY,
  depo_id   int NOT NULL,
  CONSTRAINT depocu_depo_fk FOREIGN KEY (depo_id) REFERENCES depo (depo_id)
);

ALTER TABLE depo ADD CONSTRAINT depo_sorumlu_fk
  FOREIGN KEY (sorumlu_id) REFERENCES depocu (depocu_id);

BEGIN;

INSERT INTO depo   VALUES (1, NULL);
INSERT INTO depocu VALUES (10, 1);
UPDATE depo SET sorumlu_id = 10 WHERE depo_id = 1;

COMMIT;
```

Önce depo sorumlusuz girdi, sorumlu eklenince boşluk dolduruldu. Üç komut tek transaction'da olduğu için başkaları yarım halini görmez.

> [!dikkat] Her satırda denetlenir
> MySQL `UNIQUE` kuralına komutun sonunda değil, **değiştirdiği her satırda** bakar. `UPDATE rota SET sira = sira + 1` bu yüzden "Duplicate entry" verebilir: 1'i 2 yaparken 2 hâlâ doludur. Sırayı sen söylersen geçer: `UPDATE rota SET sira = sira + 1 ORDER BY sira DESC`.

Büyük yüklemelerde yabancı anahtar denetimini kapatan `SET foreign_key_checks = 0;` de görürsün. Yeniden açtığında MySQL arada giren satırları **denetlemez**, bozuk veri içeride kalır.

> [!dikkat] CHECK ve NULL
> `CHECK (kapasite > 0)`, `kapasite` `NULL` ise satırı **kabul eder**. Koşul "yanlış" değil "bilinmiyor" çıkar ve kısıt yalnızca yanlışa itiraz eder. Boş olmasın istiyorsan ayrıca `NOT NULL` yaz.

`CHECK` yalnızca yazılan satırı görür. "Bir kuryenin aynı anda tek açık vardiyası olsun" gibi birden çok satıra bakan kurallar için bir hesabın üstüne tekil index kurarsın:

```sql
CREATE UNIQUE INDEX arac_tek_kamyon
ON     arac ((CASE WHEN tur = 'KAMYON' THEN sube_id END));
```

Kamyon olmayan araçlarda hesap `NULL` verir, `UNIQUE` ise `NULL`'ları birbirinin aynısı saymaz. "Bir şubenin en çok bir kamyonu olur, öteki araçlara karışmam" demiş olduk. Hesap, fazladan bir ayraç içinde yazılır.

## Sorgudan tablo: CTAS

```sql
CREATE TABLE mart_ozeti AS
SELECT cikis_sube_id AS sube_id,
       COUNT(*)      AS kargo,
       SUM(ucret)    AS ciro
FROM   gonderi
WHERE  kabul_tarihi >= DATE '2026-03-01'
GROUP  BY cikis_sube_id;

SELECT * FROM mart_ozeti ORDER BY sube_id;
```

Hızlı kopya için çok kullanılır. Sütunlar, veri, `NOT NULL` ve varsayılan değerler gelir. Birincil anahtar, yabancı anahtar, index ve `AUTO_INCREMENT` **kopyalanmaz**. Kurallarıyla boş bir kopya istiyorsan: `CREATE TABLE yeni LIKE eski`. Bu da yalnızca yabancı anahtarları almaz.

## Geçici tablo

Rapor hazırlarken ara sonucu bir yerde tutman gerekir ama başkası görmesin, iş bitince de kalmasın. Bunun için **geçici tablo** var: yalnızca senin bağlantında yaşar, bağlantın kapanınca kendiliğinden yok olur.

```sql
CREATE TEMPORARY TABLE ara_sonuc AS
SELECT cikis_sube_id AS sube_id, SUM(ucret) AS ciro
FROM   gonderi
GROUP  BY cikis_sube_id;

SELECT * FROM ara_sonuc ORDER BY ciro DESC;
```

MySQL'in burada can sıkan bir sınırı var: geçici tabloyu **aynı sorguda iki kere** kullanamazsın.

```sql hata
SELECT a.sube_id, a.ciro
FROM   ara_sonuc a
WHERE  a.ciro > (SELECT AVG(b.ciro) FROM ara_sonuc b);
```

İki kere gerekiyorsa geçici tablo yerine `WITH` kullan ([[14]]. bölüm), onda böyle bir sınır yok.

> [!bilgi] Oracle'dan geliyorsan
> Oracle'ın `GLOBAL TEMPORARY TABLE`'ında tanım kalıcıdır, bir kere kurulur ve herkes kendi satırlarını görür. MySQL'de tanım da geçicidir (Oracle'ın `PRIVATE TEMPORARY TABLE`'ı gibi). Her bağlantı kendi tablosunu kurar. `ON COMMIT` seçeneği yoktur, satırlar bağlantı kapanana kadar durur.

> [!dikkat] Aynı adlı geçici tablo asılını gizler
> `CREATE TEMPORARY TABLE gonderi ...` yazarsan o bağlantıda `gonderi` artık geçici olandır. Geçici tablolara kendine has bir ad ver, silerken de `DROP TEMPORARY TABLE` yaz: yanlışlıkla gerçek tabloyu düşürmezsin.

## Varsa kurma, yoksa düşürme

Betik yazarken işine yarar:

```sql
CREATE TABLE IF NOT EXISTS arac (arac_id int);

DROP TABLE IF EXISTS olmayan_tablo;
```

İkisi de hata vermeden geçti. `arac` tablosu zaten vardı, yerinde duruyor. Dikkat: MySQL yalnızca **ada** bakar, sütunlar aynı mı diye bakmaz. `SHOW WARNINGS`'te "Table 'arac' already exists" yazısını görürsen eski tablo duruyor demektir.

Başka tabloların bağlı olduğu bir tabloyu düşürürken hata alırsın, mesaj hangi tablonun hangi kısıtla bağlı olduğunu söyler. Önce bağlı tabloyu ya da kısıtı kaldırırsın. `DROP TABLE ... CASCADE` yazılabiliyor ama MySQL'de **hiçbir işe yaramaz**. Tabloyu kullanan view'lar için ise uyarı gelmez, view bir sonraki kullanımda hata verir.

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
ipucu: `CHECK (yuzde BETWEEN 1 AND 50)`, `FOREIGN KEY (musteri_id) REFERENCES musteri (musteri_id)`. "20 harf" için `varchar(20)`.
baslangic:
CREATE TABLE kupon (
  kupon_id int,
  ...
);
cozum:
CREATE TABLE kupon (
  kupon_id    int,
  kod         varchar(20) NOT NULL,
  musteri_id  int,
  yuzde       int NOT NULL,
  bitis       date NOT NULL,
  CONSTRAINT kupon_pk         PRIMARY KEY (kupon_id),
  CONSTRAINT kupon_kod_uk     UNIQUE (kod),
  CONSTRAINT kupon_musteri_fk FOREIGN KEY (musteri_id) REFERENCES musteri (musteri_id),
  CONSTRAINT kupon_yuzde_ck   CHECK (yuzde BETWEEN 1 AND 50)
);
test:
INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (1, 'BAHAR10', 1, 10, DATE '2026-04-30');
esit('Doğru bir satır eklenebilmeli', (SELECT COUNT(*) FROM kupon), 1);
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (2, 'GENEL5', 5, DATE '2026-04-30');
esit('musteri_id boş olabilmeli', (SELECT COUNT(*) FROM kupon WHERE kupon_id = 2), 1);
---
hata_bekle('Aynı kupon_id ikinci kez girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (1, ''BASKA'', 5, DATE ''2026-04-30'')', 1062);
---
hata_bekle('Aynı kod ikinci kez girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (3, ''BAHAR10'', 5, DATE ''2026-04-30'')', 1062);
---
hata_bekle('Olmayan müşteri girememeli', 'INSERT INTO kupon (kupon_id, kod, musteri_id, yuzde, bitis) VALUES (4, ''A'', 999, 5, DATE ''2026-04-30'')', 1452);
---
hata_bekle('Yüzde 50''den büyük olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (5, ''B'', 60, DATE ''2026-04-30'')', 3819);
---
hata_bekle('Yüzde 1''den küçük olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (6, ''C'', 0, DATE ''2026-04-30'')', 3819);
---
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (11, 'ŞÜKRÜGÜNÜÇİĞÖŞÜÇĞIÖ1', 1, DATE '2026-04-30');
INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (12, 'SINIR', 50, DATE '2026-04-30');
esit('20 Türkçe harflik kod, yüzde 1 ve yüzde 50 girebilmeli', (SELECT COUNT(*) FROM kupon WHERE kupon_id IN (11, 12)), 2);
---
hata_bekle('21 harflik kod girememeli', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (13, ''ABCDEFGHIJKLMNOPQRSTU'', 5, DATE ''2026-04-30'')', 1406);
---
hata_bekle('Yüzde 51 olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (14, ''E'', 51, DATE ''2026-04-30'')', 3819);
---
hata_bekle('Kod boş olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (8, NULL, 5, DATE ''2026-04-30'')', 1048);
---
hata_bekle('Bitiş boş olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (9, ''F'', 5, NULL)', 1048);
---
hata_bekle('Yüzde boş olamaz', 'INSERT INTO kupon (kupon_id, kod, yuzde, bitis) VALUES (7, ''D'', NULL, DATE ''2026-04-30'')', 1048);
yanlis: `CHECK` unutulmuş.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod varchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL, bitis DATE NOT NULL);
yanlis: Aynı kod iki kere girebiliyor, `UNIQUE` eksik.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod varchar(20) NOT NULL, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis date NOT NULL);
yanlis: Sütun 50 harf alıyor, 21 harflik kod da giriyor.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod varchar(50) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis date NOT NULL);
yanlis: `bitis` boş kalabiliyor.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod varchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde BETWEEN 1 AND 50), bitis DATE);
dogru: Kurallar sütunun yanına, adsız da yazılabilir.
CREATE TABLE kupon (kupon_id int PRIMARY KEY, kod varchar(20) NOT NULL UNIQUE, musteri_id int REFERENCES musteri, yuzde int NOT NULL CHECK (yuzde >= 1 AND yuzde <= 50), bitis DATE NOT NULL);
```

```alistirma 27.2 Bozuk tabloyu onar
Birisi `servis_kaydi` tablosunu hiç kural koymadan kurmuş. Aynı adla, doğru tiplerle yeniden kur: `servis_id` birincil anahtar olsun ve numarayı MySQL versin, `plaka` boş olmasın, `tarih` gerçek bir tarih olsun ve yazılmazsa bugünü alsın, `tutar` iki ondalıklı para olsun ve eksi olamasın.
tur: NESNE
nesne: servis_kaydi
hazirlik:
DROP TABLE IF EXISTS servis_kaydi;
CREATE TABLE servis_kaydi (servis_id text, plaka text, tarih text, tutar text);
ipucu: Önce eskisini düşür, sonra doğrusunu kur. Her sütun için sor: hangi tip, boş olabilir mi, yazılmazsa ne olsun?
ipucu: "Numarayı MySQL versin" demek `AUTO_INCREMENT`, "yazılmazsa bugünü alsın" demek `DEFAULT (CURRENT_DATE)`, "eksi olamasın" demek `CHECK (tutar >= 0)`.
cozum:
DROP TABLE servis_kaydi;

CREATE TABLE servis_kaydi (
  servis_id int AUTO_INCREMENT,
  plaka     varchar(10) NOT NULL,
  tarih     date DEFAULT (CURRENT_DATE) NOT NULL,
  tutar     decimal(10,2),
  CONSTRAINT servis_kaydi_pk       PRIMARY KEY (servis_id),
  CONSTRAINT servis_kaydi_tutar_ck CHECK (tutar >= 0)
);
test:
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 1250.75);
esit('Numara kendiliğinden verilmeli', (SELECT COUNT(servis_id) FROM servis_kaydi), 1);
esit('Tarih kendiliğinden bugün olmalı', (SELECT COUNT(*) FROM servis_kaydi WHERE tarih >= current_date), 1);
esit('Kuruşlar korunmalı', (SELECT tutar FROM servis_kaydi), 1250.75);
---
esit('tarih sütunu date (ya da datetime) olmalı', (SELECT COUNT(*) FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'servis_kaydi' AND column_name = 'tarih' AND data_type IN ('date', 'datetime', 'timestamp')), 1);
---
hata_bekle('Eksi tutar girememeli', 'INSERT INTO servis_kaydi (plaka, tutar) VALUES (''34 LYK 01'', -5)', 3819);
---
hata_bekle('Plaka boş olamaz', 'INSERT INTO servis_kaydi (plaka, tutar) VALUES (NULL, 5)', 1048);
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 0);
esit('0 liralık kayıt girebilmeli', (SELECT COUNT(*) FROM servis_kaydi WHERE tutar = 0), 1);
---
INSERT INTO servis_kaydi (plaka, tutar) VALUES ('34 LYK 01', 10.129);
esit('Tutar iki ondalık tutmalı: 10,129 yazınca', (SELECT MAX(tutar) FROM servis_kaydi WHERE tutar BETWEEN 1 AND 20), 10.13);
---
esit('Birincil anahtar olmalı', (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'servis_kaydi' AND constraint_type = 'PRIMARY KEY'), 1);
yanlis: `CHECK (tutar > 0)` ücretsiz servisi de reddeder. Eksi olmasın demek 0 olabilir demek.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int AUTO_INCREMENT PRIMARY KEY, plaka varchar(10) NOT NULL, tarih date DEFAULT (CURRENT_DATE), tutar decimal(10,2) CHECK (tutar > 0));
yanlis: `int` ondalık tutmaz, kuruşlar kaybolur.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int AUTO_INCREMENT PRIMARY KEY, plaka varchar(10) NOT NULL, tarih date DEFAULT (CURRENT_DATE), tutar int CHECK (tutar >= 0));
yanlis: Tarih yazılmazsa boş kalıyor, `DEFAULT (CURRENT_DATE)` eksik.
DROP TABLE servis_kaydi;
CREATE TABLE servis_kaydi (servis_id int AUTO_INCREMENT PRIMARY KEY, plaka varchar(10) NOT NULL, tarih DATE, tutar decimal(10,2) CHECK (tutar >= 0));
```

```alistirma 27.3 Hangisi sığmaz?
Müşteri adları, alanları **baytla** ölçen eski bir sisteme gönderilecek. Baytı harfinden çok olan adları bul: `ad`, harf sayısı ve bayt sayısını getir. Yalnızca **harf olarak 14 ve altında** olanlara bak.
ipucu: Bir metnin uzunluğunu harf ve bayt olarak ölçen iki ayrı fonksiyon var. Türkçe harf varsa ikisi farklı çıkar.
ipucu: `CHAR_LENGTH(ad)` harf, `LENGTH(ad)` bayt sayar. Koşullar: `CHAR_LENGTH(ad) <= 14 AND LENGTH(ad) > CHAR_LENGTH(ad)`.
cozum:
SELECT ad, CHAR_LENGTH(ad) AS harf, LENGTH(ad) AS bayt
FROM   musteri
WHERE  CHAR_LENGTH(ad) <= 14
AND    LENGTH(ad) > CHAR_LENGTH(ad);
ek:
musteri ad='Gülşen Şentürk'
musteri ad='Gülizar Şentürk'
musteri ad='Kemal Soylular'
musteri ad='Gökçe Şentürk'
yanlis: Yalnızca harf sayısına bakılmış, içinde Türkçe harf olmayanlar da gelmiş.
SELECT ad, CHAR_LENGTH(ad) AS harf, LENGTH(ad) AS bayt FROM musteri WHERE CHAR_LENGTH(ad) <= 14;
yanlis: Tam 14 harfli adlar kaybolmuş. "14 ve altı" için `<=`.
SELECT ad, CHAR_LENGTH(ad) AS harf, LENGTH(ad) AS bayt FROM musteri WHERE CHAR_LENGTH(ad) < 14 AND LENGTH(ad) > CHAR_LENGTH(ad)
yanlis: Sınırı bayta uygulamışsın. Soru harf sayısı 14 ve altında olanları istiyor.
SELECT ad, CHAR_LENGTH(ad) AS harf, LENGTH(ad) AS bayt FROM musteri WHERE LENGTH(ad) <= 14 AND LENGTH(ad) > CHAR_LENGTH(ad)
```

```alistirma 27.4 Durakların yerini değiştir
Kuryenin rotasını tutan `rota` tablosu hazır: `durak_id`, `sira`. Aynı sıra numarası iki durakta olamaz (`rota_sira_uk`). 1 ve 2 numaralı durakların sırasını **birbiriyle değiştir**. Kısıtı kaldırma.
tur: VERI
ipucu: Önce birini değiştirirsen o an iki durak aynı sırada olur ve kısıt itiraz eder. MySQL her satırda denetlediği için tek `UPDATE` içinde `CASE` de kurtarmaz.
ipucu: Bardakları değiştirmek gibi: üçüncü, boş bir numara gerekir. 1 numaralı durağı önce kimsenin kullanmadığı bir sıraya al, örneğin -1.
hazirlik:
DROP TABLE IF EXISTS rota;
CREATE TABLE rota (durak_id int PRIMARY KEY, sira int NOT NULL, CONSTRAINT rota_sira_uk UNIQUE (sira));
INSERT INTO rota VALUES (1, 1), (2, 2), (3, 3);
baslangic:
UPDATE rota SET sira = 2 WHERE durak_id = 1;

UPDATE rota SET sira = 1 WHERE durak_id = 2;
cozum:
UPDATE rota SET sira = -1 WHERE durak_id = 1;

UPDATE rota SET sira = 1  WHERE durak_id = 2;

UPDATE rota SET sira = 2  WHERE durak_id = 1;
aciklama: İş yerinde bu üç komutu `BEGIN` ile `COMMIT` arasına al, ortada kalan -1'i kimse görmesin.
test:
esit('1 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 1), 2);
esit('2 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 2), 1);
esit('3 numaralı durağın sırası', (SELECT sira FROM rota WHERE durak_id = 3), 3);
esit('rota_sira_uk kısıtı yerinde olmalı', (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'rota' AND constraint_name = 'rota_sira_uk'), 1);
yanlis: Tek komut ama MySQL daha ilk satırda itiraz etti, hiçbir şey değişmedi.
UPDATE rota SET sira = CASE durak_id WHEN 1 THEN 2 ELSE 1 END WHERE durak_id IN (1, 2);
yanlis: Yarıda kalmış, 1 numaralı durak hâlâ geçici sırada.
UPDATE rota SET sira = -1 WHERE durak_id = 1; UPDATE rota SET sira = 1 WHERE durak_id = 2;
```
