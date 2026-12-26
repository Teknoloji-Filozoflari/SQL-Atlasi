---
no: 28
ad: Tabloyu değiştirmek, numara üretmek, hesaplanan sütun
kisim: 4
ozet: ALTER TABLE, AUTO_INCREMENT, hesaplanan sütun ve görünmez sütun.
---
Tablo kurulduğu gibi kalmaz. Altı ay sonra bir sütun daha gerekir, birinin boyu yetmez, bir kural eklenir. İçinde veri varken değiştirmek, boş tabloyu kurmaktan daha dikkat ister.

Üzerinde çalışacağımız tablo:

```sql
CREATE TABLE koli_tipi (
  kod        varchar(5),
  ad         varchar(20),
  en         decimal(5,1),
  boy        decimal(5,1),
  yukseklik  decimal(5,1)
);

INSERT INTO koli_tipi VALUES
  ('S', 'Küçük', 20, 30, 15),
  ('M', 'Orta',  35, 45, 25),
  ('L', 'Büyük', 60, 60, 50);
```

## ALTER TABLE

```sql
ALTER TABLE koli_tipi ADD COLUMN fiyat decimal(6,2) DEFAULT 0 NOT NULL;

ALTER TABLE koli_tipi MODIFY ad varchar(40);

ALTER TABLE koli_tipi ADD CONSTRAINT koli_tipi_pk PRIMARY KEY (kod);

ALTER TABLE koli_tipi RENAME COLUMN yukseklik TO yuk;

SELECT * FROM koli_tipi ORDER BY en;
```

Eski satırlara da `fiyat` olarak 0 geldi.

> [!dikkat] MODIFY her şeyi yeniden yazar
> `MODIFY`'a sütunun **bütün** tanımını yazarsın. `NOT NULL` ya da `DEFAULT` varsa ve yazmayı unutursan sessizce kaybolur. Önce `SHOW CREATE TABLE koli_tipi;` ile eski tanımı gör, onu kopyalayıp değiştir.

`DEFAULT` yazmadan `NOT NULL` sütun eklersen diğer veritabanları hata verir, MySQL ise eski satırlara 0 ya da boş metin yazar ve devam eder. Yalnızca tarihte durur, çünkü oraya koyacağı "sıfır tarih" yasaktır:

```sql hata
ALTER TABLE koli_tipi ADD COLUMN uretim date NOT NULL;
```

Bir sütunun boş olup olamayacağını da `MODIFY` ile değiştirirsin. Yalnızca varsayılan değer değişecekse `ALTER COLUMN fiyat SET DEFAULT 5` yeter. Yeni sütunun yerini de seçebilirsin: sonuna `AFTER ad` ya da `FIRST` yazarsın.

Daraltmak da kontrol edilir. İçindeki değer sığmıyorsa MySQL izin vermez:

```sql hata
ALTER TABLE koli_tipi MODIFY ad varchar(3);
```

Tip bütünüyle değişecekse, metin olarak tutulmuş bir tarihi düzeltmek gibi, yeni bir sütun aç, `UPDATE ... SET yeni = STR_TO_DATE(eski, '%d.%m.%Y')` ile doldur, eskisini düşür, yenisini eski adıyla adlandır.

### Var olan veri kurala uymuyorsa

Yeni kural koyarken MySQL bütün eski satırları kontrol eder. Bir tanesi bile uymazsa kural eklenmez:

```sql hata
ALTER TABLE koli_tipi ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0);
```

Oracle ve PostgreSQL'de "eskilere bakma, bundan sonrakilere uygula" diyebilirsin, MySQL'de bunun karşılığı yok. `NOT ENFORCED` ile eklenen kural da yalnızca bir not gibi durur, **yeni** satırları bile denetlemez:

```sql
ALTER TABLE koli_tipi ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0) NOT ENFORCED;

INSERT INTO koli_tipi (kod, ad, en, boy, yuk) VALUES ('XL', 'Dev', 80, 80, 80);
```

