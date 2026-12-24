---
no: 68
ad: Şemayı sürümlemek: Liquibase ve Flyway
kisim: 10
ozet: Hangi değişiklik hangi veritabanında çalıştı? Elle takip etmek yerine veritabanının kendisine tutturmak ve bunu yapan hazır araçlar.
---
Leylek Kargo'nun üç veritabanı var: senin bilgisayarındaki, test sunucusundaki ve asıl sistem. Geçen ay `odeme` tablosuna bir sütun ekledin. Test sunucusuna da ekledin. Asıl sisteme eklendi mi? Kim ekledi, hangi gün?

Programın kodu Git'te durduğu için bu soruların cevabı kodda bellidir. Tablolar Git'te durmaz. Bu bölümün işi, **değişiklik dosyalarını** Git'e koymak ve her veritabanına "bende hangileri çalıştı" listesini tutturmak.

## Aracı önce kendimiz yazalım

Fikir o kadar küçük ki yirmi satıra sığıyor. Uygulanan her değişiklik bir tabloya yazılır:

```sql ad="Geçmiş tablosu"
DROP TABLE IF EXISTS kampanya PURGE;
DROP TABLE IF EXISTS sema_gecmisi PURGE;

CREATE TABLE sema_gecmisi (
  surum  NUMBER PRIMARY KEY,
  ad     VARCHAR2(60) NOT NULL,
  ozet   VARCHAR2(64) NOT NULL,
  zaman  DATE DEFAULT SYSDATE NOT NULL
);
```

`ozet` sütunu, komutun metninden hesaplanan parmak izi. Metinde tek harf değişse o da değişir:

```plsql ad="Mini göç aracı"
CREATE OR REPLACE PROCEDURE uygula (p_surum NUMBER, p_ad VARCHAR2, p_sql VARCHAR2) IS
  v_ozet  sema_gecmisi.ozet%TYPE;
  v_eski  sema_gecmisi.ozet%TYPE;
BEGIN
  SELECT RAWTOHEX(STANDARD_HASH(p_sql, 'SHA256')) INTO v_ozet FROM dual;

  SELECT MAX(ozet) INTO v_eski FROM sema_gecmisi WHERE surum = p_surum;

  IF v_eski = v_ozet THEN
    DBMS_OUTPUT.PUT_LINE(p_surum || ' zaten var, geçildi');
  ELSIF v_eski IS NOT NULL THEN
    RAISE_APPLICATION_ERROR(-20080, p_surum || ' uygulandıktan sonra dosyası değişmiş');
  ELSE
    EXECUTE IMMEDIATE p_sql;
    INSERT INTO sema_gecmisi (surum, ad, ozet) VALUES (p_surum, p_ad, v_ozet);
    COMMIT;
    DBMS_OUTPUT.PUT_LINE(p_surum || ' uygulandı: ' || p_ad);
  END IF;
END;
/
```

İlk iki değişikliği uygula:

```plsql ad="İki değişiklik"
BEGIN
  uygula(1, 'kampanya tablosu', 'CREATE TABLE kampanya (kampanya_id NUMBER PRIMARY KEY, ad VARCHAR2(60) NOT NULL)');
  uygula(2, 'indirim yüzdesi',  'ALTER TABLE kampanya ADD (yuzde NUMBER(2) DEFAULT 0 NOT NULL)');
END;
/
```

Ertesi hafta üçüncüsü eklendi. Listenin **tamamını** baştan çalıştırıyorsun:

```plsql ad="Aynı liste, bir fazlasıyla"
BEGIN
  uygula(1, 'kampanya tablosu', 'CREATE TABLE kampanya (kampanya_id NUMBER PRIMARY KEY, ad VARCHAR2(60) NOT NULL)');
  uygula(2, 'indirim yüzdesi',  'ALTER TABLE kampanya ADD (yuzde NUMBER(2) DEFAULT 0 NOT NULL)');
  uygula(3, 'bitiş tarihi',     'ALTER TABLE kampanya ADD (bitis DATE)');
END;
/
```

Hangi veritabanında çalıştırırsan çalıştır, eksik olanlar uygulanır, diğerleri geçilir. Boş bir veritabanında üçü, asıl sistemde belki yalnızca sonuncusu. "Buraya hangisini kurmuştum?" sorusu ortadan kalktı.

