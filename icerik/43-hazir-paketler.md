---
no: 43
ad: Hazır paketler ve zamanlanmış işler
kisim: 5
ozet: Oracle'ın yanında getirdiği kütüphaneler ve geceleri kendi başına çalışan işler.
---
Oracle binden fazla hazır paketle gelir. Hepsini bilmen gerekmez, "bunun hazırı var mıydı?" diye sormayı bilmen yeter. İşte en çok işine yarayacaklar:

| Paket | Ne işe yarar? |
|---|---|
| `DBMS_OUTPUT` | Ekrana yazmak |
| `DBMS_SCHEDULER` | Zamanlanmış iş |
| `DBMS_RANDOM` | Rastgele sayı ve metin |
| `DBMS_LOB` | Büyük metin ve dosya (`CLOB`, `BLOB`) |
| `DBMS_SESSION` | Beklemek, oturuma etiket koymak |
| `DBMS_APPLICATION_INFO` | "Şu an şu adımdayım" demek |
| `DBMS_STATS` | İstatistik toplamak ([[47]]. bölüm) |
| `DBMS_XPLAN` | Çalışma planını göstermek ([[46]]. bölüm) |
| `DBMS_CRYPTO` | Özet ve şifreleme |
| `UTL_FILE` | Sunucudaki dosyayı okuyup yazmak |
| `UTL_HTTP`, `UTL_SMTP` | Web isteği, e-posta |

## Rastgele veri üretmek

Bir sorguyu denemek için yüz bin satıra ihtiyacın oldu:

```sql
CREATE TABLE deneme_siparis AS
SELECT LEVEL                                             AS no,
       TRUNC(DBMS_RANDOM.VALUE(1, 101))                  AS musteri_no,
       ROUND(DBMS_RANDOM.VALUE(50, 5000), 2)             AS tutar,
       DATE '2026-01-01' + TRUNC(DBMS_RANDOM.VALUE(0, 90)) AS tarih,
       DBMS_RANDOM.STRING('U', 8)                        AS kod
FROM   dual
CONNECT BY LEVEL <= 100000;
```

```sql
SELECT COUNT(*) AS satir,
       MIN(musteri_no) AS en_kucuk, MAX(musteri_no) AS en_buyuk,
       MIN(tarih) AS ilk, MAX(tarih) AS son
FROM   deneme_siparis;
```

`VALUE(1, 101)` 1 ile 101 arasında ama 101'i **vermeyen** kesirli sayı üretir. `TRUNC` ile 1'den 100'e tam sayı elde ettik. Her seferinde aynı "rastgele" veriyi istersen önce `DBMS_RANDOM.SEED(42)`.

## Büyük metin: CLOB

`VARCHAR2` sütuna 4000 bayt sığar, `CLOB`'a gigabaytlar. Parça parça eklemek için:

```plsql
DECLARE
  v_rapor CLOB;
BEGIN
  DBMS_LOB.CREATETEMPORARY(v_rapor, TRUE);
  FOR r IN (SELECT takip_no, durum FROM gonderi ORDER BY gonderi_id) LOOP
    DBMS_LOB.APPEND(v_rapor, r.takip_no || ';' || r.durum || CHR(10));
  END LOOP;

  DBMS_OUTPUT.PUT_LINE('Uzunluk: ' || DBMS_LOB.GETLENGTH(v_rapor));
  DBMS_OUTPUT.PUT_LINE('İlk satır: ' || DBMS_LOB.SUBSTR(v_rapor, 17, 1));
  DBMS_LOB.FREETEMPORARY(v_rapor);
END;
```

## Uzun iş yaparken ses vermek

Bir saat süren bloğun nerede olduğunu dışarıdan görebilmek için adım adını oturuma yaz. DBA `v$session`'a bakınca okur:

```plsql
BEGIN
  DBMS_APPLICATION_INFO.SET_MODULE(module_name => 'AY_SONU', action_name => 'fatura hesabı');

  FOR r IN (SELECT module, action FROM v$session WHERE sid = SYS_CONTEXT('USERENV', 'SID')) LOOP
    DBMS_OUTPUT.PUT_LINE(r.module || ' / ' || r.action);
  END LOOP;

  DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
END;
```

## Zamanlanmış iş

