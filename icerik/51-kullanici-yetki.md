---
no: 51
ad: Kullanıcı, yetki, rol ve profil
kisim: 7
ozet: Çağrı merkezine yalnızca görmesi gerekeni gösteren bir kullanıcı açmak ve "tablo yok" hatasının neden bazen yalan söylediğini anlamak.
---
Leylek Kargo'nun çağrı merkezi dışarıdan bir programla kargo sorgulayacak. O program veritabanına bağlanacak ama maaşları, müşteri telefonlarını görmeyecek, hiçbir şeyi değiştiremeyecek. Bu bölümde o kullanıcıyı açıp adım adım tam gereken kadar yetki veriyoruz.

## Kullanıcı bir kapı, yetki anahtar

Oracle'da her kullanıcının kendi **şeması** vardır: oluşturduğu nesnelerin durduğu yer, adı da kullanıcının adıyla aynıdır. Yeni kullanıcıyı yönetici açar:

```sql oturum=yonetici
DROP USER IF EXISTS cagri CASCADE;

DROP ROLE IF EXISTS cagri_rolu;

CREATE USER cagri IDENTIFIED BY "Leylek_2026"
  DEFAULT TABLESPACE users
  QUOTA 0 ON users;
```

Kapı var ama anahtar yok. Komut satırından bağlanmayı dene (oraya nasıl girildiği [[50]]. bölümde):

```komut hata atla="^\s*$|Help:|SP2"
echo "SELECT USER FROM dual;" | sqlplus -L -s cagri/Leylek_2026@//localhost/FREEPDB1
```

İki tür yetki vardır:

- **Sistem yetkisi:** bir işi yapabilmek. `CREATE SESSION` (bağlanmak), `CREATE TABLE`, `CREATE USER`...
- **Nesne yetkisi:** belli bir nesneye dokunabilmek. `SELECT ON gonderi`, `EXECUTE ON paket`...

```sql oturum=yonetici
GRANT CREATE SESSION TO cagri;
```

```sql oturum=cagri:Leylek_2026 hata ad="Çağrı merkezi ilk sorgusunu yapıyor"
SELECT COUNT(*) FROM ogren.gonderi;
```

> [!is] "Table or view does not exist" bazen "göremezsin" demektir
> Tablo orada duruyor, yalnızca `CAGRI`'nin yetkisi yok. Oracle varlığını bile söylemez, çünkü bu da bir bilgi olurdu. İş yerinde bu hatayı alınca sırayla üç şeye bak: adı doğru mu, önüne şema adı gerekiyor mu, yetkin var mı?

## Tabloyu değil, pencereyi ver

`GRANT SELECT ON gonderi` yazmak kolay ama o zaman ücretler ve alıcı adları da görünür. Daha iyisi: gereken sütunları bir view'a koy, yalnızca ona yetki ver.

```cizim Çağrı merkezi neyi görüyor?
boyut: 900 230
kutu: cagri 20 80 180 k1 | CAGRI | çağrı merkezi
kutu: rol 260 80 180 k2 | CAGRI_ROLU | yetki torbası
kutu: view 500 80 190 k3 | TAKIP_EKRANI | 4 sütun
kutu: tablo 750 80 130 bos | GONDERI | 15 sütun
ok: cagri rol
ok: rol view | READ
ok: view tablo
yazi: 20 200 | CAGRI'den GONDERI'ye giden doğrudan bir ok yok.
```

Yetkileri tek tek kullanıcıya değil bir **role** veririz. Yarın ikinci bir program gelirse rolü ona da vermek yeter. Bunların hepsini tablonun sahibi `ogren` yapabilir:

```sql
CREATE ROLE cagri_rolu;

CREATE OR REPLACE VIEW takip_ekrani AS
SELECT takip_no, durum, soz_tarihi, teslim_tarihi
FROM   gonderi;

GRANT READ ON takip_ekrani TO cagri_rolu;

GRANT cagri_rolu TO cagri;
```

