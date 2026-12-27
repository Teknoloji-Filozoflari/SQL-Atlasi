---
no: 74
ad: Özel index ve tablolar: bitmap, IOT, cluster
kisim: 6
ozet: Satırı index'in içinde saklayan tablo, iki tabloyu aynı bloğa koyan cluster, ters çevrilmiş anahtar, sıkıştırılmış index, bitmap. Hangisi neyi çözer, neyi bozar?
---
Bu ana kadar kurduğun her tablo aynı türdendi: satır, boş yer neredeyse oraya yazılır. Adı **heap**, yani yığın. Index'lerin de hepsi B-tree'ydi. İşlerin büyük çoğunluğu için doğru seçim bunlardır.

Bu bölümdekiler azınlık için. Her biri tek bir derdi çok iyi çözer, karşılığında başka bir şeyi pahalı yapar. İş yerinde hazır kurulmuş birine rastladığında ne olduğunu anlaman, yeni bir tablo tasarlarken de "burada işe yarar mı?" diye sorabilmen için hepsine bakacağız.

```sql ad="Arşiv"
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
```

## Satırı index'in içinde saklamak

Her kargonun yolculuğu beş olaydan oluşsun: kabul edildi, yola çıktı, şubeye vardı… Olaylar oldukça tabloya ekleniyor. Bir kargonun beş satırı da farklı günlerde yazıldığı için tablonun beş ayrı yerinde duruyor:

```sql
DROP TABLE IF EXISTS olay_yigin PURGE;
CREATE TABLE olay_yigin (
  takip_no VARCHAR2(12),
  sira     NUMBER,
  olay     VARCHAR2(20),
  zaman    DATE,
  CONSTRAINT olay_yigin_pk PRIMARY KEY (takip_no, sira)
);

INSERT INTO olay_yigin
SELECT a.takip_no, n.sira, 'OLAY ' || n.sira, a.kabul_tarihi + n.sira
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 5) n
CROSS JOIN (SELECT takip_no, kabul_tarihi FROM arsiv WHERE arsiv_id <= 20000) a
ORDER BY n.sira, a.takip_no;
COMMIT;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'OLAY_YIGIN');
END;
/
```

```plan Yığın tablo: önce index, sonra beş ayrı blok
SELECT *
FROM   olay_yigin
WHERE  takip_no = 'AR00001234'
ORDER  BY sira
===
2: Beş olayın adresi index'te yan yana.
1: Ama satırların kendisi beş ayrı blokta. Her adres için bir blok açıldı.
```

Bu tabloya hep takip numarasıyla gidiliyor. Index'i var, index zaten takip numarasına göre dizili. O zaman satırı ayrı bir yerde tutmak yerine **index'in içine** koysak?

```sql
DROP TABLE IF EXISTS olay_iot PURGE;
CREATE TABLE olay_iot (
  takip_no VARCHAR2(12),
  sira     NUMBER,
  olay     VARCHAR2(20),
  zaman    DATE,
  CONSTRAINT olay_iot_pk PRIMARY KEY (takip_no, sira)
) ORGANIZATION INDEX;

INSERT INTO olay_iot SELECT * FROM olay_yigin;
COMMIT;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'OLAY_IOT');
END;
/
```

```plan IOT: index'e varınca satıra da vardın
SELECT *
FROM   olay_iot
WHERE  takip_no = 'AR00001234'
ORDER  BY sira
===
1: Ağaçtan inildi, beş satır yaprakta yan yana duruyordu. Gidilecek bir tablo yok, çünkü tablonun kendisi bu index. Sıralama da gerekmedi.
```

Buna **index-organized table**, kısaca **IOT** denir. Farkı tek kelime: `ORGANIZATION INDEX`. Satırlar hep birincil anahtar sırasında durur, sonradan eklenen de yerine yerleşir. [[73]]. bölümde tabloyu elle dizmiştik ve düzen zamanla bozuluyordu, burada bozulmaz.

```cizim Yığın tablo ve IOT
boyut: 900 400
yazi: 40 36 | Yığın: index ayrı, satırlar dağınık
kutu: i1 40 55 230 k1 | Index yaprağı | 1234·1 1234·2 1234·3
kutu: h1 420 55 120 bos | Blok 12 | 1234·1 KABUL
kutu: h2 575 55 120 bos | Blok 131 | 1234·2 YOLDA
kutu: h3 730 55 120 bos | Blok 250 | 1234·3 VARDI
ok: i1 h1
ok: h1 h2 kesik
ok: h2 h3 kesik
yazi: 40 225 | IOT: yaprağın içinde satırın kendisi var
kutu: o1 40 245 380 k2 | Yaprak | 1234·1 KABUL · 1234·2 YOLDA · 1234·3 VARDI
kutu: o2 480 245 370 k2 | Sıradaki yaprak | 1235·1 KABUL · 1235·2 YOLDA …
ok: o1 o2
yazi: 40 380 | Aynı bilgi iki yerde değil, tek yerde. Yer de kazanılır.
```

Ne zaman düşünmelisin: tabloya **neredeyse hep birincil anahtarla** (ya da anahtarın başıyla) gidiliyorsa ve satır darsa. Çoktan çoğa bağlayan ara tablolar, kod listeleri, "müşterinin son ayarları" gibi tablolar buna uyar.

