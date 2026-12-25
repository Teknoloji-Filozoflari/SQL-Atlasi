---
no: 28
ad: Tabloyu değiştirmek, numara üretmek, hesaplanan sütun
kisim: 4
ozet: ALTER TABLE, sequence, identity, hesaplanan sütun ve domain.
---
Tablo kurulduğu gibi kalmaz. Altı ay sonra bir sütun daha gerekir, birinin boyu yetmez, bir kural eklenir. İçinde veri varken değiştirmek, boş tabloyu kurmaktan daha dikkat ister.

Üzerinde çalışacağımız tablo:

```sql
CREATE TABLE koli_tipi (
  kod        varchar(5),
  ad         varchar(20),
  en         numeric(5,1),
  boy        numeric(5,1),
  yukseklik  numeric(5,1)
);

INSERT INTO koli_tipi VALUES
  ('S', 'Küçük', 20, 30, 15),
  ('M', 'Orta',  35, 45, 25),
  ('L', 'Büyük', 60, 60, 50);
```

## ALTER TABLE

```sql
ALTER TABLE koli_tipi ADD COLUMN fiyat numeric(6,2) DEFAULT 0 NOT NULL;

ALTER TABLE koli_tipi ALTER COLUMN ad TYPE varchar(40);

ALTER TABLE koli_tipi ADD CONSTRAINT koli_tipi_pk PRIMARY KEY (kod);

ALTER TABLE koli_tipi RENAME COLUMN yukseklik TO yuk;

SELECT * FROM koli_tipi ORDER BY en;
```

Eski satırlara da `fiyat` olarak 0 geldi. `DEFAULT` yazmadan `NOT NULL` sütun ekleseydik hata alırdık, çünkü var olan satırlar o anda boş kalırdı:

```sql hata
ALTER TABLE koli_tipi ADD COLUMN renk varchar(10) NOT NULL;
```

Bir sütunun boş olup olamayacağını sonradan da değiştirirsin: `ALTER COLUMN ad SET NOT NULL`, tersi `DROP NOT NULL`. Varsayılan değer için `SET DEFAULT ...` ve `DROP DEFAULT`.

Daraltmak da kontrol edilir. İçindeki değer sığmıyorsa PostgreSQL izin vermez:

```sql hata
ALTER TABLE koli_tipi ALTER COLUMN ad TYPE varchar(3);
```

Tip bütünüyle değişecekse nasıl çevrileceğini `USING` ile söylersin. Metin olarak tutulmuş bir tarihi düzeltmek gibi: `ALTER COLUMN tarih TYPE date USING to_date(tarih, 'DD.MM.YYYY')`.

### Var olan veri kurala uymuyorsa

Yeni kural koyarken PostgreSQL bütün eski satırları kontrol eder. Bir tanesi bile uymazsa kural eklenmez:

```sql hata
ALTER TABLE koli_tipi ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0);
```

İki yolun var: önce veriyi düzeltmek ya da `NOT VALID` ile "eskilere bakma, bundan sonrakilere uygula" demek:

```sql
ALTER TABLE koli_tipi ADD CONSTRAINT koli_fiyat_ck CHECK (fiyat > 0) NOT VALID;
```

```sql hata
INSERT INTO koli_tipi (kod, ad, en, boy, yuk) VALUES ('XL', 'Dev', 80, 80, 80);
```

Eski satırları düzelttikten sonra `ALTER TABLE koli_tipi VALIDATE CONSTRAINT koli_fiyat_ck` dersin, kural onları da kapsar.

### Sütunu kaldırmak

```sql
ALTER TABLE koli_tipi DROP COLUMN fiyat;
```

Bu komut dev tabloda bile anında biter: PostgreSQL satırları yeniden yazmaz, sütunu yalnızca yok sayar. Yeri, satırlar güncellendikçe geri kazanılır.

> [!dikkat] Büyük tabloda asıl tehlike: kilit
> `ALTER TABLE` tabloyu kısa bir süre **herkese** kapatır, okuyanlara bile. Komut bir anda bitse de önünde uzun süren bir sorgu varsa onu bekler, o sırada gelen herkes de senin arkanda sıraya girer. Canlıda önce `SET lock_timeout = '3s'` de: üç saniyede kilidi alamazsa vazgeçer, sen sonra yeniden denersin. Tipi değiştirmek (`varchar` büyütmek dışında) çoğunlukla bütün tabloyu yeniden yazar, onu sakin saate bırak.

> [!bilgi] Hepsi ya da hiçbiri
> Birkaç `ALTER TABLE`'ı `BEGIN` ile `COMMIT` arasına koyabilirsin ([[26]]). Üçüncüsü hata verirse ilk ikisi de geri alınır.

## Hesaplanan sütun

Desi, en × boy × yükseklik / 3000 demek. Bunu saklarsan bir gün ölçü değişir, desi eski kalır. Sorguda her seferinde yazarsan bir yerde yanlış yazarsın. **Hesaplanan sütun** (generated column) ikisini de çözer: formülü tabloya yazarsın, değeri PostgreSQL hesaplar.