Kural orada duruyor ama fiyatı 0 olan satır girdi. Doğru yol önce veriyi düzeltmek, sonra kuralı açmak:

```sql
UPDATE koli_tipi SET fiyat = en WHERE fiyat = 0;

ALTER TABLE koli_tipi ALTER CHECK koli_fiyat_ck ENFORCED;
```

```sql hata
INSERT INTO koli_tipi (kod, ad, en, boy, yuk) VALUES ('XXL', 'Devasa', 99, 99, 99);
```

### Sütunu kaldırmak

```sql
ALTER TABLE koli_tipi DROP COLUMN fiyat;
```

`koli_fiyat_ck` yalnızca bu sütuna bakıyordu, onunla birlikte gitti. Başka sütunlara da bakan bir kural olsaydı MySQL durur, önce `DROP CHECK` ile onu kaldırmanı isterdi.

Sütun eklemek ve kaldırmak çoğunlukla dev tabloda bile anında biter: MySQL satırları yeniden yazmaz, değişikliği yalnızca tablonun tanımına işler.

> [!dikkat] Büyük tabloda asıl tehlike: kilit
> `ALTER TABLE` tabloyu kısa bir süre **herkese** kapatır, okuyanlara bile. Komut bir anda bitse de önünde uzun süren bir sorgu varsa onu bekler, o sırada gelen herkes de senin arkanda sıraya girer. Canlıda önce `SET lock_wait_timeout = 3;` de: üç saniyede kilidi alamazsa vazgeçer, sen sonra yeniden denersin. Komutun sonuna `, ALGORITHM=INSTANT` eklersen MySQL işi anında bitiremeyecekse hiç başlamaz, hata verir. Tip değiştirmek çoğunlukla bütün tabloyu yeniden yazar, onu sakin saate bırak.

> [!bilgi] Hepsi ya da hiçbiri
> `ALTER TABLE` kendiliğinden `COMMIT` yaptığı için ([[26]]) birkaçını bir transaction'a toplayamazsın. Onun yerine değişiklikleri virgülle **tek** `ALTER TABLE`'a yaz: `ALTER TABLE t MODIFY ad varchar(60), ADD COLUMN raf varchar(10)`. Biri hata verirse hiçbiri olmaz.

## Hesaplanan sütun

Desi, en × boy × yükseklik / 3000 demek. Bunu saklarsan bir gün ölçü değişir, desi eski kalır. Sorguda her seferinde yazarsan bir yerde yanlış yazarsın. **Hesaplanan sütun** (generated column) ikisini de çözer: formülü tabloya yazarsın, değeri MySQL hesaplar.

```sql
ALTER TABLE koli_tipi ADD COLUMN
  desi decimal(6,1) GENERATED ALWAYS AS (ROUND(en * boy * yuk / 3000, 1)) STORED;

UPDATE koli_tipi SET boy = 50 WHERE kod = 'M';

SELECT kod, en, boy, yuk, desi FROM koli_tipi ORDER BY desi;
```

```sql hata
UPDATE koli_tipi SET desi = 5 WHERE kod = 'M';
```

Bu sütuna sen değer yazamazsın ama `WHERE` içinde kullanır, index bile koyarsın. İki türü var:

| Tür | Değer nerede? | Ne zaman? |
|---|---|---|
| `STORED` | Diskte. Satır yazılırken hesaplanır | Çok okunuyor, hesabı pahalı |
| `VIRTUAL` | Hiçbir yerde. Okunurken hesaplanır | Yer tutmasın, var olan dev tabloya anında eklensin |

Hiçbirini yazmazsan `VIRTUAL` olur. İkisine de index konur. Formül yalnızca **aynı satırın** sütunlarına bakabilir ve sonucu hep aynı olan işlevleri kullanabilir: `now()` olmaz.

## Numara üretmek: AUTO_INCREMENT

`AUTO_INCREMENT` yazan sütuna değer vermezsen MySQL sıradaki numarayı koyar. Tabloda böyle tek bir sütun olur ve o sütun bir anahtarın başında olmak zorundadır. Kaçtan başlayacağını tablonun sonuna yazarsın:

```sql
CREATE TABLE fis (
  no     bigint AUTO_INCREMENT PRIMARY KEY,
  tutar  decimal(8,2)
) AUTO_INCREMENT = 5000;

INSERT INTO fis (tutar) VALUES (120);

SELECT LAST_INSERT_ID() AS verilen_numara;

INSERT INTO fis (tutar) VALUES (85.5);

SELECT * FROM fis ORDER BY no;
```

`LAST_INSERT_ID()`, bu bağlantıda **senin** son aldığın numaradır. Aynı anda başkası da satır eklese seninkini görürsün. Tek `INSERT` ile birkaç satır eklediysen **ilkinin** numarasını verir.

> [!is] Numaralar neden atlıyor?
> `AUTO_INCREMENT` boşluksuz sayı **garanti etmez**. `ROLLBACK` yaptığında numara geri gelmez, tekrara takılan `INSERT` de bir numara harcar. Fatura numarası gibi boşluk olmaması gereken yerde kullanma. O yalnızca "aynısı olmasın" diye vardır.

Numarası belli satırlar yüklersen (yedekten, başka bir sistemden) sayaç kendini düzeltir, en büyük numaranın arkasından devam eder. PostgreSQL'den gelenler bunu elle yapmaya alışıktır, burada gerek yok:

```sql
INSERT INTO fis (no, tutar) VALUES (6000, 300);

INSERT INTO fis (tutar) VALUES (45);

SELECT * FROM fis ORDER BY no;
```

Sayacı ileri almak istersen `ALTER TABLE fis AUTO_INCREMENT = 7000`. `DELETE` ile bütün satırları silsen de sayaç kaldığı yerden devam eder, `TRUNCATE` ise başa sarar.

### Birden çok tablo aynı sıradan alacaksa

Oracle, PostgreSQL ve SQL Server'da bunun için tablodan bağımsız bir **sequence** kurarsın. MySQL'de sequence yok. Aynı işi tek satırlık bir sayaç tablosu görür:

```sql
CREATE TABLE sayac (
  ad      varchar(30) PRIMARY KEY,
  numara  bigint NOT NULL
);

INSERT INTO sayac VALUES ('belge_no', 1000);

UPDATE sayac
SET    numara = LAST_INSERT_ID(numara + 1)
WHERE  ad = 'belge_no';

SELECT LAST_INSERT_ID() AS belge_no;
```

`LAST_INSERT_ID(...)` içine yazdığın değeri hem sütuna koyar hem de senin bağlantın için aklında tutar. İki kişi aynı anda çalıştırsa biri ötekini bekler, ikisi de ayrı numara alır. Numarayı kullandığın transaction ile aynı yerde yaparsan `ROLLBACK` numarayı da geri alır, boşluk da kalmaz. Bedeli, herkesin sıraya girmesidir.

## Görünmez sütun

Yeni sütun, `SELECT *` yazan ya da sütun adı vermeden `INSERT` eden eski uygulamayı bozabilir. Sütunu `INVISIBLE` yaparsan adını açıkça yazmayan kimse onu görmez:

```sql
ALTER TABLE koli_tipi ADD COLUMN raf varchar(10) DEFAULT 'A1' INVISIBLE;

SELECT * FROM koli_tipi WHERE kod = 'S';

SELECT kod, raf FROM koli_tipi WHERE kod = 'S';
```

Herkes hazır olunca `ALTER TABLE koli_tipi ALTER COLUMN raf SET VISIBLE` dersin.

## Sütunun içine kural: düzenli ifade ve ENUM

Oracle ve PostgreSQL'de bir kuralı `DOMAIN` olarak bir kere yazıp tip gibi kullanırsın. MySQL'de `DOMAIN` yok, kuralı her tabloda `CHECK` ile yeniden yazarsın. E-posta için:

```sql
CREATE TABLE bulten (
  uye_id int AUTO_INCREMENT PRIMARY KEY,
  eposta varchar(120),
  CONSTRAINT bulten_eposta_ck CHECK (REGEXP_LIKE(eposta, '^[^@ ]+@[^@ ]+[.][a-z]{2,}$'))
);

INSERT INTO bulten (eposta) VALUES ('oya@leylek.example');
```

```sql hata
INSERT INTO bulten (eposta) VALUES ('kerem@posta');
```

Yalnızca birkaç sabit değer olacaksa `durum enum('ACIK', 'KAPALI')` da var: sıralaması yazdığın sırada olur ama aradan değer **çıkarmak** zordur. Sık değişecekse ya da birçok tabloda kullanılacaksa ayrı bir tablo ve yabancı anahtar daha rahattır.

```tahmin
`AUTO_INCREMENT` sütunlu tabloya bir satır ekledin, 5010 numarasını aldı. Sonra `ROLLBACK` yaptın. Bir sonraki satır kaç alır?
- 5010
* 5011
- Hata verir
> `ROLLBACK` satırı geri alır, numarayı geri almaz. 5010 boşta kaldı. Sayaç transaction'dan bağımsız çalışır, yoksa satır ekleyen herkes birbirini beklerdi.
```

```alistirma 28.1 Tabloyu büyüt
`deneme_arac` tablosunda şu değişiklikleri yap:
- `plaka` 15 harfe kadar değer alabilsin
- `aktif` adında, varsayılanı `'E'` olan, boş olamayan 1 harflik bir sütun eklensin
- `aktif` yalnızca `'E'` ya da `'H'` olabilsin
tur: NESNE
nesne: deneme_arac
ipucu: Üç ayrı `ALTER TABLE` yeter: var olan sütunu değiştir, yeni sütun ekle, kural ekle.
ipucu: `MODIFY plaka varchar(15)`, `ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL`, `ADD CONSTRAINT ... CHECK (aktif IN ('E', 'H'))`.
hazirlik:
DROP TABLE IF EXISTS deneme_arac;
CREATE TABLE deneme_arac (arac_id int PRIMARY KEY, plaka varchar(8));
INSERT INTO deneme_arac VALUES (1, '34LYK01');
cozum:
ALTER TABLE deneme_arac MODIFY plaka varchar(15);

ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL;

ALTER TABLE deneme_arac ADD CONSTRAINT deneme_arac_aktif_ck CHECK (aktif IN ('E', 'H'));
test:
esit('Eski satırın aktif değeri', (SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'), 1);
---
INSERT INTO deneme_arac (arac_id, plaka) VALUES (2, '34 LYK 000 1234');
esit('15 harflik plaka eklenebilmeli', (SELECT COUNT(*) FROM deneme_arac), 2);
esit('Yazılmayan aktif E olmalı', (SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'), 2);
---
esit('aktif sütunu kaç harflik', (SELECT character_maximum_length FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = 'deneme_arac' AND column_name = 'aktif'), 1);
---
hata_bekle('aktif yalnızca E ya da H olabilir', 'INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''A'', ''X'')', 3819);
---
hata_bekle('aktif boş olamaz', 'INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''A'', NULL)', 1048);
yanlis: Kural (`CHECK`) eklenmemiş.
ALTER TABLE deneme_arac MODIFY plaka varchar(15);

ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL;
yanlis: Varsayılan değer yok: `aktif` yazılmayan yeni satır eklenemiyor.
ALTER TABLE deneme_arac MODIFY plaka varchar(15);
ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1);
UPDATE deneme_arac SET aktif = 'E';
ALTER TABLE deneme_arac MODIFY aktif varchar(1) NOT NULL;
ALTER TABLE deneme_arac ADD CONSTRAINT deneme_arac_aktif_ck CHECK (aktif IN ('E', 'H'));
```

