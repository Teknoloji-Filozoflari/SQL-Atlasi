---
no: 34
ad: Cursor: satırları tek tek işlemek
kisim: 5
ozet: Birden çok satırı döngüyle gezmek. Cursor FOR döngüsü, açık cursor, parametre, FOR UPDATE.
---
`SELECT INTO` tek satır okur. Peki otuz satırı tek tek işlemen gerekiyorsa? O zaman sonucu bir kerede almaz, bir **cursor** açar ve satırları sırayla çekersin. Cursor'ı sorgu sonucunun üzerinde duran bir parmak gibi düşün: hangi satırdayız, sıradaki hangisi.

## En kolayı: cursor FOR döngüsü

On seferin dokuzunda ihtiyacın olan budur:

```iz Karşıyaka'nın kuryeleri
BEGIN
  FOR r IN (SELECT calisan_id, ad, prim
            FROM   calisan
            WHERE  sube_id = 7 AND gorev = 'Kurye'
            ORDER  BY calisan_id)
  LOOP --@ r.calisan_id, r.ad, r.prim | Sıradaki satır `r` içine kondu. Alanlara `r.ad` diye erişirsin.
    IF r.prim IS NULL THEN
      DBMS_OUTPUT.PUT_LINE(r.ad || ' yeni başlamış'); --@ r.calisan_id, r.ad, r.prim | Primi boş, bu dal çalıştı.
    ELSE
      DBMS_OUTPUT.PUT_LINE(r.ad || ' primi ' || r.prim); --@ r.calisan_id, r.ad, r.prim | Primi var.
    END IF;
  END LOOP;
END;
```

Cursor'ı açmak, satır çekmek, sonunu anlamak, kapatmak: hepsini Oracle yapıyor. `r` için değişken tanımlamana da gerek yok.

Sorguya ad vermek istersen `DECLARE` kısmında tanımlarsın, parametre bile alır:

```plsql
DECLARE
  CURSOR c_ekip(p_sube NUMBER) IS
    SELECT ad, gorev
    FROM   calisan
    WHERE  sube_id = p_sube AND ayrilis IS NULL
    ORDER  BY calisan_id;
BEGIN
  FOR s IN (SELECT sube_id, ad FROM sube WHERE sube_id IN (5, 9) ORDER BY sube_id) LOOP
    DBMS_OUTPUT.PUT_LINE(s.ad);
    FOR r IN c_ekip(s.sube_id) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || r.ad || ', ' || r.gorev);
    END LOOP;
  END LOOP;
END;
```

> [!is] Döngü içinde döngü
> Yukarıdaki kod her şube için ayrı sorgu çalıştırır. İki şubede fark etmez, iki bin şubede eder. Tek bir `JOIN` ile okuyup şube değişince başlık yazmak çok daha hızlıdır.

## Elle açmak

Ne zaman çekeceğine sen karar vermek istersen adımları tek tek yazarsın:

```iz Aç, çek, bitti mi, kapat
DECLARE
  CURSOR c IS
    SELECT takip_no, ucret FROM gonderi
    WHERE  cikis_sube_id = 9
    ORDER  BY gonderi_id;
  v_takip   gonderi.takip_no%TYPE;
  v_ucret   gonderi.ucret%TYPE;
  v_toplam  NUMBER := 0;
BEGIN
  OPEN c; --@ v_takip, v_ucret, v_toplam, c%ROWCOUNT | Sorgu çalıştırılmaya hazır. Henüz satır çekilmedi.
  LOOP
    FETCH c INTO v_takip, v_ucret; --@ v_takip, v_ucret, v_toplam, c%ROWCOUNT | Sıradaki satır çekilir. Satır kalmadıysa değişkenler **eski hallerinde** kalır.
    EXIT WHEN c%NOTFOUND;
    v_toplam := v_toplam + v_ucret; --@ v_takip, v_ucret, v_toplam, c%ROWCOUNT | Toplama ekle.
  END LOOP;
  CLOSE c; --@ v_toplam | Açtığını kapat. Kapatılmayan cursor'lar birikince `ORA-01000` çıkar.
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_toplam);
END;
```

`EXIT WHEN c%NOTFOUND` satırının yeri önemli: `FETCH`'in **hemen ardında** olmalı. Altta olursa son satır iki kere işlenir. Son adımda değişkenlerin hâlâ dolu olduğuna dikkat et.

| Özellik | Ne der? |
|---|---|
| `c%FOUND` / `c%NOTFOUND` | Son `FETCH` satır buldu mu |
| `c%ROWCOUNT` | Şimdiye kadar kaç satır çekildi |
| `c%ISOPEN` | Açık mı |

## Gezerken değiştirmek

Okuduğun satırı değiştireceksen, araya başkası girmesin diye satırları baştan kilitle. `WHERE CURRENT OF` "şu an üzerinde durduğum satır" demek:

```plsql
DECLARE
  CURSOR c IS
    SELECT calisan_id, ad, prim
    FROM   calisan
    WHERE  gorev = 'Kurye'
    FOR UPDATE OF prim;
  v_adet PLS_INTEGER := 0;
BEGIN
  FOR r IN c LOOP
    IF r.prim IS NULL THEN
      UPDATE calisan SET prim = 1000 WHERE CURRENT OF c;
      v_adet := v_adet + 1;
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(v_adet || ' kuryeye başlangıç primi verildi');
  ROLLBACK;
END;
```

Bu örnek de aslında tek bir `UPDATE ... WHERE gorev = 'Kurye' AND prim IS NULL` ile yapılırdı. Cursor, her satır için **farklı** ve SQL'e sığmayan bir iş varsa anlamlıdır.

## Cursor'ı dışarıya vermek: SYS_REFCURSOR

Uygulama (.NET, Java) veritabanından bir liste isteyecek. Prosedür listeyi değil, açık bir cursor'ı geri verir, uygulama satırları ondan okur:

```plsql
CREATE OR REPLACE PROCEDURE sube_kargolari(
  p_sube   IN  NUMBER,
  p_liste  OUT SYS_REFCURSOR
) IS
BEGIN
  OPEN p_liste FOR
    SELECT takip_no, durum FROM gonderi
    WHERE  cikis_sube_id = p_sube
    ORDER  BY gonderi_id;
END;
/
```

```plsql
DECLARE
  v_liste  SYS_REFCURSOR;
  v_takip  gonderi.takip_no%TYPE;
  v_durum  gonderi.durum%TYPE;
BEGIN
  sube_kargolari(9, v_liste);
  LOOP
    FETCH v_liste INTO v_takip, v_durum;
    EXIT WHEN v_liste%NOTFOUND;
    DBMS_OUTPUT.PUT_LINE(v_takip || ' ' || v_durum);
  END LOOP;
  CLOSE v_liste;
END;
```

İş yerinde "OUT parametresi `SYS_REFCURSOR` olan prosedür" görürsen anlamı budur: ekranın listesi oradan geliyor. Uygulama tarafını [[61]]. bölümde yazacağız.

```tahmin
Sorgu hiç satır getirmiyor. `FOR r IN (SELECT ...) LOOP ... END LOOP;` ne yapar?
- `NO_DATA_FOUND` hatası verir
* Hiç dönmeden geçer
- Bir kere döner, `r` boş olur
> Cursor döngüsü için "satır yok" hata değildir. Satır yoksa haber vermek istiyorsan bir sayaç tut ve döngüden sonra kontrol et.
```

```alistirma 34.1 Geciken teslimatlar
Seyhan'dan (8) çıkan ve söz verilen günden sonra teslim edilen kargoları `gonderi_id` sırasıyla yaz: `LK... 2 gün geç`. Gün farkı `TRUNC(teslim_tarihi) - soz_tarihi`. En sonda `Toplam: 2 kargo` gibi bir satır olsun.
tur: CIKTI
nesne: odev_34_1
ipucu: Geciken kargoları veren sorguyu önce tek başına yaz. Sonra `FOR` döngüsüyle gez, her turda bir satır yaz, bir sayaç artır.
ipucu: Koşullar `cikis_sube_id = 8` ve `TRUNC(teslim_tarihi) > soz_tarihi`. Toplam satırı `END LOOP`'tan sonra.
cozum:
CREATE OR REPLACE PROCEDURE odev_34_1 IS
  v_adet PLS_INTEGER := 0;
BEGIN
  FOR r IN (SELECT takip_no, TRUNC(teslim_tarihi) - soz_tarihi AS gun
            FROM   gonderi
            WHERE  cikis_sube_id = 8
            AND    TRUNC(teslim_tarihi) > soz_tarihi
            ORDER  BY gonderi_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE(r.takip_no || ' ' || r.gun || ' gün geç');
    v_adet := v_adet + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_adet || ' kargo');
END;
/
ek:
gonderi cikis_sube_id=8 soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-10 19:00:00' durum='TESLIM'
gonderi cikis_sube_id=8 soz_tarihi=DATE '2026-03-10' teslim_tarihi=TIMESTAMP '2026-03-11 00:00:00' durum='TESLIM'
yanlis: Söz verilen gün içinde teslim edilenler de geç sayılıyor. `teslim_tarihi` saat taşır, `TRUNC` ile güne indir.
CREATE OR REPLACE PROCEDURE odev_34_1 IS
  v_adet PLS_INTEGER := 0;
BEGIN
  FOR r IN (SELECT takip_no, TRUNC(teslim_tarihi) - soz_tarihi AS gun FROM gonderi WHERE cikis_sube_id = 8 AND teslim_tarihi > soz_tarihi ORDER BY gonderi_id) LOOP
    DBMS_OUTPUT.PUT_LINE(r.takip_no || ' ' || r.gun || ' gün geç');
    v_adet := v_adet + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Toplam: ' || v_adet || ' kargo');
END;
/
```

