---
no: 63
ad: Yaklaşık ve hazır cevaplar
kisim: 10
ozet: Bazı soruların cevabı tam olmak zorunda değildir, bazıları ise dakikada bin kez aynı sorulur. İkisinde de bütün tabloyu okumaktan kurtulabilirsin.
---
Bir sorguyu hızlandırmanın şimdiye kadar gördüğümüz yolu, işi daha akıllı yaptırmaktı: index, partition, iyi bir plan. Bu bölümde başka iki soru soruyoruz. **Cevap tam olmak zorunda mı?** Ve **bu cevabı az önce zaten bulmadık mı?**

Üç araç var. Üçü de tek kelimeyle açılıyor, üçünün de yanlış kullanıldığında can yakan bir tarafı var.

| Araç | Ne yapar | Ne zaman |
|---|---|---|
| `SAMPLE` | Tablonun küçük bir parçasını okur | Veriye göz atarken, oran bakarken |
| `APPROX_...` | Bütün tabloyu okur, az bellekle sayar | "Kaç farklı müşteri?" gibi büyük sayımlarda |
| `RESULT_CACHE` | Bulduğu cevabı saklar, aynı soruya onu verir | Az değişen, çok sorulan sonuçlarda |

200 bin satırlık tabloyu yine kuralım:

```sql ad="Arşiv tablosu"
DROP TABLE IF EXISTS arsiv PURGE;

CREATE TABLE arsiv AS
SELECT level                                  AS arsiv_id,
       ORA_HASH(level, 4999) + 1              AS musteri_id,
       ORA_HASH(level, 5, 7) + 4              AS sube_id,
       CASE WHEN MOD(level, 1000) = 7 THEN 'KAYIP'
            WHEN MOD(level, 50)   = 3 THEN 'IADE'
            ELSE 'TESLIM' END                 AS durum,
       DATE '2021-01-01' + FLOOR(level / 110) AS kabul_tarihi,
       95 + ORA_HASH(level, 40, 5) * 5        AS ucret,
       RPAD('Arşiv kaydı ', 60, '.')          AS notlar
FROM   dual
CONNECT BY level <= 200000;
```

## SAMPLE: bir avuç satır al

Yeni bir tabloyla tanışırken ortalamaya, orana, değerlerin neye benzediğine bakarsın. Bunun için hepsini okumana gerek yok:

```sql ad="Satırların yaklaşık yüzde 1'i"
SELECT COUNT(*)            AS okunan,
       ROUND(AVG(ucret), 1) AS ortalama_ucret,
       ROUND(100 * AVG(CASE WHEN durum = 'IADE' THEN 1 ELSE 0 END), 2) AS iade_yuzdesi
FROM   arsiv SAMPLE (1);
```

Aynı sorgu bütün tabloda:

```sql ad="Gerçek değerler"
SELECT COUNT(*)            AS okunan,
       ROUND(AVG(ucret), 1) AS ortalama_ucret,
       ROUND(100 * AVG(CASE WHEN durum = 'IADE' THEN 1 ELSE 0 END), 2) AS iade_yuzdesi
FROM   arsiv;
```

Ortalama yakın çıktı. Sen çalıştırdığında ilk sorgunun sayıları biraz farklı olur, çünkü her seferinde **başka satırlar** seçilir. Aynı avucu yeniden istiyorsan `SEED` ver:

```sql ad="Hep aynı örnek"
SELECT COUNT(*) AS okunan
FROM   arsiv SAMPLE (1) SEED (7);
```

`SAMPLE (1)` her satır için ayrı zar atar, yine de tablonun bloklarını dolaşır. `SAMPLE BLOCK (1)` zarı **blok** için atar ve seçilmeyen bloğa hiç gitmez. Daha hızlıdır ama yan yana duran satırlar birbirine benziyorsa örnek yamuk olur: bizim tabloda aynı günün kargoları aynı blokta duruyor.

> [!dikkat] Az görüleni kaçırır
> 200 bin kargonun yalnızca 200'ü kayıp. Yüzde 1'lik örnekte bunlardan iki tane beklersin, sıfır da gelebilir. `SAMPLE` ile "kayıp yok" denmez.

