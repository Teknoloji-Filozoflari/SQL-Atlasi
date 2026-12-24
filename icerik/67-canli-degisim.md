---
no: 67
ad: Çalışan sistemi durdurmadan değiştirmek
kisim: 10
ozet: Mesai içinde ALTER TABLE yazmanın bedeli ve bedelini ödememenin yolları. Parça parça geçiş, canlı yeniden tanımlama ve iki sürümü yan yana çalıştırmak.
---
[[28]]. bölümde `ALTER TABLE` yazdın, saniyenin altında bitti. O tabloyu senden başka kullanan yoktu. Leylek Kargo'da ise `gonderi` tablosuna aynı anda yüzlerce kurye yazıyor. Aynı komut orada ya hata verir ya da bütün şirketi bekletir.

Denemek için kalabalık bir tablo kuralım. 100 bin kişilik bir adres defteri:

```sql ad="Deneme tablosu"
DROP TABLE IF EXISTS kisi PURGE;

CREATE TABLE kisi AS
SELECT ROWNUM AS kisi_id, c.ad || ' ' || c.soyad AS ad_soyad
FROM   calisan c
CROSS  JOIN (SELECT level FROM dual CONNECT BY level <= 4000);

ALTER TABLE kisi ADD CONSTRAINT kisi_pk PRIMARY KEY (kisi_id);
```

## Bir kişi yazıyorken ALTER

Bir arkadaşın tek satırı değiştirdi, daha `COMMIT` etmedi. Belki çaya kalktı:

```sql oturum=2 ad="İş arkadaşın"
UPDATE kisi SET ad_soyad = 'Nermin Aksoy Demir' WHERE kisi_id = 1;
```

Sen de tabloda bir şey değiştirmek istiyorsun:

```sql hata ad="Sen: sütunu genişlet"
ALTER TABLE kisi MODIFY (ad_soyad VARCHAR2(200));
```

```sql hata ad="Sen: index kur"
CREATE INDEX kisi_ad_ix ON kisi (ad_soyad);
```

100 bin satırdan **biri** açık diye olmadı. Bu komutlar tabloyu tümüyle kilitlemek ister ve kilidi hemen alamazlarsa vazgeçer. Kalabalık bir tabloda hiç kimsenin yazmadığı bir an bulamazsın. İlk çare, vazgeçmeden önce biraz beklemek:

```sql ad="30 saniyeye kadar bekle"
ALTER SESSION SET ddl_lock_timeout = 30;
```

```sql oturum=2 ad="İş arkadaşın bitirdi"
ROLLBACK;
```

```sql ad="Şimdi oluyor"
ALTER TABLE kisi MODIFY (ad_soyad VARCHAR2(200));
```

Komutlar bu konuda eşit değil. Aşağıdakileri, başka bir oturumda açık bir işlem varken tek tek denedim:

| Komut | Açık işlem varken | Beklerken başkaları yazabilir mi? |
|---|---|---|
| `ADD (sütun)` | Bekler, sonra yapar | Evet |
| `ADD (sütun DEFAULT … NOT NULL)` | Bekler, sonra yapar | Evet |
| `ADD CONSTRAINT … ENABLE NOVALIDATE` | Bekler, sonra yapar | Evet |
| `ADD CONSTRAINT …` | `ORA-00054` | |
| `MODIFY`, `RENAME COLUMN` | `ORA-00054` | |
| `SET UNUSED (sütun)` | `ORA-00054` | |
| `SET UNUSED (sütun) ONLINE` | Bekler, sonra yapar | Evet |
| `CREATE INDEX` | `ORA-00054` | |
| `CREATE INDEX … ONLINE` | Bekler, sonra yapar | Evet |
| `MOVE` | `ORA-00054` | |
| `MOVE ONLINE` | Bekler, sonra yapar | Evet |

Kural kısa: **`ONLINE` yazılabiliyorsa yaz.** `CREATE INDEX … ONLINE` ve `MOVE ONLINE` Enterprise Edition ister.

### Sütun eklemek ucuz, doldurmak pahalı

Var olan satırlara değer gelsin istiyorsun. İki yol var, süreleri ölçelim:

```plsql ad="DEFAULT ile eklemek, ekleyip UPDATE etmek"
DECLARE
  t NUMBER;
  PROCEDURE olc (p_ad VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    t := DBMS_UTILITY.GET_TIME;
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_ad, 24) || (DBMS_UTILITY.GET_TIME - t) * 10 || ' ms');
  END;
BEGIN
  olc('ADD ... DEFAULT', q'[ALTER TABLE kisi ADD (ulke VARCHAR2(2) DEFAULT 'TR' NOT NULL)]');
  olc('ADD',             'ALTER TABLE kisi ADD (dil VARCHAR2(2))');
  olc('UPDATE',          q'[UPDATE kisi SET dil = 'tr']');
  COMMIT;
END;
/
```

`DEFAULT` ile eklenen sütun için Oracle satırlara hiç dokunmadı. "Bu sütunu boş gördüğün eski satırda `TR` say" diye tablonun tarifine yazdı. `UPDATE` ise 100 bin satırı tek tek yazdı ve bitene kadar hepsini kilitli tuttu.

## Genişlet, taşı, daralt

Asıl zor değişiklik, uygulamanın **kullandığı** sütunu değiştirmek. `ad_soyad` sütunu ikiye bölünecek: `ad` ve `soyad`. Tek komutla yaparsan eski uygulama o anda çöker, çünkü sütunu bulamaz. Uygulamanın yeni sürümü ile veritabanı değişikliğini aynı saniyeye denk getiremezsin.

Çare, araya **iki halin birlikte yaşadığı** bir dönem koymak:

```cizim Üç adım, arada kesinti yok
boyut: 900 210
kutu: a 20 60 190 k1 | Eski | ad_soyad
kutu: b 260 60 380 k2 | Geçiş dönemi | ad_soyad ve ad, soyad | ikisi hep aynı bilgiyi tutar
kutu: c 690 60 190 k3 | Yeni | ad, soyad
ok: a b | genişlet
ok: b c | daralt
```

**1. Genişlet.** Yeni sütunları ekle, boş kalabilsinler. Eski uygulama farkına varmaz. Bir trigger da bundan sonra yazılanları iki yere birden koysun:

```sql ad="Yeni sütunlar"
ALTER TABLE kisi ADD (ad VARCHAR2(60), soyad VARCHAR2(60));
```

```plsql ad="Yeni gelenler iki yere birden"
CREATE OR REPLACE TRIGGER kisi_gecis_trg
BEFORE INSERT OR UPDATE OF ad_soyad ON kisi
FOR EACH ROW
BEGIN
  :NEW.ad    := REGEXP_REPLACE(:NEW.ad_soyad, '\s+\S+$');
  :NEW.soyad := REGEXP_SUBSTR(:NEW.ad_soyad, '\S+$');
END;
/
```

**2. Taşı.** Eski satırları parça parça doldur. Her parçadan sonra `COMMIT` et ki kilitler kısa sürsün:

```plsql ad="Onar bin satır"
DECLARE
  c_parca CONSTANT NUMBER := 10000;
  v_son   NUMBER;
  v_tur   NUMBER := 0;
BEGIN
  SELECT MAX(kisi_id) INTO v_son FROM kisi;

  FOR i IN 0 .. TRUNC(v_son / c_parca) LOOP
    UPDATE kisi
    SET    ad    = REGEXP_REPLACE(ad_soyad, '\s+\S+$'),
           soyad = REGEXP_SUBSTR(ad_soyad, '\S+$')
    WHERE  kisi_id BETWEEN i * c_parca + 1 AND (i + 1) * c_parca
    AND    soyad IS NULL;                       -- yarıda kalırsa kaldığı yerden sürer
    COMMIT;
    v_tur := v_tur + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(v_tur || ' turda bitti');
END;
/
```

```sql ad="Kalan var mı?"
SELECT COUNT(*) AS toplam,
       COUNT(CASE WHEN soyad IS NULL THEN 1 END) AS bos_kalan,
       COUNT(CASE WHEN ad || ' ' || soyad <> ad_soyad THEN 1 END) AS tutmayan
FROM   kisi;
```

İki sütun tutmadan bir sonraki adıma geçme. Kuralı da iki parçada koy. Önce yalnızca yeni satırlara, sonra eskileri kontrol ettir. İkinci komut tabloyu kilitlemeden okur:

```sql ad="Boş kalamaz"
ALTER TABLE kisi ADD CONSTRAINT kisi_soyad_nn CHECK (soyad IS NOT NULL) ENABLE NOVALIDATE;

ALTER TABLE kisi MODIFY CONSTRAINT kisi_soyad_nn VALIDATE;
```