Rol, bir sonraki girişte devreye girer. Açık bağlantıda beklemeden açmak için:

```sql oturum=cagri:Leylek_2026
SET ROLE cagri_rolu;

SELECT * FROM ogren.takip_ekrani WHERE takip_no = 'LK2600418';
```

`READ` ile `SELECT` arasında küçük ama önemli bir fark var. `SELECT` yetkisi olan `FOR UPDATE` ile satırları kilitleyebilir, `READ` yetkisi olan kilitleyemez:

```sql oturum=cagri:Leylek_2026 hata
SELECT takip_no FROM ogren.takip_ekrani WHERE takip_no = 'LK2600418' FOR UPDATE;
```

Türkçe mesajda kelimeler yer değiştirmiş, bu Oracle'ın çeviri hatası. Demek istediği: `OGREN.TAKIP_EKRANI` üzerinde `SELECT` yetkisi eksik.

Her seferinde `ogren.` yazmamak için çağrı merkezinin şemasına bir **synonym**, yani takma ad konur. Programdaki sorgular böylece sade kalır:

```sql oturum=yonetici
CREATE OR REPLACE SYNONYM cagri.takip_ekrani FOR ogren.takip_ekrani;
```

```sql oturum=cagri:Leylek_2026
SELECT durum, COUNT(*) AS adet FROM takip_ekrani GROUP BY durum ORDER BY adet DESC;
```

## Rolün geçmediği yer

Sorgu çalışıyor. Aynı sorguyu bir procedure'e koyalım:

```sql oturum=yonetici
GRANT CREATE PROCEDURE TO cagri;
```

```plsql oturum=cagri:Leylek_2026 hata
CREATE OR REPLACE FUNCTION yoldaki_kargo RETURN NUMBER IS
  v_sayi NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_sayi FROM ogren.takip_ekrani WHERE durum = 'YOLDA';
  RETURN v_sayi;
END;
/
```

```tahmin
Aynı kullanıcı, aynı view. Sorgu editörde çalışıyor, function içinde neden "yok" diyor?
- Function içinde view kullanılamaz.
* Yetki rolden geliyor. Derlenen kod rollere bakmaz.
- `CREATE PROCEDURE` yetkisi eksik.
> Rol açılıp kapanabilir, derlenmiş kod ise hep aynı davranmak zorunda. Bu yüzden Oracle derlerken yalnızca **doğrudan** verilmiş yetkilere bakar. İki çare var: yetkiyi kullanıcıya doğrudan vermek ya da kodu `AUTHID CURRENT_USER` ile, çalıştıranın yetkisiyle yazmak ([[44]]. bölüm).
```

```sql
GRANT READ ON takip_ekrani TO cagri;
```

```plsql oturum=cagri:Leylek_2026
CREATE OR REPLACE FUNCTION yoldaki_kargo RETURN NUMBER IS
  v_sayi NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_sayi FROM ogren.takip_ekrani WHERE durum = 'YOLDA';
  RETURN v_sayi;
END;
/

SELECT yoldaki_kargo FROM dual;
```

## Geri almak

`REVOKE` verilen yetkiyi alır. Yetkiyi başkasına dağıtma izni de verdiysen iki tür farklı davranır:

| Nasıl verildi? | Ne sağlar? | Geri alınca |
|---|---|---|
| Nesne yetkisi `WITH GRANT OPTION` | Alan kişi başkasına verebilir | Onun dağıttıkları **da** gider |
| Sistem yetkisi `WITH ADMIN OPTION` | Alan kişi başkasına verebilir | Onun dağıttıkları **kalır** |

> [!dikkat] PUBLIC herkestir
> `GRANT ... TO PUBLIC` şimdiki ve gelecekteki bütün kullanıcılara verir. "Şimdilik böyle dursun" diye verilir, yıllarca unutulur. Verilenleri `user_tab_privs_made` içinde `grantee = 'PUBLIC'` ile ara.

