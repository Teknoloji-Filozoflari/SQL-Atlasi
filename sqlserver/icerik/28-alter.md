---
no: 28
ad: Tabloyu değiştirmek, numara üretmek, hesaplanan sütun
kisim: 4
ozet: ALTER TABLE, identity, sequence ve hesaplanan sütun.
---
Tablo kurulduğu gibi kalmaz. Altı ay sonra bir sütun daha gerekir, birinin boyu yetmez, bir kural eklenir. İçinde veri varken değiştirmek, boş tabloyu kurmaktan daha dikkat ister.

Üzerinde çalışacağımız tablo:

```sql
CREATE TABLE koli_tipi (
  kod        nvarchar(5) NOT NULL,
  ad         nvarchar(20),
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
ALTER TABLE koli_tipi ADD fiyat decimal(6,2) NOT NULL
  CONSTRAINT koli_fiyat_df DEFAULT 0;

ALTER TABLE koli_tipi ALTER COLUMN ad nvarchar(40);

ALTER TABLE koli_tipi ADD CONSTRAINT koli_tipi_pk PRIMARY KEY (kod);

EXEC sp_rename 'koli_tipi.yukseklik', 'yuk', 'COLUMN';
```

```sql
SELECT * FROM koli_tipi ORDER BY en;
```

- Eklerken `ADD` yazılır, `COLUMN` **yazılmaz**. Değiştirirken `ALTER COLUMN` yazılır.
- `ALTER TABLE ... RENAME` yok. Sütun, tablo ve kısıt adlarını `sp_rename` adlı hazır prosedür değiştirir.
- `sp_rename` view'lara ve prosedürlere **dokunmaz**. Eski adı kullanan her şey bozulur, uyarı da bunu söyler.

Eski satırlara da `fiyat` olarak 0 geldi. `DEFAULT` yazmadan `NOT NULL` sütun ekleseydik hata alırdık, çünkü var olan satırlar o anda boş kalırdı:

```sql hata
ALTER TABLE koli_tipi ADD renk nvarchar(10) NOT NULL;
```

Daraltmak da kontrol edilir. İçindeki değer sığmıyorsa SQL Server izin vermez:

```sql hata
ALTER TABLE koli_tipi ALTER COLUMN ad nvarchar(3);
```

> [!dikkat] ALTER COLUMN'da NOT NULL'u yeniden yaz
> `ALTER COLUMN` sütunun **bütün** tanımını ister. `NOT NULL` olan bir sütunun boyunu büyütürken `NOT NULL` yazmazsan sütun sessizce boş olabilir hale gelir.

> [!is] Aynı pencerede "Invalid column name"
> Sütunu ekleyip hemen altında kullandın, SQL Server "böyle bir sütun yok" dedi. Birlikte gönderilen komutları önce topluca okur, o sırada sütun daha yoktur. DBeaver komutları tek tek yollarsa sorun çıkmaz. SSMS'te araya `GO` satırı koyarsın.

### Var olan veri kurala uymuyorsa

Yeni kural koyarken SQL Server bütün eski satırları kontrol eder. Bir tanesi bile uymazsa kural eklenmez:

```sql hata
ALTER TABLE koli_tipi ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0);
```

İki yolun var: önce veriyi düzeltmek ya da `WITH NOCHECK` ile "eskilere bakma, bundan sonrakilere uygula" demek:

```sql
ALTER TABLE koli_tipi WITH NOCHECK
  ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0);
```

```sql hata
INSERT INTO koli_tipi (kod, ad, en, boy, yuk) VALUES ('XL', 'Dev', 80, 80, 80);
```

SQL Server böyle bir kurala **güvenmez** ve sorguları hızlandırırken ondan yararlanmaz. Eski satırları düzelttikten sonra ona bir kere baktır:

```sql
UPDATE koli_tipi SET fiyat = 25;

ALTER TABLE koli_tipi WITH CHECK CHECK CONSTRAINT koli_fiyat_ck;

SELECT name, is_not_trusted FROM sys.check_constraints WHERE name = 'koli_fiyat_ck';
```

`CHECK CHECK` yazım yanlışı değil: ilki "eskilere de bak", ikincisi "kuralı aç" demek.

### Sütunu kaldırmak

```sql hata
ALTER TABLE koli_tipi DROP COLUMN fiyat;
```

Sütuna bağlı kurallar varken sütun gitmez, varsayılan değer de bir kuraldır. Önce onları kaldırırsın. Adlarını kendin koyduysan tek satır:

```sql
ALTER TABLE koli_tipi DROP CONSTRAINT koli_fiyat_ck, koli_fiyat_df;

ALTER TABLE koli_tipi DROP COLUMN fiyat;
```

[[27]]. bölümde "`DEFAULT`'a da ad ver" dememizin sebebi bu. Vermeseydin önce rastgele üretilmiş adı arardın.

> [!dikkat] Büyük tabloda asıl tehlike: kilit
> `ALTER TABLE` tabloyu bir süre **herkese** kapatır. Komut bir anda bitse de önünde uzun süren bir sorgu varsa onu bekler, o sırada gelen herkes de senin arkanda sıraya girer. Canlıda önce `SET LOCK_TIMEOUT 3000` de: üç saniyede kilidi alamazsa vazgeçer, sen sonra yeniden denersin. Tipi değiştirmek çoğunlukla bütün tabloyu yeniden yazar, onu sakin saate bırak.

> [!bilgi] Hepsi ya da hiçbiri
> Birkaç `ALTER TABLE`'ı `SET XACT_ABORT ON` ile bir transaction'a koyabilirsin ([[26]]). Üçüncüsü hata verirse ilk ikisi de geri alınır.

## Hesaplanan sütun

Desi, en × boy × yükseklik / 3000 demek. Bunu saklarsan bir gün ölçü değişir, desi eski kalır. Sorguda her seferinde yazarsan bir yerde yanlış yazarsın. **Hesaplanan sütun** (computed column) ikisini de çözer: formülü tabloya yazarsın, değeri SQL Server hesaplar. Tipini yazmazsın, formülden çıkar:

```sql
ALTER TABLE koli_tipi ADD
  desi AS CAST(en * boy * yuk / 3000 AS decimal(10,1));

UPDATE koli_tipi SET boy = 50 WHERE kod = 'M';
```

```sql
SELECT kod, en, boy, yuk, desi FROM koli_tipi ORDER BY desi;
```

```sql hata
UPDATE koli_tipi SET desi = 5 WHERE kod = 'M';
```

Bu sütuna sen değer yazamazsın ama `WHERE` içinde kullanır, index bile koyarsın. İki türü var:

| Yazım | Değer nerede? | Ne zaman? |
|---|---|---|
| `desi AS (...)` | Hiçbir yerde. Okunurken hesaplanır | Yer tutmasın, var olan dev tabloya anında eklensin |
| `desi AS (...) PERSISTED` | Diskte. Satır yazılırken hesaplanır | Formül pahalı ve sütun çok okunuyor |

Formül yalnızca **aynı satırın** sütunlarına bakabilir, içine alt sorgu yazılamaz. `GETDATE()` gibi sonucu her seferinde değişen bir işlev varsa sütun ne `PERSISTED` olur ne index alır.

## Numara üretmek: IDENTITY

Az önce eklediğin satırın numarasını nasıl öğrenirsin?

```sql
CREATE TABLE fatura (
  no     int IDENTITY(1, 1) PRIMARY KEY,
  tutar  decimal(8,2)
);

INSERT INTO fatura (tutar) VALUES (120), (85.5);

SELECT SCOPE_IDENTITY() AS son_numara;
```

`SCOPE_IDENTITY()` **senin** son aldığın numarayı verir. Eski kodda göreceğin `@@IDENTITY` arada bir tetikleyici çalıştıysa onun numarasını da verebilir. Birden çok satır eklediysen `OUTPUT inserted.no` hepsini döndürür ([[24]]).

Numarayı kendin yazmak yasaktır:

```sql hata
INSERT INTO fatura (no, tutar) VALUES (50, 300);
```

Başka bir sistemden numaralı satır taşırken bunu bir süreliğine açarsın:

```sql
SET IDENTITY_INSERT fatura ON;

INSERT INTO fatura (no, tutar) VALUES (50, 300);

SET IDENTITY_INSERT fatura OFF;

INSERT INTO fatura (tutar) VALUES (45);

SELECT * FROM fatura ORDER BY no;
```

Sayaç 50'yi gördü ve 51'den devam etti. Sayacı elle ayarlaman gerekirse `DBCC CHECKIDENT ('fatura', RESEED, 100)`.

## Birden çok tabloya tek sıra: SEQUENCE

`IDENTITY` tek tabloya aittir. İki tablonun aynı sıradan numara alması gerekiyorsa bağımsız bir **sequence** (sıra üreteci) kurarsın:

```sql
CREATE SEQUENCE fis_no AS int START WITH 5000 INCREMENT BY 1;

SELECT NEXT VALUE FOR fis_no AS birinci;

SELECT NEXT VALUE FOR fis_no AS ikinci;

SELECT CAST(current_value AS int) AS son_verilen FROM sys.sequences WHERE name = 'fis_no';
```

`NEXT VALUE FOR` sıradaki numarayı alır, bir daha kimseye vermez. Sütunun varsayılanı da olabilir:

```sql
CREATE TABLE fis (
  no     int CONSTRAINT fis_no_df DEFAULT (NEXT VALUE FOR fis_no) PRIMARY KEY,
  tutar  decimal(8,2)
);

INSERT INTO fis (tutar) VALUES (120), (85.5);

SELECT * FROM fis ORDER BY no;
```

> [!is] Numaralar neden atlıyor?
> Ne `IDENTITY` ne sequence boşluksuz sayı **garanti eder**. `ROLLBACK` yaptığında numara geri gelmez, hata veren `INSERT` de bir numara harcar. SQL Server ayrıca numaraları önden ayırır, sunucu aniden kapanırsa `int` bir `IDENTITY` 1000 kadar ileri zıplayabilir. Fatura numarası gibi boşluk olmaması gereken yerde ikisini de kullanma. Yalnızca "aynısı olmasın" diye varlar.

### Sayaç geride kalırsa

`IDENTITY` elle yazılan numarayı gördü. Sequence görmez, tablodan haberi yoktur:

```sql
INSERT INTO fis (no, tutar) VALUES (5004, 300);
```

```sql hata
INSERT INTO fis (tutar) VALUES (45);
```

Sayaç 5004'ü verdi, o numara doluydu. Sayacı tablodaki en büyük numaranın ilerisine al. `RESTART WITH` sabit sayı ister, sorgu yazamazsın:

```sql
SELECT MAX(no) + 1 AS yeni_baslangic FROM fis;

ALTER SEQUENCE fis_no RESTART WITH 5005;

INSERT INTO fis (tutar) OUTPUT inserted.no, inserted.tutar VALUES (45);
```

> [!bilgi] Oracle ve PostgreSQL'den geliyorsan
> Oracle'daki `INVISIBLE` sütun ve PostgreSQL'deki `CREATE DOMAIN` (kuralıyla birlikte gelen tip) SQL Server'da yok. `CREATE TYPE eposta_t FROM nvarchar(120)` ile bir tipe ad takabilirsin ama kural taşımaz, `CHECK`'i her tabloda yeniden yazarsın. Yeni sütun her zaman en sona eklenir, sırası değiştirilemez.

```tahmin
Sequence'ten 5010 numarasını alıp satırı ekledin, sonra `ROLLBACK` yaptın. Yeniden `NEXT VALUE FOR` dersen kaç gelir?
- 5010
* 5011
- Hata verir
> `ROLLBACK` satırı geri alır, numarayı geri almaz. 5010 boşta kaldı. Sequence transaction'dan bağımsız çalışır.
```