```tahmin
`SELECT COUNT(*) * 100 FROM arsiv SAMPLE (1)` ne verir?
- Tam 200.000
* 200.000'e yakın, her çalıştırmada biraz farklı bir sayı
- Her zaman 200.000'den küçük bir sayı
> Her satırın seçilme şansı yüzde 1. Zar bu, tam 2.000 satır gelmesi gerekmez. Yaklaşık satır sayısı için zaten daha ucuz bir yol var: `USER_TABLES.NUM_ROWS`, yani son istatistik toplandığında sayılan değer ([[47]]. bölüm).
```

## APPROX_COUNT_DISTINCT: kaç farklı değer var?

"Bu ay kaç **farklı** müşteri kargo gönderdi?" sorusu göründüğünden pahalıdır. Oracle gördüğü bütün numaraları aklında tutmak zorunda. On milyon farklı müşteride bu liste belleğe sığmaz, diske taşar ([[47]]. bölümdeki `TempSpc`).

`APPROX_COUNT_DISTINCT` listeyi tutmaz. Her değerden küçük bir iz bırakır ve sonunda izlerden sayıyı tahmin eder:

```sql ad="Tam sayı ve tahmin yan yana"
SELECT COUNT(DISTINCT arsiv_id)            AS tam,
       APPROX_COUNT_DISTINCT(arsiv_id)     AS tahmin,
       COUNT(DISTINCT musteri_id)          AS musteri_tam,
       APPROX_COUNT_DISTINCT(musteri_id)   AS musteri_tahmin
FROM   arsiv;
```

Fark yüzde birkaç. "Geçen aya göre arttı mı?" diyen bir grafik için yeter. Fatura için yetmez.

Belleğe bakınca neden var olduğu anlaşılıyor. İki sorguyu ayrı ayrı çalıştırıp ne kadar bellek kullandıklarını soralım:

```sql ad="Tam sayım"
SELECT /*+ GATHER_PLAN_STATISTICS */ COUNT(DISTINCT arsiv_id) AS tam FROM arsiv;
```

```sql ad="Tahmin"
SELECT /*+ GATHER_PLAN_STATISTICS */ APPROX_COUNT_DISTINCT(arsiv_id) AS tahmin FROM arsiv;
```

```sql ad="İkisinin kullandığı bellek"
SELECT CASE WHEN s.sql_text LIKE '%APPROX%' THEN 'tahmin' ELSE 'tam' END AS sorgu,
       NVL(ROUND(MAX(w.last_memory_used) / 1024), 0) AS bellek_kb
FROM   v$sql s
LEFT   JOIN v$sql_workarea w ON w.sql_id = s.sql_id AND w.child_number = s.child_number
WHERE  s.sql_text LIKE 'SELECT /*+ GATHER_PLAN_STATISTICS */ %arsiv_id) AS t%'
GROUP  BY CASE WHEN s.sql_text LIKE '%APPROX%' THEN 'tahmin' ELSE 'tam' END
ORDER  BY bellek_kb DESC;
```

Tam sayım 200 bin numara için megabaytlarca yer tuttu. Tahmin eden sorgu ayrı bir çalışma alanı bile açmadı, izi küçücük bir yere sığdı.

> [!bilgi] Kardeşleri
> `APPROX_MEDIAN` ve `APPROX_PERCENTILE` {12.2+} ortanca ve yüzdelikler için, `APPROX_COUNT` ve `APPROX_SUM` {18c+} "en çok kargo gönderen ilk 10" listeleri için. Sonuncusu yalnızca `HAVING APPROX_RANK(...) <= 10` ile birlikte çalışır.

### Tahminler toplanabilir

Günlük farklı müşteri sayılarını toplayarak aylık sayıyı bulamazsın: her gün kargo gönderen müşteri 30 kez sayılır. Bu yüzden normalde ay için bütün satırlar yeniden okunur. Yaklaşık sayımda okunan **iz** saklanabilir, izler de birleştirilebilir:

```sql ad="Ay ay izleri sakla"
CREATE TABLE musteri_izi AS
SELECT TRUNC(kabul_tarihi, 'MM')             AS ay,
       APPROX_COUNT_DISTINCT_DETAIL(musteri_id) AS iz
FROM   arsiv
GROUP  BY TRUNC(kabul_tarihi, 'MM');
```

