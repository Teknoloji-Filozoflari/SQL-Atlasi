---
no: 65
ad: Tablolar arası kural: assertion
kisim: 10
ozet: "Yük aracın kapasitesini aşamaz" kuralı iki tabloya birden bakar. CHECK bunu yapamaz, trigger yaptığını sanır. Son sürümün getirdiği yol ve eski sürümlerde sağlam olan yollar.
---
[[27]]. bölümdeki kısıtların hepsi tek yere bakıyordu. `CHECK` kendi satırına, `UNIQUE` kendi tablosuna, `FOREIGN KEY` karşı tabloda bir numaranın olup olmadığına. İşin kuralları ise çoğu zaman iki tablonun **arasındadır**:

- Bir seferin yükü, o seferi yapan aracın kapasitesini aşamaz.
- Aynı araç aynı saatte iki seferde olamaz.
- Her seferin en az bir durağı olmalı.

Leylek Kargo'nun araçlarını ve seferlerini kuralım:

```sql ad="Araçlar ve seferler"
DROP TABLE IF EXISTS sefer_durak CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS sefer CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS arac CASCADE CONSTRAINTS PURGE;

CREATE TABLE arac (
  arac_id  NUMBER       PRIMARY KEY,
  plaka    VARCHAR2(12) NOT NULL,
  kapasite NUMBER       NOT NULL
);

CREATE TABLE sefer (
  sefer_id NUMBER PRIMARY KEY,
  arac_id  NUMBER NOT NULL REFERENCES arac,
  kalkis   DATE   NOT NULL,
  varis    DATE   NOT NULL,
  yuk      NUMBER NOT NULL,
  CONSTRAINT sefer_saat_ck CHECK (varis > kalkis)
);

INSERT INTO arac VALUES (1, '34 LK 101', 800);
INSERT INTO arac VALUES (2, '06 LK 202', 300);
INSERT INTO sefer VALUES (1, 1, TO_DATE('2026-04-01 08', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-01 16', 'YYYY-MM-DD HH24'), 700);
COMMIT;
```

## CHECK neden olmuyor?

```sql hata ad="CHECK içinde başka tablo"
ALTER TABLE sefer ADD CONSTRAINT sefer_yuk_ck
  CHECK (yuk <= (SELECT kapasite FROM arac a WHERE a.arac_id = sefer.arac_id));
```

Oracle bunu bilerek yasaklıyor. `CHECK` yalnızca kendi satırı yazılırken çalışır. Aracın kapasitesi düşürüldüğünde `sefer` satırına kimse dokunmaz, kural da sessizce bozulurdu.

## Trigger neden yetmiyor?

İlk akla gelen çare trigger. "Aynı araç iki yerde olamaz" kuralını yazalım:

```plsql ad="Doğru görünen trigger"
CREATE OR REPLACE TRIGGER trg_sefer_cakisma
AFTER INSERT OR UPDATE ON sefer
DECLARE
  v_adet NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet
  FROM   sefer s1
  JOIN   sefer s2 ON  s1.arac_id  = s2.arac_id
                  AND s1.sefer_id < s2.sefer_id
                  AND s1.kalkis   < s2.varis
                  AND s2.kalkis   < s1.varis;
  IF v_adet > 0 THEN
    RAISE_APPLICATION_ERROR(-20065, 'Araç aynı saatte iki seferde');
  END IF;
END;
/
```

Tek başınayken çalışıyor:

```sql hata ad="Çakışan sefer"
INSERT INTO sefer VALUES (2, 1, TO_DATE('2026-04-01 10', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-01 12', 'YYYY-MM-DD HH24'), 50);
```

Şimdi iki kişi **aynı anda** 2 numaralı araca sefer yazsın. Önce sen, `COMMIT` etmeden:

```sql ad="Sen: 09.00 - 12.00"
INSERT INTO sefer VALUES (3, 2, TO_DATE('2026-04-01 09', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-01 12', 'YYYY-MM-DD HH24'), 100);
```

```sql oturum=2 ad="İş arkadaşın: 10.00 - 14.00"
INSERT INTO sefer VALUES (4, 2, TO_DATE('2026-04-01 10', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-01 14', 'YYYY-MM-DD HH24'), 100);
COMMIT;
```

