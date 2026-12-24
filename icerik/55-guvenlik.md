---
no: 55
ad: Güvenlik: satır gizleme, maskeleme ve denetim
kisim: 7
ozet: Aynı tabloya bakan iki kişi farklı satırlar görsün. Telefonun son iki hanesi dışında kalanı gizlensin. Maaşı kim değiştirdi, bilinsin. Uygulamanın hiç yazmadığı bir sorgu gelirse kapı açılmasın.
---
[[51]]. bölümde kapıyı kurduk: kim bağlanabilir, hangi tabloya dokunabilir. Ama yetki tablo düzeyinde işler. Kadıköy şubesine `gonderi` üzerinde `SELECT` verdiğinde bütün Türkiye'yi vermiş olursun. Bu bölüm kapıdan içeri girdikten sonrasıyla ilgili.

| Soru | Araç |
|---|---|
| Aynı tabloda herkes kendi satırlarını görsün | VPD (satır kuralı) ya da data grant |
| Sütun görünsün ama değeri gizlensin | Data Redaction |
| Test ortamına gerçek kişiler gitmesin | Kalıcı maskeleme |
| Kim, neyi, ne zaman yaptı | Unified auditing |
| Uygulamanın yazmadığı sorgu çalışmasın | SQL Firewall |
| Disk çalınırsa veri okunamasın | TDE (şifreli tablespace) |

Yönetici önce iki kullanıcı açıyor ve `ogren`'e bu kuralları kurma yetkisi veriyor:

```sql oturum=yonetici
CREATE USER kadikoy IDENTIFIED BY kadikoy;

CREATE USER uygulama IDENTIFIED BY uygulama;

GRANT CREATE SESSION TO kadikoy, uygulama;

GRANT SELECT, UPDATE ON ogren.gonderi TO kadikoy;

GRANT SELECT ON ogren.musteri TO kadikoy, uygulama;

GRANT ADMINISTER ROW LEVEL SECURITY POLICY, ADMINISTER REDACTION POLICY TO ogren;
```

## VPD: sorguya görünmeden eklenen koşul

**VPD**, tabloya bir fonksiyon bağlar. O tabloya dokunan her sorguda Oracle fonksiyonu çağırır, dönen metni `WHERE` koşulu olarak sorguya ekler. Sorguyu yazan bunu bilmez, kaldıramaz.

```sql
CREATE TABLE sube_yetki (
  kullanici VARCHAR2(128),
  sube_id   NUMBER,
  PRIMARY KEY (kullanici, sube_id)
);

INSERT INTO sube_yetki VALUES ('KADIKOY', 4);

COMMIT;
```

```plsql
CREATE OR REPLACE FUNCTION sube_kurali (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') = p_sema THEN
    RETURN NULL;   -- tablonun sahibine kural yok
  END IF;
  RETURN q'[cikis_sube_id IN (SELECT y.sube_id FROM ogren.sube_yetki y
                              WHERE  y.kullanici = SYS_CONTEXT('USERENV', 'SESSION_USER'))]';
END;
/

BEGIN
  DBMS_RLS.ADD_POLICY(
    object_schema   => 'OGREN',
    object_name     => 'GONDERI',
    policy_name     => 'KENDI_SUBEM',
    function_schema => 'OGREN',
    policy_function => 'SUBE_KURALI',
    statement_types => 'SELECT,UPDATE',
    update_check    => TRUE);
END;
/
```

Şimdi `kadikoy` olarak bağlanalım. DBeaver'da `kadikoy` / `kadikoy` ile yeni bir bağlantı aç:

```sql oturum=kadikoy:kadikoy
SELECT cikis_sube_id, COUNT(*) AS adet
FROM   ogren.gonderi
GROUP  BY cikis_sube_id;
```

Aynı sorguyu `ogren` olarak çalıştırırsan altı şube gelir.

```sahne Yazılan sorgu, çalışan sorgu
SELECT durum, COUNT(*) AS adet
FROM   (SELECT * FROM gonderi
        WHERE  cikis_sube_id IN (SELECT y.sube_id
                                 FROM   sube_yetki y
                                 WHERE  y.kullanici = 'KADIKOY')) g
GROUP  BY durum
ORDER  BY adet DESC
=== Kadıköy'ün yazdığı
isik: SELECT durum, COUNT(*) AS adet || GROUP  BY durum || ORDER  BY adet DESC
Gişedeki ekran yalnızca bunları yazdı: `FROM ogren.gonderi`, gruplama, sıralama. Filtre yok.
--- gonderi, ilk satırlar
SELECT gonderi_id, cikis_sube_id, durum FROM gonderi ORDER BY gonderi_id FETCH FIRST 6 ROWS ONLY
=== Kural araya giriyor
isik: WHERE  cikis_sube_id IN || (SELECT y.sube_id || FROM   sube_yetki y || WHERE  y.kullanici = 'KADIKOY')
Oracle `sube_kurali` fonksiyonunu çağırdı ve dönen metni tablonun etrafına sardı. Gerçek plandaki koşul da budur.
--- Hangi satırlar kaldı
SELECT gonderi_id, cikis_sube_id, durum, CASE WHEN cikis_sube_id = 4 THEN 'tut' ELSE 'sil' END AS "_t"
FROM gonderi ORDER BY gonderi_id FETCH FIRST 6 ROWS ONLY
=== Sonuç
isik: GROUP  BY durum
Toplama işlemi yalnızca kalan satırlar üzerinde yapıldı. Kadıköy, başka şubelerin kaç kargosu olduğunu sayıdan bile çıkaramaz.
--- Kadıköy'ün ekranı
sonuc
```

