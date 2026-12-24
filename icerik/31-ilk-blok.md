---
no: 31
ad: İlk PL/SQL bloğu
kisim: 5
ozet: SQL'e değişken, sıra ve karar eklemek. Blok, DBMS_OUTPUT, değişken, SELECT INTO.
---
SQL'de ne istediğini söylersin, nasıl yapılacağına Oracle karar verir. Bazen bu yetmez: "önce şunu oku, sonuca göre şunu yap, hata çıkarsa bunu yaz" dersin. Bunun için Oracle'ın içinde ayrı bir dil var: **PL/SQL**. Prosedür, fonksiyon, paket, trigger... hepsi bu dille yazılır ve hepsinin içinde aynı şey vardır: bir **blok**.

```plsql
BEGIN
  DBMS_OUTPUT.PUT_LINE('Merhaba Leylek');
END;
```

> [!dikkat] Çıktıyı göremiyor musun?
> `DBMS_OUTPUT` ekrana yazmaz, bir kutuya yazar. DBeaver'da o kutuyu açman gerekir: SQL editöründe **Ctrl+Shift+O** (Show server output console). Açık değilse blok çalışır ama hiçbir şey görmezsin. SQL*Plus'ta karşılığı `SET SERVEROUTPUT ON`.

## Bloğun üç parçası

```cizim Bir PL/SQL bloğu
boyut: 700 300
kutu: d 40 20 260 k1 | DECLARE | değişkenler | isteğe bağlı
kutu: b 40 115 260 k2 | BEGIN | yapılacak işler | zorunlu
kutu: e 40 210 260 k3 | EXCEPTION | hata olursa ne yapılsın | isteğe bağlı
yazi: 340 50 | Önce kullanacağın adları tanıtırsın
yazi: 340 145 | Komutlar yukarıdan aşağı çalışır
yazi: 340 240 | Ayrıntısı 35. bölümde
```

- Her komut `;` ile biter. `DECLARE`, `BEGIN` ve `EXCEPTION`'dan sonra `;` **gelmez**.
- Blok `END;` ile kapanır.
- Betik içinde bloktan sonraki satıra tek başına `/` koyulur. "Blok bitti, çalıştır" demektir. Bu, blok içindeki `;` işaretleriyle karışmasın diye var.

DBeaver'da imleç bloğun içindeyken **Ctrl+Enter** yeter. Bloğun yarısını çalıştırmaya kalkarsa tamamını seçip öyle çalıştır.

## Değişken

```iz Değişkenler nasıl değişir?
DECLARE
  v_ad      VARCHAR2(40) := 'Murat';
  v_paket   PLS_INTEGER  := 12;
  v_prim    NUMBER;
  c_birim   CONSTANT NUMBER := 15;
BEGIN --@ v_ad, v_paket, v_prim | Blok başlarken değişkenler hazır. Değer verilmeyen `v_prim` boş, yani `NULL`.
  v_prim := v_paket * c_birim; --@ v_ad, v_paket, v_prim | `:=` atama demek: sağdakini hesapla, soldakine koy.
  v_paket := v_paket + 1; --@ v_ad, v_paket, v_prim | `v_paket` değişti ama `v_prim` değişmedi. Atama o anda bir kere olur, bağ kurmaz.
  DBMS_OUTPUT.PUT_LINE(v_ad || ': ' || v_prim); --@ v_ad, v_paket, v_prim | Metinleri `||` birleştirir. Sayı kendiliğinden metne çevrilir.
END;
```

- `:=` atar, `=` karşılaştırır. İkisini karıştırmak en sık ilk hata.
- `CONSTANT` değişmez. Değiştirmeye kalkarsan blok hiç çalışmaz.
- Değer vermediğin değişken `NULL`'dur ve `NULL + 5` yine `NULL`'dur.
- Adın başına `v_` koymak kural değil, alışkanlık. Neden iyi bir alışkanlık olduğunu birazdan göreceksin.

## Tablodan okumak: SELECT INTO

PL/SQL içinde `SELECT` yazarsan sonucu bir yere koymak zorundasın:

```plsql
DECLARE
  v_ad     calisan.ad%TYPE;
  v_maas   calisan.maas%TYPE;
BEGIN
  SELECT ad, maas
  INTO   v_ad, v_maas
  FROM   calisan
  WHERE  calisan_id = 111;

  DBMS_OUTPUT.PUT_LINE(v_ad || ' ' || v_maas || ' alıyor');
END;
```

`calisan.ad%TYPE`, "tablodaki sütunun tipi neyse o" demek. Yarın sütun 40 harften 80 harfe çıkarsa kodun bozulmaz. Bütün satır için `%ROWTYPE` var:

```plsql
DECLARE
  r gonderi%ROWTYPE;
BEGIN
  SELECT * INTO r FROM gonderi WHERE gonderi_id = 1001;

  DBMS_OUTPUT.PUT_LINE(r.takip_no || ' ' || r.durum || ' ' || r.ucret);
END;
```

