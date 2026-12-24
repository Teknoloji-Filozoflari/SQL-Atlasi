---
no: 53
ad: Yedek, geri dönüş ve flashback
kisim: 7
ozet: Yanlış UPDATE, silinen tablo, giden disk, batan sürüm. Dört ayrı kaza, dört ayrı çare. Dosyayı gerçekten silip geri getiriyoruz.
---
Cuma akşamı biri `WHERE` yazmayı unuttu ve bütün fiyatlar sıfır oldu. Ya da daha kötüsü: diskteki dosya gitti. "Yedek var mı?" sorusu iki ayrı sorudur aslında: ne kadar veri kaybederiz ve ne kadar sürede ayağa kalkarız? Bu bölümde her kazaya en küçük, en hızlı çareyi seçmeyi öğreniyoruz.

| Kaza | İlk bakılacak çare | Kesinti |
|---|---|---|
| Birkaç satır yanlış değişti | Flashback query ile eski hali oku, düzelt | Yok |
| Bütün tablo yanlış değişti | `FLASHBACK TABLE` | Yok denecek kadar |
| Tablo silindi | Çöp kutusundan geri al | Yok |
| Yeni sürüm her yeri bozdu | `FLASHBACK DATABASE` | Dakikalar |
| Dosya ya da disk gitti | RMAN ile geri yükle | Dakikalar ya da saatler |

## Geçmişe bakmak

[[26]]. bölümde Oracle'ın değişen satırın eski halini **undo**'da tuttuğunu görmüştük. Flashback query o eski hali sorgulamana izin verir. Önce bir tablo ve geri dönebileceğimiz bir **restore point**, yani yer imi:

```sql
CREATE TABLE fiyat_listesi ENABLE ROW MOVEMENT AS SELECT * FROM tarife;

BEGIN
  DBMS_SESSION.SLEEP(6);
END;
/

CREATE RESTORE POINT cuma_aksami;
```

> [!bilgi] Neden 6 saniye bekliyoruz?
> Flashback, tablonun tanımının değiştiği andan öncesine gidemez ve bu anı birkaç saniye hassasiyetle bilir. Tabloyu yeni oluşturduğumuz için ona biraz mesafe bırakıyoruz. Yıllardır duran bir tabloda böyle bir derdin olmaz.

Kaza:

```sql
UPDATE fiyat_listesi SET fiyat = 0;

DELETE FROM fiyat_listesi WHERE hizmet = 'AYNI_GUN';

COMMIT;
```

`COMMIT` edildi, `ROLLBACK` artık işe yaramaz. Ama on dakika öncesine bakabiliriz. Gerçek hayatta en çok şu kalıbı yazarsın:

```sql goster
SELECT * FROM fiyat_listesi AS OF TIMESTAMP SYSTIMESTAMP - INTERVAL '10' MINUTE;
```

Biz yer imini kullanacağız. Oracle her değişikliğe artan bir numara verir, adı **SCN**. Yer imi de aslında bir SCN'dir. Onu okuyan küçük bir function yazalım:

```plsql
CREATE OR REPLACE FUNCTION yer_imi (p_ad VARCHAR2) RETURN NUMBER IS
  v_scn NUMBER;
BEGIN
  SELECT scn INTO v_scn FROM v$restore_point WHERE name = UPPER(p_ad);
  RETURN v_scn;
END;
/
```

```sql ad="Şimdi ve cuma akşamı, yan yana"
SELECT eski.hizmet, eski.desi_alt, eski.fiyat AS eski_fiyat, yeni.fiyat AS yeni_fiyat
FROM   fiyat_listesi AS OF SCN yer_imi('cuma_aksami') eski
LEFT   JOIN fiyat_listesi yeni ON yeni.hizmet = eski.hizmet AND yeni.desi_alt = eski.desi_alt
ORDER  BY eski.hizmet, eski.desi_alt;
```

Eski hal sıradan bir tablo gibi davranıyor: join edilir, `MERGE` ile geri yazılır, başka tabloya kopyalanır.