Bu noktada uygulamanın yeni sürümü çıkar ve `ad`, `soyad` kullanmaya başlar. Eski sürüm hâlâ açık bir ekranda duruyorsa o da çalışır. Bir terslik olursa eski sürüme dönersin, veri orada.

**3. Daralt.** Eskiyi kullanan kimse kalmayınca kaldır. Günler, bazen haftalar sonra:

```sql ad="Eskiyi kaldır"
DROP TRIGGER kisi_gecis_trg;

ALTER TABLE kisi SET UNUSED (ad_soyad) ONLINE;
```

`SET UNUSED` sütunu anında görünmez yapar, satırlara dokunmaz. Yeri geri almak için sakin bir saatte `ALTER TABLE kisi DROP UNUSED COLUMNS` yazarsın.

> [!dikkat] SET UNUSED geri alınmaz
> Veri diskte durur ama ona bir daha ulaşamazsın. Emin değilsen önce `ALTER TABLE … MODIFY (ad_soyad INVISIBLE)` yaz. Sütun `SELECT *` içinde görünmez, adını yazan sorgu ise çalışır. Bir hafta şikâyet gelmezse kaldır.

```tahmin
Trigger'ı eski satırları doldurduktan **sonra** kursaydık ne olurdu?
- Bir şey değişmez, sonunda ikisi de tamam
* Doldurma sırasında değişen satırların `ad` ve `soyad` bilgisi eski kalır
- `UPDATE` hata verir
> Doldurma dakikalar sürer, o arada insanlar yazmaya devam eder. 3 numaralı parça dolduruldu, bir dakika sonra o parçadan biri soyadını değiştirdi. Trigger yoksa yeni sütunlar bunu duymaz. Önce kapıyı tut, sonra içeriyi düzelt.
```

## Tabloyu canlıyken baştan kurmak

Bazı değişiklikler parça parça yapılamaz: dolu bir sütunun **türünü** değiştirmek gibi. Yıllar önce biri `irsaliye.tutar` sütununu metin yapmış:

```sql ad="Metin olarak tutulan para"
DROP TABLE IF EXISTS irsaliye PURGE;

CREATE TABLE irsaliye (
  irsaliye_id NUMBER CONSTRAINT irsaliye_pk PRIMARY KEY,
  tutar       VARCHAR2(20),
  tarih       DATE
);

INSERT INTO irsaliye
SELECT level, level * 10 || ',50', DATE '2026-01-01' + MOD(level, 90)
FROM   dual CONNECT BY level <= 5000;

COMMIT;
```

```sql hata ad="Doğrudan olmuyor"
ALTER TABLE irsaliye MODIFY (tutar NUMBER(10,2));
```

`DBMS_REDEFINITION` bunu tablo kullanılırken yapar. Yanda yeni tabloyu kurar, veriyi kopyalar, kopyalarken gelen değişiklikleri biriktirir, en sonda iki tablonun **adını değiştirir**. Yeni tablonun boş halini sen yazarsın:

```sql ad="Olmasını istediğin hal"
CREATE TABLE irsaliye_yeni (
  irsaliye_id NUMBER,
  tutar       NUMBER(10,2),
  tarih       DATE
);
```

Paket için geniş yetki gerekir, bunu genelde veritabanı yöneticisi yapar:

```plsql oturum=yonetici ad="1. Kopyalamayı başlat"
BEGIN
  DBMS_REDEFINITION.CAN_REDEF_TABLE('OGREN', 'IRSALIYE');   -- uygun değilse burada hata verir

  DBMS_REDEFINITION.START_REDEF_TABLE(
    uname       => 'OGREN',
    orig_table  => 'IRSALIYE',
    int_table   => 'IRSALIYE_YENI',
    col_mapping => q'[irsaliye_id irsaliye_id,
                      TO_NUMBER(REPLACE(tutar, ',', '.'), '99999990.99') tutar,
                      tarih tarih]');
END;
/
```

Kopyalama sürerken bir kullanıcı eski tabloya yazdı:

```sql oturum=2 ad="Kullanıcı farkında değil"
INSERT INTO irsaliye VALUES (9001, '77,25', DATE '2026-03-31');

COMMIT;
```

