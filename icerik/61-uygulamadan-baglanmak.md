---
no: 61
ad: Uygulamadan bağlanmak: .NET, Java, Python
kisim: 8
ozet: Yazdığın SQL çoğu zaman bir programın içinden çalışır. Bağlanmak, parametre vermek, transaction açmak, prosedür çağırmak ve sunucuya az gidip gelmek.
---
Bugüne kadar cümleleri DBeaver'dan gönderdin. İş yerinde onları bir program gönderiyor: web sitesi, gece çalışan servis, el terminali. Bu bölümde o programı sen yazacaksın. Örneklerin hepsi üç dilde de var, bir kere dilini seçmen yeterli.

Kod dosyaları depodaki `ornekler` klasöründe. Kendi dilinin hazırlığını yap:

| Dil | Gerekenler | Çalıştırmak |
|---|---|---|
| **.NET** | [.NET 10 SDK](https://dotnet.microsoft.com/download). Oracle sürücüsünü dosyanın ilk satırı indirir. | `dotnet run Oku.cs` |
| **Java** | JDK 17 ya da üstü ve Oracle'ın sayfasından [ojdbc11.jar](https://www.oracle.com/database/technologies/appdev/jdbc-downloads.html) | `java -cp ojdbc11.jar Oku.java` |
| **Python** | `pip install oracledb` | `python oku.py` |

Hiçbiri için bilgisayara ayrıca Oracle istemcisi kurman gerekmez. Windows'ta Türkçe harfler bozuk çıkarsa önce `chcp 65001` yaz.

## İlk program

İzmir'deki müşterileri okuyalım:

```uygulama Bağlan, sor, oku
.NET: ornekler/dotnet/Oku.cs
Java: ornekler/java/Oku.java
Python: ornekler/python/oku.py
```

Üç dilde de aynı dört adım var:

1. **Bağlan.** Adres üç parça: makine, port, servis adı. DBeaver'a yazdıklarınla aynı.
2. **Cümleyi hazırla.** Değişen yer `:sehir`, değeri ayrı veriliyor.
3. **Satır satır oku.** Bu bir cursor, [[34]]. bölümde PL/SQL'de yaptığının aynısı.
4. **Kapat.** `using`, `try (...)` ve `with` hata çıksa bile kapatır. Kapatılmayan bağlantılar birikir ve bir gün yeni bağlantı açılamaz.

`telefon` için ayrı bir kontrol var, çünkü boş olabilir. .NET'te `IsDBNull` sormadan `GetString` çağırırsan program o satırda durur. Java `null` verir, Python `None`.

Bağlanamıyorsan hata üçünden biridir:

| Sorun | .NET | Java | Python |
|---|---|---|---|
| Parola yanlış | `ORA-01017` | `ORA-01017` | `ORA-01017` |
| Servis adı yanlış | `ORA-50201` | `ORA-12514` | `DPY-6001` |
| O adreste Oracle yok | `ORA-50201` | `ORA-12541` | `DPY-6005` |

> [!dikkat] Parolayı koda yazma
> Örneklerde parola açıkta, çünkü bu veritabanı senin bilgisayarında ve içindeki her şey uydurma. Gerçek projede parola depoya girerse herkes görür ve geçmişten silmek zordur. Ortam değişkeninde, .NET'te `dotnet user-secrets` içinde ya da şirketin parola kasasında dursun.

## Kullanıcının yazdığı metin

Ekranda bir arama kutusu var. Birisi oraya müşteri adı yerine `x' OR '1' = '1` yazıyor:

```uygulama Aynı kutu, iki yol
.NET: ornekler/dotnet/Ara.cs
Java: ornekler/java/Ara.java
Python: ornekler/python/ara.py
```

Birinci yolda kutudaki metin cümlenin parçası oldu, `OR` koşulu herkesi döndürdü. İkinci yolda Oracle böyle bir ad aradı ve bulamadı. [[41]]. bölümdeki SQL injection'ın uygulamadaki hâli bu, çözümü de aynı: **değer hep parametreyle gider**.

Parametrenin ikinci faydası hız. Cümlenin metni hiç değişmediği için Oracle planı bir kere hazırlar ve hep onu kullanır ([[47]]. bölüm).

> [!is] .NET'te BindByName
> Oracle'ın .NET sürücüsü parametreleri adına göre değil, **eklediğin sıraya göre** eşler. Sorguda önce `:sehir`, sonra `:tip` varken onları ters sırada eklersen hata almazsın, yanlış sonuç alırsın. `komut.BindByName = true` yazınca adlar geçerli olur. Bunu alışkanlık edin.

## COMMIT kimin işi?

Bir kargo teslim edilince iki şey yazılır: `gonderi` güncellenir, `hareket`e satır eklenir. İkisi ya birlikte olmalı ya hiç. İkinci adımı bilerek bozalım:

```uygulama Yarım kalan teslimat
.NET: ornekler/dotnet/Kaydet.cs
Java: ornekler/java/Kaydet.java
Python: ornekler/python/kaydet.py
```

İkinci adım patlayınca `Rollback` birinciyi de geri aldı, kargo hâlâ dağıtımda. 2291 sayısı ORA-02291, yani "böyle bir şube yok". Programın hata numarasına bakması, metnine bakmasından sağlamdır: metin dile göre değişir.

Transaction açmazsan ne olacağı ise dile göre değişir:

| | Sen bir şey demezsen | Transaction için |
|---|---|---|
| **.NET** | Her cümle anında kalıcı olur | `BeginTransaction()` … `Commit()` |
| **Java** | Her cümle anında kalıcı olur | `setAutoCommit(false)` … `commit()` |
| **Python** | Bağlantı kapanınca hepsi geri alınır | Zaten açık, sonunda `commit()` |

```tahmin
Bu Python programı hatasız bitiyor ve ekrana 1 yazıyor. Kerem Soylu'nun kaydında şehir İstanbul'du. Şimdi DBeaver'da ne görürsün?
~~~py
with oracledb.connect(user="ogren", password="ogren", dsn="localhost:1521/FREEPDB1") as baglanti:
    with baglanti.cursor() as komut:
        komut.execute("UPDATE musteri SET sehir = 'Muğla' WHERE musteri_id = 18")
        print(komut.rowcount)
~~~
- Muğla
* İstanbul
- NULL
kanit: SELECT sehir FROM musteri WHERE musteri_id = 18
> `commit()` yok. Güncelleme oldu, 1 satır sayıldı, sonra bağlantı kapanırken geri alındı. Aynı kodu .NET'te ya da Java'da yazsaydın Muğla görürdün.
```

## Prosedür çağırmak

[[34]]. bölümde söz vermiştik: listeyi prosedür hazırlayacak, uygulama yalnızca okuyacak. Önce prosedür:

```plsql ad="Şubenin adı ve bekleyen kargoları"
CREATE OR REPLACE PROCEDURE bekleyen_kargolar (
  p_sube_id IN  NUMBER,
  p_sube    OUT VARCHAR2,
  p_liste   OUT SYS_REFCURSOR
) IS
BEGIN
  SELECT ad INTO p_sube FROM sube WHERE sube_id = p_sube_id;

  OPEN p_liste FOR
    SELECT takip_no, durum
    FROM   gonderi
    WHERE  cikis_sube_id = p_sube_id
    AND    durum NOT IN ('TESLIM', 'IADE')
    ORDER BY takip_no;
END;
/
```

```uygulama Prosedürü çağıran program
.NET: ornekler/dotnet/Prosedur.cs
Java: ornekler/java/Prosedur.java
Python: ornekler/python/prosedur.py
```

`OUT` parametreler için türü ve yönü önceden söylüyoruz. Liste bir cursor olarak geliyor ve sorgu sonucu gibi okunuyor. Prosedürün içindeki sorgu değişse, ekran aynı iki sütunu almaya devam ettiği sürece programa dokunmak gerekmez.

## Sunucuya kaç kere gittin?

Uygulama ile veritabanı çoğu zaman ayrı makinelerdedir. Her cümle bir gidiş dönüştür ve yolda geçen süre, sorgunun kendisinden uzun olabilir. Yavaş ekranların en sık nedeni de budur: listeyi al, sonra **her satır için bir sorgu daha** at.

```cizim Sekiz kuryenin adını getirmek
boyut: 900 200
yazi: 20 30 | Döngüyle: 9 gidiş dönüş
kutu: l 20 50 92 k1 | Liste
kutu: a1 117 50 92 k3 | 1. ad
kutu: a2 214 50 92 k3 | 2. ad
kutu: a3 311 50 92 k3 | 3. ad
kutu: a4 408 50 92 k3 | 4. ad
kutu: a5 505 50 92 k3 | 5. ad
kutu: a6 602 50 92 k3 | 6. ad
kutu: a7 699 50 92 k3 | 7. ad
kutu: a8 796 50 92 k3 | 8. ad
yazi: 20 122 | Tek sorguyla: 1 gidiş dönüş
kutu: t 20 142 210 k2 | Sekiz ad birden
```

Oracle her oturumun gidiş dönüşlerini sayar. Programın içinden o sayaca bakalım:

```uygulama İki yolu ölçmek
.NET: ornekler/dotnet/Gidis.cs
Java: ornekler/java/Gidis.java
Python: ornekler/python/gidis.py
```

Sonuç aynı, yol dokuz kat uzun. Python'daki birer fazla gidiş, sürücünün satırları kendi paketleme alışkanlığından. Sekiz kuryede fark etmez, 500 satırlık bir ekranda saniyeler eder. Buna **N+1 sorunu** denir. İlacı bu kitabın yarısı: JOIN, alt sorgu, tek cümle.

Çok satır okurken de paket boyu önemlidir. Sürücü satırları gruplar hâlinde getirir, binlerce satır alacaksan grubu büyüt: .NET'te `FetchSize` (bayt), Java'da `setFetchSize` (satır), Python'da `arraysize` (satır).

## Çok satır yazmak

Aynı sorun yazarken de çıkar. El terminali gün sonunda 5000 okutma gönderiyor. 5000 ayrı `INSERT` 5000 gidiş demek. Sürücülerin üçü de bütün satırları tek seferde yollayabilir:

```sql
DROP TABLE IF EXISTS okutma PURGE;

CREATE TABLE okutma (
  okutma_id NUMBER(8) PRIMARY KEY,
  barkod    VARCHAR2(20) NOT NULL
);
```

```uygulama 5000 satır, tek gidiş
.NET: ornekler/dotnet/Toplu.cs
Java: ornekler/java/Toplu.java
Python: ornekler/python/toplu.py
```

```sql ad="Yazıldı mı?"
SELECT COUNT(*) AS satir, MIN(barkod) AS ilk, MAX(barkod) AS son
FROM   okutma;
```

PL/SQL'deki `FORALL`'un ([[40]]. bölüm) uygulama tarafındaki karşılığı bu.

## Bağlantı havuzu

Bağlantı açmak pahalıdır: Oracle yeni bir süreç başlatır, parolayı denetler, bellek ayırır. Web sitesi her istekte bunu yapsa asıl işten çok bağlanmakla uğraşırdı. **Havuz** birkaç bağlantıyı açık tutar, isteyene ödünç verir.

```cizim Çok istek, az oturum
boyut: 900 300
kap: 20 20 230 260 | İstekler
kutu: i1 45 65 180 bos | Kargom nerede?
kutu: i2 45 135 180 bos | Yeni kargo
kutu: i3 45 205 180 bos | Şube raporu
kap: 330 20 240 260 g3 | Havuz
kutu: h1 355 90 190 k1 | Bağlantı 1
kutu: h2 355 180 190 k1 | Bağlantı 2
kap: 650 20 230 260 | Oracle
kutu: o1 675 90 180 k2 | Oturum 1
kutu: o2 675 180 180 k2 | Oturum 2
ok: i1 h1
ok: i2 h1
ok: i3 h2
ok: h1 o1 cift
ok: h2 o2 cift
```

.NET'te havuz sen istemeden de açıktır, Python'da `create_pool` ile kurulur. Art arda gelen 20 istekte kaç oturum açıldığını sayalım:

```uygulama Havuzla ve havuzsuz
.NET: ornekler/dotnet/Havuz.cs
Python: ornekler/python/havuz.py
```

Java'da havuzu genellikle ayrı bir kütüphane kurar. Spring projelerinde bu HikariCP'dir, Oracle'ınki UCP. Mantık aynı.

Havuz iki alışkanlık ister:

- **Hemen geri ver.** Bağlantıyı elinde tutup başka bir servisi beklersen havuz boşalır. "Connection request timed out" hatası çoğunlukla geri verilmeyen bağlantıdır.
- **Havuzu büyütmek çözüm değildir.** Oracle'da aynı anda çalışabilecek iş, işlemci sayısı kadardır. Yüzlerce bağlantı, işi hızlandırmaz, sırayı veritabanının içine taşır.

## SQL'i senin yerine yazan araçlar

Entity Framework Core, Hibernate, SQLAlchemy gibi araçlar cümleyi senin yerine yazar. Bu iyi bir şey, ama **ne yazdığına bak**. EF Core'da `ToQueryString()` yeter:

```uygulama EF Core'un yazdığı sorgu
.NET: ornekler/dotnet/EfCore.cs
```

`k.Gonderen.Ad` yazdık, o da `JOIN` yazdı. Tek sorgu, güzel. Şimdi `N'TESLIM'` yazan yere dikkat et. Baştaki `N`, "bu metin NVARCHAR2" demek. Bizim sütunumuz ise `VARCHAR2`. İkisini karşılaştırmak için Oracle sütunu çevirmek zorunda kalır ve [[45]]. bölümden biliyorsun: sütuna fonksiyon değerse index devre dışı kalır.

```plan EF Core'un aradığı gibi
SELECT durum
FROM   gonderi
WHERE  takip_no = N'LK2602268'
===
1: Takip numarası benzersiz, index'i de var. Yine de bütün tablo okunuyor, çünkü Oracle koşulu `SYS_OP_C2C(TAKIP_NO)` yapmak zorunda kaldı.
```

```plan Sütunun kendi türüyle
SELECT durum
FROM   gonderi
WHERE  takip_no = 'LK2602268'
===
2: Benzersiz index'te tek arama.
1: Bulunan adresten o tek satır okunuyor.
```

Çaresi modelde bir kelime: özelliğin üstüne `[Unicode(false)]` yaz, EF Core metni `N` olmadan göndersin. İş yerinde "DBeaver'da hızlı, uygulamada yavaş" denen bir sorgu görürsen önce buna bak.

Bu araçlarda N+1 de kolay oluşur. İlişkili tabloyu döngünün içinde okuyorsan, kodda tek bir SQL görünmez ama her turda bir tane gider. EF Core'da `Include` ya da yukarıdaki gibi `Select` bunu tek sorguya çevirir.

## Alıştırmalar

```alistirma 61.1 Döngüyü tek sorguya çevir
Bir ekranın kodu kurumsal müşterileri okuyor, sonra her biri için şunu çalıştırıyor:

~~~
SELECT COUNT(*), MAX(kabul_tarihi)
FROM   gonderi
WHERE  gonderen_id = :musteri_id
~~~

Yedi müşteri, sekiz gidiş dönüş. Aynı listeyi tek sorguyla getir: `musteri`, `kargo_sayisi`, `son_kabul`. Hiç kargosu olmayan müşteri de 0 ve boş tarihle listede kalsın. Müşteri numarasına göre sırala.
ipucu: Kargosu olmayan müşterinin kaybolmaması için birleştirmenin türüne, 0 görünmesi için neyi saydığına dikkat et.
ipucu: `LEFT JOIN gonderi g` ve `COUNT(g.gonderi_id)`. `COUNT(*)` kargosu olmayana 1 der ([[11]]. bölüm).
sirali: evet
cozum:
SELECT m.ad                AS musteri,
       COUNT(g.gonderi_id) AS kargo_sayisi,
       MAX(g.kabul_tarihi) AS son_kabul
FROM   musteri m
LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE  m.tip = 'KURUMSAL'
GROUP BY m.musteri_id, m.ad
ORDER BY m.musteri_id;
yanlis: Hiç kargosu olmayan müşteri kaybolmuş. `JOIN` yalnızca eşleşenleri tutar, burada `LEFT JOIN` gerekiyor.
SELECT m.ad, COUNT(g.gonderi_id), MAX(g.kabul_tarihi)
FROM musteri m JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE m.tip = 'KURUMSAL' GROUP BY m.musteri_id, m.ad ORDER BY m.musteri_id
yanlis: Kargosu olmayan müşteride 0 yerine 1 çıkıyor. `COUNT(*)` satırı sayar, LEFT JOIN o müşteri için boş bir satır üretir. `COUNT(g.gonderi_id)` yaz.
SELECT m.ad, COUNT(*), MAX(g.kabul_tarihi)
FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id
WHERE m.tip = 'KURUMSAL' GROUP BY m.musteri_id, m.ad ORDER BY m.musteri_id
yanlis: Bireysel müşteriler de gelmiş.
SELECT m.ad, COUNT(g.gonderi_id), MAX(g.kabul_tarihi)
FROM musteri m LEFT JOIN gonderi g ON g.gonderen_id = m.musteri_id
GROUP BY m.musteri_id, m.ad ORDER BY m.musteri_id
```

```alistirma 61.2 Arama ekranının prosedürü
Ekranda iki kutu var: şehir ve müşteri tipi. İkisi de boş bırakılabilir, boş kutu "fark etmez" demek ve prosedüre `NULL` gelir. `musteri_ara` prosedürünü yaz: `p_liste` uyan müşterileri (`ad`, `sehir`, `tip`) ada göre sıralı versin, `p_adet` kaç kişi olduğunu söylesin.
ipucu: Her kutu için iki ihtimal var: kutu boş ya da satır ona uyuyor. İki kutunun koşulunu ayrı ayrı paranteze al.
ipucu: `(p_sehir IS NULL OR sehir = p_sehir) AND (p_tip IS NULL OR tip = p_tip)`, hem sayarken hem listeyi açarken
tur: NESNE
nesne: musteri_ara
baslangic:
CREATE OR REPLACE PROCEDURE musteri_ara (
  p_sehir IN  VARCHAR2,
  p_tip   IN  VARCHAR2,
  p_adet  OUT NUMBER,
  p_liste OUT SYS_REFCURSOR
) IS
BEGIN
  ...
END;
/
cozum:
CREATE OR REPLACE PROCEDURE musteri_ara (
  p_sehir IN  VARCHAR2,
  p_tip   IN  VARCHAR2,
  p_adet  OUT NUMBER,
  p_liste OUT SYS_REFCURSOR
) IS
BEGIN
  SELECT COUNT(*)
  INTO   p_adet
  FROM   musteri
  WHERE  (p_sehir IS NULL OR sehir = p_sehir)
  AND    (p_tip   IS NULL OR tip   = p_tip);

  OPEN p_liste FOR
    SELECT ad, sehir, tip
    FROM   musteri
    WHERE  (p_sehir IS NULL OR sehir = p_sehir)
    AND    (p_tip   IS NULL OR tip   = p_tip)
    ORDER BY ad;
END;
/
test:
DECLARE
  PROCEDURE sina(p_ne VARCHAR2, p_s VARCHAR2, p_t VARCHAR2) IS
    c SYS_REFCURSOR; v_adet NUMBER; v_satir NUMBER := 0; v_bek NUMBER;
    a musteri.ad%TYPE; s musteri.sehir%TYPE; t musteri.tip%TYPE;
    v_onceki musteri.ad%TYPE; v_uymayan NUMBER := 0; v_sirasiz NUMBER := 0;
  BEGIN
    SELECT COUNT(*) INTO v_bek FROM musteri WHERE sehir = NVL(p_s, sehir) AND tip = NVL(p_t, tip);
    musteri_ara(p_s, p_t, v_adet, c);
    LOOP
      FETCH c INTO a, s, t;
      EXIT WHEN c%NOTFOUND;
      v_satir := v_satir + 1;
      IF s <> NVL(p_s, s) OR t <> NVL(p_t, t) THEN v_uymayan := v_uymayan + 1; END IF;
      IF NLSSORT(a) < NLSSORT(v_onceki) THEN v_sirasiz := v_sirasiz + 1; END IF;
      v_onceki := a;
    END LOOP;
    CLOSE c;
    esit(p_ne || ': listedeki satır', v_satir, v_bek);
    esit(p_ne || ': kutulara uymayan satır', v_uymayan, 0);
    esit(p_ne || ': ada göre sırası bozuk satır', v_sirasiz, 0);
    esit(p_ne || ': p_adet', v_adet, v_bek);
  END;
BEGIN
  sina('İki kutu da boş', NULL, NULL);
  sina('Yalnızca İzmir', 'İzmir', NULL);
  sina('Yalnızca kurumsal', NULL, 'KURUMSAL');
  sina('Ankara ve kurumsal', 'Ankara', 'KURUMSAL');
  sina('Olmayan şehir', 'Atlantis', NULL);
END;
aciklama: Tek sorguda "boşsa fark etmez" yazmanın kısa yolu bu. Tablo çok büyükse ve kutulardan biri index'li bir sütunsa plan kötüleşebilir, o zaman [[41]]. bölümdeki gibi yalnızca dolu kutular için koşul ekleyen dinamik SQL kullanılır.
yanlis: Parantez yok, `AND` `OR`'dan önce bağlanıyor.
CREATE OR REPLACE PROCEDURE musteri_ara (p_sehir IN VARCHAR2, p_tip IN VARCHAR2, p_adet OUT NUMBER, p_liste OUT SYS_REFCURSOR) IS
BEGIN
  SELECT COUNT(*) INTO p_adet FROM musteri WHERE p_sehir IS NULL OR sehir = p_sehir AND p_tip IS NULL OR tip = p_tip;
  OPEN p_liste FOR SELECT ad, sehir, tip FROM musteri WHERE p_sehir IS NULL OR sehir = p_sehir AND p_tip IS NULL OR tip = p_tip ORDER BY ad;
END;
/
yanlis: Boş kutu eşittirle karşılaştırılmış, hiçbir satır NULL'a eşit olmaz.
CREATE OR REPLACE PROCEDURE musteri_ara (p_sehir IN VARCHAR2, p_tip IN VARCHAR2, p_adet OUT NUMBER, p_liste OUT SYS_REFCURSOR) IS
BEGIN
  SELECT COUNT(*) INTO p_adet FROM musteri WHERE sehir = p_sehir AND tip = p_tip;
  OPEN p_liste FOR SELECT ad, sehir, tip FROM musteri WHERE sehir = p_sehir AND tip = p_tip ORDER BY ad;
END;
/
yanlis: Liste sırasız geliyor.
CREATE OR REPLACE PROCEDURE musteri_ara (p_sehir IN VARCHAR2, p_tip IN VARCHAR2, p_adet OUT NUMBER, p_liste OUT SYS_REFCURSOR) IS
BEGIN
  SELECT COUNT(*) INTO p_adet FROM musteri WHERE (p_sehir IS NULL OR sehir = p_sehir) AND (p_tip IS NULL OR tip = p_tip);
  OPEN p_liste FOR SELECT ad, sehir, tip FROM musteri WHERE (p_sehir IS NULL OR sehir = p_sehir) AND (p_tip IS NULL OR tip = p_tip);
END;
/
dogru: NVL ile
CREATE OR REPLACE PROCEDURE musteri_ara (p_sehir IN VARCHAR2, p_tip IN VARCHAR2, p_adet OUT NUMBER, p_liste OUT SYS_REFCURSOR) IS
BEGIN
  SELECT COUNT(*) INTO p_adet FROM musteri WHERE sehir = NVL(p_sehir, sehir) AND tip = NVL(p_tip, tip);
  OPEN p_liste FOR SELECT ad, sehir, tip FROM musteri WHERE sehir = NVL(p_sehir, sehir) AND tip = NVL(p_tip, tip) ORDER BY ad;
END;
/
```

```alistirma 61.3 Barkod okuyucu
Bu kez cevabı DBeaver'da değil, **istediğin dilde bir programla** vereceksin. Okuyucudan dört barkod geldi: `LK2600418`, `LK2602268`, `YANLIS-01`, `LK2602305`.

Programın her barkod için `odev_61_okutma` tablosuna bir satır yazsın: `takip_no` ve kargo bulunduysa `gonderi_id`. Bulunamayanın `gonderi_id`'si boş kalsın, program durmasın. Dört satırın hepsi **tek transaction'da** kaydedilsin. Bitince DBeaver'da kontrol et. Yeniden denemek için aşağıdaki hazırlığı tekrar çalıştır.
ipucu: Bulunamayan barkod hata değil, `gonderi_id`'si boş bir satırdır. Dört satırı yazdıktan sonra bir kere `COMMIT` et, sürücünün otomatik `COMMIT`'ini kapat.
ipucu: Ayrı bir sorguya gerek yok: `INSERT ... SELECT :takip_no, (SELECT gonderi_id FROM gonderi WHERE takip_no = :takip_no) FROM dual`. Bulunamayan kendiliğinden NULL olur.
tur: NESNE
nesne: odev_61_okutma
hazirlik:
DROP TABLE IF EXISTS odev_61_okutma PURGE;

CREATE TABLE odev_61_okutma (
  okutma_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  takip_no   VARCHAR2(12) NOT NULL,
  gonderi_id NUMBER(8) REFERENCES gonderi
) ROWDEPENDENCIES;
test:
BEGIN
  esit('Tablodaki satır (0 ise program COMMIT etmemiş olabilir)', say('SELECT COUNT(*) FROM odev_61_okutma'), 4);
  esit('Doğru kargoya bağlanan satır', say('SELECT COUNT(*) FROM odev_61_okutma o JOIN gonderi g ON g.gonderi_id = o.gonderi_id AND g.takip_no = o.takip_no'), 3);
  esit('gonderi_id boş kalan satır', say('SELECT COUNT(*) FROM odev_61_okutma WHERE gonderi_id IS NULL'), 1);
  esit('Kullanılan transaction', say('SELECT COUNT(DISTINCT ORA_ROWSCN) FROM odev_61_okutma'), 1);
END;
program:
.NET: ornekler/dotnet/Odev61_3.cs
Java: ornekler/java/Odev61_3.java
Python: ornekler/python/odev61_3.py
aciklama: Kontrol, transaction sayısını nereden biliyor? Tablo `ROWDEPENDENCIES` ile oluşturuldu, yani Oracle her satırın yanında onu kaydeden `COMMIT`'in sıra numarasını tutuyor. `ORA_ROWSCN` o numara. Dört satırda aynıysa hepsi birlikte kaydedilmiştir.
yanlis: Bilinmeyen barkod atlanmış.
INSERT INTO odev_61_okutma (takip_no, gonderi_id)
SELECT takip_no, gonderi_id FROM gonderi WHERE takip_no IN ('LK2600418', 'LK2602268', 'YANLIS-01', 'LK2602305');
COMMIT;
yanlis: Her okutma ayrı ayrı kaydedilmiş.
BEGIN
  FOR r IN (SELECT column_value AS no FROM TABLE(sys.odcivarchar2list('LK2600418', 'LK2602268', 'YANLIS-01', 'LK2602305'))) LOOP
    INSERT INTO odev_61_okutma (takip_no, gonderi_id) SELECT r.no, (SELECT gonderi_id FROM gonderi WHERE takip_no = r.no) FROM dual;
    COMMIT;
  END LOOP;
END;
/
```