## Bütün şemayı bir satırda

Raporcu bir kullanıcı şemadaki her tabloyu okumalıysa eskiden tablo tablo `GRANT` yazılır, yeni tablo eklenince unutulurdu. {23ai+} ile şema düzeyinde yetki var:

```sql
GRANT SELECT ANY TABLE ON SCHEMA ogren TO cagri_rolu;

REVOKE SELECT ANY TABLE ON SCHEMA ogren FROM cagri_rolu;
```

`ON SCHEMA` kısmına dikkat et. O olmadan `SELECT ANY TABLE`, veritabanındaki **bütün** kullanıcıların tablolarını okuma yetkisidir.

Bir de hazır roller var. Uygulama kullanıcısına neyin yakıştığı:

| Rol | Kime? |
|---|---|
| `CONNECT` | Yalnızca bağlanır |
| `RESOURCE` | Eski geliştirici rolü, bazı yetkileri eksiktir |
| `DB_DEVELOPER_ROLE` {23ai+} | Geliştiriciler. Senin `ogren` kullanıcın da bunu kullanıyor |
| `DBA` | Yalnızca yöneticiler. Bir programın bağlantı cümlesinde görürsen sorun var demektir |

## Profil: parola ve oturum kuralları

**Profil**, kullanıcının kaç yanlış parolada kilitleneceğini, parolanın kaç günde eskiyeceğini, kaç oturum açabileceğini belirler.

```sql oturum=yonetici
CREATE PROFILE cagri_profili LIMIT
  FAILED_LOGIN_ATTEMPTS  3
  PASSWORD_LOCK_TIME     1/24
  PASSWORD_LIFE_TIME     180
  PASSWORD_ROLLOVER_TIME 1
  SESSIONS_PER_USER      20;

ALTER USER cagri PROFILE cagri_profili;
```

Üç kez yanlış, dördüncüde doğru parola:

```komut atla="^\s*$|Help:|SP2"
for parola in yanlis1 yanlis2 yanlis3 Leylek_2026; do
  echo "exit" | sqlplus -L -s cagri/$parola@//localhost/FREEPDB1 | grep ORA-
done
```

Doğru parola da artık işe yaramıyor, hesap bir saat kilitli. Yönetici beklemeden açar:

```sql oturum=yonetici
SELECT username, account_status, profile FROM dba_users WHERE username = 'CAGRI';

ALTER USER cagri ACCOUNT UNLOCK;
```

> [!is] Gece üçte duran program
> `ORA-28001` (parolanın süresi doldu) ve `ORA-28000` (hesap kilitli) canlı programları durduran klasik iki hatadır. Uygulama hesabının parolası değişirken eski parola hemen ölmesin diye `PASSWORD_ROLLOVER_TIME` {19c+} kullanılır: verdiğin süre boyunca eski parola da yeni parola da geçer, sunucular sırayla güncellenir.

Bir de geçici fren var: `ALTER USER cagri READ ONLY` {23ai+} yazınca kullanıcı bağlanır, okur ama hiçbir yetkisiyle hiçbir şeyi değiştiremez.

## Kim neyi yapabiliyor?

```sql ad="Benim şu anki sistem yetkilerim" satir=5
SELECT privilege FROM session_privs ORDER BY privilege;
```

```sql ad="Benim nesnelerimde kime ne verilmiş?"
SELECT grantee, table_name, privilege, grantable
FROM   user_tab_privs_made
WHERE  table_name = 'TAKIP_EKRANI'
ORDER  BY grantee, privilege;
```

| Soru | Görünüm |
|---|---|
| Bana hangi roller verilmiş? | `USER_ROLE_PRIVS` |
| Bir rolün içinde ne var? | `ROLE_TAB_PRIVS`, `ROLE_SYS_PRIVS`, `ROLE_ROLE_PRIVS` |
| Bütün veritabanında kim kime ne vermiş? | `DBA_TAB_PRIVS`, `DBA_SYS_PRIVS`, `DBA_ROLE_PRIVS` |
| Verilmiş ama hiç kullanılmayan yetkiler? | `DBMS_PRIVILEGE_CAPTURE` ile bir süre kaydet, sonra raporuna bak |