Bedelleri:

- Birincil anahtar zorunludur, satır eklerken yerini bulmak gerekir.
- Satır genişse yaprağa az satır sığar, ağaç şişer.
- Başka sütuna index kurarsan o index satırın yerini tam bilemez, çünkü satırlar yer değiştirir. Anahtarla yeniden arar:

```sql
CREATE INDEX olay_iot_zaman_ix ON olay_iot (zaman);
```

```plan IOT'de ikinci index
SELECT *
FROM   olay_iot
WHERE  zaman = (SELECT MIN(zaman) FROM olay_iot)
===
4: En eski zaman, index'in en solundaki tek yaprakta.
3: Tek değer.
2: Bu zamana ait kayıt bulundu. Yanında adres yerine satırın **birincil anahtarı** ve eskimiş olabilecek bir yer tahmini var.
1: Anahtarla ana ağaca girildi ve satır oradan alındı.
```

## İki tabloyu aynı bloğa koymak

IOT tek tablonun satırlarını yan yana getirdi. **Cluster** iki tablonun satırlarını yan yana getirir: kargo ile olayları aynı blokta durur.

Önce ortak yer (cluster) kurulur, sonra tablolar "ben orada duracağım" der:

```sql
DROP CLUSTER IF EXISTS kargo_cl INCLUDING TABLES;
DROP TABLE IF EXISTS c_olay PURGE;
DROP TABLE IF EXISTS c_kargo PURGE;

CREATE CLUSTER kargo_cl (kargo_id NUMBER) SIZE 600;
CREATE INDEX kargo_cl_ix ON CLUSTER kargo_cl;

CREATE TABLE c_kargo (
  kargo_id NUMBER CONSTRAINT c_kargo_pk PRIMARY KEY,
  takip_no VARCHAR2(12),
  ucret    NUMBER
) CLUSTER kargo_cl (kargo_id);

CREATE TABLE c_olay (
  kargo_id NUMBER,
  sira     NUMBER,
  olay     VARCHAR2(20)
) CLUSTER kargo_cl (kargo_id);

INSERT INTO c_kargo
SELECT arsiv_id, takip_no, ucret FROM arsiv WHERE arsiv_id <= 20000;

INSERT INTO c_olay
SELECT a.arsiv_id, n.sira, 'OLAY ' || n.sira
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 5) n
CROSS JOIN (SELECT arsiv_id FROM arsiv WHERE arsiv_id <= 20000) a
ORDER BY n.sira, a.arsiv_id;
COMMIT;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'C_KARGO');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'C_OLAY');
END;
/
```

`SIZE 600`, "bir kargonun her şeyi için yaklaşık 600 byte ayır" demek. Bu sayı bir bloğa kaç kargo sığacağını belirler. Küçük verirsen satırlar başka bloğa taşar, büyük verirsen blokların çoğu boş kalır.

```plan Beş olay için tek blok
SELECT k.takip_no, o.sira, o.olay
FROM   c_kargo k
JOIN   c_olay  o ON o.kargo_id = k.kargo_id
WHERE  k.kargo_id = 1234
===
3: Kargonun adresi birincil anahtardan bulundu.
2: Kargonun satırı alındı.
5: 1234 anahtarının hangi blokta durduğu cluster'ın index'inden öğrenildi. Bu index'te satır başına değil, **anahtar başına** tek kayıt var.
4: Beş olay tek blokta yan yana duruyordu. `TABLE ACCESS CLUSTER`, "bu anahtarın bloğundaki satırları al" demek.
1: Kargo ve beş olayı birleşti.
```

Şimdi öbür yüzü. Yalnızca kargoların ücretini toplayalım. Tek başına küçücük bir tablo:

```plan Küçük tabloyu okumak için ikisini de okumak
SELECT SUM(ucret)
FROM   c_kargo
===
2: 20 bin kısa satır sıradan bir tabloda yüz blok bile tutmazdı. Ama aralarında 100 bin olay satırı ve ayrılmış boş yerler var. Hepsi okundu.
1: Toplam.
```

Bir de `TRUNCATE` ile vedalaşırsın, çünkü blokta yalnızca senin satırların durmuyor:

```sql hata
TRUNCATE TABLE c_kargo;
```

Aynı fikrin bir türü daha var: **hash cluster**. Orada index de yoktur. Oracle anahtardan bir hesapla blok numarasını bulur ve doğrudan oraya gider:

```sql
DROP CLUSTER kargo_cl INCLUDING TABLES;
DROP CLUSTER IF EXISTS h_kargo_cl INCLUDING TABLES;
DROP TABLE IF EXISTS h_kargo PURGE;

CREATE CLUSTER h_kargo_cl (kargo_id NUMBER)
  SIZE 150 SINGLE TABLE HASHKEYS 200000;

CREATE TABLE h_kargo (
  kargo_id NUMBER,
  takip_no VARCHAR2(12),
  ucret    NUMBER,
  notlar   VARCHAR2(80)
) CLUSTER h_kargo_cl (kargo_id);

INSERT INTO h_kargo
SELECT arsiv_id, takip_no, ucret, notlar FROM arsiv;
COMMIT;

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'H_KARGO');
END;
/
```

