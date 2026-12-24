---
no: 44
ad: Sağlam PL/SQL: yetki, kayıt, test ve ölçüm
kisim: 5
ozet: Çalışan kodla güvenilen kod arasındaki fark.
---
Kodun çalışıyor. Peki altı ay sonra gece ikide patladığında ne olduğunu bulabilecek misin? Kim çalıştırabilir? Yavaşladıysa nerede yavaşladı? Bu bölüm bunlar için.

## Kayıt tutmak: hata geri alınsa da iz kalsın

Hatayı bir tabloya yazmak istiyorsun. Ama hata yüzünden `ROLLBACK` yapılınca kayıt da silinir. Çözüm **bağımsız transaction**: kendi başına `COMMIT` eden küçük bir prosedür.

```sql
CREATE TABLE hata_kaydi (
  no        NUMBER GENERATED ALWAYS AS IDENTITY,
  ne_zaman  TIMESTAMP DEFAULT SYSTIMESTAMP,
  kim       VARCHAR2(128) DEFAULT USER,
  nerede    VARCHAR2(200),
  mesaj     VARCHAR2(4000),
  iz        VARCHAR2(4000)
);
```

```plsql
CREATE OR REPLACE PROCEDURE hata_yaz(p_nerede IN VARCHAR2) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
  v_mesaj VARCHAR2(4000) := SUBSTR(SQLERRM, 1, 1000);
  v_iz    VARCHAR2(4000) := SUBSTR(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 1000);
BEGIN
  INSERT INTO hata_kaydi (nerede, mesaj, iz) VALUES (p_nerede, v_mesaj, v_iz);
  COMMIT;
END;
/
```

```plsql
BEGIN
  UPDATE calisan SET maas = maas * 2;
  INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
  VALUES (4, 'Moda', 'İstanbul', 'Marmara', SYSDATE);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    hata_yaz('maas_duzelt');
    DBMS_OUTPUT.PUT_LINE('Hata kaydedildi');
END;
```

```sql
SELECT nerede, SUBSTR(mesaj, 1, 45) AS mesaj FROM hata_kaydi;

SELECT maas FROM calisan WHERE calisan_id = 111;
```

Maaşlar geri alındı, kayıt kaldı. `PRAGMA AUTONOMOUS_TRANSACTION`'ı yalnızca kayıt tutmak için kullan. İş verisi için kullanırsan yarısı kaydolmuş yarısı kaydolmamış işler doğar.

## Kimin yetkisiyle çalışıyor?

Prosedürü sen yazdın, başkasına çalıştırma izni verdin. Prosedür içindeki `UPDATE`, onun yetkisiyle mi seninkiyle mi çalışır?

| Yazılış | Kimin yetkisi? | Ne zaman? |
|---|---|---|
| `AUTHID DEFINER` (varsayılan) | Prosedürün sahibinin | Tabloya doğrudan izin vermeden, yalnızca bu kapıdan geçirmek |
| `AUTHID CURRENT_USER` | Çağıranın | Herkesin kendi tablosunda çalışan genel araçlar |

Birincisi güçlü bir güvenlik kalıbıdır: kimseye `gonderi` tablosu için `UPDATE` izni vermezsin, yalnızca `teslim_et` prosedürünü çalıştırma izni verirsin. Kuralların atlanamaz.

```plsql
CREATE OR REPLACE PROCEDURE benim_tablolarim AUTHID CURRENT_USER IS
  v_adet NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet FROM user_tables;
  DBMS_OUTPUT.PUT_LINE(SYS_CONTEXT('USERENV', 'CURRENT_USER') || ' yetkisiyle çalışıyorum');
END;
/

BEGIN
  benim_tablolarim;
END;
/
```

> [!dikkat] Rolle gelen yetki prosedürde geçmez
> Klasik şaşkınlık: "Sorgu ekranda çalışıyor, prosedürün içinde `ORA-00942: tablo yok` diyor." Sebebi, tabloya bir **rol** üzerinden erişiyor olman. `DEFINER` prosedürler rolleri görmez. Tabloya doğrudan `GRANT` verilmesi gerekir. Ayrıntısı [[51]]. bölümde.

