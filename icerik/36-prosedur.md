---
no: 36
ad: Prosedür ve fonksiyon
kisim: 5
ozet: Bloğa ad vermek, parametre almak, değer döndürmek. IN, OUT, IN OUT, varsayılanlar.
---
Blokları her seferinde yeniden yazmak yerine veritabanına **adıyla** kaydedersin. Sonra uygulama, başka bir blok ya da gece işi onu adıyla çağırır. İki çeşidi var:

- **Prosedür** bir iş yapar: kargo kaydeder, zam yapar, rapor hazırlar.
- **Fonksiyon** bir değer hesaplayıp döndürür: ücreti, gün farkını, adı.

## Prosedür

```plsql
CREATE OR REPLACE PROCEDURE sube_degistir(
  p_calisan  IN calisan.calisan_id%TYPE,
  p_sube     IN sube.sube_id%TYPE
) IS
  v_var NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_var FROM sube WHERE sube_id = p_sube;
  IF v_var = 0 THEN
    RAISE_APPLICATION_ERROR(-20020, p_sube || ' numaralı şube yok');
  END IF;

  UPDATE calisan SET sube_id = p_sube WHERE calisan_id = p_calisan;

  IF SQL%NOTFOUND THEN
    RAISE_APPLICATION_ERROR(-20021, p_calisan || ' numaralı çalışan yok');
  END IF;
END sube_degistir;
/
```

Bu komut prosedürü **çalıştırmaz**, derler ve kaydeder. Çalıştırmak için:

```plsql
BEGIN
  sube_degistir(111, 5);
  sube_degistir(p_calisan => 112, p_sube => 5);
END;
```

İkinci çağrıda parametreleri adıyla verdik. Beş parametreli bir çağrıda hangisi hangisiydi diye saymaktan kurtarır, sırası da önemsizleşir.

```sql
SELECT calisan_id, ad, sube_id FROM calisan WHERE calisan_id IN (111, 112);

ROLLBACK;
```

### Derleme hatası

Yazım hatası yaparsan prosedür yine kaydedilir ama **bozuk** işaretlenir. Hatayı şöyle görürsün:

```plsql goster
CREATE OR REPLACE PROCEDURE bozuk IS
BEGIN
  DBMS_OUTPUT.PUT_LINE(v_olmayan);
END;
/
```

```sql goster
SELECT line, position, text
FROM   user_errors
WHERE  name = 'BOZUK'
ORDER  BY sequence;
```

Bu sorgu `PLS-00201: 'V_OLMAYAN' tanımlayıcısı bildirilmelidir` gibi bir satır döndürür. Alıştırmaların kontrolü de derleme hatasını satır numarasıyla sana söyler.

## Fonksiyon

`RETURN` ile değer döndürür. İstersen SQL'in içinde de çağırırsın:

```plsql
CREATE OR REPLACE FUNCTION gecikme_gunu(
  p_soz     IN DATE,
  p_teslim  IN DATE
) RETURN NUMBER
  DETERMINISTIC
IS
BEGIN
  IF p_teslim IS NULL OR TRUNC(p_teslim) <= p_soz THEN
    RETURN 0;
  END IF;
  RETURN TRUNC(p_teslim) - p_soz;
END gecikme_gunu;
/
```

```sql
SELECT takip_no, soz_tarihi, teslim_tarihi,
       gecikme_gunu(soz_tarihi, teslim_tarihi) AS gecikme
FROM   gonderi
WHERE  gecikme_gunu(soz_tarihi, teslim_tarihi) > 1
ORDER  BY gonderi_id;
```

`DETERMINISTIC`, "aynı girdiye her zaman aynı cevabı veririm" sözüdür. Oracle aynı değerler için fonksiyonu tekrar çağırmayabilir. Tabloya bakan ya da `SYSDATE` kullanan fonksiyona yazma.

> [!dikkat] SQL içindeki fonksiyon her satırda çalışır
> Yüz bin satırlık bir sorguda yüz bin çağrı demek. İçinde bir de `SELECT` varsa yüz bin sorgu olur. Böyle bir şey görürsen önce `JOIN` ile yazmayı düşün. Yazamıyorsan `(SELECT fonksiyon(x) FROM dual)` biçimi, tekrar eden değerler için sonucu saklatır.

## IN, OUT, IN OUT

| Tür | Yönü | İçeride ne yapabilirsin? |
|---|---|---|
| `IN` (varsayılan) | Dışarıdan içeri | Yalnızca okursun |
| `OUT` | İçeriden dışarı | Boş başlar, sen doldurursun |
| `IN OUT` | İki yöne | Gelen değeri değiştirip geri verirsin |

