---
no: 30
ad: Veri sözlüğü: veritabanına kendini sormak
kisim: 4
ozet: Hangi tablolar var, bu sütun nerede geçiyor, buna kim bağlı? Cevabı yine SELECT ile.
---
Yeni bir işe başladın, önünde üç bin tablo var ve kimse hangisinin ne olduğunu hatırlamıyor. Oracle'ın bir özelliği seni kurtarır: veritabanı kendisi hakkındaki her şeyi yine **tablolarda** tutar. Bunlara veri sözlüğü denir, bildiğin `SELECT` ile okursun.

## Üç önek

Aynı bilginin üç görünümü vardır:

| Önek | Ne gösterir? |
|---|---|
| `USER_` | Yalnızca **senin** şemandakiler |
| `ALL_` | Senin **erişebildiğin** her şey |
| `DBA_` | Veritabanındaki **her şey**. Özel yetki ister |

`USER_TABLES`, `ALL_TABLES`, `DBA_TABLES` gibi. İkinci ve üçüncüde bir de `OWNER` sütunu vardır.

```sql
SELECT table_name, comments
FROM   user_tab_comments
WHERE  table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI')
ORDER  BY table_name;
```

> [!is] Adlar büyük harfle durur
> `create table gonderi` yazsan da sözlükte adı `GONDERI`'dir. `WHERE table_name = 'gonderi'` hiçbir şey getirmez. Türkçe `i` harfine de dikkat: `UPPER('gonderi')` Türkçe ayarlı bir oturumda bile `GONDERI` verir, ama elle `GONDERİ` yazarsan bulamazsın.

## En çok işine yarayacak altı soru

### 1. Bu tabloda ne var?

```sql
SELECT column_id, column_name, data_type, char_length, data_precision, data_scale, nullable
FROM   user_tab_columns
WHERE  table_name = 'GONDERI'
ORDER  BY column_id;
```

### 2. Bu sütun başka hangi tablolarda geçiyor?

```sql
SELECT table_name, column_name
FROM   user_tab_columns
WHERE  column_name LIKE '%SUBE_ID%'
ORDER  BY table_name, column_name;
```

"Müşteri numarası nerelerde tutuluyor?" sorusunun cevabı budur. İş yerinde `ALL_TAB_COLUMNS` ile ara.

### 3. Hangi kurallar var?

```sql
SELECT constraint_name, constraint_type, search_condition_vc AS kosul, r_constraint_name AS bagli_oldugu
FROM   user_constraints
WHERE  table_name = 'GONDERI'
AND    constraint_name NOT LIKE 'SYS%'
ORDER  BY constraint_type, constraint_name;
```

`P` birincil anahtar, `U` tekil, `R` yabancı anahtar (references), `C` ise `CHECK` ve `NOT NULL`.

### 4. Bu tabloya kim bağlı?

Bir tabloyu silmeden ya da değiştirmeden önce sorulacak soru. Yabancı anahtarın iki ucunu bulmak için `USER_CONSTRAINTS` kendisiyle birleştirilir ([[10]]. bölümdeki yönetici sorgusu gibi):

```sahne sube tablosuna bağlı olanlar
SELECT cocuk.table_name       AS bagli_tablo,
       sutun.column_name      AS sutun,
       cocuk.constraint_name  AS kural
FROM   user_constraints ana
JOIN   user_constraints cocuk
       ON cocuk.r_constraint_name = ana.constraint_name
JOIN   user_cons_columns sutun
       ON sutun.constraint_name = cocuk.constraint_name
WHERE  ana.table_name = 'SUBE'
ORDER  BY bagli_tablo, sutun
=== sube'nin anahtarı
isik: FROM   user_constraints ana || WHERE  ana.table_name = 'SUBE'
Önce `sube` tablosunun birincil anahtarının adını buluyoruz.
--- ana
SELECT constraint_name AS "_k", 'tut' AS "_t", constraint_name, constraint_type FROM user_constraints WHERE table_name = 'SUBE' AND constraint_type = 'P'
=== Ona işaret edenler
isik: JOIN   user_constraints cocuk || ON cocuk.r_constraint_name = ana.constraint_name
Yabancı anahtarlar, bağlı oldukları anahtarın adını `r_constraint_name` içinde tutar.
--- cocuk
SELECT constraint_name AS "_k", table_name, constraint_name, r_constraint_name FROM user_constraints WHERE r_constraint_name = 'SUBE_PK' ORDER BY table_name, constraint_name
=== Hangi sütunla?
isik: JOIN   user_cons_columns sutun || ON sutun.constraint_name = cocuk.constraint_name
Kuralın hangi sütunda olduğu ayrı bir görünümde.
--- Sonuç
sonuc
```

`sube`'nin kendisi de listede: `ust_sube_id` yine `sube`'ye bağlı.

### 5. Bunu değiştirirsem ne bozulur?

View, prosedür, trigger... Hangisi bu tabloyu kullanıyor?

```sql
CREATE OR REPLACE VIEW v_acik_kargo AS
SELECT takip_no, durum FROM gonderi WHERE durum NOT IN ('TESLIM', 'IADE');

SELECT name, type
FROM   user_dependencies
WHERE  referenced_name = 'GONDERI'
AND    referenced_type = 'TABLE'
ORDER  BY type, name;
```

