---
no: 50
ad: Oracle'ın içi: bellek, süreçler ve dosyalar
kisim: 7
ozet: Bir SELECT ve bir COMMIT gönderdiğinde içeride kimler çalışıyor? Kapağı açıyoruz, sonra bilerek fişi çekiyoruz.
---
Buraya kadar Oracle'a cümle gönderdin, cevap aldın. Yönetim tarafına geçmeden önce içeride kimlerin çalıştığını görmek gerek. Hata mesajlarının, bekleme adlarının ve yedekleme kurallarının çoğu bu resimden çıkar.

## İki parça: instance ve veritabanı

**Veritabanı** diskteki dosyalardır, bilgisayar kapansa da durur. **Instance** ise o dosyaları açıp kullanan bellek ve süreçlerdir, kapanınca yok olur. Konuşurken ikisine de "veritabanı" denir ama hata ayıklarken ayırmak işe yarar.

```cizim Çalışan bir Oracle
boyut: 940 520
kap: 20 20 900 330 | Instance: bellek ve süreçler
kutu: sunucu 45 100 180 k1 | Sunucu süreci | senin bağlantın | PGA: sıralama yeri
kutu: shared 270 70 190 g3 | Shared pool | cümleler ve planlar
kutu: cache 270 160 190 g1 | Buffer cache | tablo ve index blokları
kutu: rlb 270 250 190 g2 | Redo buffer | değişiklik kayıtları
kutu: dbw 510 160 200 k2 | DBWn | blokları yazar, acele etmez
kutu: lgwr 725 250 180 k3 | LGWR | COMMIT'te hemen yazar
kap: 20 385 900 115 | Veritabanı: dosyalar
kutu: ctl 45 425 200 bos | Control file | hangi dosya nerede
kutu: dat 510 425 200 g1 | Datafile | tablolar ve index'ler
kutu: red 725 425 180 g2 | Redo log | son değişiklikler
ok: sunucu shared cift
ok: sunucu cache cift
ok: sunucu rlb
ok: cache dbw
ok: rlb lgwr
ok: dbw dat
ok: lgwr red
```

Belleğin ortak kısmına **SGA**, her bağlantının kendi köşesine **PGA** denir. Kendi sunucunda ne kadar yer tuttuklarına bak:

```sql
SELECT name, ROUND(bytes / 1048576) AS mb
FROM   v$sgainfo
WHERE  name IN ('Buffer Cache Size', 'Shared Pool Size', 'Redo Buffers', 'Maximum SGA Size');
```

Arka planda onlarca süreç var. Adını en çok duyacakların bunlar:

| Süreç | Görevi | Adını ne zaman duyarsın? |
|---|---|---|
| **LGWR** | Redo kayıtlarını `COMMIT` anında diske yazar | `log file sync` beklemesi |
| **DBWn** | Bellekte değişen blokları datafile'a yazar | `free buffer waits`, disk yavaşlığı |
| **CKPT** | "Şu ana kadarki her şey dosyada" işaretini koyar | Açılışta kurtarma süresi |
| **SMON** | Çökme sonrası kurtarmayı yapar | Beklenmedik kapanmadan sonra |
| **PMON** | Kopan bağlantıların kilidini ve belleğini temizler | Program çöktüğünde |
| **CJQ0** | Zamanı gelen `DBMS_SCHEDULER` işlerini başlatır | İş çalışmadığında |

```sql
SELECT name, description
FROM   v$bgprocess
WHERE  name IN ('LGWR', 'DBW0', 'CKPT', 'SMON', 'PMON', 'CJQ0')
AND    paddr <> HEXTORAW('00');
```

## Bir kabuk, içinde veritabanları

Yeni sürümlerde Oracle kutu içinde kutudur. Dıştaki **CDB** ortak malzemeyi taşır, içindeki her **PDB** ayrı bir veritabanı gibi davranır: kendi kullanıcıları, kendi tabloları vardır.

```cizim Senin veritabanın nerede?
boyut: 900 210
kap: 20 20 860 170 | CDB: FREE
kutu: root 50 75 230 bos | CDB$ROOT | Oracle'ın kendi nesneleri
kutu: seed 330 75 230 bos | PDB$SEED | yeni PDB için kalıp
kutu: pdb 610 75 230 k1 | FREEPDB1 | ogren ve bütün tabloların
```