```plan Index yok, tek blok
SELECT *
FROM   h_kargo
WHERE  kargo_id = 5000
===
1: Numaradan blok hesaplandı, blok açıldı, satır orada. B-tree'de dört blok gereken iş bir blokta bitti.
```

```plan Aralık sorunca hesap işe yaramıyor
SELECT *
FROM   h_kargo
WHERE  kargo_id BETWEEN 5000 AND 5005
===
1: Hesap yalnızca tam değer için çalışır. 5000 ile 5001 bambaşka bloklarda olabilir, o yüzden her şey okundu. Yer de baştan ayrıldığı için okunan blok sıradan tablodan fazla.
```

> [!is] Cluster'a ne zaman rastlarsın?
> Günlük uygulama tablolarında neredeyse hiç. Ama Oracle'ın kendi sözlüğü böyle kurulu: bir tablonun kaydı, sütunları ve index'leri hep birlikte okunduğu için aynı cluster'da durur. Kendi tablolarında düşünmen için üç şart bir arada olmalı: iki tablo hep birlikte okunuyor, tek başına taranmıyor, anahtar da değişmiyor.

```sql
DROP CLUSTER h_kargo_cl INCLUDING TABLES;
```

## Ters çevrilmiş anahtar

Numarası sıradan artan bir tabloya aynı anda yüzlerce kişi satır ekliyor. 500.001, 500.002, 500.003… Index sıralı olduğu için bu kayıtların hepsi **en sağdaki yaprağa** yazılmak zorunda. Herkes aynı bloğu bekler. Çözümlerden biri anahtarı ters çevirip yazmaktır:

```sql
CREATE UNIQUE INDEX arsiv_ters_ux ON arsiv (arsiv_id) REVERSE;

SELECT arsiv_id,
       RAWTOHEX(UTL_RAW.CAST_FROM_NUMBER(arsiv_id))                  AS duz,
       RAWTOHEX(UTL_RAW.REVERSE(UTL_RAW.CAST_FROM_NUMBER(arsiv_id))) AS ters
FROM   arsiv
WHERE  arsiv_id IN (123455, 123456, 123457)
ORDER  BY arsiv_id;
```

İki sütun, sayının diskte duran byte'larını gösteriyor. Düz halde üç numaranın yalnızca **son** byte'ı farklı, yani index'te yan yana dururlar. Ters çevrilince fark **ilk** byte'a geçti, yani index'in üç ayrı yerine yazılırlar. Yük dağıldı.

Bedelini tahmin etmişsindir:

```tahmin
`arsiv_id` üzerinde tek index var, o da `REVERSE`. Bu sorgu ne yapar?
~~~
SELECT * FROM arsiv
WHERE  arsiv_id BETWEEN 5000 AND 5010;
~~~
- Index'in 11 kaydını yan yana okur
* Bütün tabloyu okur
- Index'i ters yönde okur
> 5000 ile 5001 artık index'te komşu değil. "Şuradan başla, yana doğru oku" diyecek bir yer kalmadı. `REVERSE` index yalnızca `=` ile aramada iş görür.
```

```plan Eşitlik: çalışıyor
SELECT *
FROM   arsiv
WHERE  arsiv_id = 5000
===
2: Aranan numara da ters çevrildi, tek kayıt bulundu.
1: Satır alındı.
```

```plan Aralık: çalışmıyor
SELECT *
FROM   arsiv
WHERE  arsiv_id BETWEEN 5000 AND 5010
===
1: On bir satır için bütün tablo okundu.
```

Geri almak için index'i silmen gerekmez:

```sql
ALTER INDEX arsiv_ters_ux REBUILD NOREVERSE;

SELECT index_name, index_type FROM user_indexes WHERE index_name = 'ARSIV_TERS_UX';
```

## Tekrar eden baş değerleri bir kez yazmak

`(durum, sube_id)` index'inde 200 bin kayıt var ama yalnızca on sekiz farklı çift. `TESLIM, 5` aynı yaprağa yüzlerce kez yazılıyor. **Index key compression** tekrar eden baş kısmı yaprakta bir kez yazar, altına yalnızca adresleri dizer:

```sql
CREATE INDEX arsiv_duz_ix     ON arsiv (durum, sube_id);
CREATE INDEX arsiv_sikisik_ix ON arsiv (durum, sube_id, 1) COMPRESS 2;

SELECT index_name, leaf_blocks, compression, prefix_length
FROM   user_indexes
WHERE  index_name IN ('ARSIV_DUZ_IX', 'ARSIV_SIKISIK_IX')
ORDER  BY index_name;
```

`COMPRESS 2`, "ilk iki sütunu ortak kısım say" demek. Doğru sayı kaç? Oracle hesaplayıp söyler. `ANALYZE INDEX` sonucu `INDEX_STATS` görünümüne tek satır olarak yazar:

```sql
ANALYZE INDEX arsiv_duz_ix VALIDATE STRUCTURE;

SELECT name, lf_blks, opt_cmpr_count, opt_cmpr_pctsave
FROM   index_stats;
```

`OPT_CMPR_COUNT` önerilen sayı, `OPT_CMPR_PCTSAVE` kazanılacak yer yüzdesi. Baş kısmı tekrar etmeyen bir index'te sıkıştırma ters teper, çünkü her kayıt için bir de ortak kısım başlığı yazılır. Takip numarası her satırda farklı:

```sql
CREATE INDEX arsiv_takip_ix  ON arsiv (takip_no);
CREATE INDEX arsiv_takip2_ix ON arsiv (takip_no, 1) COMPRESS 1;

SELECT index_name, leaf_blocks
FROM   user_indexes
WHERE  index_name IN ('ARSIV_TAKIP_IX', 'ARSIV_TAKIP2_IX')
ORDER  BY leaf_blocks;
```

> [!dikkat] ANALYZE çalışırken tablo kilitlenir
> `VALIDATE STRUCTURE` bitene kadar kimse o tabloda satır değiştiremez. İş yerinde canlı tabloda değil, bir kopyasında dene. Sonucu da yalnızca aynı oturumda, son incelenen index için görürsün.

> [!bilgi] Lisansına bak
> Index key compression (`COMPRESS n`) yalnızca Enterprise Edition'da vardır. Oracle 12c'den beri sayıyı kendi seçen bir türü daha var, `COMPRESS ADVANCED LOW`. O da ayrıca ücretli Advanced Compression paketini ister. IOT, cluster ve ters index bu listede değil, Standard Edition'da da kullanılır.

## Bitmap: her değer için bir var/yok listesi

`durum` sütununda üç farklı değer var. B-tree index 200 bin kaydı tek tek yazar. **Bitmap index** ise her değer için uzun bir 0/1 dizisi tutar: "1. satır TESLIM mi? 1. 2. satır? 1. 3. satır? 0…" Sonra bu diziyi sıkıştırır.

```sql
DROP INDEX arsiv_duz_ix;
DROP INDEX arsiv_sikisik_ix;
DROP INDEX arsiv_takip_ix;
DROP INDEX arsiv_takip2_ix;

CREATE BITMAP INDEX b_durum ON arsiv (durum);
CREATE BITMAP INDEX b_sube  ON arsiv (sube_id);
CREATE BITMAP INDEX b_ucret ON arsiv (ucret);

SELECT index_name, leaf_blocks, distinct_keys
FROM   user_indexes
WHERE  index_name IN ('B_DURUM', 'B_SUBE', 'B_UCRET')
ORDER  BY leaf_blocks;
```

Düz `(durum, sube_id)` index'i beş yüzden fazla yapraktı. Bitmap'ler onun yanında yok gibi. Asıl güçleri ise birbirine eklenebilmeleri. İki liste arasında "ikisi de 1 mi?" diye sormak bilgisayar için en hızlı iştir:

```cizim İki var/yok listesini üst üste koymak
boyut: 900 330
kutu: b1 40 40 260 k1 | durum = IADE | 0 0 1 0 0 1 0 1
kutu: b2 40 180 260 k1 | sube_id = 5 | 1 0 1 0 0 0 0 1
kutu: ve 400 110 160 bos | BITMAP AND | ikisi de 1 mi?
kutu: so 640 110 220 k2 | sonuç | 0 0 1 0 0 0 0 1
ok: b1 ve
ok: b2 ve
ok: ve so
yazi: 40 310 | Saymak için 1'leri saymak yeter. Tabloya gidilmez.
```

```plan Üç bitmap, tablo yok
SELECT COUNT(*)
FROM   arsiv
WHERE  durum = 'IADE'
AND    sube_id IN (5, 6)
===
4: `IADE` listesi alındı.
6: 5. şubenin listesi alındı.
7: 6. şubenin listesi alındı.
5: İki şubenin listeleri "ya biri ya öteki" diye birleştirildi (`OR`).
3: Çıkan liste `IADE` listesiyle "ikisi de" diye birleştirildi (`AND`).
2: 1'ler sayıldı.
1: Tek sayı.
```

Kaç şart olacağını önceden bilmediğin rapor ekranlarında B-tree ile her birleşim için ayrı index gerekir. Bitmap'te her sütuna bir tane kurarsın, Oracle o anki sorguya göre birleştirir.

### Neden canlı tabloda kullanılmaz

Bitmap'te tek bir kayıt binlerce satırı anlatır. Sen bir satırı değiştirdiğinde o kaydın **tamamı** kilitlenir. Aşağıda iki ayrı transaction, iki **farklı** kargonun durumunu değiştiriyor. İkinci transaction'ı aynı bloğun içinden açmak için [[44]]. bölümdeki `AUTONOMOUS_TRANSACTION`'ı kullandık:

```plsql hata
DECLARE
  PROCEDURE baska_kullanici IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE arsiv SET durum = 'KAYIP' WHERE arsiv_id = 100;
    COMMIT;
  END;
BEGIN
  UPDATE arsiv SET durum = 'KAYIP' WHERE arsiv_id = 1;
  baska_kullanici;
END;
/
```

1 numaralı ve 100 numaralı kargo farklı satırlar. B-tree index olsaydı ikisi birbirini hiç görmezdi. Burada ikinci transaction birincinin kilidini beklemeye başladı, birincisi de ikincinin bitmesini bekliyordu. Oracle kısır döngüyü fark edip birini iptal etti. Gerçek hayatta iki ayrı kullanıcı olurdu ve ikincisi, birincisi `COMMIT` diyene kadar ekrana bakardı.

