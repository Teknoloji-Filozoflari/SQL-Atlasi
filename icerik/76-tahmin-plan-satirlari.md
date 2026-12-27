---
no: 76
ad: Tahminler ve plan satırları: Oracle kaç satır bekliyordu?
kisim: 6
ozet: Tahmin nasıl hesaplanıyor, birbirine bağlı sütunlarda neden şaşıyor, nasıl düzeltiliyor? Bir de planda sık görünen ama adından anlaşılmayan satırlar.
---
Yavaş bir sorgunun planında ilk bakılacak yer, **beklenen satır ile gelen satırın ayrıldığı ilk yerdir**. Oracle 200 satır bekleyip 80 bin satırla karşılaştıysa ondan sonraki bütün kararları yanlış bilgiyle vermiştir: yanlış birleştirme, yanlış sıra, az bellek.

[[47]]. bölümde tahminin istatistikten geldiğini ve histogramı gördün. Burada hesabın kendisini, hesabın tutmadığı yerleri ve düzeltme yollarını göreceksin.

```sql ad="Arşiv ve index'leri"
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

ALTER TABLE arsiv MODIFY kabul_tarihi NOT NULL;

CREATE UNIQUE INDEX arsiv_no_ux    ON arsiv (arsiv_id);
CREATE UNIQUE INDEX arsiv_takip_ux ON arsiv (takip_no);
CREATE INDEX arsiv_tarih_ix        ON arsiv (kabul_tarihi);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV',
    method_opt    => 'FOR ALL COLUMNS SIZE 1',
    no_invalidate => FALSE);
END;
/
```

## Tahmin nasıl hesaplanır?

Oracle her şarta bir oran biçer: "satırların ne kadarı bu şarttan geçer?" Bu orana **selectivity**, oranla satır sayısının çarpımına **cardinality** denir. Planda gördüğün tahmin, cardinality'dir.

| Şart | Oran (histogram yokken) |
|---|---|
| `sütun = değer` | 1 / farklı değer sayısı |
| `sütun >= değer` | aralığın kalan kısmı / bütün aralık |
| `A AND B` | A'nın oranı × B'nin oranı |
| `FONKSIYON(sütun) = değer` | bilmiyorum, **%1** diyeyim |
| `sütun LIKE '%orta%'` | bilmiyorum, **%5** diyeyim |

`ucret` sütununda 41, `sube_id` sütununda 6 farklı değer var. 200.000 / 41 / 6 = 813:

```plan Hesap tutuyor
SELECT * FROM arsiv
WHERE  ucret = 100
AND    sube_id = 5
===
1: 813 satır bekledi, 806 geldi. Ücret ile şube birbirinden bağımsız, o yüzden oranları çarpmak doğru sonuç verdi.
```

### Fonksiyon, bilgiyi yok eder

```plan Yüzde bir varsayımı
SELECT * FROM arsiv
WHERE  UPPER(durum) = 'KAYIP'
===
1: 200.000 satırın %1'i: 2.000. Gerçekte 200 satır var. Oracle `durum` sütununu tanıyor, ama `UPPER(durum)` onun için hiç görmediği bir şey.
```

En iyisi fonksiyonu kaldırmak. Kaldıramıyorsan Oracle'dan o **ifadenin** istatistiğini de tutmasını iste. İfade parantez içinde yazılır:

```sql
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV',
    method_opt    => 'FOR ALL COLUMNS SIZE 1 FOR COLUMNS SIZE 254 (UPPER(durum))',
    no_invalidate => FALSE);
END;
/

SELECT extension, creator, droppable
FROM   user_stat_extensions
WHERE  table_name = 'ARSIV';
```

```plan İfadenin de notu tutuldu
SELECT /* ifade */ * FROM arsiv
WHERE  UPPER(durum) = 'KAYIP'
===
1: Tahmin 200, gelen 200. Okuma yolu değişmedi, çünkü index yok. Ama bu satır sayısını kullanacak bir JOIN artık doğru seçilir.
```

## Birbirine bağlı sütunlar

Çarpma kuralının gizli bir varsayımı var: sütunlar birbirinden bağımsız. İş verisinde çoğu zaman değiller. İl belliyse bölge de bellidir. Unvan belliyse sınıf, müdürlük belliyse daire başkanlığı bellidir.

```sql ad="İl ile bölge birbirine bağlı"
DROP TABLE IF EXISTS adres PURGE;

CREATE TABLE adres AS
SELECT level                                              AS adres_id,
       'İL ' || TO_CHAR(MOD(level, 81) + 1, 'FM00')       AS il,
       'Bölge ' || (MOD(MOD(level, 81), 7) + 1)           AS bolge,
       RPAD('Adres ', 60, '.')                            AS metin
FROM   dual CONNECT BY level <= 100000;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ADRES', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
```