```sql ad="Sen de COMMIT ettin"
COMMIT;

SELECT sefer_id, arac_id, TO_CHAR(kalkis, 'HH24:MI') AS kalkis, TO_CHAR(varis, 'HH24:MI') AS varis
FROM   sefer
WHERE  arac_id = 2
ORDER  BY sefer_id;
```

Trigger iki kez çalıştı, ikisinde de "sorun yok" dedi ve araç şimdi iki yerde. Sebebini [[26]]. bölümden biliyorsun: kimse karşısındakinin `COMMIT` edilmemiş satırını görmez. Trigger da göremez.

> [!is] İş yerinde
> Başka satırlara ya da başka tabloya bakan bir trigger görürsen aynı soruyu sor: "İki kişi aynı anda yaparsa ne olur?" Test ortamında tek başına çalıştığın için bu hata orada hiç çıkmaz. Canlıda ayda bir çıkar ve kimse sebebini bulamaz.

Bozuk satırı silip trigger'ı kaldıralım:

```sql ad="Temizle"
DELETE FROM sefer WHERE sefer_id = 4;
COMMIT;

DROP TRIGGER trg_sefer_cakisma;
```

## Assertion {26ai+}

SQL standardı bu iş için bir komutu 1992'de tanımlamıştı, ama yaygın veritabanları yıllarca uygulamadı. Oracle'a 26ai'nin **23.26.1** güncellemesiyle geldi. Kuralı bir tabloya değil, **şemaya** yazarsın:

```sql surum=26ai ad="Araç iki yerde olamaz"
CREATE ASSERTION arac_iki_yerde_olamaz CHECK (
  NOT EXISTS (
    SELECT 'çakışan iki sefer'
    FROM   sefer s1, sefer s2
    WHERE  s1.arac_id  = s2.arac_id
    AND    s1.sefer_id < s2.sefer_id
    AND    s1.kalkis   < s2.varis
    AND    s2.kalkis   < s1.varis
  )
);
```

```sql surum=26ai ad="Yük kapasiteyi aşamaz"
CREATE ASSERTION yuk_kapasiteyi_asamaz CHECK (
  NOT EXISTS (
    SELECT 'fazla yüklü sefer'
    FROM   sefer s, arac a
    WHERE  a.arac_id = s.arac_id
    AND    s.yuk     > a.kapasite
  )
);
```

Kuralı hep aynı biçimde kur: önce **kuralı bozan satırları bulan** sorguyu yaz, sonra başına `NOT EXISTS` koy. "Böyle bir satır olmasın" demiş olursun.

İkinci kuralı iki taraftan da zorlayalım. Önce sefer tarafı:

```sql surum=26ai hata ad="300'lük araca 350"
INSERT INTO sefer VALUES (5, 2, TO_DATE('2026-04-02 09', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-02 12', 'YYYY-MM-DD HH24'), 350);
```

Şimdi araç tarafı. Üzerinde 700 yük olan aracın kapasitesini düşür:

```sql surum=26ai hata ad="Kapasiteyi düşür"
UPDATE arac SET kapasite = 600 WHERE arac_id = 1;
```

Türkçe hata mesajında assertion için "onay" denmiş, aynı şey. Kural tek, iki tablonun ikisini de koruyor. Trigger ile bunun için iki ayrı trigger yazman gerekirdi.

Peki aynı anda iki kişi? Oracle ikinci kişiyi **bekletir**:

| Sıra | Sen | İş arkadaşın |
|---|---|---|
| 1 | Araç 2 için sefer yazdın, `COMMIT` etmedin | |
| 2 | | Aynı araca çakışan sefer yazdı, **bekliyor** |
| 3 | `COMMIT` | |
| 4 | | Beklemesi bitti, `ORA-08601` aldı |

Sen `ROLLBACK` deseydin onun satırı kabul edilirdi. Beklerken `v$session` ekranında `enq: AN - Assertion DDL/DML` görünür ([[49]]. bölüm). Bekletme yalnızca kuralı etkileyebilecek satırlar içindir, başka araca sefer yazan beklemez.

```tahmin
`yuk_kapasiteyi_asamaz` varken `UPDATE arac SET kapasite = 900 WHERE arac_id = 1` ne yapar?
* Çalışır, kapasite artınca kuralı bozan satır çıkamaz
- Hata verir, kural varken kapasite değişmez
- Çalışır ama kural kapanır
> Kural sütunu dondurmaz, yalnızca bozulmasını engeller. 700 yük, 900 kapasiteye zaten sığıyor.
```

