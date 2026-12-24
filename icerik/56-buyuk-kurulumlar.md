---
no: 56
ad: Büyük kurulumlar: RAC, Data Guard ve ötesi
kisim: 7
ozet: Sunucu bozulursa, bina yanarsa, tek makine yetmezse. İş yerindeki veritabanının arkasında birden çok makine olabilir. Bunun yazdığın SQL'i nerede etkilediğini görüyoruz.
---
Şimdiye kadar tek makinede tek veritabanıyla çalıştık. Bankanın, hastanenin, kargo şirketinin merkezinde durum böyle değildir. O veritabanı durursa şirket durur, bu yüzden arkasında birden çok makine vardır.

Bu bölümü kendi bilgisayarında kuramazsın, RAC ve Data Guard Free sürümde yok. Ama iş yerinde adlarını duyacaksın, üstelik ikisi de yazdığın kodu etkiler. O yüzden burada **ne işe yaradıklarını** ve **senin tarafında neyi değiştirdiklerini** anlatıyoruz. Etkilerin bir kısmını sıradan SQL ile canlandıracağız. Oracle'dan çıktı gösterdiğimiz her yer yine gerçekten çalıştırıldı.

## Önce iki soru

Yöneticiye "veritabanı hiç durmasın" dersen sana iki soru sorar:

- **Ne kadar süre kapalı kalabiliriz?** Buna **RTO** denir. 10 saniye mi, 4 saat mi?
- **Ne kadar veri kaybedebiliriz?** Buna **RPO** denir. Son bir saatin kargoları mı, hiçbir şey mi?

İkisi de sıfıra yaklaştıkça fatura büyür. Doğru cevap işin kendisinden çıkar: kargo kaydında birkaç saniye tolere edilir, para transferinde edilmez.

| Ne bozuldu | Çare |
|---|---|
| Bir sunucu | RAC: öteki sunucu devam eder |
| Bütün bina, bütün disk | Data Guard: başka şehirdeki kopya devralır |
| Yanlış `DELETE` | Flashback ya da yedek, [[53]]. bölüm |
| Hiçbir şey bozulmadı, yük fazla | True Cache, RAC ya da sharding |

## RAC: tek veritabanı, birden çok sunucu

[[50]]. bölümde ikiye ayırmıştık: diskteki dosyalar **veritabanı**, bellek ve süreçler **instance**. Normalde bir veritabanını bir instance açar. **RAC** (Real Application Clusters) aynı dosyaları birden çok sunucunun aynı anda açmasıdır.

```cizim RAC: iki sunucu, aynı dosyalar
boyut: 900 330
kutu: uyg 330 20 240 | Uygulama | tek bir adrese bağlanır
kutu: s1 110 130 270 k1 | Sunucu 1 | instance LEYLEK1 | kendi belleği
kutu: s2 520 130 270 k1 | Sunucu 2 | instance LEYLEK2 | kendi belleği
kutu: disk 300 260 300 k3 | Ortak disk | tek veritabanı
ok: uyg s1
ok: uyg s2
ok: s1 s2 cift | blok alışverişi
ok: s1 disk
ok: s2 disk
```

Bir sunucu kapanırsa bağlantılar ötekine geçer, veri zaten ortaktır. Sunucular birbirinin belleğindeki blokları özel bir ağ üzerinden ister. Buna **Cache Fusion** denir. Aynı bloğu iki sunucu sürekli değiştiriyorsa blok aralarında gidip gelir, işler yavaşlar.

Tek instance'lı sistemlerde de aynı view'lar vardır. `v$` yerine `gv$` yazarsan her instance'ın satırı ayrı gelir:

```sql oturum=yonetici
SELECT inst_id, instance_name, status FROM gv$instance;

SELECT parallel AS rac_mi FROM v$instance;
```

> [!is] v$session boş mu geldi?
> RAC'ta `v$session` yalnızca **senin bağlandığın** sunucudaki oturumları gösterir. "Kilitleyen oturum yok" demeden önce `gv$session` ile bak. Oturum kapatırken de instance numarası gerekir: `ALTER SYSTEM KILL SESSION 'sid,serial#,@2'`.

