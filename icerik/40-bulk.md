---
no: 40
ad: BULK COLLECT ve FORALL
kisim: 5
ozet: Binlerce satırı tek tek değil, paket paket taşımak.
---
[[33]]. bölümde PL/SQL ile SQL'in iki ayrı motor olduğunu görmüştük. Satır satır çalışan döngü bu iki motor arasında sürekli gidip gelir. Bu bölümdeki iki araç satırları **toplu** taşır:

- `BULK COLLECT`: SQL'den PL/SQL'e, tek seferde çok satır al.
- `FORALL`: PL/SQL'den SQL'e, tek seferde çok satır gönder.

```cizim Tek tek mi, toplu mu?
boyut: 720 210
yazi: 20 25 | Satır satır: her satır için bir gidiş
kutu: a 20 40 200 k1 | PL/SQL döngüsü
kutu: b 480 40 200 k2 | SQL
ok: a b cift | 10.000 kere
yazi: 20 130 | Toplu: hepsi bir listede
kutu: c 20 145 200 k1 | FORALL
kutu: d 480 145 200 k2 | SQL
ok: c d cift | 1 kere
```

## BULK COLLECT

```plsql
DECLARE
  TYPE t_kargo IS TABLE OF gonderi%ROWTYPE;
  v_kargo t_kargo;
BEGIN
  SELECT * BULK COLLECT INTO v_kargo
  FROM   gonderi
  WHERE  durum = 'IADE'
  ORDER  BY gonderi_id;

  DBMS_OUTPUT.PUT_LINE(v_kargo.COUNT || ' kargo geldi');

  FOR i IN 1 .. v_kargo.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE(i || '. ' || v_kargo(i).takip_no);
  END LOOP;
END;
```

`SELECT INTO`'dan farkı: hiç satır gelmezse **hata vermez**, liste boş olur. Çok satır gelirse de hata yok, hepsi listeye girer.

`UPDATE ... RETURNING` ile de çalışır, değişen bütün satırları geri verir:

```plsql
DECLARE
  TYPE t_ad IS TABLE OF calisan.ad%TYPE;
  v_ad t_ad;
BEGIN
  UPDATE calisan SET prim = 1000
  WHERE  gorev = 'Kurye' AND prim IS NULL
  RETURNING ad BULK COLLECT INTO v_ad;

  FOR i IN 1 .. v_ad.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE(v_ad(i) || ' ilk primini aldı');
  END LOOP;
  ROLLBACK;
END;
```

### LIMIT: hepsini birden alma

On milyon satırı bir listeye çekersen sunucunun belleğini yersin. Paket paket al:

```plsql
DECLARE
  CURSOR c IS SELECT hareket_id FROM hareket ORDER BY hareket_id;
  TYPE t_no IS TABLE OF hareket.hareket_id%TYPE;
  v_no t_no;
BEGIN
  OPEN c;
  LOOP
    FETCH c BULK COLLECT INTO v_no LIMIT 100;
    EXIT WHEN v_no.COUNT = 0;
    DBMS_OUTPUT.PUT_LINE(v_no.COUNT || ' satır geldi, ilki ' || v_no(1));
  END LOOP;
  CLOSE c;
END;
```

> [!dikkat] EXIT WHEN c%NOTFOUND yazma
> 281 satırı yüzer yüzer çekince üçüncü seferde 81 satır gelir ve `c%NOTFOUND` doğru olur, çünkü 100 istemiştin. Döngüden çıkarsan o 81 satır işlenmeden kalır. `LIMIT` ile hep `COUNT = 0` diye sor.

## FORALL

`FORALL` bir döngü değildir, "bu listenin her elemanı için şu komutu, ama hepsini tek seferde" demektir. İçine yalnızca **bir** SQL komutu girer:

```sql
CREATE TABLE gonderi_ozet (gonderi_id NUMBER PRIMARY KEY, takip_no VARCHAR2(12), gun NUMBER);
```

```plsql
DECLARE
  TYPE t_satir IS TABLE OF gonderi_ozet%ROWTYPE;
  v_satir t_satir;
BEGIN
  SELECT gonderi_id, takip_no, TRUNC(teslim_tarihi) - TRUNC(kabul_tarihi)
  BULK COLLECT INTO v_satir
  FROM   gonderi
  WHERE  durum = 'TESLIM';

  FORALL i IN 1 .. v_satir.COUNT
    INSERT INTO gonderi_ozet VALUES v_satir(i);

  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' satır yazıldı');
END;
```

## Ne kadar fark eder?

Ölçelim. Elli bin satırı iki yoldan yazıyoruz:

```sql
CREATE TABLE olcum (no NUMBER, metin VARCHAR2(30));
```