```sql
ROLLBACK;
```

O yüzden kural kısa: **bitmap, gece doldurulup gündüz okunan tablolar içindir.** Yüklemeden önce index'i `UNUSABLE` yapıp sonra yeniden kurmak da yaygın bir yoldur ([[48]]. bölümde benzerini gördün).

### Başka tablonun sütununa bitmap

"Ankara'daki şubelerden kabul edilen kargolar" diye sorunca şehir `sube` tablosunda, kargolar `arsiv`'de. Bitmap index'i iki tablonun birleşimi üzerine kurabilirsin. Adı **bitmap join index**. Yalnız onu görelim diye öbür ikisini kaldırıyoruz:

```sql
DROP INDEX b_sube;
DROP INDEX b_ucret;

CREATE BITMAP INDEX b_sehir ON arsiv (s.sehir)
FROM   arsiv a, sube s
WHERE  a.sube_id = s.sube_id;
```

```plan JOIN yazdık, JOIN yapılmadı
SELECT COUNT(*)
FROM   arsiv a
JOIN   sube  s ON s.sube_id = a.sube_id
WHERE  s.sehir = 'Ankara'
===
3: "Şehri Ankara olan arşiv satırları" listesi index'te hazırdı.
2: 1'ler sayıldı.
1: Sonuç. Planda ne `SUBE` ne de `ARSIV` var.
```

Bunun için `sube.sube_id`'nin birincil anahtar olması şart, yoksa bir kargo iki kez sayılabilirdi. Bedeli de bitmap'inkinden ağır: bir şubenin şehrini değiştirmek arşivin index'ini de değiştirir.

```sql
DROP INDEX b_sehir;
```

> [!bilgi] Lisansına bak
> Bitmap index ve bitmap join index yalnızca Enterprise Edition'da vardır. İş yerindeki sürümü `SELECT banner_full FROM v$version` söyler. Deneme için kullandığımız ücretsiz Oracle'da hepsi açıktır, bu yüzden "bende çalıştı" iş yerinde de çalışacağı anlamına gelmez.

## Hangisi ne zaman?

| Yapı | Çözdüğü dert | Bozduğu şey |
|---|---|---|
| IOT | hep anahtarla okunan dar tablo | geniş satır, çok ikinci index |
| Index cluster | hep birlikte okunan iki tablo | tek başına tarama, `TRUNCATE` |
| Hash cluster | tek numarayla arama, büyüklüğü belli tablo | aralık arama, büyüyen tablo |
| `REVERSE` index | herkesin aynı yaprağa yazması | `BETWEEN`, `<`, `>` ile aramak |
| `COMPRESS n` | baş sütunları çok tekrar eden index | tekrar etmeyende yer kaybı |
| Bitmap index | az farklı değer, serbest birleşen şartlar | aynı anda yazan kullanıcılar |

Emin değilsen sıradan tablo ve B-tree. Buradakilere geçmek için önce [[46]]. bölümdeki gibi ölçülmüş bir derdin olmalı.