```sql
ALTER TABLE koli_tipi ADD COLUMN
  desi numeric GENERATED ALWAYS AS (ROUND(en * boy * yuk / 3000, 1)) STORED;

UPDATE koli_tipi SET boy = 50 WHERE kod = 'M';

SELECT kod, en, boy, yuk, desi FROM koli_tipi ORDER BY desi;
```

```sql hata
UPDATE koli_tipi SET desi = 5 WHERE kod = 'M';
```

Bu sütuna sen değer yazamazsın ama `WHERE` içinde kullanır, index bile koyarsın. İki türü var:

| Tür | Değer nerede? | Ne zaman? |
|---|---|---|
| `STORED` | Diskte. Satır yazılırken hesaplanır | Çok okunuyor ya da index gerekiyor |
| `VIRTUAL` {18+} | Hiçbir yerde. Okunurken hesaplanır | Yer tutmasın, var olan dev tabloya anında eklensin. Index konmaz |

{18+} Hiçbirini yazmazsan `VIRTUAL` olur. PostgreSQL 17 ve öncesinde yalnızca `STORED` var ve yazmak zorundasın. Formül yalnızca **aynı satırın** sütunlarına bakabilir ve sonucu hep aynı olan işlevleri kullanabilir: `now()` olmaz.

## Numara üretmek: sequence

`IDENTITY` arka planda bir **sequence** (sıra üreteci) kullanır. Doğrudan da kurabilirsin, birden çok tablonun aynı sıradan numara alması gerekince işe yarar:

```sql
CREATE SEQUENCE fis_no START WITH 5000 INCREMENT BY 1;

SELECT nextval('fis_no') AS birinci;

SELECT nextval('fis_no') AS ikinci;

SELECT currval('fis_no') AS su_anki;
```

- `nextval`: sıradaki numarayı alır. Bir daha kimseye verilmez.
- `currval`: bu oturumda **senin** son aldığın numara. Az önce eklediğin satırın numarasını öğrenmek için buna gerek yok, `INSERT ... RETURNING no` yaz ([[24]]).

> [!is] Numaralar neden atlıyor?
> Sequence boşluksuz sayı **garanti etmez**. `ROLLBACK` yaptığında numara geri gelmez, hata veren `INSERT` de bir numara harcar. `CACHE` yazdıysan her bağlantı kendine bir demet numara ayırır, kullanmadıkları uçar. Fatura numarası gibi boşluk olmaması gereken yerde sequence kullanma. Sequence yalnızca "aynısı olmasın" diye vardır.

Sütunun varsayılanı da sequence olabilir:

```sql
CREATE TABLE fis (
  no     bigint DEFAULT nextval('fis_no') PRIMARY KEY,
  tutar  numeric(8,2)
);

INSERT INTO fis (tutar) VALUES (120), (85.5);

SELECT * FROM fis ORDER BY no;
```

### Sayaç geride kalırsa

Tabloya numarası belli satırlar yüklersen (yedekten, başka bir sistemden) sequence bundan haberdar olmaz. Sonra ilk sıradan `INSERT`'te şaşırtıcı bir hata çıkar:

```sql
INSERT INTO fis (no, tutar) VALUES (5004, 300);
```

```sql hata
INSERT INTO fis (tutar) VALUES (45);
```

Sayaç 5004'ü verdi, o numara doluydu. Sayacı tablodaki en büyük numaraya getir:

```sql
SELECT setval('fis_no', (SELECT MAX(no) FROM fis)) AS sayac;

INSERT INTO fis (tutar) VALUES (45) RETURNING no, tutar;
```

`IDENTITY` sütununun arkasındaki sequence'in adını `pg_get_serial_sequence('arac', 'arac_id')` söyler.

> [!bilgi] serial görürsen
> Eski PostgreSQL tablolarında `no serial` yazar. O da arka planda bir sequence kurar. Yeni tabloda `GENERATED ... AS IDENTITY` yaz: SQL standardı budur ve yetkisi tabloyla birlikte gelir.

> [!bilgi] Görünmez sütun yok
> Oracle'da sütunu `INVISIBLE` yapıp `SELECT *`'tan gizleyebilirsin. PostgreSQL'de bunun karşılığı yok. `SELECT *` yazan eski uygulamayı bozmamak için ona bir **view** verirsin ([[29]]). Yeni sütun her zaman en sona eklenir, sırası değiştirilemez.

## Aynı kuralı her yerde kullanmak: domain

E-posta sütunu on tabloda var ve onunda da aynı kontrol gerekli. Kuralı bir kere yaz, tiplermiş gibi kullan:

```sql
CREATE DOMAIN eposta_d AS varchar(120)
  CONSTRAINT eposta_ck CHECK (VALUE ~ '^[^@ ]+@[^@ ]+\.[a-z]{2,}$');

CREATE TABLE bulten (
  uye_id integer GENERATED BY DEFAULT AS IDENTITY,
  eposta eposta_d
);

INSERT INTO bulten (eposta) VALUES ('oya@leylek.example');
```

```sql hata
INSERT INTO bulten (eposta) VALUES ('kerem@posta');
```