```plsql
DECLARE
  c_adet  CONSTANT PLS_INTEGER := 50000;
  TYPE t_no IS TABLE OF NUMBER;
  v_no    t_no := t_no();
  v_bas   NUMBER;
  v_tek   NUMBER;
  v_toplu NUMBER;
BEGIN
  v_no.EXTEND(c_adet);
  FOR i IN 1 .. c_adet LOOP v_no(i) := i; END LOOP;

  v_bas := DBMS_UTILITY.GET_TIME;
  FOR i IN 1 .. c_adet LOOP
    INSERT INTO olcum VALUES (v_no(i), 'tek tek');
  END LOOP;
  v_tek := DBMS_UTILITY.GET_TIME - v_bas;

  v_bas := DBMS_UTILITY.GET_TIME;
  FORALL i IN 1 .. c_adet
    INSERT INTO olcum VALUES (v_no(i), 'toplu');
  v_toplu := DBMS_UTILITY.GET_TIME - v_bas;

  DBMS_OUTPUT.PUT_LINE('Tek tek: ' || TO_CHAR(v_tek / 100, 'FM990D00') || ' saniye');
  DBMS_OUTPUT.PUT_LINE('Toplu  : ' || TO_CHAR(v_toplu / 100, 'FM990D00') || ' saniye');
  DBMS_OUTPUT.PUT_LINE(CASE WHEN v_tek > v_toplu * 5 THEN 'En az 5 kat fark' ELSE 'Fark az' END);
  ROLLBACK;
END;
```

Senin bilgisayarında saniyeler değişir ama oran benzer kalır.

> [!is] Önce tek SQL
> En hızlısı hâlâ `INSERT INTO ... SELECT ...`. Veri hiç PL/SQL'e uğramaz. Sıralama şöyle: **tek SQL cümlesi**, olmuyorsa `FORALL`, o da olmuyorsa satır satır döngü.

## Bir satır bozuksa hepsi mi yansın?

`FORALL` ortasında bir satır hata verirse komut durur. `SAVE EXCEPTIONS` "hatalıları kenara yaz, devam et" der:

```plsql
DECLARE
  TYPE t_no IS TABLE OF NUMBER;
  v_no      t_no := t_no(2001, 1001, 2002, 1003, 2003);
  e_toplu   EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_toplu, -24381);
BEGIN
  FORALL i IN 1 .. v_no.COUNT SAVE EXCEPTIONS
    INSERT INTO gonderi_ozet (gonderi_id, takip_no) VALUES (v_no(i), 'YENI');
EXCEPTION
  WHEN e_toplu THEN
    DBMS_OUTPUT.PUT_LINE(SQL%BULK_EXCEPTIONS.COUNT || ' satır yazılamadı');
    FOR j IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || SQL%BULK_EXCEPTIONS(j).ERROR_INDEX || '. eleman: ORA-' ||
                           LPAD(SQL%BULK_EXCEPTIONS(j).ERROR_CODE, 5, '0'));
    END LOOP;
END;
```

```sql
SELECT COUNT(*) FROM gonderi_ozet WHERE gonderi_id > 2000;

ROLLBACK;
```

1001 ve 1003 zaten vardı, onlar atlandı. Diğer üçü yazıldı.

```tahmin
`SELECT ad BULK COLLECT INTO v_ad FROM sube WHERE sube_id = 99;` çalıştı, böyle bir şube yok. Ne olur?
- `NO_DATA_FOUND` hatası
* Hata yok, `v_ad.COUNT` 0 olur
- `v_ad` içinde bir tane `NULL` olur
> `BULK COLLECT`'te "satır yok" hata sayılmaz. Satır yoksa haber vermek istiyorsan `COUNT`'a sen bakarsın.
```