Kural `UPDATE` için de geçerli. Başka şubenin kargosu Kadıköy için **yoktur**:

```sql oturum=kadikoy:kadikoy
UPDATE ogren.gonderi SET durum = 'IADE' WHERE gonderi_id = 1001;
```

Hata yok, 0 satır. Kendi kargosunu başka şubeye kaçırmak isterse bu kez hata alır. Bunu sağlayan `update_check => TRUE`: satır değişiklikten sonra da kurala uymalı.

```sql oturum=kadikoy:kadikoy hata
UPDATE ogren.gonderi SET cikis_sube_id = 5 WHERE cikis_sube_id = 4;
```

> [!dikkat] Tek kullanıcıyla bağlanan uygulamalar
> Web uygulamaları veritabanına genellikle tek kullanıcıyla bağlanır, `SESSION_USER` herkeste aynıdır. O durumda uygulama, bağlantıyı alınca kimin adına çalıştığını bir **application context**'e yazar, fonksiyon da onu okur. Context'i yalnızca belirli bir paketin yazabilmesi şarttır, yoksa herkes kendini genel müdür ilan eder.

> [!is] Kural fonksiyonu hızlı olmalı
> Fonksiyonun döndürdüğü koşul her sorguya eklenir. `cikis_sube_id` üzerinde index yoksa bütün ekranlar aynı anda yavaşlar. Plan okurken anlamadığın bir filtre görürsen önce `user_policies` view'ına bak.

Data grant'e geçmeden bu kuralı kaldıralım:

```plsql
BEGIN
  DBMS_RLS.DROP_POLICY('OGREN', 'GONDERI', 'KENDI_SUBEM');
END;
/
```

## Data grant: aynı iş, düz SQL ile {26ai+}

26ai aynı fikri fonksiyon yazmadan, `GRANT`'e benzeyen bir cümleyle kurmanı sağlar: hangi satırlar, hangi sütunlar, hangi işlem. Yetki, veritabanı kullanıcısına değil **end user** denen yeni bir tür kullanıcıya verilir. End user'ın şeması yoktur, tablo oluşturamaz, yalnızca kendisine verilen veriyi görür. Uygulamanın gerçek kullanıcıları için düşünülmüştür.

```sql oturum=yonetici
CREATE END USER murat_tez IDENTIFIED BY murat;

CREATE DATA ROLE kurye_rolu;

GRANT DATA ROLE kurye_rolu TO murat_tez;

CREATE ROLE dogrudan_giris;

GRANT CREATE SESSION TO dogrudan_giris;

GRANT dogrudan_giris TO kurye_rolu;

GRANT CREATE DATA GRANT TO ogren;

GRANT ADMINISTER ANY DATA GRANT ON SCHEMA ogren TO ogren;
```

Kuryeler kendi kargolarını görsün, yalnızca durumu ve teslim tarihini değiştirebilsin, ücreti görmesin:

```sql
CREATE OR REPLACE DATA GRANT kurye_isleri
  AS SELECT (ALL COLUMNS EXCEPT ucret), UPDATE (durum, teslim_tarihi)
  ON gonderi
  WHERE kurye_id = (SELECT c.calisan_id FROM ogren.calisan c
                    WHERE  UPPER(c.ad || '_' || c.soyad) = ORA_END_USER_CONTEXT.username)
  TO kurye_rolu;
```

```sql oturum=murat_tez:murat satir=5
SELECT gonderi_id, alici_ad, durum, ucret FROM ogren.gonderi ORDER BY gonderi_id DESC;
```

> [!bilgi] DBeaver'da sorun çıkarsa
> End user yeni bir tür ve DBeaver bağlanırken kendi sorgularını da çalıştırır. Ağaç boş kalır ya da bağlantı hata verirse aynı şeyi kutunun içindeki SQL*Plus'tan yap: `docker exec -it sql-atlasi sqlplus murat_tez/murat@//localhost/FREEPDB1`. Docker kullanmıyorsan `sqlplus` ile başla.

`ucret` sütunu duruyor ama boş. Murat kargosunu teslim edebilir:

```sql oturum=murat_tez:murat
UPDATE ogren.gonderi SET durum = 'TESLIM', teslim_tarihi = SYSDATE WHERE gonderi_id = 1056;

UPDATE ogren.gonderi SET ucret = 0 WHERE gonderi_id = 1056;

ROLLBACK;
```

