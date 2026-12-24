---
no: 41
ad: Dinamik SQL ve SQL injection
kisim: 5
ozet: Sorguyu metin olarak kurup çalıştırmak, bunu güvenli yapmak.
---
Şimdiye kadar yazdığımız sorgular kodun içinde sabitti. Bazen sorgunun kendisi çalışırken belli olur: tablo adı parametreyle gelir, kullanıcı üç filtreden ikisini doldurmuştur, ya da bir blokta `CREATE TABLE` gerekir. O zaman sorguyu **metin** olarak kurar, `EXECUTE IMMEDIATE` ile çalıştırırsın.

## Tablo kurmak, tablo adı değişken

```plsql
BEGIN
  EXECUTE IMMEDIATE 'CREATE TABLE gecici_liste (no NUMBER, ad VARCHAR2(40 CHAR))';
  EXECUTE IMMEDIATE 'INSERT INTO gecici_liste VALUES (1, ''Deneme'')';
END;
```

```plsql
DECLARE
  v_adet NUMBER;
BEGIN
  FOR t IN (SELECT column_value AS ad
            FROM   TABLE(sys.odcivarchar2list('SUBE', 'CALISAN', 'MUSTERI', 'GONDERI')))
  LOOP
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || t.ad INTO v_adet;
    DBMS_OUTPUT.PUT_LINE(RPAD(t.ad, 10) || v_adet);
  END LOOP;
END;
```

## Değer vermek: bind değişkeni

Sorguya değer sokmanın iki yolu var. Biri yanlış:

```plsql goster
-- YANLIŞ: değeri metne yapıştırmak
EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM musteri WHERE sehir = ''' || p_sehir || '''' INTO v_adet;

-- DOĞRU: yerini işaretleyip değeri ayrı vermek
EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM musteri WHERE sehir = :sehir' INTO v_adet USING p_sehir;
```

`:sehir` bir yer tutucudur, buna **bind değişkeni** denir. Değer sorgunun metnine hiç karışmaz.

## SQL injection'ı gözünle gör

Yanlış yolla yazılmış bir arama fonksiyonu:

```plsql
CREATE OR REPLACE FUNCTION musteri_say_kotu(p_sehir IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM musteri WHERE sehir = ''' || p_sehir || '''' INTO v_adet;
  RETURN v_adet;
END;
/
```

```plsql
BEGIN
  DBMS_OUTPUT.PUT_LINE(musteri_say_kotu('Ankara'));
  DBMS_OUTPUT.PUT_LINE(musteri_say_kotu('x'' OR ''1''=''1'));
END;
```

İkinci çağrıda kullanıcı şehir kutusuna `x' OR '1'='1` yazdı. Adım adım bak ne oldu:

```sahne Kullanıcının yazdığı metin sorguya dönüşüyor
SELECT musteri_id, ad, sehir
FROM   musteri
WHERE  sehir = 'x' OR '1'='1'
FETCH  FIRST 6 ROWS ONLY
=== Kodun kurduğu metin
isik: sehir = 'x'
Kod `sehir = '` ile `'` arasına ne gelirse koyuyor. Kullanıcı `x` yazıp tırnağı **kendisi kapattı**. Buraya kadarı eski sorgu: `x` adlı şehir yok, satır gelmemeli.
--- sehir = 'x' olan müşteriler
SELECT musteri_id, ad, sehir FROM musteri WHERE sehir = 'x'
=== Ama metin bitmedi
isik: OR '1'='1'
Tırnağı kapattıktan sonra yazdığı artık değer değil, **sorgunun kendisi**. `'1'='1'` her satır için doğru.
--- Gelen satırlar
sonuc
```

Sayım sorgusunda yalnızca yanlış sayı çıktı. Giriş ekranında aynı açık, parolasız giriş demektir. Silme sorgusunda tablonun boşalması demektir.

Bind ile yazılınca aynı metin zararsızdır, çünkü "adı `x' OR '1'='1` olan şehir" aranır ve bulunmaz:

```plsql
CREATE OR REPLACE FUNCTION musteri_say(p_sehir IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM musteri WHERE sehir = :sehir' INTO v_adet USING p_sehir;
  RETURN v_adet;
END;
/
```

```plsql
BEGIN
  DBMS_OUTPUT.PUT_LINE(musteri_say('Ankara'));
  DBMS_OUTPUT.PUT_LINE(musteri_say('x'' OR ''1''=''1'));
END;
```

> [!is] Uygulama kodunda da aynısı
> .NET'te `"... WHERE sehir = '" + kutu.Text + "'"` yazan satır birebir bu açıktır. Orada da çözüm parametredir. [[61]]. bölümde ikisini de göreceğiz. Bind'ın ikinci faydası hız: sorgu metni hep aynı kaldığı için Oracle planını yeniden kurmaz ([[47]]. bölüm).