Kimin ne zaman ne yaptığını `VERSIONS BETWEEN` gösterir. `I`, `U`, `D` harfleri ekleme, değiştirme ve silmedir:

```sql
SELECT versions_operation AS islem, hizmet, desi_alt, fiyat
FROM   fiyat_listesi VERSIONS BETWEEN SCN yer_imi('cuma_aksami') AND MAXVALUE
WHERE  hizmet = 'AYNI_GUN'
ORDER  BY desi_alt, versions_startscn NULLS FIRST;
```

## Tabloyu geri sarmak

Zarar tablonun tamamındaysa tek tek düzeltmeye gerek yok:

```sql
FLASHBACK TABLE fiyat_listesi TO RESTORE POINT cuma_aksami;

SELECT COUNT(*) AS satir, SUM(fiyat) AS toplam FROM fiyat_listesi;
```

Bunun için tabloda `ENABLE ROW MOVEMENT` açık olmalı. Yer imi yerine `TO TIMESTAMP ...` da yazılır.

> [!bilgi] Lisansına bak
> `FLASHBACK TABLE` ile tabloyu geri sarmak ve birazdan göreceğin `FLASHBACK DATABASE` yalnızca Enterprise Edition'da vardır. Standard Edition'da elinde yukarıdaki `AS OF` sorgusu ve RMAN kalır.

> [!dikkat] Undo sonsuz değildir
> Eski haller bir süre sonra üzerine yazılır. `UNDO_RETENTION` varsayılanı 15 dakikadır, boş yer varsa daha uzun tutar. Kaza fark edildiği an **önce eski hali kenara al**: `CREATE TABLE kurtar AS SELECT * FROM t AS OF ...`. Nedenini sonra araştırırsın.

```tahmin
Yanlışlıkla `UPDATE` değil `TRUNCATE TABLE fiyat_listesi` çalıştı. `FLASHBACK TABLE ... TO RESTORE POINT` kurtarır mı?
- Evet, undo her şeyi tutar.
* Hayır. `TRUNCATE` satırların eski halini undo'ya yazmaz.
- Evet, ama yalnızca çöp kutusu açıksa.
> `TRUNCATE` bir DDL'dir, satırlara tek tek bakmadan su izini başa çeker. Bu kazanın çaresi aşağıdaki `FLASHBACK DATABASE` ya da yedektir. `TRUNCATE` yetkisini bu yüzden az kişiye ver.
```

## Silinen tablo

`DROP TABLE` tabloyu çöp kutusuna atar, oradan alınır:

```sql
ALTER TABLE fiyat_listesi ADD CONSTRAINT fiyat_listesi_pk PRIMARY KEY (hizmet, desi_alt);

DROP TABLE fiyat_listesi;

FLASHBACK TABLE fiyat_listesi TO BEFORE DROP;

SELECT constraint_name, constraint_type, index_name
FROM   user_constraints
WHERE  table_name = 'FIYAT_LISTESI' AND constraint_type = 'P';
```

Tablo döndü ama primary key çöp kutusundaki garip adıyla kaldı. Foreign key'ler hiç dönmez, onları yeniden yazman gerekir. Adı düzeltelim ve ortalığı toplayalım:

```plsql
DECLARE
  v_ad user_constraints.constraint_name%TYPE;
BEGIN
  SELECT constraint_name INTO v_ad
  FROM   user_constraints
  WHERE  table_name = 'FIYAT_LISTESI' AND constraint_type = 'P';
  EXECUTE IMMEDIATE 'ALTER TABLE fiyat_listesi RENAME CONSTRAINT "' || v_ad || '" TO fiyat_listesi_pk';
END;
/

DROP RESTORE POINT cuma_aksami;
```

## Tam kurulum gerekiyor

Buradan sonrası dosyalarla ilgili ve `rman` programını ister. Şu ana kadar kullandığın hafif kurulumda o yok. Depodaki `docker-compose.yml` içinde ikinci, tam bir kurulum hazır bekliyor:

```metin
docker compose --profile tam up -d tam
docker exec -it sql-atlasi-tam bash
```

Diskte 12 GB yer ister ve ilk kurulumundan ayrı durur, yani burada her şeyi rahatça bozabilirsin. İşin bitince `docker compose --profile tam rm -sfv tam` siler. Oracle'ı Windows'a doğrudan kurduysan `rman` sende zaten var, komutların karşılığı [[0]]. bölümde. Ama aşağıdakileri işe yarar verinin olduğu bir veritabanında deneme.

> [!is] Yedek almasan da bu bölümü oku
> Yedeği muhtemelen DBA ekibi alıyor. Ama "dün 14.30'a dönebilir miyiz?" sorusunun cevabını bilen geliştirici, sürüm planını da kaza anını da başka türlü yönetir.

## Yedeğin iki parçası

```cizim Yedek tek başına yetmez
boyut: 900 215
kutu: tam 20 40 200 k1 | Yedek, 03:00 | dosyaların kopyası
kutu: redo 300 40 270 k2 | Archivelog | 03:00'ten sonraki her değişiklik
kutu: disk 670 40 210 k3 | 14:30 disk gitti | dosya yok
kutu: son 300 145 270 g3 | Kayıpsız geri dönüş | RESTORE, sonra RECOVER
ok: tam redo
ok: redo disk
ok: tam son
ok: redo son
```

[[50]]. bölümden hatırla: her değişiklik önce redo log'a yazılır. Redo dosyaları dönüp dolaşıp yeniden kullanılır. Veritabanı **archivelog** modundaysa dolan her redo dosyasının bir kopyası saklanır. Yedek dün geceki hali verir, archivelog'lar üstünü bugüne kadar tamamlar.

Archivelog kapalıysa yalnızca dün geceye dönebilirsin. Açmak kısa bir kesinti ister:

```komut kutu=tam satir=30 atla="^\s*$|bytes$" ad="Yedek klasörünü göster, archivelog ve flashback'i aç"
mkdir -p /opt/oracle/oradata/yedek
sqlplus -s / as sysdba <<'SON'
ALTER SYSTEM SET db_recovery_file_dest_size = 5G;
ALTER SYSTEM SET db_recovery_file_dest = '/opt/oracle/oradata/yedek';
SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE FLASHBACK ON;
ALTER DATABASE OPEN;
SELECT log_mode, flashback_on FROM v$database;
SON
```

Şimdi yedek:

```komut kutu=tam atla="^\s*$|^Recovery Manager|^Version|^Copyright|^RMAN> *$|^using|^allocated|SID=|input datafile|specifying|piece|elapsed|starting comp|^Starting Control|^Finished Control"
rman target / <<'SON'
BACKUP AS COMPRESSED BACKUPSET PLUGGABLE DATABASE freepdb1;
SON
```

## Diski kaybetmek

Yedekten **sonra** bir değişiklik yapıp dosyayı gerçekten siliyoruz:

```komut kutu=tam atla="^\s*$"
sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<'SON'
UPDATE sube SET bolge = 'Yedekten sonra' WHERE sube_id = 1;
COMMIT;
SON
rm /opt/oracle/oradata/FREE/FREEPDB1/users01.dbf
```

Bir süre her şey normal görünür, çünkü bloklar bellekte. Oracle dosyaya yazmak istediği anda fark eder ve pluggable database'i kapatır:

```komut kutu=tam hata atla="^\s*$|Help:|SP2|Usage|where <|<proxy>|^ALTER SYSTEM|^\*"
sqlplus -s / as sysdba <<'SON'
ALTER SESSION SET CONTAINER = freepdb1;
ALTER SYSTEM CHECKPOINT;
SON
sleep 5
sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<'SON'
SELECT COUNT(*) FROM gonderi;
SON
```

Geri dönüş iki komut. `RESTORE` dosyayı yedekten koyar, `RECOVER` redo'daki değişiklikleri üstüne işler:

```komut kutu=tam atla="^\s*$|^Recovery Manager|^Version|^Copyright|^RMAN> *$|^using|^allocated|SID=|specifying|piece|reading"
rman target / <<'SON'
RESTORE TABLESPACE freepdb1:users;
RECOVER TABLESPACE freepdb1:users;
ALTER PLUGGABLE DATABASE freepdb1 OPEN;
SON
```

```komut kutu=tam atla="^\s*$|^-" ad="Yedekten sonra yazdığımız satır duruyor mu?"
sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<'SON'
COLUMN bolge FORMAT A30
SELECT sube_id, bolge FROM sube WHERE sube_id = 1;
SON
```

Yedekte olmayan değişiklik de geri geldi. Archivelog modunun anlamı budur.

## Sürüm öncesi emniyet

Cumartesi gecesi büyük bir sürüm çıkıyor: onlarca script, geri alması zor. Başlamadan garantili bir yer imi koyarsan bütün veritabanını o ana sarabilirsin:

```komut kutu=tam atla="^\s*$"
sqlplus -s / as sysdba <<'SON'
ALTER SESSION SET CONTAINER = freepdb1;
CREATE RESTORE POINT surum_oncesi GUARANTEE FLASHBACK DATABASE;
SON
sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<'SON'
DROP TABLE hareket PURGE;
TRUNCATE TABLE sikayet;
SON
```

`PURGE` ve `TRUNCATE`: ikisi de undo'dan dönmez. Yine de:

```komut kutu=tam satir=30 atla="^\s*$"
sqlplus -s / as sysdba <<'SON'
ALTER PLUGGABLE DATABASE freepdb1 CLOSE IMMEDIATE;
FLASHBACK PLUGGABLE DATABASE freepdb1 TO RESTORE POINT surum_oncesi;
ALTER PLUGGABLE DATABASE freepdb1 OPEN RESETLOGS;
ALTER SESSION SET CONTAINER = freepdb1;
DROP RESTORE POINT surum_oncesi;
SON
sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<'SON'
SELECT (SELECT COUNT(*) FROM hareket) AS hareket, (SELECT COUNT(*) FROM sikayet) AS sikayet FROM dual;
SON
```

> [!dikkat] Yer imini silmeyi unutma
> Garantili yer imi durdukça Oracle o ana dönebilmek için log biriktirir, yedek alanı dolar ve veritabanı durur. Sürüm onaylanınca `DROP RESTORE POINT`.

## Yedeğin yedek olduğunu kanıtlamak

Hiç denenmemiş yedek, yedek değil umuttur. RMAN dosyaları gerçekten yazmadan geri yüklemeyi prova edebilir:

```komut kutu=tam atla="^\s*$|^Recovery Manager|^Version|^Copyright|^RMAN> *$|^using|^allocated|SID=|specifying|piece|reading"
rman target / <<'SON'
RESTORE PLUGGABLE DATABASE freepdb1 VALIDATE;
LIST BACKUP SUMMARY;
SON
```

Yedek konuşulurken duyacağın üç kavram:

- **RPO:** en fazla ne kadar veri kaybını göze alıyoruz? Archivelog 15 dakikada bir başka yere kopyalanıyorsa cevap 15 dakikadır.
- **RTO:** ne kadar sürede ayağa kalkmalıyız? 10 TB'lık yedek 6 saatte geri yükleniyorsa "yarım saatte açılırız" denemez.
- **Artımlı yedek:** pazar gecesi tam (`INCREMENTAL LEVEL 0`), diğer geceler yalnızca değişen bloklar (`LEVEL 1`).

> [!is] Data Pump yedeğin yerini tutmaz
> [[54]]. bölümdeki `expdp` bir **kopya** çıkarır. O kopyaya redo uygulanamaz, yani yalnızca alındığı ana dönebilirsin. Tek tabloyu kurtarmak ya da veri taşımak için güzeldir, disk kazasının cevabı değildir. Yedeği aynı diskte, aynı binada tutmak da öyle.