## Çağıranı sınırlamak

Bir yardımcı prosedürü yalnızca belli bir paketten çağrılsın istiyorsan:

```plsql
CREATE OR REPLACE PROCEDURE ic_isler ACCESSIBLE BY (PACKAGE kargo_api) IS
BEGIN
  DBMS_OUTPUT.PUT_LINE('Buraya yalnızca kargo_api girer');
END;
/
```

```plsql hata
BEGIN
  ic_isler;
END;
```

## Derleyici uyarılarını aç

Hata olmayan ama şüpheli satırları Oracle sana söyleyebilir, istersen:

```sql
ALTER SESSION SET PLSQL_WARNINGS = 'ENABLE:ALL';
```

```plsql
CREATE OR REPLACE PROCEDURE supheli(p_no IN NUMBER) AUTHID DEFINER IS
  v_ad VARCHAR2(40);
BEGIN
  IF 1 = 2 THEN
    v_ad := 'buraya hiç gelinmez';
  END IF;
  UPDATE calisan SET prim = 0 WHERE calisan_id = p_no;
EXCEPTION
  WHEN OTHERS THEN
    NULL;
END;
/
```

```sql
SELECT line, SUBSTR(text, 1, 110) AS uyari
FROM   user_errors
WHERE  name = 'SUPHELI' AND attribute = 'WARNING'
ORDER  BY line;
```

`WHEN OTHERS` dalında `RAISE` olmadığını ve hiç çalışmayacak kodu kendisi buldu.

```sql
ALTER SESSION SET PLSQL_WARNINGS = 'DISABLE:ALL';
```

## Test yazmak

Test, "şu girdiye şu cevap çıkmalı" diyen koddur. Bu kitaptaki alıştırma kontrolü de öyle çalışıyor: `esit('ad', gelen, beklenen)`. Kendi işin için küçük bir tane yazmak bir dakika sürer:

```plsql
CREATE OR REPLACE FUNCTION kdv_dahil(p_tutar IN NUMBER, p_oran IN NUMBER DEFAULT 20) RETURN NUMBER IS
BEGIN
  RETURN ROUND(p_tutar * (1 + p_oran / 100), 2);
END;
/

DECLARE
  v_hata PLS_INTEGER := 0;

  PROCEDURE bekle(p_ad IN VARCHAR2, p_gelen IN NUMBER, p_beklenen IN NUMBER) IS
  BEGIN
    IF p_gelen = p_beklenen OR (p_gelen IS NULL AND p_beklenen IS NULL) THEN
      DBMS_OUTPUT.PUT_LINE('tamam  ' || p_ad);
    ELSE
      v_hata := v_hata + 1;
      DBMS_OUTPUT.PUT_LINE('OLMADI ' || p_ad || ': ' || p_gelen || ' geldi, ' || p_beklenen || ' bekleniyordu');
    END IF;
  END;
BEGIN
  bekle('yüzde 20',      kdv_dahil(100),        120);
  bekle('yüzde 10',      kdv_dahil(100, 10),    110);
  bekle('kuruş yuvarla', kdv_dahil(9.99),       11.99);
  bekle('boş tutar',     kdv_dahil(NULL),       NULL);
  DBMS_OUTPUT.PUT_LINE(v_hata || ' hata');
END;
/
```

Neyi test edeceksin? Sınırları: 0, boş değer, en büyük, tam eşit, bir eksik, bir fazla. Hatalar ortada değil kenarda yaşar. Büyük projelerde bunun için **utPLSQL** adlı ücretsiz bir araç kullanılır.

## Ölçmek

"Yavaş" demeden önce ölç. En basiti: `DBMS_UTILITY.GET_TIME` farkı, saniyenin yüzde biri olarak. Hangi satırın ne kadar sürdüğünü görmek için hiyerarşik profil çıkarıcı var. {18c+} sürümlerde sonuçları tabloya yazdırıp sorgulayabilirsin:

```plsql goster
-- yönetici bir kere: GRANT EXECUTE ON DBMS_HPROF TO ogren;
DECLARE
  v_iz   NUMBER;
  v_kosu NUMBER;
BEGIN
  DBMS_HPROF.CREATE_TABLES(force_it => TRUE);
  v_iz := DBMS_HPROF.START_PROFILING;
  ozet_cikar;
  DBMS_HPROF.STOP_PROFILING;
  v_kosu := DBMS_HPROF.ANALYZE(v_iz);
END;
```

```sql goster
SELECT module, function, calls, function_elapsed_time AS mikrosaniye
FROM   dbmshp_function_info
ORDER  BY function_elapsed_time DESC;
```

En üstteki satır vaktin en çok geçtiği yerdir. `__static_sql_exec_line4` gibi bir ad görürsen, o 4. satırdaki SQL komutudur.

PL/SQL'de vaktin çoğu genelde PL/SQL'de değil, içindeki SQL'de geçer. Bir sonraki kısım tam olarak onu konu alıyor.

## Kontrol listesi

Birinin kodunu (ya da kendininkini) gözden geçirirken:

1. Değişken tipleri `%TYPE` ile mi verilmiş?
2. `WHEN OTHERS` varsa kaydediyor ve `RAISE` ediyor mu?
3. Döngü içindeki `SELECT` ya da `UPDATE` tek cümleye inebilir mi?
4. `COMMIT` gerçekten burada mı olmalı?
5. Dışarıdan gelen metin sorguya `||` ile giriyor mu?
6. Boş değer gelirse ne oluyor?

```tahmin
Hata kaydeden prosedürde `PRAGMA AUTONOMOUS_TRANSACTION` var ama `COMMIT` unutulmuş. Çağırınca ne olur?
- Kayıt sessizce kaydedilir
* `ORA-06519` hatası çıkar
- Ana işlem de `COMMIT` edilir
> Bağımsız transaction açık bırakılamaz. Prosedür bitmeden `COMMIT` ya da `ROLLBACK` şarttır, yoksa Oracle hata verip geri alır.
```

```alistirma 44.1 Geri alınmayan iz
`iz_birak` adında bir prosedür yaz: `p_mesaj` alsın, `iz_defteri` tablosuna yazsın. Çağıran taraf `ROLLBACK` yapsa da kayıt kalsın.
tur: NESNE
nesne: iz_birak
ipucu: Bu INSERT'in çağıranın transaction'ından ayrı, kendi transaction'ı olmalı.
ipucu: Bildirim bölümüne `PRAGMA AUTONOMOUS_TRANSACTION;`, INSERT'ten sonra `COMMIT;`
hazirlik:
DROP TABLE IF EXISTS iz_defteri PURGE;
CREATE TABLE iz_defteri (ne_zaman TIMESTAMP DEFAULT SYSTIMESTAMP, mesaj VARCHAR2(200));
baslangic:
CREATE OR REPLACE PROCEDURE iz_birak(p_mesaj IN VARCHAR2) IS
BEGIN
  INSERT INTO iz_defteri (mesaj) VALUES (p_mesaj);
END;
/
cozum:
CREATE OR REPLACE PROCEDURE iz_birak(p_mesaj IN VARCHAR2) IS
  PRAGMA AUTONOMOUS_TRANSACTION;
BEGIN
  INSERT INTO iz_defteri (mesaj) VALUES (p_mesaj);
  COMMIT;
END;
/
test:
DECLARE
  v_once NUMBER;
BEGIN
  v_once := say('SELECT COUNT(*) FROM iz_defteri');
  iz_birak('deneme');
  ROLLBACK;
  esit('ROLLBACK sonrası kalan yeni kayıt', say('SELECT COUNT(*) FROM iz_defteri') - v_once, 1);
  dogru('Kaydın mesajı da yazılmış olmalı', say(q'[SELECT COUNT(*) FROM iz_defteri WHERE mesaj = 'deneme']') > 0);
END;
yanlis: Kayıt çağıranın transaction'ında, ROLLBACK ile gidiyor.
CREATE OR REPLACE PROCEDURE iz_birak(p_mesaj IN VARCHAR2) IS
BEGIN
  INSERT INTO iz_defteri (mesaj) VALUES (p_mesaj);
END;
/
```