```sql
SELECT SYS_CONTEXT('USERENV', 'CDB_NAME')     AS cdb,
       SYS_CONTEXT('USERENV', 'CON_NAME')     AS pdb,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME') AS servis,
       USER                                   AS kullanici
FROM   dual;
```

> [!bilgi] İş yerindeki eski sürüm
> PDB'ler 12c ile geldi. 11g'de tek parça vardır. 12c'den 19c'ye kadar iki biçim de görülür, 21c'den itibaren yalnızca bu yapı kaldı. Bağlanırken SID değil **servis adı** kullanman bu yüzden önemli: servis adı seni doğru PDB'ye götürür.

## Bir SELECT'in yolculuğu

1. Sunucu süreci cümleyi **shared pool**'da arar. Varsa planı hazırdır, yoksa hazırlanır.
2. Gereken blokları **buffer cache**'te arar.
3. Bellekte yoksa datafile'dan okuyup oraya koyar. Bir dahaki sefere hazırdır.

Üçüncü adımı görmek için önce belleği boşaltalım. Bunu yalnızca kendi öğrenme veritabanında yap, çünkü herkesin bloklarını atar:

```sql oturum=yonetici
ALTER SYSTEM FLUSH BUFFER_CACHE;
```

```plsql ad="Aynı sorgu iki kez"
DECLARE
  v_toplam NUMBER;
  v_disk   NUMBER;
  v_bellek NUMBER;

  FUNCTION olcum (p_ad VARCHAR2) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT s.value INTO v
    FROM   v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#
    WHERE  n.name = p_ad;
    RETURN v;
  END;
BEGIN
  FOR tur IN 1 .. 2 LOOP
    v_disk   := olcum('physical reads');
    v_bellek := olcum('session logical reads');
    SELECT SUM(ucret) INTO v_toplam FROM gonderi;
    DBMS_OUTPUT.PUT_LINE(tur || '. okuma: ' || (olcum('session logical reads') - v_bellek) || ' blok gerekti, '
                         || (olcum('physical reads') - v_disk) || ' tanesi diskten geldi');
  END LOOP;
END;
/
```

"İkinci çalıştırışta hızlandı" cümlesinin sebebi budur. Bir düzeltmeyi ölçerken sorguyu iki kez çalıştırıp ikincisine bakman da bu yüzden.

## Bir COMMIT'in yolculuğu

Burası çoğu kişiyi şaşırtır: `COMMIT` dediğinde değişen satır tablonun dosyasına **yazılmaz**. Dosyaya yazılan, "şu blokta şunu değiştirdim" diyen kısa redo kaydıdır. O kayıt diske indiği an iş garantiye alınmış olur. Asıl blok bellekte bekler, DBWn sonra yazar.

Bellekte değişmiş ama dosyaya inmemiş bloğa **kirli** (dirty) blok denir. Sayalım:

```sql
DROP TABLE IF EXISTS kirli_deneme PURGE;

CREATE TABLE kirli_deneme AS
SELECT level AS no, RPAD('x', 200) AS dolgu FROM dual CONNECT BY level <= 5000;

UPDATE kirli_deneme SET no = no + 1;

COMMIT;

SELECT COUNT(*) AS kirli_blok
FROM   v$bh
WHERE  objd  = (SELECT data_object_id FROM user_objects WHERE object_name = 'KIRLI_DENEME')
AND    dirty = 'Y';
```

`COMMIT` bitti, bloklar hâlâ bellekte. Şimdi bütün kirli blokları yazdıralım ve yeniden sayalım:

```sql oturum=yonetici
ALTER SYSTEM CHECKPOINT;
```

```sql
SELECT COUNT(*) AS kirli_blok
FROM   v$bh
WHERE  objd  = (SELECT data_object_id FROM user_objects WHERE object_name = 'KIRLI_DENEME')
AND    dirty = 'Y';

DROP TABLE kirli_deneme PURGE;
```

