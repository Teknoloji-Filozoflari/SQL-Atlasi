---
no: 54
ad: Veri taşımak: Data Pump, SQL*Loader, external table
kisim: 7
ozet: Excel'den gelen bozuk dosyayı satır kaybetmeden içeri almak, tabloyu dosyaya yazmak, bütün şemayı başka yere kopyalamak ve iki veritabanını tek sorguda karşılaştırmak.
---
Leylek Kargo küçük bir firmayı satın aldı: Flamingo Kargo. Müşteri listeleri bir Excel dosyası olarak geldi. Türkçe harfler, virgüllü sayılar, 31 Şubat tarihli bir kayıt, hepsi içinde. Aynı hafta test ortamı için gerçek tabloların bir kopyası istendi. Veri taşımak, veritabanı işlerinin en sık ve en çok hafife alınan parçasıdır.

| İhtiyaç | Araç |
|---|---|
| Bir kerelik küçük dosya, kendi bilgisayarında | DBeaver'ın içe aktarması |
| Sunucuya düzenli gelen dosya | External table |
| Dosya sende, sunucuya koyamıyorsun, satır çok | SQL*Loader |
| Oracle'dan Oracle'a tablo, şema, bütün veritabanı | Data Pump |
| İki veritabanı aynı anda ayakta, biri diğerini okusun | Database link |

DBeaver'da tabloya sağ tıklayıp **Import Data** dersen bir sihirbaz açılır, encoding (karakter kümesi), ayırıcı ve başlık satırını sorar. Birkaç bin satır için bu yeter. Bu bölüm, işin tekrarlandığı ya da büyüdüğü günler için.

## Sunucudaki klasör: directory

[[43]]. bölümde söylemiştik: Oracle, dosyayı **sunucunun** diskinde arar. Hangi klasöre dokunabileceğini de `DIRECTORY` nesnesi belirler. Klasörü Docker kutusunun içinde açıyoruz, bu yüzden önce kutunun komut satırı gerekiyor: `docker exec -it sql-atlasi bash`. Docker kullanmıyorsan karşılığı [[0]]. bölümde.

```komut
mkdir -p /opt/oracle/oradata/takas
```

```sql oturum=yonetici
CREATE OR REPLACE DIRECTORY takas AS '/opt/oracle/oradata/takas';

GRANT READ, WRITE ON DIRECTORY takas TO ogren;
```

> [!dikkat] Klasör izni küçük bir izin değildir
> `WRITE` izni olan biri o klasördeki her dosyanın üstüne yazabilir. Her iş için ayrı, boş bir klasör aç. Veritabanı dosyalarının, script'lerin ya da yedeklerin durduğu klasörü asla `DIRECTORY` yapma. `CREATE ANY DIRECTORY` yetkisi de pratikte sunucunun dosyalarına açılan bir kapıdır.

Şimdi [[43]]. bölümde yarım kalan işi çalıştıralım. `UTL_FILE` ile kargoları dosyaya yazıyoruz:

```plsql
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'kargolar.csv', 'w', 32767);
  UTL_FILE.PUT_LINE(f, 'takip_no;alici;durum;ucret');
  FOR r IN (SELECT takip_no, alici_ad, durum, ucret FROM gonderi ORDER BY gonderi_id) LOOP
    UTL_FILE.PUT_LINE(f, r.takip_no || ';' || r.alici_ad || ';' || r.durum || ';' ||
                         TO_CHAR(r.ucret, 'FM9999990D00', q'[NLS_NUMERIC_CHARACTERS=',.']'));
  END LOOP;
  UTL_FILE.FCLOSE(f);
EXCEPTION
  WHEN OTHERS THEN
    IF UTL_FILE.IS_OPEN(f) THEN UTL_FILE.FCLOSE(f); END IF;
    RAISE;
END;
/
```

```komut ad="Dosya gerçekten orada mı?"
head -4 /opt/oracle/oradata/takas/kargolar.csv
wc -l /opt/oracle/oradata/takas/kargolar.csv
```

Klasör adı `'TAKAS'` büyük harfle ve tırnak içinde: `FOPEN` için bu sıradan bir metin, Oracle ise nesne adını büyük harfle saklar.

## Flamingo'nun dosyası

Gerçek hayatta bu dosya e-postayla gelir. Biz onu Türkçe Windows'taki Excel'in kaydettiği biçimde kendimiz üretelim: `Windows-1254` harfleri, noktalı virgül, `\r\n` satır sonu.