```plsql
CREATE OR REPLACE PROCEDURE sube_ozeti(
  p_sube    IN  NUMBER,
  p_kargo   OUT NUMBER,
  p_ciro    OUT NUMBER
) IS
BEGIN
  SELECT COUNT(*), NVL(SUM(ucret), 0)
  INTO   p_kargo, p_ciro
  FROM   gonderi
  WHERE  cikis_sube_id = p_sube;
END;
/
```

```plsql
DECLARE
  v_kargo NUMBER;
  v_ciro  NUMBER;
BEGIN
  sube_ozeti(6, v_kargo, v_ciro);
  DBMS_OUTPUT.PUT_LINE(v_kargo || ' kargo, ' || v_ciro || ' TL');
END;
```

Tek bir değer döndüreceksen fonksiyon yaz. İki ve fazlası ya da "bir iş yap" ise prosedür.

## Varsayılan değer

```plsql
CREATE OR REPLACE FUNCTION kargo_ucreti(
  p_hizmet    IN VARCHAR2,
  p_desi      IN NUMBER,
  p_kurumsal  IN BOOLEAN DEFAULT FALSE
) RETURN NUMBER IS
  v_fiyat tarife.fiyat%TYPE;
BEGIN
  SELECT fiyat INTO v_fiyat
  FROM   tarife
  WHERE  hizmet = p_hizmet
  AND    p_desi BETWEEN desi_alt AND desi_ust;

  RETURN CASE WHEN p_kurumsal THEN v_fiyat * 0.9 ELSE v_fiyat END;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RETURN NULL;
END;
/
```

```plsql
BEGIN
  DBMS_OUTPUT.PUT_LINE(kargo_ucreti('HIZLI', 4));
  DBMS_OUTPUT.PUT_LINE(kargo_ucreti('HIZLI', 4, TRUE));
  DBMS_OUTPUT.PUT_LINE(NVL(TO_CHAR(kargo_ucreti('AYNI_GUN', 50)), 'tarifede yok'));
END;
```

Sonradan eklenen parametreye varsayılan vermek, prosedürü çağıran eski kodların bozulmamasını sağlar.

> [!is] Kim kimi çağırıyor?
> Değiştireceğin prosedürü kimin kullandığını bilmeden dokunma: `SELECT name, type FROM user_dependencies WHERE referenced_name = 'KARGO_UCRETI'`. Uygulamanın dışarıdan çağırdıkları burada görünmez, onlar için uygulama kodunda ara.

## Parametre tipi: boy yazılmaz

`p_ad VARCHAR2(40)` yazarsan derlenmez. Parametrede yalnızca tip olur: `p_ad VARCHAR2`. Daha iyisi `p_ad musteri.ad%TYPE`.

```tahmin
`p_adet OUT NUMBER` olan bir prosedüre içinde 5 olan bir değişken verdin. Prosedür `p_adet`'e hiç dokunmadan bitti. Değişkeninde ne kaldı?
- 5
* `NULL`
- 0
> `OUT` parametre içeride boş başlar ve bittiğinde o boş değer dışarı kopyalanır. Eski değerin korunmasını istiyorsan `IN OUT` kullan.
```

```alistirma 36.1 Yaş hesaplayan fonksiyon
`kidem_yil` adında bir fonksiyon yaz: `p_giris` ve `p_bugun` tarihlerini alsın, aradaki **tamamlanmış yıl** sayısını döndürsün. `p_bugun` verilmezse bugünü (`SYSDATE`) kullansın. `p_giris` boşsa `NULL` döndürsün.
tur: NESNE
nesne: kidem_yil
ipucu: İki tarih arasındaki ay sayısını veren hazır fonksiyonu kullan. Dolmamış yılı saymamak için aşağı kes, yuvarlama.
ipucu: `RETURN TRUNC(MONTHS_BETWEEN(p_bugun, p_giris) / 12);`
baslangic:
CREATE OR REPLACE FUNCTION kidem_yil(
  p_giris IN DATE,
  p_bugun IN DATE DEFAULT SYSDATE
) RETURN NUMBER IS
BEGIN

END;
/
cozum:
CREATE OR REPLACE FUNCTION kidem_yil(
  p_giris IN DATE,
  p_bugun IN DATE DEFAULT SYSDATE
) RETURN NUMBER IS
BEGIN
  RETURN TRUNC(MONTHS_BETWEEN(p_bugun, p_giris) / 12);
END;
/
test:
esit('5 yıl dolmuş', kidem_yil(DATE '2021-03-26', DATE '2026-03-26'), 5);
esit('5 yıl dolmasına bir gün var', kidem_yil(DATE '2021-03-27', DATE '2026-03-26'), 4);
esit('Giriş boşsa sonuç boş olmalı', kidem_yil(NULL, DATE '2026-03-26'), TO_NUMBER(NULL));
esit('Bugün verilmeden çağrılabilmeli', kidem_yil(ADD_MONTHS(SYSDATE, -30)), 2);
yanlis: Yılı yuvarlıyor, dolmamış yılı da sayıyor.
CREATE OR REPLACE FUNCTION kidem_yil(p_giris IN DATE, p_bugun IN DATE DEFAULT SYSDATE) RETURN NUMBER IS
BEGIN
  RETURN ROUND(MONTHS_BETWEEN(p_bugun, p_giris) / 12);
END;
/
yanlis: Gün farkını 365'e bölmek artık yıllarda şaşar: 5 yıl dolmadan 5 çıkabiliyor.
CREATE OR REPLACE FUNCTION kidem_yil(p_giris IN DATE, p_bugun IN DATE DEFAULT SYSDATE) RETURN NUMBER IS
BEGIN
  RETURN TRUNC((p_bugun - p_giris) / 365);
END;
/
```