```plsql oturum=yonetici ad="2. Kuralları taşı, 3. aradakileri al, 4. yer değiştir"
DECLARE
  v_hata PLS_INTEGER;
BEGIN
  -- Primary key, index, trigger, yetki
  DBMS_REDEFINITION.COPY_TABLE_DEPENDENTS('OGREN', 'IRSALIYE', 'IRSALIYE_YENI', num_errors => v_hata);
  DBMS_OUTPUT.PUT_LINE('Taşınamayan: ' || v_hata);

  DBMS_REDEFINITION.SYNC_INTERIM_TABLE('OGREN', 'IRSALIYE', 'IRSALIYE_YENI');
  DBMS_REDEFINITION.FINISH_REDEF_TABLE('OGREN', 'IRSALIYE', 'IRSALIYE_YENI');
END;
/
```

```sql ad="Adı aynı, türü yeni"
SELECT column_name, data_type FROM user_tab_columns WHERE table_name = 'IRSALIYE' ORDER BY column_id;

SELECT COUNT(*) AS satir, SUM(tutar) AS toplam, MAX(irsaliye_id) AS son FROM irsaliye;
```

Arada eklenen 9001 numaralı irsaliye de geldi. `FINISH` adımı tabloyu yalnızca adları değiştirecek kadar kilitler. Eski hali `irsaliye_yeni` adıyla duruyor, işin bitince silersin:

```sql ad="Eskisini sil"
DROP TABLE irsaliye_yeni PURGE;
```

> [!dikkat] Yarıda kalırsa
> `START` ya da `COPY` hata verirse baştan başlamadan önce `DBMS_REDEFINITION.ABORT_REDEF_TABLE('OGREN', 'IRSALIYE', 'IRSALIYE_YENI')` çalıştır. Yoksa Oracle iki tabloyu birbirine bağlı sanır, yan tabloyu silmene bile izin vermez. `DBMS_REDEFINITION` Enterprise Edition ister.

## İki sürüm yan yana: edition

Tablodan sonra sıra kodda. Bir paketi `CREATE OR REPLACE` ile değiştirdiğin an herkes yeni halini kullanmaya başlar. Yarısı eski ekranda, yarısı yenide olan kullanıcılar için bu iyi değil.

**Edition**, aynı adlı prosedürün, view'un, trigger'ın **iki halini birden** saklar. Hangi oturum hangi edition'daysa onu görür. Tablolar ise tektir, herkes aynı veriye yazar.

Bir kullanıcıya edition özelliği bir kez açılır ve **bir daha kapatılamaz**. O yüzden denemeyi ayrı bir kullanıcıyla yapalım:

```sql oturum=yonetici ad="Deneme kullanıcısı"
CREATE USER surumcu IDENTIFIED BY surumcu QUOTA 10M ON users ENABLE EDITIONS;

GRANT CREATE SESSION, CREATE TABLE, CREATE VIEW, CREATE PROCEDURE, CREATE TRIGGER TO surumcu;
```

İlk sürüm. Tablonun önüne bir **editioning view** koyuyoruz, uygulama hep `musteri` adını kullanıyor:

```sql oturum=surumcu:surumcu ad="Sürüm 1"
CREATE TABLE musteri_t (musteri_id NUMBER PRIMARY KEY, ad_soyad VARCHAR2(60));

INSERT INTO musteri_t VALUES (1, 'Ayşe Kaya');

COMMIT;

CREATE EDITIONING VIEW musteri AS SELECT musteri_id, ad_soyad FROM musteri_t;
```

```plsql oturum=surumcu:surumcu ad="Sürüm 1'in kodu"
CREATE FUNCTION selam (p_id NUMBER) RETURN VARCHAR2 IS
  v musteri.ad_soyad%TYPE;
BEGIN
  SELECT ad_soyad INTO v FROM musteri WHERE musteri_id = p_id;
  RETURN 'Merhaba ' || v;
END;
/
```

Şimdi yeni sürüm. Yeni bir edition açılır, oturum ona geçer, değişiklikler **orada** yapılır:

```sql oturum=yonetici ad="Yeni edition"
CREATE EDITION v2;

GRANT USE ON EDITION v2 TO surumcu;
```