### Sıra numarası zaman sırası değildir

Sequence, hız için numaraları önden alıp bellekte tutar ([[28]]. bölüm). RAC'ta her sunucu **kendi** payını alır: birincisi 1–20, ikincisi 21–40. Aşağıda böyle bir günü canlandırdık.

```sql
CREATE TABLE rac_fatura (fatura_no NUMBER, sunucu NUMBER, saat VARCHAR2(5), tutar NUMBER);

INSERT INTO rac_fatura VALUES
  (1, 1, '09:00', 140), (21, 2, '09:02', 95), (22, 2, '09:05', 310),
  (2, 1, '09:07', 210), (23, 2, '09:11', 95), (3, 1, '09:20', 480);

COMMIT;
```

```sahne En son fatura hangisi?
SELECT fatura_no, sunucu, saat, tutar
FROM   rac_fatura
ORDER  BY fatura_no DESC
FETCH  FIRST 1 ROW ONLY
=== Gerçekte olan
isik: FROM   rac_fatura
İki gişe, iki ayrı sunucuya bağlı. Saate göre bakınca son fatura 09:20'de kesilen 3 numara.
--- Saat sırasıyla
SELECT fatura_no, sunucu, saat, tutar, CASE WHEN saat = '09:20' THEN 'tut' END AS "_t" FROM rac_fatura ORDER BY saat
=== Numaraya göre sıralayınca
isik: ORDER  BY fatura_no DESC
İkinci sunucunun numaraları 21'den başladığı için hepsi yukarı çıktı.
--- Numara sırasıyla
SELECT fatura_no, sunucu, saat, tutar, CASE WHEN saat = '09:20' THEN 'isik' END AS "_t" FROM rac_fatura ORDER BY fatura_no DESC
=== Yanlış cevap
isik: FETCH  FIRST 1 ROW ONLY
"Son fatura" diye 09:11'de kesileni aldık. Tek sunuculu test ortamında bu sorgu yıllarca doğru çalışırdı.
--- Gelen satır
sonuc
```

Son kaydı bulmak istiyorsan zaman sütununa göre sırala. Eşitlik ihtimaline karşı numarayı ikinci sıraya koy: `ORDER BY kayit_zamani DESC, fatura_no DESC`.

> [!bilgi] ORDER ve NOCACHE
> `CREATE SEQUENCE … ORDER` numaraları sunucular arasında sıraya sokar ama her numarada iki sunucu konuşmak zorunda kalır. Yoğun tabloda bunun bedeli ağırdır. Çoğu zaman doğru çözüm, numaradan sıra beklememektir.

## Data Guard: başka şehirde bir kopya

RAC'ın diski ortaktır, bina yanarsa ikisi de gider. **Data Guard** veritabanının başka bir yerde canlı kopyasını tutar. Asıl veritabanına **primary**, kopyaya **standby** denir. Primary'nin yazdığı redo ([[50]]. bölüm) ağdan gönderilir, standby aynı değişiklikleri kendi dosyalarına uygular.

```cizim Data Guard: redo akışı
boyut: 900 200
kutu: uyg 20 70 170 | Uygulama | yazma ve okuma
kutu: p 270 60 210 k1 | Primary | İstanbul | okunur, yazılır
kutu: s 640 60 230 k2 | Standby | Ankara | redo'yu uygular
ok: uyg p
ok: p s | redo
```

Asıl karar şu: `COMMIT` dönmeden önce redo'nun Ankara'ya varması beklenecek mi?

| Koruma modu | COMMIT neyi bekler | Primary yanarsa | Standby'a ulaşılamazsa |
|---|---|---|---|
| Maximum performance (varsayılan) | yalnızca kendi diskini | son saniyeler kaybolabilir | primary etkilenmez |
| Maximum availability | standby'ın aldığını | kayıp yok | beklemeyi bırakır, çalışmaya devam eder |
| Maximum protection | standby'ın aldığını | kayıp yok | primary **kendini kapatır** |

Üçüncüsü nadirdir. "Kaybetmektense durmayı seçerim" diyen kurumlar içindir ve en az iki standby ister.