```tahmin
`COMMIT` ettin, ekranda "tamam" yazdı. Yarım saniye sonra elektrik gitti. Blok datafile'a daha yazılmamıştı. Satırın ne olur?
- Kaybolur, çünkü tablo dosyasında yok.
- Yedekten dönmek gerekir.
* Durur, çünkü redo kaydı diskteydi.
> Açılışta SMON redo log'u okur, dosyaya inmemiş değişiklikleri yeniden uygular, `COMMIT` edilmemiş olanları da geri alır. Buna **crash recovery** denir ve kendiliğinden olur.
```

## Fişi çekelim

Söz yerine deney. Birinci satırı `COMMIT` ediyoruz, ikincisini etmeden bırakıyoruz ve veritabanını `SHUTDOWN ABORT` ile, yani fişini çeker gibi kapatıyoruz.

Aşağıdaki `sqlplus` ve `lsnrctl` ile başlayan komutlar DBeaver'da değil, Oracle'ın çalıştığı bilgisayarın komut satırında çalışır. Docker'da oraya `docker exec -it sql-atlasi bash` ile girersin. Docker kullanmıyorsan karşılığı [[0]]. bölümde.

> [!dikkat] Yalnızca kendi bilgisayarında
> Bu bölümdeki kapatma komutları sunucudaki **herkesi** düşürür. İş yerindeki hiçbir veritabanında deneme.

```komut yeniden ad="Yaz, fişi çek, yeniden aç, bak"
(cat <<SQL
DROP TABLE IF EXISTS elektrik PURGE;
CREATE TABLE elektrik (mesaj VARCHAR2(40));
INSERT INTO elektrik VALUES ('commit edildi');
COMMIT;
INSERT INTO elektrik VALUES ('commit edilmedi');
SQL
sleep 10) | sqlplus -s ogren/ogren@//localhost/FREEPDB1 > /dev/null 2>&1 &
sleep 4

sqlplus -s / as sysdba <<SQL
SHUTDOWN ABORT
STARTUP
SQL

sqlplus -s ogren/ogren@//localhost/FREEPDB1 <<SQL
SELECT * FROM elektrik;
DROP TABLE elektrik PURGE;
SQL
```

`COMMIT` edilen satır duruyor, edilmeyenden iz yok. Bir veritabanına güvenmenin bütün sebebi bu iki satırlık sonuçtur.

## Açılış ve kapanış

Oracle üç basamakta açılır. Yönetici bazı işleri (yedekten dönmek gibi) ara basamakta durup yapar.

| Basamak | Ne açıldı? | Ne eksikse burada kalır? |
|---|---|---|
| `NOMOUNT` | Parametreler okundu, bellek ve süreçler hazır | Parametre dosyası |
| `MOUNT` | Control file okundu, dosyaların yeri belli | Control file |
| `OPEN` | Datafile ve redo açıldı, kullanıcılar girebilir | Datafile, redo log |

| Kapatma | Davranışı |
|---|---|
| `SHUTDOWN NORMAL` | Herkesin çıkmasını bekler, pratikte hiç bitmez |
| `SHUTDOWN TRANSACTIONAL` | Açık işlerin bitmesini bekler |
| `SHUTDOWN IMMEDIATE` | Yarım işleri geri alır, düzgün kapatır. Alışılmış olan budur |
| `SHUTDOWN ABORT` | Fişi çeker, bir sonraki açılışta kurtarma gerekir |

## Parametreler

Davranışı belirleyen ayarlar `V$PARAMETER` içindedir. Her ayar her yerden değişmez:

```sql
SELECT name, value,
       isses_modifiable    AS oturumda,
       issys_modifiable    AS sistemde,
       ispdb_modifiable    AS pdb_de
FROM   v$parameter
WHERE  name IN ('open_cursors', 'optimizer_mode', 'processes', 'sga_max_size', 'undo_retention')
ORDER  BY name;
```

`sistemde` sütununda `IMMEDIATE` yazıyorsa hemen değişir, `FALSE` yazıyorsa ancak yeniden açılınca. `SCOPE` nereye yazılacağını söyler: `MEMORY` yalnızca şimdi, `SPFILE` bir dahaki açılışta, `BOTH` ikisi birden.

```sql oturum=yonetici
ALTER SYSTEM SET open_cursors = 500 SCOPE = BOTH;

SELECT value FROM v$parameter WHERE name = 'open_cursors';

ALTER SYSTEM SET open_cursors = 300 SCOPE = BOTH;
```

