---
no: 37
ad: Paket
kisim: 5
ozet: İlgili prosedür ve fonksiyonları tek çatı altında toplamak. Dışarıya açık yüz, içeride saklı iş.
---
Yüz tane prosedürü tek tek kaydedersen altı ay sonra hangisi neydi bilemezsin. **Paket**, birbiriyle ilgili prosedür, fonksiyon, tip ve sabitleri tek adın altında toplar. İş yerindeki Oracle kodunun çoğunu paketlerin içinde bulursun.

Paket iki parçadır:

```cizim Vitrin ve mutfak
boyut: 720 260
kap: 20 20 300 220 k1 | Paket başlığı (spec)
kap: 400 20 300 220 k2 | Paket gövdesi (body)
kutu: a 45 65 250 bos | FUNCTION ucret(…) | dışarıdan çağrılır
kutu: b 45 145 250 bos | PROCEDURE kaydet(…) | dışarıdan çağrılır
kutu: c 425 65 250 bos | ucret ve kaydet kodu
kutu: d 425 145 250 g3 | PROCEDURE kontrol_et | yalnızca içeriden çağrılır
ok: a c
ok: b c
```

- **Başlık (spec)** vitrindir: dışarıdan neler çağrılabilir, hangi parametrelerle.
- **Gövde (body)** mutfaktır: kodun kendisi. Başlıkta adı geçmeyenler **özeldir**, dışarıdan görünmez.

```plsql
CREATE OR REPLACE PACKAGE kargo AS
  c_kurumsal_indirim CONSTANT NUMBER := 0.10;

  e_tarife_yok EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_tarife_yok, -20100);

  FUNCTION ucret(
    p_hizmet  IN tarife.hizmet%TYPE,
    p_desi    IN NUMBER,
    p_musteri IN musteri.musteri_id%TYPE DEFAULT NULL
  ) RETURN NUMBER;

  PROCEDURE durum_yaz(p_takip IN gonderi.takip_no%TYPE);
END kargo;
/
```

```plsql
CREATE OR REPLACE PACKAGE BODY kargo AS

  FUNCTION kurumsal_mi(p_musteri IN NUMBER) RETURN BOOLEAN IS
    v_tip musteri.tip%TYPE;
  BEGIN
    SELECT tip INTO v_tip FROM musteri WHERE musteri_id = p_musteri;
    RETURN v_tip = 'KURUMSAL';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN RETURN FALSE;
  END;

  FUNCTION ucret(
    p_hizmet  IN tarife.hizmet%TYPE,
    p_desi    IN NUMBER,
    p_musteri IN musteri.musteri_id%TYPE DEFAULT NULL
  ) RETURN NUMBER IS
    v_fiyat tarife.fiyat%TYPE;
  BEGIN
    SELECT fiyat INTO v_fiyat
    FROM   tarife
    WHERE  hizmet = p_hizmet AND p_desi BETWEEN desi_alt AND desi_ust;

    IF kurumsal_mi(p_musteri) THEN
      v_fiyat := v_fiyat * (1 - c_kurumsal_indirim);
    END IF;
    RETURN v_fiyat;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20100, p_hizmet || ' için ' || p_desi || ' desi tarifede yok');
  END;

  PROCEDURE durum_yaz(p_takip IN gonderi.takip_no%TYPE) IS
    v_durum gonderi.durum%TYPE;
  BEGIN
    SELECT durum INTO v_durum FROM gonderi WHERE takip_no = p_takip;
    DBMS_OUTPUT.PUT_LINE(p_takip || ': ' || v_durum);
  END;

END kargo;
/
```

Çağırırken önce paketin adı, sonra nokta:

```plsql
BEGIN
  DBMS_OUTPUT.PUT_LINE(kargo.ucret('HIZLI', 8));
  DBMS_OUTPUT.PUT_LINE(kargo.ucret('HIZLI', 8, 1));
  kargo.durum_yaz('LK2600418');
  DBMS_OUTPUT.PUT_LINE(kargo.ucret('AYNI_GUN', 40));
EXCEPTION
  WHEN kargo.e_tarife_yok THEN
    DBMS_OUTPUT.PUT_LINE('Aynı gün hizmeti bu boyda yok');
END;
```

`DBMS_OUTPUT.PUT_LINE` yazarken aslında hep paket kullanıyordun: `DBMS_OUTPUT` paket, `PUT_LINE` içindeki prosedür.