Biri uygulanmış eski bir dosyayı düzeltmeye kalkarsa:

```plsql hata ad="Eski dosyayı değiştirmek"
BEGIN
  uygula(2, 'indirim yüzdesi', 'ALTER TABLE kampanya ADD (yuzde NUMBER(3) DEFAULT 0 NOT NULL)');
END;
/
```

Bu hata iyi bir hata. Dosya sessizce değişseydi, yeni kurulan veritabanlarında sütun 3 haneli, eskilerde 2 haneli olurdu. Kural: **uygulanmış dosyaya dokunma, düzeltmeyi yeni bir dosyayla yap.**

```sql ad="Kim, ne zaman?"
SELECT surum, ad, SUBSTR(ozet, 1, 8) AS ozet FROM sema_gecmisi ORDER BY surum;
```

### Oracle'da yarım kalan değişiklik

PostgreSQL'de bir değişiklik dosyası yarıda hata verirse dosyanın tamamı geri alınır. Oracle'da `CREATE` ve `ALTER` kendi `COMMIT`'ini yapar ([[26]]. bölüm), geri alınmaz. İki komutlu bir dosya düşün:

```plsql hata ad="İkinci komut hatalı"
BEGIN
  EXECUTE IMMEDIATE 'ALTER TABLE kampanya ADD (sehir VARCHAR2(30))';
  EXECUTE IMMEDIATE 'ALTER TABLE kampanya ADD (yuzde NUMBER)';       -- bu sütun zaten var
END;
/
```

```sql ad="Birincisi kaldı"
SELECT column_name FROM user_tab_columns WHERE table_name = 'KAMPANYA' ORDER BY column_id;
```

Dosya "başarısız" oldu ama yarısı uygulandı. Düzeltip yeniden çalıştırınca bu kez **birinci** komut hata verir. O yüzden Oracle'da dosya başına **tek** yapı değişikliği yaz.

```tahmin
Paketler ve view'lar da bu numaralı dosyalara mı konmalı?
- Evet, her değişiklik yeni bir numara almalı
* Hayır, onlar tek dosyada durur ve dosya değişince yeniden çalışır
- Hayır, onları elle kurmak daha güvenli
> `CREATE OR REPLACE` her seferinde tamamını yazar, içinde kaybolacak veri yoktur. Paket için her değişiklikte `V41`, `V57`, `V63` açarsan aynı kodun üç kopyası olur, neyin değiştiğini Git'te göremezsin. Hazır araçlar bu ikinci türü de tanır.
```

## Flyway: dosya adı her şeyi söyler

Yazdığımız aracın olgunlaşmış hali. Dosyaları bir klasöre koyarsın, adları sırayı belirler:

```metin
sql/
  V1__kampanya_tablosu.sql        numaralı: bir kez çalışır
  V2__indirim_yuzdesi.sql
  V2.1__bitis_tarihi.sql
  R__kampanya_pkg.sql             tekrarlanan: içeriği değişince yeniden çalışır
```

`V`, sürüm numarası, **iki** alt çizgi, açıklama. `R` ile başlayanlar numara almaz ve her seferinde numaralılardan sonra çalışır. Geçmişi `flyway_schema_history` tablosunda tutar.

```metin
flyway info        neler uygulandı, neler bekliyor
flyway migrate     bekleyenleri sırayla uygula
flyway validate    uygulanmış dosyalardan değişen var mı?
flyway baseline    dolu bir veritabanını "buraya kadarı tamam" diye işaretle
flyway repair      yarım kalan kaydı temizle
```

`baseline` iş yeri için önemli. Yıllardır yaşayan bir veritabanında 1 numaradan başlayamazsın. Bugünkü hali başlangıç sayar, bundan sonrakileri dosyayla yaparsın.

## Liquibase: değişikliğin yanında geri alması

Liquibase'de birim dosya değil **changeset**. Bir dosyada birden çok olabilir, her birinin yazanı ve numarası vardır. Düz SQL dosyasına yorum satırlarıyla yazılır:

```metin
--liquibase formatted sql

--changeset nermin:1
CREATE TABLE kampanya (kampanya_id NUMBER PRIMARY KEY, ad VARCHAR2(60) NOT NULL);
--rollback DROP TABLE kampanya;

--changeset nermin:2
ALTER TABLE kampanya ADD (yuzde NUMBER(2) DEFAULT 0 NOT NULL);
--rollback ALTER TABLE kampanya DROP COLUMN yuzde;

--changeset nermin:paket runOnChange:true endDelimiter:/
CREATE OR REPLACE PROCEDURE kampanya_bitir IS
BEGIN
  DELETE kampanya WHERE bitis < SYSDATE;
END;
/
```

Geçmişi `DATABASECHANGELOG` tablosundadır. `--rollback` satırı, `rollback-count 1` komutuyla son değişikliği geri almanı sağlar.

> [!dikkat] Geri alma veriyi geri getirmez
> `DROP COLUMN yuzde` sütunla birlikte içindeki yüzdeleri de siler. Yeniden ekleyince boş gelir. Asıl sistemde sorunu genelde **ileriye doğru**, yeni bir değişiklikle düzeltirsin. Geri alma senin bilgisayarında ve test sunucusunda işe yarar.

Oracle'da çalışan için bir kolaylık: Oracle'ın komut satırı aracı **SQLcl** (eski adıyla SQL*Plus'ın yerini alan araç), Liquibase'i içinde getirir. Ayrıca kurman gerekmez. Var olan bir şemanın dosyalarını da kendi çıkarır:

```metin
lb generate-schema                      şemadaki her şeyi dosyalara yaz
lb update -changelog-file ana.xml       eksik olanları uygula
lb update-sql -changelog-file ana.xml   uygulamadan önce SQL'ini göster
lb history                              bu veritabanında ne çalıştı?
```

`update-sql` alışkanlık olsun. Aracın asıl sistemde ne çalıştıracağını önce okursun.

> [!is] Lisansa bak
> Liquibase'in ücretsiz sürümü 5.0 ile birlikte Functional Source License'a geçti. İki yıl sonra açık kaynak lisansa dönen, ilk iki yılında Liquibase'e rakip ürün yapmayı kısıtlayan bir lisans. Şirket içinde kullanmadan önce lisans dosyasını şirketinin kurallarıyla karşılaştır. Flyway'in de ücretsiz ve ücretli sürümleri var, özellikleri aynı değil.

> [!bilgi] Bu iki aracı burada çalıştırmadım
> Atlastaki bütün SQL gerçek Oracle'da çalıştı. Flyway ve Liquibase komutları ise belgelerinden yazıldı, denenmedi. Kurarken kendi sürümünün belgesine bak.

## Var olan şemayı dosyaya çevirmek

Araçsız başlamak istersen Oracle her nesnenin `CREATE` komutunu sana verir. Depolama ayrıntılarını kapatırsan okunur bir şey çıkar:

```plsql ad="Sadeleştir"
BEGIN
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SEGMENT_ATTRIBUTES', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SQLTERMINATOR', TRUE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'EMIT_SCHEMA', FALSE);
END;
/
```

```sql ad="kampanya nasıl kurulmuştu?"
SELECT DBMS_METADATA.GET_DDL('TABLE', 'KAMPANYA') AS komut FROM dual;
```

```sql ad="Topla"
DROP PROCEDURE uygula;
DROP TABLE kampanya PURGE;
DROP TABLE sema_gecmisi PURGE;
```

## Hangisini seçmeli?

| | Flyway | Liquibase | Kendi betiklerin |
|---|---|---|---|
| Yazdığın | Düz SQL dosyası | SQL, XML, YAML ya da JSON | Düz SQL dosyası |
| Sırayı belirleyen | Dosya adı | Ana dosyadaki sıra | Sen |
| Oracle ile gelen | Hayır | Evet, SQLcl içinde | Her zaman |
| Uygun olduğu yer | Sade, SQL bilen ekip | Birden çok veritabanı markası, geri alma isteyen ekip | Tek kişi, birkaç dosya |

Hangisini seçersen seç, kazancın üç alışkanlıktan gelir: her değişiklik dosyada, her dosya Git'te, asıl sisteme elle komut yazılmıyor.

## Alıştırmalar

```alistirma 68.1 Bu veritabanında ne eksik?
`dosya` tablosu Git'teki değişiklik dosyalarını (`surum`, `ozet`), `uygulanan` tablosu bu veritabanında çalışanları (`surum`, `ozet`) tutuyor. Her sürüm için `surum` ve `durum` göster. Dosyası var, uygulanmamışsa `BEKLIYOR`. Uygulanmış ama dosyası yoksa `DOSYASI YOK`. İkisi de var, `ozet` farklıysa `DEGISMIS`. İkisi de var ve aynıysa `TAMAM`. Sürüme göre sırala.
sirali: evet
ipucu: Bir tarafta olup diğerinde olmayanı **iki yönden de** görmen gerek ([[12]]. bölüm).
ipucu: `FROM dosya d FULL JOIN uygulanan u ON u.surum = d.surum`, sonra `CASE WHEN u.surum IS NULL THEN 'BEKLIYOR' WHEN d.surum IS NULL ...`. Sürüm için `COALESCE(d.surum, u.surum)`.
hazirlik:
DROP TABLE IF EXISTS dosya PURGE;
DROP TABLE IF EXISTS uygulanan PURGE;
CREATE TABLE dosya (surum NUMBER PRIMARY KEY, ozet VARCHAR2(8) NOT NULL);
CREATE TABLE uygulanan (surum NUMBER PRIMARY KEY, ozet VARCHAR2(8) NOT NULL);
INSERT INTO dosya VALUES (1, 'a91f03c2');
INSERT INTO dosya VALUES (2, '77be10d4');
INSERT INTO dosya VALUES (3, '0c5529ab');
INSERT INTO dosya VALUES (5, 'e2184f60');
INSERT INTO uygulanan VALUES (1, 'a91f03c2');
INSERT INTO uygulanan VALUES (2, '51aa93fe');
INSERT INTO uygulanan VALUES (4, '9d3307bc');
COMMIT;
ek: INSERT INTO dosya VALUES (6, 'c4410e7d'); INSERT INTO uygulanan VALUES (6, 'c4410e7d'); INSERT INTO uygulanan VALUES (7, '13f0a5b9'); INSERT INTO dosya VALUES (8, '6be0912c');
cozum:
SELECT COALESCE(d.surum, u.surum) AS surum,
       CASE
         WHEN u.surum IS NULL    THEN 'BEKLIYOR'
         WHEN d.surum IS NULL    THEN 'DOSYASI YOK'
         WHEN d.ozet <> u.ozet   THEN 'DEGISMIS'
         ELSE 'TAMAM'
       END AS durum
FROM   dosya d
FULL   JOIN uygulanan u ON u.surum = d.surum
ORDER  BY surum;
yanlis: Uygulanmış ama dosyası silinmiş sürüm (4) listede yok. En tehlikelisi o: yeni kurulan veritabanında hiç olmayacak.
SELECT d.surum, CASE WHEN u.surum IS NULL THEN 'BEKLIYOR' WHEN d.ozet <> u.ozet THEN 'DEGISMIS' ELSE 'TAMAM' END AS durum FROM dosya d LEFT JOIN uygulanan u ON u.surum = d.surum ORDER BY d.surum;
yanlis: `CASE` yukarıdan aşağı dener. Uygulanmamış sürümde `u.ozet` boş, `=` tutmadığı için `ELSE` dalına düşüp `DEGISMIS` olmuş. Önce "yok mu?" diye sor.
SELECT COALESCE(d.surum, u.surum) AS surum, CASE WHEN d.ozet = u.ozet THEN 'TAMAM' WHEN d.surum IS NULL THEN 'DOSYASI YOK' ELSE 'DEGISMIS' END AS durum FROM dosya d FULL JOIN uygulanan u ON u.surum = d.surum ORDER BY 1;
temizlik:
DROP TABLE IF EXISTS dosya PURGE;
DROP TABLE IF EXISTS uygulanan PURGE;
```

```alistirma 68.2 İkinci kez çalışınca patlamayan betik
Araç yoksa betiğin kendisi dikkatli olmalı. `sutun_ekle(p_tablo VARCHAR2, p_sutun VARCHAR2, p_tip VARCHAR2)` prosedürünü yaz: sütun yoksa eklesin, **zaten varsa** sessizce geçsin. Tablo yoksa ya da tip yanlışsa hata eskisi gibi görünmeli.
tur: NESNE
nesne: sutun_ekle
ipucu: Önce ekle, sonra yalnızca "bu sütun zaten var" hatasını yakala. Hangi numara olduğunu yukarıdaki yarım kalan değişiklikte gördün.
ipucu: `PRAGMA EXCEPTION_INIT(sutun_var, -1430)` ve `EXCEPTION WHEN sutun_var THEN NULL;`. Komut: `'ALTER TABLE ' || p_tablo || ' ADD (' || p_sutun || ' ' || p_tip || ')'`
cozum:
CREATE OR REPLACE PROCEDURE sutun_ekle (p_tablo VARCHAR2, p_sutun VARCHAR2, p_tip VARCHAR2) IS
  sutun_var EXCEPTION;
  PRAGMA EXCEPTION_INIT(sutun_var, -1430);
BEGIN
  EXECUTE IMMEDIATE 'ALTER TABLE ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_tablo)
                 || ' ADD (' || DBMS_ASSERT.SIMPLE_SQL_NAME(p_sutun) || ' ' || p_tip || ')';
EXCEPTION
  WHEN sutun_var THEN NULL;
END;
/
test:
EXECUTE IMMEDIATE 'DROP TABLE IF EXISTS sutun_dene PURGE';
EXECUTE IMMEDIATE 'CREATE TABLE sutun_dene (id NUMBER)';
EXECUTE IMMEDIATE q'[BEGIN sutun_ekle('sutun_dene', 'renk', 'VARCHAR2(10)'); END;]';
esit('Yeni sütun eklendi mi?', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'SUTUN_DENE' AND column_name = 'RENK' AND data_length = 10]'), 1);
EXECUTE IMMEDIATE q'[BEGIN sutun_ekle('sutun_dene', 'renk', 'VARCHAR2(10)'); END;]';
esit('İkinci çağrıdan sonra sütun sayısı', say(q'[SELECT COUNT(*) FROM user_tab_columns WHERE table_name = 'SUTUN_DENE']'), 2);
---
hata_bekle('Olmayan tablo', q'[BEGIN sutun_ekle('hic_olmayan_tablo', 'renk', 'NUMBER'); END;]', -942);
hata_bekle('Olmayan tip', q'[BEGIN sutun_ekle('sutun_dene', 'boy', 'YOK_BOYLE_TIP'); END;]', -902);
EXECUTE IMMEDIATE 'DROP TABLE IF EXISTS sutun_dene PURGE';
yanlis: `WHEN OTHERS THEN NULL` her hatayı yutuyor. Tablo adını yanlış yazan kişi "tamam" sanır, sütun hiç eklenmez.
CREATE OR REPLACE PROCEDURE sutun_ekle (p_tablo VARCHAR2, p_sutun VARCHAR2, p_tip VARCHAR2) IS BEGIN EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tablo || ' ADD (' || p_sutun || ' ' || p_tip || ')'; EXCEPTION WHEN OTHERS THEN NULL; END;
/
dogru: Önce sütunun olup olmadığına bakan yol da olur.
CREATE OR REPLACE PROCEDURE sutun_ekle (p_tablo VARCHAR2, p_sutun VARCHAR2, p_tip VARCHAR2) IS n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM user_tab_columns WHERE table_name = UPPER(p_tablo) AND column_name = UPPER(p_sutun); IF n = 0 THEN EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tablo || ' ADD (' || p_sutun || ' ' || p_tip || ')'; END IF; END;
/
temizlik:
DROP PROCEDURE sutun_ekle;
DROP TABLE IF EXISTS sutun_dene PURGE;
```

## Özet

- Tablo değişiklikleri de dosyada ve Git'te durur. Her veritabanı hangilerini aldığını kendi tablosunda tutar.
- Uygulanmış dosya değiştirilmez. Düzeltme yeni bir dosyadır.
- Oracle'da `CREATE` ve `ALTER` geri alınmaz. Dosya başına tek yapı değişikliği yaz.
- Paket, view, trigger tekrarlanan dosyada durur. Değişince baştan kurulur.
- Liquibase, SQLcl'in içinde gelir. Flyway'de sırayı dosya adı belirler.
