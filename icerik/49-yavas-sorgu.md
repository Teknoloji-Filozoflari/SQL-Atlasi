---
no: 49
ad: Yavaş sorguyu bulmak
kisim: 6
ozet: Tahmin etmeden, ölçerek ilerlemek: hangi sorgu, neyi bekliyor, planı nasıl ve düzelttiğin gerçekten işe yaradı mı?
---
"Program yavaş" diye bir telefon geldi. Çoğu kişi hemen bir index ekler ya da sunucuyu suçlar. Bu bölümde bunun yerine dört soruyu sırayla soracağız. Cevapların hepsi Oracle'ın içinde duruyor, çünkü Oracle çalıştırdığı her cümlenin hesabını tutar.

```cizim Dört soru, hep aynı sırada
boyut: 900 250
kutu: a 20 60 190 k2 | 1. Hangi sorgu? | V$SQL | toplam süre
kutu: b 245 60 190 k1 | 2. Neyi bekliyor? | V$SESSION | disk, kilit, işlemci
kutu: c 470 60 190 k3 | 3. Planı nasıl? | tahmin ve gerçek | satır sayısı
kutu: d 695 60 190 k4 | 4. Düzeldi mi? | aynı ölçü | önce ve sonra
ok: a b
ok: b c
ok: c d
yazi: 20 225 | Dördüncü soruyu atlarsan düzelttiğini değil, düzelttiğini sandığını bilirsin.
```

## 1. Hangi sorgu?

Önce ortalığı biraz karıştıralım. Aynı programın üç işi var: müşteri ekranı, fiyat sorma ve aylık rapor. `DBMS_APPLICATION_INFO.SET_MODULE` yaptığımız işe bir ad verir, birazdan aramayı kolaylaştıracak.

```plsql ad="Üç iş, tek program"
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

DECLARE
  v_sayi NUMBER;
BEGIN
  DBMS_APPLICATION_INFO.SET_MODULE('KARGO_PROGRAMI', 'gun ici');

  -- müşteri ekranı: 300 müşterinin sayfası açılıyor
  FOR i IN 1 .. 300 LOOP
    SELECT COUNT(*) INTO v_sayi FROM arsiv WHERE musteri_id = i;
  END LOOP;

  -- fiyat sorma: 5000 kez
  FOR i IN 1 .. 5000 LOOP
    SELECT fiyat INTO v_sayi FROM tarife WHERE hizmet = 'HIZLI' AND desi_alt = 0;
  END LOOP;

  -- aylık rapor: bir kez
  SELECT COUNT(*) INTO v_sayi
  FROM  (SELECT SUM(ucret) OVER (PARTITION BY musteri_id ORDER BY arsiv_id) AS yuruyen,
                RANK() OVER (PARTITION BY sube_id ORDER BY ucret DESC, arsiv_id) AS sira
         FROM   arsiv)
  WHERE yuruyen > sira;

  DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
END;
/
```

`V$SQL`, bellekte duran her cümle için bir satır tutar: kaç kez çalıştı, toplam ne kadar sürdü, kaç blok okudu. Süreler mikrosaniyedir, bine bölünce milisaniye olur.

```sql ad="En çok zaman yiyenler"
SELECT executions                                      AS calisma,
       ROUND(elapsed_time / 1000)                      AS toplam_ms,
       ROUND(elapsed_time / 1000 / executions, 2)      AS tek_ms,
       ROUND(buffer_gets / executions)                 AS tek_blok,
       SUBSTR(sql_text, 1, 45)                         AS cumle
FROM   v$sql
WHERE  module = 'KARGO_PROGRAMI'
AND    parsing_schema_name = USER
AND    sql_text LIKE 'SELECT%'
AND    sql_text NOT LIKE '%DS_SVC%'
ORDER  BY elapsed_time DESC;
```