`SELECT INTO` **tam bir satır** ister. Hiç gelmezse de, birden çok gelirse de hata verir:

```plsql hata
DECLARE
  v_ad calisan.ad%TYPE;
BEGIN
  SELECT ad INTO v_ad FROM calisan WHERE sube_id = 4;
END;
```

```plsql hata
DECLARE
  v_ad calisan.ad%TYPE;
BEGIN
  SELECT ad INTO v_ad FROM calisan WHERE calisan_id = 999;
END;
```

> [!is] Sütunla aynı adı taşıyan değişken
> `DECLARE sube_id NUMBER := 4;` yazıp sorguda `WHERE sube_id = sube_id` dersen Oracle ikisini de **sütun** sanır. Koşul her satır için doğru olur ve bütün tablo gelir. Hata da almazsın. `v_sube_id` alışkanlığı tam bunun için.

```plsql
DECLARE
  sube_id NUMBER := 4;
  v_adet  NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet FROM calisan WHERE sube_id = sube_id;
  DBMS_OUTPUT.PUT_LINE('Aynı ad: ' || v_adet);
END;
```

```plsql
DECLARE
  v_sube_id NUMBER := 4;
  v_adet    NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_adet FROM calisan WHERE sube_id = v_sube_id;
  DBMS_OUTPUT.PUT_LINE('Farklı ad: ' || v_adet);
END;
```

## Doğru / yanlış

PL/SQL'de `BOOLEAN` baştan beri var. Değeri `TRUE`, `FALSE` ya da `NULL` olabilir:

```plsql
DECLARE
  v_gec BOOLEAN;
  r     gonderi%ROWTYPE;
BEGIN
  SELECT * INTO r FROM gonderi WHERE gonderi_id = 1001;
  v_gec := TRUNC(r.teslim_tarihi) > r.soz_tarihi;

  IF v_gec THEN
    DBMS_OUTPUT.PUT_LINE(r.takip_no || ' geç kaldı');
  ELSE
    DBMS_OUTPUT.PUT_LINE(r.takip_no || ' zamanında');
  END IF;
END;
```

`IF` bir sonraki bölümün konusu, burada yalnızca tadına bak.

```tahmin
Şu blok ne yazar?
~~~
DECLARE
  v_a NUMBER := 10;
  v_b NUMBER := v_a * 2;
BEGIN
  v_a := 50;
  DBMS_OUTPUT.PUT_LINE(v_b);
END;
~~~
- 100
* 20
- Hiçbir şey, `v_b` boş kalır
> `v_b` bir kere, blok başlarken hesaplandı. Sonradan `v_a`'yı değiştirmek onu etkilemez. Bu Excel hücresi değil.
```

## Alıştırmalar nasıl kontrol edilecek?

Adsız bir blok çalışır ve biter, geriye kontrol edilecek bir şey kalmaz. O yüzden alıştırmalarda bloğuna bir **ad** vereceksin: `DECLARE` yerine `CREATE OR REPLACE PROCEDURE ad IS` yazıyorsun, gerisi aynı. Prosedürün ne olduğu [[36]]. bölümde, şimdilik "adı olan blok" bilmen yeter.

Önce tanımı çalıştır (`/` dahil), sonra `BEGIN odev_31_1; END;` ile dene, sonra kontrol sorgusunu çalıştır. Kontrol, senin bloğunun yazdığını beklenenle satır satır karşılaştırır.

```alistirma 31.1 Şube tanıtımı
6 numaralı şubenin adını, şehrini ve açılış yılını okuyup tek satır yaz: `Çankaya, Ankara, 2016 yılından beri` gibi. (Yılı `TO_CHAR(acilis, 'YYYY')` verir.)
tur: CIKTI
nesne: odev_31_1
ipucu: Üç değer için üç değişken tanımla. Hepsini tek `SELECT ... INTO` ile doldur, sonra `||` ile tek satırda yaz.
ipucu: `SELECT ad, sehir, TO_CHAR(acilis, 'YYYY') INTO v_ad, v_sehir, v_yil FROM sube WHERE sube_id = 6;`
baslangic:
CREATE OR REPLACE PROCEDURE odev_31_1 IS
  v_ad  sube.ad%TYPE;

BEGIN
  SELECT 

  DBMS_OUTPUT.PUT_LINE( );
END;
/
cozum:
CREATE OR REPLACE PROCEDURE odev_31_1 IS
  v_ad     sube.ad%TYPE;
  v_sehir  sube.sehir%TYPE;
  v_yil    VARCHAR2(4);
BEGIN
  SELECT ad, sehir, TO_CHAR(acilis, 'YYYY')
  INTO   v_ad, v_sehir, v_yil
  FROM   sube
  WHERE  sube_id = 6;

  DBMS_OUTPUT.PUT_LINE(v_ad || ', ' || v_sehir || ', ' || v_yil || ' yılından beri');
END;
/
yanlis: Yıl yerine tarihin tamamı yazılıyor.
CREATE OR REPLACE PROCEDURE odev_31_1 IS
  v_ad sube.ad%TYPE; v_sehir sube.sehir%TYPE; v_acilis sube.acilis%TYPE;
BEGIN
  SELECT ad, sehir, acilis INTO v_ad, v_sehir, v_acilis FROM sube WHERE sube_id = 6;
  DBMS_OUTPUT.PUT_LINE(v_ad || ', ' || v_sehir || ', ' || v_acilis || ' yılından beri');
END;
/
```