SQL'in içinde de çalışır:

```sql
SELECT hizmet, desi_alt, kargo.ucret(hizmet, desi_alt, 1) AS kurumsal_fiyat
FROM   tarife
WHERE  hizmet = 'STANDART'
ORDER  BY desi_alt;
```

Özel fonksiyonu dışarıdan çağıramazsın:

```plsql hata
BEGIN
  IF kargo.kurumsal_mi(1) THEN
    DBMS_OUTPUT.PUT_LINE('Kurumsal');
  END IF;
END;
```

## Neden bu kadar yaygın?

- **Düzen.** Kargo ile ilgili her şey `kargo.` yazınca karşında.
- **Gizleme.** Gövdedeki yardımcıları istediğin gibi değiştirirsin, dışarıda kimse etkilenmez.
- **Kırılmama.** Yalnızca gövdeyi değiştirirsen, paketi kullanan diğer kodlar yeniden derlenmez. Tek tek prosedürlerde değişiklik zincirleme gider.
- **Aynı adın iki hali.** Aşağıda.

## Aynı ad, farklı parametre

Bir paketin içinde aynı adlı iki fonksiyon olabilir, parametreleri farklıysa. Buna **overloading** denir. `TO_CHAR`'ın hem tarih hem sayı alması gibi:

```plsql
CREATE OR REPLACE PACKAGE musteri_bul AS
  FUNCTION adi(p_id    IN NUMBER)   RETURN VARCHAR2;
  FUNCTION adi(p_takip IN VARCHAR2) RETURN VARCHAR2;
END musteri_bul;
/

CREATE OR REPLACE PACKAGE BODY musteri_bul AS
  FUNCTION adi(p_id IN NUMBER) RETURN VARCHAR2 IS
    v_ad musteri.ad%TYPE;
  BEGIN
    SELECT ad INTO v_ad FROM musteri WHERE musteri_id = p_id;
    RETURN v_ad;
  END;

  FUNCTION adi(p_takip IN VARCHAR2) RETURN VARCHAR2 IS
    v_id NUMBER;
  BEGIN
    SELECT gonderen_id INTO v_id FROM gonderi WHERE takip_no = p_takip;
    RETURN adi(v_id);
  END;
END musteri_bul;
/
```

```sql
SELECT musteri_bul.adi(8), musteri_bul.adi('LK2600418') FROM dual;
```

## Paketin hafızası

Başlıkta ya da gövdenin tepesinde tanımlanan değişken, **oturum boyunca** değerini korur:

```plsql
CREATE OR REPLACE PACKAGE sayac_paketi AS
  PROCEDURE artir;
END;
/

CREATE OR REPLACE PACKAGE BODY sayac_paketi AS
  g_adet PLS_INTEGER := 0;

  PROCEDURE artir IS
  BEGIN
    g_adet := g_adet + 1;
    DBMS_OUTPUT.PUT_LINE('Bu oturumda ' || g_adet || '. çağrı');
  END;
END;
/
```

```plsql
BEGIN
  sayac_paketi.artir;
  sayac_paketi.artir;
END;
```

```plsql
BEGIN
  sayac_paketi.artir;
END;
```

İkinci blok kaldığı yerden devam etti. Her oturumun hafızası ayrıdır, sen 3'teyken başkası 1'den başlar.

> [!is] ORA-04068
> Sen paketi kullanırken biri gövdeyi değiştirip derlerse senin oturumundaki hafıza çöpe gider ve bir sonraki çağrın `ORA-04068: existing state of packages has been discarded` der. Bir kere daha çağırınca düzelir. Web uygulamalarında oturumlar havuzda paylaşıldığı için paket değişkenine kullanıcıya özel bilgi koymak ayrıca tehlikelidir: bir sonraki istekte başkasının bilgisi çıkabilir.

```tahmin
Paketin gövdesinde bir fonksiyon yazdın ama başlığa eklemedin. Ne olur?
- Paket derlenmez
* Derlenir, fonksiyon yalnızca paketin içinden çağrılabilir
- Fonksiyon herkese açık olur
> Buna **özel** (private) fonksiyon denir ve çoğu zaman istediğin şeydir. Tersi olursa, yani başlıkta söz verip gövdede yazmazsan, gövde derlenmez.
```

