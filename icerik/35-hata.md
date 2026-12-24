---
no: 35
ad: Hata yönetimi
kisim: 5
ozet: EXCEPTION, kendi hatanı üretmek, hatayı yutmamak, nerede çıktığını bulmak.
---
Blokta bir satır patlarsa gerisi çalışmaz, blok orada biter. `EXCEPTION` kısmı "patlarsa buraya gel" demenin yolu.

```iz Hata olunca nereye gidilir?
DECLARE
  v_ad calisan.ad%TYPE;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Arıyorum'); --@ v_ad | Her şey yolunda.
  SELECT ad INTO v_ad FROM calisan --@< v_ad | Bu komut hata verecek: 999 numaralı çalışan yok.
  WHERE  calisan_id = 999;
  DBMS_OUTPUT.PUT_LINE('Buldum: ' || v_ad);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE('Öyle biri yok'); --@ v_ad | "Buldum" satırı atlandı. Doğrudan uygun `WHEN` dalına geldik.
END;
```

Hata yakalandıktan sonra kaldığı yere **dönmez**. Blok biter, bloğu çağıran kod kaldığı yerden devam eder. Döngünün içinde "bu satır hatalıysa atla, sıradakine geç" istiyorsan döngünün **içine** ayrı bir blok koyarsın:

```plsql
DECLARE
  v_ad calisan.ad%TYPE;
BEGIN
  FOR i IN 121 .. 126 LOOP
    BEGIN
      SELECT ad INTO v_ad FROM calisan WHERE calisan_id = i;
      DBMS_OUTPUT.PUT_LINE(i || ' ' || v_ad);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        DBMS_OUTPUT.PUT_LINE(i || ' yok, geçiyorum');
    END;
  END LOOP;
END;
```

## Adı olan hatalar

| Ad | Ne zaman? |
|---|---|
| `NO_DATA_FOUND` | `SELECT INTO` hiç satır bulamadı |
| `TOO_MANY_ROWS` | `SELECT INTO` birden çok satır buldu |
| `DUP_VAL_ON_INDEX` | Tekil olması gereken değer zaten var |
| `ZERO_DIVIDE` | Sıfıra bölme |
| `VALUE_ERROR` | Değer değişkene sığmadı ya da çevrilemedi |
| `INVALID_NUMBER` | SQL içinde metin sayıya çevrilemedi |

Oracle'ın binlerce hatası var, yalnızca yirmi kadarının adı var. Adı olmayana sen ad verirsin:

```plsql
DECLARE
  e_bagli_kayit EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_bagli_kayit, -2292);
BEGIN
  DELETE FROM sube WHERE sube_id = 4;
EXCEPTION
  WHEN e_bagli_kayit THEN
    DBMS_OUTPUT.PUT_LINE('Bu şubenin çalışanları ve kargoları var, silinemez');
END;
```

## Kendi hatanı üretmek

Oracle için geçerli ama **senin işin** için yanlış durumlar vardır. O zaman hatayı sen çıkarırsın:

```plsql hata
DECLARE
  v_agirlik NUMBER := 130;
BEGIN
  IF v_agirlik > 100 THEN
    RAISE_APPLICATION_ERROR(-20001, 'Ağırlık 100 kilodan fazla olamaz, gelen: ' || v_agirlik);
  END IF;
END;
```

Numara -20000 ile -20999 arasında olmalı, bu aralık sana ayrılmış. Uygulama bu numaraya bakıp kullanıcıya doğru mesajı gösterir.

## WHEN OTHERS: en tehlikeli satır

`WHEN OTHERS` "adını saymadığım bütün hatalar" demek. Doğru kullanımı kaydetmek ve hatayı **yeniden fırlatmaktır**:

```plsql hata
BEGIN
  INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
  VALUES (4, 'Moda', 'İstanbul', 'Marmara', SYSDATE);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('Kod  : ' || SQLCODE);
    DBMS_OUTPUT.PUT_LINE('Mesaj: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE('Yer  : ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    RAISE;
END;
```