## Açık bağlantıyı düşürmek

Bağlı bir kullanıcı silinemez, `ORA-01940` alırsın. Önce oturumlarını kapat. Aynı yöntem, satırı kilitleyip öğle yemeğine çıkan birinin oturumu için de geçerli:

```plsql oturum=yonetici
BEGIN
  FOR s IN (SELECT sid, serial# FROM v$session WHERE username = 'CAGRI') LOOP
    EXECUTE IMMEDIATE 'ALTER SYSTEM KILL SESSION ''' || s.sid || ',' || s.serial# || ''' IMMEDIATE';
    DBMS_OUTPUT.PUT_LINE('Bir oturum kapatıldı');
  END LOOP;
END;
/
```

```sql oturum=yonetici
DROP USER cagri CASCADE;

DROP PROFILE cagri_profili;
```

```sql
DROP ROLE cagri_rolu;

DROP VIEW takip_ekrani;
```

## Alıştırmalar

```alistirma 51.1 Gişe rolü
soru:
`odev_51_gise` adında bir rol aç. Gişe görevlisi `gonderi` tablosunu okuyabilsin (kilitlemeden), yeni kayıt ekleyebilsin ve yalnızca `durum` sütununu güncelleyebilsin. Silemesin.
ipucu: Okuma ve ekleme tablonun bütününe, güncelleme tek bir sütuna verilir. Kilitlemeden okumak için `SELECT` değil `READ`.
ipucu: `GRANT READ, INSERT ON gonderi TO …` ve `GRANT UPDATE (durum) ON gonderi TO …`
tur: NESNE
nesne: gonderi
hazirlik:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'ODEV_51_GISE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/
cozum:
CREATE ROLE odev_51_gise;
GRANT READ, INSERT ON gonderi TO odev_51_gise;
GRANT UPDATE (durum) ON gonderi TO odev_51_gise;
yanlis: Bütün sütunlara UPDATE
CREATE ROLE odev_51_gise;
GRANT READ, INSERT, UPDATE ON gonderi TO odev_51_gise;
yanlis: SELECT kilitlemeye de izin verir
CREATE ROLE odev_51_gise;
GRANT SELECT, INSERT ON gonderi TO odev_51_gise;
GRANT UPDATE (durum) ON gonderi TO odev_51_gise;
test:
esit('Tabloya verilen yetkiler', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'ODEV_51_GISE' AND table_name = 'GONDERI' AND privilege IN ('READ', 'INSERT')]'), 2);
esit('Fazladan yetki', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'ODEV_51_GISE' AND privilege NOT IN ('READ', 'INSERT')]'), 0);
esit('Güncellenebilen sütun', say(q'[SELECT COUNT(*) FROM user_col_privs_made WHERE grantee = 'ODEV_51_GISE' AND privilege = 'UPDATE']'), 1);
esit('O sütun durum mu', say(q'[SELECT COUNT(*) FROM user_col_privs_made WHERE grantee = 'ODEV_51_GISE' AND privilege = 'UPDATE' AND column_name = 'DURUM']'), 1);
```