> [!is] ORA-01000: maximum open cursors exceeded
> Bu hatayı görünce ilk akla gelen `open_cursors` değerini büyütmektir. Çoğu zaman yanlış çaredir: program okuyucuyu (`OracleDataReader`) ya da komutu kapatmayı unutuyordur ve sayı ne olursa olsun bir gün dolar. .NET tarafında `using` bloğu eksik mi, önce ona bak.

## Kapıdaki görevli: listener

Bağlantı isteğini Oracle'ın kendisi değil, 1521 numaralı kapıda bekleyen **listener** karşılar ve istediğin servise yönlendirir.

```komut ad="Listener hangi servisleri tanıyor?"
lsnrctl services | grep -E "^Service|established"
```

Bağlanma hatalarının çoğu bu resme bakınca kendini ele verir:

| Hata | Nerede takıldı? | İlk bakılacak yer |
|---|---|---|
| `ORA-12154` | Daha bilgisayarından çıkmadı, bağlantı adını çözemedi | `tnsnames.ora`, yazım hatası |
| `ORA-12541` | Sunucuya vardı ama kapıda kimse yok | Listener çalışıyor mu, port doğru mu? |
| `ORA-12514` | Listener var ama bu servisi tanımıyor | Servis adı, PDB açık mı? |
| `ORA-01034` | Listener var, veritabanı kapalı | Veritabanını aç |
| `ORA-01017` | İçeri girdi, kullanıcı adı ya da parola yanlış | Büyük küçük harf, doğru PDB |
| `ORA-00020` | Süreç sınırı doldu | Bağlantı havuzu, unutulan bağlantılar |

## Günlük: alert log

Oracle önemli her olayı **alert log** dosyasına yazar. Az önceki fiş çekmenin izi de orada:

```komut ad="Kendi yaptığımızın izi"
cd $ORACLE_BASE/diag/rdbms/free/FREE/trace
tail -400 alert_FREE.log | grep -E "abort|Beginning crash recovery|Completed crash recovery|Completed: ALTER DATABASE OPEN" | tail -4
```

Bir sabah "veritabanı gece kendi kendine kapanmış" denirse bakılacak ilk yer burasıdır.

## Alıştırmalar

```alistirma 50.1 Elle değiştirilmiş ayarlar
soru:
Yeni devraldığın bir sunucuda ilk soru şudur: buraya kim, neyi ayarlamış? `V$PARAMETER`'da varsayılan değerinde olmayan ayarları getir. Adı alt çizgiyle başlayanlar (Oracle'ın gizli ayarları) listede olmasın. Sütunlar: `name`, `value`. Ada göre sırala.
ipucu: Bir ayarın elle verilip verilmediğini `isdefault` sütunu söyler, içinde `'TRUE'` ya da `'FALSE'` metni durur. `LIKE '_%'` "en az bir karakter" demektir, işini görmez.
ipucu: `name NOT LIKE '\_%' ESCAPE '\'` ya da `SUBSTR(name, 1, 1) <> '_'`
sirali: evet
cozum:
SELECT name, value
FROM   v$parameter
WHERE  isdefault = 'FALSE'
AND    name NOT LIKE '\_%' ESCAPE '\'
ORDER  BY name;
yanlis: Alt çizgi joker kaldı
SELECT name, value FROM v$parameter WHERE isdefault = 'FALSE' AND name NOT LIKE '_%' ORDER BY name;
yanlis: Gizli ayarları da almak
SELECT name, value FROM v$parameter WHERE isdefault = 'FALSE' ORDER BY name;
dogru: SUBSTR ile
SELECT name, value FROM v$parameter WHERE isdefault = 'FALSE' AND SUBSTR(name, 1, 1) <> '_' ORDER BY name;
```

```alistirma 50.2 Bellek kime gitmiş?
soru:
SGA'nın büyüyüp küçülebilen parçaları (`V$SGAINFO`, `resizeable = 'Yes'`) belleği nasıl paylaşmış? Boyutu sıfır olanları alma. Sütunlar: `name`, `mb` (tam sayı), listedeki toplam içindeki yüzdesi `pay` (tam sayı). Büyükten küçüğe, eşitlikte ada göre sırala.
sirali: evet
ipucu: Önce satırları süz, sonra payı yalnızca kalan satırların toplamına göre hesapla.
ipucu: `ROUND(100 * RATIO_TO_REPORT(bytes) OVER ())`, bir MB `1048576` bayttır.
cozum:
SELECT name,
       ROUND(bytes / 1048576) AS mb,
       ROUND(100 * RATIO_TO_REPORT(bytes) OVER ()) AS pay