```tahmin
Tek tek bakınca en yavaş cümle rapor. İlk hangisiyle ilgilenmelisin?
- Raporla, çünkü bir çalışması en uzun süren o.
* Müşteri ekranıyla, çünkü toplamda en çok zamanı o yiyor.
- Fiyat sormayla, çünkü en çok o çalışıyor.
> **Toplam = tek çalışma x çalışma sayısı.** Müşteri ekranı tek başına hızlı görünür ama gün boyu yüzlerce kez açılır ve her seferinde tablonun tamamını okur (`tek_blok` 3 binin üstünde). Kullanıcının hissettiği ve sunucuyu yoran odur. Rapor gece çalışıyorsa kimseyi bekletmiyor olabilir.
```

> [!is] Programın adını yaz
> `module` sütunu boşsa bu listede kimin ne çalıştırdığını ayırmak zorlaşır. .NET tarafında bağlantının `ModuleName` ve `ActionName` özellikleri aynı işi yapar. Bir satır kod, sonradan saatlerce aramayı önler.

> [!dikkat] V$SQL bir defter değil, bellektir
> Az kullanılan cümleler zamanla bellekten atılır, veritabanı yeniden başlayınca hepsi silinir. Program her değeri cümlenin içine yazıyorsa aynı sorgu yüzlerce ayrı satır olur, hiçbiri listenin başına çıkmaz. O durumda `sql_id` yerine `force_matching_signature` ile grupla.

## 2. Neyi bekliyor?

Bir cümle zamanını iki yerde harcar: ya işlemcide çalışır ya da bir şeyi **bekler**. Oracle her bekleyişe bir ad verir. O an ne olduğunu `V$SESSION` gösterir. Kilit bekleyen bir oturum yaratalım.