81 il, 7 bölge var. 34 numaralı ilin bütün adresleri 6. bölgede, yani ikinci şart hiçbir satır elemiyor:

```tahmin
100 bin adresin 1.235'i bu ilde ve hepsi 6. bölgede. Oracle kaç satır bekler?
~~~
SELECT * FROM adres
WHERE  il = 'İL 34'
AND    bolge = 'Bölge 6';
~~~
- 1.235, çünkü il bölgeyi belirliyor
- 14.286, çünkü 7 bölge var
* 176, çünkü iki oranı çarpar
> 100.000 / 81 / 7 = 176. Oracle ilin bölgeyi belirlediğini bilmiyor, ikinci şartın da satır eleyeceğini sanıyor. Gerçek sayının yedide biri.
```

Şart sayısı arttıkça hata katlanır. Birbirini belirleyen dört sütuna birden şart yazan bir raporda tahmin 1 satıra iner. Oracle da "bir satır için" diye başladığı işi yüz binlerce kere tekrarlar.

Çaresi, sütunların **birlikte** kaç farklı değer aldığını da not ettirmek. Buna sütun grubu istatistiği ya da **extended statistics** denir:

```plan Düzeltmeden önce
SELECT * FROM adres
WHERE  il = 'İL 34'
AND    bolge = 'Bölge 6'
===
1: Beklenen 176, gelen 1.235.
```

```sql
SELECT DBMS_STATS.CREATE_EXTENDED_STATS(USER, 'ADRES', '(IL,BOLGE)') AS grup
FROM   dual;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ADRES',
    method_opt    => 'FOR ALL COLUMNS SIZE 1',
    no_invalidate => FALSE);
END;
/

SELECT column_name, num_distinct
FROM   user_tab_col_statistics
WHERE  table_name = 'ADRES'
ORDER  BY num_distinct;
```

Fonksiyonun döndürdüğü `SYS_STU…` adı, gizli bir sütunun adıdır. Listeye bak: il 81, bölge 7, **ikisi birlikte** yine 81 farklı değer. Bağlılığın kaydı bu sayı.

```plan Düzelttikten sonra
SELECT /* grup */ * FROM adres
WHERE  il = 'İL 34'
AND    bolge = 'Bölge 6'
===
1: Beklenen de gelen de 1.235.
```

Grup sayısı da düzelir. `GROUP BY il, bolge` için Oracle önceden yüzlerce grup beklerdi, şimdi 81 bekliyor:

```plan GROUP BY da aynı nottan yararlanıyor
SELECT il, bolge, COUNT(*)
FROM   adres
GROUP  BY il, bolge
===
2: Bütün adresler.
1: 81 grup beklendi, 81 geldi.
```

> [!dikkat] Sınırları
> Sütun grubu yalnızca **eşitlik** şartlarında işe yarar, `BETWEEN` ya da `<>` olunca kullanılmaz. Gruptaki sütunlardan birinde histogram varsa grupta da histogram olmalı, yoksa Oracle grubu bırakıp çarpmaya döner. Tablo başına en çok 20 grup ya da ifade açılabilir. Bu sayı sütun sayısı 200'ü geçen tablolarda onda birdir.

> [!bilgi] İkinci çalıştırmada tahmin kendiliğinden düzelirse
> Oracle tahminle gerçeğin çok ayrıldığını görünce bunu not eder ve aynı sorgu yeniden geldiğinde gerçek sayıyla yeni bir plan yapabilir. Buna **statistics feedback** denir, planın altında `statistics feedback used for this statement` notu çıkar. Not bellekte durur, sorgu bellekten atılınca kaybolur. Bu sayfadaki planlar ilk çalıştırmayı gösterir.

Hangi sütunların bağlı olduğunu nereden bileceksin? Şartlardan birini silip sayıyı karşılaştır. `il` ile gelen satır, `il` ve `bolge` ile gelen satıra eşitse ikinci şart yeni bilgi taşımıyordur.

## İstatistik hiç yoksa: dynamic statistics

Raporların ara tabloları çoğu zaman sorgudan birkaç saniye önce dolar, istatistiği olmaz. Oracle o zaman plan yaparken tablodan **küçük bir örnek okur**:

```sql ad="Dolu ama istatistiği yok"
DROP TABLE IF EXISTS aktarim PURGE;

CREATE TABLE aktarim (no NUMBER, tur VARCHAR2(10));

INSERT INTO aktarim
SELECT level, 'A' || MOD(level, 3) FROM dual CONNECT BY level <= 5000;

COMMIT;
```

```plan Örnek okuyarak tahmin
SELECT * FROM aktarim WHERE tur = 'A1'
===
1: İstatistik yok ama tahmin gerçeğe çok yakın, çünkü Oracle planı yapmadan önce tabloya şöyle bir baktı.
```