## Alıştırmalar

```alistirma 53.1 Kim zam almış?
soru:
`odev_53_tarife` tablosundaki fiyatlar az önce değişti. `ODEV_53_ONCE` yer imindeki hali ile şimdiki hali karşılaştır. Yalnızca fiyatı değişen satırlar için `hizmet`, `desi_alt`, `eski`, `yeni` getir, `hizmet` ve `desi_alt` sırasında. Yer iminin SCN'ini `odev_53_scn` function'ı verir.
ipucu: Aynı tabloyu iki kez yaz: biri şimdiki, öteki eski hali. İkisini anahtarla bağla, fiyatı farklı olanları bırak.
ipucu: Eski hali: `odev_53_tarife AS OF SCN odev_53_scn e`. Anahtar `hizmet` ve `desi_alt` birlikte.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_53_tarife PURGE;
CREATE TABLE odev_53_tarife AS SELECT * FROM tarife;
BEGIN
  DBMS_SESSION.SLEEP(6);
  FOR r IN (SELECT name FROM v$restore_point WHERE name = 'ODEV_53_ONCE') LOOP
    EXECUTE IMMEDIATE 'DROP RESTORE POINT odev_53_once';
  END LOOP;
END;
/
CREATE RESTORE POINT odev_53_once;
CREATE OR REPLACE FUNCTION odev_53_scn RETURN NUMBER IS
  v_scn NUMBER;
BEGIN
  SELECT scn INTO v_scn FROM v$restore_point WHERE name = 'ODEV_53_ONCE';
  RETURN v_scn;
END;
/
UPDATE odev_53_tarife SET fiyat = fiyat * 1.1 WHERE desi_alt >= 16;
COMMIT;
UPDATE odev_53_tarife SET fiyat = fiyat;
COMMIT;
cozum:
SELECT e.hizmet, e.desi_alt, e.fiyat AS eski, y.fiyat AS yeni
FROM   odev_53_tarife AS OF SCN odev_53_scn e
JOIN   odev_53_tarife y ON y.hizmet = e.hizmet AND y.desi_alt = e.desi_alt
WHERE  y.fiyat <> e.fiyat
ORDER  BY e.hizmet, e.desi_alt;
aciklama:
`ORA-01555` ya da `ORA-08180` görürsen aradan çok zaman geçmiş, undo silinmiştir. Hazırlık kodunu yeniden çalıştır.
ek:
UPDATE odev_53_tarife SET fiyat = fiyat + 5 WHERE hizmet = 'STANDART' AND desi_alt = 0;
UPDATE odev_53_tarife SET fiyat = fiyat - 20 WHERE hizmet = 'HIZLI' AND desi_alt = 0;
yanlis: Değişmeyenler de gelmiş
SELECT e.hizmet, e.desi_alt, e.fiyat AS eski, y.fiyat AS yeni
FROM odev_53_tarife AS OF SCN odev_53_scn e JOIN odev_53_tarife y ON y.hizmet = e.hizmet AND y.desi_alt = e.desi_alt
ORDER BY e.hizmet, e.desi_alt;
yanlis: Eski ile yeni yer değiştirmiş
SELECT e.hizmet, e.desi_alt, y.fiyat AS eski, e.fiyat AS yeni
FROM odev_53_tarife AS OF SCN odev_53_scn e JOIN odev_53_tarife y ON y.hizmet = e.hizmet AND y.desi_alt = e.desi_alt
WHERE y.fiyat <> e.fiyat ORDER BY e.hizmet, e.desi_alt;
yanlis: Yalnızca artanlara bakmak
SELECT e.hizmet, e.desi_alt, e.fiyat AS eski, y.fiyat AS yeni
FROM odev_53_tarife AS OF SCN odev_53_scn e JOIN odev_53_tarife y ON y.hizmet = e.hizmet AND y.desi_alt = e.desi_alt
WHERE y.fiyat > e.fiyat ORDER BY e.hizmet, e.desi_alt;
```