## Tablo adını bind yapamazsın

Bind yalnızca **değer** içindir. Tablo ya da sütun adı dışarıdan geliyorsa `DBMS_ASSERT` ile denetle:

```plsql
CREATE OR REPLACE FUNCTION satir_say(p_tablo IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM ' || DBMS_ASSERT.SQL_OBJECT_NAME(p_tablo) INTO v_adet;
  RETURN v_adet;
END;
/
```

```sql
SELECT satir_say('sube') FROM dual;
```

```sql hata
SELECT satir_say('sube WHERE 1=0 UNION SELECT 1 FROM dual') FROM dual;
```

`SQL_OBJECT_NAME` gerçekten var olan bir nesne adı değilse hata verir. Bir başka sağlam yol izin listesidir: `IF p_sutun NOT IN ('AD', 'SEHIR') THEN hata`.

## Doldurulan filtrelere göre arama

Dinamik SQL'in en sık haklı kullanımı: arama ekranı. Kullanıcı şehir girdiyse şehre, tip girdiyse tipe göre süz:

```plsql
CREATE OR REPLACE PROCEDURE musteri_ara(
  p_sehir IN  VARCHAR2 DEFAULT NULL,
  p_tip   IN  VARCHAR2 DEFAULT NULL,
  p_liste OUT SYS_REFCURSOR
) IS
  v_sql VARCHAR2(4000) := 'SELECT musteri_id, ad FROM musteri WHERE 1 = 1';
BEGIN
  IF p_sehir IS NOT NULL THEN
    v_sql := v_sql || ' AND sehir = :sehir';
  ELSE
    v_sql := v_sql || ' AND :sehir IS NULL';
  END IF;

  IF p_tip IS NOT NULL THEN
    v_sql := v_sql || ' AND tip = :tip';
  ELSE
    v_sql := v_sql || ' AND :tip IS NULL';
  END IF;

  OPEN p_liste FOR v_sql || ' ORDER BY musteri_id' USING p_sehir, p_tip;
END;
/
```

```plsql
DECLARE
  c SYS_REFCURSOR;
  v_id NUMBER; v_ad musteri.ad%TYPE;
BEGIN
  musteri_ara(p_sehir => 'Ankara', p_tip => 'KURUMSAL', p_liste => c);
  LOOP
    FETCH c INTO v_id, v_ad;
    EXIT WHEN c%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(v_id || ' ' || v_ad);
  END LOOP;
  CLOSE c;
END;
```

`ELSE` dallarındaki `:sehir IS NULL` şunun için: `USING` listesindeki değer sayısı, metindeki yer tutucu sayısıyla aynı olmalı. Boş filtre için her zaman doğru olan bir şart ekleyerek sayıyı sabit tutuyoruz.

> [!bilgi] Dinamik SQL'in bedeli
> Yazım hatasını derlerken değil, çalışırken görürsün. Hangi tabloya bağlı olduğu `user_dependencies`'te görünmez. Sabit yazabildiğin sorguyu dinamik yazma.