Rol değişiminin iki türü vardır. **Switchover** planlıdır: bakım için iki taraf yer değiştirir, kayıp olmaz. **Failover** kaza anıdır: primary yok, standby yönetimi alır.

Bağlandığın veritabanının rolünü sorabilirsin. Yönetici olman gerekmez:

```sql
SELECT SYS_CONTEXT('USERENV', 'DATABASE_ROLE') AS rol,
       SYS_CONTEXT('USERENV', 'INSTANCE_NAME') AS instance_adi,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME')  AS servis;
```

İş yerinde burada `PHYSICAL STANDBY` görürsen rapor kopyasındasın. Yazamazsın ve gördüğün veri birkaç saniye geriden gelebilir. Yönetici tarafında daha fazlası var:

```sql oturum=yonetici
SELECT database_role, open_mode, protection_mode FROM v$database;
```

```tahmin
Ankara'da saniyesi saniyesine güncel bir standby var. Biri primary'de `WHERE` yazmadan `DELETE FROM odeme` çalıştırdı ve `COMMIT` etti. Silinen satırları standby'dan alabilir misin?
* Hayır, silme işlemi oraya da saniyeler içinde uygulandı
- Evet, standby bu iş için vardır
- Evet, ama yalnızca standby'ı primary yaparsak
> Data Guard primary'de olan her şeyi taşır, hataları da. **Yedeğin yerini tutmaz.** Bazı kurumlar bu yüzden bilerek birkaç saat geriden gelen bir standby daha kurar. Asıl çare yine [[53]]. bölümdeki flashback ve yedektir.
```

> [!is] Raporu standby'da çalıştırmak
> Standby'ı okumaya açık tutmak **Active Data Guard** adıyla ayrıca lisanslanır. Şirketinde varsa ağır raporlar oraya gönderilir. Raporun geçici tabloya ya da log tablosuna yazıyorsa orada `ORA-16000` alırsın, çünkü veritabanı salt okunurdur.

## True Cache: veritabanının önünde bir bellek {23ai+}

Uygulamaların çoğu yazdığından çok daha fazla okur. **True Cache**, primary'nin önüne konan, neredeyse disksiz bir Oracle'dır. İstenen blokları bellekte tutar, primary'den gelen redo ile güncel kalır. Ayrı bir cache ürünü gibi "bu kaydı ne zaman silsem" derdi yoktur, üstüne normal SQL yazarsın.

Karşılığında veri çok az geriden gelebilir. Kargo takip ekranı için sorun değil. "Son koltuğu satıyorum" diyen ekran ise primary'den okumalı.

## Sharding: tek makine yetmeyince

