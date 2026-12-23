---
no: 26
ad: Transaction, kilit ve geçmişe bakmak
kisim: 4
ozet: COMMIT ve ROLLBACK, iki kişinin aynı satıra dokunması, yanlış silineni geri getirmek.
---
Bir havale düşün: bir hesaptan para çıkar, ötekine girer. İki ayrı `UPDATE`. Birincisi çalışıp ikincisi patlarsa para kaybolur. **Transaction**, "bunların ya hepsi olsun ya hiçbiri" demektir.

Oracle'da transaction'ı açmak için komut yazmazsın. İlk `INSERT`, `UPDATE`, `DELETE` ya da `MERGE` ile kendiliğinden başlar ve şunlardan biriyle biter:

- `COMMIT`: hepsi kalıcı olur, herkes görür.
- `ROLLBACK`: hepsi geri alınır.
- `CREATE`, `ALTER`, `DROP`, `TRUNCATE` gibi bir komut: önce **kendiliğinden `COMMIT`** yapar.

> [!bilgi] DBeaver'da nerede?
> Araç çubuğunda **Auto-commit** ve **Manual commit** düğmeleri var. Bu bölüm için **Manual commit** seç, yanındaki **Commit** ve **Rollback** düğmeleri aynı adlı komutları çalıştırır. İkinci oturumu denemek için aynı veritabanına ikinci bir bağlantı kaydı açman gerekir.

## İki kişi aynı anda bakarsa

Sen değiştirdin ama `COMMIT` etmedin. Başkası ne görür? Aşağıdaki sorgular iki ayrı oturumda çalıştı:

```sql ad="Sen"
UPDATE tarife
SET    fiyat = 999
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql ad="Sen"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

```sql oturum=2 ad="Aynı anda iş arkadaşın"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0;
```

İş arkadaşın **eski** fiyatı görür. Beklemez, yarım kalmış değişikliğini de görmez. Oracle'ın temel sözü budur: **okuyan yazanı, yazan okuyanı beklemez.** Bunu, değişmeden önceki hali "undo" denen yerde saklayarak yapar.

> [!is] "Bende var, uygulamada yok"
> DBeaver'da `INSERT` yaptın, `SELECT` ile görüyorsun ama uygulama görmüyor. Neredeyse her zaman sebep aynıdır: `COMMIT` etmemişsindir.

## Aynı satıra iki kişi yazarsa

Okumak beklemez ama **aynı satırı değiştirmek** bekler. Sen `COMMIT` ya da `ROLLBACK` diyene kadar o satır kilitlidir:

```sql oturum=2 hata ad="İş arkadaşın aynı satırı istiyor"
SELECT fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 0
FOR UPDATE NOWAIT;
```

`FOR UPDATE` "bu satırı değiştireceğim, bana kilitle" demek. `NOWAIT` "kilitliyse bekletme, hata ver". `NOWAIT` yazmasaydı iş arkadaşının ekranı sen bitirene kadar donardı. İki seçenek daha var: `WAIT 5` en çok beş saniye bekler, `SKIP LOCKED` kilitli satırları atlayıp kalanları verir.

Kilit yalnızca o satırdadır. Aynı tablonun başka satırına dokunmak serbest:

```sql oturum=2 ad="Başka satır"
SELECT hizmet, desi_alt, fiyat
FROM   tarife
WHERE  hizmet = 'STANDART' AND desi_alt = 6
FOR UPDATE NOWAIT;
```

```sql oturum=2 ad="İş arkadaşın"
ROLLBACK;
```

```sql ad="Sen"
ROLLBACK;
```

| Durum | Ne olur? |
|---|---|
| Ben değiştirdim, sen okuyorsun | Eski hali görürsün, beklemezsin |
| Ben değiştirdim, sen aynı satırı değiştiriyorsun | Ben bitirene kadar beklersin |
| Ben A'yı tutup B'yi, sen B'yi tutup A'yı bekliyorsun | **Deadlock.** Oracle fark eder, birimizin komutuna `ORA-00060` verir |

## Yarı yoldan dönmek: SAVEPOINT

```sql
UPDATE tarife SET fiyat = fiyat + 10 WHERE hizmet = 'STANDART';

SAVEPOINT zam_yapildi;

DELETE FROM tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TO zam_yapildi;

SELECT hizmet, COUNT(*) AS satir, MIN(fiyat) AS en_ucuz
FROM   tarife
GROUP  BY hizmet
ORDER  BY hizmet;
```

Silme geri alındı, zam duruyor. Transaction hâlâ açık, sonunda yine `COMMIT` ya da `ROLLBACK` demen gerekir.

```sql
ROLLBACK;
```

## Geçmişe bakmak: flashback query

Undo'da eski haller durduğu için Oracle'a "tablo on dakika önce nasıldı?" diye sorabilirsin. Önce bir kaza yapalım. Tabloyu kuruyoruz, araya biraz zaman girsin diye yirmi saniye bekliyoruz, sonra yanlış satırları siliyoruz:

```sql
CREATE TABLE tarife_kopya AS
SELECT * FROM tarife;
```

```plsql
BEGIN
  DBMS_SESSION.SLEEP(20);
END;
```

```sql
DELETE FROM tarife_kopya
WHERE  hizmet = 'STANDART';

