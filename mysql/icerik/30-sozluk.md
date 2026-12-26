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
| `information_schema` | `SELECT` ile okursun. SQL standardı, PostgreSQL ve SQL Server'da da var | Ararken, süzerken, birleştirirken |
| `SHOW` ve `DESCRIBE` | MySQL'in kısa komutları: `SHOW TABLES`, `DESCRIBE gonderi` | Tek bir şeye hızlıca bakarken |

```sql
DESCRIBE sube;
```

`information_schema` sunucudaki **bütün** veritabanlarını birlikte gösterir (yetkin olanları). Onun için her sorguya `table_schema = DATABASE()` koşulunu ekle: "yalnızca seçili veritabanı".

```sql
SELECT table_name AS tablo, table_type AS tur, table_comment AS aciklama
FROM   information_schema.tables
WHERE  table_schema = DATABASE()
AND    table_name IN ('sube', 'calisan', 'musteri', 'gonderi')
ORDER  BY table_name;
```

> [!is] Ada takma ad ver
> Bu tablolardan gelen sütun başlıkları büyük harflidir (`TABLE_NAME`), sen küçük yazsan da. Sonucu bir programda okuyacaksan `AS tablo` gibi bir ad ver. Tablo **adları** ise yazıldığı gibi saklanır: Linux'ta `'GONDERI'` diye ararsan `gonderi`'yi bulamazsın.

## En çok işine yarayacak altı soru

### 1. Bu tabloda ne var?

```sql
SELECT ordinal_position AS sira, column_name AS sutun, column_type AS tip,
       is_nullable AS bos_olur, column_key AS anahtar
FROM   information_schema.columns
WHERE  table_schema = DATABASE()
AND    table_name = 'gonderi'
ORDER  BY ordinal_position;
```

`anahtar`: `PRI` birincil anahtar, `UNI` tekil, `MUL` üstünde index var ama değerler tekrar edebilir.

### 2. Bu sütun başka hangi tablolarda geçiyor?

```sql
SELECT table_name AS tablo, column_name AS sutun
FROM   information_schema.columns
WHERE  table_schema = DATABASE()
AND    column_name LIKE '%sube\_id%'
AND    table_name IN (SELECT table_name FROM information_schema.tables
                      WHERE  table_schema = DATABASE() AND table_type = 'BASE TABLE')
ORDER  BY table_name, column_name;
```

"Müşteri numarası nerelerde tutuluyor?" sorusunun cevabı budur. `information_schema.columns` view'ların sütunlarını da listeler, son koşul onları ayıklıyor. İş yerinde şema koşulunu kaldırıp `table_schema`'yı da getir.

### 3. Hangi kurallar var?

```sql
SELECT constraint_name AS kural, constraint_type AS tur
FROM   information_schema.table_constraints
WHERE  table_schema = DATABASE()
AND    table_name = 'musteri'
ORDER  BY constraint_type, constraint_name;
```

`CHECK` kuralının metni ayrı bir tabloda durur, adıyla birleştirirsin:

```sql
SELECT k.constraint_name AS kural, c.check_clause AS metin
FROM   information_schema.table_constraints k
JOIN   information_schema.check_constraints c
       ON  c.constraint_schema = k.constraint_schema
       AND c.constraint_name   = k.constraint_name
WHERE  k.table_schema = DATABASE()
AND    k.table_name = 'musteri';
```

> [!dikkat] Birincil anahtarın adı her tabloda aynı
> MySQL'de hepsinin adı `PRIMARY`'dir. Kural tablolarını yalnızca adla birleştirirsen her tablonun anahtarı öteki bütün tablolarınkiyle eşleşir. `table_name`'i de koşula ekle.

### 4. Bu tabloya kim bağlı?

Bir tabloyu silmeden ya da değiştirmeden önce sorulacak soru. `key_column_usage`'da her yabancı anahtar sütununun yanında **işaret ettiği** tablo da yazar: `referenced_table_name`. Ona göre arıyoruz:

```sahne sube tablosuna bağlı olanlar
SELECT s.table_name       AS bagli_tablo,
       s.column_name      AS sutun,
       s.constraint_name  AS kural,
       r.delete_rule      AS silinince
FROM   information_schema.key_column_usage s
JOIN   information_schema.referential_constraints r
       ON  r.constraint_schema = s.constraint_schema
       AND r.constraint_name   = s.constraint_name
WHERE  s.table_schema = DATABASE()
AND    s.referenced_table_name = 'sube'
ORDER  BY bagli_tablo, sutun
=== sube'ye işaret eden sütunlar
isik: FROM   information_schema.key_column_usage s || AND    s.referenced_table_name = 'sube'
Anahtar sütunlarından hedefi `sube` olanları alıyoruz. Hangi tablo, hangi sütun: ikisi de burada.
--- s
SELECT s.constraint_name AS "_k", s.table_name AS tablo, s.column_name AS sutun, s.constraint_name AS kural, s.referenced_table_name AS hedef FROM information_schema.key_column_usage s WHERE s.table_schema = DATABASE() AND s.referenced_table_name = 'sube' ORDER BY 2, 3
=== Şube silinirse ne olur?
isik: JOIN   information_schema.referential_constraints r || r.delete_rule
Kuralın davranışı öteki tabloda. Adı aynı olan satırı buluyoruz. `NO ACTION`, "bağlı satır varken sildirmem" demek.
--- r
SELECT r.constraint_name AS "_k", r.constraint_name AS kural, r.delete_rule AS silinince, r.update_rule AS degisince FROM information_schema.referential_constraints r WHERE r.constraint_schema = DATABASE() AND r.referenced_table_name = 'sube' ORDER BY 2
--- Sonuç
sonuc
```

`sube`'nin kendisi de listede: `ust_sube_id` yine `sube`'ye bağlı.

### 5. Bunu değiştirirsem ne bozulur?

Hangi view'lar bu tabloyu kullanıyor?

```sql
CREATE OR REPLACE VIEW v_acik_kargo AS
SELECT takip_no, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE');

SELECT view_name AS kullanan
FROM   information_schema.view_table_usage
WHERE  table_schema = DATABASE()
AND    table_name = 'gonderi'
ORDER  BY view_name;
```

> [!dikkat] Prosedürler burada çıkmaz
> MySQL bir prosedürün gövdesindeki tabloları izlemez. Tabloyu değiştirirsin, hata ancak prosedür çalışınca çıkar. Onları metin içinde ararsın: `SELECT routine_name FROM information_schema.routines WHERE routine_definition LIKE '%gonderi%'`.

### 6. Bu nesne nasıl kurulmuş?

```sql
SHOW CREATE TABLE odeme;
```

Tablonun kuruluş komutu, kuralları ve index'leriyle birlikte tek hücrede gelir. Hücre dardır: DBeaver'da üstüne tıklayıp `F7` ile yandaki **Value** paneline al ya da tabloyu açıp **DDL** sekmesine bak. Aynı aileden: `SHOW CREATE VIEW`, `SHOW CREATE PROCEDURE`, `SHOW CREATE TRIGGER`, `SHOW CREATE EVENT`.

## Açıklama eklemek

Senden sonra gelene en büyük iyilik. Tabloyu kurarken her sütunun sonuna `COMMENT '...'` yazarsın, tablonunkini kapanan ayraçtan sonra. Sonradan da eklenir:

```sql
ALTER TABLE gonderi COMMENT = 'Kargolar: her satır bir gönderi';

ALTER TABLE gonderi
  MODIFY desi int NOT NULL COMMENT 'Hacim ağırlığı: en x boy x yükseklik / 3000';

SELECT column_name AS sutun, column_comment AS aciklama
FROM   information_schema.columns
WHERE  table_schema = DATABASE()
AND    table_name = 'gonderi'
AND    column_comment <> '';
```

Sütunda yine `MODIFY` var: tipi ve `NOT NULL`'u da yazmak zorundasın, yoksa kaybolurlar ([[28]]). View'a açıklama eklenemez.

## Şu anda ne oluyor?

`performance_schema` adlı veritabanı sunucunun **o anki** halini ve sayaçlarını gösterir. En çok kullanılanı kimin ne çalıştırdığını söyler:

```sql
SELECT user AS kullanici, command AS komut, LEFT(info, 30) AS sorgu
FROM   performance_schema.processlist
WHERE  id = CONNECTION_ID();
```

Koşulu kaldırırsan bütün bağlantılarını görürsün, başkalarınınkini görmek ayrı bir yetki ister (`PROCESS`). Kısası `SHOW PROCESSLIST`. Takılıp kalmış bir sorguyu `KILL 42` ile durdurursun, sayı o bağlantının `id`'si. `BEGIN` deyip bırakmış, kilit tutan bağlantıları ise `information_schema.innodb_trx` gösterir ([[26]]).

Tablonun diskte ne kadar yer kapladığını da öğrenirsin:

```sql
SELECT table_name AS tablo, table_rows AS yaklasik_satir,
       ROUND((data_length + index_length) / 1024) AS kb
FROM   information_schema.tables
WHERE  table_schema = DATABASE()
AND    table_name = 'gonderi';
```

```tahmin
`information_schema.tables` içindeki `table_rows`, milyon satırlık bir tablo için 1 043 218 diyor. Tabloda tam kaç satır var?
- Tam o kadar
* Bilemezsin, bu bir tahmin
- O sayı son `COMMIT`'teki satır sayısı
> MySQL bu sayıyı tablonun birkaç sayfasına bakarak kestirir ve bir gün boyunca saklar. Kabaca büyüklük için iyidir. Tam sayı için `SELECT COUNT(*)`.
```