### 6. Bu nesne nasıl kurulmuş?

```sql
SELECT DBMS_METADATA.GET_DDL('VIEW', 'V_ACIK_KARGO') AS kod FROM dual;
```

`'TABLE'`, `'INDEX'`, `'PACKAGE'` de yazabilirsin. DBeaver'da bir tabloyu açınca gördüğün kod da buna benzer yoldan gelir.

## Açıklama eklemek

Senden sonra gelene en büyük iyilik:

```sql
COMMENT ON TABLE v_acik_kargo IS 'Henüz teslim ya da iade edilmemiş kargolar';

COMMENT ON COLUMN gonderi.desi IS 'Hacim ağırlığı: en x boy x yükseklik / 3000';

SELECT column_name, comments
FROM   user_col_comments
WHERE  table_name = 'GONDERI' AND comments IS NOT NULL AND ROWNUM <= 3;
```

## Şu anda ne oluyor?

`V$` ile başlayan görünümler tablo değildir, veritabanının **o anki** halini gösterir. Yönetim bölümlerinde çok kullanacağız:

```sql
SELECT username, program, status
FROM   v$session
WHERE  username = USER
FETCH  FIRST 3 ROWS ONLY;
```

> [!bilgi] Sözlüğün sözlüğü
> Aradığın görünümün adını bilmiyorsan `DICTIONARY`'ye sor: `SELECT table_name, comments FROM dictionary WHERE LOWER(comments) LIKE '%index%'`.

```tahmin
Başka bir şemadaki `FATURA` tablosuna `SELECT` yetkin var. Onu hangisinde görürsün?
- `USER_TABLES`
* `ALL_TABLES`
- Yalnızca `DBA_TABLES`
> `USER_` yalnızca kendi şemanı gösterir. `ALL_` erişebildiklerini de katar, sahibi `OWNER` sütununda yazar.
```

```alistirma 30.1 Tarih sütunları
Leylek Kargo tablolarındaki (`SUBE`, `CALISAN`, `MUSTERI`, `GONDERI`, `HAREKET`, `ODEME`, `SIKAYET`) bütün `DATE` ve `TIMESTAMP` sütunlarını bul: tablo adı, sütun adı, veri tipi.
ipucu: Bütün sütunların listesi `user_tab_columns` içinde. `TIMESTAMP` tipinin yanında ayraçlı bir sayı olabilir, eşitlikle aramak yetmez.
ipucu: `(data_type = 'DATE' OR data_type LIKE 'TIMESTAMP%')`. Ayraçları unutma, tablo koşulu ikisine de uygulansın.
cozum:
SELECT table_name, column_name, data_type
FROM   user_tab_columns
WHERE  table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET')
AND    (data_type = 'DATE' OR data_type LIKE 'TIMESTAMP%');
yanlis: Koşuldaki `OR` ayraç içinde değil, başka tabloların sütunları da gelmiş.
SELECT table_name, column_name, data_type FROM user_tab_columns WHERE table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET') AND data_type LIKE 'TIMESTAMP%' OR data_type = 'DATE';
```

```alistirma 30.2 Birincil anahtarlar
Aynı yedi tablo ve `TARIFE` için birincil anahtarın sütunlarını getir: `tablo`, `sutun`, `sira` (anahtar içindeki sırası).
ipucu: Kuralın türü bir view'da, sütunları başka bir view'da durur. İkisini kuralın adı birleştirir.
ipucu: `user_constraints` (tür `P`) ile `user_cons_columns`'u `constraint_name` üzerinden birleştir. Sıra `position` sütununda.
cozum:
SELECT k.table_name AS tablo, s.column_name AS sutun, s.position AS sira
FROM   user_constraints k
JOIN   user_cons_columns s ON s.constraint_name = k.constraint_name
WHERE  k.constraint_type = 'P'
AND    k.table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET', 'TARIFE');
yanlis: Yabancı anahtarlar ve öteki kurallar da gelmiş.
SELECT k.table_name AS tablo, s.column_name AS sutun, s.position AS sira FROM user_constraints k JOIN user_cons_columns s ON s.constraint_name = k.constraint_name WHERE k.table_name IN ('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI', 'HAREKET', 'ODEME', 'SIKAYET', 'TARIFE');
```

```alistirma 30.3 Boş olabilen sütunlar
`GONDERI` tablosunda hangi sütunlar boş (`NULL`) olabilir? Sütun adını tablodaki sırasıyla getir.
sirali: evet
ipucu: Sütun listesinde her sütunun boş olup olamayacağı da yazar, tablodaki yeri de.
ipucu: `user_tab_columns` içinde `nullable = 'Y'`, sıralama `column_id`.
cozum:
SELECT column_name
FROM   user_tab_columns
WHERE  table_name = 'GONDERI'
AND    nullable = 'Y'
ORDER  BY column_id;
yanlis: Tam tersi, boş olamayan sütunlar gelmiş.
SELECT column_name FROM user_tab_columns WHERE table_name = 'GONDERI' AND nullable = 'N' ORDER BY column_id;
```