```alistirma 37.1 İlk paketin
`sube_araci` adında bir paket yaz. İçinde iki fonksiyon olsun:
- `ekip_sayisi(p_sube)`: o şubede hâlâ çalışan kişi sayısı
- `ciro(p_sube)`: o şubeden çıkan kargoların toplam ücreti. Hiç kargo yoksa `NULL` değil 0.
tur: NESNE
nesne: sube_araci
ipucu: Paketin iki parçası var: tanımda yalnızca başlıklar, gövdede iki fonksiyonun içi. Kargosu olmayan şubede `SUM` boş döner.
ipucu: Gövdede `COUNT(*)` için `ayrilis IS NULL` koşulu, ciro için `NVL(SUM(ucret), 0)`.
baslangic:
CREATE OR REPLACE PACKAGE sube_araci AS
  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER;
  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER;
END sube_araci;
/
CREATE OR REPLACE PACKAGE BODY sube_araci AS

END sube_araci;
/
cozum:
CREATE OR REPLACE PACKAGE sube_araci AS
  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER;
  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER;
END sube_araci;
/
CREATE OR REPLACE PACKAGE BODY sube_araci AS

  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER IS
    v_sayi NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v_sayi
    FROM   calisan
    WHERE  sube_id = p_sube AND ayrilis IS NULL;
    RETURN v_sayi;
  END;

  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER IS
    v_toplam NUMBER;
  BEGIN
    SELECT NVL(SUM(ucret), 0) INTO v_toplam
    FROM   gonderi
    WHERE  cikis_sube_id = p_sube;
    RETURN v_toplam;
  END;

END sube_araci;
/
test:
esit('Karşıyaka ekibi', sube_araci.ekip_sayisi(7), 3);
esit('Bütün şubelerin ekipleri toplamı', say('SELECT SUM(sube_araci.ekip_sayisi(sube_id)) FROM sube'), say('SELECT COUNT(*) FROM calisan WHERE ayrilis IS NULL'));
esit('Tepebaşı ekibi', sube_araci.ekip_sayisi(10), 0);
esit('Çankaya cirosu', sube_araci.ciro(6), 2031);
esit('Hiç kargosu olmayan Tepebaşı', sube_araci.ciro(10), 0);
yanlis: Kargosu olmayan şube için boş dönüyor.
CREATE OR REPLACE PACKAGE sube_araci AS
  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER;
  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER;
END sube_araci;
/
CREATE OR REPLACE PACKAGE BODY sube_araci AS
  FUNCTION ekip_sayisi(p_sube IN NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT COUNT(*) INTO v FROM calisan WHERE sube_id = p_sube AND ayrilis IS NULL;
    RETURN v;
  END;
  FUNCTION ciro(p_sube IN NUMBER) RETURN NUMBER IS
    v NUMBER;
  BEGIN
    SELECT SUM(ucret) INTO v FROM gonderi WHERE cikis_sube_id = p_sube;
    RETURN v;
  END;
END sube_araci;
/
```