```plsql ad="Dosyayı üret"
DECLARE
  f UTL_FILE.FILE_TYPE;
  PROCEDURE yaz (p VARCHAR2) IS
  BEGIN
    UTL_FILE.PUT_RAW(f, UTL_I18N.STRING_TO_RAW(p || CHR(13) || CHR(10), 'TR8MSWIN1254'));
  END;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'flamingo.csv', 'wb', 32767);
  yaz('kod;unvan;şehir;bakiye;kayıt');
  yaz('F001;Çınar Kırtasiye;İzmir;1.250,50;14.03.2024');
  yaz('F002;Güneş Optik;Muğla;0;02.11.2023');
  yaz('F003;"Işık; Avize ve Lamba";Şanlıurfa;318,75;27.01.2025');
  yaz('F004;Şahin Lastik;Ordu;belli değil;09.06.2024');
  yaz('F005;Dağ Evi Mobilya;Iğdır;2.040;31.02.2025');
  yaz('F006;Ülkü Eczanesi;Muş;;18.09.2024');
  UTL_FILE.FCLOSE(f);
END;
/
```

İçinde gerçek dosyaların bütün dertleri var: adının içinde noktalı virgül geçen bir firma, sayı olmayan bir bakiye, takvimde olmayan bir gün, boş bir alan.

## External table: dosyaya SELECT atmak

External table'ın verisi veritabanında durmaz. Yalnızca tarifi durur, satırlar her sorguda dosyadan okunur.

```sql
CREATE TABLE flamingo_dosya (
  kod    VARCHAR2(100),
  unvan  VARCHAR2(200),
  sehir  VARCHAR2(100),
  bakiye VARCHAR2(100),
  kayit  VARCHAR2(100)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY '\r\n'
    CHARACTERSET TR8MSWIN1254
    SKIP 1
    BADFILE 'flamingo.bad'
    LOGFILE 'flamingo.log'
    FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('flamingo.csv')
)
REJECT LIMIT 0;

SELECT * FROM flamingo_dosya;
```

Her satır bir derdi çözüyor:

- `CHARACTERSET`: dosyanın harfleri hangi kümeyle yazılmış. Oracle okurken kendi kümesine çevirir.
- `SKIP 1`: başlık satırını atla.
- `OPTIONALLY ENCLOSED BY '"'`: tırnak içindeki noktalı virgül ayırıcı değildir.
- `MISSING FIELD VALUES ARE NULL`: satırın sonundaki alanlar eksikse satırı reddetme.
- `BADFILE`: okunamayan satırlar buraya düşer. `REJECT LIMIT` kaç tanesine göz yumulacağıdır.

Karakter kümesi yanlış yazılırsa hata çıkmaz, harfler bozulur. Aşağıda tablo oluşturmadan, tarifi doğrudan sorgunun içine yazıyoruz ve bilerek Batı Avrupa kümesini veriyoruz:

```sql ad="Tanıdık geldi mi?"
SELECT * FROM EXTERNAL (
  (kod VARCHAR2(100), unvan VARCHAR2(200), sehir VARCHAR2(100))
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY '\r\n'
    CHARACTERSET WE8ISO8859P1
    SKIP 1 NOBADFILE NOLOGFILE
    FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('flamingo.csv')
);
```

`ý`, `þ`, `ð`. Türkçe harflerin bu hale geldiğini gördüğün gün sebebi hep aynıdır: 1254 ile yazılmış dosya 1252 ya da Latin-1 sanılarak okunmuştur.

> [!is] Hangi küme?
> Dosya Excel'in "CSV" seçeneğinden geldiyse çoğunlukla `TR8MSWIN1254`, "CSV UTF-8" seçeneğinden geldiyse `AL32UTF8`. Emin olamadığında içinde `ş`, `ğ`, `İ` geçen bir satıra bak, gözün hemen söyler.

## Önce metin al, sonra denetle

Yukarıdaki tabloda bütün sütunlar `VARCHAR2`. Bakiye için `NUMBER`, kayıt için `DATE` yazsaydık bozuk satırlar sessizce `flamingo.bad` dosyasına düşerdi. Toplam tutmadığında bakacağın yer de sunucudaki bir dosya olurdu. Her şeyi metin olarak almak, denetimi SQL'e bırakmak demektir. SQL'de her satırın ne olduğunu sen söylersin.

```cizim Hiçbir satır kaybolmasın
boyut: 960 250
kutu: csv 20 90 190 k3 | flamingo.csv | 6 satır
kutu: ext 270 90 210 k1 | flamingo_dosya | external, hepsi metin
kutu: den 540 90 170 k2 | Denetim | sayı mı? tarih mi?
kutu: iyi 770 20 180 g3 | flamingo_musteri | temiz satırlar
kutu: red 770 160 180 k4 | flamingo_red | bozuk satır ve nedeni
ok: csv ext
ok: ext den
ok: den iyi
ok: den red
```

