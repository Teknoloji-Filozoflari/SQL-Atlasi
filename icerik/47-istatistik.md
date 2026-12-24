---
no: 47
ad: İstatistik, bind değişkeni ve hint
kisim: 6
ozet: Optimizer'ın tahminleri nereden gelir, neden şaşar, sorgudaki değer neden değişken olmalı ve optimizer'a karışmak gerekince ne yapılır.
---
Geçen bölümde Oracle, 4 bin iade kargosu için "66.667 satır gelir" demişti. Bu sayı nereden çıktı? Optimizer sorguyu çalıştırmadan karar vermek zorunda, o yüzden tabloya değil, tablo **hakkında** önceden tutulmuş notlara bakar. Bu notlara **istatistik** denir. Notlar yanlışsa plan da yanlış olur.

```sql ad="Tabloyu ve index'leri kur"
DROP TABLE IF EXISTS arsiv PURGE;

CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       'AR' || TO_CHAR(level, 'FM00000000')   AS takip_no,
       TO_CHAR(500000 + level)                AS fis_no,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110)
         + ORA_HASH(level, 1439, 3) / 1440    AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;

CREATE INDEX arsiv_durum_ix ON arsiv (durum);
CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV',
    method_opt    => 'FOR ALL COLUMNS SIZE 1',
    no_invalidate => FALSE);
END;
/
```

Sondaki blok istatistikleri baştan topluyor. `SIZE 1`, "sütunların dağılımına bakma" demek. Bunu bilerek yaptık, birazdan düzelteceğiz.

## Oracle'ın notları

```sql
SELECT num_rows, blocks, avg_row_len, stale_stats
FROM   user_tab_statistics
WHERE  table_name = 'ARSIV';

SELECT column_name, num_distinct, num_nulls, histogram
FROM   user_tab_col_statistics
WHERE  table_name = 'ARSIV'
ORDER  BY num_distinct;
```

`durum` sütununda üç farklı değer olduğunu biliyor, ama hangisinden kaç tane olduğunu bilmiyor. Elinde başka bilgi olmayınca **eşit dağıldığını** varsayıyor: 200.000 / 3 = 66.667. Sayının sırrı bu.

```plan Dağılımı bilmeden
SELECT * FROM arsiv
WHERE  durum = 'KAYIP'
===
1: Oracle 66.667 satır bekliyor. Tablonun üçte biri gelecekse index'le uğraşmaya değmez, hepsini oku. Mantığı doğru, bilgisi yanlış: gelen yalnızca 200 satır.
```

## Histogram: dağılımın kaydı

Değerler eşit dağılmıyorsa Oracle'a dağılımı da not ettirirsin. Bu kayda **histogram** denir.

```sql
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV',
    method_opt    => 'FOR ALL COLUMNS SIZE AUTO FOR COLUMNS SIZE 254 durum',
    no_invalidate => FALSE);
END;
/

SELECT endpoint_actual_value AS durum,
       endpoint_number - LAG(endpoint_number, 1, 0) OVER (ORDER BY endpoint_number) AS adet
FROM   user_tab_histograms
WHERE  table_name = 'ARSIV'
AND    column_name = 'DURUM'
ORDER  BY endpoint_number;
```

```plan Dağılımı bilince
SELECT * FROM arsiv
WHERE  durum = 'KAYIP'
===
2: Tahmin artık 200, gerçek de 200. Bu kadar az satır için index'e değer.
1: 200 satır tablodan alınıyor. 3 bin küsur blok yerine 205 blok.
```

Sorgu aynı, index aynı. Yalnızca Oracle'ın bilgisi değişti.

> [!bilgi] SIZE AUTO nasıl karar verir?
> `method_opt` yazmazsan varsayılan `FOR ALL COLUMNS SIZE AUTO`'dur. Oracle hangi sütunları `WHERE`'de kullandığını izler, dağılımı dengesiz olanlara kendisi histogram koyar. Yeni bir tabloda henüz iz yoktur, o yüzden ilk toplamada histogram çıkmayabilir.

## İstatistik ne zaman tazelenir?