```sql ad="Yıl için arsiv tablosuna dönmeden"
SELECT EXTRACT(YEAR FROM ay)                                 AS yil,
       SUM(TO_APPROX_COUNT_DISTINCT(iz))                     AS aylari_toplayinca,
       TO_APPROX_COUNT_DISTINCT(APPROX_COUNT_DISTINCT_AGG(iz)) AS farkli_musteri
FROM   musteri_izi
GROUP  BY EXTRACT(YEAR FROM ay)
ORDER  BY yil;
```

`musteri_izi` tablosunda birkaç düzine satır var. Raporun her tazelenişinde 200 bin satır yerine bunlar okunuyor.

## RESULT_CACHE: aynı soruya hazır cevap

Uygulamanın ana sayfasında "bugüne kadar durumlara göre kargo sayısı" kutusu olsun. Sayfa dakikada bin kez açılıyor, arşiv ise günde bir kez değişiyor. Aynı toplam bin kez hesaplanıyor.

`RESULT_CACHE` ipucu, sorgunun **sonucunu** sunucunun belleğinde saklar. Aynı sorgu yeniden gelirse tablo okunmaz:

```sql ad="İlk çalıştırma: hesaplar ve saklar"
SELECT /*+ RESULT_CACHE GATHER_PLAN_STATISTICS */ durum, COUNT(*) AS adet
FROM   arsiv
GROUP  BY durum
ORDER  BY adet DESC;
```

```sql ad="İkinci çalıştırma"
SELECT /*+ RESULT_CACHE GATHER_PLAN_STATISTICS */ durum, COUNT(*) AS adet
FROM   arsiv
GROUP  BY durum
ORDER  BY adet DESC;
```

```sql satir=22 ad="İkinci çalıştırmanın planı"
SELECT p.*
FROM   v$sql s
CROSS  APPLY DBMS_XPLAN.DISPLAY_CURSOR(s.sql_id, s.child_number, 'ALLSTATS LAST') p
WHERE  s.sql_text LIKE 'SELECT /*+ RESULT_CACHE GATHER%';
```

`RESULT CACHE` satırının altındaki adımların `Starts` değeri **0**: hiç başlamadılar. Önceki bölümlerde gördüğün `Buffers` sütunu da yok, çünkü tek bir blok okunmadı.

> [!bilgi] Lisansına bak
> Sunucudaki sonuç önbelleği yalnızca Enterprise Edition'da çalışır. Standard Edition'da ipucu hata vermez, sessizce yok sayılır. Free sürümünde açıktır.

### Tablo değişince ne olur?

Asıl sorulması gereken soru bu. Bayat cevap gelir mi?

```sql ad="Bir kargonun durumu değişti"
UPDATE arsiv SET durum = 'KAYIP' WHERE arsiv_id = 1;
COMMIT;
```

```sql ad="Aynı sorgu"
SELECT /*+ RESULT_CACHE GATHER_PLAN_STATISTICS */ durum, COUNT(*) AS adet
FROM   arsiv
GROUP  BY durum
ORDER  BY adet DESC;
```

Kayıp sayısı bir arttı. Oracle saklanan sonucun hangi tablolara dayandığını biliyor. Tablo değişip `COMMIT` gelince o sonucu geçersiz sayıyor:

```sql ad="Önbellekteki son iki sonuç"
SELECT status, scan_count AS kac_kez_kullanildi, row_count
FROM   v$result_cache_objects
WHERE  type = 'Result' AND name LIKE '%RESULT_CACHE GATHER%'
ORDER  BY creation_timestamp DESC, id DESC
FETCH  FIRST 2 ROWS ONLY;
```

`Invalid` olan eski sonuç, `Published` olan yenisi. Demek ki bayat cevap gelmez. Bedeli başka yerde: tablonun **herhangi bir satırı** değişse bütün sonuç çöpe gider.

```tahmin
`hareket` tablosuna saniyede on satır ekleniyor. Bu tablodan sayım yapan sorguya `RESULT_CACHE` eklersen ne olur?
- Sorgu hep hazır cevaptan gelir, çok hızlanır
* Sonuç daha kullanılmadan geçersiz olur, üstüne bir de saklama işi eklenir
- Eski sayılar görünmeye başlar
> Önbellek, **çok okunan ve az değişen** veri içindir: tarifeler, şubeler, geçen ayın toplamları, ayarlar. Sürekli yazılan tabloda işe yaramaz, kalabalık bir sistemde önbelleği korumak için ayrıca sıra bile oluşur.
```