[[48]]. bölümde tabloyu aynı veritabanının içinde böldük. **Sharding** (Oracle'daki adı Globally Distributed Database) satırları **ayrı veritabanlarına** böler. Her müşteri tek bir parçada yaşar, uygulama müşteri numarasıyla doğru makineye gider.

```cizim Müşteri numarasına göre üç ayrı veritabanı
boyut: 900 260
kutu: uyg 20 100 200 | Uygulama | musteri_id = 7
kutu: yon 300 100 210 k2 | Yönlendirici | 7 hangi parçada?
kutu: a 640 15 230 bos | Shard 1 | 1, 4, 9 …
kutu: b 640 100 230 k1 | Shard 2 | 2, 7, 8 …
kutu: c 640 185 230 bos | Shard 3 | 3, 5, 6 …
ok: uyg yon
ok: yon b
```

Numarayı üçe bölüp kalana göre dağıtmak akla ilk gelen yol. Dördüncü makine gelene kadar iyi çalışır:

```sql
SELECT CASE WHEN MOD(n, 3) = MOD(n, 4) THEN 'yerinde kalır' ELSE 'taşınır' END AS durum,
       COUNT(*) AS musteri
FROM   (SELECT LEVEL AS n CONNECT BY LEVEL <= 12000)
GROUP  BY durum;
```

Satırların dörtte üçü yer değiştiriyor. Oracle bunun yerine veriyi **çok sayıda küçük parçaya** (chunk) böler, makinelere satır değil parça dağıtır. Yeni makine gelince herkes birkaç parça verir:

```sql
WITH parca AS (
  SELECT LEVEL AS parca_no, MOD(LEVEL, 3) + 1 AS shard CONNECT BY LEVEL <= 360
), yeni AS (
  SELECT parca_no, shard,
         CASE WHEN ROW_NUMBER() OVER (PARTITION BY shard ORDER BY parca_no) > 90 THEN 4 ELSE shard END AS yeni_shard
  FROM   parca
)
SELECT yeni_shard, COUNT(*) AS parca, SUM(CASE WHEN shard <> yeni_shard THEN 1 ELSE 0 END) AS tasinan
FROM   yeni
GROUP  BY yeni_shard
ORDER  BY yeni_shard;
```

Bu kez yalnızca dörtte biri taşındı, yani olabilecek en azı.

> [!dikkat] Bedeli sorgularda ödenir
> Tek müşteriye bakan sorgu tek makineye gider, çok hızlıdır. "Bütün şubelerin toplam cirosu" ise her makineye sorulur, sonra birleştirilir. İki müşteri arasında para aktarımı iki ayrı veritabanında tek işlem ister. Sharding'e, partition ve iyi bir index işe yaramadığında geçilir, önce değil.

## GoldenGate: seçerek taşımak

Data Guard veritabanının **tamamını** birebir kopyalar. **GoldenGate** redo'dan değişiklikleri okur, istediğin tabloları istediğin yere taşır. Hedef başka sürüm Oracle ya da başka bir veritabanı olabilir, iki yönlü de çalışabilir. En sık iki yerde görürsün:

- **Kesintisiz sürüm yükseltme:** yeni sistem yanda kurulur, değişiklikler akar, bir gece adres değiştirilir.
- **Veri ambarı besleme:** gece toplu aktarım yerine gün boyu küçük damlalar.

İki yönlü kurulumda aynı satırı iki tarafta aynı anda değiştirirsen kimin kazanacağına önceden karar vermen gerekir.

## Kod yazan için dört kural

Bu kurulumların ortak yanı, bağlantının arada bir kopması ve başka yerde yeniden kurulmasıdır. Kodunu buna göre yaz:

1. **Bağlantı adresine tek makine yazma.** Yöneticinin verdiği servis adını kullan. Arkadaki makine değişse de ad aynı kalır.
2. **Tekrar denemeyi güvenli yap.** `COMMIT` gönderdin, cevap gelmeden bağlantı koptu. Kaydedildi mi? Bilemezsin. İkinci deneme ikinci bir ödeme yaratmasın diye işlemin kendi numarasını `UNIQUE` bir sütunda tut.
3. **Okuyan işle yazan işi ayır.** Raporlar ayrı bir servis adıyla bağlansın, yönetici onları standby'a ya da True Cache'e yönlendirebilsin.
4. **Numaradan sıra, bellekten kalıcılık bekleme.** Sequence sırası zaman değildir. Paket değişkeni ([[37]]. bölüm) başka sunucuda yoktur.

İkinci kuralın kodu tanıdık. `odeme` örneğinde uygulama her deneme için aynı `istek_no`'yu gönderir:

```sql
CREATE TABLE tahsilat (
  istek_no   VARCHAR2(36) PRIMARY KEY,
  gonderi_id NUMBER,
  tutar      NUMBER
);
```

```plsql
CREATE OR REPLACE PROCEDURE tahsil_et (p_istek VARCHAR2, p_gonderi NUMBER, p_tutar NUMBER) IS
BEGIN
  INSERT INTO tahsilat VALUES (p_istek, p_gonderi, p_tutar);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Tahsil edildi');
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Bu istek zaten işlenmiş, tekrar tahsil edilmedi');
END;
/

BEGIN
  tahsil_et('istek-7f3a', 1009, 180);
  tahsil_et('istek-7f3a', 1009, 180);   -- bağlantı koptu sandık, tekrar gönderdik
END;
/

SELECT COUNT(*) AS kayit, SUM(tutar) AS toplam FROM tahsilat;
```

## Hangisi kimde var

| Ürün | Free | Enterprise Edition |
|---|---|---|
| RAC | yok | ayrıca lisanslanır |
| Data Guard | yok | içinde |
| Active Data Guard | yok | ayrıca lisanslanır |
| True Cache | bir tane | içinde |
| Sharding | en çok üç shard | içinde, çoğu kurulumda ek lisansla |
| Partitioning | içinde | ayrıca lisanslanır |

> [!bilgi] Bulut ve Exadata
> **Exadata**, Oracle için yapılmış donanımdır: disk tarafı `WHERE` koşulunu kendisi uygular, sunucuya yalnızca gereken satırlar gelir. **Autonomous Database** ise bütün bunları Oracle'ın bulutta işlettiği hizmettir: yedek, yama, index önerisi otomatiktir. İkisinde de yazdığın SQL aynı SQL'dir.

## Alıştırmalar

```alistirma 56.1 Kesintiler ne kadar sürdü?
soru:
`odev_56_yoklama` tablosunda uygulamanın her dakika sorduğu "ayakta mısın" cevabı var: `dakika` (DATE), `durum` (`VAR` ya da `YOK`). Art arda gelen `YOK` dakikalarını bir kesinti say. Her kesinti için `baslangic`, `bitis` (son YOK dakikası) ve `sure` (kaç dakika) getir, başlangıca göre sırala.
ipucu: [[18]]. bölümdeki adalar yöntemi: yalnızca `YOK` satırlarını al, dakikadan sıra numarasını çıkar. Art arda gelenlerde fark aynı kalır.
ipucu: Ondalık kaymasın diye dakikayı önce tam sayıya çevir: `ROUND((dakika - DATE '2026-03-26') * 1440) - ROW_NUMBER() OVER (ORDER BY dakika)`. Bu farka göre grupla.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_56_yoklama PURGE;
CREATE TABLE odev_56_yoklama (dakika DATE, durum VARCHAR2(3));
INSERT INTO odev_56_yoklama
SELECT DATE '2026-03-26' + NUMTODSINTERVAL(LEVEL - 1, 'MINUTE'),
       CASE WHEN LEVEL - 1 BETWEEN 134 AND 141 OR LEVEL - 1 = 600 OR LEVEL - 1 BETWEEN 602 AND 604 THEN 'YOK' ELSE 'VAR' END
CONNECT BY LEVEL <= 1440;
COMMIT;
cozum:
SELECT MIN(dakika) AS baslangic, MAX(dakika) AS bitis, COUNT(*) AS sure
FROM   (SELECT dakika,
               ROUND((dakika - DATE '2026-03-26') * 1440) - ROW_NUMBER() OVER (ORDER BY dakika) AS ada
        FROM   odev_56_yoklama
        WHERE  durum = 'YOK')
GROUP  BY ada
ORDER  BY baslangic;
aciklama:
Toplam 12 dakika kesinti var. Günde 1440 dakika olduğuna göre erişilebilirlik yüzde 99,17. "Yüzde 99,9" sözü verildiyse bir günde en çok 1,4 dakika kapalı kalınabilirdi.
ek:
UPDATE odev_56_yoklama SET durum = 'YOK' WHERE dakika >= TO_DATE('2026-03-26 23:58', 'YYYY-MM-DD HH24:MI');
INSERT INTO odev_56_yoklama SELECT DATE '2026-03-27' + NUMTODSINTERVAL(LEVEL - 1, 'MINUTE'), CASE WHEN LEVEL <= 2 THEN 'YOK' ELSE 'VAR' END FROM dual CONNECT BY LEVEL <= 60;
yanlis: 10:01'de bir dakika düzelmişti
SELECT TO_DATE('2026-03-26 02:14', 'YYYY-MM-DD HH24:MI') AS baslangic, TO_DATE('2026-03-26 02:21', 'YYYY-MM-DD HH24:MI') AS bitis, 8 AS sure
UNION ALL SELECT TO_DATE('2026-03-26 10:00', 'YYYY-MM-DD HH24:MI'), TO_DATE('2026-03-26 10:04', 'YYYY-MM-DD HH24:MI'), 5 ORDER BY 1;
yanlis: Saat başına gruplamak
SELECT MIN(dakika) AS baslangic, MAX(dakika) AS bitis, COUNT(*) AS sure FROM odev_56_yoklama WHERE durum = 'YOK' GROUP BY TRUNC(dakika, 'HH24') ORDER BY 1;
yanlis: Süreyi bir eksik bulmak
SELECT MIN(dakika) AS baslangic, MAX(dakika) AS bitis, ROUND((MAX(dakika) - MIN(dakika)) * 1440) AS sure FROM (SELECT dakika, ROUND((dakika - DATE '2026-03-26') * 1440) - ROW_NUMBER() OVER (ORDER BY dakika) AS ada FROM odev_56_yoklama WHERE durum = 'YOK') GROUP BY ada ORDER BY 1;
yanlis: Günleri ayrı ayrı ele almak, gece yarısını geçen kesinti ikiye bölünür
SELECT MIN(dakika) AS baslangic, MAX(dakika) AS bitis, COUNT(*) AS sure
FROM   (SELECT dakika, ROUND((dakika - TRUNC(dakika)) * 1440) - ROW_NUMBER() OVER (PARTITION BY TRUNC(dakika) ORDER BY dakika) AS ada, TRUNC(dakika) AS gun
        FROM odev_56_yoklama WHERE durum = 'YOK')
GROUP  BY gun, ada ORDER BY baslangic;
dogru: MATCH_RECOGNIZE ile
SELECT baslangic, bitis, sure
FROM   odev_56_yoklama
MATCH_RECOGNIZE (
  ORDER BY dakika
  MEASURES FIRST(dakika) AS baslangic, LAST(dakika) AS bitis, COUNT(*) AS sure
  PATTERN (yok+)
  DEFINE yok AS durum = 'YOK')
ORDER  BY baslangic;
```

```alistirma 56.2 Bina yandı, ne kaybettik?
soru:
`odev_56_redo` primary'de commit edilen işlemleri tutuyor: `islem_no`, `commit_zamani`, `standby_zamani` (standby'a vardığı an, hiç varmadıysa NULL). Primary tam `2026-03-26 14:30:00`'da gitti. Tek satırda `kayip_islem` (o ana kadar commit edilmiş ama standby'a varmamış işlem sayısı) ve `kayip_saniye` (kaybolan ilk işlemin commit'inden kaza anına kadar geçen saniye) getir.
ipucu: Kayıp olan işlem kazadan önce commit edilmiş ama kaza anında standby'da yok. Hiç varmamış ya da kazadan sonra varmış olabilir.
ipucu: `commit_zamani <= … AND (standby_zamani IS NULL OR standby_zamani > …)`. Burada `OR` var, parantezi unutma. İlk kaybolan işlem `MIN(commit_zamani)`.
hazirlik:
DROP TABLE IF EXISTS odev_56_redo PURGE;
CREATE TABLE odev_56_redo (islem_no NUMBER, commit_zamani DATE, standby_zamani DATE);
INSERT INTO odev_56_redo
SELECT n, d, CASE WHEN n <= 40 THEN d + 2/86400 WHEN n <= 43 THEN d + 30/86400 END
FROM   (SELECT LEVEL AS n, TO_DATE('2026-03-26 14:29:00', 'YYYY-MM-DD HH24:MI:SS') + LEVEL / 86400 AS d CONNECT BY LEVEL <= 62);
COMMIT;
cozum:
SELECT COUNT(*) AS kayip_islem,
       ROUND((TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS') - MIN(commit_zamani)) * 86400) AS kayip_saniye
FROM   odev_56_redo
WHERE  commit_zamani <= TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS')
AND    (standby_zamani IS NULL OR standby_zamani > TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS'));
aciklama:
`kayip_saniye` o kazanın gerçekleşen RPO'sudur. Toplantıda konuşulan "en çok 5 saniye kaybederiz" sözünü böyle bir tabloyla sınarsın.
ek:
INSERT INTO odev_56_redo VALUES (100, TO_DATE('2026-03-26 14:29:05', 'YYYY-MM-DD HH24:MI:SS'), NULL);
INSERT INTO odev_56_redo VALUES (101, TO_DATE('2026-03-26 14:29:50', 'YYYY-MM-DD HH24:MI:SS'), TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS'));
yanlis: Yalnızca NULL olanlara bakmak
SELECT COUNT(*) AS kayip_islem, ROUND((TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS') - MIN(commit_zamani)) * 86400) AS kayip_saniye FROM odev_56_redo WHERE standby_zamani IS NULL;
yanlis: Parantezi unutmak
SELECT COUNT(*) AS kayip_islem, ROUND((TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS') - MIN(commit_zamani)) * 86400) AS kayip_saniye FROM odev_56_redo WHERE commit_zamani <= TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS') AND standby_zamani IS NULL OR standby_zamani > TO_DATE('2026-03-26 14:20:00', 'YYYY-MM-DD HH24:MI:SS');
dogru: Boş varış zamanını çok ileri bir tarih saymak
SELECT COUNT(*) AS kayip_islem,
       ROUND((TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS') - MIN(commit_zamani)) * 24 * 60 * 60) AS kayip_saniye
FROM   odev_56_redo
WHERE  commit_zamani <= TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS')
AND    NVL(standby_zamani, DATE '9999-01-01') > TO_DATE('2026-03-26 14:30:00', 'YYYY-MM-DD HH24:MI:SS');
```

```alistirma 56.3 Dördüncü makine geldi
soru:
`odev_56_parca` tablosunda 24 parça üç makineye sekizer sekizer dağıtılmış (`parca_no`, `shard`). Dördüncü makine geldi. `shard` sütununu öyle güncelle ki dört makinede de **altışar** parça olsun ve **olabilecek en az parça** yer değiştirsin. Bittiğinde `COMMIT` et.
ipucu: Her makine ikişer parça verecek. Her makinenin 6'dan sonraki parçalarını bul, yalnızca onları taşı.
ipucu: `ROW_NUMBER() OVER (PARTITION BY shard ORDER BY parca_no)` sonucu 6'dan büyük olanlar için `SET shard = 4`
tur: VERI
hazirlik:
DROP TABLE IF EXISTS odev_56_parca PURGE;
DROP TABLE IF EXISTS odev_56_eski PURGE;
CREATE TABLE odev_56_parca (parca_no NUMBER PRIMARY KEY, shard NUMBER);
INSERT INTO odev_56_parca SELECT LEVEL, MOD(LEVEL, 3) + 1 CONNECT BY LEVEL <= 24;
CREATE TABLE odev_56_eski AS SELECT * FROM odev_56_parca;
COMMIT;
cozum:
UPDATE odev_56_parca
SET    shard = 4
WHERE  parca_no IN (SELECT parca_no
                    FROM   (SELECT parca_no,
                                   ROW_NUMBER() OVER (PARTITION BY shard ORDER BY parca_no) AS sira
                            FROM   odev_56_parca)
                    WHERE  sira > 6);
COMMIT;
yanlis: Hepsini baştan dağıtmak
UPDATE odev_56_parca SET shard = MOD(parca_no, 4) + 1;
COMMIT;
yanlis: Son altı parçayı vermek
UPDATE odev_56_parca SET shard = 4 WHERE parca_no IN (3, 6, 9, 12, 15, 18);
COMMIT;
test:
esit('Toplam parça', say('SELECT COUNT(*) FROM odev_56_parca'), 24);
esit('Dördüncü makinedeki parça', say('SELECT COUNT(*) FROM odev_56_parca WHERE shard = 4'), 6);
esit('Altı parçası olan makine', say('SELECT COUNT(*) FROM (SELECT shard FROM odev_56_parca GROUP BY shard HAVING COUNT(*) = 6)'), 4);
esit('Yer değiştiren parça', say('SELECT COUNT(*) FROM odev_56_parca p JOIN odev_56_eski e ON e.parca_no = p.parca_no WHERE e.shard <> p.shard'), 6);
dogru: Son ikişer parçayı değil, ilk ikişer parçayı vermek
UPDATE odev_56_parca SET shard = 4 WHERE parca_no <= 6;
COMMIT;
```