- **Her gece:** Oracle'ın bakım işi, satırlarının yaklaşık %10'u değişmiş tabloları yeniden inceler.
- **`CREATE TABLE … AS SELECT` ile kurarken:** kendiliğinden toplanır.
- **Büyük bir yüklemeden sonra:** senin toplaman gerekir. Gece işi gelene kadar Oracle eski notlara inanır.

Üçüncüsü iş yerinde en çok can yakandır. Boşken incelenmiş bir tabloya 60 bin satır yükleyelim:

```sql
DROP TABLE IF EXISTS gunluk_yukleme PURGE;
CREATE TABLE gunluk_yukleme (arsiv_id NUMBER, takip_no VARCHAR2(12), ucret NUMBER);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'GUNLUK_YUKLEME');
END;
/

INSERT INTO gunluk_yukleme
SELECT arsiv_id, takip_no, ucret FROM arsiv WHERE arsiv_id <= 60000;
COMMIT;
```

```plan Boş sanılan tablo
SELECT SUM(ucret)
FROM   gunluk_yukleme
===
2: Tahmin 1, gerçek 60.000. Oracle hâlâ tabloyu boş sanıyor. Bu tablo bir birleştirmeye girseydi, "bir satır için nested loops yeter" diyebilirdi.
1: Toplam.
```

Yükleme işinin son satırı bu yüzden istatistik toplamak olmalı:

```sql
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'GUNLUK_YUKLEME', no_invalidate => FALSE);
END;
/

SELECT num_rows, stale_stats
FROM   user_tab_statistics
WHERE  table_name = 'GUNLUK_YUKLEME';
```

> [!dikkat] Topladım ama plan değişmedi
> Oracle bir sorgunun planını bellekte saklar ve yeniden kullanır. İstatistik tazelenince bu planları hemen değil, birkaç saate yayarak yeniler. Hemen yenilensin istiyorsan `no_invalidate => FALSE` yaz.

## Bind değişkeni: değeri sorgudan ayır

Oracle bir sorguyu ilk gördüğünde çözümler, yetkilere bakar ve plan yapar. Buna **hard parse** denir, pahalıdır. Aynı metni ikinci kez görünce bellekteki planı kullanır. Peki metin her seferinde azıcık değişiyorsa?

```plsql
DECLARE
  v_adet NUMBER;
BEGIN
  FOR i IN 1 .. 200 LOOP
    EXECUTE IMMEDIATE
      'SELECT /* yapisik */ COUNT(*) FROM gonderi WHERE gonderi_id = ' || i
      INTO v_adet;
  END LOOP;

  FOR i IN 1 .. 200 LOOP
    EXECUTE IMMEDIATE
      'SELECT /* degiskenli */ COUNT(*) FROM gonderi WHERE gonderi_id = :no'
      INTO v_adet USING i;
  END LOOP;
END;
/

SELECT CASE WHEN sql_text LIKE '%yapisik%' THEN 'değer metne yapıştırıldı'
            ELSE 'değer değişkenle verildi' END AS yontem,
       COUNT(DISTINCT sql_id)               AS bellekteki_sorgu,
       ROUND(SUM(sharable_mem) / 1024)      AS kb
FROM   v$sql
WHERE  sql_text LIKE 'SELECT /* yapisik */%'
OR     sql_text LIKE 'SELECT /* degiskenli */%'
GROUP  BY CASE WHEN sql_text LIKE '%yapisik%' THEN 'değer metne yapıştırıldı'
               ELSE 'değer değişkenle verildi' END
ORDER  BY kb DESC;
```

Aynı iş için iki yüz ayrı sorgu ve megabaytlarca bellek, ötekinde tek sorgu. Buradaki `:no` bir **bind değişkeni**dir: sorgunun metni sabit kalır, değer yanında gider.

Binlerce kullanıcılı bir uygulamada bunun farkı, sunucunun ayakta kalıp kalmamasıdır. Üstelik [[41]]. bölümde gördüğün SQL injection da aynı hatadan, yani değeri metne yapıştırmaktan doğar.