```alistirma 28.1 Tabloyu büyüt
`deneme_arac` tablosunda şu değişiklikleri yap:
- `plaka` 15 harfe kadar değer alabilsin, boş olamamaya **devam etsin**
- `aktif` adında, varsayılanı `'E'` olan, boş olamayan 1 harflik bir sütun eklensin
- `aktif` yalnızca `'E'` ya da `'H'` olabilsin
tur: NESNE
nesne: deneme_arac
ipucu: Üç ayrı `ALTER TABLE` yeter: var olan sütunu değiştir, yeni sütun ekle, kural ekle.
ipucu: `ALTER COLUMN plaka nvarchar(15) NOT NULL`, `ADD aktif nvarchar(1) NOT NULL DEFAULT 'E'`, `ADD CONSTRAINT ... CHECK (aktif IN ('E', 'H'))`.
hazirlik:
DROP TABLE IF EXISTS deneme_arac;
CREATE TABLE deneme_arac (arac_id int PRIMARY KEY, plaka nvarchar(8) NOT NULL);
INSERT INTO deneme_arac VALUES (1, '34LYK01');
cozum:
ALTER TABLE deneme_arac ALTER COLUMN plaka nvarchar(15) NOT NULL;

ALTER TABLE deneme_arac ADD aktif nvarchar(1) NOT NULL
  CONSTRAINT deneme_arac_aktif_df DEFAULT 'E';

ALTER TABLE deneme_arac ADD CONSTRAINT deneme_arac_aktif_ck CHECK (aktif IN ('E', 'H'));
test:
esit('Eski satırın aktif değeri', (SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'), 1);
---
INSERT INTO deneme_arac (arac_id, plaka) VALUES (2, '34 LYK 000 1234');
esit('15 harflik plaka eklenebilmeli', (SELECT COUNT(*) FROM deneme_arac), 2);
esit('Yazılmayan aktif E olmalı', (SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'), 2);
---
esit('aktif sütunu kaç harflik', (SELECT CHARACTER_MAXIMUM_LENGTH FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'deneme_arac' AND COLUMN_NAME = 'aktif'), 1);
---
hata_bekle('aktif yalnızca E ya da H olabilir', 'INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''A'', ''X'')', 547);
---
hata_bekle('aktif boş olamaz', 'INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, ''A'', NULL)', 515);
---
hata_bekle('plaka boş olamaz', 'INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, NULL, ''E'')', 515);
yanlis: Kural (`CHECK`) eklenmemiş.
ALTER TABLE deneme_arac ALTER COLUMN plaka nvarchar(15) NOT NULL;

ALTER TABLE deneme_arac ADD aktif nvarchar(1) NOT NULL DEFAULT 'E';
yanlis: `plaka` artık boş kalabiliyor. `ALTER COLUMN`'da `NOT NULL`'u yeniden yazman gerekir.
ALTER TABLE deneme_arac ALTER COLUMN plaka nvarchar(15);

ALTER TABLE deneme_arac ADD aktif nvarchar(1) NOT NULL DEFAULT 'E';

ALTER TABLE deneme_arac ADD CONSTRAINT deneme_arac_aktif_ck CHECK (aktif IN ('E', 'H'));
```

```alistirma 28.2 Tam ad kendiliğinden
`deneme_kisi` tablosuna `tam_ad` adında bir **hesaplanan sütun** ekle: ad, bir boşluk, soyad. Ad değişince kendiliğinden değişmeli.
tur: NESNE
nesne: deneme_kisi
hazirlik:
DROP TABLE IF EXISTS deneme_kisi;
SELECT calisan_id, ad, soyad INTO deneme_kisi FROM calisan WHERE sube_id = 4;
ipucu: Hesaplanan sütuna sen değer yazmazsın, tipini de yazmazsın. Eklerken `AS` ile formülünü verirsin.
ipucu: `ALTER TABLE deneme_kisi ADD tam_ad AS (ad + ' ' + soyad)`
cozum:
ALTER TABLE deneme_kisi ADD tam_ad AS (ad + ' ' + soyad);
test:
esit('Murat''ın tam adı', (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Tez'), 1);
---
UPDATE deneme_kisi SET soyad = 'Teztepe' WHERE calisan_id = 111;
esit('Soyad değişince tam_ad da değişmeli', (SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Teztepe'), 1);
dogru: `PERSISTED` ile diskte de tutulabilir.
ALTER TABLE deneme_kisi ADD tam_ad AS CONCAT(ad, ' ', soyad) PERSISTED;
yanlis: Bu sıradan bir sütun, ad değişince eski kalır.
ALTER TABLE deneme_kisi ADD tam_ad nvarchar(80);

UPDATE deneme_kisi SET tam_ad = ad + ' ' + soyad;
```

```alistirma 28.3 Kendi sıran
1000'den başlayan ve 10'ar artan `iade_no` adında bir sequence kur.
tur: NESNE
nesne: iade_no
ipucu: `CREATE SEQUENCE` iki şeyi ayrı ayrı sorar: nereden başlasın, kaçar artsın.
ipucu: `START WITH 1000 INCREMENT BY 10`
hazirlik:
DROP SEQUENCE IF EXISTS iade_no;
cozum:
CREATE SEQUENCE iade_no START WITH 1000 INCREMENT BY 10;
test:
esit('Artış miktarı', (SELECT CAST(increment AS bigint) FROM sys.sequences WHERE name = 'iade_no'), 10);
esit('Başlangıç numarası', (SELECT CAST(start_value AS bigint) FROM sys.sequences WHERE name = 'iade_no'), 1000);
yanlis: Birer birer artıyor.
CREATE SEQUENCE iade_no START WITH 1000;
yanlis: Başlangıç yazılmamış. SQL Server'da yazmazsan 1'den değil, tipin en küçük sayısından başlar: eksi yüklü bir sayıdan.
CREATE SEQUENCE iade_no INCREMENT BY 10;
```