İkinci komuta dikkat et: yetkisi olmayan sütunu değiştirmek istedi, **hata almadı**, 0 satır değişti. Uygulaman değişen satır sayısını kontrol etmiyorsa kullanıcıya "kaydedildi" der.

Aynı kullanıcıyı komut satırından denersek:

```komut
echo "SELECT COUNT(*) AS kargo FROM ogren.gonderi;" | sqlplus -S murat_tez/murat@//localhost/FREEPDB1
echo "SELECT COUNT(*) FROM ogren.musteri;" | sqlplus -S murat_tez/murat@//localhost/FREEPDB1
```

`musteri` için data grant yok, o yüzden Murat'a göre öyle bir tablo da yok.

## Redaction: sütun görünsün, değeri görünmesin

Çağrı merkezi müşteriyi doğrulamak için telefonun son iki hanesini görmeli, tamamını değil. **Data Redaction** değeri diskte olduğu gibi bırakır, sonucu gönderirken değiştirir.

```plsql
BEGIN
  DBMS_REDACT.ADD_POLICY(
    object_schema         => 'OGREN',
    object_name           => 'MUSTERI',
    policy_name           => 'TELEFON_GIZLE',
    column_name           => 'TELEFON',
    function_type         => DBMS_REDACT.REGEXP,
    regexp_pattern        => '^.*(..)$',
    regexp_replace_string => '*** ** \1',
    expression            => q'[SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'OGREN']');
END;
/
```

```sql oturum=kadikoy:kadikoy satir=4
SELECT musteri_id, ad, telefon FROM ogren.musteri ORDER BY musteri_id;
```

`expression` kuralın kime uygulanacağını söyler: `ogren` dışındaki herkes. Bir politikanın içinde birden çok sütun, her sütun için ayrı yöntem olabilir: `FULL` (sayıyı 0, metni boş gösterir), `PARTIAL`, `REGEXP`, `RANDOM`, `NULLIFY`.

```tahmin
`kadikoy` telefonu yalnızca `*** ** 08` olarak görüyor. Şu sorguyu yazarsa ne olur?
~~~
SELECT ad FROM ogren.musteri
WHERE  telefon LIKE '0532%';
~~~
- Hiç satır gelmez, çünkü gördüğü değerlerin hiçbiri 0532 ile başlamıyor
* Telefonu gerçekten 0532 ile başlayanlar gelir
- Hata alır
> Redaction yalnızca `SELECT` listesindeki sonucu değiştirir. `WHERE` gerçek değere bakar. Sabırlı biri art arda sorularla numarayı hane hane çıkarabilir. Bu yüzden redaction, serbest SQL yazabilen kişiye karşı değil, ekrana bakan kişiye karşı bir önlemdir.
```

Kanıtı:

```sql oturum=kadikoy:kadikoy
SELECT ad, telefon FROM ogren.musteri WHERE telefon LIKE '0532%';
```

> [!bilgi] Lisans
> Bu bölümdeki her şey Free sürümde açık gelir, iş yerinde ise lisansa bağlıdır. VPD, Enterprise Edition'ın içindedir. Redaction ve TDE ayrıca satın alınan Advanced Security paketindedir. SQL Firewall, Database Vault ya da Audit Vault ile birlikte gelir. Kullanmadan önce sor.

## Kalıcı maskeleme: test ortamı

Redaction kopyalanan veriyi korumaz. Test ortamına giden verinin **kendisi** değişmeli. İyi bir maske üç şeyi sağlar: gerçek kişi anlaşılmaz, aynı kişi her tabloda aynı sahte kişiye dönüşür, veri biçimi bozulmaz.

Gizlenen bir tablodan kopya almayı denersen Oracle daha en başta durdurur:

```sql hata
CREATE TABLE musteri_test AS SELECT * FROM musteri;
```

Tablonun sahibi olsan da fark etmez. Redaction kuralı olan sütunu kopyalamak için ya `EXEMPT REDACTION POLICY` yetkisi gerekir ya da kuralın kalkması. Kuralla işimiz bitti, kaldırıyoruz:

```plsql
BEGIN
  DBMS_REDACT.DROP_POLICY('OGREN', 'MUSTERI', 'TELEFON_GIZLE');
END;
/
```

Şimdi maskeli kopya:

```sql
CREATE TABLE musteri_test AS
SELECT musteri_id,
       CASE tip WHEN 'KURUMSAL' THEN 'Firma ' ELSE 'Müşteri ' END || LPAD(musteri_id, 4, '0') AS ad,
       tip, sehir,
       CASE WHEN telefon IS NOT NULL
            THEN '0500 ' || TO_CHAR(MOD(ORA_HASH(musteri_id, 4294967295, 2026), 1000), 'FM000')
                 || ' ' || TO_CHAR(musteri_id, 'FM00') || ' 00' END AS telefon,
       CASE WHEN eposta IS NOT NULL
            THEN 'musteri' || musteri_id || '@test.example' END AS eposta,
       TRUNC(kayit_tarihi, 'YYYY') AS kayit_tarihi
FROM   musteri;

SELECT * FROM musteri_test ORDER BY musteri_id FETCH FIRST 4 ROWS ONLY;
```