```alistirma 74.1 Hep numarayla okunan tablo
soru:
`odev_74_kaynak` tablosunda 20 bin kargonun olayları var: `takip_no`, `sira`, `olay`, `zaman`. Aynı satırları `odev_74_olay` adında bir **index-organized table** olarak kur. Bir kargonun olayları sırayla ve yan yana dursun.

Ekranın sorgusu şu:

~~~
SELECT * FROM odev_74_olay WHERE takip_no = 'AR00001234' ORDER BY sira;
~~~
ipucu: IOT'de satırların sırasını birincil anahtar belirler. Hangi sütun başta olmalı?
ipucu: `CREATE TABLE … (…, CONSTRAINT … PRIMARY KEY (takip_no, sira)) ORGANIZATION INDEX`, arkasından `INSERT … SELECT` ve `COMMIT`.
tur: NESNE
nesne: odev_74_olay
hazirlik:
DROP TABLE IF EXISTS odev_74_olay PURGE;
DROP TABLE IF EXISTS odev_74_kaynak PURGE;
CREATE TABLE odev_74_kaynak AS
SELECT 'AR' || TO_CHAR(k.no, 'FM00000000') AS takip_no,
       s.sira,
       'OLAY ' || s.sira                   AS olay,
       DATE '2024-01-01' + s.sira + MOD(k.no, 90) AS zaman
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 5) s
CROSS JOIN (SELECT level AS no FROM dual CONNECT BY level <= 20000) k
ORDER BY s.sira, k.no;
cozum:
CREATE TABLE odev_74_olay (
  takip_no VARCHAR2(12),
  sira     NUMBER,
  olay     VARCHAR2(20),
  zaman    DATE,
  CONSTRAINT odev_74_olay_pk PRIMARY KEY (takip_no, sira)
) ORGANIZATION INDEX;

INSERT INTO odev_74_olay SELECT * FROM odev_74_kaynak;
COMMIT;
aciklama:
Tek adımda da olur: `CREATE TABLE odev_74_olay (takip_no, sira, olay, zaman, CONSTRAINT … PRIMARY KEY (takip_no, sira)) ORGANIZATION INDEX AS SELECT …`. Bu yazımda sütunların türü verilmez, kaynaktan gelir.
yanlis: Sıradan tablo ve birincil anahtar
CREATE TABLE odev_74_olay (takip_no VARCHAR2(12), sira NUMBER, olay VARCHAR2(20), zaman DATE,
  CONSTRAINT odev_74_olay_pk PRIMARY KEY (takip_no, sira));
INSERT INTO odev_74_olay SELECT * FROM odev_74_kaynak;
COMMIT;
yanlis: Anahtarın sırası ters
CREATE TABLE odev_74_olay (takip_no VARCHAR2(12), sira NUMBER, olay VARCHAR2(20), zaman DATE,
  CONSTRAINT odev_74_olay_pk PRIMARY KEY (sira, takip_no)) ORGANIZATION INDEX;
INSERT INTO odev_74_olay SELECT * FROM odev_74_kaynak;
COMMIT;
yanlis: Satırlar kopyalanmamış
CREATE TABLE odev_74_olay (takip_no VARCHAR2(12), sira NUMBER, olay VARCHAR2(20), zaman DATE,
  CONSTRAINT odev_74_olay_pk PRIMARY KEY (takip_no, sira)) ORGANIZATION INDEX;
dogru: Tek komutla
CREATE TABLE odev_74_olay (takip_no, sira, olay, zaman,
  CONSTRAINT odev_74_olay_pk PRIMARY KEY (takip_no, sira))
ORGANIZATION INDEX AS SELECT * FROM odev_74_kaynak;
test:
esit('Tablo IOT olmalı', say(q'[SELECT COUNT(*) FROM user_tables WHERE table_name = 'ODEV_74_OLAY' AND iot_type = 'IOT']'), 1);
esit('Satır sayısı', say('SELECT COUNT(*) FROM odev_74_olay'), 100000);
esit('Kaynakla farkı olmamalı', say('SELECT COUNT(*) FROM (SELECT * FROM odev_74_kaynak MINUS SELECT takip_no, sira, olay, zaman FROM odev_74_olay)'), 0);
esit('Anahtarın ilk sütunu takip_no olmalı', say(q'[SELECT COUNT(*) FROM user_constraints c JOIN user_cons_columns k ON k.constraint_name = c.constraint_name WHERE c.table_name = 'ODEV_74_OLAY' AND c.constraint_type = 'P' AND k.position = 1 AND k.column_name = 'TAKIP_NO']'), 1);
```

```alistirma 74.2 Kaç sütun sıkışsın?
soru:
`odev_74_arsiv` tablosunda `(sube_id, durum, takip_no)` üzerine `odev_74_sikisik_ix` index'i kurulacak ve yer kazanmak için sıkıştırılacak. En çok yeri kazandıran sayıyı bul ve index'i onunla kur.
ipucu: Hangi sütunlar satırdan satıra tekrar ediyor, hangisi her satırda farklı?
ipucu: Emin olmak için önce sıkıştırmadan kur, `ANALYZE INDEX … VALIDATE STRUCTURE` de, `INDEX_STATS`'taki `OPT_CMPR_COUNT`'a bak. Sonra silip `COMPRESS n` ile yeniden kur.
tur: NESNE
nesne: odev_74_sikisik_ix
hazirlik:
DROP TABLE IF EXISTS odev_74_arsiv PURGE;
CREATE TABLE odev_74_arsiv AS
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
cozum:
CREATE INDEX odev_74_sikisik_ix ON odev_74_arsiv (sube_id, durum, takip_no) COMPRESS 2;
aciklama:
Şube ve durum yaprak boyunca tekrar ediyor, takip numarası etmiyor. Yalnızca `COMPRESS` yazıp sayı vermeseydin Oracle bu index'te üç sütunu da ortak kısım sayar, index küçüleceğine büyürdü.
yanlis: Sıkıştırılmamış
CREATE INDEX odev_74_sikisik_ix ON odev_74_arsiv (sube_id, durum, takip_no);
yanlis: Sayı vermeyince bütün sütunlar ortak sayılır
CREATE INDEX odev_74_sikisik_ix ON odev_74_arsiv (sube_id, durum, takip_no) COMPRESS;
yanlis: Yalnızca şube
CREATE INDEX odev_74_sikisik_ix ON odev_74_arsiv (sube_id, durum, takip_no) COMPRESS 1;
dogru: Kurduktan sonra sıkıştırmak
CREATE INDEX odev_74_sikisik_ix ON odev_74_arsiv (sube_id, durum, takip_no);
ALTER INDEX odev_74_sikisik_ix REBUILD COMPRESS 2;
test:
esit('Üç sütun da verilen sırada olmalı', say(q'[SELECT COUNT(*) FROM user_ind_columns WHERE index_name = 'ODEV_74_SIKISIK_IX' AND (column_position, column_name) IN ((1, 'SUBE_ID'), (2, 'DURUM'), (3, 'TAKIP_NO'))]'), 3);
esit('Ortak sayılan sütun', say(q'[SELECT NVL(prefix_length, 0) FROM user_indexes WHERE index_name = 'ODEV_74_SIKISIK_IX']'), 2);
```

