---
no: 32
ad: IF, CASE ve döngüler
kisim: 5
ozet: Karar vermek ve tekrar etmek. LOOP, WHILE, FOR, EXIT, CONTINUE.
---
Blokların içinde iki şey daha gerekir: "şu olursa bunu yap" ve "bunu tekrar tekrar yap".

## IF

```plsql
DECLARE
  v_desi  NUMBER := 18;
  v_boy   VARCHAR2(10);
BEGIN
  IF v_desi <= 5 THEN
    v_boy := 'küçük';
  ELSIF v_desi <= 15 THEN
    v_boy := 'orta';
  ELSE
    v_boy := 'büyük';
  END IF;

  DBMS_OUTPUT.PUT_LINE(v_desi || ' desi: ' || v_boy);
END;
```

Yazılışa dikkat: `ELSIF` tek kelime ve ortada `E` yok, `END IF` iki kelime. İlk doğru çıkan dal çalışır, gerisine bakılmaz.

> [!dikkat] NULL ile IF
> Koşul `NULL` çıkarsa `ELSE` dalı çalışır. `IF v_prim > 0 THEN 'var' ELSE 'yok'` yazdığında `v_prim` boşsa "yok" der. Bu bazen istediğin şeydir, bazen değildir. Ayrı davranmak istiyorsan önce `IF v_prim IS NULL` diye sor.

## CASE

SQL'de öğrendiğin `CASE` ([[8]]. bölüm) burada da var, değer üretir. Ek olarak **komut** olarak da kullanılır, o zaman `END CASE` ile biter:

```plsql
DECLARE
  v_durum gonderi.durum%TYPE;
BEGIN
  SELECT durum INTO v_durum FROM gonderi WHERE gonderi_id = 1050;

  CASE v_durum
    WHEN 'TESLIM' THEN DBMS_OUTPUT.PUT_LINE('Kargo yerinde');
    WHEN 'IADE'   THEN DBMS_OUTPUT.PUT_LINE('Kargo geri döndü');
    ELSE               DBMS_OUTPUT.PUT_LINE('Kargo yolda: ' || v_durum);
  END CASE;
END;
```

Aradaki fark: komut olan `CASE`'te hiçbir dal tutmaz ve `ELSE` de yoksa hata alırsın (`ORA-06592`). Değer üreten `CASE` ise sessizce `NULL` verir.

{23ai+} PL/SQL'de basit `CASE` artık karşılaştırma da alıyor, `v_desi`'yi tekrar tekrar yazmazsın:

```plsql
DECLARE
  v_desi NUMBER := 18;
BEGIN
  DBMS_OUTPUT.PUT_LINE(
    CASE v_desi
      WHEN < 6            THEN 'küçük'
      WHEN BETWEEN 6 AND 15 THEN 'orta'
      WHEN IS NULL        THEN 'ölçülmemiş'
      ELSE 'büyük'
    END);
END;
```

## FOR: kaç kere döneceğini biliyorsan

```iz 1'den 4'e
DECLARE
  v_toplam NUMBER := 0;
BEGIN
  FOR i IN 1 .. 4 LOOP --@ i, v_toplam | `i` kendiliğinden tanımlanır ve her turda bir artar.
    v_toplam := v_toplam + i; --@ i, v_toplam | Toplama eklendi.
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Toplam ' || v_toplam); --@ v_toplam | Döngü bitti. `i` artık yok, yalnızca döngünün içinde yaşıyordu.
END;
```

- `FOR i IN REVERSE 1 .. 4` geriye doğru gider. Sınırlar yine küçükten büyüğe yazılır.
- `i`'ye değer atayamazsın.
- `FOR i IN 5 .. 1` hiç dönmez, hata da vermez.

{21c+} Adım vermek ve birden çok aralık yazmak da olur:

```plsql
BEGIN
  FOR i IN 0 .. 20 BY 5 LOOP
    DBMS_OUTPUT.PUT(i || ' ');
  END LOOP;
  DBMS_OUTPUT.NEW_LINE;

  FOR i IN 1 .. 3, 10, 98 .. 100 LOOP
    DBMS_OUTPUT.PUT(i || ' ');
  END LOOP;
  DBMS_OUTPUT.NEW_LINE;
END;
```

`PUT` satırı bitirmeden yazar, `NEW_LINE` bitirir.

## WHILE: koşul doğru oldukça