Boş telefonlar boş kaldı, çünkü testlerin o durumu da denemesi gerekiyor. Şehir kaldı, raporlar anlamlı olsun. Kayıt tarihi yıla yuvarlandı: tam tarih, tek başına bir kişiyi ele verebilir.

> [!dikkat] Hash gizlemek değildir
> Telefonun yerine `STANDARD_HASH(telefon)` yazmak güvenli görünür ama değildir. Olası telefon sayısı azdır, hepsinin hash'ini hesaplayıp karşılaştırmak dakikalar sürer. Aşağıda son iki hanesini bilmediğimiz bir numarayı hash'inden buluyoruz.

```sql
SELECT '0532 000 00 ' || TO_CHAR(n, 'FM00') AS bulunan_numara
FROM   (SELECT LEVEL - 1 AS n CONNECT BY LEVEL <= 100)
WHERE  STANDARD_HASH('0532 000 00 ' || TO_CHAR(n, 'FM00'), 'SHA256') =
       (SELECT STANDARD_HASH(telefon, 'SHA256') FROM musteri WHERE musteri_id = 8);
```

## Unified auditing: kim, neyi, ne zaman

Denetim bir **policy** ile tanımlanır, `AUDIT` ile açılır. Bir tabloya giren çıkan her şeyi değil, sorulacak soruyu denetle: maaşı kim değiştirdi, şikayetleri kim okudu, kim yanlış parolayla girmeye çalıştı?

```sql oturum=yonetici
CREATE AUDIT POLICY hassas_isler
  ACTIONS UPDATE (maas, prim) ON ogren.calisan,
          SELECT ON ogren.sikayet;

AUDIT POLICY hassas_isler;

CREATE AUDIT POLICY yanlis_giris ACTIONS LOGON;

AUDIT POLICY yanlis_giris WHENEVER NOT SUCCESSFUL;
```

`UPDATE (maas, prim)` biçimi, yani sütun düzeyinde denetim 23ai ile geldi. Öncesinde tablodaki her `UPDATE` kaydedilirdi.

Şimdi iz bırakalım:

```sql
UPDATE calisan SET maas = maas + 1000 WHERE calisan_id = 111;

UPDATE calisan SET sube_id = sube_id WHERE calisan_id = 111;

SELECT COUNT(*) AS adet FROM sikayet;

ROLLBACK;
```

```komut hata atla="^(SQL|Version|Copyright|Help|$)"
sqlplus -L -S kadikoy/yanlis_parola@//localhost/FREEPDB1 < /dev/null
```

```sql oturum=yonetici
SELECT dbusername, action_name, object_name, return_code, sql_text
FROM   unified_audit_trail
WHERE  unified_audit_policies IN ('HASSAS_ISLER', 'YANLIS_GIRIS')
ORDER  BY event_timestamp DESC
FETCH  FIRST 3 ROWS ONLY;
```

Maaş değişikliği `ROLLBACK` edildi ama kaydı duruyor. Denetim kaydı işlemden bağımsızdır, "denedi ama vazgeçti" bilgisi de değerlidir. `return_code` 1017, yanlış parola demektir.

> [!bilgi] Eski usul: AUDIT TABLE
> Eski sistemlerde `AUDIT SELECT ON tablo` ve `SYS.AUD$` görürsün. Bu geleneksel denetim 26ai'de artık desteklenmiyor, yerini `unified_audit_trail` aldı. Kayıtlar kendiliğinden silinmez, `DBMS_AUDIT_MGMT` ile temizlik takvimi kurman gerekir. Kurmazsan [[52]]. bölümdeki dolu disk derdi buradan çıkar.

## SQL Firewall: tanımadığım sorgu giremez {23ai+}

[[41]]. bölümde SQL injection'ı ve asıl çaresini, yani bind variable kullanmayı görmüştük. SQL Firewall ikinci kilittir: uygulama bir süre izlenir, yazdığı sorguların listesi çıkarılır, sonra listede olmayan her sorgu kapıda durdurulur.

```sql oturum=yonetici
GRANT sql_firewall_admin TO system;

SET ROLE ALL;

BEGIN
  DBMS_SQL_FIREWALL.ENABLE;
  DBMS_SQL_FIREWALL.CREATE_CAPTURE(username => 'UYGULAMA', top_level_only => TRUE, start_capture => TRUE);
END;
/
```

Öğrenme dönemi. Uygulama normal işini yapıyor:

```sql oturum=uygulama:uygulama
SELECT ad, sehir FROM ogren.musteri WHERE musteri_id = 1;
```

> [!dikkat] Bunu DBeaver'dan yapıyorsan
> Firewall için DBeaver da sıradan bir istemcidir, bağlanırken çalıştırdığı kendi sorguları da denetlenir. Öğrenme dönemi açıkken `uygulama` bağlantısını bir kez kapatıp aç ki o sorgular da listeye girsin.