```alistirma 44.2 Kenarda yaşayan hata
Şu fonksiyon desiye göre fiyat grubu buluyor ama kenarlarda yanlış: 0 ve altı ile boş değer için `GECERSIZ`, 5'e kadar (5 dahil) `KUCUK`, 15'e kadar (15 dahil) `ORTA`, 30'a kadar (30 dahil) `BUYUK`, üstü `OZEL` olmalı. Düzelt.
tur: NESNE
nesne: fiyat_grubu
ipucu: Önce bozuk değerleri ayır: boş, 0 ve altı. Sonra sınırların hangi tarafa ait olduğuna bak.
ipucu: İlk şart `p_desi IS NULL OR p_desi <= 0`, ötekiler `<` yerine `<=`.
baslangic:
CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  IF p_desi < 5 THEN
    RETURN 'KUCUK';
  ELSIF p_desi < 15 THEN
    RETURN 'ORTA';
  ELSIF p_desi < 30 THEN
    RETURN 'BUYUK';
  END IF;
  RETURN 'OZEL';
END;
/
cozum:
CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  IF p_desi IS NULL OR p_desi <= 0 THEN
    RETURN 'GECERSIZ';
  ELSIF p_desi <= 5 THEN
    RETURN 'KUCUK';
  ELSIF p_desi <= 15 THEN
    RETURN 'ORTA';
  ELSIF p_desi <= 30 THEN
    RETURN 'BUYUK';
  END IF;
  RETURN 'OZEL';
END;
/
test:
esit('desi 0', fiyat_grubu(0), 'GECERSIZ');
esit('desi -3', fiyat_grubu(-3), 'GECERSIZ');
esit('desi boş', fiyat_grubu(NULL), 'GECERSIZ');
esit('desi 0,5', fiyat_grubu(0.5), 'KUCUK');
esit('desi 5', fiyat_grubu(5), 'KUCUK');
esit('desi 5,5', fiyat_grubu(5.5), 'ORTA');
esit('desi 6', fiyat_grubu(6), 'ORTA');
esit('desi 15', fiyat_grubu(15), 'ORTA');
esit('desi 15,5', fiyat_grubu(15.5), 'BUYUK');
esit('desi 30', fiyat_grubu(30), 'BUYUK');
esit('desi 30,5', fiyat_grubu(30.5), 'OZEL');
esit('desi 31', fiyat_grubu(31), 'OZEL');
yanlis: Boş değer unutulmuş: `NULL` hiçbir şarta girmeyip en alta düşüyor.
CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  IF p_desi <= 0 THEN RETURN 'GECERSIZ';
  ELSIF p_desi <= 5 THEN RETURN 'KUCUK';
  ELSIF p_desi <= 15 THEN RETURN 'ORTA';
  ELSIF p_desi <= 30 THEN RETURN 'BUYUK';
  END IF;
  RETURN 'OZEL';
END;
/
yanlis: Ondalık desiler arada kalıyor: 5,5 ne 5'e kadar ne 6'dan sonra.
CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  RETURN CASE WHEN p_desi IS NULL OR p_desi <= 0 THEN 'GECERSIZ'
              WHEN p_desi <= 5 THEN 'KUCUK'
              WHEN p_desi BETWEEN 6 AND 15 THEN 'ORTA'
              WHEN p_desi BETWEEN 16 AND 30 THEN 'BUYUK'
              ELSE 'OZEL' END;
END;
/
dogru: CASE ile
CREATE OR REPLACE FUNCTION fiyat_grubu(p_desi IN NUMBER) RETURN VARCHAR2 IS
BEGIN
  RETURN CASE WHEN p_desi > 30 THEN 'OZEL'
              WHEN p_desi > 15 THEN 'BUYUK'
              WHEN p_desi > 5  THEN 'ORTA'
              WHEN p_desi > 0  THEN 'KUCUK'
              ELSE 'GECERSIZ' END;
END;
/
```