```sql oturum=surumcu:surumcu ad="Sürüm 2'ye geç, view'u değiştir"
ALTER TABLE musteri_t ADD (ad VARCHAR2(30), soyad VARCHAR2(30));

ALTER SESSION SET EDITION = v2;

CREATE OR REPLACE EDITIONING VIEW musteri AS SELECT musteri_id, ad, soyad FROM musteri_t;
```

```plsql oturum=surumcu:surumcu ad="Sürüm 2'nin kodu"
CREATE OR REPLACE FUNCTION selam (p_id NUMBER) RETURN VARCHAR2 IS
  v musteri.ad%TYPE;
BEGIN
  SELECT ad INTO v FROM musteri WHERE musteri_id = p_id;
  RETURN 'Merhaba ' || v;
END;
/

-- Eski sürümden yazılanı yeni sütunlara taşıyan özel trigger
CREATE OR REPLACE TRIGGER musteri_ileri
BEFORE INSERT OR UPDATE OF ad_soyad ON musteri_t
FOR EACH ROW
FORWARD CROSSEDITION
BEGIN
  :NEW.ad    := REGEXP_REPLACE(:NEW.ad_soyad, '\s+\S+$');
  :NEW.soyad := REGEXP_SUBSTR(:NEW.ad_soyad, '\S+$');
END;
/
```

Aynı oturumda iki sürüm arasında gidip gelelim. Eski sürümde yeni bir müşteri ekleniyor:

```sql oturum=surumcu:surumcu ad="Eski sürüm"
ALTER SESSION SET EDITION = ora$base;

UPDATE musteri SET ad_soyad = ad_soyad;

INSERT INTO musteri VALUES (2, 'Can Demir');

COMMIT;

SELECT m.*, selam(musteri_id) AS selam FROM musteri m ORDER BY musteri_id;
```

```sql oturum=surumcu:surumcu ad="Yeni sürüm"
ALTER SESSION SET EDITION = v2;

SELECT m.*, selam(musteri_id) AS selam FROM musteri m ORDER BY musteri_id;
```

Aynı `SELECT`, aynı fonksiyon adı, aynı veri, iki farklı sonuç. Eski ekranlar kapandıkça kullanıcılar yeni edition'a geçer. Bu arada gördüğün trigger, önceki yarımın geçiş trigger'ı ile aynı işi yapıyor. Farkı: `CROSSEDITION` yazdığı için yalnızca **eski** sürümden gelen yazmalarda çalışır.

```sql oturum=yonetici kapat=surumcu ad="Topla"
DROP USER surumcu CASCADE;

DROP EDITION v2 CASCADE;
```

> [!bilgi] Ne zaman değer?
> Edition her Oracle'da var, ek lisans istemez. Ama bütün tabloların önüne view koymayı gerektirir ve sonradan eklemek zahmetlidir. Gece bakım yapabilen bir şirket için "genişlet, taşı, daralt" yeter. Edition, bir dakika bile kapanamayan sistemler için.

## Aynı kod, farklı Oracle sürümü

İş yerinde deneme sunucusu 23ai, asıl sistem 19c olabilir. Yeni bir özelliği kullanan kod eski sürümde derlenmez. **Koşullu derleme**, kodun hangi parçasının derleneceğini baştan seçer. Seçilmeyen parça hiç yokmuş gibi davranır, içinde o sürümün tanımadığı bir söz dizimi bile olabilir:

```plsql ad="Sürüme göre derlenen kod"
CREATE OR REPLACE FUNCTION saat_fazlasi (p_tutar NUMBER) RETURN VARCHAR2 IS
BEGIN
  $IF DBMS_DB_VERSION.VERSION >= 23 $THEN
    RETURN 'yeni yol: ' || p_tutar;
  $ELSE
    RETURN 'eski yol: ' || p_tutar;
  $END
END;
/
```

```sql ad="Hangisi derlendi?"
SELECT saat_fazlasi(10) AS sonuc FROM dual;
```

```sql ad="Topla"
DROP FUNCTION saat_fazlasi;
DROP TABLE irsaliye PURGE;
DROP TABLE kisi PURGE;
```

## Hangisi ne zaman?