```alistirma 36.2 Kargoyu teslim et
`teslim_et` adında bir prosedür yaz: `p_gonderi` numarasını ve `p_zaman` tarihini (varsayılan `SYSDATE`) alsın.
- Kargonun `durum`'unu `TESLIM`, `teslim_tarihi`'ni `p_zaman` yapsın.
- `hareket` tablosuna `TESLIM` işlemi eklesin. `sube_id`, kargonun varış şubesi olsun. `hareket_id` için `MAX(hareket_id) + 1` kullan. (Gerçekte sequence kullanırdık.)
- Kargo zaten `TESLIM` ya da `IADE` ise `-20030` hatası versin.
tur: NESNE
nesne: teslim_et
ipucu: Sıra şöyle: kargonun durumunu ve varış şubesini oku, kapanmışsa hata ver, kargoyu güncelle, hareketi ekle.
ipucu: `SELECT durum, varis_sube_id INTO v_durum, v_varis ...`, hata `IF v_durum IN ('TESLIM', 'IADE')`, ekleme `INSERT INTO hareket (...) SELECT MAX(hareket_id) + 1, ... FROM hareket`.
cozum:
CREATE OR REPLACE PROCEDURE teslim_et(
  p_gonderi IN gonderi.gonderi_id%TYPE,
  p_zaman   IN DATE DEFAULT SYSDATE
) IS
  v_durum gonderi.durum%TYPE;
  v_varis gonderi.varis_sube_id%TYPE;
BEGIN
  SELECT durum, varis_sube_id
  INTO   v_durum, v_varis
  FROM   gonderi
  WHERE  gonderi_id = p_gonderi
  FOR UPDATE;

  IF v_durum IN ('TESLIM', 'IADE') THEN
    RAISE_APPLICATION_ERROR(-20030, 'Bu kargo zaten kapanmış: ' || v_durum);
  END IF;

  UPDATE gonderi
  SET    durum = 'TESLIM', teslim_tarihi = p_zaman
  WHERE  gonderi_id = p_gonderi;

  INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman)
  SELECT MAX(hareket_id) + 1, p_gonderi, v_varis, 'TESLIM', p_zaman
  FROM   hareket;
END;
/
test:
teslim_et(1050, DATE '2026-03-27');
esit('1050 teslim oldu mu', say(q'[SELECT COUNT(*) FROM gonderi WHERE gonderi_id = 1050 AND durum = 'TESLIM' AND teslim_tarihi = DATE '2026-03-27']'), 1);
esit('Teslim hareketi eklendi mi', say(q'[SELECT COUNT(*) FROM hareket h JOIN gonderi g ON g.gonderi_id = h.gonderi_id WHERE h.gonderi_id = 1050 AND h.islem = 'TESLIM' AND h.sube_id = g.varis_sube_id]'), 1);
---
DECLARE
  v_en NUMBER;
BEGIN
  ROLLBACK;
  SELECT MAX(hareket_id) INTO v_en FROM hareket;
  teslim_et(1050, DATE '2026-03-27');
  esit('Yeni hareket numarası en büyükten 1 fazla olmalı', say('SELECT MAX(hareket_id) FROM hareket') - v_en, 1);
  esit('Hareketin zamanı p_zaman olmalı', say(q'[SELECT COUNT(*) FROM hareket WHERE gonderi_id = 1050 AND islem = 'TESLIM' AND zaman = DATE '2026-03-27']'), 1);
END;
---
hata_bekle('İade edilmiş kargo teslim edilemez', q'[DECLARE n NUMBER; BEGIN SELECT MIN(gonderi_id) INTO n FROM gonderi WHERE durum = 'IADE'; teslim_et(n); END;]', -20030);
---
hata_bekle('Teslim edilmiş kargo ikinci kez teslim edilemez', 'BEGIN teslim_et(1001); END;', -20030);
---
esit('Başka kargolar değişmemeli', say(q'[SELECT COUNT(*) FROM gonderi WHERE durum = 'TESLIM']'), 44);
yanlis: Hareket kaydı eklenmemiş.
CREATE OR REPLACE PROCEDURE teslim_et(p_gonderi IN NUMBER, p_zaman IN DATE DEFAULT SYSDATE) IS
  v_durum gonderi.durum%TYPE;
BEGIN
  SELECT durum INTO v_durum FROM gonderi WHERE gonderi_id = p_gonderi;
  IF v_durum IN ('TESLIM', 'IADE') THEN RAISE_APPLICATION_ERROR(-20030, 'x'); END IF;
  UPDATE gonderi SET durum = 'TESLIM', teslim_tarihi = p_zaman WHERE gonderi_id = p_gonderi;
END;
/
yanlis: İade edilmiş kargo teslim edilebiliyor. Soru `TESLIM` **ya da** `IADE` diyor.
CREATE OR REPLACE PROCEDURE teslim_et(p_gonderi IN NUMBER, p_zaman IN DATE DEFAULT SYSDATE) IS
  v_durum gonderi.durum%TYPE; v_varis NUMBER;
BEGIN
  SELECT durum, varis_sube_id INTO v_durum, v_varis FROM gonderi WHERE gonderi_id = p_gonderi;
  IF v_durum = 'TESLIM' THEN RAISE_APPLICATION_ERROR(-20030, 'x'); END IF;
  UPDATE gonderi SET durum = 'TESLIM', teslim_tarihi = p_zaman WHERE gonderi_id = p_gonderi;
  INSERT INTO hareket (hareket_id, gonderi_id, sube_id, islem, zaman) SELECT MAX(hareket_id) + 1, p_gonderi, v_varis, 'TESLIM', p_zaman FROM hareket;
END;
/
```

