---
no: 30
ad: Veri sözlüğü: veritabanına kendini sormak
kisim: 4
ozet: Hangi tablolar var, bu sütun nerede geçiyor, buna kim bağlı? Cevabı yine SELECT ile.
---
Yeni bir işe başladın, önünde üç bin tablo var ve kimse hangisinin ne olduğunu hatırlamıyor. Seni kurtaran şu: veritabanı kendisi hakkındaki her şeyi yine **tablolarda** tutar. Bunlara veri sözlüğü denir, bildiğin `SELECT` ile okursun.

## İki kapı

Aynı bilgiye iki yoldan ulaşırsın:

| Kapı | Nasıl? | Ne zaman? |
|---|---|---|
| `INFORMATION_SCHEMA` | Okunur adlar, SQL standardı. PostgreSQL ve MySQL'de de var | Tablo, sütun, view ararken |
| `sys` (`sys.tables`, `sys.columns`, `sys.foreign_keys`...) | SQL Server'ın kendi görünümleri. Her şey burada, numaralarla bağlı | Kural, index, boyut ararken |

İkisi de yalnızca bağlı olduğun **veritabanını** ve yetkin olan nesneleri gösterir.

```sql
SELECT TABLE_SCHEMA, TABLE_NAME, TABLE_TYPE
FROM   INFORMATION_SCHEMA.TABLES
WHERE  TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi')
ORDER  BY TABLE_NAME;
```

> [!is] Adlar yazdığın gibi durur
> `CREATE TABLE Gonderi` yazarsan sözlükte `Gonderi` olarak durur. Büyük küçük harf ararken önemli mi? Veritabanının collation'ına bağlı. Bizimki `CI`, yani fark etmez. Ama Türkçe collation'da `I` ile `i` **farklı harflerdir**: `INFORMATION_SCHEMA`'yı `information_schema` diye yazarsan bulunmaz. Sistem adlarını hep göründüğü gibi yaz.

> [!bilgi] Hazır prosedürler
> `EXEC sp_help 'gonderi'` bir tablonun sütunlarını, kurallarını ve index'lerini arka arkaya sonuç tabloları halinde döker. SSMS'te tablo adını seçip Alt+F1'e basmak da aynısını yapar.

## En çok işine yarayacak altı soru

### 1. Bu tabloda ne var?

```sql
SELECT ORDINAL_POSITION AS sira, COLUMN_NAME, DATA_TYPE,
       CHARACTER_MAXIMUM_LENGTH AS harf, NUMERIC_PRECISION AS basamak, NUMERIC_SCALE AS ondalik,
       IS_NULLABLE
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME = 'gonderi'
ORDER  BY ORDINAL_POSITION;
```

`nvarchar(max)` sütunda `harf` -1 görünür. `sys.columns`'taki `max_length` ise **bayttır**, `nvarchar(60)` orada 120 yazar.

### 2. Bu sütun başka hangi tablolarda geçiyor?

```sql
SELECT t.name AS tablo, c.name AS sutun
FROM   sys.columns c
JOIN   sys.tables t ON t.object_id = c.object_id
WHERE  c.name LIKE '%sube[_]id%'
ORDER  BY t.name, c.name;
```

"Müşteri numarası nerelerde tutuluyor?" sorusunun cevabı budur. `sys.tables` view'ları saymaz, onları da istersen `sys.objects` ile birleştir. Sözlükteki görünümlerin hepsi `object_id` ile birbirine bağlanır.

### 3. Hangi kurallar var?

```sql
SELECT name AS kural, type_desc AS tur
FROM   sys.objects
WHERE  parent_object_id = OBJECT_ID('gonderi')
ORDER  BY type_desc, name;
```

`OBJECT_ID('gonderi')` adı tablonun iç numarasına çevirir, böylece birleştirme yazmadan ararsın. `CHECK` kurallarının koşulu `sys.check_constraints` içinde, `definition` sütunundadır. `gonderi`'de böyle bir kural yok, `musteri`'de var:

```sql
SELECT name, definition
FROM   sys.check_constraints
WHERE  parent_object_id = OBJECT_ID('musteri')
ORDER  BY name;
```

### 4. Bu tabloya kim bağlı?

Bir tabloyu silmeden ya da değiştirmeden önce sorulacak soru. `sys.foreign_key_columns`'ta kuralın bulunduğu tablo `parent_object_id`, işaret ettiği tablo `referenced_object_id`'dir. İkinciye göre arıyoruz:

```sahne sube tablosuna bağlı olanlar
SELECT OBJECT_NAME(k.parent_object_id)     AS bagli_tablo,
       a.name                              AS sutun,
       OBJECT_NAME(k.constraint_object_id) AS kural
FROM   sys.foreign_key_columns k
JOIN   sys.columns a
       ON  a.object_id = k.parent_object_id
       AND a.column_id = k.parent_column_id
WHERE  k.referenced_object_id = OBJECT_ID('sube')
ORDER  BY bagli_tablo, sutun
=== sube'ye işaret eden kurallar
isik: FROM   sys.foreign_key_columns k || WHERE  k.referenced_object_id = OBJECT_ID('sube')
Yabancı anahtarlardan hedefi `sube` olanları alıyoruz. Sütunlar adla değil, tablodaki sıra numarasıyla yazılı: `parent_column_id`.
--- k
SELECT OBJECT_NAME(constraint_object_id) AS "_k", OBJECT_NAME(parent_object_id) AS tablo, OBJECT_NAME(constraint_object_id) AS kural, parent_column_id FROM sys.foreign_key_columns WHERE referenced_object_id = OBJECT_ID('sube') ORDER BY 2, 3
=== O numara hangi sütun?
isik: JOIN   sys.columns a || ON  a.object_id = k.parent_object_id || AND a.column_id = k.parent_column_id
Sütunların adı `sys.columns`'ta. Tablo ve sıra numarası tutan satırı buluyoruz.
--- a
SELECT CONCAT(OBJECT_NAME(a.object_id), '-', a.column_id) AS "_k", OBJECT_NAME(a.object_id) AS tablo, a.column_id, a.name FROM sys.columns a JOIN sys.foreign_key_columns k ON a.object_id = k.parent_object_id AND a.column_id = k.parent_column_id WHERE k.referenced_object_id = OBJECT_ID('sube') ORDER BY 2, 3
--- Sonuç
sonuc
```

`sube`'nin kendisi de listede: `ust_sube_id` yine `sube`'ye bağlı.

### 5. Bunu değiştirirsem ne bozulur?

Hangi view'lar, prosedürler, fonksiyonlar bu tabloyu kullanıyor?

```sql
CREATE OR ALTER VIEW v_acik_kargo AS
SELECT takip_no, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE');
```

```sql
SELECT referencing_entity_name AS kullanan
FROM   sys.dm_sql_referencing_entities('dbo.gonderi', 'OBJECT')
WHERE  referencing_entity_name LIKE 'v[_]%'
ORDER  BY referencing_entity_name;
```

> [!dikkat] Metinle kurulan sorgular burada çıkmaz
> Prosedürün içinde sorgu metin olarak kurulup çalıştırılıyorsa SQL Server tablo adını göremez. Onları metin içinde ararsın: `SELECT OBJECT_NAME(object_id) FROM sys.sql_modules WHERE definition LIKE '%gonderi%'`.

### 6. Bu nesne nasıl kurulmuş?

```sql
SELECT OBJECT_DEFINITION(OBJECT_ID('v_acik_kargo')) AS kod;
```

View, prosedür, fonksiyon ve tetikleyicide çalışır, tabloda `NULL` verir. Tablonun komutu için DBeaver'da tabloyu açıp **DDL** sekmesine bakarsın. SSMS'te sağ tık, **Script Table as**.

## Açıklama eklemek

Senden sonra gelene en büyük iyilik. SQL Server'da biraz uzun yazılır:

```sql
EXEC sp_addextendedproperty
     @name = 'MS_Description', @value = N'Hacim ağırlığı: en x boy x yükseklik / 3000',
     @level0type = 'SCHEMA', @level0name = 'dbo',
     @level1type = 'TABLE',  @level1name = 'gonderi',
     @level2type = 'COLUMN', @level2name = 'desi';
```

```sql
SELECT c.name AS sutun, CAST(p.value AS nvarchar(200)) AS aciklama
FROM   sys.extended_properties p
JOIN   sys.columns c ON c.object_id = p.major_id AND c.column_id = p.minor_id
WHERE  p.major_id = OBJECT_ID('gonderi')
AND    p.name = 'MS_Description';
```

`MS_Description` adını sen de değiştirme, DBeaver ve SSMS açıklamayı bu adla arar.

## Şu anda ne oluyor?

`sys.dm_` ile başlayan görünümler sunucunun **o anki** halini ve sayaçlarını gösterir. En çok kullanılanı kimin ne çalıştırdığını söyler:

```sql
SELECT login_name, status, open_transaction_count AS acik
FROM   sys.dm_exec_sessions
WHERE  session_id = @@SPID;
```

`@@SPID` senin oturumunun numarası. Herkesi görmek ayrı bir yetki ister (`VIEW SERVER STATE`), yoksa yalnızca kendini görürsün. `acik` 0 değilse o oturum `BEGIN TRANSACTION` deyip bırakmış demektir: kilitleri tutuyordur ([[26]]). Kimin kimi beklettiği `sys.dm_exec_requests` içinde, `blocking_session_id` sütunundadır.

Tablonun satır sayısını ve diskte ne kadar yer kapladığını da tek satırda öğrenirsin:

```sql
EXEC sp_spaceused 'gonderi';
```