```plsql
DECLARE
  v_borc NUMBER := 1000;
  v_ay   PLS_INTEGER := 0;
BEGIN
  WHILE v_borc > 0 LOOP
    v_ay   := v_ay + 1;
    v_borc := v_borc - 300;
    DBMS_OUTPUT.PUT_LINE(v_ay || '. ay sonunda kalan: ' || GREATEST(v_borc, 0));
  END LOOP;
END;
```

Koşul **başta** kontrol edilir, ilk seferde yanlışsa hiç dönmez.

## LOOP: ortasından çıkmak

```iz Bir üst şube, bir üst şube daha
DECLARE
  v_id   sube.sube_id%TYPE := 9;
  v_ad   sube.ad%TYPE;
  v_ust  sube.ust_sube_id%TYPE;
BEGIN
  LOOP
    SELECT ad, ust_sube_id INTO v_ad, v_ust FROM sube WHERE sube_id = v_id; --@ v_id, v_ad, v_ust | Şubeyi ve üstünün numarasını oku.
    DBMS_OUTPUT.PUT_LINE(v_ad); --@ v_id, v_ad, v_ust | Adını yaz.
    EXIT WHEN v_ust IS NULL; --@ v_id, v_ad, v_ust | Üstü yoksa döngüden çık. Varsa aşağı devam.
    v_id := v_ust; --@ v_id, v_ad, v_ust | Sıradaki şube artık üst şube.
  END LOOP;
END;
```

`EXIT WHEN` koşulu yazmayı unutursan döngü **hiç bitmez**. Böyle bir durumda DBeaver'da çalışan komutu iptal etmen gerekir.

`CONTINUE WHEN ...` ise "bu turun kalanını atla, sıradakine geç" der:

```plsql
BEGIN
  FOR i IN 1 .. 6 LOOP
    CONTINUE WHEN MOD(i, 2) = 0;
    DBMS_OUTPUT.PUT_LINE(i || ' tek');
  END LOOP;
END;
```

> [!is] Döngüyle SQL'in işini yapma
> "Bütün kuryelere zam" için önce `calisan`'ı döngüyle gezip tek tek `UPDATE` yazan kod çok görürsün. Tek bir `UPDATE ... WHERE gorev = 'Kurye'` hem daha kısa hem kat kat hızlı. Döngüye başlamadan önce sor: bunu tek SQL ile yapabilir miyim? ([[40]]. bölümde ölçeceğiz.)

```tahmin
Şu döngü kaç satır yazar?
~~~
FOR i IN 5 .. 2 LOOP
  DBMS_OUTPUT.PUT_LINE(i);
END LOOP;
~~~
* Hiç
- 4
- Hata verir
> İlk sınır ikincisinden büyükse döngü hiç dönmez. Geriye saymak için `FOR i IN REVERSE 2 .. 5` yazılır.
```

```alistirma 32.1 Fiyat cetveli
5'ten 30'a kadar beşer beşer desiler için bir cetvel yaz: 5'e kadar (5 dahil) `95`, 15'e kadar `140`, sonrası `210`. Her satır şöyle olsun: `5 desi: 95 TL`.
ipucu: Döngü 6 kere dönsün, desiyi döngü sayısından hesapla. Fiyatı `IF` ile seç, küçük sınırdan başla.
ipucu: `FOR i IN 1 .. 6 LOOP`, desi `i * 5`. Koşullar `<= 5`, `ELSIF ... <= 15`, `ELSE`.
tur: CIKTI
nesne: odev_32_1
cozum:
CREATE OR REPLACE PROCEDURE odev_32_1 IS
  v_desi  NUMBER;
  v_fiyat NUMBER;
BEGIN
  FOR i IN 1 .. 6 LOOP
    v_desi := i * 5;
    IF v_desi <= 5 THEN
      v_fiyat := 95;
    ELSIF v_desi <= 15 THEN
      v_fiyat := 140;
    ELSE
      v_fiyat := 210;
    END IF;
    DBMS_OUTPUT.PUT_LINE(v_desi || ' desi: ' || v_fiyat || ' TL');
  END LOOP;
END;
/
yanlis: Sınırlar dışarıda kalmış: "5'e kadar (5 dahil)" için `<=` gerekir.
CREATE OR REPLACE PROCEDURE odev_32_1 IS
  v_fiyat NUMBER;
BEGIN
  FOR i IN 1 .. 6 LOOP
    IF i * 5 < 5 THEN v_fiyat := 95; ELSIF i * 5 < 15 THEN v_fiyat := 140; ELSE v_fiyat := 210; END IF;
    DBMS_OUTPUT.PUT_LINE(i * 5 || ' desi: ' || v_fiyat || ' TL');
  END LOOP;
END;
/
dogru: `CASE` ve sabit adımla da yazılır.
CREATE OR REPLACE PROCEDURE odev_32_1 IS
BEGIN
  FOR i IN 1 .. 6 LOOP
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(i * 5) || ' desi: ' || CASE WHEN i = 1 THEN 95 WHEN i <= 3 THEN 140 ELSE 210 END || ' TL');
  END LOOP;
END;
/
```