`DBMS_SCHEDULER` bir prosedürü belirttiğin zamanlarda kendi başına çalıştırır. Bilgisayarının, DBeaver'ın açık olması gerekmez, iş veritabanının içindedir.

Önce çalışacak iş:

```sql
CREATE TABLE gunluk_ozet (
  ne_zaman  TIMESTAMP DEFAULT SYSTIMESTAMP,
  yolda     NUMBER,
  dagitimda NUMBER
);
```

```plsql
CREATE OR REPLACE PROCEDURE ozet_cikar IS
BEGIN
  INSERT INTO gunluk_ozet (yolda, dagitimda)
  SELECT COUNT(CASE WHEN durum = 'YOLDA' THEN 1 END),
         COUNT(CASE WHEN durum = 'DAGITIMDA' THEN 1 END)
  FROM   gonderi;
  COMMIT;
END;
/
```

Sonra zamanlaması:

```plsql
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'GECE_OZETI',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'OZET_CIKAR',
    start_date      => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul',
    repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Her gece 02:30: yoldaki ve dağıtımdaki kargo sayısı'
  );
END;
```

> [!dikkat] Hangi ülkenin 02:30'u?
> `repeat_interval` yalnızca "02:30" der. Hangi saat dilimi olduğunu `start_date`'ten öğrenir, o yüzden oraya bölge adını yaz. Yalnızca `SYSTIMESTAMP` yazarsan sunucunun saati geçerli olur, UTC'de çalışan bir sunucuda iş 05:30'da başlar. Hiç yazmazsan bağlantının saat dilimine bakılır. Orada bölge adı yoksa Oracle'ın varsayılanı olan ABD Pasifik saati (`PST8PDT`) kullanılır ve gece işi öğleden sonra çalışır.

Kurduktan sonra bir kere bak, sıradaki çalışma Türkiye saatiyle kaçta?

```sql
SELECT job_name,
       TO_CHAR(next_run_date, 'HH24:MI TZR')                                AS sirada,
       TO_CHAR(next_run_date AT TIME ZONE 'Europe/Istanbul', 'HH24:MI')     AS turkiye_saati
FROM   user_scheduler_jobs
WHERE  job_name = 'GECE_OZETI';
```

`repeat_interval` cümle gibi okunur:

| Yazılış | Ne zaman? |
|---|---|
| `FREQ=HOURLY; INTERVAL=2` | İki saatte bir |
| `FREQ=WEEKLY; BYDAY=MON,FRI; BYHOUR=9; BYMINUTE=0` | Pazartesi ve cuma 09:00 |
| `FREQ=MONTHLY; BYMONTHDAY=-1; BYHOUR=23; BYMINUTE=0` | Ayın son günü 23:00 |

Yazdığın cümle doğru mu? Çalışacağı zamanları önceden sor:

```plsql
DECLARE
  v_sonraki TIMESTAMP WITH TIME ZONE := TIMESTAMP '2026-03-26 12:00:00 +03:00';
BEGIN
  FOR i IN 1 .. 3 LOOP
    DBMS_SCHEDULER.EVALUATE_CALENDAR_STRING(
      calendar_string   => 'FREQ=MONTHLY; BYMONTHDAY=-1; BYHOUR=23; BYMINUTE=0; BYSECOND=0',
      start_date        => TIMESTAMP '2026-03-26 12:00:00 +03:00',
      return_date_after => v_sonraki,
      next_run_date     => v_sonraki);
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(v_sonraki, 'YYYY-MM-DD HH24:MI'));
  END LOOP;
END;
```

Gece yarısını beklemeden dene:

```plsql
BEGIN
  DBMS_SCHEDULER.RUN_JOB('GECE_OZETI', use_current_session => TRUE);
END;
```

```sql
SELECT yolda, dagitimda FROM gunluk_ozet;

SELECT job_name, enabled, state, repeat_interval
FROM   user_scheduler_jobs
WHERE  job_name = 'GECE_OZETI';
```

> [!is] "Gece işi çalışmamış"
> Geçmişe bak: `SELECT log_date, status, error#, additional_info FROM user_scheduler_job_run_details WHERE job_name = '...' ORDER BY log_date DESC`. `status` sütununda `FAILED` görürsen hata mesajı `additional_info`'dadır. Eski sistemlerde `DBMS_JOB` ile kurulmuş işler de bulabilirsin, onlar `user_jobs`'ta görünür.