- `SQLCODE` numarayı, `SQLERRM` mesajı verir.
- `FORMAT_ERROR_BACKTRACE` hatanın **hangi satırda** çıktığını söyler. Bunu yazdırmayan hata kaydı yarım kayıttır.
- `RAISE` tek başına yazılınca yakaladığın hatayı olduğu gibi yukarı gönderir.

> [!is] `WHEN OTHERS THEN NULL`
> İş yerinde bulacağın en pahalı satır budur. Anlamı: "ne hata olursa olsun, sus." Kayıt eklenmemiştir, kimse bilmez, üç ay sonra rakamlar tutmaz ve hiçbir yerde iz yoktur. Yalnızca **beklediğin** hatayı adıyla yakala, gerisini bırak patlasın.

## Hata olunca yarım kalan iş

Çalıştırdığın blok hatayla biterse, yani hatayı hiçbir `EXCEPTION` yakalamazsa, Oracle o bloğun yaptığı her şeyi geri alır. Ama hatayı **yakalarsan** geri almaz, sen "hallettim" demiş olursun:

```plsql
BEGIN
  INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
  VALUES (50, 'Deneme', 'Bolu', 'Karadeniz', SYSDATE);

  INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
  VALUES (4, 'Moda', 'İstanbul', 'Marmara', SYSDATE);
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    DBMS_OUTPUT.PUT_LINE('İkincisi zaten vardı');
END;
```

```sql
SELECT sube_id, ad FROM sube WHERE sube_id = 50;

ROLLBACK;
```

İlk `INSERT` duruyor. Hatayı içteki blok değil de onu saran blok yakalasa da sonuç değişmez. İçteki blok yarıda kalır, ama o ana kadar eklediği satır yerinde durur:

```plsql
BEGIN
  BEGIN
    INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
    VALUES (51, 'Deneme 2', 'Düzce', 'Karadeniz', SYSDATE);

    INSERT INTO sube (sube_id, ad, sehir, bolge, acilis)
    VALUES (4, 'Moda', 'İstanbul', 'Marmara', SYSDATE);
  END;
EXCEPTION
  WHEN DUP_VAL_ON_INDEX THEN
    DBMS_OUTPUT.PUT_LINE('Dıştaki blok yakaladı');
END;
```

```sql
SELECT sube_id, ad FROM sube WHERE sube_id = 51;

ROLLBACK;
```