Dönem bitti, listeyi çıkar ve kapıyı kapat:

```plsql oturum=yonetici
BEGIN
  DBMS_SQL_FIREWALL.STOP_CAPTURE('UYGULAMA');
  DBMS_SQL_FIREWALL.GENERATE_ALLOW_LIST('UYGULAMA');
  DBMS_SQL_FIREWALL.ENABLE_ALLOW_LIST(username => 'UYGULAMA',
                                      enforce  => DBMS_SQL_FIREWALL.ENFORCE_SQL,
                                      block    => TRUE);
END;
/
```

```sql oturum=yonetici
SELECT sql_text FROM dba_sql_firewall_allowed_sql WHERE sql_text LIKE 'SELECT%MUSTERI%';
```

Değerler atılıp yerlerine bir işaret konmuş. Yani `musteri_id = 7` de geçer. Ama sorgunun **şekli** değişirse geçmez:

```sql oturum=uygulama:uygulama
SELECT ad, sehir FROM ogren.musteri WHERE musteri_id = 7;
```

```sql oturum=uygulama:uygulama hata ad="Klasik injection denemesi"
SELECT ad, sehir FROM ogren.musteri WHERE musteri_id = 1 OR 1 = 1;
```

> [!is] Önce izle, sonra engelle
> `block => FALSE` ile başla. O zaman sorgular çalışır, listede olmayanlar yalnızca `dba_sql_firewall_violations` view'ına yazılır. Ay sonunda bir kez çalışan raporu öğrenme döneminde görmediysen engelleme açıkken o raporu öldürürsün.

## Şifreleme: disk çalınırsa

Buraya kadarki her şey veritabanının içinden gelen kişiyi durdurur. Veri dosyasını ya da yedeği kopyalayıp götüren kişi hiçbirine takılmaz. **TDE** (Transparent Data Encryption) dosyaları diskte şifreli tutar, sorgular hiç değişmez. Anahtar **keystore** adlı ayrı bir yerdedir. Yedeğini alıp anahtarı yedeklememek, veriyi kendinden de saklamaktır.

Ağ tarafında da istemciyle sunucu arası TLS ile şifrelenir. İkisini de burada çalıştırmıyoruz, çünkü ikisi de sunucu ayarı ve yeniden başlatma ister.

Parolalar için ayrı bir kural var: uygulamanın kullanıcı parolalarını veritabanında **ne düz ne de şifreli** sakla. Uygulama tarafında bu iş için yazılmış yavaş bir hash kullan (Argon2, bcrypt, PBKDF2) ve yalnızca sonucunu sakla.

## Toparlama

Açtığımız `kadikoy`, `uygulama` ve `murat_tez` bağlantılarını DBeaver'da kapat, sonra:

```sql oturum=yonetici kapat=kadikoy,uygulama,murat_tez
BEGIN
  DBMS_SQL_FIREWALL.DISABLE_ALLOW_LIST('UYGULAMA');
  DBMS_SQL_FIREWALL.DROP_ALLOW_LIST('UYGULAMA');
  DBMS_SQL_FIREWALL.DROP_CAPTURE('UYGULAMA');
  DBMS_SQL_FIREWALL.DISABLE;
END;
/

NOAUDIT POLICY hassas_isler;

NOAUDIT POLICY yanlis_giris;

DROP AUDIT POLICY hassas_isler;

DROP AUDIT POLICY yanlis_giris;

DROP DATA GRANT ogren.kurye_isleri;

DROP END USER murat_tez;

DROP DATA ROLE kurye_rolu;

DROP ROLE dogrudan_giris;

DROP USER kadikoy CASCADE;

DROP USER uygulama CASCADE;
```

## Alıştırmalar