COMMIT;
```

`COMMIT` edildi, `ROLLBACK` artık işe yaramaz. Ama birkaç saniye öncesine bakabiliriz:

```sql
SELECT hizmet, desi_alt, desi_ust, fiyat
FROM   tarife_kopya AS OF TIMESTAMP SYSTIMESTAMP - INTERVAL '10' SECOND
WHERE  hizmet = 'STANDART'
ORDER  BY desi_alt;
```

Silinenler orada. Geri koymak bir `INSERT` işi:

```sql
INSERT INTO tarife_kopya
SELECT *
FROM   tarife_kopya AS OF TIMESTAMP SYSTIMESTAMP - INTERVAL '10' SECOND
WHERE  hizmet = 'STANDART';

COMMIT;
```

> [!dikkat] Sonsuza kadar değil
> Eski haller sınırlı bir süre durur, veritabanının ayarına ve yoğunluğuna göre dakikalar ya da saatler. Geç kalırsan `ORA-01555: snapshot too old` alırsın. İş yerinde yanlışlıkla veri silindiyse ilk iş: **panik yapmadan hemen** `AS OF` ile bak ve veritabanı yöneticisine haber ver.

## Düşürülen tabloyu geri almak

`DROP TABLE` ile giden tablo çoğu zaman çöp kutusuna düşer:

```sql
DROP TABLE tarife_kopya;

FLASHBACK TABLE tarife_kopya TO BEFORE DROP;

SELECT COUNT(*) AS satir FROM tarife_kopya;
```

`DROP TABLE ... PURGE` yazarsan çöp kutusuna uğramaz, geri gelmez.

```tahmin
Üç satır `INSERT` ettin, sonra `CREATE TABLE deneme (...)` çalıştırdın, sonra `ROLLBACK` dedin. Eklediğin üç satır ne oldu?
- Geri alındı
* Duruyor, kalıcı oldu
- `CREATE TABLE` hata verir
> `CREATE` gibi komutlar çalışmadan önce kendiliğinden `COMMIT` yapar. Üç satır o anda kalıcı oldu, `ROLLBACK`'in geri alacağı bir şey kalmadı.
```

```alistirma 26.1 Yalnızca silmeyi geri al
`deneme_tarife` üzerinde sırayla: bütün `HIZLI` fiyatları 20 artır, `on_silme` adında bir savepoint koy, bütün `AYNI_GUN` satırlarını sil, savepoint'e dön, `COMMIT` et. DBeaver'da hepsini seçip birlikte çalıştır (Alt+X).
tur: VERI
hazirlik:
DROP TABLE IF EXISTS deneme_tarife PURGE;
CREATE TABLE deneme_tarife AS SELECT * FROM tarife;
baslangic:
UPDATE deneme_tarife SET ;

SAVEPOINT ;
cozum:
UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

SAVEPOINT on_silme;

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK TO on_silme;

COMMIT;
test:
esit('AYNI_GUN satırları duruyor mu', say('SELECT COUNT(*) FROM deneme_tarife WHERE hizmet = ''AYNI_GUN'''), 2);
esit('Fiyatı 20 artmış HIZLI satır', say('SELECT COUNT(*) FROM deneme_tarife d JOIN tarife t ON t.hizmet = d.hizmet AND t.desi_alt = d.desi_alt WHERE d.fiyat = t.fiyat + 20'), 4);
dogru('Değişiklik COMMIT edilmemiş', DBMS_TRANSACTION.LOCAL_TRANSACTION_ID IS NULL);
yanlis: Savepoint yerine her şey geri alınmış, zam da gitmiş.
UPDATE deneme_tarife SET fiyat = fiyat + 20 WHERE hizmet = 'HIZLI';

DELETE FROM deneme_tarife WHERE hizmet = 'AYNI_GUN';

ROLLBACK;
```

```alistirma 26.2 Kaybolanı bul
`silinen_deneme` tablosundan yanlışlıkla satır silindi ve `COMMIT` edildi. Silmeden önceki halinden **eksik satırları** geri ekle. Hazırlığın son satırı sana silmeden birkaç saniye önceki anı yazdırır, onu kullan.
tur: VERI
hazirlik:
DROP TABLE IF EXISTS silinen_deneme PURGE;
CREATE TABLE silinen_deneme AS SELECT sube_id, ad, sehir FROM sube WHERE sube_id <= 10;
BEGIN
  DBMS_SESSION.SLEEP(20);
END;
/
DELETE FROM silinen_deneme WHERE sube_id > 5;
COMMIT;
SELECT TO_CHAR(SYSTIMESTAMP - INTERVAL '8' SECOND, 'YYYY-MM-DD HH24:MI:SS') AS silmeden_once FROM dual;
ipucu: Önce yalnızca bak: `SELECT * FROM silinen_deneme AS OF TIMESTAMP TIMESTAMP '2026-01-31 14:05:00'`. Tırnak içine hazırlığın verdiği anı yaz.
ipucu: Eksik olanlar 5'ten büyük numaralar: `WHERE sube_id > 5`.
baslangic:
INSERT INTO silinen_deneme
SELECT *
FROM   silinen_deneme AS OF TIMESTAMP 
WHERE  ;
cozum:
INSERT INTO silinen_deneme
SELECT *
FROM   silinen_deneme AS OF TIMESTAMP SYSTIMESTAMP - INTERVAL '10' SECOND
WHERE  sube_id > 5;

COMMIT;
aciklama: Çözümdeki "10 saniye önce" ancak hazırlığın hemen ardından çalıştırırsan doğrudur. Aradan zaman geçtiyse hazırlığın verdiği anı `TIMESTAMP '...'` diye yaz. Tablonun kurulduğu andan daha geriye gidersen `ORA-01466` alırsın.
test:
esit('Satır sayısı', say('SELECT COUNT(*) FROM silinen_deneme'), 10);
esit('Farklı şube sayısı', say('SELECT COUNT(DISTINCT sube_id) FROM silinen_deneme'), 10);
```