Yani bakılacak yer blokların iç içe oluşu değil, hatanın sana kadar gelip gelmediğidir. İki `INSERT` birlikte olmalıysa `EXCEPTION` kısmında `ROLLBACK` (ya da baştaki bir `SAVEPOINT`'e dönüş) yazman gerekir.

## Hata nereye kadar çıkar?

Bir blokta yakalanmayan hata, onu saran bloğa çıkar. Orada da yakalanmazsa bir üste. En dışta da yoksa ekrana. Şuna dikkat: `DECLARE` kısmında çıkan hatayı aynı bloğun `EXCEPTION`'ı **yakalayamaz**:

```plsql
BEGIN
  DECLARE
    v_kisa VARCHAR2(3) := 'Uzun metin';
  BEGIN
    NULL;
  EXCEPTION
    WHEN VALUE_ERROR THEN
      DBMS_OUTPUT.PUT_LINE('İçeride yakalandı');
  END;
EXCEPTION
  WHEN VALUE_ERROR THEN
    DBMS_OUTPUT.PUT_LINE('Dışarıda yakalandı');
END;
```

```tahmin
İçteki blokta `NO_DATA_FOUND` çıktı ve içteki `EXCEPTION` onu yakaladı. Dıştaki blok ne yapar?
- O da `EXCEPTION` kısmına gider
* Hiçbir şey olmamış gibi, içteki bloktan sonraki satırdan devam eder
- Durur
> Yakalanan hata biter. Dıştakinin haberi bile olmaz. Haberi olsun istiyorsan içeride `RAISE` yazarsın.
```

```alistirma 35.1 Güvenli arama
`sube_adi_yaz` adında bir prosedür yaz: `p_sube` numarasını alsın, şubenin adını yazsın. Böyle bir şube yoksa hata vermek yerine `99 numaralı şube yok` yazsın.
tur: NESNE
nesne: sube_adi_yaz
ipucu: `SELECT INTO` satır bulamazsa hata fırlatır. O hatanın hazır bir adı var, onu yakala.
ipucu: `EXCEPTION WHEN NO_DATA_FOUND THEN` altında `p_sube || ' numaralı şube yok'` yaz.
baslangic:
CREATE OR REPLACE PROCEDURE sube_adi_yaz(p_sube IN NUMBER) IS
  v_ad sube.ad%TYPE;
BEGIN

END;
/
cozum:
CREATE OR REPLACE PROCEDURE sube_adi_yaz(p_sube IN NUMBER) IS
  v_ad sube.ad%TYPE;
BEGIN
  SELECT ad INTO v_ad FROM sube WHERE sube_id = p_sube;
  DBMS_OUTPUT.PUT_LINE(v_ad);
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    DBMS_OUTPUT.PUT_LINE(p_sube || ' numaralı şube yok');
END;
/
test:
DECLARE
  v_satir VARCHAR2(400); v_durum INTEGER;
BEGIN
  DBMS_OUTPUT.DISABLE; DBMS_OUTPUT.ENABLE(20000);
  sube_adi_yaz(6);
  DBMS_OUTPUT.GET_LINE(v_satir, v_durum);
  esit('6 için yazılan', v_satir, 'Çankaya');
  sube_adi_yaz(99);
  DBMS_OUTPUT.GET_LINE(v_satir, v_durum);
  esit('99 için yazılan', v_satir, '99 numaralı şube yok');
  sube_adi_yaz(42);
  DBMS_OUTPUT.GET_LINE(v_satir, v_durum);
  esit('42 için yazılan', v_satir, '42 numaralı şube yok');
END;
yanlis: Şube yokken hata çıkıyor.
CREATE OR REPLACE PROCEDURE sube_adi_yaz(p_sube IN NUMBER) IS
  v_ad sube.ad%TYPE;
BEGIN
  SELECT ad INTO v_ad FROM sube WHERE sube_id = p_sube;
  DBMS_OUTPUT.PUT_LINE(v_ad);
END;
/
yanlis: Mesajda numara sabit yazılmış. Gelen numarayı (`p_sube`) kullan.
CREATE OR REPLACE PROCEDURE sube_adi_yaz(p_sube IN NUMBER) IS
  v_ad sube.ad%TYPE;
BEGIN
  SELECT ad INTO v_ad FROM sube WHERE sube_id = p_sube;
  DBMS_OUTPUT.PUT_LINE(v_ad);
EXCEPTION
  WHEN NO_DATA_FOUND THEN DBMS_OUTPUT.PUT_LINE('99 numaralı şube yok');
END;
/
```

```alistirma 35.2 Kuralı koru
`ucret_degistir` adında bir prosedür yaz: `p_gonderi` ve `p_ucret` alsın.
- Yeni ücret 0 ya da daha küçükse ya da boşsa `-20010` numaralı hata versin.
- Kargo teslim edilmişse (`TESLIM`) `-20011` numaralı hata versin.
- Böyle bir kargo yoksa `-20012` numaralı hata versin.
- Yoksa `gonderi.ucret`'i değiştirsin. `COMMIT` yazma.
tur: NESNE
nesne: ucret_degistir
ipucu: Önce ücreti denetle, sonra kargoyu oku, sonra durumuna bak, en son güncelle. Kargo yoksa `SELECT INTO` kendiliğinden hata verir.
ipucu: `p_ucret` boşsa `p_ucret <= 0` "bilinmiyor" çıkar: `IF p_ucret IS NULL OR p_ucret <= 0 THEN RAISE_APPLICATION_ERROR(-20010, ...)`. Kargo yoksa `WHEN NO_DATA_FOUND`.
cozum:
CREATE OR REPLACE PROCEDURE ucret_degistir(p_gonderi IN NUMBER, p_ucret IN NUMBER) IS
  v_durum gonderi.durum%TYPE;
BEGIN
  IF p_ucret IS NULL OR p_ucret <= 0 THEN
    RAISE_APPLICATION_ERROR(-20010, 'Ücret 0''dan büyük olmalı');
  END IF;

  SELECT durum INTO v_durum FROM gonderi WHERE gonderi_id = p_gonderi;

  IF v_durum = 'TESLIM' THEN
    RAISE_APPLICATION_ERROR(-20011, 'Teslim edilmiş kargonun ücreti değişmez');
  END IF;

  UPDATE gonderi SET ucret = p_ucret WHERE gonderi_id = p_gonderi;
EXCEPTION
  WHEN NO_DATA_FOUND THEN
    RAISE_APPLICATION_ERROR(-20012, p_gonderi || ' numaralı kargo yok');
END;
/
test:
hata_bekle('0 ücret', 'BEGIN ucret_degistir(1060, 0); END;', -20010);
---
hata_bekle('Boş ücret', 'BEGIN ucret_degistir(1060, NULL); END;', -20010);
---
hata_bekle('Teslim edilmiş kargo', 'BEGIN ucret_degistir(1001, 500); END;', -20011);
---
hata_bekle('Olmayan kargo', 'BEGIN ucret_degistir(9999, 500); END;', -20012);
---
ucret_degistir(1060, 512);
esit('1060 numaralı kargonun yeni ücreti', say('SELECT ucret FROM gonderi WHERE gonderi_id = 1060'), 512);
esit('Aynı ücrete geçen başka kargo', say('SELECT COUNT(*) FROM gonderi WHERE ucret = 512 AND gonderi_id <> 1060'), 0);
---
ucret_degistir(1060, 0.5);
esit('50 kuruşluk ücret geçerli olmalı', say('SELECT ucret FROM gonderi WHERE gonderi_id = 1060'), 0.5);
yanlis: Boş ücret kontrolden kaçıyor: `NULL <= 0` doğru çıkmaz.
CREATE OR REPLACE PROCEDURE ucret_degistir(p_gonderi IN NUMBER, p_ucret IN NUMBER) IS
  v_durum gonderi.durum%TYPE;
BEGIN
  IF p_ucret <= 0 THEN RAISE_APPLICATION_ERROR(-20010, 'x'); END IF;
  SELECT durum INTO v_durum FROM gonderi WHERE gonderi_id = p_gonderi;
  IF v_durum = 'TESLIM' THEN RAISE_APPLICATION_ERROR(-20011, 'x'); END IF;
  UPDATE gonderi SET ucret = p_ucret WHERE gonderi_id = p_gonderi;
EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20012, 'x');
END;
/
yanlis: `WHERE` yok, bütün kargoların ücreti değişiyor.
CREATE OR REPLACE PROCEDURE ucret_degistir(p_gonderi IN NUMBER, p_ucret IN NUMBER) IS
  v_durum gonderi.durum%TYPE;
BEGIN
  IF NVL(p_ucret, 0) <= 0 THEN RAISE_APPLICATION_ERROR(-20010, 'x'); END IF;
  SELECT durum INTO v_durum FROM gonderi WHERE gonderi_id = p_gonderi;
  IF v_durum = 'TESLIM' THEN RAISE_APPLICATION_ERROR(-20011, 'x'); END IF;
  UPDATE gonderi SET ucret = p_ucret;
EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20012, 'x');
END;
/
```