```alistirma 55.1 Şikayetler kendi şubesine
soru:
VPD'ye bağlanacak `odev_55_kural(p_sema VARCHAR2, p_nesne VARCHAR2)` fonksiyonunu yaz. `sikayet` tablosu için bir koşul metni döndürecek: kullanıcı yalnızca, çıkış şubesi `odev_55_yetki` tablosunda kendi adına yazılı olan kargoların şikayetlerini görsün. Kullanıcı adı `SYS_CONTEXT('USERENV', 'SESSION_USER')`. Tablolara `ogren.` önekiyle eriş.
ipucu: `sikayet` tablosunda şube yok, `gonderi_id` var. Koşul, izinli şubelerden çıkan kargoların numaralarına bakmalı. Kullanıcı adını metne gömme, `SYS_CONTEXT` çağrısı koşulun içinde kalsın.
ipucu: `gonderi_id IN (SELECT … FROM ogren.gonderi … JOIN ogren.odev_55_yetki … WHERE …)`. İçinde tek tırnak geçen metin için `q'[ … ]'` kullan.
tur: NESNE
nesne: ODEV_55_KURAL
hazirlik:
DROP FUNCTION IF EXISTS odev_55_kural;
DROP TABLE IF EXISTS odev_55_yetki PURGE;
CREATE TABLE odev_55_yetki (kullanici VARCHAR2(128), sube_id NUMBER);
INSERT INTO odev_55_yetki VALUES ('OGREN', 4), ('OGREN', 7), ('BASKASI', 6);
COMMIT;
cozum:
CREATE OR REPLACE FUNCTION odev_55_kural (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN q'[gonderi_id IN (SELECT g.gonderi_id
                           FROM   ogren.gonderi g
                           JOIN   ogren.odev_55_yetki y ON y.sube_id = g.cikis_sube_id
                           WHERE  y.kullanici = SYS_CONTEXT('USERENV', 'SESSION_USER'))]';
END;
/
aciklama:
Fonksiyon kullanıcı adını metnin **içine** yapıştırmıyor, `SYS_CONTEXT` çağrısını koşulun içinde bırakıyor. Böylece herkes için aynı metin döner, Oracle tek bir plan saklar, adın içinde tırnak olsa da sorun çıkmaz.
yanlis: Kullanıcıya bakmamak
CREATE OR REPLACE FUNCTION odev_55_kural (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'gonderi_id IN (SELECT g.gonderi_id FROM ogren.gonderi g JOIN ogren.odev_55_yetki y ON y.sube_id = g.cikis_sube_id)';
END;
/
yanlis: Adı bir kez okuyup metne gömmek
CREATE OR REPLACE FUNCTION odev_55_kural (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'gonderi_id IN (SELECT g.gonderi_id FROM ogren.gonderi g JOIN ogren.odev_55_yetki y ON y.sube_id = g.cikis_sube_id WHERE y.kullanici = ''' || SYS_CONTEXT('USERENV','SESSION_USER') || ''')';
END;
/
yanlis: Varış şubesine bakmak
CREATE OR REPLACE FUNCTION odev_55_kural (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN q'[gonderi_id IN (SELECT g.gonderi_id FROM ogren.gonderi g JOIN ogren.odev_55_yetki y ON y.sube_id = g.varis_sube_id
             WHERE y.kullanici = SYS_CONTEXT('USERENV', 'SESSION_USER'))]';
END;
/
test:
esit('Şikayet sayısı', say('SELECT COUNT(*) FROM sikayet WHERE ' || odev_55_kural('OGREN', 'SIKAYET')), 3);
esit('Başka şube sızmıyor', say('SELECT COUNT(*) FROM (SELECT * FROM sikayet WHERE ' || odev_55_kural('OGREN', 'SIKAYET') || ') s JOIN gonderi g ON g.gonderi_id = s.gonderi_id WHERE g.cikis_sube_id NOT IN (4, 7)'), 0);
dogru('Kullanıcı adı metnin içinde sabit değil', INSTR(UPPER(odev_55_kural('OGREN', 'SIKAYET')), 'SESSION_USER') > 0);
---
INSERT INTO odev_55_yetki VALUES ('OGREN', 6);
esit('Yetki tablosuna Çankaya da eklenince şikayet sayısı', say('SELECT COUNT(*) FROM sikayet WHERE ' || odev_55_kural('OGREN', 'SIKAYET')), say('SELECT COUNT(*) FROM sikayet s JOIN gonderi g ON g.gonderi_id = s.gonderi_id WHERE g.cikis_sube_id IN (4, 6, 7)'));
dogru: EXISTS ile
CREATE OR REPLACE FUNCTION odev_55_kural (p_sema VARCHAR2, p_nesne VARCHAR2) RETURN VARCHAR2 IS
BEGIN
  RETURN 'EXISTS (SELECT 1 FROM ogren.gonderi g JOIN ogren.odev_55_yetki y ON y.sube_id = g.cikis_sube_id
           WHERE g.gonderi_id = sikayet.gonderi_id AND y.kullanici = SYS_CONTEXT(''USERENV'', ''SESSION_USER''))';
END;
/
```