```alistirma 31.2 Üç satırlık özet
`gonderi` tablosundan üç sayı oku ve üç ayrı satıra yaz: toplam kargo, teslim edilen kargo, toplam ücret. Tam olarak şu biçimde:
`Toplam: 60`
`Teslim: ...`
`Ücret: ...`
ipucu: Üç sayıyı tek sorguda okuyabilirsin. Teslim edilenleri `COUNT` içinde `CASE` ile say.
ipucu: `SELECT COUNT(*), COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END), SUM(ucret) INTO ...`
tur: CIKTI
nesne: odev_31_2
cozum:
CREATE OR REPLACE PROCEDURE odev_31_2 IS
  v_toplam NUMBER;
  v_teslim NUMBER;
  v_ucret  NUMBER;
BEGIN
  SELECT COUNT(*),
         COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END),
         SUM(ucret)
  INTO   v_toplam, v_teslim, v_ucret
  FROM   gonderi;

  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_toplam);
  DBMS_OUTPUT.PUT_LINE('Teslim: ' || v_teslim);
  DBMS_OUTPUT.PUT_LINE('Ücret: '  || v_ucret);
END;
/
yanlis: Sayılar elle yazılmış. Tabloya bir kargo eklenince yanlış kalır, tablodan oku.
CREATE OR REPLACE PROCEDURE odev_31_2 IS
  v_ucret NUMBER;
BEGIN
  SELECT SUM(ucret) INTO v_ucret FROM gonderi;
  DBMS_OUTPUT.PUT_LINE('Toplam: 60');
  DBMS_OUTPUT.PUT_LINE('Teslim: 43');
  DBMS_OUTPUT.PUT_LINE('Ücret: ' || v_ucret);
END;
/
yanlis: `COUNT(durum)` durumu dolu olan **bütün** kargoları sayar. Teslim edilenler için `CASE` gerekir.
CREATE OR REPLACE PROCEDURE odev_31_2 IS
  v_toplam NUMBER; v_teslim NUMBER; v_ucret NUMBER;
BEGIN
  SELECT COUNT(*), COUNT(durum), SUM(ucret) INTO v_toplam, v_teslim, v_ucret FROM gonderi;
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_toplam);
  DBMS_OUTPUT.PUT_LINE('Teslim: ' || v_teslim);
  DBMS_OUTPUT.PUT_LINE('Ücret: ' || v_ucret);
END;
/
```

```alistirma 31.3 Yüzde hesabı
Kadıköy şubesinden (4) çıkan kargoların kaçta kaçı teslim edilmiş? Yüzdeyi virgülden sonra bir basamağa yuvarla ve `Kadıköy teslim oranı: %81,3` biçiminde yaz. (Virgül ya da nokta olması oturum ayarına bağlı, ikisi de olur.)
tur: CIKTI
nesne: odev_31_3
ipucu: Yüzde = teslim edilen / hepsi × 100. İkisini de aynı `SELECT` içinde sayabilir, yuvarlamayı da orada yapabilirsin.
ipucu: `ROUND(100 * COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) / COUNT(*), 1)`, koşul `cikis_sube_id = 4`.
cozum:
CREATE OR REPLACE PROCEDURE odev_31_3 IS
  v_oran NUMBER;
BEGIN
  SELECT ROUND(100 * COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) / COUNT(*), 1)
  INTO   v_oran
  FROM   gonderi
  WHERE  cikis_sube_id = 4;

  DBMS_OUTPUT.PUT_LINE('Kadıköy teslim oranı: %' || v_oran);
END;
/
yanlis: Yuvarlanmamış, virgülden sonra bir sürü basamak var.
CREATE OR REPLACE PROCEDURE odev_31_3 IS
  v_oran NUMBER;
BEGIN
  SELECT 100 * COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) / COUNT(*) INTO v_oran FROM gonderi WHERE cikis_sube_id = 4;
  DBMS_OUTPUT.PUT_LINE('Kadıköy teslim oranı: %' || v_oran);
END;
/
yanlis: Bütün şubelerin oranı çıkmış, Kadıköy koşulu eksik.
CREATE OR REPLACE PROCEDURE odev_31_3 IS
  v_oran NUMBER;
BEGIN
  SELECT ROUND(100 * COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END) / COUNT(*), 1) INTO v_oran FROM gonderi;
  DBMS_OUTPUT.PUT_LINE('Kadıköy teslim oranı: %' || v_oran);
END;
/
```