## "En az bir tane olsun" kuralı {26ai+}

Tersi de var: her seferin en az bir durağı olmalı. "Durağı olmayan sefer olmasın" da diyebilirdik. Assertion içinde bunun daha kolay okunan bir yazılışı var: `ALL (...) SATISFY (...)`, yani "hepsi şunu sağlasın".

```sql surum=26ai ad="Her seferin durağı olsun"
CREATE TABLE sefer_durak (
  sefer_id NUMBER NOT NULL REFERENCES sefer,
  sira     NUMBER NOT NULL,
  sube_id  NUMBER NOT NULL,
  PRIMARY KEY (sefer_id, sira)
);

INSERT INTO sefer_durak VALUES (1, 1, 4);
INSERT INTO sefer_durak VALUES (3, 1, 6);
COMMIT;

CREATE ASSERTION her_seferin_duragi_olsun CHECK (
  ALL (SELECT sefer_id FROM sefer) s
  SATISFY (EXISTS (SELECT 'durak' FROM sefer_durak d WHERE d.sefer_id = s.sefer_id))
)
DEFERRABLE INITIALLY DEFERRED;
```

Son satır şart. Önce seferi, sonra durağını yazarsın. Arada seferin durağı yoktur. `DEFERRABLE INITIALLY DEFERRED` denetimi `COMMIT`'e bırakır ([[27]]. bölümde görmüştük):

```sql surum=26ai ad="Sefer, sonra durağı"
INSERT INTO sefer VALUES (6, 2, TO_DATE('2026-04-03 09', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-03 12', 'YYYY-MM-DD HH24'), 100);
INSERT INTO sefer_durak VALUES (6, 1, 7);
COMMIT;
```

```sql surum=26ai hata ad="Durağı yazmayı unuttun"
INSERT INTO sefer VALUES (7, 2, TO_DATE('2026-04-04 09', 'YYYY-MM-DD HH24'), TO_DATE('2026-04-04 12', 'YYYY-MM-DD HH24'), 100);
COMMIT;
```

`COMMIT` reddedildi ve bütün işlem geri alındı.

## Neyi yazamazsın? {26ai+}

Oracle kuralı, her değişiklikte bütün tabloyu okumadan denetleyebilmek ister. Bunu yapamayacağı şeyleri baştan reddeder. "Bir aracın bütün seferlerinin toplam yükü" gibi:

```sql surum=26ai hata ad="Toplam yok"
CREATE ASSERTION toplam_yuk CHECK (
  NOT EXISTS (
    SELECT 'çok yüklü araç'
    FROM   arac a
    WHERE  a.kapasite * 10 < (SELECT SUM(s.yuk) FROM sefer s WHERE s.arac_id = a.arac_id)
  )
);
```

| Yazamadığın | Yerine |
|---|---|
| `SUM`, `COUNT`, `GROUP BY` | Ana tabloda toplam sütunu tut, ya da aşağıdaki kilitli prosedür |
| `SYSDATE`, `USER` | Zamanla kendiliğinden bozulan kural olmaz. Prosedürde denetle |
| `JOIN ... ON` | Virgül ve `WHERE` ile birleştir |
| Boş olabilen sütunla birleştirme (`ORA-08673`) | Aynı `WHERE` içine `sutun IS NOT NULL` ekle |
| Senin yazdığın fonksiyon, view, geçici tablo | Tabloya doğrudan bak |

Şu satırları da bil:

- **Dolu tabloda:** kuralı bozan satır varsa `CREATE ASSERTION` hata verir. Önce o satırları bul (aynı sorguyu `NOT EXISTS` olmadan çalıştır). Düzeltmek zaman alacaksa sonuna `ENABLE NOVALIDATE` yaz: eskilere dokunmaz, yenileri denetler.
- **Listesi:** `user_assertions`.
- **Yetki:** `CREATE ASSERTION`. 26ai'deki `DB_DEVELOPER_ROLE` rolünde var.
- **Kapatmak, silmek:** `ALTER ASSERTION ... DISABLE`, `DROP ASSERTION ...`.

```sql surum=26ai ad="Bu şemadaki assertion'lar"
SELECT assertion_name, status, validated, deferred
FROM   user_assertions
ORDER  BY assertion_name;
```

## İş yerindeki sürümde: üç sağlam yol

19c'de `CREATE ASSERTION` yok. Trigger tuzağına düşmeden yapılabilecekler:

### 1. Kuralı tasarımla yazmak

Bazı kurallar aslında yabancı anahtardır, yalnızca öyle görünmez. "Kargoyu dağıtan çalışan kurye olmalı" kuralını al. Çalışanın **numarasına** değil, **numarası ve görevine** birlikte bağlan:

```sql ad="Görev de anahtarın parçası"
DROP TABLE IF EXISTS dagitim PURGE;
DROP TABLE IF EXISTS personel PURGE;

CREATE TABLE personel (
  personel_id NUMBER       PRIMARY KEY,
  ad          VARCHAR2(40) NOT NULL,
  gorev       VARCHAR2(20) NOT NULL,
  CONSTRAINT personel_gorev_uk UNIQUE (personel_id, gorev)
);

CREATE TABLE dagitim (
  dagitim_id  NUMBER PRIMARY KEY,
  kurye_id    NUMBER,
  kurye_gorev VARCHAR2(20) GENERATED ALWAYS AS (CASE WHEN kurye_id IS NOT NULL THEN 'Kurye' END) VIRTUAL,
  CONSTRAINT dagitim_kurye_fk FOREIGN KEY (kurye_id, kurye_gorev)
    REFERENCES personel (personel_id, gorev)
);

INSERT INTO personel VALUES (1, 'Derya', 'Kurye');
INSERT INTO personel VALUES (2, 'Onur', 'Gişe Görevlisi');
INSERT INTO dagitim (dagitim_id, kurye_id) VALUES (1, 1);
COMMIT;
```

```sql hata ad="Gişe görevlisine dağıtım"
INSERT INTO dagitim (dagitim_id, kurye_id) VALUES (2, 2);
```

```sql hata ad="Üzerinde dağıtım olan kuryenin görevini değiştir"
UPDATE personel SET gorev = 'Gişe Görevlisi' WHERE personel_id = 1;
```

İki taraf da korunuyor, trigger yok, bekleme sorunu yok. `kurye_gorev` diskte yer de tutmuyor, sanal sütun.

### 2. Fonksiyonlu benzersiz index

"Her şubenin **tek** müdürü olsun" kuralı aynı tablonun başka satırlarına bakar. `UNIQUE (sube_id)` diyemezsin, şubede kuryeler de var. Ama index'e yalnızca müdürleri koyabilirsin, çünkü `NULL` index'e girmez:

```sql ad="Yalnızca müdürler benzersiz"
DROP TABLE IF EXISTS kadro PURGE;
CREATE TABLE kadro (kisi_id NUMBER PRIMARY KEY, sube_id NUMBER NOT NULL, gorev VARCHAR2(20) NOT NULL);

CREATE UNIQUE INDEX kadro_tek_mudur_ux
  ON kadro (CASE WHEN gorev = 'Şube Müdürü' THEN sube_id END);

INSERT INTO kadro VALUES (1, 4, 'Şube Müdürü');
INSERT INTO kadro VALUES (2, 4, 'Kurye');
INSERT INTO kadro VALUES (3, 4, 'Kurye');
COMMIT;
```

```sql hata ad="İkinci müdür"
INSERT INTO kadro VALUES (4, 4, 'Şube Müdürü');
```

### 3. Önce üst satırı kilitle

Geriye çakışan sefer gibi, toplam gibi kurallar kalır. Bunlarda iş tek kapıdan geçmeli: bir prosedür, önce **aracın satırını** kilitler, sonra bakar, sonra yazar. Aynı araca sefer yazmak isteyen ikinci kişi kilitte bekler, sıra ona gelince senin satırını görür.

```plsql ad="Kilitle, bak, yaz"
CREATE OR REPLACE PROCEDURE sefer_yaz (
  p_sefer_id NUMBER, p_arac_id NUMBER, p_kalkis DATE, p_varis DATE, p_yuk NUMBER
) IS
  v_kapasite arac.kapasite%TYPE;
  v_adet     NUMBER;
BEGIN
  SELECT kapasite INTO v_kapasite
  FROM   arac
  WHERE  arac_id = p_arac_id
  FOR UPDATE;                                   -- 1. kilitle

  SELECT COUNT(*) INTO v_adet                   -- 2. bak
  FROM   sefer
  WHERE  arac_id = p_arac_id
  AND    kalkis < p_varis
  AND    varis  > p_kalkis;

  IF v_adet > 0 THEN
    RAISE_APPLICATION_ERROR(-20065, 'Araç o saatte başka seferde');
  ELSIF p_yuk > v_kapasite THEN
    RAISE_APPLICATION_ERROR(-20066, 'Yük kapasiteyi aşıyor');
  END IF;

  INSERT INTO sefer VALUES (p_sefer_id, p_arac_id, p_kalkis, p_varis, p_yuk);   -- 3. yaz
END;
/
```