```sql
CREATE TABLE flamingo_musteri (
  kod    VARCHAR2(10) PRIMARY KEY,
  unvan  VARCHAR2(60) NOT NULL,
  sehir  VARCHAR2(30),
  bakiye NUMBER(12,2),
  kayit  DATE
);

CREATE TABLE flamingo_red (
  kod   VARCHAR2(100),
  satir VARCHAR2(600),
  neden VARCHAR2(200)
);
```

```sahne Her satır bir yere gider
SELECT kod, bakiye, kayit,
       TO_NUMBER(bakiye DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99',
                 q'[NLS_NUMERIC_CHARACTERS=',.']') AS bakiye_n,
       TO_DATE(kayit DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY') AS kayit_t,
       CASE WHEN bakiye IS NOT NULL AND VALIDATE_CONVERSION(bakiye AS NUMBER, '999G999G999D99',
                 q'[NLS_NUMERIC_CHARACTERS=',.']') = 0 THEN 'bakiye sayı değil'
            WHEN VALIDATE_CONVERSION(kayit AS DATE, 'DD.MM.YYYY') = 0 THEN 'böyle bir tarih yok'
       END AS neden
FROM   flamingo_dosya
=== Dosyadaki hal
isik: kod, bakiye, kayit
Altı satır, hepsi metin. Bu haliyle toplanamaz, sıralanamaz.
--- flamingo_dosya
SELECT kod, unvan, bakiye, kayit FROM flamingo_dosya
=== Çevirmeyi dene
isik: TO_NUMBER(bakiye DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99', || TO_DATE(kayit DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY') AS kayit_t
`G` binlik ayırıcı, `D` ondalık ayırıcı demek. Hangi işaretin hangisi olduğunu üçüncü parametre söylüyor: ondalık virgül, binlik nokta. Çevrilemeyen değer hata yerine `NULL` veriyor.
--- Çevrilmiş sütunlar
SELECT kod, bakiye, TO_NUMBER(bakiye DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS bakiye_n,
       kayit, TO_DATE(kayit DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY') AS kayit_t,
       CASE WHEN kod IN ('F004','F005') THEN 'sil' END AS "_t"
FROM flamingo_dosya
=== Boş olanla bozuk olanı ayır
isik: CASE WHEN bakiye IS NOT NULL AND VALIDATE_CONVERSION(bakiye AS NUMBER, '999G999G999D99',
`F006`'nın bakiyesi zaten boştu, bu bir hata değil. `F004`'ün bakiyesi ise bozuk. İkisi de `NULL` göründüğü için nedeni ayrıca `VALIDATE_CONVERSION` ile soruyoruz: çevrilebiliyorsa 1, çevrilemiyorsa 0.
--- Karar
SELECT kod, bakiye, kayit,
       CASE WHEN bakiye IS NOT NULL AND VALIDATE_CONVERSION(bakiye AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 0 THEN 'bakiye sayı değil'
            WHEN VALIDATE_CONVERSION(kayit AS DATE, 'DD.MM.YYYY') = 0 THEN 'böyle bir tarih yok' END AS neden,
       CASE WHEN kod IN ('F004','F005') THEN 'sil' ELSE 'tut' END AS "_t"
FROM flamingo_dosya
```

Şimdi yeni bir komut: `INSERT ALL`. Bir sorgunun satırlarını, `WHEN` koşuluna göre birden çok tabloya tek seferde dağıtır.

```sql
INSERT ALL
  WHEN neden IS NULL THEN
    INTO flamingo_musteri (kod, unvan, sehir, bakiye, kayit) VALUES (kod, unvan, sehir, bakiye_n, kayit_t)
  WHEN neden IS NOT NULL THEN
    INTO flamingo_red (kod, satir, neden) VALUES (kod, kod || ';' || unvan || ';' || sehir || ';' || bakiye || ';' || kayit, neden)
SELECT d.*,
       TO_NUMBER(bakiye DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99',
                 q'[NLS_NUMERIC_CHARACTERS=',.']') AS bakiye_n,
       TO_DATE(kayit DEFAULT NULL ON CONVERSION ERROR, 'DD.MM.YYYY') AS kayit_t,
       CASE WHEN bakiye IS NOT NULL AND VALIDATE_CONVERSION(bakiye AS NUMBER, '999G999G999D99',
                 q'[NLS_NUMERIC_CHARACTERS=',.']') = 0 THEN 'bakiye sayı değil'
            WHEN VALIDATE_CONVERSION(kayit AS DATE, 'DD.MM.YYYY') = 0 THEN 'böyle bir tarih yok'
       END AS neden
FROM   flamingo_dosya d;

COMMIT;

SELECT * FROM flamingo_musteri ORDER BY kod;

SELECT * FROM flamingo_red ORDER BY kod;
```

Dört temiz, iki red, toplam altı. Dosyadaki satır sayısıyla tutuyor. Bu üç sayıyı her yüklemede karşılaştır, bir gün mutlaka tutmayacak.