```alistirma 32.2 Yöneticiler zinciri
111 numaralı çalışandan başla, en tepedeki yöneticiye kadar çık. Her adımda `Murat Tez (Kurye)` biçiminde bir satır yaz.
ipucu: Bölümdeki şube örneğinin aynısı. Kaç adım süreceğini bilmiyorsun, yöneticisi olmayan kişiye gelince dur.
ipucu: Döngünün içinde satırı oku, yaz, `EXIT WHEN r.yonetici_id IS NULL;` de, sonra numarayı yöneticinin numarasıyla değiştir.
tur: CIKTI
nesne: odev_32_2
cozum:
CREATE OR REPLACE PROCEDURE odev_32_2 IS
  r    calisan%ROWTYPE;
  v_id calisan.calisan_id%TYPE := 111;
BEGIN
  LOOP
    SELECT * INTO r FROM calisan WHERE calisan_id = v_id;
    DBMS_OUTPUT.PUT_LINE(r.ad || ' ' || r.soyad || ' (' || r.gorev || ')');
    EXIT WHEN r.yonetici_id IS NULL;
    v_id := r.yonetici_id;
  END LOOP;
END;
/
yanlis: En tepedeki yönetici eksik: çıkış koşulu yazdırmadan önce geliyor.
CREATE OR REPLACE PROCEDURE odev_32_2 IS
  r calisan%ROWTYPE; v_id NUMBER := 111;
BEGIN
  LOOP
    SELECT * INTO r FROM calisan WHERE calisan_id = v_id;
    EXIT WHEN r.yonetici_id IS NULL;
    DBMS_OUTPUT.PUT_LINE(r.ad || ' ' || r.soyad || ' (' || r.gorev || ')');
    v_id := r.yonetici_id;
  END LOOP;
END;
/
```

```alistirma 32.3 Kaç ayda kapanır?
Aylık 5000 liradan başlayan ve her ay 500 lira artan taksitlerle 40000 liralık bir borç kapatılıyor. Her ay için `1. ay: 5000 ödendi, 35000 kaldı` yaz. Son ay kalan borçtan fazlası ödenmez.
ipucu: Kalan borç 0 olana kadar dön. Her turda ne ödendiğini bul, kalandan düş, yaz, taksiti artır. Son ay taksit kalandan büyük olabilir.
ipucu: `WHILE v_kalan > 0 LOOP`, ödenen `LEAST(v_taksit, v_kalan)`, sonda `v_taksit := v_taksit + 500`.
tur: CIKTI
nesne: odev_32_3
cozum:
CREATE OR REPLACE PROCEDURE odev_32_3 IS
  v_kalan  NUMBER := 40000;
  v_taksit NUMBER := 5000;
  v_odenen NUMBER;
  v_ay     PLS_INTEGER := 0;
BEGIN
  WHILE v_kalan > 0 LOOP
    v_ay     := v_ay + 1;
    v_odenen := LEAST(v_taksit, v_kalan);
    v_kalan  := v_kalan - v_odenen;
    DBMS_OUTPUT.PUT_LINE(v_ay || '. ay: ' || v_odenen || ' ödendi, ' || v_kalan || ' kaldı');
    v_taksit := v_taksit + 500;
  END LOOP;
END;
/
yanlis: Son ay kalan borçtan fazlası ödeniyor, kalan eksiye düşüyor.
CREATE OR REPLACE PROCEDURE odev_32_3 IS
  v_kalan NUMBER := 40000; v_taksit NUMBER := 5000; v_ay PLS_INTEGER := 0;
BEGIN
  WHILE v_kalan > 0 LOOP
    v_ay := v_ay + 1;
    v_kalan := v_kalan - v_taksit;
    DBMS_OUTPUT.PUT_LINE(v_ay || '. ay: ' || v_taksit || ' ödendi, ' || v_kalan || ' kaldı');
    v_taksit := v_taksit + 500;
  END LOOP;
END;
/
```