| Değişiklik | Yol |
|---|---|
| Yeni sütun, yeni kural, yeni index | Komutun beklemeye razı hali: `ADD`, `ENABLE NOVALIDATE`, `ONLINE` |
| Kullanılan sütunu bölmek, adını değiştirmek | Genişlet, taşı, daralt |
| Dolu sütunun türü, tabloyu partition'a çevirmek | `DBMS_REDEFINITION`, partition için `MODIFY PARTITION BY … ONLINE` ([[48]]. bölüm) |
| Paketleri kullanıcılar içindeyken yenilemek | Edition |
| Aynı kodu iki Oracle sürümünde çalıştırmak | `$IF … $THEN` |

## Alıştırmalar

```alistirma 67.1 Geçiş trigger'ı
`rehber` tablosunda telefonlar `telefon` sütununda karışık yazılmış: `0532 000 10 01`, `(0322) 000 00 03`. Yeni `telefon_sade` sütunu yalnızca rakamları tutacak. `rehber_gecis_trg` trigger'ını yaz: satır eklenince ya da `telefon` değişince `telefon_sade`, `telefon` içindeki rakamlardan oluşsun. `telefon` boşsa o da boş olsun.
tur: NESNE
nesne: rehber_gecis_trg
ipucu: Satır yazılmadan **önce** araya girip yeni sütunu sen doldurmalısın.
ipucu: `BEFORE INSERT OR UPDATE OF telefon ON rehber FOR EACH ROW`, içinde `:NEW.telefon_sade := REGEXP_REPLACE(:NEW.telefon, '[^0-9]');`
hazirlik:
DROP TABLE IF EXISTS rehber PURGE;
CREATE TABLE rehber (rehber_id NUMBER PRIMARY KEY, telefon VARCHAR2(30), telefon_sade VARCHAR2(15), aciklama VARCHAR2(30));
INSERT INTO rehber (rehber_id, telefon) VALUES (1, '0532 000 10 01');
INSERT INTO rehber (rehber_id, telefon) VALUES (2, '(0322) 000 00 03');
COMMIT;
cozum:
CREATE OR REPLACE TRIGGER rehber_gecis_trg
BEFORE INSERT OR UPDATE OF telefon ON rehber
FOR EACH ROW
BEGIN
  :NEW.telefon_sade := REGEXP_REPLACE(:NEW.telefon, '[^0-9]');
END;
/
test:
INSERT INTO rehber (rehber_id, telefon) VALUES (10, '+90 (533) 111-22-33');
esit('Yeni eklenen satırda telefon_sade', say('SELECT TO_NUMBER(telefon_sade) FROM rehber WHERE rehber_id = 10'), 905331112233);
UPDATE rehber SET telefon = '0216 000 00 01' WHERE rehber_id = 1;
dogru('Telefon değişince telefon_sade de değişmeli ve baştaki 0 kalmalı', say(q'[SELECT COUNT(*) FROM rehber WHERE rehber_id = 1 AND telefon_sade = '02160000001']') = 1);
UPDATE rehber SET telefon = NULL WHERE rehber_id = 1;
dogru('Telefon boşalınca telefon_sade de boş olmalı', say('SELECT COUNT(*) FROM rehber WHERE rehber_id = 1 AND telefon_sade IS NULL') = 1);
---
UPDATE rehber SET telefon_sade = '123' WHERE rehber_id = 2;
dogru('Telefona dokunmayan UPDATE telefon_sade sütununu ezmemeli', say(q'[SELECT COUNT(*) FROM rehber WHERE rehber_id = 2 AND telefon_sade = '123']') = 1);
yanlis: Yalnızca yeni satırları yakalıyor. Telefonu sonradan değişen kişi eski numarasıyla kalır.
CREATE OR REPLACE TRIGGER rehber_gecis_trg BEFORE INSERT ON rehber FOR EACH ROW BEGIN :NEW.telefon_sade := REGEXP_REPLACE(:NEW.telefon, '[^0-9]'); END;
/
yanlis: `OF telefon` yazmadığın için her `UPDATE` sütunu yeniden dolduruyor. Yeni uygulama `telefon_sade` alanına kendi yazmaya başlayınca yazdığı silinir.
CREATE OR REPLACE TRIGGER rehber_gecis_trg BEFORE INSERT OR UPDATE ON rehber FOR EACH ROW BEGIN :NEW.telefon_sade := REGEXP_REPLACE(:NEW.telefon, '[^0-9]'); END;
/
temizlik:
DROP TABLE IF EXISTS rehber PURGE;
```