```tahmin
Sabah rapora `flamingo_dosya` üzerinden baktın, 6 satır vardı. Öğleden sonra biri klasördeki `flamingo.csv` dosyasını yenisiyle değiştirdi. Aynı `SELECT` şimdi ne gösterir?
- Sabahki 6 satırı, çünkü tablo sabah oluşturuldu
* Yeni dosyanın satırlarını
- Hata verir, tabloyu yeniden oluşturmak gerekir
> External table'da veri durmaz, her sorgu dosyayı baştan okur. Bu hem gücü hem tuzağı: rapor sessizce değişebilir. Kalıcı olmasını istediğin veriyi gerçek bir tabloya al.
```

## SQL*Loader: dosya sendeyken

SQL*Loader komut satırı aracıdır, dosyayı kendi okur ve veritabanına gönderir. Bu yüzden dosyanın sunucuda durması gerekmez. Ne yapacağını bir **control file** anlatır:

```komut
cd /opt/oracle/oradata/takas
cat > flamingo.ctl <<'SON'
OPTIONS (SKIP=1, ERRORS=10)
LOAD DATA
CHARACTERSET TR8MSWIN1254
INFILE 'flamingo.csv' "STR '\r\n'"
TRUNCATE INTO TABLE flamingo_musteri
FIELDS TERMINATED BY ';' OPTIONALLY ENCLOSED BY '"'
TRAILING NULLCOLS
(
  kod,
  unvan,
  sehir,
  bakiye "TO_NUMBER(:bakiye, '999G999G999D99', 'NLS_NUMERIC_CHARACTERS='',.''')",
  kayit  DATE "DD.MM.YYYY"
)
SON
```

`TRUNCATE` önce tabloyu boşaltır, `APPEND` üstüne ekler, `INSERT` tablo boş değilse durur. Çalıştıralım:

```komut hata atla="^(SQL\*Loader|Version|Copyright|Path|Check|for more|  flamingo_yukle|$)"
cd /opt/oracle/oradata/takas
sqlldr ogren/ogren@//localhost/FREEPDB1 control=flamingo.ctl log=flamingo_yukle.log bad=flamingo_kalan.bad
echo "çıkış kodu: $?"
```

```komut ad="Neden iki satır eksik?"
cd /opt/oracle/oradata/takas
grep -A3 "^Record" flamingo_yukle.log
echo "--- yüklenmeyen satır sayısı:"
wc -l < flamingo_kalan.bad
```

Çıkış kodu 2, "bitti ama bazı satırlar kaldı" demek. Gece çalışan bir script bu kodu kontrol etmiyorsa eksik veriyi kimse fark etmez. Çok büyük yüklemelerde `direct=true` seçeneği SQL katmanını atlayıp veriyi doğrudan bloklara yazar ve kat kat hızlıdır. Karşılığında trigger'lar çalışmaz, foreign key ve `CHECK` kuralları da yükleme boyunca denetlenmez.

## Data Pump: Oracle'dan Oracle'a

CSV'ye yazınca veri tiplerini, constraint'leri, index'leri kaybedersin. Data Pump bunların hepsini kendi biçimindeki bir **dump** dosyasına koyar. `expdp` çıkarır, `impdp` alır. İşi sunucu yapar, dosya da sunucudaki klasöre yazılır.

```komut atla="^(Export|Version|Copyright|Connected|\*+|$)|STATISTICS"
cd /opt/oracle/oradata/takas
cat > teslim.par <<'SON'
directory=takas
dumpfile=teslim.dmp
logfile=teslim.log
reuse_dumpfiles=yes
flashback_time=systimestamp
tables=gonderi,hareket
query=gonderi:"WHERE durum = 'TESLIM'"
query=hareket:"WHERE gonderi_id IN (SELECT gonderi_id FROM gonderi WHERE durum = 'TESLIM')"
exclude=statistics
SON
expdp ogren/ogren@//localhost/FREEPDB1 parfile=teslim.par
```

Seçenekleri `teslim.par` gibi bir dosyaya yazmak seni tırnak işaretleriyle boğuşmaktan kurtarır. `flashback_time=systimestamp` satırına dikkat: bütün tablolar **aynı ana** göre okunur. Yazmazsan `gonderi` saat 10:00'daki, `hareket` 10:05'teki haliyle çıkabilir ve içeri alırken foreign key hatasıyla uğraşırsın.

Dosyanın içinde ne olduğunu, hiçbir şey yüklemeden görebilirsin:

```komut satir=30
cd /opt/oracle/oradata/takas
impdp ogren/ogren@//localhost/FREEPDB1 directory=takas dumpfile=teslim.dmp nologfile=yes sqlfile=teslim.sql > /dev/null 2>&1
grep -A7 'CREATE TABLE "OGREN"."HAREKET"' teslim.sql
echo "constraint komutu sayısı: $(grep -c 'ALTER TABLE' teslim.sql)"
```