```alistirma 40.1 Toplu ücret indirimi
`toplu_indirim` adında bir prosedür yaz. `deneme_gonderi` tablosundaki `HIZLI` kargoların numaralarını `BULK COLLECT` ile al, sonra `FORALL` ile ücretlerini yüzde 5 düşür. En sonda kaç satır güncellendiğini `18 kargoya indirim` biçiminde yaz.
tur: NESNE
nesne: toplu_indirim
hazirlik:
DROP TABLE IF EXISTS deneme_gonderi PURGE;
CREATE TABLE deneme_gonderi AS SELECT gonderi_id, hizmet, ucret FROM gonderi;
sart: FORALL => `FORALL` kullanmalısın.
sart: BULK\s+COLLECT => `BULK COLLECT` kullanmalısın.
ipucu: İki adım: numaraların hepsini tek seferde bir listeye çek, sonra listenin tamamını tek seferde güncellet.
ipucu: `SELECT gonderi_id BULK COLLECT INTO v_no ...`, ardından `FORALL i IN 1 .. v_no.COUNT UPDATE ... WHERE gonderi_id = v_no(i);`
cozum:
CREATE OR REPLACE PROCEDURE toplu_indirim IS
  TYPE t_no IS TABLE OF deneme_gonderi.gonderi_id%TYPE;
  v_no t_no;
BEGIN
  SELECT gonderi_id BULK COLLECT INTO v_no
  FROM   deneme_gonderi
  WHERE  hizmet = 'HIZLI';

  FORALL i IN 1 .. v_no.COUNT
    UPDATE deneme_gonderi
    SET    ucret = ucret * 0.95
    WHERE  gonderi_id = v_no(i);

  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' kargoya indirim');
END;
/
test:
DECLARE v_satir VARCHAR2(400); v_durum INTEGER;
BEGIN
  DBMS_OUTPUT.DISABLE; DBMS_OUTPUT.ENABLE(20000);
  toplu_indirim;
  DBMS_OUTPUT.GET_LINE(v_satir, v_durum);
  esit('Yazılan satır', v_satir, '18 kargoya indirim');
  esit('İndirimli HIZLI kargo', say(q'[SELECT COUNT(*) FROM deneme_gonderi d JOIN gonderi g ON g.gonderi_id = d.gonderi_id WHERE d.hizmet = 'HIZLI' AND d.ucret = ROUND(g.ucret * 0.95, 2)]'), 18);
  esit('Diğerleri değişmemeli', say(q'[SELECT COUNT(*) FROM deneme_gonderi d JOIN gonderi g ON g.gonderi_id = d.gonderi_id WHERE d.hizmet <> 'HIZLI' AND d.ucret = g.ucret]'), 42);
END;
yanlis: Bütün kargolara indirim yapılmış, `HIZLI` koşulu eksik.
CREATE OR REPLACE PROCEDURE toplu_indirim IS
  TYPE t_no IS TABLE OF NUMBER;
  v_no t_no;
BEGIN
  SELECT gonderi_id BULK COLLECT INTO v_no FROM deneme_gonderi;
  FORALL i IN 1 .. v_no.COUNT UPDATE deneme_gonderi SET ucret = ucret * 0.95 WHERE gonderi_id = v_no(i);
  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' kargoya indirim');
END;
/
yanlis: İş doğru yapılıyor ama satır satır. Bu soru `FORALL` istiyor.
CREATE OR REPLACE PROCEDURE toplu_indirim IS
  TYPE t_no IS TABLE OF NUMBER;
  v_no t_no;
BEGIN
  SELECT gonderi_id BULK COLLECT INTO v_no FROM deneme_gonderi WHERE hizmet = 'HIZLI';
  FOR i IN 1 .. v_no.COUNT LOOP UPDATE deneme_gonderi SET ucret = ucret * 0.95 WHERE gonderi_id = v_no(i); END LOOP;
  DBMS_OUTPUT.PUT_LINE(v_no.COUNT || ' kargoya indirim');
END;
/
```

```alistirma 40.2 Paket paket gez
`hareket` tablosunun numaralarını (`hareket_id` sırasıyla) cursor ve `LIMIT 50` ile çek. Her pakette kaç satır geldiğini `Paket 1: 50` biçiminde yaz. En sonda `Toplam: 281` yaz.
tur: CIKTI
nesne: odev_40_2
sart: LIMIT => `LIMIT` ile paket paket çekmelisin.
ipucu: Her turda en çok 50 satır gelir, son pakette daha az olabilir. O son paketi de yazmadan çıkma.
ipucu: `FETCH c BULK COLLECT INTO v_no LIMIT 50;` ve hemen ardından `EXIT WHEN v_no.COUNT = 0;`. `c%NOTFOUND` son paketi atlar.
cozum:
CREATE OR REPLACE PROCEDURE odev_40_2 IS
  CURSOR c IS SELECT hareket_id FROM hareket ORDER BY hareket_id;
  TYPE t_no IS TABLE OF hareket.hareket_id%TYPE;
  v_no     t_no;
  v_paket  PLS_INTEGER := 0;
  v_toplam PLS_INTEGER := 0;
BEGIN
  OPEN c;
  LOOP
    FETCH c BULK COLLECT INTO v_no LIMIT 50;
    EXIT WHEN v_no.COUNT = 0;
    v_paket  := v_paket + 1;
    v_toplam := v_toplam + v_no.COUNT;
    DBMS_OUTPUT.PUT_LINE('Paket ' || v_paket || ': ' || v_no.COUNT);
  END LOOP;
  CLOSE c;
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_toplam);
END;
/
yanlis: Son paket kayboluyor, çünkü `c%NOTFOUND` ile çıkılıyor.
CREATE OR REPLACE PROCEDURE odev_40_2 IS
  CURSOR c IS SELECT hareket_id FROM hareket ORDER BY hareket_id;
  TYPE t_no IS TABLE OF hareket.hareket_id%TYPE;
  v_no t_no; v_paket PLS_INTEGER := 0; v_toplam PLS_INTEGER := 0;
BEGIN
  OPEN c;
  LOOP
    FETCH c BULK COLLECT INTO v_no LIMIT 50;
    EXIT WHEN c%NOTFOUND;
    v_paket := v_paket + 1; v_toplam := v_toplam + v_no.COUNT;
    DBMS_OUTPUT.PUT_LINE('Paket ' || v_paket || ': ' || v_no.COUNT);
  END LOOP;
  CLOSE c;
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_toplam);
END;
/
```
