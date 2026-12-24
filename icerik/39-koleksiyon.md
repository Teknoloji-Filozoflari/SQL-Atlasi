---
no: 39
ad: Record ve koleksiyonlar
kisim: 5
ozet: Birden çok değeri tek değişkende tutmak. Record, associative array, nested table, varray.
---
Şimdiye kadar her değişken tek değer tutuyordu. İki eksik var: bir satırın bütün alanlarını birlikte taşımak (**record**) ve bir liste tutmak (**koleksiyon**).

## Record: bir satırlık kutu

`%ROWTYPE` ile tabloya bakarak yapılır, `TYPE ... IS RECORD` ile kendin tarif edersin:

```plsql
DECLARE
  TYPE t_ozet IS RECORD (
    sube_adi  sube.ad%TYPE,
    kargo     PLS_INTEGER,
    ciro      NUMBER
  );
  v_ozet t_ozet;
BEGIN
  SELECT s.ad, COUNT(g.gonderi_id), NVL(SUM(g.ucret), 0)
  INTO   v_ozet
  FROM   sube s LEFT JOIN gonderi g ON g.cikis_sube_id = s.sube_id
  WHERE  s.sube_id = 6
  GROUP  BY s.ad;

  DBMS_OUTPUT.PUT_LINE(v_ozet.sube_adi || ': ' || v_ozet.kargo || ' kargo, ' || v_ozet.ciro || ' TL');
END;
```

Üç değişken yerine bir değişken. Fonksiyondan üç değer birden döndürmenin yolu da budur.

## Associative array: anahtar ve değer

Bir sözlük gibi: anahtarı verirsin, değeri alırsın. Anahtar sayı da olur, metin de.

```iz Hangi hizmetten kaç tane?
DECLARE
  TYPE t_sayac IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(20);
  v_say   t_sayac;
  v_ad    VARCHAR2(20);
BEGIN
  FOR r IN (SELECT hizmet FROM gonderi WHERE cikis_sube_id = 5
            ORDER BY gonderi_id FETCH FIRST 6 ROWS ONLY) LOOP --@ r.hizmet | Sıradaki kargo.
    IF v_say.EXISTS(r.hizmet) THEN
      v_say(r.hizmet) := v_say(r.hizmet) + 1; --@ r.hizmet, v_say(r.hizmet) | Bu hizmet daha önce görülmüş, bir artır.
    ELSE
      v_say(r.hizmet) := 1; --@ r.hizmet, v_say(r.hizmet) | İlk kez görüyoruz, 1'den başlat.
    END IF;
  END LOOP;

  v_ad := v_say.FIRST;
  WHILE v_ad IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_ad || ': ' || v_say(v_ad)); --@ v_ad, v_say(v_ad) | Anahtarları alfabetik sırayla geziyoruz.
    v_ad := v_say.NEXT(v_ad);
  END LOOP;
END;
```

Olmayan anahtarı **okumak** `NO_DATA_FOUND` verir, onun için önce `EXISTS`. Olmayan anahtara **yazmak** ise onu oluşturur.

En işe yaradığı yer küçük bir tabloyu baştan belleğe alıp döngüde ona bakmaktır. Yüz bin satırın her biri için `SELECT` atmak yerine sözlükten okursun:

```plsql
DECLARE
  TYPE t_adlar IS TABLE OF sube.ad%TYPE INDEX BY PLS_INTEGER;
  v_adlar t_adlar;
BEGIN
  FOR s IN (SELECT sube_id, ad FROM sube) LOOP
    v_adlar(s.sube_id) := s.ad;
  END LOOP;

  FOR g IN (SELECT takip_no, cikis_sube_id, varis_sube_id
            FROM gonderi WHERE gonderi_id <= 1003 ORDER BY gonderi_id) LOOP
    DBMS_OUTPUT.PUT_LINE(g.takip_no || ': ' || v_adlar(g.cikis_sube_id) || ' > ' || v_adlar(g.varis_sube_id));
  END LOOP;
END;
```

## Nested table: liste

Anahtarı 1, 2, 3 diye giden düz liste. Önce kurulur, sonra `EXTEND` ile yer açılır:

```plsql
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(30);
  v_sehir t_liste := t_liste('Ankara', 'İzmir', 'Bursa');
BEGIN
  v_sehir.EXTEND;
  v_sehir(v_sehir.LAST) := 'Adana';

  v_sehir.DELETE(2);

  DBMS_OUTPUT.PUT_LINE('Kaç tane: ' || v_sehir.COUNT || ', son sıra: ' || v_sehir.LAST);

  FOR i IN 1 .. v_sehir.LAST LOOP
    IF v_sehir.EXISTS(i) THEN
      DBMS_OUTPUT.PUT_LINE(i || ' ' || v_sehir(i));
    ELSE
      DBMS_OUTPUT.PUT_LINE(i || ' (silinmiş)');
    END IF;
  END LOOP;
END;
```

Ortadan silince numaralar kaymaz, delik kalır. O yüzden `COUNT` 3 ama `LAST` 4.