```alistirma 34.2 Şube başlıklı liste
Açılışı 2017'den önce olan şubeleri `sube_id` sırasıyla gez. Her şube için önce adını, altına iki boşluk girintiyle hâlâ çalışan **kuryelerinin** ad ve soyadını (`calisan_id` sırasıyla) yaz. Kuryesi yoksa `  (kurye yok)` yaz.
ipucu: İç içe iki döngü: dışta şubeler, içte o şubenin kuryeleri. İçteki hiç dönmediyse bunu bir sayaçtan anlarsın.
ipucu: İç sorgu dış döngünün satırını kullanır: `WHERE sube_id = s.sube_id AND gorev = 'Kurye' AND ayrilis IS NULL`. Sayacı her şubede 0'a çek.
tur: CIKTI
nesne: odev_34_2
cozum:
CREATE OR REPLACE PROCEDURE odev_34_2 IS
  v_adet PLS_INTEGER;
BEGIN
  FOR s IN (SELECT sube_id, ad FROM sube
            WHERE  acilis < DATE '2017-01-01' ORDER BY sube_id)
  LOOP
    DBMS_OUTPUT.PUT_LINE(s.ad);
    v_adet := 0;
    FOR k IN (SELECT ad, soyad FROM calisan
              WHERE  sube_id = s.sube_id AND gorev = 'Kurye' AND ayrilis IS NULL
              ORDER  BY calisan_id)
    LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || k.ad || ' ' || k.soyad);
      v_adet := v_adet + 1;
    END LOOP;
    IF v_adet = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  (kurye yok)');
    END IF;
  END LOOP;
END;
/
ek:
sube acilis=DATE '2017-01-01'
sube acilis=DATE '2016-12-31'
calisan ad='Eski' sube_id=952 ayrilis=DATE '2025-06-30'
calisan ad='Yeni' sube_id=951
yanlis: Ayrılmış kuryeler de listede. `ayrilis IS NULL` koşulu eksik.
CREATE OR REPLACE PROCEDURE odev_34_2 IS
  v_adet PLS_INTEGER;
BEGIN
  FOR s IN (SELECT sube_id, ad FROM sube WHERE acilis < DATE '2017-01-01' ORDER BY sube_id) LOOP
    DBMS_OUTPUT.PUT_LINE(s.ad);
    v_adet := 0;
    FOR k IN (SELECT ad, soyad FROM calisan WHERE sube_id = s.sube_id AND gorev = 'Kurye' ORDER BY calisan_id) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || k.ad || ' ' || k.soyad);
      v_adet := v_adet + 1;
    END LOOP;
    IF v_adet = 0 THEN DBMS_OUTPUT.PUT_LINE('  (kurye yok)'); END IF;
  END LOOP;
END;
/
```

```alistirma 34.3 Listeyi geri ver
`musteri_kargolari` adında bir prosedür yaz: `p_musteri` numarasını alsın, o müşterinin kargolarını (`takip_no`, `durum`, `ucret`) `p_liste` adlı `SYS_REFCURSOR` çıkış parametresiyle geri versin. En yeni kargo (`gonderi_id` büyük olan) başta olsun.
tur: NESNE
nesne: musteri_kargolari
ipucu: Sonucu ekrana yazma, cursor'ı aç ve çağırana bırak. `CLOSE` da yazma, onu alan kapatır.
ipucu: `OPEN p_liste FOR SELECT ... WHERE gonderen_id = p_musteri ORDER BY gonderi_id DESC;`
baslangic:
CREATE OR REPLACE PROCEDURE musteri_kargolari(
  p_musteri IN  NUMBER,
  p_liste   OUT SYS_REFCURSOR
) IS
BEGIN

END;
/
cozum:
CREATE OR REPLACE PROCEDURE musteri_kargolari(
  p_musteri IN  NUMBER,
  p_liste   OUT SYS_REFCURSOR
) IS
BEGIN
  OPEN p_liste FOR
    SELECT takip_no, durum, ucret
    FROM   gonderi
    WHERE  gonderen_id = p_musteri
    ORDER  BY gonderi_id DESC;
END;
/
test:
DECLARE
  c SYS_REFCURSOR; t gonderi.takip_no%TYPE; d gonderi.durum%TYPE; u gonderi.ucret%TYPE;
  v_ilk gonderi.takip_no%TYPE; v_bek gonderi.takip_no%TYPE; n NUMBER := 0;
BEGIN
  musteri_kargolari(3, c);
  LOOP
    FETCH c INTO t, d, u;
    EXIT WHEN c%NOTFOUND;
    n := n + 1;
    IF n = 1 THEN v_ilk := t; END IF;
  END LOOP;
  CLOSE c;
  SELECT MAX(takip_no) KEEP (DENSE_RANK LAST ORDER BY gonderi_id) INTO v_bek FROM gonderi WHERE gonderen_id = 3;
  esit('3 numaralı müşterinin kargo sayısı', n, 5);
  esit('Listenin ilk satırı en yeni kargo olmalı', v_ilk, v_bek);
END;
yanlis: En eski kargo başta geliyor.
CREATE OR REPLACE PROCEDURE musteri_kargolari(p_musteri IN NUMBER, p_liste OUT SYS_REFCURSOR) IS
BEGIN
  OPEN p_liste FOR SELECT takip_no, durum, ucret FROM gonderi WHERE gonderen_id = p_musteri ORDER BY gonderi_id;
END;
/
```