Bu pencere 1001 numaralı gönderinin ücretini değiştirdi ama `COMMIT` etmedi (DBeaver'da **Manual Commit** açık olmalı, [[26]]. bölümdeki gibi):

```sql
UPDATE gonderi SET ucret = ucret + 10 WHERE gonderi_id = 1001;
```

Aynı satırı değiştirmek isteyen bir de gece işi olsun. Onu ikinci bir pencerede başlat, çünkü `CREATE_JOB` kendi `COMMIT`'ini yapar:

```plsql oturum=2 ad="İkinci pencerede"
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name   => 'GECE_ZAMMI',
    job_type   => 'PLSQL_BLOCK',
    job_action => q'[BEGIN
                       DBMS_APPLICATION_INFO.SET_MODULE('GECE_ZAMMI', 'ucret');
                       UPDATE gonderi SET ucret = ucret * 1.1 WHERE gonderi_id = 1001;
                       ROLLBACK;
                     END;]',
    enabled    => TRUE);
  DBMS_SESSION.SLEEP(3);
END;
/
```

Şimdi ilk pencereden bak. Gece işi hâlâ sürüyor görünür ama hiçbir şey yapmıyor, yalnızca bekliyor:

```sql ad="Kim, neyi, kimin yüzünden bekliyor?"
SELECT bekleyen.module                                          AS bekleyen_is,
       bekleyen.event                                           AS olay,
       bekleyen.wait_class                                      AS sinif,
       CASE bekleyen.blocking_session
         WHEN TO_NUMBER(SYS_CONTEXT('USERENV', 'SID')) THEN 'bu pencere'
         ELSE TO_CHAR(bekleyen.blocking_session)
       END                                                      AS bekleten,
       cumle.sql_text                                           AS cumle
FROM   v$session bekleyen
JOIN   v$sql cumle ON cumle.sql_id = bekleyen.sql_id AND cumle.child_number = bekleyen.sql_child_number
WHERE  bekleyen.blocking_session IS NOT NULL
AND    bekleyen.module = 'GECE_ZAMMI';
```

`enq: TX - row lock contention`, "başkasının kilitlediği satırı bekliyorum" demektir. Bu cümleye index eklemenin hiçbir faydası olmaz: plan iyi, sorun kapanmamış bir transaction. Biz bırakınca iş biter:

```sql
ROLLBACK;
```

```plsql
BEGIN
  DBMS_SESSION.SLEEP(2);
END;
/
```

```sql ad="Bekleyen kaldı mı?"
SELECT COUNT(*) AS bekleyen FROM v$session WHERE module = 'GECE_ZAMMI';
```

En sık göreceğin bekleyişler:

| Olay | Anlamı | Nereye bakmalı? |
|---|---|---|
| `db file sequential read` | Diskten tek tek blok okuyor, genelde index yolu | Index doğru mu, çok mu satır getiriyor? |
| `db file scattered read`, `direct path read` | Tabloyu baştan sona okuyor | Tam tarama gerekli mi? |
| `direct path read temp`, `direct path write temp` | Sıralama ya da hash belleğe sığmadı | Gereksiz sıralama, yanlış satır tahmini |
| `enq: TX - row lock contention` | Satır kilidi | Uzun süren transaction, unutulmuş `COMMIT` |
| `log file sync` | `COMMIT`'in diske yazılmasını bekliyor | Döngü içinde her satırda `COMMIT` |
| `SQL*Net message from client` | Veritabanı boş, **programı** bekliyor | Sorun Oracle'da değil, program tarafında |

Olay yazmıyorsa, yani durum `ON CPU` ise cümle işlemcide çalışıyordur. Bu genelde bellekteki blokları tekrar tekrar okumak demektir ve çaresi planı düzeltmektir.

## Birkaç dakika önce ne oluyordu?

`V$SESSION` yalnızca şu anı gösterir. Telefon geldiğinde sorun geçmişse **ASH** (Active Session History) işe yarar: Oracle saniyede bir, çalışan her oturumun fotoğrafını çeker. Bir satır yaklaşık bir saniye demektir, saymak yeter.

```sql ad="Son 10 dakikanın özeti" satir=6
SELECT NVL(module, '(adsız)')            AS is_adi,
       NVL(event, 'işlemcide')           AS nerede,
       COUNT(*)                          AS yaklasik_saniye
FROM   v$active_session_history
WHERE  user_id = SYS_CONTEXT('USERENV', 'CURRENT_USERID')
AND    sample_time > SYSDATE - INTERVAL '10' MINUTE
AND    module IN ('KARGO_PROGRAMI', 'GECE_ZAMMI')
GROUP  BY module, event
ORDER  BY yaklasik_saniye DESC;
```

> [!dikkat] Bu görünümün lisansı ayrı
> ASH, onun saatler ve günler süren kaydı **AWR** ve canlı SQL izleme ekranı, kurumsal sürümde Diagnostics Pack ve Tuning Pack lisansı ister. Görünüm açık olduğu için sorgu çalışır ve seni kimse uyarmaz. Free sürümünde öğrenmek için kullanabilirsin, iş yerinde önce veritabanı yöneticine sor. `V$SQL`, `V$SESSION` ve aşağıdaki SQL izi ek lisans istemez. AWR'nin ücretsiz karşılığı da Statspack'tir.

## SQL izi: saniyelerin dökümü

Tek bir işin zamanını satır satır görmek için **SQL trace** açılır. Oracle o oturumun çalıştırdığı her şeyi sunucuda bir dosyaya yazar. Bunun için `ogren` kullanıcısına bir yetki gerekir. Yetkiyi `SYSTEM` bağlantısından ver:

```sql oturum=yonetici
GRANT ALTER SESSION TO ogren;
```

Sonra kendi bağlantında izi aç, işi çalıştır, izi kapat:

```plsql ad="İzi aç, çalıştır, kapat"
BEGIN
  EXECUTE IMMEDIATE q'[ALTER SESSION SET tracefile_identifier = 'ekran']';
  DBMS_SESSION.SESSION_TRACE_ENABLE(waits => TRUE, binds => FALSE);
END;
/

DECLARE
  v_sayi NUMBER;
BEGIN
  FOR i IN 1 .. 100 LOOP
    SELECT COUNT(*) INTO v_sayi FROM arsiv WHERE musteri_id = i;
  END LOOP;
END;
/

BEGIN
  DBMS_SESSION.SESSION_TRACE_DISABLE;
END;
/
```

Ham dosya okunacak gibi değildir. `tkprof` onu rapora çevirir. Bu bir SQL komutu değil, sunucunun komut satırında çalışan bir program. Docker kurulumunda oraya şöyle girersin, Docker kullanmıyorsan karşılığı [[0]]. bölümde:

```metin
docker exec -it sql-atlasi bash
```

```komut ad="Raporu üret ve bizim cümleyi göster" atla="^\s*$|^[*]+$"
cd $ORACLE_BASE/diag/rdbms/free/FREE/trace
tkprof $(ls -t *ekran.trc | head -1) /tmp/ekran.txt sys=no sort=exeela > /dev/null
awk '/^SELECT COUNT/,/^\*\*\*/' /tmp/ekran.txt
```

Tabloyu şöyle oku: `count` kaç kez, `elapsed` kaç saniye, `query` kaç blok. `Parse` satırı bir, `Execute` satırı yüz. Yani cümle bir kez hazırlanmış, yüz kez çalışmış. Zamanın hepsi `Fetch` satırında ve karşısında yüz binlerce blok var. Suçlu bulundu: her seferinde bütün tablo okunuyor.

## 3 ve 4. Düzelt, aynı ölçüyle bak

Planı okumayı [[46]]. bölümden biliyorsun: `musteri_id` için index yok, bu yüzden tam tarama var. Index'i ekleyelim ama asıl önemli olan şu: aynı işi, aynı ölçüyle, bir kez önce bir kez sonra çalıştırıyoruz.

```plsql ad="Önce, sonra"
DECLARE
  PROCEDURE olc (p_ad VARCHAR2) IS
    v_sayi NUMBER;
    v_blok NUMBER;
    v_ms   NUMBER := DBMS_UTILITY.GET_TIME;

    FUNCTION okunan_blok RETURN NUMBER IS
      v NUMBER;
    BEGIN
      SELECT s.value INTO v
      FROM   v$mystat s JOIN v$statname n ON n.statistic# = s.statistic#
      WHERE  n.name = 'session logical reads';
      RETURN v;
    END;
  BEGIN
    v_blok := okunan_blok;
    FOR i IN 1 .. 300 LOOP
      SELECT COUNT(*) INTO v_sayi FROM arsiv WHERE musteri_id = i;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(p_ad || ': ' || (okunan_blok - v_blok) || ' blok, '
                         || (DBMS_UTILITY.GET_TIME - v_ms) * 10 || ' ms');
  END;
BEGIN
  olc('Önce');
  EXECUTE IMMEDIATE 'CREATE INDEX arsiv_musteri_ix ON arsiv (musteri_id)';
  olc('Sonra');
END;
/
```

> [!is] Süreye değil bloğa güven
> Süre, sunucunun o anki yoğunluğuna göre oynar. Okunan blok sayısı ise aynı veri ve aynı planla hep aynıdır. "10 kat hızlandı" yerine "984 bin bloktan 625 bloğa indi" diyebiliyorsan düzelttiğinden emin olabilirsin.

## Cümleyi değiştiremiyorsan

Bazen yavaş cümle satın alınmış bir programın içindedir, elini süremezsin. Örnek olsun diye istatistiği bilerek eksik toplayalım. Oracle, 200 kayıp kargoyu on binlerce sanıp bütün tabloyu okuyor:

```plsql
CREATE INDEX arsiv_durum_ix ON arsiv (durum);

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'ARSIV', method_opt => 'FOR ALL COLUMNS SIZE 1');
END;
/
```

```plan Programın gönderdiği cümle
SELECT /* kayip listesi */ takip_no, kabul_tarihi FROM arsiv WHERE durum = 'KAYIP'
===
1: 200 satır için tablonun tamamı okunuyor. Tahmin sütununa bak: Oracle üç durumun eşit dağıldığını sanıyor.
```

Asıl çözüm histogram toplamaktır ([[47]]. bölüm). Ona da izin yoksa **SQL patch** cümleye dışarıdan bir hint iliştirir. Program aynı metni göndermeye devam eder. Bunu yönetici yapar:

```plsql oturum=yonetici
DECLARE
  v_id v$sql.sql_id%TYPE;
  v_ad VARCHAR2(100);
BEGIN
  SELECT sql_id INTO v_id
  FROM   v$sql
  WHERE  sql_text LIKE 'SELECT /* kayip listesi */%'
  AND    parsing_schema_name = 'OGREN'
  FETCH FIRST 1 ROW ONLY;

  v_ad := DBMS_SQLDIAG.CREATE_SQL_PATCH(
            sql_id    => v_id,
            hint_text => 'INDEX(@"SEL$1" "ARSIV"@"SEL$1" (durum))',
            name      => 'ATLAS_KAYIP');
  DBMS_OUTPUT.PUT_LINE(v_ad || ' hazır');
END;
/
```

```plan Aynı cümle, yamadan sonra
SELECT /* kayip listesi */ takip_no, kabul_tarihi FROM arsiv WHERE durum = 'KAYIP'
===
2: Tahmin hâlâ yanlış ama hint yüzünden index kullanılıyor.
1: Yalnızca kayıp kargoların blokları açılıyor.
```

İşi bitince kaldır, çünkü unutulmuş bir yama birkaç yıl sonra kimsenin açıklayamadığı bir plan demektir:

```plsql oturum=yonetici
BEGIN
  DBMS_SQLDIAG.DROP_SQL_PATCH('ATLAS_KAYIP');
END;
/
```

Bunun ağabeyi **SQL plan baseline**'dır (`DBMS_SPM`): iyi bir planı kaydeder ve cümlenin bir daha kötü plana kaymasına izin vermez. Sürüm yükseltmelerinden önce çok kullanılır.

> [!bilgi] Oracle'a sormak
> **SQL Tuning Advisor** bir cümleyi alıp "şu index'i ekle", "istatistiği tazele" gibi öneriler yazar (`DBMS_SQLTUNE`). İyi bir ikinci görüştür ama Tuning Pack lisansı ister ve yalnızca o cümleye bakar. Önerdiği index'in tablodaki yazmaları ne kadar yavaşlatacağını sana söylemez.

```sql
DROP TABLE arsiv PURGE;
```

## Alıştırmalar

İlk üç alıştırmada gerçek bir sunucudan alınmış gibi duran küçük tablolar var. Böylece herkesin sonucu aynı çıkar.

```alistirma 49.1 Listenin başı
soru:
`odev_49_sql` tablosu `V$SQL`'in sade bir kopyası: `sql_id`, `is_adi`, `calisma`, `toplam_ms`. En çok toplam zamanı yiyen **3** cümleyi getir. Sütunlar: `sql_id`, tek çalışmanın süresi `tek_ms` (1 ondalık), bütün cümlelerin toplamı içindeki yüzdesi `pay` (1 ondalık). En çok zaman yiyen üstte olsun.
ipucu: Payı bütün cümlelerin toplamına göre hesapla, üç satıra ondan sonra in. Sıralama toplam zamana göre, tek çalışmaya göre değil.
ipucu: `ROUND(100 * RATIO_TO_REPORT(toplam_ms) OVER (), 1)` payı bir seferde verir. `FETCH FIRST` zaten en sonda çalışır.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_49_sql PURGE;
CREATE TABLE odev_49_sql (sql_id VARCHAR2(13), is_adi VARCHAR2(30), calisma NUMBER, toplam_ms NUMBER);
INSERT INTO odev_49_sql VALUES
  ('7fk2m9xq41abc', 'takip ekranı',   48200, 361500),
  ('b1zz80ptr5w0n', 'ay sonu raporu',     2, 184000),
  ('3c9vyh6sjd72k', 'şube listesi',   91000,  18200),
  ('g4u1ndq8e0r5p', 'kurye ekranı',    6400, 243200),
  ('0xw6tb3ma9f1h', 'fatura kesme',    1250,  56250),
  ('9ahr5kcv27zqs', 'giriş ekranı',   15300,  30600);
COMMIT;
cozum:
SELECT sql_id,
       ROUND(toplam_ms / calisma, 1) AS tek_ms,
       ROUND(100 * RATIO_TO_REPORT(toplam_ms) OVER (), 1) AS pay
FROM   odev_49_sql
ORDER  BY toplam_ms DESC
FETCH  FIRST 3 ROWS ONLY;
aciklama:
Ay sonu raporunun tek çalışması bir buçuk dakika sürüyor ama listede üçüncü. Takip ekranı 7,5 milisaniyelik haliyle sunucunun zamanının beşte ikisini tek başına yiyor.
ek:
INSERT INTO odev_49_sql VALUES ('aaaaaaaaaaaaa', 'yeni iş', 700, 990000);
yanlis: Tek çalışmaya göre sıralamak
SELECT sql_id, ROUND(toplam_ms / calisma, 1) AS tek_ms, ROUND(100 * RATIO_TO_REPORT(toplam_ms) OVER (), 1) AS pay
FROM   odev_49_sql
ORDER  BY toplam_ms / calisma DESC
FETCH  FIRST 3 ROWS ONLY;
yanlis: Payı ilk üçün toplamına bölmek
SELECT sql_id, ROUND(toplam_ms / calisma, 1) AS tek_ms, ROUND(100 * RATIO_TO_REPORT(toplam_ms) OVER (), 1) AS pay
FROM  (SELECT * FROM odev_49_sql ORDER BY toplam_ms DESC FETCH FIRST 3 ROWS ONLY)
ORDER  BY toplam_ms DESC;
dogru: Toplamı alt sorguyla bulmak
SELECT sql_id, ROUND(toplam_ms / calisma, 1) AS tek_ms,
       ROUND(100 * toplam_ms / (SELECT SUM(toplam_ms) FROM odev_49_sql), 1) AS pay
FROM  (SELECT s.*, ROW_NUMBER() OVER (ORDER BY toplam_ms DESC) AS sira FROM odev_49_sql s)
WHERE  sira <= 3
ORDER  BY toplam_ms DESC;
```

```alistirma 49.2 Zincirin başı
soru:
`odev_49_oturum` tablosu o anki oturumları gösteriyor: `sid`, `kim`, `engelleyen` (kimi bekliyorsa onun `sid`'i). Kilitler zincir olmuş: 31, 12'yi bekliyor, 12 de 47'yi. Kimseyi beklemeyen ama başkasını bekleten oturumları bul. Sütunlar: `sid`, `kim`, doğrudan ya da dolaylı bekleyen oturum sayısı `bekleyen`. En çok bekleten üstte olsun.
ipucu: Zinciri başından aşağı doğru izle. Her bekleyen oturumun yanına zincirin en başındaki oturumu yaz, sonra başa göre say.
ipucu: `START WITH engelleyen IS NULL CONNECT BY PRIOR sid = engelleyen` zinciri izler, `CONNECT_BY_ROOT sid` başı verir. `LEVEL > 1` olanlar bekleyenlerdir.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_49_oturum PURGE;
CREATE TABLE odev_49_oturum (sid NUMBER, kim VARCHAR2(30), engelleyen NUMBER);
INSERT INTO odev_49_oturum VALUES
  (47, 'Gişe Kadıköy', NULL), (12, 'Gece işi', 47), (31, 'Kurye ekranı', 12), (58, 'Fatura servisi', 12),
  (9, 'Rapor', NULL), (22, 'Gişe Çankaya', NULL), (64, 'Takip ekranı', 22), (70, 'Yönetim', NULL);
COMMIT;
cozum:
SELECT kok AS sid, kok_kim AS kim, COUNT(*) AS bekleyen
FROM  (SELECT CONNECT_BY_ROOT sid AS kok, CONNECT_BY_ROOT kim AS kok_kim, LEVEL AS derinlik
       FROM   odev_49_oturum
       START  WITH engelleyen IS NULL
       CONNECT BY PRIOR sid = engelleyen)
WHERE  derinlik > 1
GROUP  BY kok, kok_kim
ORDER  BY bekleyen DESC;
aciklama:
Listede 12 yok, çünkü o da kurban. 12'yi kapatsaydın yalnızca gece işini yarıda bırakırdın, 47 kilidi tutmaya devam ederdi. Gerçek görünümde `V$SESSION.FINAL_BLOCKING_SESSION` sütunu bu kökü hazır verir.
ek:
INSERT INTO odev_49_oturum VALUES (81, 'Depo ekranı', 64);
INSERT INTO odev_49_oturum VALUES (82, 'El terminali', 81);
INSERT INTO odev_49_oturum VALUES (83, 'İade masası', 82);
yanlis: Yalnızca bir üst basamağa bakmak
SELECT o.sid, o.kim, COUNT(*) AS bekleyen
FROM   odev_49_oturum o JOIN odev_49_oturum b ON b.engelleyen = o.sid
GROUP  BY o.sid, o.kim
ORDER  BY bekleyen DESC, o.sid;
yanlis: Kökün kendisini de saymak
SELECT kok AS sid, kok_kim AS kim, COUNT(*) AS bekleyen
FROM  (SELECT CONNECT_BY_ROOT sid AS kok, CONNECT_BY_ROOT kim AS kok_kim
       FROM odev_49_oturum START WITH engelleyen IS NULL CONNECT BY PRIOR sid = engelleyen)
GROUP  BY kok, kok_kim
HAVING COUNT(*) > 1
ORDER  BY bekleyen DESC;
dogru: WITH ile
WITH zincir (kok, sid) AS (
  SELECT sid, sid FROM odev_49_oturum WHERE engelleyen IS NULL
  UNION ALL
  SELECT z.kok, o.sid FROM zincir z JOIN odev_49_oturum o ON o.engelleyen = z.sid
)
SELECT z.kok AS sid, o.kim, COUNT(*) - 1 AS bekleyen
FROM   zincir z JOIN odev_49_oturum o ON o.sid = z.kok
GROUP  BY z.kok, o.kim
HAVING COUNT(*) > 1
ORDER  BY bekleyen DESC;
```

```alistirma 49.3 Her cümle en çok neyi beklemiş?
soru:
`odev_49_ornek` tablosu ASH gibi: her satır bir cümlenin çalışırken geçirdiği bir saniye. `olay` boşsa cümle o saniyede işlemcideydi. Her `sql_id` için en çok zaman harcanan yeri bul. Sütunlar: `sql_id`, `nerede` (boş olay için `işlemci`), `saniye`, cümlenin kendi süresi içindeki yüzdesi `pay` (tam sayı). `sql_id` sırasında olsun.
ipucu: Önce `sql_id` ve olaya göre say. Sonra o sonucun üstünde her cümlenin en büyüğünü seç. Boş olay da bir gruptur, onu da say.
ipucu: `ROW_NUMBER() OVER (PARTITION BY sql_id ORDER BY COUNT(*) DESC)` en büyüğü, `SUM(COUNT(*)) OVER (PARTITION BY sql_id)` cümlenin toplamını verir.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_49_ornek PURGE;
CREATE TABLE odev_49_ornek AS
SELECT CASE WHEN level <= 40 THEN '7fk2m9xq41abc' WHEN level <= 65 THEN 'b1zz80ptr5w0n' ELSE 'g4u1ndq8e0r5p' END AS sql_id,
       CASE WHEN level <= 29 THEN NULL
            WHEN level <= 40 THEN 'db file sequential read'
            WHEN level <= 46 THEN NULL
            WHEN level <= 62 THEN 'direct path read temp'
            WHEN level <= 65 THEN 'direct path write temp'
            WHEN level <= 69 THEN 'log file sync'
            ELSE 'enq: TX - row lock contention' END AS olay
FROM   dual CONNECT BY level <= 80;
cozum:
SELECT sql_id, nerede, saniye, pay
FROM  (SELECT sql_id,
              NVL(olay, 'işlemci') AS nerede,
              COUNT(*)             AS saniye,
              ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY sql_id)) AS pay,
              ROW_NUMBER() OVER (PARTITION BY sql_id ORDER BY COUNT(*) DESC)   AS sira
       FROM   odev_49_ornek
       GROUP  BY sql_id, olay)
WHERE  sira = 1
ORDER  BY sql_id;
aciklama:
Üç cümle, üç ayrı çare: birincisi işlemcide, planına bak. İkincisi sıralamayı diske taşırmış, satır sayısını azalt. Üçüncüsü kilit bekliyor, ona index eklemek hiçbir işe yaramaz.
ek:
INSERT INTO odev_49_ornek SELECT 'c5yy71kfe3d2m', CASE WHEN level <= 2 THEN 'log file sync' END FROM dual CONNECT BY level <= 7;
yanlis: COUNT(olay) boşları saymaz
SELECT sql_id, nerede, saniye, pay
FROM  (SELECT sql_id, NVL(olay, 'işlemci') AS nerede, COUNT(olay) AS saniye,
              ROUND(100 * COUNT(olay) / SUM(COUNT(olay)) OVER (PARTITION BY sql_id)) AS pay,
              ROW_NUMBER() OVER (PARTITION BY sql_id ORDER BY COUNT(olay) DESC) AS sira
       FROM odev_49_ornek GROUP BY sql_id, olay)
WHERE sira = 1 ORDER BY sql_id;
yanlis: Payı bütün tabloya bölmek
SELECT sql_id, nerede, saniye, pay
FROM  (SELECT sql_id, NVL(olay, 'işlemci') AS nerede, COUNT(*) AS saniye,
              ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER ()) AS pay,
              ROW_NUMBER() OVER (PARTITION BY sql_id ORDER BY COUNT(*) DESC) AS sira
       FROM odev_49_ornek GROUP BY sql_id, olay)
WHERE sira = 1 ORDER BY sql_id;
dogru: MAX … KEEP ile
SELECT sql_id,
       MAX(nerede) KEEP (DENSE_RANK LAST ORDER BY saniye) AS nerede,
       MAX(saniye) AS saniye,
       ROUND(100 * MAX(saniye) / SUM(saniye)) AS pay
FROM  (SELECT sql_id, NVL(olay, 'işlemci') AS nerede, COUNT(*) AS saniye
       FROM odev_49_ornek GROUP BY sql_id, NVL(olay, 'işlemci'))
GROUP  BY sql_id
ORDER  BY sql_id;
```

```alistirma 49.4 İşine ad ver
soru:
Bundan sonra yazdığın işler `V$SESSION`'da adıyla görünsün. `odev_49_is(p_is, p_adim)` procedure'ünü yaz: modül adını `LEYLEK:` ve ardından büyük harfle iş adı, action'ı da adım yapsın. `p_is` boş gelirse ikisini de temizlesin. Yani `odev_49_is('fatura', 'kdv')` çağrısından sonra modül `LEYLEK:FATURA`, action `kdv` olmalı.
ipucu: `DBMS_APPLICATION_INFO` paketi modülü ve action'ı birlikte ayarlar. `p_is` boşken ayrı bir yol izle, yoksa `LEYLEK:` yarım kalır.
ipucu: `DBMS_APPLICATION_INFO.SET_MODULE(module_name, action_name)`. Temizlemek için ikisine de `NULL` ver.
tur: NESNE
nesne: odev_49_is
cozum:
CREATE OR REPLACE PROCEDURE odev_49_is (p_is VARCHAR2, p_adim VARCHAR2 DEFAULT NULL) IS
BEGIN
  IF p_is IS NULL THEN
    DBMS_APPLICATION_INFO.SET_MODULE(NULL, NULL);
  ELSE
    DBMS_APPLICATION_INFO.SET_MODULE('LEYLEK:' || UPPER(p_is), p_adim);
  END IF;
END;
/
yanlis: Boşken yarım ad kalıyor
CREATE OR REPLACE PROCEDURE odev_49_is (p_is VARCHAR2, p_adim VARCHAR2 DEFAULT NULL) IS
BEGIN
  DBMS_APPLICATION_INFO.SET_MODULE('LEYLEK:' || UPPER(p_is), p_adim);
END;
/
yanlis: Yalnızca action'ı değiştirmek
CREATE OR REPLACE PROCEDURE odev_49_is (p_is VARCHAR2, p_adim VARCHAR2 DEFAULT NULL) IS
BEGIN
  DBMS_APPLICATION_INFO.SET_ACTION(p_adim);
END;
/
test:
odev_49_is('fatura', 'kdv');
esit('Modül', SYS_CONTEXT('USERENV', 'MODULE'), 'LEYLEK:FATURA');
esit('Action', SYS_CONTEXT('USERENV', 'ACTION'), 'kdv');
---
odev_49_is('fatura', 'kdv');
odev_49_is(NULL);
esit('Temizlenen modül', NVL(SYS_CONTEXT('USERENV', 'MODULE'), '(boş)'), '(boş)');
esit('Temizlenen action', NVL(SYS_CONTEXT('USERENV', 'ACTION'), '(boş)'), '(boş)');
```