```tahmin
`gonderi` tablosunun bir sütununu sildin, komut hatasız geçti. O sütunu kullanan bir view var. Ne zaman öğrenirsin?
- Silerken, SQL Server izin vermez
* View'ı ilk kullanan hata alınca
- Hiç, view o sütunu boş gösterir
> SQL Server, `WITH SCHEMABINDING` ile kurulmamış view'ları korumaz. Silmeden önce beşinci soruyu sormak bu yüzden önemli.
```

```alistirma 30.1 Tarih sütunları
Leylek Kargo tablolarındaki (`sube`, `calisan`, `musteri`, `gonderi`, `hareket`, `odeme`, `sikayet`) bütün tarih sütunlarını (`date` ve `datetime2`) bul: tablo adı, sütun adı, veri tipi.
ipucu: Bütün sütunların listesi `INFORMATION_SCHEMA.COLUMNS` içinde. Önce `DATA_TYPE` değerlerine bir bak: ayraçlı sayı orada yazmıyor.
ipucu: `DATA_TYPE IN ('date', 'datetime2')`, yanına tablo adları için ikinci bir `IN`.
cozum:
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet')
AND    DATA_TYPE IN ('date', 'datetime2');
yanlis: Yalnızca `date` aranmış. Saatli sütunlar `datetime2` tipinde, onlar kaybolmuş.
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND DATA_TYPE = 'date'
yanlis: Hiç satır gelmedi. Sözlükte tipin adı yalnızca `datetime2`, ayraçlı kısmı `DATETIME_PRECISION` sütununda durur.
SELECT TABLE_NAME, COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND DATA_TYPE = 'datetime2(0)'
```

```alistirma 30.2 Birincil anahtarlar
Aynı yedi tablo ve `tarife` için birincil anahtarın sütunlarını getir: `tablo`, `sutun`, `sira` (anahtar içindeki sırası).
ipucu: Kuralın türü bir view'da, sütunları başka bir view'da durur. İkisini kuralın adı birleştirir.
ipucu: `INFORMATION_SCHEMA.TABLE_CONSTRAINTS` (`CONSTRAINT_TYPE = 'PRIMARY KEY'`) ile `INFORMATION_SCHEMA.KEY_COLUMN_USAGE`'ı `CONSTRAINT_NAME` üzerinden birleştir. Sıra `ORDINAL_POSITION` sütununda.
cozum:
SELECT k.TABLE_NAME AS tablo, s.COLUMN_NAME AS sutun, s.ORDINAL_POSITION AS sira
FROM   INFORMATION_SCHEMA.TABLE_CONSTRAINTS k
JOIN   INFORMATION_SCHEMA.KEY_COLUMN_USAGE s ON s.CONSTRAINT_NAME = k.CONSTRAINT_NAME
WHERE  k.CONSTRAINT_TYPE = 'PRIMARY KEY'
AND    k.TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
dogru: `sys` görünümleriyle: birincil anahtar bir index'tir, sütunları `sys.index_columns` içindedir.
SELECT t.name AS tablo, c.name AS sutun, ic.key_ordinal AS sira FROM sys.tables t JOIN sys.indexes i ON i.object_id = t.object_id AND i.is_primary_key = 1 JOIN sys.index_columns ic ON ic.object_id = i.object_id AND ic.index_id = i.index_id JOIN sys.columns c ON c.object_id = t.object_id AND c.column_id = ic.column_id WHERE t.name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife')
yanlis: Yabancı anahtarlar ve öteki kurallar da gelmiş.
SELECT k.TABLE_NAME AS tablo, s.COLUMN_NAME AS sutun, s.ORDINAL_POSITION AS sira FROM INFORMATION_SCHEMA.TABLE_CONSTRAINTS k JOIN INFORMATION_SCHEMA.KEY_COLUMN_USAGE s ON s.CONSTRAINT_NAME = k.CONSTRAINT_NAME WHERE k.TABLE_NAME IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife')
```

```alistirma 30.3 Boş olabilen sütunlar
`gonderi` tablosunda hangi sütunlar boş (`NULL`) olabilir? Sütun adını tablodaki sırasıyla getir.
sirali: evet
ipucu: Sütun listesinde her sütunun boş olup olamayacağı da yazar, tablodaki yeri de.
ipucu: `INFORMATION_SCHEMA.COLUMNS` içinde `IS_NULLABLE = 'YES'`, sıralama `ORDINAL_POSITION`.
cozum:
SELECT COLUMN_NAME
FROM   INFORMATION_SCHEMA.COLUMNS
WHERE  TABLE_NAME = 'gonderi'
AND    IS_NULLABLE = 'YES'
ORDER  BY ORDINAL_POSITION;
dogru: `sys.columns` ile de olur.
SELECT name FROM sys.columns WHERE object_id = OBJECT_ID('gonderi') AND is_nullable = 1 ORDER BY column_id
yanlis: Tam tersi, boş olamayan sütunlar gelmiş.
SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = 'gonderi' AND IS_NULLABLE = 'NO' ORDER BY ORDINAL_POSITION
```