```alistirma 51.2 Telefonu göstermeden rehber
soru:
Kuryeler müşteriyi arayabilmeli ama numaranın tamamını görmemeli. `odev_51_rehber` view'ı `musteri_id`, `ad`, `sehir` ve `telefon` versin; telefonun yalnızca son 2 hanesi görünsün, önündeki her karakter `*` olsun. Telefonu olmayanlarda `NULL` kalsın. View'a `READ` yetkisini `odev_51_kurye` rolüne ver. `musteri` tablosuna kimse yetki almasın.
ipucu: View telefonun kendisini değil, maskelenmiş halini versin. Yıldızların sayısı telefonun uzunluğuna bağlı.
ipucu: `LPAD(SUBSTR(telefon, -2), LENGTH(telefon), '*')`
tur: NESNE
nesne: odev_51_rehber
hazirlik:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'ODEV_51_KURYE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/
DROP VIEW IF EXISTS odev_51_rehber;
cozum:
CREATE ROLE odev_51_kurye;
CREATE OR REPLACE VIEW odev_51_rehber AS
SELECT musteri_id, ad, sehir,
       LPAD(SUBSTR(telefon, -2), LENGTH(telefon), '*') AS telefon
FROM   musteri;
GRANT READ ON odev_51_rehber TO odev_51_kurye;
yanlis: Numarayı kısaltmak
CREATE ROLE odev_51_kurye;
CREATE OR REPLACE VIEW odev_51_rehber AS
SELECT musteri_id, ad, sehir, '**' || SUBSTR(telefon, -2) AS telefon FROM musteri;
GRANT READ ON odev_51_rehber TO odev_51_kurye;
yanlis: View'ın altındaki tabloya da yetki vermek
CREATE ROLE odev_51_kurye;
CREATE OR REPLACE VIEW odev_51_rehber AS
SELECT musteri_id, ad, sehir, LPAD(SUBSTR(telefon, -2), LENGTH(telefon), '*') AS telefon FROM musteri;
GRANT READ ON odev_51_rehber TO odev_51_kurye;
GRANT SELECT ON musteri TO odev_51_kurye;
test:
esit('Müşteri sayısı', say('SELECT COUNT(*) FROM odev_51_rehber'), say('SELECT COUNT(*) FROM musteri'));
esit('Doğru maskelenen telefon', say(q'[SELECT COUNT(*) FROM odev_51_rehber r JOIN musteri m ON m.musteri_id = r.musteri_id WHERE LENGTH(r.telefon) = LENGTH(m.telefon) AND SUBSTR(r.telefon, -2) = SUBSTR(m.telefon, -2) AND LTRIM(SUBSTR(r.telefon, 1, LENGTH(r.telefon) - 2), '*') IS NULL]'), say('SELECT COUNT(telefon) FROM musteri'));
esit('Adı ve şehri doğru olan', say('SELECT COUNT(*) FROM odev_51_rehber r JOIN musteri m ON m.musteri_id = r.musteri_id AND m.ad = r.ad AND NVL(m.sehir, CHR(45)) = NVL(r.sehir, CHR(45))'), say('SELECT COUNT(*) FROM musteri'));
esit('Telefonu boş olan', say('SELECT COUNT(*) FROM odev_51_rehber WHERE telefon IS NULL'), say('SELECT COUNT(*) FROM musteri WHERE telefon IS NULL'));
esit('Rolün view yetkisi', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'ODEV_51_KURYE' AND table_name = 'ODEV_51_REHBER' AND privilege = 'READ']'), 1);
esit('musteri tablosunda yetki', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'ODEV_51_KURYE' AND table_name = 'MUSTERI']'), 0);
dogru: Düzenli ifadeyle
CREATE ROLE odev_51_kurye;
CREATE OR REPLACE VIEW odev_51_rehber AS
SELECT musteri_id, ad, sehir,
       REGEXP_REPLACE(SUBSTR(telefon, 1, LENGTH(telefon) - 2), '.', '*') || SUBSTR(telefon, -2) AS telefon
FROM   musteri;
GRANT READ ON odev_51_rehber TO odev_51_kurye;
```