Kuralın içinde değerin adı `VALUE`'dur. Yalnızca birkaç sabit değer olacaksa `CREATE TYPE durum_t AS ENUM ('ACIK', 'KAPALI')` da var: sıralaması yazdığın sırada olur ama değer **çıkarmak** zordur. Sık değişecekse ayrı bir tablo ve yabancı anahtar daha rahattır.

```tahmin
Sequence'ten 5010 numarasını alıp satırı ekledin, sonra `ROLLBACK` yaptın. Yeniden `nextval` dersen kaç gelir?
- 5010
* 5011
- Hata verir
> `ROLLBACK` satırı geri alır, numarayı geri almaz. 5010 boşta kaldı. Sequence transaction'dan bağımsız çalışır.
```

```alistirma 28.1 Tabloyu büyüt
`deneme_arac` tablosunda şu değişiklikleri yap:
- `plaka` 15 harfe kadar değer alabilsin
- `aktif` adında, varsayılanı `'E'` olan, boş olamayan 1 harflik bir sütun eklensin
- `aktif` yalnızca `'E'` ya da `'H'` olabilsin
tur: NESNE
nesne: deneme_arac
ipucu: Üç ayrı `ALTER TABLE` yeter: var olan sütunu değiştir, yeni sütun ekle, kural ekle.
ipucu: `ALTER COLUMN plaka TYPE varchar(15)`, `ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL`, `ADD CONSTRAINT ... CHECK (aktif IN ('E', 'H'))`.
hazirlik:
DROP TABLE IF EXISTS deneme_arac;
CREATE TABLE deneme_arac (arac_id integer PRIMARY KEY, plaka varchar(8));
INSERT INTO deneme_arac VALUES (1, '34LYK01');
cozum:
ALTER TABLE deneme_arac ALTER COLUMN plaka TYPE varchar(15);

ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL;

ALTER TABLE deneme_arac ADD CONSTRAINT deneme_arac_aktif_ck CHECK (aktif IN ('E', 'H'));
test:
esit('Eski satırın aktif değeri', say($q$SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'$q$), 1);
---
EXECUTE $q$INSERT INTO deneme_arac (arac_id, plaka) VALUES (2, '34 LYK 000 1234')$q$;
esit('15 harflik plaka eklenebilmeli', say('SELECT COUNT(*) FROM deneme_arac'), 2);
esit('Yazılmayan aktif E olmalı', say($q$SELECT COUNT(*) FROM deneme_arac WHERE aktif = 'E'$q$), 2);
---
esit('aktif sütunu kaç harflik', say($q$SELECT character_maximum_length FROM information_schema.columns WHERE table_schema = current_schema() AND table_name = 'deneme_arac' AND column_name = 'aktif'$q$), 1);
---
hata_bekle('aktif yalnızca E ya da H olabilir', $q$INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, 'A', 'X')$q$, '23514');
---
hata_bekle('aktif boş olamaz', $q$INSERT INTO deneme_arac (arac_id, plaka, aktif) VALUES (2, 'A', NULL)$q$, '23502');
yanlis: Kural (`CHECK`) eklenmemiş.
ALTER TABLE deneme_arac ALTER COLUMN plaka TYPE varchar(15);

ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1) DEFAULT 'E' NOT NULL;
yanlis: Varsayılan değer yok: `aktif` yazılmayan yeni satır eklenemiyor.
ALTER TABLE deneme_arac ALTER COLUMN plaka TYPE varchar(15);
ALTER TABLE deneme_arac ADD COLUMN aktif varchar(1);
UPDATE deneme_arac SET aktif = 'E';
ALTER TABLE deneme_arac ALTER COLUMN aktif SET NOT NULL;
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
ipucu: `ALTER TABLE deneme_kisi ADD COLUMN tam_ad text GENERATED ALWAYS AS (ad || ' ' || soyad) STORED`
cozum:
ALTER TABLE deneme_kisi ADD COLUMN
  tam_ad varchar(80) GENERATED ALWAYS AS (ad || ' ' || soyad) STORED;
test:
esit('Murat''ın tam adı', say($q$SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Tez'$q$), 1);
---
EXECUTE $q$UPDATE deneme_kisi SET soyad = 'Teztepe' WHERE calisan_id = 111$q$;
esit('Soyad değişince tam_ad da değişmeli', say($q$SELECT COUNT(*) FROM deneme_kisi WHERE calisan_id = 111 AND tam_ad = 'Murat Teztepe'$q$), 1);
yanlis: Bu sıradan bir sütun, ad değişince eski kalır.
ALTER TABLE deneme_kisi ADD COLUMN tam_ad varchar(80);

UPDATE deneme_kisi SET tam_ad = ad || ' ' || soyad;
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
esit('Artış miktarı', say($q$SELECT increment_by FROM pg_sequences WHERE schemaname = current_schema() AND sequencename = 'iade_no'$q$), 10);
esit('Başlangıç numarası', say($q$SELECT start_value FROM pg_sequences WHERE schemaname = current_schema() AND sequencename = 'iade_no'$q$), 1000);
yanlis: Birer birer artıyor.
CREATE SEQUENCE iade_no START WITH 1000;
```