Denemen bittiyse sil, yoksa her gece çalışmaya devam eder:

```plsql
BEGIN
  DBMS_SCHEDULER.DROP_JOB('GECE_OZETI');
END;
```

## Dosyaya yazmak

`UTL_FILE` **sunucunun** diskine yazar, senin bilgisayarına değil. Yönetici önce bir klasörü veritabanına tanıtır ve sana izin verir:

```sql goster
-- yönetici çalıştırır
CREATE DIRECTORY rapor_klasoru AS '/veri/rapor';
GRANT READ, WRITE ON DIRECTORY rapor_klasoru TO ogren;
```

```plsql goster
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('RAPOR_KLASORU', 'kargolar.csv', 'w', 32767);
  FOR r IN (SELECT takip_no, durum FROM gonderi ORDER BY gonderi_id) LOOP
    UTL_FILE.PUT_LINE(f, r.takip_no || ';' || r.durum);
  END LOOP;
  UTL_FILE.FCLOSE(f);
EXCEPTION
  WHEN OTHERS THEN
    IF UTL_FILE.IS_OPEN(f) THEN UTL_FILE.FCLOSE(f); END IF;
    RAISE;
END;
```

Klasör işi [[54]]. bölümde yeniden karşına çıkacak, orada çalıştıracağız.

```tahmin
`UTL_FILE` ile `kargolar.csv` yazdın, hata çıkmadı. Dosya nerede?
- Kendi bilgisayarının belgeler klasöründe
* Veritabanının çalıştığı sunucuda
- DBeaver'ın klasöründe
> PL/SQL sunucuda çalışır. Kendi bilgisayarına dosya istiyorsan DBeaver'ın sonuç dışa aktarma özelliğini kullan.
```

```alistirma 43.1 Rastgele kod
`rastgele_kod` adında bir fonksiyon yaz: `p_uzunluk` alsın (varsayılan 10), büyük harf ve rakamlardan oluşan o uzunlukta bir metin döndürsün.
ipucu: Kendin harf seçme. `DBMS_RANDOM` paketinde metin üreten bir fonksiyon var, ilk parametresi hangi karakterlerin kullanılacağını söyler.
ipucu: `DBMS_RANDOM.STRING('X', n)` büyük harf ve rakam verir.
tur: NESNE
nesne: rastgele_kod
cozum:
CREATE OR REPLACE FUNCTION rastgele_kod(p_uzunluk IN PLS_INTEGER DEFAULT 10) RETURN VARCHAR2 IS
BEGIN
  RETURN DBMS_RANDOM.STRING('X', p_uzunluk);
END;
/
test:
esit('Varsayılan uzunluk', LENGTH(rastgele_kod), 10);
esit('İstenen uzunluk', LENGTH(rastgele_kod(25)), 25);
dogru('Yalnızca büyük harf ve rakam', REGEXP_LIKE(rastgele_kod(200), '^[[:upper:][:digit:]]+$'));
dogru('200 karakterde hem harf hem rakam görünmeli', REGEXP_LIKE(rastgele_kod(200), '[[:upper:]]') AND REGEXP_LIKE(rastgele_kod(200), '[[:digit:]]'));
dogru('Her çağrıda başka kod', rastgele_kod(20) <> rastgele_kod(20));
yanlis: Küçük harf de çıkıyor.
CREATE OR REPLACE FUNCTION rastgele_kod(p_uzunluk IN PLS_INTEGER DEFAULT 10) RETURN VARCHAR2 IS
BEGIN
  RETURN DBMS_RANDOM.STRING('A', p_uzunluk);
END;
/
yanlis: Rakam hiç çıkmıyor.
CREATE OR REPLACE FUNCTION rastgele_kod(p_uzunluk IN PLS_INTEGER DEFAULT 10) RETURN VARCHAR2 IS
BEGIN
  RETURN DBMS_RANDOM.STRING('U', p_uzunluk);
END;
/
dogru: Karakterleri kendi listesinden seçiyor
CREATE OR REPLACE FUNCTION rastgele_kod(p_uzunluk IN PLS_INTEGER DEFAULT 10) RETURN VARCHAR2 IS
  c_harf CONSTANT VARCHAR2(36) := 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  v      VARCHAR2(4000);
BEGIN
  FOR i IN 1..p_uzunluk LOOP
    v := v || SUBSTR(c_harf, TRUNC(DBMS_RANDOM.VALUE(1, 37)), 1);
  END LOOP;
  RETURN v;
END;
/
```