```alistirma 53.2 Kazayı düzelt, sonrasını koru
soru:
`odev_53_sube` tablosunda sırayla şunlar oldu: `ODEV_53_KAZA_ONCESI` yer imi kondu, biri yanlışlıkla bütün şubelerin `bolge` bilgisini `Ege` yaptı, sonra 11 numaralı **yeni şube** doğru bilgilerle eklendi. Eski şubelerin bölgesini geri getir, yeni şubeye dokunma. SCN'i `odev_53_kaza` function'ı verir. İşin bitince `COMMIT` et.
ipucu: `FLASHBACK TABLE` yeni şubeyi de siler. Eski hali bir sorgu gibi okuyup yalnızca bozulan satırları düzelt.
ipucu: `MERGE INTO odev_53_sube … USING (SELECT … FROM odev_53_sube AS OF SCN odev_53_kaza) …`, yalnızca `WHEN MATCHED`
tur: VERI
hazirlik:
DROP TABLE IF EXISTS odev_53_sube PURGE;
CREATE TABLE odev_53_sube (sube_id NUMBER, ad VARCHAR2(40), bolge VARCHAR2(20)) ENABLE ROW MOVEMENT;
INSERT INTO odev_53_sube SELECT sube_id, ad, bolge FROM sube;
COMMIT;
BEGIN
  DBMS_SESSION.SLEEP(6);
  FOR r IN (SELECT name FROM v$restore_point WHERE name = 'ODEV_53_KAZA_ONCESI') LOOP
    EXECUTE IMMEDIATE 'DROP RESTORE POINT odev_53_kaza_oncesi';
  END LOOP;
END;
/
CREATE RESTORE POINT odev_53_kaza_oncesi;
CREATE OR REPLACE FUNCTION odev_53_kaza RETURN NUMBER IS
  v_scn NUMBER;
BEGIN
  SELECT scn INTO v_scn FROM v$restore_point WHERE name = 'ODEV_53_KAZA_ONCESI';
  RETURN v_scn;
END;
/
UPDATE odev_53_sube SET bolge = 'Ege';
COMMIT;
INSERT INTO odev_53_sube VALUES (11, 'Serdivan', 'Marmara');
COMMIT;
cozum:
MERGE INTO odev_53_sube s
USING (SELECT sube_id, bolge FROM odev_53_sube AS OF SCN odev_53_kaza) e
ON    (s.sube_id = e.sube_id)
WHEN MATCHED THEN UPDATE SET s.bolge = e.bolge;
COMMIT;
yanlis: Bütün tabloyu geri sarmak
FLASHBACK TABLE odev_53_sube TO RESTORE POINT odev_53_kaza_oncesi;
yanlis: Alt sorgu yeni şubeyi boşaltmış
UPDATE odev_53_sube s SET bolge = (SELECT e.bolge FROM odev_53_sube AS OF SCN odev_53_kaza e WHERE e.sube_id = s.sube_id);
COMMIT;
test:
esit('Şube sayısı', say('SELECT COUNT(*) FROM odev_53_sube'), 11);
esit('Bölgesi doğru eski şube', say('SELECT COUNT(*) FROM odev_53_sube o JOIN sube s ON s.sube_id = o.sube_id AND s.bolge = o.bolge'), 10);
esit('Yeni şubenin bölgesi', say(q'[SELECT COUNT(*) FROM odev_53_sube WHERE sube_id = 11 AND bolge = 'Marmara']'), 1);
dogru: WHERE EXISTS'li UPDATE
UPDATE odev_53_sube s
SET    bolge = (SELECT e.bolge FROM odev_53_sube AS OF SCN odev_53_kaza e WHERE e.sube_id = s.sube_id)
WHERE  EXISTS (SELECT 1 FROM odev_53_sube AS OF SCN odev_53_kaza e WHERE e.sube_id = s.sube_id);
COMMIT;
```