```plan Örnek okumak yasaklanınca
SELECT /*+ DYNAMIC_SAMPLING(0) */ * FROM aktarim WHERE tur = 'A1'
===
1: Elinde ne not ne örnek var. Tablonun kapladığı yerden kaba bir sayı uydurdu, o da çok aşağıda kaldı.
```

Planın altında `dynamic statistics used` notunu görürsen bu olmuştur. `DYNAMIC_SAMPLING(a 4)` gibi bir hint, istatistiği **olan** tabloda da örnek okutur. Bağlı sütunlarda ve fonksiyonlu şartlarda acil çözüm olarak işe yarar. Bedeli, sorgu her yeni planlandığında harcanan birkaç yüz blokluk okumadır. Gece bir kez çalışan raporda önemsiz, saniyede yüz kez çalışan sorguda çok pahalı.

## Yolda fikir değiştiren plan

Tahmin yine de şaşabilir. Adaptive plan, bunun için bırakılmış bir çıkış kapısıdır: Oracle birleştirmenin iki hâlini birden hazırlar, ilk satırları sayar ve sayı eşiği geçerse ötekine döner.

Görmek için sütun grubunu silip eski yanlış tahmine dönelim:

```sql
BEGIN
  DBMS_STATS.DROP_EXTENDED_STATS(USER, 'ADRES', '(IL,BOLGE)');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ADRES',
    method_opt    => 'FOR ALL COLUMNS SIZE 1',
    no_invalidate => FALSE);
END;
/

SELECT /* plan76 */ COUNT(a.ucret) AS adet, SUM(a.ucret) AS toplam
FROM   adres d
JOIN   arsiv a ON a.arsiv_id = d.adres_id
WHERE  d.il = 'İL 34'
AND    d.bolge = 'Bölge 6';
```

```sql satir=40
SELECT p.plan_table_output
FROM  (SELECT sql_id, child_number
       FROM   v$sql
       WHERE  sql_text LIKE 'SELECT /* plan76 */%'
       ORDER  BY last_active_time DESC, child_number DESC
       FETCH FIRST 1 ROW ONLY) s
CROSS  APPLY DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number,
                                       'BASIC +ROWS +ADAPTIVE +NOTE') p;
```

Başında `-` olan satırlar **hazırlanmış ama kullanılmamış** satırlardır. Oracle 176 satır bekleyerek nested loops ile yola çıktı. `STATISTICS COLLECTOR` gelen satırları saydı, sayı eşiği geçince hash join'e döndü.

> [!is] İki plan görürsen şaşırma
> `EXPLAIN PLAN` ve DBeaver'ın plan ekranı sorguyu çalıştırmaz, o yüzden **başlangıçtaki** planı gösterir. Gerçekten çalışanı ancak `DISPLAY_CURSOR` ile görürsün ([[46]]. bölüm). Sen ekranda nested loops görürken sorgu hash join ile çalışıyor olabilir.

> [!bilgi] Lisansına bak
> Adaptive plan yalnızca Enterprise Edition'da vardır. Standard Edition'da Oracle ilk tahminine bağlı kalır, yani doğru istatistik orada daha da önemlidir. Sütun grupları, ifade istatistikleri ve dynamic statistics iki sürümde de çalışır.

## CURSOR_SHARING: son çare

[[47]]. bölümde değerleri sorgudan ayırıp bind değişkeni kullanmayı gördün. Uygulamayı değiştiremiyorsan ve her sorgu metne gömülü değerle geliyorsa, Oracle değerleri kendisi ayırabilir:

```sql
ALTER SESSION SET cursor_sharing = FORCE;

SELECT /* paylas76 */ COUNT(*) AS adet FROM arsiv WHERE musteri_id = 42;

SELECT /* paylas76 */ COUNT(*) AS adet FROM arsiv WHERE musteri_id = 43;

ALTER SESSION SET cursor_sharing = EXACT;

SELECT DISTINCT sql_text
FROM   v$sql
WHERE  sql_text LIKE 'SELECT /* paylas76 */%';
```

İki ayrı sorgu yazdık, bellekte tek cümle var. Değerlerin yerini `:"SYS_B_0"` aldı. Varsayılan değer `EXACT`'tir ve öyle kalması daha iyidir. `FORCE`, senin bilerek yazdığın sabitleri de siler, `durum = 'KAYIP'` gibi histogramdan yararlanan sorguların planını bozabilir. Geçici bir sargı say, asıl çözüm uygulamada bind kullanmak.

## Adından anlaşılmayan plan satırları

### INLIST ITERATOR: listenin her elemanı için

```plan Üç numara, üç arama
SELECT * FROM arsiv
WHERE  takip_no IN ('AR00000001', 'AR00000002', 'AR00150000')
===
3: Numara index'te arandı. **Kez** 3: listede üç değer var.
2: Bulunan her satır için tabloya gidildi.
1: Listeyi gezen döngü. Kendi başına bir masrafı yok.
```