```alistirma 67.2 Parça parça doldur
Şimdi sıra eski satırlarda. `rehber_doldur(p_kac NUMBER) RETURN NUMBER` fonksiyonunu yaz: `telefon` dolu, `telefon_sade` boş olan satırlardan **en çok** `p_kac` tanesini doldursun, kaç satır doldurduğunu döndürsün. İş bitince 0 döndürmeli ki çağıran döngü durabilsin. `COMMIT` etme, her turdan sonra çağıran edecek.
tur: NESNE
nesne: rehber_doldur
ipucu: Tek bir `UPDATE` yeter. Kaç satırı etkilediğini PL/SQL sana söyler.
ipucu: `WHERE telefon IS NOT NULL AND telefon_sade IS NULL AND ROWNUM <= p_kac`, sonra `RETURN SQL%ROWCOUNT;`
hazirlik:
DROP TABLE IF EXISTS rehber PURGE;
CREATE TABLE rehber (rehber_id NUMBER PRIMARY KEY, telefon VARCHAR2(30), telefon_sade VARCHAR2(15));
INSERT INTO rehber (rehber_id, telefon) SELECT level, '0532 ' || TO_CHAR(level, 'FM000') || ' 10 01' FROM dual CONNECT BY level <= 7;
INSERT INTO rehber (rehber_id, telefon) VALUES (8, NULL);
UPDATE rehber SET telefon_sade = '999' WHERE rehber_id = 7;
COMMIT;
cozum:
CREATE OR REPLACE FUNCTION rehber_doldur (p_kac NUMBER) RETURN NUMBER IS
BEGIN
  UPDATE rehber
  SET    telefon_sade = REGEXP_REPLACE(telefon, '[^0-9]')
  WHERE  telefon IS NOT NULL
  AND    telefon_sade IS NULL
  AND    ROWNUM <= p_kac;

  RETURN SQL%ROWCOUNT;
END;
/
test:
DECLARE v NUMBER; BEGIN
  EXECUTE IMMEDIATE 'BEGIN :1 := rehber_doldur(4); END;' USING OUT v;
  esit('İlk tur rehber_doldur(4)', v, 4);
  EXECUTE IMMEDIATE 'BEGIN :1 := rehber_doldur(4); END;' USING OUT v;
  esit('İkinci turda kalan satır sayısı', v, 2);
  EXECUTE IMMEDIATE 'BEGIN :1 := rehber_doldur(4); END;' USING OUT v;
  esit('Doldurulacak satır kalmayınca (telefonu boş olan sayılmaz)', v, 0);
END;
---
esit('Yalnızca rakamlardan oluşan telefon_sade sayısı', say(q'[SELECT COUNT(*) FROM rehber WHERE telefon_sade = REPLACE(telefon, ' ')]'), 6);
esit('Dolu olana dokunulmamalı (7 numara)', say('SELECT TO_NUMBER(telefon_sade) FROM rehber WHERE rehber_id = 7'), 999);
yanlis: Telefonu boş olan satır her turda yeniden seçilir. Fonksiyon hiç 0 döndürmez, döngü sonsuza kadar sürer.
CREATE OR REPLACE FUNCTION rehber_doldur (p_kac NUMBER) RETURN NUMBER IS BEGIN UPDATE rehber SET telefon_sade = REGEXP_REPLACE(telefon, '[^0-9]') WHERE telefon_sade IS NULL AND ROWNUM <= p_kac; RETURN SQL%ROWCOUNT; END;
/
temizlik:
DROP TABLE IF EXISTS rehber PURGE;
DROP FUNCTION rehber_doldur;
```

## Özet

- Açık tek bir işlem, tabloyu kilitlemek isteyen `ALTER` ve `CREATE INDEX` komutunu durdurur. `ONLINE` yazılabiliyorsa yaz, değilse `ddl_lock_timeout` ver.
- `DEFAULT` ile sütun eklemek satırlara dokunmaz. Sonradan `UPDATE` ile doldurmak hepsini yazar.
- Kullanılan sütunu tek adımda değiştirme: genişlet, taşı, daralt. Trigger, eski satırları doldurmadan **önce** kurulur.
- `DBMS_REDEFINITION` tabloyu yanda kurar, en sonda adını değiştirir. Yarıda kalırsa `ABORT`.
- Edition, kodun iki halini yan yana tutar. `$IF` ise aynı kodu farklı Oracle sürümlerinde derletir.