```tahmin
Hangisi SQL injection'a açık?
- `EXECUTE IMMEDIATE 'DELETE FROM t WHERE id = :1' USING p_id;`
* `EXECUTE IMMEDIATE 'DELETE FROM t WHERE ad = ''' || p_ad || '''';`
- `DELETE FROM t WHERE ad = p_ad;`
> Üçüncüsü sabit SQL'dir, PL/SQL değişkeni kendiliğinden bind olur. Tehlike yalnızca dışarıdan gelen metni `||` ile sorguya yapıştırınca başlar.
```

```alistirma 41.1 Güvenli hale getir
`kargo_say` fonksiyonu `p_durum` alıp o durumdaki kargo sayısını döndürüyor ama değeri metne yapıştırıyor. Bind değişkeni kullanacak şekilde yeniden yaz. `EXECUTE IMMEDIATE` kalsın.
tur: NESNE
nesne: kargo_say
baslangic:
CREATE OR REPLACE FUNCTION kargo_say(p_durum IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM gonderi WHERE durum = ''' || p_durum || ''''
    INTO v_adet;
  RETURN v_adet;
END;
/
sart: EXECUTE\s+IMMEDIATE => `EXECUTE IMMEDIATE` kalmalı.
sart: USING => Değeri `USING` ile vermelisin.
ipucu: Değer metnin içine girmesin, yerine iki noktalı bir ad koy. Değeri ayrıca ver.
ipucu: `'... WHERE durum = :durum' INTO v_adet USING p_durum`
cozum:
CREATE OR REPLACE FUNCTION kargo_say(p_durum IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER;
BEGIN
  EXECUTE IMMEDIATE
    'SELECT COUNT(*) FROM gonderi WHERE durum = :durum'
    INTO v_adet
    USING p_durum;
  RETURN v_adet;
END;
/
test:
esit('IADE sayısı', kargo_say('IADE'), 5);
esit('Saldırı metni 0 dönmeli', kargo_say('x'' OR ''1''=''1'), 0);
esit('Tek tırnaklı masum metin de çalışmalı', kargo_say('İzmir''den'), 0);
yanlis: Hâlâ metne yapıştırılıyor.
CREATE OR REPLACE FUNCTION kargo_say(p_durum IN VARCHAR2) RETURN NUMBER IS
  v_adet NUMBER; v_bos NUMBER;
BEGIN
  EXECUTE IMMEDIATE 'SELECT COUNT(*), :x FROM gonderi WHERE durum = ''' || p_durum || '''' INTO v_adet, v_bos USING 1;
  RETURN v_adet;
END;
/
```

```alistirma 41.2 Güvenli sıralama
`musteri_listesi` adında bir fonksiyon yaz: `p_sirala` alsın ve müşterilerin `musteri_id`, `ad` listesini o sütuna göre sıralı bir `SYS_REFCURSOR` olarak döndürsün. Yalnızca `AD`, `SEHIR` ve `KAYIT_TARIHI` kabul edilsin (büyük küçük harf fark etmesin). Başka bir şey gelirse `-20400` hatası versin. Eşitlik olursa `musteri_id`'ye göre sıralansın.
tur: NESNE
nesne: musteri_listesi
ipucu: Sütun adı bind olamaz, metne eklemek zorundasın. O yüzden önce izin listesinde mi diye bak, değilse hata ver.
ipucu: `IF p_sirala IS NULL OR UPPER(p_sirala) NOT IN ('AD', 'SEHIR', 'KAYIT_TARIHI') THEN RAISE_APPLICATION_ERROR(-20400, ...)`, sonra `OPEN c FOR 'SELECT ... ORDER BY ' || p_sirala || ', musteri_id'`.
baslangic:
CREATE OR REPLACE FUNCTION musteri_listesi(p_sirala IN VARCHAR2) RETURN SYS_REFCURSOR IS
  c SYS_REFCURSOR;
BEGIN

  RETURN c;
END;
/
cozum:
CREATE OR REPLACE FUNCTION musteri_listesi(p_sirala IN VARCHAR2) RETURN SYS_REFCURSOR IS
  c SYS_REFCURSOR;
BEGIN
  IF p_sirala IS NULL OR UPPER(p_sirala) NOT IN ('AD', 'SEHIR', 'KAYIT_TARIHI') THEN
    RAISE_APPLICATION_ERROR(-20400, 'Bu sütuna göre sıralanmaz: ' || p_sirala);
  END IF;

  OPEN c FOR
    'SELECT musteri_id, ad FROM musteri ORDER BY ' || p_sirala || ', musteri_id';
  RETURN c;
END;
/
test:
DECLARE
  c SYS_REFCURSOR; v_id NUMBER; v_ad VARCHAR2(100); v_bek NUMBER;
BEGIN
  c := musteri_listesi('kayit_tarihi'); FETCH c INTO v_id, v_ad; CLOSE c;
  SELECT musteri_id INTO v_bek FROM musteri ORDER BY kayit_tarihi, musteri_id FETCH FIRST 1 ROW ONLY;
  esit('Kayıt tarihine göre ilk müşteri', v_id, v_bek);
  c := musteri_listesi('AD'); FETCH c INTO v_id, v_ad; CLOSE c;
  SELECT musteri_id INTO v_bek FROM musteri ORDER BY ad, musteri_id FETCH FIRST 1 ROW ONLY;
  esit('Ada göre ilk müşteri', v_id, v_bek);
END;
---
hata_bekle('Listede olmayan sütun', q'[DECLARE c SYS_REFCURSOR; BEGIN c := musteri_listesi('telefon'); END;]', -20400);
---
hata_bekle('Saldırı metni', q'[DECLARE c SYS_REFCURSOR; BEGIN c := musteri_listesi('ad, (SELECT 1 FROM dual)'); END;]', -20400);
yanlis: Gelen her şey sorguya giriyor.
CREATE OR REPLACE FUNCTION musteri_listesi(p_sirala IN VARCHAR2) RETURN SYS_REFCURSOR IS
  c SYS_REFCURSOR;
BEGIN
  OPEN c FOR 'SELECT musteri_id, ad FROM musteri ORDER BY ' || p_sirala || ', musteri_id';
  RETURN c;
END;
/
```