Bu yolun zayıf yanı: yalnızca prosedürü kullananları korur. O yüzden tabloya doğrudan `INSERT` yetkisi verme, prosedüre `EXECUTE` ver ([[51]]. bölüm).

```tahmin
Prosedürde `FOR UPDATE` satırını silip yalnızca `SELECT COUNT(*)` ile baksaydık?
- Aynı şekilde çalışırdı, sayım zaten güncel
* Trigger'daki boşluk geri gelirdi: iki kişi de "çakışma yok" görürdü
- `ORA-04091` hatası verirdi
> Korumayı sağlayan sayım değil, **kilit**. Sayım yalnızca `COMMIT` edilmiş satırları görür. Kilit ise ikinci kişiyi, birincinin işi bitene kadar bekletir.
```

## Alıştırmalar

```alistirma 65.1 Rafın taşıma sınırı
`raf` tablosunda her rafın `sinir_kg` değeri, `kutu` tablosunda her kutunun `raf_id` ve `agirlik` değeri var. Tek bir kutunun ağırlığı, durduğu rafın sınırını **aşamasın**. Kural iki tarafı da korusun: ağır kutu konurken de, rafın sınırı düşürülürken de. Kuralın adı `kutu_rafa_sigsin` olsun.
Bu soru 26ai ister (23.26.1 ve sonrası).
tur: NESNE
nesne: kutu
ipucu: Önce kuralı bozan kutuları bulan `SELECT`'i yaz ve çalıştır. Boş dönmeli.
ipucu: O sorguyu `CREATE ASSERTION kutu_rafa_sigsin CHECK (NOT EXISTS ( ... ))` içine koy. Tabloları virgülle, `WHERE` ile birleştir.
hazirlik:
DROP TABLE IF EXISTS kutu CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS raf CASCADE CONSTRAINTS PURGE;
CREATE TABLE raf (raf_id NUMBER PRIMARY KEY, sinir_kg NUMBER NOT NULL);
CREATE TABLE kutu (kutu_id NUMBER PRIMARY KEY, raf_id NUMBER NOT NULL REFERENCES raf, agirlik NUMBER NOT NULL);
INSERT INTO raf VALUES (1, 50);
INSERT INTO raf VALUES (2, 10);
INSERT INTO kutu VALUES (1, 1, 40);
INSERT INTO kutu VALUES (2, 2, 10);
COMMIT;
cozum:
CREATE ASSERTION kutu_rafa_sigsin CHECK (
  NOT EXISTS (
    SELECT 'ağır kutu'
    FROM   kutu k, raf r
    WHERE  r.raf_id  = k.raf_id
    AND    k.agirlik > r.sinir_kg
  )
);
test:
hata_bekle('Rafın sınırını aşan yeni kutu', 'INSERT INTO kutu VALUES (90, 2, 11)', -8601);
hata_bekle('Üzerinde 40 kiloluk kutu olan rafın sınırını 30 yapmak', 'UPDATE raf SET sinir_kg = 30 WHERE raf_id = 1', -8601);
---
EXECUTE IMMEDIATE 'INSERT INTO kutu VALUES (91, 1, 50)';
esit('Sınıra tam eşit ağırlıkta kutu konabilmeli', say('SELECT COUNT(*) FROM kutu WHERE kutu_id = 91'), 1);
---
esit('kutu_rafa_sigsin adlı, açık olan kural', say(q'[SELECT COUNT(*) FROM user_assertions WHERE assertion_name = 'KUTU_RAFA_SIGSIN' AND status = 'ENABLED']'), 1);
yanlis: Sınırla **aynı** ağırlıktaki kutuyu da reddediyor. Bozan durum `>` ile yazılır, `>=` ile değil.
CREATE ASSERTION kutu_rafa_sigsin CHECK (NOT EXISTS (SELECT 'x' FROM kutu k, raf r WHERE r.raf_id = k.raf_id AND k.agirlik >= r.sinir_kg AND k.kutu_id > 2));
temizlik:
DROP TABLE IF EXISTS kutu CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS raf CASCADE CONSTRAINTS PURGE;
```