```alistirma 28.2 Tam ad kendiliğinden
`deneme_kisi` tablosuna `tam_ad` adında bir **hesaplanan sütun** ekle: ad, bir boşluk, soyad. Ad değişince kendiliğinden değişmeli.
tur: NESNE
nesne: deneme_kisi
hazirlik:
DROP TABLE IF EXISTS deneme_kisi;
CREATE TABLE deneme_kisi AS SELECT calisan_id, ad, soyad FROM calisan WHERE sube_id = 4;
ipucu: Hesaplanan sütuna sen değer yazmazsın, eklerken formülünü ayraç içinde verirsin.
ipucu: `ALTER TABLE deneme_kisi ADD COLUMN tam_ad varchar(80) GENERATED ALWAYS AS (CONCAT(ad, ' ', soyad))`
cozum:
ALTER TABLE deneme_kisi ADD COLUMN
  tam_ad varchar(80) GENERATED ALWAYS AS (CONCAT(ad, ' ', soyad)) STORED;
test:
esit('Murat''ın tam adı', (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Tez'), 1);
---
UPDATE deneme_kisi SET soyad = 'Teztepe' WHERE calisan_id = 111;
esit('Soyad değişince tam_ad da değişmeli', (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Teztepe'), 1);
yanlis: Bu sıradan bir sütun, ad değişince eski kalır.
ALTER TABLE deneme_kisi ADD COLUMN tam_ad varchar(80);

UPDATE deneme_kisi SET tam_ad = CONCAT(ad, ' ', soyad);
```

```alistirma 28.3 Numarayı veritabanı versin
İadeleri tutacak `iade` tablosunu kur: `iade_no` birincil anahtar olsun, numarayı MySQL versin ve **1000'den** başlasın. `gonderi_id` sayı, boş olamaz.
tur: NESNE
nesne: iade
ipucu: Numarayı veritabanının vermesi sütunun özelliği, nereden başlayacağı ise tablonun özelliğidir.
ipucu: Sütuna `AUTO_INCREMENT PRIMARY KEY`, kapanan ayraçtan sonra `AUTO_INCREMENT = 1000`.
hazirlik:
DROP TABLE IF EXISTS iade;
baslangic:
CREATE TABLE iade (
  iade_no    int,
  gonderi_id int
);
cozum:
CREATE TABLE iade (
  iade_no    int AUTO_INCREMENT PRIMARY KEY,
  gonderi_id int NOT NULL
) AUTO_INCREMENT = 1000;
aciklama: Oracle, PostgreSQL ve SQL Server'da bu soru bir **sequence** kurdurur. MySQL'de sequence olmadığı için sayaç tablonun içinde durur.
test:
INSERT INTO iade (gonderi_id) VALUES (1001);
INSERT INTO iade (gonderi_id) VALUES (1002);
esit('Numaralar kendiliğinden ve ayrı ayrı verilmeli', (SELECT COUNT(DISTINCT iade_no) FROM iade), 2);
dogru('Numaralar 1000''den başlamalı', (SELECT MIN(iade_no) BETWEEN 1000 AND 1999 FROM iade));
---
hata_bekle('gonderi_id boş olamaz', 'INSERT INTO iade (gonderi_id) VALUES (NULL)', 1048);
---
esit('Birincil anahtar olmalı', (SELECT COUNT(*) FROM information_schema.table_constraints WHERE table_schema = DATABASE() AND table_name = 'iade' AND constraint_type = 'PRIMARY KEY'), 1);
yanlis: Numaralar 1'den başlıyor.
CREATE TABLE iade (iade_no int AUTO_INCREMENT PRIMARY KEY, gonderi_id int NOT NULL);
yanlis: Varsayılan değer sabit, ikinci satır aynı numarayı alıp hata veriyor.
CREATE TABLE iade (iade_no int DEFAULT 1000 PRIMARY KEY, gonderi_id int NOT NULL);
dogru: Sayacı sonradan da ayarlayabilirsin.
CREATE TABLE iade (iade_no int AUTO_INCREMENT PRIMARY KEY, gonderi_id int NOT NULL); ALTER TABLE iade AUTO_INCREMENT = 1000;
```