`IN` listesi index'i engellemez. `OR` ile yazılmış aynı sütun şartları da bu satıra dönüşür.

### COUNT STOPKEY: yeteri kadar bulunca dur

```plan Bir tane bile var mı?
SELECT COUNT(*) FROM arsiv
WHERE  durum = 'KAYIP'
AND    ROWNUM = 1
===
3: Bütün tabloyu okumaya başladı ama ilk kayıpta durdu. `TABLE ACCESS FULL` yazıyor, **Blok** sütunu birkaç diyor.
2: "Bir tane yeter" diyen satır.
1: 0 ya da 1.
```

Planda `FULL` görmek tek başına kötü haber değil. Üstünde `STOPKEY` varsa okuma yarıda kesilmiştir. "Var mı?" sorusunu `COUNT(*) > 0` ile sorma, bu hâliyle ya da `EXISTS` ile sor.

### SORT ORDER BY STOPKEY: ilk beşi bul

En yeni beş kargo. Index `kabul_tarihi` üzerinde ve zaten sıralı:

```plan Sıralama yok, index sondan okundu
SELECT * FROM arsiv
ORDER  BY kabul_tarihi DESC
FETCH FIRST 5 ROWS ONLY
===
4: Index sondan başa doğru okundu, beş satırda kesildi.
3: Beş satır için tabloya gidildi.
2: Sıralı listenin ara hâli.
1: Beşincide durdu.
```

En pahalı beş kargo. `ucret` üzerinde index yok:

```plan Index yok: hepsini oku, beşini tut
SELECT * FROM arsiv
ORDER  BY ucret DESC, arsiv_id
FETCH FIRST 5 ROWS ONLY
===
4: Bütün tablo.
3: Her satıra bakıldı ama bellekte hep yalnızca en iyi beşi tutuldu. 200 bin satırı sıralamaktan çok daha ucuz.
2: Ara sonuç.
1: Beşincide durdu.
```

### MIN/MAX: index'in iki ucu

```plan En eski tarih: iki blok
SELECT MIN(kabul_tarihi) FROM arsiv
===
2: Index sıralı, en küçük değer en başta. Adında `FULL SCAN` yazsa da yalnızca ucuna bakıldı.
1: Tek değer.
```

İkisini birden isteyince kısayol kayboluyor:

```plan En eski ve en yeni birlikte: bütün index
SELECT MIN(kabul_tarihi) AS ilk, MAX(kabul_tarihi) AS son
FROM   arsiv
===
2: Oracle aynı okumada iki uca birden gidemiyor, 200 bin kaydın hepsini okudu.
1: İki değer.
```

Soruyu ikiye bölersen her parça kendi ucuna gider:

```plan İki uç, dört blok
SELECT MIN(t) AS ilk, MAX(t) AS son
FROM  (SELECT MIN(kabul_tarihi) AS t FROM arsiv
       UNION ALL
       SELECT MAX(kabul_tarihi) FROM arsiv)
===
5: En baştaki kayıt.
4: En eski tarih.
7: En sondaki kayıt.
6: En yeni tarih.
3: İki satır alt alta geldi.
2: Ara sonuç.
1: İkisi tek satırda birleşti.
```

```cizim MIN ve MAX aynı index'in iki ucunda
boyut: 900 250
yazi: 40 36 | arsiv_tarih_ix, tarihe göre sıralı
kutu: a 40 60 150 k1 | 2021-01-01 | MIN: 2 blok
kutu: b 220 60 150 bos | 2021
kutu: c 375 60 150 bos | 2022, 2023, 2024
kutu: d 530 60 150 bos | 2025
kutu: e 710 60 150 k1 | 2025-12 | MAX: 2 blok
ok: a b
ok: b c
ok: c d
ok: d e
yazi: 40 190 | Ayrı sorulursa yalnızca iki uca bakılır.
yazi: 40 220 | Birlikte sorulursa aradaki her şey okunur.
```

### Hangisi gerçekten sıralıyor?

`SORT` yazan her satır sıralama yapmaz, sıralama yapan her satırda da `ORDER BY` yoktur:

| Satır | Sıralıyor mu? | Nereden gelir |
|---|---|---|
| `SORT ORDER BY` | evet, hepsini | `ORDER BY` |
| `SORT ORDER BY STOPKEY` | yalnızca ilk N'i tutar | `ORDER BY` ve `FETCH FIRST` |
| `SORT GROUP BY` | evet | `GROUP BY`, çoğu zaman aynı sütunda `ORDER BY` da varken |
| `HASH GROUP BY` | hayır | `GROUP BY` |
| `HASH UNIQUE`, `SORT UNIQUE` | ikincisi evet | `DISTINCT`, `UNION` |
| `SORT AGGREGATE` | **hayır**, tek satır üretir | `GROUP BY`'sız `COUNT`, `SUM` |
| `SORT JOIN` | evet | merge join |
| `BUFFER SORT` | çoğu zaman hayır, bellekte tutar | çapraz birleşme |
| `WINDOW SORT` | evet | `OVER (…)` |