```alistirma 55.2 Parola denemesi yapan kim?
soru:
`odev_55_giris` denetim kaydından alınmış: `zaman`, `kullanici`, `adres`, `kod` (0 başarılı, 1017 yanlış parola). Bir adresten **10 dakika içinde 5 ya da daha fazla** başarısız deneme yapılmışsa o adres şüphelidir. Şüpheli adresleri ve 10 dakikalık pencerede ulaştıkları en yüksek başarısız deneme sayısını (`en_cok`) getir.
ipucu: Önce başarısız denemeleri süz. Her deneme için geriye doğru 10 dakikada kaç deneme olduğunu say, sonra adres başına en büyüğüne bak.
ipucu: [[18]]. bölümdeki kayan pencere: `COUNT(*) OVER (PARTITION BY adres ORDER BY zaman RANGE BETWEEN INTERVAL '10' MINUTE PRECEDING AND CURRENT ROW)`
hazirlik:
DROP TABLE IF EXISTS odev_55_giris PURGE;
CREATE TABLE odev_55_giris (zaman DATE, kullanici VARCHAR2(20), adres VARCHAR2(20), kod NUMBER);
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 3/24 + (LEVEL * 80) / 86400, 'KULLANICI' || MOD(LEVEL, 4), '10.0.0.66', 1017 CONNECT BY LEVEL <= 9;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 8/24 + LEVEL / 24, 'OYA', '10.0.0.12', 1017 CONNECT BY LEVEL <= 6;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 9/24 + (LEVEL * 60) / 86400, 'HAKAN', '10.0.0.15', CASE WHEN LEVEL <= 4 THEN 1017 ELSE 0 END CONNECT BY LEVEL <= 12;
INSERT INTO odev_55_giris
SELECT DATE '2026-03-26' + 23/24 + 57/1440 + (LEVEL * 60) / 86400, 'SYSTEM', '10.0.0.70', 1017 CONNECT BY LEVEL <= 5;
COMMIT;
cozum:
SELECT adres, MAX(pencerede) AS en_cok
FROM   (SELECT adres,
               COUNT(*) OVER (PARTITION BY adres ORDER BY zaman
                              RANGE BETWEEN INTERVAL '10' MINUTE PRECEDING AND CURRENT ROW) AS pencerede
        FROM   odev_55_giris
        WHERE  kod = 1017)
GROUP  BY adres
HAVING MAX(pencerede) >= 5;
aciklama:
`10.0.0.12` gün boyunca altı kez yanılmış, bu unutkan bir insandır. `10.0.0.70` ise gece yarısını ortalayan beş dakikada beş kez denemiş. Saate göre gruplasaydın denemeleri iki ayrı saate bölünür, gözünden kaçardı.
ek:
INSERT INTO odev_55_giris VALUES (DATE '2026-03-26' + 9/24 + 9/1440, 'HAKAN', '10.0.0.15', 1017);
INSERT INTO odev_55_giris SELECT DATE '2026-03-27' + 12/24 + LEVEL * 3 / 1440, 'NIL', '10.0.0.90', 1017 FROM dual CONNECT BY LEVEL <= 12;
yanlis: Günün toplamına bakmak
SELECT adres, COUNT(*) AS en_cok FROM odev_55_giris WHERE kod = 1017 GROUP BY adres HAVING COUNT(*) >= 5;
yanlis: Saat başlarına bölmek
SELECT adres, MAX(n) AS en_cok FROM (SELECT adres, TRUNC(zaman, 'HH24') s, COUNT(*) n FROM odev_55_giris WHERE kod = 1017 GROUP BY adres, TRUNC(zaman, 'HH24')) GROUP BY adres HAVING MAX(n) >= 5;
yanlis: Başarılı girişleri de saymak
SELECT adres, MAX(p) AS en_cok FROM (SELECT adres, COUNT(*) OVER (PARTITION BY adres ORDER BY zaman RANGE BETWEEN INTERVAL '10' MINUTE PRECEDING AND CURRENT ROW) p FROM odev_55_giris) GROUP BY adres HAVING MAX(p) >= 5;
dogru: Her denemeyi kendi penceresiyle eşleştirmek
SELECT adres, MAX(n) AS en_cok
FROM   (SELECT a.adres, a.zaman, COUNT(*) AS n
        FROM   (SELECT DISTINCT adres, zaman FROM odev_55_giris WHERE kod = 1017) a
        JOIN   odev_55_giris b ON b.adres = a.adres AND b.kod = 1017
               AND b.zaman BETWEEN a.zaman - INTERVAL '10' MINUTE AND a.zaman
        GROUP  BY a.adres, a.zaman)
GROUP  BY adres
HAVING MAX(n) >= 5;
```