```alistirma 37.2 Kapı bekçisi
`tarife_yonet` adında bir paket yaz. Dışarıya tek bir prosedür açık olsun: `fiyat_degistir(p_hizmet, p_desi_alt, p_fiyat)`. İçeride `kontrol_et(p_fiyat)` adlı **özel** bir prosedür olsun: fiyat boşsa, 0 ya da daha küçükse ya da 1000'den büyükse `-20200` hatası versin. `fiyat_degistir` önce onu çağırsın, sonra `tarife`'yi güncellesin. Güncellenen satır yoksa `-20201` hatası versin.
tur: NESNE
nesne: tarife_yonet
ipucu: Tanıma yalnızca `fiyat_degistir` yazılır. `kontrol_et` gövdede kalırsa dışarıdan görünmez. Gövdede, kendisini çağırandan **önce** dursun.
ipucu: `IF p_fiyat IS NULL OR p_fiyat <= 0 OR p_fiyat > 1000 THEN RAISE_APPLICATION_ERROR(-20200, ...)`. Güncellemeden sonra `IF SQL%NOTFOUND`.
cozum:
CREATE OR REPLACE PACKAGE tarife_yonet AS
  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER);
END tarife_yonet;
/
CREATE OR REPLACE PACKAGE BODY tarife_yonet AS

  PROCEDURE kontrol_et(p_fiyat IN NUMBER) IS
  BEGIN
    IF p_fiyat IS NULL OR p_fiyat <= 0 OR p_fiyat > 1000 THEN
      RAISE_APPLICATION_ERROR(-20200, 'Fiyat 0 ile 1000 arasında olmalı');
    END IF;
  END;

  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER) IS
  BEGIN
    kontrol_et(p_fiyat);

    UPDATE tarife
    SET    fiyat = p_fiyat
    WHERE  hizmet = p_hizmet AND desi_alt = p_desi_alt;

    IF SQL%NOTFOUND THEN
      RAISE_APPLICATION_ERROR(-20201, 'Tarifede böyle bir satır yok');
    END IF;
  END;

END tarife_yonet;
/
test:
tarife_yonet.fiyat_degistir('HIZLI', 0, 150);
esit('HIZLI 0-5 yeni fiyatı', say(q'[SELECT fiyat FROM tarife WHERE hizmet = 'HIZLI' AND desi_alt = 0]'), 150);
esit('Başka satır değişmemeli', say('SELECT SUM(fiyat) FROM tarife'), 2470);
---
hata_bekle('Boş fiyat', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 0, NULL); END;]', -20200);
---
hata_bekle('0 lira', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 0, 0); END;]', -20200);
---
hata_bekle('Eksi fiyat', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 0, -5); END;]', -20200);
---
hata_bekle('1001 lira', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 0, 1001); END;]', -20200);
---
tarife_yonet.fiyat_degistir('HIZLI', 0, 1000);
esit('1000 lira geçerli olmalı', say(q'[SELECT fiyat FROM tarife WHERE hizmet = 'HIZLI' AND desi_alt = 0]'), 1000);
tarife_yonet.fiyat_degistir('HIZLI', 0, 1);
esit('1 lira geçerli olmalı', say(q'[SELECT fiyat FROM tarife WHERE hizmet = 'HIZLI' AND desi_alt = 0]'), 1);
---
hata_bekle('1500 lira', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 0, 1500); END;]', -20200);
---
hata_bekle('Olmayan tarife satırı', q'[BEGIN tarife_yonet.fiyat_degistir('HIZLI', 99, 150); END;]', -20201);
---
esit('kontrol_et dışarıya kapalı olmalı', say(q'[SELECT COUNT(*) FROM user_procedures WHERE object_name = 'TARIFE_YONET' AND procedure_name = 'KONTROL_ET']'), 0);
yanlis: `kontrol_et` tanıma da yazılmış, artık herkes çağırabiliyor. Yalnızca gövdede dursun.
CREATE OR REPLACE PACKAGE tarife_yonet AS
  PROCEDURE kontrol_et(p_fiyat IN NUMBER);
  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER);
END tarife_yonet;
/
CREATE OR REPLACE PACKAGE BODY tarife_yonet AS
  PROCEDURE kontrol_et(p_fiyat IN NUMBER) IS
  BEGIN
    IF p_fiyat IS NULL OR p_fiyat <= 0 OR p_fiyat > 1000 THEN RAISE_APPLICATION_ERROR(-20200, 'x'); END IF;
  END;
  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER) IS
  BEGIN
    kontrol_et(p_fiyat);
    UPDATE tarife SET fiyat = p_fiyat WHERE hizmet = p_hizmet AND desi_alt = p_desi_alt;
    IF SQL%NOTFOUND THEN RAISE_APPLICATION_ERROR(-20201, 'x'); END IF;
  END;
END tarife_yonet;
/
yanlis: Boş fiyat kontrolden geçiyor: `NULL <= 0` ne doğru ne yanlış, "bilinmiyor". `IS NULL` ayrıca sorulmalı.
CREATE OR REPLACE PACKAGE tarife_yonet AS
  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER);
END tarife_yonet;
/
CREATE OR REPLACE PACKAGE BODY tarife_yonet AS
  PROCEDURE kontrol_et(p_fiyat IN NUMBER) IS
  BEGIN
    IF p_fiyat <= 0 OR p_fiyat > 1000 THEN RAISE_APPLICATION_ERROR(-20200, 'x'); END IF;
  END;
  PROCEDURE fiyat_degistir(p_hizmet IN VARCHAR2, p_desi_alt IN NUMBER, p_fiyat IN NUMBER) IS
  BEGIN
    kontrol_et(p_fiyat);
    UPDATE tarife SET fiyat = p_fiyat WHERE hizmet = p_hizmet AND desi_alt = p_desi_alt;
    IF SQL%NOTFOUND THEN RAISE_APPLICATION_ERROR(-20201, 'x'); END IF;
  END;
END tarife_yonet;
/
```