Bunun pratik bir sonucu var. `GROUP BY` sonucunun sıralı gelmesi rastlantıdır, `HASH GROUP BY` seçilince bozulur. Sıra istiyorsan `ORDER BY` yaz:

```plan GROUP BY ile ORDER BY tek adımda
SELECT sube_id, COUNT(*) AS adet
FROM   arsiv
GROUP  BY sube_id
ORDER  BY sube_id
===
2: Bütün tablo.
1: Gruplama ve sıralama aynı anda yapıldı, ayrı bir `SORT ORDER BY` yok.
```

Büyük bir sıralama belleğe sığmazsa Oracle diskteki geçici alana yazar. `ALLSTATS LAST` çıktısında `Used-Tmp` sütunu belirir, sorgu bir anda katlarca yavaşlar. Çözüm çoğu zaman bellek istemek değil, daha az satırı ya da daha az sütunu sıralamaktır: `SELECT *` yerine gereken sütunları yaz.

## Tahmin şaşmışsa sırayla ne denersin?

1. İstatistik eski mi? `stale_stats` sütununa bak, gerekiyorsa topla ([[47]]. bölüm).
2. Değerler dengesiz mi dağılıyor? **Histogram.**
3. Sütunlar birbirine mi bağlı? **Sütun grubu.**
4. Şartta fonksiyon mu var? Kaldır, kaldıramıyorsan **ifade istatistiği.**
5. Tablo yeni mi doldu? Doldurduktan sonra istatistik topla ya da dynamic statistics'e bırak.
6. Hiçbiri olmuyorsa hint.

```sql
DROP TABLE IF EXISTS aktarim PURGE;
```

```alistirma 76.1 Unvan ile sınıf
soru:
`odev_76_kadro` tablosunda 60 bin kayıt, 60 unvan ve 5 sınıf var. Her unvan tek bir sınıfa ait. Şu sorgu 1.000 satır getiriyor ama Oracle 200 bekliyor:

~~~
SELECT * FROM odev_76_kadro
WHERE  unvan = 'Unvan 07'
AND    sinif = 'Sınıf 3';
~~~

Sorguya, tabloya ve index'lere dokunmadan tahmini düzelt.
ipucu: Oracle 60.000 / 60 / 5 yapıyor. İki sütunun birlikte kaç farklı değer aldığını bilmiyor.
ipucu: `method_opt` içinde grubu doğrudan yazabilirsin: `FOR COLUMNS SIZE 1 (unvan, sinif)`. Grup yoksa kendisi açar.
tur: NESNE
nesne: odev_76_kadro
hazirlik:
DROP TABLE IF EXISTS odev_76_kadro PURGE;
CREATE TABLE odev_76_kadro AS
SELECT level AS kadro_id,
       'Unvan ' || TO_CHAR(MOD(level, 60) + 1, 'FM00')  AS unvan,
       'Sınıf ' || (MOD(MOD(level, 60), 5) + 2 - 5 * TRUNC((MOD(MOD(level, 60), 5) + 1) / 5)) AS sinif
FROM   dual CONNECT BY level <= 60000;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
cozum:
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO',
    method_opt => 'FOR ALL COLUMNS SIZE 1 FOR COLUMNS SIZE 1 (unvan, sinif)');
END;
/
aciklama:
`CREATE_EXTENDED_STATS` ile önce grubu açıp sonra istatistik toplamak da aynı yere çıkar. Grubu açıp istatistik toplamayı unutmak ise hiçbir şeyi değiştirmez: ad var, sayı yok.
yanlis: Yeniden toplamak yetmez, eksik olan birlikte sayısı
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
yanlis: Histogram tek sütunu anlatır, bağlılığı değil
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO', method_opt => 'FOR ALL COLUMNS SIZE 254');
END;
/
yanlis: Grup açıldı ama istatistiği toplanmadı
DECLARE
  v VARCHAR2(200);
BEGIN
  v := DBMS_STATS.CREATE_EXTENDED_STATS(USER, 'ODEV_76_KADRO', '(UNVAN,SINIF)');
END;
/
dogru: Önce grubu açmak, sonra toplamak
DECLARE
  v VARCHAR2(200);
BEGIN
  v := DBMS_STATS.CREATE_EXTENDED_STATS(USER, 'ODEV_76_KADRO', '(SINIF,UNVAN)');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_KADRO', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
test:
esit('Satırlar duruyor', say('SELECT COUNT(*) FROM odev_76_kadro'), 60000);
dogru('Sorgu planlanabilmeli', plan_metni(q'[SELECT * FROM odev_76_kadro WHERE unvan = 'Unvan 07' AND sinif = 'Sınıf 3']') IS NOT NULL);
esit('Beklenen satır sayısı', say(q'[SELECT cardinality FROM plan_table WHERE statement_id = 'ATLAS' AND id = 0]'), 1000);
```

