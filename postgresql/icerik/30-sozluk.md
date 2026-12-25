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
| `information_schema` | Okunur adlar, SQL standardı. SQL Server ve MySQL'de de var | Tablo, sütun, view ararken |
| `pg_catalog` (`pg_class`, `pg_constraint`...) | PostgreSQL'in kendi tabloları. Her şey burada, adlar kısaltma | Kural, index, boyut ararken |

İkisi de yalnızca bağlı olduğun **veritabanını** gösterir. `information_schema` ayrıca yetkin olmayan tabloları gizler.

```sql
SELECT table_name, table_type
FROM   information_schema.tables
WHERE  table_schema = 'public'
AND    table_name IN ('sube', 'calisan', 'musteri', 'gonderi')
ORDER  BY table_name;
```

> [!is] Adlar küçük harfle durur
> `CREATE TABLE GONDERI` yazsan da sözlükte adı `gonderi`'dir. `WHERE table_name = 'GONDERI'` hiçbir şey getirmez. Oracle'da tam tersi, orada hepsi büyük harftir.

> [!bilgi] psql'in kısayolları
> Komut satırındaki `psql`'de `\dt` tabloları, `\d gonderi` bir tablonun her şeyini, `\dv` view'ları listeler. Bunlar SQL değildir, DBeaver'da çalışmaz. Arkalarındaki sorguyu merak edersen `psql -E` ile aç, her kısayolun sorgusunu gösterir.

## En çok işine yarayacak altı soru

### 1. Bu tabloda ne var?

```sql
SELECT ordinal_position AS sira, column_name, data_type,
       character_maximum_length AS harf, numeric_precision AS basamak, numeric_scale AS ondalik,
       is_nullable
FROM   information_schema.columns
WHERE  table_schema = 'public'
AND    table_name = 'gonderi'
ORDER  BY ordinal_position;
```

### 2. Bu sütun başka hangi tablolarda geçiyor?

```sql
SELECT table_name, column_name
FROM   information_schema.columns
WHERE  table_schema = 'public'
AND    column_name LIKE '%sube\_id%'
AND    table_name IN (SELECT table_name FROM information_schema.tables
                      WHERE  table_schema = 'public' AND table_type = 'BASE TABLE')
ORDER  BY table_name, column_name;
```

"Müşteri numarası nerelerde tutuluyor?" sorusunun cevabı budur. `information_schema.columns` view'ların sütunlarını da listeler, son koşul onları ayıklıyor. İş yerinde şema koşulunu kaldırıp `table_schema`'yı da getir.

### 3. Hangi kurallar var?

```sql
SELECT conname AS kural, contype AS tur, pg_get_constraintdef(oid) AS tanim
FROM   pg_constraint
WHERE  conrelid = 'gonderi'::regclass
AND    contype <> 'n'
ORDER  BY contype, conname;
```

`p` birincil anahtar, `u` tekil, `f` yabancı anahtar (foreign key), `c` ise `CHECK`. {18+} `NOT NULL` kuralları da `n` diye burada durur, liste uzamasın diye dışarıda bıraktık. `'gonderi'::regclass` adı tablonun iç numarasına çevirir, böylece birleştirme yazmadan ararsın.

### 4. Bu tabloya kim bağlı?

Bir tabloyu silmeden ya da değiştirmeden önce sorulacak soru. `pg_constraint`'te kuralın bulunduğu tablo `conrelid`, işaret ettiği tablo `confrelid`'dir. İkinciye göre arıyoruz:

```sahne sube tablosuna bağlı olanlar
SELECT c.conrelid::regclass::text  AS bagli_tablo,
       a.attname::text             AS sutun,
       c.conname::text             AS kural
FROM   pg_constraint c
JOIN   pg_attribute a
       ON  a.attrelid = c.conrelid
       AND a.attnum = ANY (c.conkey)
WHERE  c.contype = 'f'
AND    c.confrelid = 'sube'::regclass
ORDER  BY bagli_tablo, sutun
=== sube'ye işaret eden kurallar
isik: FROM   pg_constraint c || WHERE  c.contype = 'f' || AND    c.confrelid = 'sube'::regclass
Yabancı anahtarlardan hedefi `sube` olanları alıyoruz. Sütunlar adla değil, tablodaki sıra numarasıyla yazılı: `conkey`.
--- c
SELECT conname::text AS "_k", conrelid::regclass::text AS tablo, conname::text AS kural, conkey::text AS conkey FROM pg_constraint WHERE contype = 'f' AND confrelid = 'sube'::regclass ORDER BY 2, 3
=== O numara hangi sütun?
isik: JOIN   pg_attribute a || ON  a.attrelid = c.conrelid || AND a.attnum = ANY (c.conkey)
Sütunların adı `pg_attribute`'ta. Tablo ve sıra numarası tutan satırı buluyoruz.
--- a
SELECT a.attrelid::text || '-' || a.attnum AS "_k", a.attrelid::regclass::text AS tablo, a.attnum, a.attname::text AS attname FROM pg_attribute a JOIN pg_constraint c ON a.attrelid = c.conrelid AND a.attnum = ANY (c.conkey) WHERE c.contype = 'f' AND c.confrelid = 'sube'::regclass ORDER BY 2, 3
--- Sonuç
sonuc
```

`sube`'nin kendisi de listede: `ust_sube_id` yine `sube`'ye bağlı.

### 5. Bunu değiştirirsem ne bozulur?

Hangi view'lar bu tabloyu kullanıyor?

```sql
CREATE OR REPLACE VIEW v_acik_kargo AS
SELECT takip_no, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE');

SELECT view_name
FROM   information_schema.view_table_usage
WHERE  table_schema = 'public'
AND    table_name = 'gonderi'
ORDER  BY view_name;
```

> [!dikkat] Fonksiyonlar burada çıkmaz
> PostgreSQL bir fonksiyonun gövdesindeki tabloları izlemez. Tabloyu değiştirirsin, hata ancak fonksiyon çalışınca çıkar. Onları metin içinde ararsın: `SELECT proname FROM pg_proc WHERE prosrc ILIKE '%gonderi%'`.

### 6. Bu nesne nasıl kurulmuş?

```sql
SELECT pg_get_viewdef('v_acik_kargo', true) AS kod;
```

Aynı aileden: `pg_get_constraintdef`, `pg_get_indexdef`, `pg_get_functiondef`. Tablo için böyle bir işlev yok. Komut satırında `pg_dump --schema-only -t gonderi` yazarsın, DBeaver'da tabloyu açıp **DDL** sekmesine bakarsın.

## Açıklama eklemek

Senden sonra gelene en büyük iyilik:

```sql
COMMENT ON VIEW v_acik_kargo IS 'Henüz teslim ya da iade edilmemiş kargolar';

COMMENT ON COLUMN gonderi.desi IS 'Hacim ağırlığı: en x boy x yükseklik / 3000';

SELECT obj_description('v_acik_kargo'::regclass) AS view_aciklamasi;

SELECT attname::text AS sutun, col_description(attrelid, attnum) AS aciklama
FROM   pg_attribute
WHERE  attrelid = 'gonderi'::regclass
AND    col_description(attrelid, attnum) IS NOT NULL;
```

## Şu anda ne oluyor?

`pg_stat_` ile başlayan görünümler veritabanının **o anki** halini ve sayaçlarını gösterir. En çok kullanılanı kimin ne çalıştırdığını söyler:

```sql
SELECT usename::text AS kullanici, state AS durum, LEFT(query, 40) AS sorgu
FROM   pg_stat_activity
WHERE  pid = pg_backend_pid();
```

Koşulu kaldırırsan herkesi görürsün. `state`'i `idle in transaction` olan, `BEGIN` deyip bırakmış demektir: kilitleri tutuyordur ([[26]]). Tablonun diskte ne kadar yer kapladığını da tek satırda öğrenirsin:

```sql
SELECT pg_size_pretty(pg_total_relation_size('gonderi')) AS boyut;
```