```alistirma 53.3 Hangi yedekler lazım?
soru:
`odev_53_yedek (yedek_no, tur, bitis)` tablosunda `TAM` ve `ARTIMLI` yedekler var. 26 Mart 2026 saat 14.30'a dönmek için gereken yedekleri sırayla getir: o andan önce biten **son** tam yedek ve ondan sonra, yine 14.30'dan önce biten bütün artımlılar. Sütunlar: `yedek_no`, `tur`, `bitis`.
ipucu: Önce hedeften önce biten son tam yedeği bul. Sonra o yedekle hedef arasında kalanları al.
ipucu: Alt sorgu: `SELECT MAX(bitis) … WHERE tur = 'TAM' AND bitis <= …`. Dışarıda `bitis` hem bundan büyük ya da eşit, hem hedeften küçük ya da eşit.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_53_yedek PURGE;
CREATE TABLE odev_53_yedek (yedek_no NUMBER, tur VARCHAR2(10), bitis DATE);
INSERT INTO odev_53_yedek VALUES
  (1, 'TAM',     TO_DATE('2026-03-15 03:40', 'YYYY-MM-DD HH24:MI')),
  (2, 'ARTIMLI', TO_DATE('2026-03-16 03:10', 'YYYY-MM-DD HH24:MI')),
  (3, 'TAM',     TO_DATE('2026-03-22 03:45', 'YYYY-MM-DD HH24:MI')),
  (4, 'ARTIMLI', TO_DATE('2026-03-23 03:12', 'YYYY-MM-DD HH24:MI')),
  (5, 'ARTIMLI', TO_DATE('2026-03-24 03:09', 'YYYY-MM-DD HH24:MI')),
  (6, 'ARTIMLI', TO_DATE('2026-03-25 03:15', 'YYYY-MM-DD HH24:MI')),
  (7, 'ARTIMLI', TO_DATE('2026-03-26 03:11', 'YYYY-MM-DD HH24:MI')),
  (8, 'ARTIMLI', TO_DATE('2026-03-27 03:14', 'YYYY-MM-DD HH24:MI')),
  (9, 'TAM',     TO_DATE('2026-03-29 03:50', 'YYYY-MM-DD HH24:MI'));
COMMIT;
cozum:
SELECT yedek_no, tur, bitis
FROM   odev_53_yedek
WHERE  bitis <= TO_DATE('2026-03-26 14:30', 'YYYY-MM-DD HH24:MI')
AND    bitis >= (SELECT MAX(bitis) FROM odev_53_yedek
                 WHERE  tur = 'TAM' AND bitis <= TO_DATE('2026-03-26 14:30', 'YYYY-MM-DD HH24:MI'))
ORDER  BY bitis;
aciklama:
Son artımlıdan (03.11) 14.30'a kadarki kısım ise archivelog'lardan gelir. RMAN bu seçimi kendisi yapar, sen yalnızca hedefi söylersin: `SET UNTIL TIME`.
ek:
INSERT INTO odev_53_yedek VALUES (11, 'ARTIMLI', TO_DATE('2026-03-26 14:29', 'YYYY-MM-DD HH24:MI'));
INSERT INTO odev_53_yedek VALUES (12, 'ARTIMLI', TO_DATE('2026-03-22 03:44', 'YYYY-MM-DD HH24:MI'));
INSERT INTO odev_53_yedek VALUES (13, 'ARTIMLI', TO_DATE('2026-03-26 14:31', 'YYYY-MM-DD HH24:MI'));
yanlis: Tam yedeği hedeften sonra aramak
SELECT yedek_no, tur, bitis FROM odev_53_yedek
WHERE bitis >= (SELECT MAX(bitis) FROM odev_53_yedek WHERE tur = 'TAM') ORDER BY bitis;
yanlis: Hedeften sonraki artımlı da gelmiş
SELECT yedek_no, tur, bitis FROM odev_53_yedek
WHERE bitis BETWEEN DATE '2026-03-22' AND DATE '2026-03-28' ORDER BY bitis;
```