```alistirma 76.2 Fonksiyonun arkasındaki sütun
soru:
`odev_76_uye` tablosunda durumlar karışık yazılmış: `Aktif`, `AKTIF`, `Pasif`. Bütün raporlar `UPPER(durum) = 'AKTIF'` diye soruyor. 50 bin üyenin 45 bini aktif, ama Oracle bu şarttan 500 satır bekliyor ve raporlarda yanlış JOIN seçiyor.

Veriyi ve sorguları değiştiremiyorsun. Tahmini düzelt, beklenen sayı 45 bine yaklaşsın.
ipucu: 500, 50 binin yüzde biri. Oracle'ın bu ifade hakkında hiçbir bilgisi yok.
ipucu: İfadeyi parantez içinde yaz ve histogram iste, çünkü iki değer eşit dağılmıyor: `FOR COLUMNS SIZE 254 (UPPER(durum))`.
tur: NESNE
nesne: odev_76_uye
hazirlik:
DROP TABLE IF EXISTS odev_76_uye PURGE;
CREATE TABLE odev_76_uye AS
SELECT level AS uye_id,
       CASE WHEN MOD(level, 10) = 0 THEN 'Pasif'
            WHEN MOD(level, 2) = 0  THEN 'Aktif'
            ELSE 'AKTIF' END AS durum
FROM   dual CONNECT BY level <= 50000;
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_UYE', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
cozum:
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_UYE',
    method_opt => 'FOR ALL COLUMNS SIZE 1 FOR COLUMNS SIZE 254 (UPPER(durum))');
END;
/
aciklama:
`SIZE 1` yazsaydın Oracle iki farklı değer olduğunu öğrenir ama eşit dağıldığını sanır, 25 bin beklerdi. İfade istatistiği için sorgudaki yazımın tutması gerekir: `LOWER(durum)` yazan rapor bundan yararlanamaz.
yanlis: Sütunun histogramı ifadeyi anlatmaz
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_UYE', method_opt => 'FOR ALL COLUMNS SIZE 254');
END;
/
yanlis: İfade var, dağılım yok
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_UYE', method_opt => 'FOR ALL COLUMNS SIZE 1 FOR COLUMNS SIZE 1 (UPPER(durum))');
END;
/
yanlis: Veriyi düzeltmek yasaktı, tahmin de düzelmiyor
UPDATE odev_76_uye SET durum = UPPER(durum);
COMMIT;
test:
esit('Veri değişmemeli', say(q'[SELECT COUNT(*) FROM odev_76_uye WHERE durum = 'Aktif']'), 20000);
dogru('Sorgu planlanabilmeli', plan_metni(q'[SELECT * FROM odev_76_uye WHERE UPPER(durum) = 'AKTIF']') IS NOT NULL);
dogru('Beklenen satır sayısı 45.000''e yakın olmalı', say(q'[SELECT cardinality FROM plan_table WHERE statement_id = 'ATLAS' AND id = 0]') BETWEEN 44000 AND 46000);
```