PL/SQL içine düz yazdığın sorgularda (`WHERE gonderi_id = p_no`) bunu Oracle senin yerine yapar. Dikkat etmen gereken iki yer kalıyor: `EXECUTE IMMEDIATE` ve uygulama kodu ([[61]]. bölüm).

### Bir planın herkese uymadığı yer

Metin aynıysa plan da aynıdır. Dağılımı dengesiz sütunda bunun bir bedeli var:

```plsql
DECLARE
  v_ciro NUMBER;

  FUNCTION okunan RETURN NUMBER IS
    v_blok NUMBER;
  BEGIN
    SELECT m.value INTO v_blok
    FROM   v$mystat m JOIN v$statname n ON n.statistic# = m.statistic#
    WHERE  n.name = 'session logical reads';
    RETURN v_blok;
  END;

  PROCEDURE olc (p_durum VARCHAR2) IS
    v_once NUMBER := okunan;
  BEGIN
    SELECT SUM(ucret) INTO v_ciro FROM arsiv WHERE durum = p_durum;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_durum, 8) || (okunan - v_once) || ' blok');
  END;
BEGIN
  olc('TESLIM');
  olc('KAYIP');
END;
/
```

`KAYIP` için index'le 205 blok yetiyordu. Ama plan ilk çağrıda, `TESLIM` değerine bakılarak yapıldı (**bind peeking**) ve ikinci çağrı da ona uydu. "Dün hızlıydı, bugün yavaş, kimse bir şey değiştirmedi" şikâyetinin arkasında çoğu zaman bu vardır: gece plan bellekten düşmüş, sabah ilk gelen değer farklı olmuştur.

Oracle bunu bir süre sonra fark edip değer grupları için ayrı planlar tutabilir (adaptive cursor sharing). Yine de şu ayrım işini görür:

| Değer | Nasıl yaz |
|---|---|
| Her seferinde değişen: numara, tarih, ad | bind değişkeni |
| Kodda hep aynı olan: `durum = 'KAYIP'` | olduğu gibi sabit |