```alistirma 30.1 Tarih sütunları
Leylek Kargo tablolarındaki (`sube`, `calisan`, `musteri`, `gonderi`, `hareket`, `odeme`, `sikayet`) tarih tutan bütün sütunları bul: tablo adı, sütun adı, veri tipi. Saatli olanlar da gelsin.
ipucu: Bütün sütunların listesi `information_schema.columns` içinde. Saat de tutan sütunların tipi başka, önce `data_type`'lara bir bak.
ipucu: `data_type IN ('date', 'datetime')`. `table_schema = DATABASE()` koşulunu da ekle.
cozum:
SELECT table_name, column_name, data_type
FROM   information_schema.columns
WHERE  table_schema = DATABASE()
AND    table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet')
AND    data_type IN ('date', 'datetime');
yanlis: Yalnızca `date` aranmış. Saatli sütunlar `datetime` tipinde, onlar kaybolmuş.
SELECT table_name, column_name, data_type FROM information_schema.columns WHERE table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND data_type = 'date';
yanlis: Hiç satır gelmedi. MySQL'de `timestamp` ayrı bir tip, bu tablolarda saatli sütunlar `datetime`.
SELECT table_name, column_name, data_type FROM information_schema.columns WHERE table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND data_type = 'timestamp';
```

```alistirma 30.2 Birincil anahtarlar
Aynı yedi tablo ve `tarife` için birincil anahtarın sütunlarını getir: `tablo`, `sutun`, `sira` (anahtar içindeki sırası).
ipucu: Kuralın türü bir view'da, sütunları başka bir view'da durur. İkisini kuralın adı birleştirir.
ipucu: `information_schema.table_constraints` (`constraint_type = 'PRIMARY KEY'`) ile `information_schema.key_column_usage`'ı birleştir. MySQL'de bütün birincil anahtarların adı `PRIMARY`, o yüzden `constraint_name` yetmez: `table_schema` ve `table_name` de eşit olmalı. Sıra `ordinal_position` sütununda.
cozum:
SELECT k.table_name AS tablo, s.column_name AS sutun, s.ordinal_position AS sira
FROM   information_schema.table_constraints k
JOIN   information_schema.key_column_usage s
       ON  s.table_schema    = k.table_schema
       AND s.table_name      = k.table_name
       AND s.constraint_name = k.constraint_name
WHERE  k.constraint_type = 'PRIMARY KEY'
AND    k.table_schema = DATABASE()
AND    k.table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
yanlis: Yabancı anahtarlar ve öteki kurallar da gelmiş.
SELECT k.table_name AS tablo, s.column_name AS sutun, s.ordinal_position AS sira FROM information_schema.table_constraints k JOIN information_schema.key_column_usage s ON s.table_schema = k.table_schema AND s.table_name = k.table_name AND s.constraint_name = k.constraint_name WHERE k.table_schema = DATABASE() AND k.table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
yanlis: Yalnızca kuralın adıyla birleştirilmiş. Hepsinin adı `PRIMARY` olduğu için her tablo ötekilerin sütunlarıyla da eşleşmiş.
SELECT k.table_name AS tablo, s.column_name AS sutun, s.ordinal_position AS sira FROM information_schema.table_constraints k JOIN information_schema.key_column_usage s ON s.constraint_name = k.constraint_name WHERE k.constraint_type = 'PRIMARY KEY' AND k.table_schema = DATABASE() AND k.table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
dogru: Tek tabloyla da olur: `information_schema.columns` anahtar sütunlarını işaretler, `statistics` ise sırasını da verir.
SELECT table_name AS tablo, column_name AS sutun, seq_in_index AS sira FROM information_schema.statistics WHERE table_schema = DATABASE() AND index_name = 'PRIMARY' AND table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
```

```alistirma 30.3 Boş olabilen sütunlar
`gonderi` tablosunda hangi sütunlar boş (`NULL`) olabilir? Sütun adını tablodaki sırasıyla getir.
sirali: evet
ipucu: Sütun listesinde her sütunun boş olup olamayacağı da yazar, tablodaki yeri de.
ipucu: `information_schema.columns` içinde `is_nullable = 'YES'`, sıralama `ordinal_position`.
cozum:
SELECT column_name
FROM   information_schema.columns
WHERE  table_schema = DATABASE()
AND    table_name = 'gonderi'
AND    is_nullable = 'YES'
ORDER  BY ordinal_position;
yanlis: Tam tersi, boş olamayan sütunlar gelmiş.
SELECT column_name FROM information_schema.columns WHERE table_name = 'gonderi' AND is_nullable = 'NO' ORDER BY ordinal_position;
```