```alistirma 76.3 İki uç birden
soru:
Bir ekran açılırken arşivin ilk ve son gününü soruyor. `gun` sütununda index var, yine de her açılışta 100 bin kayıt okunuyor:

~~~
SELECT MIN(gun) AS ilk, MAX(gun) AS son FROM odev_76_gunluk;
~~~

Aynı iki sütunu tek satırda veren `odev_76_sinir` görünümünü yaz. Index'in yalnızca iki ucuna bakılsın.
ipucu: `MIN` tek başına index'in ucuna gidebiliyor, `MAX` da öyle. Birlikte olunca gidemiyorlar.
ipucu: İki ayrı SELECT'i `UNION ALL` ile alt alta koy, dışarıda en küçüğü ve en büyüğü al.
tur: NESNE
nesne: odev_76_sinir
hazirlik:
DROP TABLE IF EXISTS odev_76_gunluk PURGE;
CREATE TABLE odev_76_gunluk (kayit_no NUMBER, gun DATE NOT NULL, metin VARCHAR2(60));
INSERT INTO odev_76_gunluk
SELECT level, DATE '2020-01-01' + MOD(level, 2000), RPAD('Kayıt ', 40, '.') FROM dual CONNECT BY level <= 100000;
CREATE INDEX odev_76_gunluk_ix ON odev_76_gunluk (gun);
BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ODEV_76_GUNLUK');
END;
/
cozum:
CREATE OR REPLACE VIEW odev_76_sinir AS
SELECT MIN(t) AS ilk, MAX(t) AS son
FROM  (SELECT MIN(gun) AS t FROM odev_76_gunluk
       UNION ALL
       SELECT MAX(gun) FROM odev_76_gunluk);
aciklama:
`SELECT (SELECT MIN(gun) …), (SELECT MAX(gun) …) FROM dual` akla ilk gelen çözümdür ve eski sürümlerde yeterdi. 26ai onu tekrar tek sorguya birleştirip kısayolu kaybedebiliyor. Planı görmeden "hızlandırdım" dememek için iyi bir örnek.
yanlis: Olduğu gibi kaydetmek
CREATE OR REPLACE VIEW odev_76_sinir AS
SELECT MIN(gun) AS ilk, MAX(gun) AS son FROM odev_76_gunluk;
yanlis: Sütunlar ters
CREATE OR REPLACE VIEW odev_76_sinir AS
SELECT MAX(t) AS ilk, MIN(t) AS son
FROM  (SELECT MIN(gun) AS t FROM odev_76_gunluk UNION ALL SELECT MAX(gun) FROM odev_76_gunluk);
yanlis: İki satır geliyor
CREATE OR REPLACE VIEW odev_76_sinir AS
SELECT MIN(gun) AS ilk, CAST(NULL AS DATE) AS son FROM odev_76_gunluk
UNION ALL
SELECT NULL, MAX(gun) FROM odev_76_gunluk;
test:
esit('Tek satır', say('SELECT COUNT(*) FROM odev_76_sinir'), 1);
esit('İlk ve son gün', say(q'[SELECT COUNT(*) FROM odev_76_sinir WHERE ilk = DATE '2020-01-01' AND son = DATE '2020-01-01' + 1999]'), 1);
esit('Index''in ucuna kaç kez gidiliyor', REGEXP_COUNT(plan_metni('SELECT * FROM odev_76_sinir'), 'FULL SCAN \(MIN/MAX\)'), 2);
```

```alistirma 76.4 Var mı, yok mu?
soru:
Ana ekrandaki iki uyarı ışığı şu sorguyla yanıyor:

~~~
SELECT CASE WHEN COUNT(CASE WHEN tur = 'ACIL'  THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS acil_var,
       CASE WHEN COUNT(CASE WHEN tur = 'HASAR' THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS hasar_var
FROM   odev_76_kuyruk;
~~~

Cevap için bir kayıt yeter ama bütün kuyruk sayılıyor. Aynı iki sütunu veren `odev_76_isik` görünümünü yaz: aranan bulununca dursun, hiçbir şey saymasın.
ipucu: "En az bir tane var mı?" sorusunun SQL'deki adı `EXISTS`.
ipucu: `CASE WHEN EXISTS (SELECT 1 FROM odev_76_kuyruk WHERE tur = 'ACIL') THEN 'E' ELSE 'H' END`, `FROM dual` ile.
tur: NESNE
nesne: odev_76_isik
hazirlik:
DROP TABLE IF EXISTS odev_76_kuyruk PURGE;
CREATE TABLE odev_76_kuyruk AS
SELECT level AS kayit_no, CASE WHEN MOD(level, 500) = 9 THEN 'ACIL' ELSE 'NORMAL' END AS tur,
       RPAD('Kayıt ', 60, '.') AS metin
FROM   dual CONNECT BY level <= 50000;
CREATE INDEX odev_76_kuyruk_ix ON odev_76_kuyruk (tur);
cozum:
CREATE OR REPLACE VIEW odev_76_isik AS
SELECT CASE WHEN EXISTS (SELECT 1 FROM odev_76_kuyruk WHERE tur = 'ACIL')
            THEN 'E' ELSE 'H' END AS acil_var,
       CASE WHEN EXISTS (SELECT 1 FROM odev_76_kuyruk WHERE tur = 'HASAR')
            THEN 'E' ELSE 'H' END AS hasar_var
FROM   dual;
aciklama:
`EXISTS` ilk eşleşmede durur, planda bunu söyleyen ayrı bir satır olmasa da. `ROWNUM = 1` ile yazsaydın aynı davranışı `COUNT STOPKEY` olarak görürdün. Index `HASAR` gibi hiç olmayan bir türün cevabını da hemen verir.
yanlis: Olduğu gibi kaydetmek
CREATE OR REPLACE VIEW odev_76_isik AS
SELECT CASE WHEN COUNT(CASE WHEN tur = 'ACIL'  THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS acil_var,
       CASE WHEN COUNT(CASE WHEN tur = 'HASAR' THEN 1 END) > 0 THEN 'E' ELSE 'H' END AS hasar_var
FROM   odev_76_kuyruk;
yanlis: İkinci ışık yanlış türe bakıyor
CREATE OR REPLACE VIEW odev_76_isik AS
SELECT CASE WHEN EXISTS (SELECT 1 FROM odev_76_kuyruk WHERE tur = 'ACIL') THEN 'E' ELSE 'H' END AS acil_var,
       CASE WHEN EXISTS (SELECT 1 FROM odev_76_kuyruk WHERE tur = 'ACIL') THEN 'E' ELSE 'H' END AS hasar_var
FROM   dual;
yanlis: Hâlâ sayıyor
CREATE OR REPLACE VIEW odev_76_isik AS
SELECT CASE WHEN (SELECT COUNT(*) FROM odev_76_kuyruk WHERE tur = 'ACIL')  > 0 THEN 'E' ELSE 'H' END AS acil_var,
       CASE WHEN (SELECT COUNT(*) FROM odev_76_kuyruk WHERE tur = 'HASAR') > 0 THEN 'E' ELSE 'H' END AS hasar_var
FROM   dual;
dogru: ROWNUM ile durmak
CREATE OR REPLACE VIEW odev_76_isik AS
SELECT NVL((SELECT 'E' FROM odev_76_kuyruk WHERE tur = 'ACIL'  AND ROWNUM = 1), 'H') AS acil_var,
       NVL((SELECT 'E' FROM odev_76_kuyruk WHERE tur = 'HASAR' AND ROWNUM = 1), 'H') AS hasar_var
FROM   dual;
test:
esit('Işıklar', say(q'[SELECT COUNT(*) FROM odev_76_isik WHERE acil_var = 'E' AND hasar_var = 'H']'), 1);
dogru('Kuyruğa bakılmalı', plan_metni('SELECT * FROM odev_76_isik') LIKE '%ODEV_76_KUYRUK%');
dogru('Kayıtlar sayılmamalı', NOT REGEXP_LIKE(plan_metni('SELECT * FROM odev_76_isik'), 'SORT AGGREGATE; (TABLE|INDEX)'));
```