```tahmin
Rapor ekranı `'... WHERE sehir = ''' || secilen || ''''` diye sorgu kuruyor. 81 il var. Bellekte en fazla kaç ayrı sorgu birikir?
- 1
* 81
- Kullanıcı sayısı kadar
> Her farklı metin ayrı sorgudur, metni değiştiren tek şey de şehir. 81 aslında katlanılır bir sayı. Aynı şeyi müşteri numarasıyla yapsaydın müşteri sayısı kadar olurdu. Ama güvenlik açığı iki durumda da aynı.
```

## Hint: optimizer'a karışmak

**Hint**, sorgunun içine `/*+ … */` ile yazdığın yönlendirmedir. İpucu diye çevrilir ama aslında emirdir: Oracle uygulayabiliyorsa uygular, daha pahalı olsa bile.

```plan Zorla index
SELECT /*+ INDEX(a arsiv_durum_ix) */ *
FROM   arsiv a
WHERE  durum = 'TESLIM'
===
2: Neredeyse bütün index okunuyor.
1: Sonra her satır için tabloya gidiliyor. Hint olmasaydı bütün tablo okunacak, daha az blok harcanacaktı.
```

| Hint | Ne der |
|---|---|
| `FULL(a)` | tabloyu baştan sona oku |
| `INDEX(a index_adi)` | bu index'i kullan |
| `LEADING(a b)` | birleştirmeye bu sırayla gir |
| `USE_NL(b)`, `USE_HASH(b)` | b'yi nested loops ya da hash join ile bağla |
| `PARALLEL(4)` | dört işçiyle çalış |
| `GATHER_PLAN_STATISTICS` | çalışırken ölç |

> [!bilgi] Lisansına bak
> Bir sorguyu birden çok işçiye bölmek (`PARALLEL`) yalnızca Enterprise Edition'da vardır, Standard Edition'da yoktur.

### Hint sessizce yok sayılır

Yanlış yazılmış bir hint hata vermez. Oracle onu yorum sayar ve yoluna devam eder. İki klasik hata:

```sql satir=40
EXPLAIN PLAN FOR
SELECT /*+ INDEX(arsiv arsiv_durum_ix) */ *
FROM   arsiv a
WHERE  durum = 'TESLIM';

SELECT * FROM DBMS_XPLAN.DISPLAY(format => 'BASIC +HINT_REPORT');
```

Tabloya takma ad verdiysen hint'te de **takma adı** kullanmak zorundasın. Oracle 19c'den beri planın altındaki **Hint Report** bunu söylüyor: `Unresolved`, yani "böyle bir tablo bulamadım".

```sql satir=40
EXPLAIN PLAN FOR
SELECT /*+ INDEKS(a arsiv_durum_ix) FULL(a) */ *
FROM   arsiv a
WHERE  durum = 'KAYIP';

SELECT * FROM DBMS_XPLAN.DISPLAY(format => 'BASIC +HINT_REPORT');
```

Burada da kelime yanlış. Kötü yanı şu: Oracle tanımadığı kelimede durdu, arkasındaki doğru yazılmış `FULL(a)`'yı da okumadı.

> [!is] Hint son çaredir
> Hint, bugünkü veriye göre verdiğin kararı koda gömer. Veri değişince o karar yanlış kalır ve kimse neden orada olduğunu hatırlamaz. Önce istatistiğe bak, sonra index'e, sonra sorgunun yazılışına. Hepsini denedin ve hâlâ gerekiyorsa yanına **neden** koyduğunu yaz.

```alistirma 47.1 Yüklemeden sonra
soru:
Gece işi `odev_47_yukleme` tablosunu doldurdu ama Oracle tabloyu hâlâ boş sanıyor. Doğrusunu öğrenmesini sağla.
ipucu: Tablonun istatistiğini yeniden toplaman gerekiyor. Bunu `DBMS_STATS` paketi yapar.
ipucu: `DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_YUKLEME')`. Tablo adı büyük harfle ve tırnak içinde.
tur: NESNE
nesne: odev_47_yukleme
hazirlik:
DROP TABLE IF EXISTS odev_47_yukleme PURGE;
CREATE TABLE odev_47_yukleme (gonderi_id NUMBER, ucret NUMBER);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_YUKLEME');
END;
/
INSERT INTO odev_47_yukleme SELECT level, 100 FROM dual CONNECT BY level <= 25000;
COMMIT;
cozum:
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_YUKLEME');
END;
/
aciklama:
Bunu yükleme prosedürünün son satırına koyarsan sabahki raporlar doğru planla çalışır.
yanlis: Tabloyu saymak istatistiği değiştirmez
SELECT COUNT(*) FROM odev_47_yukleme;
test:
esit('Oracle''ın bildiği satır sayısı', say(q'[SELECT num_rows FROM user_tab_statistics WHERE table_name = 'ODEV_47_YUKLEME']'), 25000);
```

```alistirma 47.2 Dengesiz sütun
soru:
`odev_47_talep` tablosunda 50 bin talep var, yalnızca 25'i `ACIL`. `oncelik` sütununda index de hazır, ama şu sorgu bütün tabloyu okuyor:

~~~
SELECT * FROM odev_47_talep WHERE oncelik = 'ACIL';
~~~

Sorguya ve index'e dokunmadan, hint de yazmadan index'in kullanılmasını sağla.
ipucu: Oracle'ın tahmini 25.000. İki farklı değer olduğunu biliyor, dağılımı bilmiyor. Dağılımı histogram anlatır.
ipucu: `GATHER_TABLE_STATS` çağrısına `method_opt => 'FOR COLUMNS SIZE 254 oncelik'` ekle.
tur: NESNE
nesne: odev_47_talep
hazirlik:
DROP TABLE IF EXISTS odev_47_talep PURGE;
CREATE TABLE odev_47_talep AS
SELECT level AS talep_id,
       CASE WHEN MOD(level, 2000) = 9 THEN 'ACIL' ELSE 'NORMAL' END AS oncelik,
       RPAD('Talep ', 80, '.') AS metin
FROM   dual CONNECT BY level <= 50000;
CREATE INDEX odev_47_talep_ix ON odev_47_talep (oncelik);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_TALEP', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
cozum:
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_TALEP',
    method_opt => 'FOR ALL COLUMNS SIZE AUTO FOR COLUMNS SIZE 254 oncelik');
END;
/
aciklama:
254, histogramın en fazla kaç kovası olacağıdır. İki değer için iki kova yeter, Oracle da o kadarını kullanır.
yanlis: Histogram istemeden toplamak
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_TALEP', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
test:
dogru('oncelik sütununda histogram olmalı', say(q'[SELECT COUNT(*) FROM user_tab_col_statistics WHERE table_name = 'ODEV_47_TALEP' AND column_name = 'ONCELIK' AND histogram <> 'NONE']') = 1);
dogru('Index kullanılmalı', plan_metni(q'[SELECT * FROM odev_47_talep WHERE oncelik = 'ACIL']') LIKE '%INDEX RANGE SCAN ODEV_47_TALEP_IX%');
dogru: Yalnızca o sütun için
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_47_TALEP', method_opt => 'FOR COLUMNS SIZE 10 oncelik');
END;
/
```

```alistirma 47.3 Dinlenmeyen hint
soru:
Birisi `yeni_talepler` görünümüne hint koymuş ama plan değişmemiş. İki ayrı hata var. Görünümü, hint gerçekten uygulanacak şekilde yeniden yaz:

~~~
CREATE OR REPLACE VIEW yeni_talepler AS
SELECT /* + INDEX(odev_47_is odev_47_is_ix) */ i.is_id, i.asama
FROM   odev_47_is i
WHERE  i.asama = 'YENI';
~~~
ipucu: Birinci hata işaretin yazılışında, ikincisi tablonun adında.
ipucu: `/*` ile `+` bitişik olmalı. Tabloya sorguda `i` dendiği için hint'in içinde de `i` yazılmalı.
tur: NESNE
nesne: yeni_talepler
hazirlik:
DROP TABLE IF EXISTS odev_47_is PURGE;
CREATE TABLE odev_47_is AS
SELECT level AS is_id,
       CASE MOD(level, 2) WHEN 0 THEN 'YENI' ELSE 'BITTI' END AS asama,
       RPAD('İş ', 80, '.') AS metin
FROM   dual CONNECT BY level <= 20000;
CREATE INDEX odev_47_is_ix ON odev_47_is (asama);
cozum:
CREATE OR REPLACE VIEW yeni_talepler AS
SELECT /*+ INDEX(i odev_47_is_ix) */ i.is_id, i.asama
FROM   odev_47_is i
WHERE  i.asama = 'YENI';
aciklama:
`/*` ile `+` arasında boşluk olursa Oracle onu sıradan yorum sayar. Burada satırların yarısı geldiği için index aslında kötü bir seçim. Hint'in emir olduğunu görmek için iyi bir örnek: söyledin, yaptı.
yanlis: Boşluk düzeldi, ad düzelmedi
CREATE OR REPLACE VIEW yeni_talepler AS
SELECT /*+ INDEX(odev_47_is odev_47_is_ix) */ i.is_id, i.asama
FROM   odev_47_is i
WHERE  i.asama = 'YENI';
yanlis: Ad düzeldi, boşluk kaldı
CREATE OR REPLACE VIEW yeni_talepler AS
SELECT /* + INDEX(i odev_47_is_ix) */ i.is_id, i.asama
FROM   odev_47_is i
WHERE  i.asama = 'YENI';
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM yeni_talepler'), 10000);
dogru('Index kullanılmalı', plan_metni('SELECT * FROM yeni_talepler') LIKE '%INDEX RANGE SCAN ODEV_47_IS_IX%');
dogru: Index adı yerine sütunu yazmak
CREATE OR REPLACE VIEW yeni_talepler AS
SELECT /*+ INDEX(i (asama)) */ i.is_id, i.asama
FROM   odev_47_is i
WHERE  i.asama = 'YENI';
```