### Fonksiyonun cevabını saklamak

Aynı fikir PL/SQL fonksiyonunda da var. Tarifeden fiyat bulan fonksiyon her kargo için yeniden sorgu atmasın:

```plsql ad="Hesabı uzun süren bir fonksiyon"
CREATE OR REPLACE FUNCTION tarife_fiyati (p_hizmet VARCHAR2, p_desi NUMBER)
  RETURN NUMBER
  RESULT_CACHE
IS
  v_fiyat NUMBER;
BEGIN
  DBMS_SESSION.SLEEP(0.2);   -- uzun süren bir iş varmış gibi
  SELECT fiyat INTO v_fiyat
  FROM   tarife
  WHERE  hizmet = p_hizmet AND p_desi BETWEEN desi_alt AND desi_ust;
  RETURN v_fiyat;
END;
/
```

```plsql ad="On kez aynı soru, bir kez başka soru"
DECLARE
  t NUMBER;
  f NUMBER;
BEGIN
  t := DBMS_UTILITY.GET_TIME;
  FOR i IN 1 .. 10 LOOP
    f := tarife_fiyati('STANDART', 4);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('10 aynı çağrı : ' || ROUND((DBMS_UTILITY.GET_TIME - t) / 100, 1) || ' saniye');

  t := DBMS_UTILITY.GET_TIME;
  f := tarife_fiyati('HIZLI', 4);
  DBMS_OUTPUT.PUT_LINE('1 farklı çağrı: ' || ROUND((DBMS_UTILITY.GET_TIME - t) / 100, 1) || ' saniye');
END;
/
```

On çağrı bir çağrı kadar sürdü. Cevap **parametrelere göre** saklanıyor ve bütün oturumlar aynı saklanan cevabı kullanıyor. `tarife` değişince yine kendiliğinden silinir.

> [!dikkat] Cevabı parametreden başka şeye bağlı olan fonksiyonu saklama
> `SYSDATE`'e, oturumu açan kullanıcıya ya da oturumun ayarlarına göre değişen bir fonksiyona `RESULT_CACHE` yazarsan, birinin cevabı başkasına gider. Oracle bunu denetlemez.

> [!is] İş yerinde
> Yavaş bir ekranı düzeltirken önbellek **son** çaredir, ilk değil. Önce plana bak ([[46]]. bölüm). Kötü bir sorgunun önüne önbellek koyarsan, önbellek boşaldığı her an aynı yavaşlık geri gelir. Üstelik en kalabalık saatte.

## Alıştırmalar

```alistirma 63.1 Yaklaşık müşteri sayısı
`arsiv` tablosunda, her şube için **yaklaşık** farklı müşteri sayısını bul. Sütunlar: `sube_id`, `musteri`. Şube numarasına göre sırala.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS SELECT level AS arsiv_id, ORA_HASH(level, 4999) + 1 AS musteri_id, ORA_HASH(level, 5, 7) + 4 AS sube_id FROM dual CONNECT BY level <= 200000;
sart: APPROX_COUNT_DISTINCT => Soruda yaklaşık sayı isteniyor, APPROX_COUNT_DISTINCT kullan.
yasak: COUNT\s*\(\s*DISTINCT => COUNT(DISTINCT ...) tam sayar. Yaklaşık sayanı kullan.
ek: yok
ipucu: Her zamanki `GROUP BY sube_id`. Değişen yalnızca sayan fonksiyon.
ipucu: `APPROX_COUNT_DISTINCT(musteri_id)`
cozum:
SELECT sube_id,
       APPROX_COUNT_DISTINCT(musteri_id) AS musteri
FROM   arsiv
GROUP  BY sube_id
ORDER  BY sube_id;
yanlis: Bu, şubedeki kargo sayısı. Bir müşterinin on kargosu varsa on kez sayılıyor.
SELECT sube_id, COUNT(musteri_id) AS musteri FROM arsiv GROUP BY sube_id ORDER BY sube_id;
```