Aynı tabloyu başka adla geri almak, yanlışlıkla silinen satırlara bakmanın kolay yoludur:

```komut atla="^(Import|Version|Copyright|Connected|\*+|$)"
impdp ogren/ogren@//localhost/FREEPDB1 directory=takas dumpfile=teslim.dmp nologfile=yes \
  tables=gonderi remap_table=gonderi:gonderi_teslim exclude=constraint,index,ref_constraint
```

```sql
SELECT durum, COUNT(*) AS adet FROM gonderi_teslim GROUP BY durum;
```

> [!dikkat] Bu bir yedek değildir
> Dump dosyası, alındığı anın fotoğrafıdır. Üstüne redo uygulanamaz, yani sonraki saatleri geri getiremez. Disk kazasına karşı [[53]]. bölümdeki RMAN gerekir. Dump dosyası şifresizdir de: içinde bütün müşterilerin varsa ona veritabanı kadar dikkat et.

> [!bilgi] exp ve imp
> Eski script'lerde `exp` ve `imp` görebilirsin. Data Pump'tan önceki araçlardır. 26ai'de `exp` artık desteklenmiyor. `imp` ise yalnızca o eski dosyaları okumak için duruyor. Yeni işte hep `expdp` ve `impdp`.

## Test ortamına kopya

Üretimdeki bir şemayı başka bir şemaya kopyalamak en sık istenen iştir. Yönetici boş bir kullanıcı açar, `remap_schema` tabloların sahibini değiştirir:

```sql oturum=yonetici
DROP USER IF EXISTS leylek_test CASCADE;

CREATE USER leylek_test IDENTIFIED BY test QUOTA UNLIMITED ON users;

GRANT CREATE SESSION TO leylek_test;

GRANT CREATE DATABASE LINK TO ogren;
```

```komut atla="^(Import|Export|Version|Copyright|Connected|Master|Dump file|  /opt|\*+|$)|Processing"
cd /opt/oracle/oradata/takas
expdp system/atlas@//localhost/FREEPDB1 directory=takas dumpfile=sema.dmp logfile=sema.log reuse_dumpfiles=yes \
  flashback_time=systimestamp tables=ogren.sube,ogren.calisan,ogren.musteri,ogren.gonderi exclude=statistics
impdp system/atlas@//localhost/FREEPDB1 directory=takas dumpfile=sema.dmp logfile=sema_al.log \
  remap_schema=ogren:leylek_test
```

Bütün şema için `tables=…` yerine `schemas=ogren` yazılır, prosedürler ve view'lar da gelir. Gerçek müşterilerin adını ve telefonunu test ortamına taşımak çoğu zaman yasaktır, onları maskelemeyi [[55]]. bölümde göreceğiz.

## İki veritabanı, tek sorgu: database link

Database link, başka bir veritabanına kayıtlı bir kapıdır. Bizim kutuda tek veritabanı var, o yüzden kapıyı yine kendimize, ama test kullanıcısına açıyoruz. Gerçek hayatta tek fark adrestir.

```sql
CREATE DATABASE LINK test_ortami
CONNECT TO leylek_test IDENTIFIED BY test
USING '//localhost:1521/FREEPDB1';

UPDATE gonderi@test_ortami SET ucret = ucret + 10 WHERE gonderi_id IN (1003, 1007);

COMMIT;
```

Tablo adının sonuna `@test_ortami` eklemek yetiyor. En güzel kullanımı karşılaştırmadır: iki ortam nerede ayrılmış?

```sql
SELECT g.gonderi_id, g.takip_no, g.ucret AS gercek, t.ucret AS test
FROM   gonderi g
JOIN   gonderi@test_ortami t ON t.gonderi_id = g.gonderi_id
WHERE  g.ucret <> t.ucret
ORDER  BY g.gonderi_id;
```

> [!is] Link'i ekranda kullanma
> Karşı taraf yavaşlarsa ya da kapanırsa senin sorgun da durur. Link üzerinden join yapan bir sorguda Oracle satırları iki taraf arasında taşımak zorundadır, milyonluk tabloda bu dakikalar sürer. Gece işleri, taşıma ve karşılaştırma için güzeldir, bir ekranın arkasına koymak için değil. Oraya karşı tablonun düzenli tazelenen bir kopyası, yani [[29]]. bölümdeki materialized view yakışır.

Bitince ortalığı toplayalım. Link üzerinden yapılan `SELECT` bile iki tarafta bir transaction başlatır. Bu yüzden önce `COMMIT`, sonra bağlantıyı kapatma, sonra silme:

```sql
COMMIT;

ALTER SESSION CLOSE DATABASE LINK test_ortami;

DROP DATABASE LINK test_ortami;
```

```sql oturum=yonetici
DROP USER leylek_test CASCADE;
```

## Alıştırmalar

Bu alıştırmalar `TAKAS` klasörünü kullanır. Bölümün başındaki iki adımı yaptıysan hazır.

```alistirma 54.1 Banka dosyasındaki temiz satırlar
soru:
Bankadan gelen `odev_54_banka.csv` dosyasını `odev_54_banka` external table'ı okuyor: `dekont`, `tutar`, `tarih`, hepsi metin. Tutarlar `1.250,50`, tarihler `26/03/2026` biçiminde. Yalnızca hem tutarı hem tarihi geçerli olan satırları getir: `dekont`, sayı olarak `tutar`, tarih olarak `tarih`.
ipucu: Çevirmeden önce çevrilebilir mi diye sor. Boş değer de çevrilebilir sayılır, onu ayrıca ele.
ipucu: `VALIDATE_CONVERSION(tutar AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1`, tarih için `VALIDATE_CONVERSION(tarih AS DATE, 'FXDD/MM/YYYY') = 1`
hazirlik:
DROP TABLE IF EXISTS odev_54_banka PURGE;
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'odev_54_banka.csv', 'w', 32767);
  UTL_FILE.PUT_LINE(f, 'dekont;tutar;tarih');
  UTL_FILE.PUT_LINE(f, 'B-01;1.250,50;24/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-02;95;25/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-03;iptal;25/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-04;310,00;2026-03-25');
  UTL_FILE.PUT_LINE(f, 'B-05;;26/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-06;1.480,75;26/03/2026');
  UTL_FILE.PUT_LINE(f, 'B-07;210;31/04/2026');
  UTL_FILE.PUT_LINE(f, 'B-08;400,00;');
  UTL_FILE.FCLOSE(f);
END;
/
CREATE TABLE odev_54_banka (dekont VARCHAR2(50), tutar VARCHAR2(50), tarih VARCHAR2(50))
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE CHARACTERSET AL32UTF8 SKIP 1 NOBADFILE NOLOGFILE
    FIELDS TERMINATED BY ';' MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('odev_54_banka.csv')
) REJECT LIMIT 0;
cozum:
SELECT dekont,
       TO_NUMBER(tutar, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS tutar,
       TO_DATE(tarih, 'DD/MM/YYYY') AS tarih
FROM   odev_54_banka
WHERE  tutar IS NOT NULL
AND    tarih IS NOT NULL
AND    VALIDATE_CONVERSION(tutar AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1
AND    VALIDATE_CONVERSION(tarih AS DATE, 'FXDD/MM/YYYY') = 1;
aciklama:
`TO_DATE` ayırıcılar konusunda hoşgörülüdür. Biçimin başına `FX` koyarsan metnin birebir uymasını ister, `2026-03-25` gibi bir değer kazayla geçemez.
yanlis: Boş tutarı temiz saymak
SELECT dekont, TO_NUMBER(tutar, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS tutar, TO_DATE(tarih, 'DD/MM/YYYY') AS tarih
FROM odev_54_banka
WHERE VALIDATE_CONVERSION(tutar AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1
AND VALIDATE_CONVERSION(tarih AS DATE, 'FXDD/MM/YYYY') = 1;
yanlis: Nokta ile virgülü ters çevirmek
SELECT dekont, TO_NUMBER(REPLACE(tutar, ',', '') DEFAULT NULL ON CONVERSION ERROR, '999999999D99', q'[NLS_NUMERIC_CHARACTERS='.,']') AS tutar, TO_DATE(tarih, 'DD/MM/YYYY') AS tarih
FROM odev_54_banka
WHERE tutar IS NOT NULL AND VALIDATE_CONVERSION(REPLACE(tutar, ',', '') AS NUMBER, '999999999D99', q'[NLS_NUMERIC_CHARACTERS='.,']') = 1
AND VALIDATE_CONVERSION(tarih AS DATE, 'FXDD/MM/YYYY') = 1;
yanlis: Boş tarihi temiz saymak
SELECT dekont, TO_NUMBER(tutar, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS tutar, TO_DATE(tarih, 'DD/MM/YYYY') AS tarih
FROM odev_54_banka
WHERE tutar IS NOT NULL
AND VALIDATE_CONVERSION(tutar AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1
AND VALIDATE_CONVERSION(tarih AS DATE, 'FXDD/MM/YYYY') = 1;
dogru: Önce çevirip sonra elemek
SELECT dekont, tutar, tarih FROM (
  SELECT dekont,
         TO_NUMBER(tutar DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS tutar,
         TO_DATE(tarih DEFAULT NULL ON CONVERSION ERROR, 'FXDD/MM/YYYY') AS tarih
  FROM   odev_54_banka)
WHERE tutar IS NOT NULL AND tarih IS NOT NULL;
```

```alistirma 54.2 Dosyanın tarifini sen yaz
soru:
Klasörde `odev_54_kur.txt` var. İlk satırı başlık, ayırıcı `|`, harfler UTF-8, satır sonu `NEWLINE`. Örnek satır: `USD|Amerikan Doları|41,20`. Onu okuyan `odev_54_kur` external table'ını oluştur: `kod VARCHAR2(3)`, `ad VARCHAR2(40)`, `deger VARCHAR2(20)`.
ipucu: `flamingo_dosya` tarifini kopyala. Değişecek yerler: sütunlar, harf kümesi, başlık satırı, ayırıcı ve dosya adı.
ipucu: `CHARACTERSET AL32UTF8`, `SKIP 1`, `FIELDS TERMINATED BY '|'`, `LOCATION ('odev_54_kur.txt')`
tur: NESNE
nesne: ODEV_54_KUR
hazirlik:
DROP TABLE IF EXISTS odev_54_kur PURGE;
DECLARE
  f UTL_FILE.FILE_TYPE;
BEGIN
  f := UTL_FILE.FOPEN('TAKAS', 'odev_54_kur.txt', 'w', 32767);
  UTL_FILE.PUT_LINE(f, 'kod|ad|deger');
  UTL_FILE.PUT_LINE(f, 'USD|Amerikan Doları|41,20');
  UTL_FILE.PUT_LINE(f, 'EUR|Avro|47,85');
  UTL_FILE.PUT_LINE(f, 'GBP|İngiliz Sterlini|55,10');
  UTL_FILE.FCLOSE(f);
END;
/
cozum:
CREATE TABLE odev_54_kur (
  kod   VARCHAR2(3),
  ad    VARCHAR2(40),
  deger VARCHAR2(20)
)
ORGANIZATION EXTERNAL (
  TYPE ORACLE_LOADER
  DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (
    RECORDS DELIMITED BY NEWLINE
    CHARACTERSET AL32UTF8
    SKIP 1
    FIELDS TERMINATED BY '|'
    MISSING FIELD VALUES ARE NULL
  )
  LOCATION ('odev_54_kur.txt')
)
REJECT LIMIT 0;
yanlis: Başlık satırını veri sanmak
CREATE TABLE odev_54_kur (kod VARCHAR2(3), ad VARCHAR2(40), deger VARCHAR2(20))
ORGANIZATION EXTERNAL (TYPE ORACLE_LOADER DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE CHARACTERSET AL32UTF8 FIELDS TERMINATED BY '|' MISSING FIELD VALUES ARE NULL)
  LOCATION ('odev_54_kur.txt')) REJECT LIMIT 0;
yanlis: Harfleri 1254 sanmak
CREATE TABLE odev_54_kur (kod VARCHAR2(3), ad VARCHAR2(40), deger VARCHAR2(20))
ORGANIZATION EXTERNAL (TYPE ORACLE_LOADER DEFAULT DIRECTORY takas
  ACCESS PARAMETERS (RECORDS DELIMITED BY NEWLINE CHARACTERSET TR8MSWIN1254 SKIP 1 FIELDS TERMINATED BY '|' MISSING FIELD VALUES ARE NULL)
  LOCATION ('odev_54_kur.txt')) REJECT LIMIT 0;
test:
esit('External table mı', say(q'[SELECT COUNT(*) FROM user_external_tables WHERE table_name = 'ODEV_54_KUR']'), 1);
esit('Doğru tarif edilen sütun', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'ODEV_54_KUR' AND data_type = 'VARCHAR2' AND (column_name, data_length) IN (('KOD', 3), ('AD', 40), ('DEGER', 20))]'), 3);
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_54_kur'), 3);
esit('Kuru doğru okunan satır', say(q'[SELECT COUNT(*) FROM odev_54_kur WHERE (kod, deger) IN (('USD', '41,20'), ('EUR', '47,85'), ('GBP', '55,10'))]'), 3);
esit('Türkçe harfler yerinde', say(q'[SELECT COUNT(*) FROM odev_54_kur WHERE ad IN ('Amerikan Doları', 'İngiliz Sterlini')]'), 2);
```

```alistirma 54.3 Tekrar gelen dosya
soru:
Bayi listesi her gece baştan sona yeniden geliyor. `odev_54_gelen` bu geceki dosya (metin olarak alınmış), `odev_54_bayi` ise gerçek tablo. Gelen satırları `kod`'a göre işle: varsa `unvan` ve `limit_tl` güncellensin, yoksa eklensin. `limit_tl` sayıya çevrilemiyorsa o satıra hiç dokunma. Gelen dosyada olmayan bayiler kalsın. İşin bitince `COMMIT` et.
ipucu: [[25]]. bölümdeki `MERGE`. Bozuk satırı `USING` içindeki sorguda ele.
ipucu: `USING (SELECT kod, unvan, TO_NUMBER(…) AS limit_tl FROM odev_54_gelen WHERE VALIDATE_CONVERSION(limit_tl AS NUMBER, …) = 1) g ON (b.kod = g.kod)`
tur: VERI
hazirlik:
DROP TABLE IF EXISTS odev_54_gelen PURGE;
DROP TABLE IF EXISTS odev_54_bayi PURGE;
CREATE TABLE odev_54_bayi (kod VARCHAR2(5) PRIMARY KEY, unvan VARCHAR2(40), limit_tl NUMBER);
CREATE TABLE odev_54_gelen (kod VARCHAR2(50), unvan VARCHAR2(100), limit_tl VARCHAR2(50));
INSERT INTO odev_54_bayi VALUES ('B1', 'Ada Kırtasiye', 5000), ('B2', 'Boran Market', 7500), ('B3', 'Ceviz Kitap', 3000);
INSERT INTO odev_54_gelen VALUES ('B1', 'Ada Kırtasiye Ltd.', '6.500'), ('B2', 'Boran Market AŞ', 'sorulacak'), ('B4', 'Defne Büfe', '2.250,50');
COMMIT;
cozum:
MERGE INTO odev_54_bayi b
USING (SELECT kod, unvan,
              TO_NUMBER(limit_tl, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS limit_tl
       FROM   odev_54_gelen
       WHERE  VALIDATE_CONVERSION(limit_tl AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1) g
ON    (b.kod = g.kod)
WHEN MATCHED THEN UPDATE SET b.unvan = g.unvan, b.limit_tl = g.limit_tl
WHEN NOT MATCHED THEN INSERT (kod, unvan, limit_tl) VALUES (g.kod, g.unvan, g.limit_tl);
COMMIT;
aciklama:
Aynı dosya iki kez yüklenirse ne olur? `MERGE` ile hiçbir şey, sonuç aynı kalır. Gece işlerinde bu özellik altın değerindedir: yarıda kalan işi düşünmeden yeniden çalıştırabilirsin.
yanlis: Bozuk limiti boşa çevirmek
MERGE INTO odev_54_bayi b
USING (SELECT kod, unvan, TO_NUMBER(limit_tl DEFAULT NULL ON CONVERSION ERROR, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS limit_tl FROM odev_54_gelen) g
ON (b.kod = g.kod)
WHEN MATCHED THEN UPDATE SET b.unvan = g.unvan, b.limit_tl = g.limit_tl
WHEN NOT MATCHED THEN INSERT (kod, unvan, limit_tl) VALUES (g.kod, g.unvan, g.limit_tl);
COMMIT;
yanlis: Tabloyu boşaltıp yeniden doldurmak
DELETE FROM odev_54_bayi;
INSERT INTO odev_54_bayi SELECT kod, unvan, TO_NUMBER(limit_tl, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') FROM odev_54_gelen WHERE VALIDATE_CONVERSION(limit_tl AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1;
COMMIT;
yanlis: Unvanı güncellemeyi unutmak
MERGE INTO odev_54_bayi b
USING (SELECT kod, unvan, TO_NUMBER(limit_tl, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') AS limit_tl FROM odev_54_gelen
       WHERE VALIDATE_CONVERSION(limit_tl AS NUMBER, '999G999G999D99', q'[NLS_NUMERIC_CHARACTERS=',.']') = 1) g
ON (b.kod = g.kod)
WHEN MATCHED THEN UPDATE SET b.limit_tl = g.limit_tl
WHEN NOT MATCHED THEN INSERT (kod, unvan, limit_tl) VALUES (g.kod, g.unvan, g.limit_tl);
COMMIT;
test:
esit('Bayi sayısı', say('SELECT COUNT(*) FROM odev_54_bayi'), 4);
esit('B1 yeni unvan', say(q'[SELECT COUNT(*) FROM odev_54_bayi WHERE kod = 'B1' AND unvan = 'Ada Kırtasiye Ltd.']'), 1);
esit('B1 yeni limit', say(q'[SELECT limit_tl FROM odev_54_bayi WHERE kod = 'B1']'), 6500);
esit('B2 olduğu gibi', say(q'[SELECT COUNT(*) FROM odev_54_bayi WHERE kod = 'B2' AND unvan = 'Boran Market' AND limit_tl = 7500]'), 1);
esit('B3 duruyor', say(q'[SELECT COUNT(*) FROM odev_54_bayi WHERE kod = 'B3']'), 1);
esit('B4 eklendi', say(q'[SELECT limit_tl FROM odev_54_bayi WHERE kod = 'B4']'), 2250.5);
```