```alistirma 74.3 Ters index'in kurbanı
soru:
`odev_74_fatura` tablosunda fatura numarası sırayla artıyor. Yıllar önce biri yazma yükünü dağıtmak için `odev_74_fatura_ux` index'ini ters kurmuş. O yoğunluk artık yok, ama muhasebenin her gün çalıştırdığı şu sorgu bütün tabloyu okuyor:

~~~
SELECT * FROM odev_74_fatura WHERE fatura_no BETWEEN 5000 AND 5050;
~~~

Sorguya dokunmadan ve **yeni bir index eklemeden** düzelt. Numara benzersiz kalmalı.
ipucu: Index'in adı ve sütunu doğru, yalnızca içindeki değerler ters yazılmış.
ipucu: `ALTER INDEX … REBUILD NOREVERSE`
tur: NESNE
nesne: odev_74_fatura_ux
hazirlik:
DROP TABLE IF EXISTS odev_74_fatura PURGE;
CREATE TABLE odev_74_fatura AS
SELECT level AS fatura_no, 100 + MOD(level, 900) AS tutar, RPAD('Fatura ', 60, '.') AS notlar
FROM   dual CONNECT BY level <= 50000;
CREATE UNIQUE INDEX odev_74_fatura_ux ON odev_74_fatura (fatura_no) REVERSE;
cozum:
ALTER INDEX odev_74_fatura_ux REBUILD NOREVERSE;
aciklama:
Canlı bir tabloda bu komut bitene kadar yazanları bekletir. Enterprise Edition'da sonuna `ONLINE` eklenirse tablo kullanılmaya devam eder.
yanlis: Yeniden kurmak tek başına düzeltmez
ALTER INDEX odev_74_fatura_ux REBUILD;
yanlis: Benzersizlik kaybolmuş
DROP INDEX odev_74_fatura_ux;
CREATE INDEX odev_74_fatura_ux ON odev_74_fatura (fatura_no);
yanlis: Yanına bir index daha eklemek
CREATE INDEX odev_74_fatura2_ix ON odev_74_fatura (fatura_no, tutar);
dogru: Silip düz kurmak
DROP INDEX odev_74_fatura_ux;
CREATE UNIQUE INDEX odev_74_fatura_ux ON odev_74_fatura (fatura_no);
test:
dogru('Aralık sorgusu bu index''i kullanmalı', plan_metni('SELECT * FROM odev_74_fatura WHERE fatura_no BETWEEN 5000 AND 5050') LIKE '%INDEX RANGE SCAN ODEV_74_FATURA_UX%');
esit('Tek index olmalı', say(q'[SELECT COUNT(*) FROM user_indexes WHERE table_name = 'ODEV_74_FATURA']'), 1);
esit('Numara benzersiz kalmalı', say(q'[SELECT COUNT(*) FROM user_indexes WHERE index_name = 'ODEV_74_FATURA_UX' AND uniqueness = 'UNIQUE']'), 1);
```

```alistirma 74.4 Serbest birleşen şartlar
soru:
`odev_74_ambar` tablosu gece dolduruluyor, gündüz yalnızca okunuyor. Rapor ekranında kullanıcı `durum`, `sube_id` ve `ucret` şartlarından istediğini seçip sayı alıyor. İki ya da üç şart seçildiğinde sayının **tabloya hiç gidilmeden** gelmesini sağla. Hangi üçünün seçileceği belli olmadığı için her sütuna ayrı bir bitmap index kur.
ipucu: Bitmap index'in gücü birleşebilmesinde. Üç sütun, üç index.
ipucu: `CREATE BITMAP INDEX ad ON tablo (sütun)`. Adları sen seçebilirsin.
tur: NESNE
nesne: odev_74_ambar
hazirlik:
DROP TABLE IF EXISTS odev_74_ambar PURGE;
CREATE TABLE odev_74_ambar AS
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
cozum:
CREATE BITMAP INDEX odev_74_b1 ON odev_74_ambar (durum);
CREATE BITMAP INDEX odev_74_b2 ON odev_74_ambar (sube_id);
CREATE BITMAP INDEX odev_74_b3 ON odev_74_ambar (ucret);
aciklama:
B-tree ile aynı esnekliği istesen `(durum, sube_id)`, `(durum, ucret)`, `(sube_id, ucret)` ve üçlüler için ayrı index'ler kurman gerekirdi.
yanlis: Sıradan index'ler
CREATE INDEX odev_74_b1 ON odev_74_ambar (durum);
CREATE INDEX odev_74_b2 ON odev_74_ambar (sube_id);
CREATE INDEX odev_74_b3 ON odev_74_ambar (ucret);
yanlis: Bir sütun unutulmuş
CREATE BITMAP INDEX odev_74_b1 ON odev_74_ambar (durum);
CREATE BITMAP INDEX odev_74_b2 ON odev_74_ambar (sube_id);
test:
esit('Tek sütunlu bitmap index konan sütun sayısı', say(q'[SELECT COUNT(DISTINCT k.column_name) FROM user_ind_columns k JOIN user_indexes i ON i.index_name = k.index_name WHERE i.table_name = 'ODEV_74_AMBAR' AND i.index_type = 'BITMAP' AND k.column_name IN ('DURUM', 'SUBE_ID', 'UCRET') AND (SELECT COUNT(*) FROM user_ind_columns s WHERE s.index_name = k.index_name) = 1]'), 3);
dogru('Durum ve şube: iki liste birleşmeli, tabloya gidilmemeli', plan_metni(q'[SELECT COUNT(*) FROM odev_74_ambar WHERE durum = 'IADE' AND sube_id = 5]') LIKE '%BITMAP AND%' AND plan_metni(q'[SELECT COUNT(*) FROM odev_74_ambar WHERE durum = 'IADE' AND sube_id = 5]') NOT LIKE '%TABLE ACCESS%');
dogru('Şube ve ücret: iki liste birleşmeli, tabloya gidilmemeli', plan_metni('SELECT COUNT(*) FROM odev_74_ambar WHERE sube_id = 5 AND ucret = 100') LIKE '%BITMAP AND%' AND plan_metni('SELECT COUNT(*) FROM odev_74_ambar WHERE sube_id = 5 AND ucret = 100') NOT LIKE '%TABLE ACCESS%');
```