FROM   v$sgainfo
WHERE  resizeable = 'Yes'
AND    bytes > 0
ORDER  BY bytes DESC, name;
yanlis: Bütün satırlara bölmek
SELECT name, ROUND(bytes / 1048576) AS mb,
       ROUND(100 * bytes / (SELECT SUM(bytes) FROM v$sgainfo)) AS pay
FROM   v$sgainfo WHERE resizeable = 'Yes' AND bytes > 0 ORDER BY bytes DESC, name;
yanlis: Boyutu sıfır olanlar da listede
SELECT name, ROUND(bytes / 1048576) AS mb, ROUND(100 * RATIO_TO_REPORT(bytes) OVER ()) AS pay
FROM   v$sgainfo WHERE resizeable = 'Yes' ORDER BY bytes DESC, name;
dogru: Toplamı pencereyle bulmak
SELECT name, ROUND(bytes / 1024 / 1024) AS mb, ROUND(bytes / SUM(bytes) OVER () * 100) AS pay
FROM   v$sgainfo WHERE resizeable = 'Yes' AND bytes <> 0 ORDER BY bytes DESC, name;
```

```alistirma 50.3 Doğru yerde miyim?
soru:
Canlı veritabanı sanıp test veritabanında (ya da tam tersi) çalışmak pahalı bir hatadır. Tek satır döndüren `odev_50_neredeyim` view'ını yaz: `kullanici`, `pdb`, `servis` (küçük harf), `acik_kalma` (instance'ın açık kaldığı tam gün sayısı).
ipucu: İlk üçü oturumun kendisi bilir, `USER` ve `SYS_CONTEXT` söyler. Açılış zamanını `V$INSTANCE` bilir.
ipucu: `SYS_CONTEXT('USERENV', 'CON_NAME')`, `SYS_CONTEXT('USERENV', 'SERVICE_NAME')` ve `TRUNC(SYSDATE - startup_time)`
tur: NESNE
nesne: odev_50_neredeyim
cozum:
CREATE OR REPLACE VIEW odev_50_neredeyim AS
SELECT USER                                          AS kullanici,
       SYS_CONTEXT('USERENV', 'CON_NAME')            AS pdb,
       LOWER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) AS servis,
       TRUNC(SYSDATE - startup_time)                 AS acik_kalma
FROM   v$instance;
yanlis: PDB yerine kabuğun adı
CREATE OR REPLACE VIEW odev_50_neredeyim AS
SELECT USER AS kullanici, SYS_CONTEXT('USERENV', 'DB_NAME') || '_CDB' AS pdb,
       LOWER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) AS servis, TRUNC(SYSDATE - startup_time) AS acik_kalma
FROM   v$instance;
yanlis: Gün sayısı kesirli
CREATE OR REPLACE VIEW odev_50_neredeyim AS
SELECT USER AS kullanici, SYS_CONTEXT('USERENV', 'CON_NAME') AS pdb,
       LOWER(SYS_CONTEXT('USERENV', 'SERVICE_NAME')) AS servis, SYSDATE - startup_time AS acik_kalma
FROM   v$instance;
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_50_neredeyim'), 1);
esit('Kullanıcı ve PDB', say(q'[SELECT COUNT(*) FROM odev_50_neredeyim WHERE kullanici = USER AND pdb = SYS_CONTEXT('USERENV', 'CON_NAME')]'), 1);
esit('Servis küçük harf', say(q'[SELECT COUNT(*) FROM odev_50_neredeyim WHERE servis = LOWER(SYS_CONTEXT('USERENV', 'SERVICE_NAME'))]'), 1);
esit('Gün sayısı', say('SELECT acik_kalma FROM odev_50_neredeyim'), say('SELECT TRUNC(SYSDATE - startup_time) FROM v$instance'));
```