```alistirma 63.2 Cevabı saklayan fonksiyon
Ana sayfa her açılışta "bu şehirde kaç şubemiz var?" diye soruyor, şubeler ise yılda bir değişiyor. Şehir adını alıp şube sayısını döndüren `sehir_sube` fonksiyonunu yaz. Cevapları saklansın.
tur: NESNE
nesne: SEHIR_SUBE
ipucu: Bildiğin fonksiyon ([[36]]. bölüm). Saklama isteği gövdeye değil, `RETURN` ile `IS` arasına yazılır.
ipucu: `CREATE OR REPLACE FUNCTION sehir_sube (p_sehir VARCHAR2) RETURN NUMBER RESULT_CACHE IS ...`
cozum:
CREATE OR REPLACE FUNCTION sehir_sube (p_sehir VARCHAR2)
  RETURN NUMBER
  RESULT_CACHE
IS
  v_adet NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet
  FROM   sube
  WHERE  sehir = p_sehir;
  RETURN v_adet;
END;
/
test:
esit('Ankara için şube sayısı', say('SELECT sehir_sube(''Ankara'') FROM dual'), 2);
esit('Şubesi olmayan şehir (Van) için şube sayısı', say('SELECT sehir_sube(''Van'') FROM dual'), 0);
esit('Cevabı saklanan fonksiyon (RESULT_CACHE yazılmış mı?)', say('SELECT COUNT(*) FROM user_procedures WHERE object_name = ''SEHIR_SUBE'' AND result_cache = ''YES'''), 1);
yanlis: Doğru sayıyı veriyor ama her çağrıda tabloyu yeniden okuyor, `RESULT_CACHE` yazılmamış.
CREATE OR REPLACE FUNCTION sehir_sube (p_sehir VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet FROM sube WHERE sehir = p_sehir;
  RETURN v_adet;
END;
/
```

```alistirma 63.3 İzleri birleştir
`musteri_izi` tablosunda her ay için bir iz duruyor (`ay`, `iz`). `arsiv` tablosuna hiç dokunmadan, **bütün ayların toplamında** yaklaşık kaç farklı müşteri olduğunu bul. Tek satır, tek sütun: `musteri`.
hazirlik:
DROP TABLE IF EXISTS musteri_izi PURGE;
DROP TABLE IF EXISTS arsiv PURGE;
CREATE TABLE arsiv AS SELECT level AS arsiv_id, ORA_HASH(level, 4999) + 1 AS musteri_id, DATE '2024-01-01' + FLOOR(level / 400) AS kabul_tarihi FROM dual CONNECT BY level <= 60000;
CREATE TABLE musteri_izi AS SELECT TRUNC(kabul_tarihi, 'MM') AS ay, APPROX_COUNT_DISTINCT_DETAIL(musteri_id) AS iz FROM arsiv GROUP BY TRUNC(kabul_tarihi, 'MM');
sart: musteri_izi => musteri_izi tablosundaki izleri kullan.
yasak: (^|\W)arsiv(\W|$) => arsiv tablosuna dönmeden, yalnızca izlerden bul.
ek: yok
ipucu: İki adım: izleri tek ize birleştir, sonra o izi sayıya çevir.
ipucu: `TO_APPROX_COUNT_DISTINCT(APPROX_COUNT_DISTINCT_AGG(iz))`
cozum:
SELECT TO_APPROX_COUNT_DISTINCT(APPROX_COUNT_DISTINCT_AGG(iz)) AS musteri
FROM   musteri_izi;
yanlis: Ayların sayılarını toplamak, her ay gelen müşteriyi her ay yeniden sayar.
SELECT SUM(TO_APPROX_COUNT_DISTINCT(iz)) AS musteri FROM musteri_izi;
```

## Özet

- `SAMPLE (1)` satırların yaklaşık yüzde 1'ini okur. Oran ve ortalama için iyi, "hiç yok" demek için kötü.
- `APPROX_COUNT_DISTINCT` farklı değerleri az bellekle, yüzde birkaç hatayla sayar. İzleri saklanıp sonradan birleştirilebilir.
- `RESULT_CACHE` sonucu saklar. Tablo değişince kendiliğinden geçersiz olur, o yüzden az değişen veri içindir.
- Fonksiyonda `RESULT_CACHE`, cevabı yalnızca parametrelere bağlı olan fonksiyonlar içindir.