```alistirma 55.3 Aynı kişi, her yerde aynı takma ad
soru:
`odev_55_hasta` (`tc`, `ad`) ve `odev_55_randevu` (`tc`, `gun`) test ortamına gidecek. İki tablodaki `tc` değerlerini `K0001`, `K0002` … biçiminde takma adlarla değiştir. Sıra, `odev_55_hasta` tablosunda `ad` sırasına göre verilsin ve aynı kişi iki tabloda aynı takma adı alsın. Adı aynı olan iki ayrı kişi ayrı takma ad almalı, hangisinin önce geldiği fark etmez. `ad` sütununu da takma adla doldur. Bittiğinde `COMMIT` et.
ipucu: Eski ve yeni değeri yan yana tutan bir eşleme tablosu kur, iki tabloyu da ondan güncelle. Sonra eşlemeyi **sil**: ortada kalırsa maskeleme boşa gider.
ipucu: Takma ad: `'K' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY ad), 'FM0000')`. `MERGE`'te `ON` koşulundaki sütunu güncelleyemezsin, alt sorgulu `UPDATE` kullan.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS odev_55_hasta PURGE;
DROP TABLE IF EXISTS odev_55_randevu PURGE;
DROP TABLE IF EXISTS odev_55_esleme PURGE;
CREATE TABLE odev_55_hasta (tc VARCHAR2(20), ad VARCHAR2(40));
CREATE TABLE odev_55_randevu (tc VARCHAR2(20), gun DATE);
INSERT INTO odev_55_hasta VALUES ('T-120', 'Zuhal'), ('T-900', 'Adem'), ('T-455', 'Mine'), ('T-310', 'Mine');
INSERT INTO odev_55_randevu VALUES ('T-120', DATE '2026-03-02'), ('T-900', DATE '2026-03-03'), ('T-120', DATE '2026-03-09'), ('T-455', DATE '2026-03-10'), ('T-310', DATE '2026-03-11');
COMMIT;
cozum:
CREATE TABLE odev_55_esleme AS
SELECT tc AS eski, 'K' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY ad), 'FM0000') AS yeni
FROM   odev_55_hasta;
UPDATE odev_55_randevu r SET tc = (SELECT e.yeni FROM odev_55_esleme e WHERE e.eski = r.tc);
UPDATE odev_55_hasta h SET (tc, ad) = (SELECT e.yeni, e.yeni FROM odev_55_esleme e WHERE e.eski = h.tc);
COMMIT;
DROP TABLE odev_55_esleme PURGE;
yanlis: Her tabloyu kendi içinde numaralamak
UPDATE odev_55_hasta h SET (tc, ad) = (SELECT y, y FROM (SELECT tc, 'K' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY ad), 'FM0000') y FROM odev_55_hasta) e WHERE e.tc = h.tc);
UPDATE odev_55_randevu r SET tc = (SELECT 'K' || TO_CHAR(n, 'FM0000') FROM (SELECT DISTINCT tc, DENSE_RANK() OVER (ORDER BY tc) n FROM odev_55_randevu) e WHERE e.tc = r.tc);
COMMIT;
yanlis: Eşlemeyi ortada bırakmak
CREATE TABLE odev_55_esleme AS
SELECT tc AS eski, 'K' || TO_CHAR(ROW_NUMBER() OVER (ORDER BY ad), 'FM0000') AS yeni FROM odev_55_hasta;
UPDATE odev_55_randevu r SET tc = (SELECT e.yeni FROM odev_55_esleme e WHERE e.eski = r.tc);
UPDATE odev_55_hasta h SET (tc, ad) = (SELECT e.yeni, e.yeni FROM odev_55_esleme e WHERE e.eski = h.tc);
COMMIT;
yanlis: Adı aynı olan iki kişiyi tek kişi saymak
CREATE TABLE odev_55_esleme AS
SELECT tc AS eski, 'K' || TO_CHAR(DENSE_RANK() OVER (ORDER BY ad), 'FM0000') AS yeni FROM odev_55_hasta;
UPDATE odev_55_randevu r SET tc = (SELECT e.yeni FROM odev_55_esleme e WHERE e.eski = r.tc);
UPDATE odev_55_hasta h SET (tc, ad) = (SELECT e.yeni, e.yeni FROM odev_55_esleme e WHERE e.eski = h.tc);
COMMIT;
DROP TABLE odev_55_esleme PURGE;
test:
esit('Takma adlar', say(q'[SELECT COUNT(DISTINCT tc) FROM odev_55_hasta WHERE tc IN ('K0001', 'K0002', 'K0003', 'K0004')]'), 4);
esit('Gerçek ad kalmadı', say(q'[SELECT COUNT(*) FROM odev_55_hasta WHERE ad = tc]'), 4);
esit('Zuhal iki randevuda da aynı kişi', say(q'[SELECT COUNT(*) FROM odev_55_randevu WHERE tc = 'K0004']'), 2);
esit('Zuhal''in randevu günleri', say(q'[SELECT COUNT(*) FROM odev_55_randevu WHERE tc = 'K0004' AND gun IN (DATE '2026-03-02', DATE '2026-03-09')]'), 2);
esit('Adem''in randevusu', say(q'[SELECT COUNT(*) FROM odev_55_randevu WHERE tc = 'K0001' AND gun = DATE '2026-03-03']'), 1);
esit('Randevular yerinde', say('SELECT COUNT(*) FROM odev_55_randevu r JOIN odev_55_hasta h ON h.tc = r.tc'), 5);
esit('Eşleme tablosu', say(q'[SELECT COUNT(*) FROM user_tables WHERE table_name = 'ODEV_55_ESLEME']'), 0);
dogru: PL/SQL döngüsüyle, eşleme tablosu olmadan
DECLARE
  n PLS_INTEGER := 0;
BEGIN
  FOR h IN (SELECT tc FROM odev_55_hasta ORDER BY ad, tc) LOOP
    n := n + 1;
    UPDATE odev_55_randevu SET tc = 'K' || TO_CHAR(n, 'FM0000') WHERE tc = h.tc;
    UPDATE odev_55_hasta SET tc = 'K' || TO_CHAR(n, 'FM0000'), ad = 'K' || TO_CHAR(n, 'FM0000') WHERE tc = h.tc;
  END LOOP;
  COMMIT;
END;
/
```