```alistirma 76.5 Sıralamadan kurtul
soru:
Şube ekranı en son on hareketi gösteriyor:

~~~
SELECT hareket_id, zaman
FROM   odev_76_hareket
WHERE  sube_id = 4
ORDER  BY zaman DESC
FETCH FIRST 10 ROWS ONLY;
~~~

Oracle o şubenin bütün hareketlerini bulup sıralıyor. **Tek** bir index kur: ne bütün tablo okunsun ne sıralama yapılsın, on satır bulununca durulsun.
ipucu: Index'in ilk sütunu şubeyi bulsun, ikincisi satırları zaten sıralı versin.
ipucu: Index iki yönde de okunabilir, `DESC` yazmana gerek yok.
tur: NESNE
nesne: odev_76_hareket
hazirlik:
DROP TABLE IF EXISTS odev_76_hareket PURGE;
CREATE TABLE odev_76_hareket AS
SELECT level AS hareket_id, ORA_HASH(level, 199) + 1 AS sube_id,
       DATE '2024-01-01' + ORA_HASH(level, 499999, 3) / 1440 AS zaman,
       RPAD('Hareket ', 60, '.') AS metin
FROM   dual CONNECT BY level <= 100000;
cozum:
CREATE INDEX odev_76_hareket_ix ON odev_76_hareket (sube_id, zaman);
aciklama:
Şube bulunduktan sonra kayıtlar index'te zaman sırasında durur, Oracle sondan on tanesini alıp bırakır. Şubenin bin hareketi de olsa bir milyon hareketi de olsa iş aynı kalır.
yanlis: Şubeyi bulur ama sıralama kalır
CREATE INDEX odev_76_hareket_ix ON odev_76_hareket (sube_id);
yanlis: Sütunlar ters, şube aranamaz
CREATE INDEX odev_76_hareket_ix ON odev_76_hareket (zaman, sube_id);
dogru: DESC ile kurmak da olur
CREATE INDEX odev_76_hareket_ix ON odev_76_hareket (sube_id, zaman DESC);
dogru: Üçüncü sütunla tabloya hiç gidilmez
CREATE INDEX odev_76_hareket_ix ON odev_76_hareket (sube_id, zaman, hareket_id);
test:
esit('Tek index', say(q'[SELECT COUNT(*) FROM user_indexes WHERE table_name = 'ODEV_76_HAREKET']'), 1);
dogru('Index şubeyi bularak okunmalı', plan_metni('SELECT hareket_id, zaman FROM odev_76_hareket WHERE sube_id = 4 ORDER BY zaman DESC FETCH FIRST 10 ROWS ONLY') LIKE '%INDEX RANGE SCAN%');
dogru('Sıralama kalmamalı', NOT REGEXP_LIKE(plan_metni('SELECT hareket_id, zaman FROM odev_76_hareket WHERE sube_id = 4 ORDER BY zaman DESC FETCH FIRST 10 ROWS ONLY'), 'SORT ORDER BY|WINDOW SORT'));
```