Boş liste ile hiç kurulmamış liste farklıdır:

```plsql hata
DECLARE
  TYPE t_liste IS TABLE OF NUMBER;
  v_bos t_liste;
BEGIN
  v_bos.EXTEND;
END;
```

`v_bos t_liste := t_liste();` yazsaydık çalışırdı.

## Hangisi ne zaman?

| Tür | Tanımı | Ne zaman? |
|---|---|---|
| Associative array | `TABLE OF ... INDEX BY ...` | Anahtarla arama. Kurmak gerekmez. En çok bunu kullanırsın |
| Nested table | `TABLE OF ...` | Listeyi SQL'e vermek, küme işlemleri |
| Varray | `VARRAY(10) OF ...` | En fazla kaç eleman olacağı belliyse |

Ortak metodlar: `COUNT`, `FIRST`, `LAST`, `NEXT(k)`, `PRIOR(k)`, `EXISTS(k)`, `DELETE`.

## Listeyi SQL'de tablo gibi kullanmak

Tipi veritabanında tanımlarsan, `TABLE()` ile listeye sorgu atabilirsin. İş yerinde "virgüllü numara listesi yerine dizi gönderme" işi böyle yapılır:

```plsql
CREATE OR REPLACE TYPE t_numaralar IS TABLE OF NUMBER;
/

DECLARE
  v_istenen t_numaralar := t_numaralar(1001, 1005, 1009);
BEGIN
  FOR r IN (SELECT g.takip_no, g.durum
            FROM   gonderi g
            WHERE  g.gonderi_id IN (SELECT column_value FROM TABLE(v_istenen))
            ORDER  BY g.gonderi_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE(r.takip_no || ' ' || r.durum);
  END LOOP;
END;
/
```

> [!is] "1001,1005,1009" metni
> Numaraları virgüllü metin olarak alıp sorguya yapıştıran kod hem yavaş hem tehlikelidir ([[41]]. bölüm). Liste tipi ikisini de çözer.

## Listeyi kısa yoldan kurmak

{18c+} Associative array'i de artık tek satırda doldurabilirsin:

```plsql
DECLARE
  TYPE t_etiket IS TABLE OF VARCHAR2(40) INDEX BY VARCHAR2(20);
  v_etiket t_etiket := t_etiket('KABUL' => 'Şubeye teslim edildi',
                                'YOLDA' => 'Yola çıktı',
                                'TESLIM' => 'Teslim edildi');
BEGIN
  DBMS_OUTPUT.PUT_LINE(v_etiket('YOLDA'));
END;
```

{21c+} Listeyi gezerken anahtarı ve değeri birlikte isteyebilirsin:

```plsql
DECLARE
  TYPE t_etiket IS TABLE OF VARCHAR2(40) INDEX BY VARCHAR2(20);
  v_etiket t_etiket := t_etiket('KABUL' => 'Şubeye teslim edildi', 'YOLDA' => 'Yola çıktı');
BEGIN
  FOR k, v IN PAIRS OF v_etiket LOOP
    DBMS_OUTPUT.PUT_LINE(k || ' = ' || v);
  END LOOP;
END;
```

```tahmin
`v_say` bir associative array ve içinde `'HIZLI'` anahtarı yok. `x := v_say('HIZLI');` ne yapar?
- `x` `NULL` olur
- `x` 0 olur
* `NO_DATA_FOUND` hatası verir
> Hata adı şaşırtıcı ama aynısı: "öyle bir veri yok". Önce `v_say.EXISTS('HIZLI')` diye sor.
```