```alistirma 51.3 İç içe roller
soru:
Roller başka rollerin içinde olabilir. `odev_51_verilen (alan, rol)` kime hangi rolün verildiğini, `odev_51_icerik (rol, yetki)` rolün içindeki yetkileri tutuyor. `BURAK` kullanıcısının dolaylı yollar dahil bütün yetkilerini bul. Sütunlar: `yetki`, `yol` (roller `>` ile birleşik, örneğin `SUBE_MUDURU>GISE`). Aynı yetki iki yoldan geliyorsa iki satır olsun. `yetki`, sonra `yol` sırasında.
ipucu: Burak'tan başla, her rolün içindeki rollere doğru ağacı aşağı in. Yolu inerken biriktir, yetkileri en sonda bağla.
ipucu: `START WITH alan = 'BURAK' CONNECT BY PRIOR rol = alan`. `SYS_CONNECT_BY_PATH(rol, '>')` başa da `>` koyar, `LTRIM` ile alırsın.
sirali: evet
hazirlik:
DROP TABLE IF EXISTS odev_51_verilen PURGE;
DROP TABLE IF EXISTS odev_51_icerik PURGE;
CREATE TABLE odev_51_verilen (alan VARCHAR2(20), rol VARCHAR2(20));
CREATE TABLE odev_51_icerik (rol VARCHAR2(20), yetki VARCHAR2(40));
INSERT INTO odev_51_verilen VALUES
  ('BURAK', 'SUBE_MUDURU'), ('SUBE_MUDURU', 'GISE'), ('SUBE_MUDURU', 'RAPOR'), ('GISE', 'TEMEL'),
  ('RAPOR', 'TEMEL'), ('SELIN', 'YONETIM'), ('YONETIM', 'SUBE_MUDURU');
INSERT INTO odev_51_icerik VALUES
  ('TEMEL', 'CREATE SESSION'), ('GISE', 'INSERT ON GONDERI'), ('RAPOR', 'READ ON GONDERI'),
  ('SUBE_MUDURU', 'UPDATE ON CALISAN'), ('YONETIM', 'DELETE ON GONDERI');
COMMIT;
cozum:
SELECT i.yetki, v.yol
FROM  (SELECT rol, LTRIM(SYS_CONNECT_BY_PATH(rol, '>'), '>') AS yol
       FROM   odev_51_verilen
       START  WITH alan = 'BURAK'
       CONNECT BY PRIOR rol = alan) v
JOIN   odev_51_icerik i ON i.rol = v.rol
ORDER  BY i.yetki, v.yol;
aciklama:
`CREATE SESSION` iki yoldan geliyor. Birini geri almak yetmez, Burak bağlanmaya devam eder. "Yetkiyi aldım ama hâlâ görüyor" şikâyetinin sebebi çoğunlukla budur.
ek:
INSERT INTO odev_51_verilen VALUES ('BURAK', 'BOS_ROL');
INSERT INTO odev_51_verilen VALUES ('BOS_ROL', 'YONETIM_EKI');
INSERT INTO odev_51_icerik VALUES ('YONETIM_EKI', 'READ ON GONDERI');
yanlis: Yalnızca ilk basamak
SELECT i.yetki, v.rol AS yol FROM odev_51_verilen v JOIN odev_51_icerik i ON i.rol = v.rol WHERE v.alan = 'BURAK' ORDER BY i.yetki, yol;
yanlis: İki yoldan geleni teke indirmek
SELECT i.yetki, MIN(v.yol) AS yol
FROM  (SELECT rol, LTRIM(SYS_CONNECT_BY_PATH(rol, '>'), '>') AS yol
       FROM odev_51_verilen START WITH alan = 'BURAK' CONNECT BY PRIOR rol = alan) v
JOIN odev_51_icerik i ON i.rol = v.rol GROUP BY i.yetki ORDER BY i.yetki, yol;
dogru: WITH ile
WITH agac (rol, yol) AS (
  SELECT rol, CAST(rol AS VARCHAR2(400)) FROM odev_51_verilen WHERE alan = 'BURAK'
  UNION ALL
  SELECT v.rol, a.yol || '>' || v.rol FROM agac a JOIN odev_51_verilen v ON v.alan = a.rol
)
SELECT i.yetki, a.yol FROM agac a JOIN odev_51_icerik i ON i.rol = a.rol ORDER BY i.yetki, a.yol;
```