```alistirma 65.2 Tek açık vardiya
`vardiya` tablosunda her kuryenin vardiyaları duruyor. `bitis` sütunu boşsa vardiya hâlâ açık demek. Bir kuryenin aynı anda **en çok bir** açık vardiyası olabilsin, bitmiş vardiyaları istediği kadar olsun. Bunu her sürümde çalışan bir index ile sağla, adı `vardiya_tek_acik_ux` olsun.
tur: NESNE
nesne: vardiya
ipucu: Index'e yalnızca açık vardiyalar girsin. Bitmiş olanlar için ifade `NULL` versin.
ipucu: `CREATE UNIQUE INDEX vardiya_tek_acik_ux ON vardiya (CASE WHEN bitis IS NULL THEN kurye_id END)`
hazirlik:
DROP TABLE IF EXISTS vardiya PURGE;
CREATE TABLE vardiya (vardiya_id NUMBER PRIMARY KEY, kurye_id NUMBER NOT NULL, baslangic DATE NOT NULL, bitis DATE);
INSERT INTO vardiya VALUES (1, 111, DATE '2026-03-01', DATE '2026-03-02');
INSERT INTO vardiya VALUES (2, 111, DATE '2026-03-02', DATE '2026-03-03');
INSERT INTO vardiya VALUES (3, 111, DATE '2026-03-03', NULL);
COMMIT;
cozum:
CREATE UNIQUE INDEX vardiya_tek_acik_ux
  ON vardiya (CASE WHEN bitis IS NULL THEN kurye_id END);
test:
hata_bekle('Açık vardiyası olan kuryeye ikinci açık vardiya', q'[INSERT INTO vardiya VALUES (90, 111, DATE '2026-03-04', NULL)]', -1);
---
EXECUTE IMMEDIATE q'[INSERT INTO vardiya VALUES (91, 111, DATE '2026-02-01', DATE '2026-02-02')]';
EXECUTE IMMEDIATE q'[INSERT INTO vardiya VALUES (92, 111, DATE '2026-02-01', DATE '2026-02-02')]';
EXECUTE IMMEDIATE q'[INSERT INTO vardiya VALUES (93, 112, DATE '2026-03-04', NULL)]';
esit('Bitmiş vardiyalar ve başka kuryenin açık vardiyası', say('SELECT COUNT(*) FROM vardiya WHERE vardiya_id IN (91, 92, 93)'), 3);
---
esit('vardiya_tek_acik_ux adlı index', say(q'[SELECT COUNT(*) FROM user_indexes WHERE table_name = 'VARDIYA' AND index_name = 'VARDIYA_TEK_ACIK_UX' AND uniqueness = 'UNIQUE']'), 1);
yanlis: Aynı gün biten iki vardiya da engelleniyor. Bitmiş vardiyalar index'e hiç girmemeli.
CREATE UNIQUE INDEX vardiya_tek_acik_ux ON vardiya (kurye_id, bitis);
temizlik:
DROP TABLE IF EXISTS vardiya PURGE;
```

Denediğin tabloları kaldır. Assertion'lar da tablolarla birlikte gider:

```sql ad="Temizle"
DROP PROCEDURE sefer_yaz;
DROP TABLE IF EXISTS sefer_durak CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS sefer CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS arac CASCADE CONSTRAINTS PURGE;
DROP TABLE IF EXISTS dagitim PURGE;
DROP TABLE IF EXISTS personel PURGE;
DROP TABLE IF EXISTS kadro PURGE;
```

## Özet

- İki tabloya bakan kuralı `CHECK` yazamaz. Trigger yazar ama iki kişi aynı anda yazınca kaçırır.
- 26ai'de `CREATE ASSERTION`: kuralı bozan satırları bulan sorguyu yaz, başına `NOT EXISTS` koy. İki tabloyu da, aynı anda çalışanları da korur.
- "En az bir tane olsun" kuralı `ALL ... SATISFY (EXISTS ...)` ile yazılır ve `DEFERRABLE INITIALLY DEFERRED` ister.
- Eski sürümde önce tasarıma bak: birleşik yabancı anahtar, fonksiyonlu benzersiz index. Kalanlar için üst satırı `FOR UPDATE` ile kilitleyen prosedür.