```alistirma 39.1 Şehir şehir müşteri
Müşterileri gezip her şehirde kaç müşteri olduğunu bir associative array'de say, sonra şehir adına göre sırayla `Ankara: 3` biçiminde yaz. `GROUP BY` kullanma, amaç koleksiyonla yapmak.
ipucu: Anahtarı şehir adı, değeri sayı olan bir dizi. Şehir dizide varsa bir artır, yoksa 1 ile başlat. Sonra baştan sona gez.
ipucu: `TYPE t_say IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(60);`. Gezmek için `v_say.FIRST` ve `v_say.NEXT(v_sehir)`.
tur: CIKTI
nesne: odev_39_1
sart: INDEX\s+BY => Bir associative array (`INDEX BY`) kullanmalısın.
yasak: GROUP\s+BY => Bu soruda `GROUP BY` kullanma, sayımı dizide kendin yap.
cozum:
CREATE OR REPLACE PROCEDURE odev_39_1 IS
  TYPE t_say IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(60);
  v_say   t_say;
  v_sehir VARCHAR2(60);
BEGIN
  FOR m IN (SELECT sehir FROM musteri) LOOP
    IF v_say.EXISTS(m.sehir) THEN
      v_say(m.sehir) := v_say(m.sehir) + 1;
    ELSE
      v_say(m.sehir) := 1;
    END IF;
  END LOOP;

  v_sehir := v_say.FIRST;
  WHILE v_sehir IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_sehir || ': ' || v_say(v_sehir));
    v_sehir := v_say.NEXT(v_sehir);
  END LOOP;
END;
/
aciklama: Anahtarlar harf koduna göre dizilir, o yüzden `İ` ile başlayanlar en sona düşer. Türkçe sıra istiyorsan listeyi SQL'de `NLSSORT` ile sıralaman gerekir.
yanlis: Şehirler listeleniyor ama hepsi 1 çıkıyor: var olan sayıyı artırmak yerine her seferinde 1 yazılmış.
CREATE OR REPLACE PROCEDURE odev_39_1 IS
  TYPE t_say IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(60);
  v_say t_say; v_sehir VARCHAR2(60);
BEGIN
  FOR m IN (SELECT sehir FROM musteri) LOOP v_say(m.sehir) := 1; END LOOP;
  v_sehir := v_say.FIRST;
  WHILE v_sehir IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_sehir || ': ' || v_say(v_sehir));
    v_sehir := v_say.NEXT(v_sehir);
  END LOOP;
END;
/
yanlis: Sonuç doğru ama sayımı `GROUP BY` yapmış. Bu soru koleksiyonla çözülmek için var.
CREATE OR REPLACE PROCEDURE odev_39_1 IS
  TYPE t_say IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(60);
  v_say t_say; v_sehir VARCHAR2(60);
BEGIN
  FOR m IN (SELECT sehir, COUNT(*) AS adet FROM musteri GROUP BY sehir) LOOP v_say(m.sehir) := m.adet; END LOOP;
  v_sehir := v_say.FIRST;
  WHILE v_sehir IS NOT NULL LOOP
    DBMS_OUTPUT.PUT_LINE(v_sehir || ': ' || v_say(v_sehir));
    v_sehir := v_say.NEXT(v_sehir);
  END LOOP;
END;
/
```

```alistirma 39.2 Listeyle ara
Önce `t_sube_listesi` adında, `NUMBER` tutan bir nested table tipi kur (`CREATE TYPE`). Sonra `liste_cirosu` adında bir fonksiyon yaz: `p_subeler t_sube_listesi` alsın, o şubelerden çıkan kargoların toplam ücretini döndürsün. Liste boşsa 0.
tur: NESNE
nesne: liste_cirosu
ipucu: Listeyi SQL içinde tablo gibi okuyabilirsin. O zaman iş `IN (alt sorgu)` kadar kolaylaşır.
ipucu: `WHERE cikis_sube_id IN (SELECT column_value FROM TABLE(p_subeler))`, toplam için `NVL(SUM(ucret), 0)`.
baslangic:
CREATE OR REPLACE TYPE t_sube_listesi IS TABLE OF NUMBER;
/
CREATE OR REPLACE FUNCTION liste_cirosu(p_subeler IN t_sube_listesi) RETURN NUMBER IS
  v_toplam NUMBER;
BEGIN

END;
/
cozum:
CREATE OR REPLACE TYPE t_sube_listesi IS TABLE OF NUMBER;
/
CREATE OR REPLACE FUNCTION liste_cirosu(p_subeler IN t_sube_listesi) RETURN NUMBER IS
  v_toplam NUMBER;
BEGIN
  SELECT NVL(SUM(ucret), 0)
  INTO   v_toplam
  FROM   gonderi
  WHERE  cikis_sube_id IN (SELECT column_value FROM TABLE(p_subeler));
  RETURN v_toplam;
END;
/
test:
esit('Seyhan ve Ortahisar', say('SELECT liste_cirosu(t_sube_listesi(8, 9)) FROM dual'), 2157);
esit('Aynı şube listede iki kere yazılırsa ciro iki kere sayılmamalı', say('SELECT liste_cirosu(t_sube_listesi(5, 5)) FROM dual'), 1279);
esit('Tek şube', say('SELECT liste_cirosu(t_sube_listesi(5)) FROM dual'), 1279);
esit('Boş liste', say('SELECT liste_cirosu(t_sube_listesi()) FROM dual'), 0);
yanlis: Boş listede 0 yerine boş dönüyor.
CREATE OR REPLACE FUNCTION liste_cirosu(p_subeler IN t_sube_listesi) RETURN NUMBER IS
  v_toplam NUMBER;
BEGIN
  SELECT SUM(ucret) INTO v_toplam FROM gonderi WHERE cikis_sube_id IN (SELECT column_value FROM TABLE(p_subeler));
  RETURN v_toplam;
END;
/
yanlis: Listeyle birleştirince aynı şube iki kere yazıldığında ciro da iki kere sayılıyor. `IN` kullan.
CREATE OR REPLACE FUNCTION liste_cirosu(p_subeler IN t_sube_listesi) RETURN NUMBER IS
  v_toplam NUMBER;
BEGIN
  SELECT NVL(SUM(g.ucret), 0) INTO v_toplam FROM gonderi g JOIN TABLE(p_subeler) l ON l.column_value = g.cikis_sube_id;
  RETURN v_toplam;
END;
/
```