```alistirma 74.5 Fiş ve kalemleri aynı blokta
soru:
`odev_74_fis_kaynak` (`fis_id`, `musteri`) ve `odev_74_kalem_kaynak` (`fis_id`, `sira`, `urun`) tabloları hep birlikte, tek fiş numarasıyla okunuyor. İkisini `odev_74_cl` adında bir **index cluster** içine koy. Yeni tabloların adı `odev_74_fis` ve `odev_74_kalem` olsun, bütün satırlar kopyalansın.
ipucu: Sıra önemli: önce cluster, sonra cluster'ın index'i, en son tablolar.
ipucu: `CREATE INDEX … ON CLUSTER odev_74_cl` yazmadan tabloya satır koyamazsın. Tabloyu `CREATE TABLE … CLUSTER odev_74_cl (fis_id) AS SELECT …` ile tek adımda doldurabilirsin.
tur: NESNE
nesne: odev_74_fis
baslangic:
CREATE CLUSTER odev_74_cl (fis_id NUMBER) SIZE 400;

...
hazirlik:
DROP CLUSTER IF EXISTS odev_74_cl INCLUDING TABLES;
DROP TABLE IF EXISTS odev_74_fis PURGE;
DROP TABLE IF EXISTS odev_74_kalem PURGE;
DROP TABLE IF EXISTS odev_74_fis_kaynak PURGE;
DROP TABLE IF EXISTS odev_74_kalem_kaynak PURGE;
CREATE TABLE odev_74_fis_kaynak AS
SELECT level AS fis_id, 'Müşteri ' || MOD(level, 700) AS musteri
FROM   dual CONNECT BY level <= 5000;
CREATE TABLE odev_74_kalem_kaynak AS
SELECT f.fis_id, s.sira, 'Ürün ' || MOD(f.fis_id * s.sira, 97) AS urun
FROM  (SELECT level AS sira FROM dual CONNECT BY level <= 4) s
CROSS JOIN odev_74_fis_kaynak f;
cozum:
CREATE CLUSTER odev_74_cl (fis_id NUMBER) SIZE 400;

CREATE INDEX odev_74_cl_ix ON CLUSTER odev_74_cl;

CREATE TABLE odev_74_fis CLUSTER odev_74_cl (fis_id) AS
SELECT * FROM odev_74_fis_kaynak;

CREATE TABLE odev_74_kalem CLUSTER odev_74_cl (fis_id) AS
SELECT * FROM odev_74_kalem_kaynak;
aciklama:
Bir fişi ve dört kalemini okumak artık tek bir blok. Bütün fişleri listelemek ise eskisinden pahalı, çünkü aralarında kalemler duruyor. Cluster'ı bütünüyle silmek için `DROP CLUSTER odev_74_cl INCLUDING TABLES`.
yanlis: Kalemler dışarıda kalmış
CREATE CLUSTER odev_74_cl (fis_id NUMBER) SIZE 400;
CREATE INDEX odev_74_cl_ix ON CLUSTER odev_74_cl;
CREATE TABLE odev_74_fis CLUSTER odev_74_cl (fis_id) AS SELECT * FROM odev_74_fis_kaynak;
CREATE TABLE odev_74_kalem AS SELECT * FROM odev_74_kalem_kaynak;
yanlis: Sıradan iki tablo
CREATE TABLE odev_74_fis AS SELECT * FROM odev_74_fis_kaynak;
CREATE TABLE odev_74_kalem AS SELECT * FROM odev_74_kalem_kaynak;
test:
esit('İki tablo da cluster içinde olmalı', say(q'[SELECT COUNT(*) FROM user_tables WHERE cluster_name = 'ODEV_74_CL' AND table_name IN ('ODEV_74_FIS', 'ODEV_74_KALEM')]'), 2);
esit('Fiş sayısı', say('SELECT COUNT(*) FROM odev_74_fis'), 5000);
esit('Kalem sayısı', say('SELECT COUNT(*) FROM odev_74_kalem'), 20000);
dogru('Fişle kalem cluster üzerinden birleşmeli', plan_metni('SELECT * FROM odev_74_fis f JOIN odev_74_kalem k ON k.fis_id = f.fis_id WHERE f.fis_id = 1234') LIKE '%TABLE ACCESS CLUSTER%');
```