```tahmin
`CREATE TABLE Fatura (...)` yazdın. Hangisi onu bulur?
- `WHERE table_name = 'Fatura'`
- `WHERE table_name = 'FATURA'`
* `WHERE table_name = 'fatura'`
> Çift tırnak kullanmadığın her ad küçük harfe çevrilip saklanır. Sözlükte ararken metin karşılaştırması yaptığın için küçük harfle yazmalısın.
```

```alistirma 30.1 Tarih sütunları
Leylek Kargo tablolarındaki (`sube`, `calisan`, `musteri`, `gonderi`, `hareket`, `odeme`, `sikayet`) bütün `date` ve `timestamp` sütunlarını bul: tablo adı, sütun adı, veri tipi.
ipucu: Bütün sütunların listesi `information_schema.columns` içinde. `timestamp` tipinin uzun bir adı var, eşitlikle aramak yetmez. Önce `data_type`'lara bir bak.
ipucu: `(data_type = 'date' OR data_type LIKE 'timestamp%')`. Ayraçları unutma, tablo koşulu ikisine de uygulansın.
cozum:
SELECT table_name, column_name, data_type
FROM   information_schema.columns
WHERE  table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet')
AND    (data_type = 'date' OR data_type LIKE 'timestamp%');
yanlis: Yalnızca `date` aranmış. Saatli sütunlar `timestamp without time zone` tipinde, onlar kaybolmuş.
SELECT table_name, column_name, data_type FROM information_schema.columns WHERE table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND data_type = 'date';
yanlis: Hiç satır gelmedi, çünkü `timestamp` diye bir tip adı yok. Sözlükteki adı `timestamp without time zone`.
SELECT table_name, column_name, data_type FROM information_schema.columns WHERE table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet') AND data_type = 'timestamp';
```

```alistirma 30.2 Birincil anahtarlar
Aynı yedi tablo ve `tarife` için birincil anahtarın sütunlarını getir: `tablo`, `sutun`, `sira` (anahtar içindeki sırası).
ipucu: Kuralın türü bir view'da, sütunları başka bir view'da durur. İkisini kuralın adı birleştirir.
ipucu: `information_schema.table_constraints` (`constraint_type = 'PRIMARY KEY'`) ile `information_schema.key_column_usage`'ı `constraint_name` üzerinden birleştir. Sıra `ordinal_position` sütununda.
cozum:
SELECT k.table_name AS tablo, s.column_name AS sutun, s.ordinal_position AS sira
FROM   information_schema.table_constraints k
JOIN   information_schema.key_column_usage s ON s.constraint_name = k.constraint_name
WHERE  k.constraint_type = 'PRIMARY KEY'
AND    k.table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
yanlis: Yabancı anahtarlar ve öteki kurallar da gelmiş.
SELECT k.table_name AS tablo, s.column_name AS sutun, s.ordinal_position AS sira FROM information_schema.table_constraints k JOIN information_schema.key_column_usage s ON s.constraint_name = k.constraint_name WHERE k.table_name IN ('sube', 'calisan', 'musteri', 'gonderi', 'hareket', 'odeme', 'sikayet', 'tarife');
```

```alistirma 30.3 Boş olabilen sütunlar
`gonderi` tablosunda hangi sütunlar boş (`NULL`) olabilir? Sütun adını tablodaki sırasıyla getir.
sirali: evet
ipucu: Sütun listesinde her sütunun boş olup olamayacağı da yazar, tablodaki yeri de.
ipucu: `information_schema.columns` içinde `is_nullable = 'YES'`, sıralama `ordinal_position`.
cozum:
SELECT column_name
FROM   information_schema.columns
WHERE  table_name = 'gonderi'
AND    is_nullable = 'YES'
ORDER  BY ordinal_position;
yanlis: Tam tersi, boş olamayan sütunlar gelmiş.
SELECT column_name FROM information_schema.columns WHERE table_name = 'gonderi' AND is_nullable = 'NO' ORDER BY ordinal_position;
```