```alistirma 36.3 İki değer birden
`fiyat_araligi` adında bir prosedür yaz: `p_hizmet` alsın, o hizmetin tarifedeki en düşük ve en yüksek fiyatını `p_en_az` ve `p_en_cok` adlı `OUT` parametrelerle versin.
tur: NESNE
nesne: fiyat_araligi
ipucu: Bir prosedür birden çok değeri `OUT` parametrelerle geri verir. Onlara değer yazmak değişkene yazmak gibidir.
ipucu: `SELECT MIN(fiyat), MAX(fiyat) INTO p_en_az, p_en_cok FROM tarife WHERE hizmet = p_hizmet;`
cozum:
CREATE OR REPLACE PROCEDURE fiyat_araligi(
  p_hizmet IN  VARCHAR2,
  p_en_az  OUT NUMBER,
  p_en_cok OUT NUMBER
) IS
BEGIN
  SELECT MIN(fiyat), MAX(fiyat)
  INTO   p_en_az, p_en_cok
  FROM   tarife
  WHERE  hizmet = p_hizmet;
END;
/
test:
DECLARE a NUMBER; b NUMBER;
BEGIN
  fiyat_araligi(p_hizmet => 'HIZLI', p_en_az => a, p_en_cok => b);
  esit('HIZLI en düşük', a, 140);
  esit('HIZLI en yüksek', b, 480);
  fiyat_araligi(p_hizmet => 'AYNI_GUN', p_en_az => a, p_en_cok => b);
  esit('AYNI_GUN en düşük', a, 220);
  esit('AYNI_GUN en yüksek', b, 320);
END;
yanlis: Hizmete bakılmıyor, bütün tarifenin en düşüğü ve en yükseği geliyor.
CREATE OR REPLACE PROCEDURE fiyat_araligi(p_hizmet IN VARCHAR2, p_en_az OUT NUMBER, p_en_cok OUT NUMBER) IS
BEGIN
  SELECT MIN(fiyat), MAX(fiyat) INTO p_en_az, p_en_cok FROM tarife;
END;
/
yanlis: İki değer ters: `INTO` sırası `SELECT` sırasıyla aynı olmalı.
CREATE OR REPLACE PROCEDURE fiyat_araligi(p_hizmet IN VARCHAR2, p_en_az OUT NUMBER, p_en_cok OUT NUMBER) IS
BEGIN
  SELECT MIN(fiyat), MAX(fiyat) INTO p_en_cok, p_en_az FROM tarife WHERE hizmet = p_hizmet;
END;
/
```