```alistirma 43.2 Haftalık iş kur
`HAFTALIK_TEMIZLIK` adında bir scheduler işi kur. Türkiye saatiyle her **pazar 04:00**'te `temizlik_yap` prosedürünü çalıştırsın ve açık (enabled) olsun.
tur: VERI
hazirlik:
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name = 'HAFTALIK_TEMIZLIK') LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name);
  END LOOP;
END;
/
CREATE OR REPLACE PROCEDURE temizlik_yap IS
BEGIN
  NULL;
END;
/
ipucu: Takvimi `repeat_interval`, hangi ülkenin saati olduğunu `start_date` söyler. İkisini de yaz.
ipucu: `repeat_interval => 'FREQ=WEEKLY; BYDAY=SUN; BYHOUR=4; BYMINUTE=0; BYSECOND=0'` ve `start_date => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul'`
cozum:
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'HAFTALIK_TEMIZLIK',
    job_type        => 'STORED_PROCEDURE',
    job_action      => 'TEMIZLIK_YAP',
    start_date      => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul',
    repeat_interval => 'FREQ=WEEKLY; BYDAY=SUN; BYHOUR=4; BYMINUTE=0; BYSECOND=0',
    enabled         => TRUE
  );
END;
/
test:
esit('İş kurulmuş ve açık mı', say(q'[SELECT COUNT(*) FROM user_scheduler_jobs WHERE job_name = 'HAFTALIK_TEMIZLIK' AND enabled = 'TRUE']'), 1);
---
DECLARE
  v_kural VARCHAR2(4000); v_ilk TIMESTAMP WITH TIME ZONE; v_iki TIMESTAMP WITH TIME ZONE;
BEGIN
  SELECT MAX(repeat_interval) INTO v_kural FROM user_scheduler_jobs WHERE job_name = 'HAFTALIK_TEMIZLIK';
  DBMS_SCHEDULER.EVALUATE_CALENDAR_STRING(v_kural, TIMESTAMP '2026-03-26 12:00:00 +03:00', TIMESTAMP '2026-03-26 12:00:00 +03:00', v_ilk);
  DBMS_SCHEDULER.EVALUATE_CALENDAR_STRING(v_kural, TIMESTAMP '2026-03-26 12:00:00 +03:00', v_ilk, v_iki);
  esit('26 Mart 2026 perşembeden sonraki ilk çalışma', TO_CHAR(v_ilk, 'YYYY-MM-DD HH24:MI'), '2026-03-29 04:00');
  esit('Ondan sonraki', TO_CHAR(v_iki, 'YYYY-MM-DD HH24:MI'), '2026-04-05 04:00');
END;
---
DECLARE
  v_saat VARCHAR2(10);
BEGIN
  SELECT MAX(TO_CHAR(next_run_date AT TIME ZONE 'Europe/Istanbul', 'HH24:MI')) INTO v_saat
  FROM   user_scheduler_jobs WHERE job_name = 'HAFTALIK_TEMIZLIK';
  esit('Türkiye saatiyle kaçta çalışacak (start_date''in saat dilimine bak)', v_saat, '04:00');
END;
yanlis: Takvim doğru ama saat dilimi UTC, iş Türkiye'de 07:00'de çalışır.
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'HAFTALIK_TEMIZLIK', job_type => 'STORED_PROCEDURE', job_action => 'TEMIZLIK_YAP',
    start_date => SYSTIMESTAMP AT TIME ZONE 'UTC', repeat_interval => 'FREQ=WEEKLY; BYDAY=SUN; BYHOUR=4; BYMINUTE=0; BYSECOND=0', enabled => TRUE);
END;
/
yanlis: Gün yazılmamış, iş haftanın kurulduğu gününde çalışıyor.
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'HAFTALIK_TEMIZLIK', job_type => 'STORED_PROCEDURE', job_action => 'TEMIZLIK_YAP',
    start_date => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul', repeat_interval => 'FREQ=WEEKLY; BYHOUR=4; BYMINUTE=0; BYSECOND=0', enabled => TRUE);
END;
/
temizlik:
BEGIN
  DBMS_SCHEDULER.DROP_JOB('HAFTALIK_TEMIZLIK');
END;
/
```
