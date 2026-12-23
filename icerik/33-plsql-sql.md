---
no: 33
ad: PL/SQL içinde SQL
kisim: 5
ozet: Blok içinden veri değiştirmek, kaç satır etkilendiğini bilmek, iki dilin arasındaki kapı.
---
PL/SQL'in içine `INSERT`, `UPDATE`, `DELETE`, `MERGE`, `COMMIT` olduğu gibi yazılır. Değişkenlerini de sorgunun içinde doğrudan kullanırsın. Bir bloğun yaptığı iş çoğunlukla budur: oku, karar ver, yaz.

Bu bölümde kendi kopyamızda çalışalım:

```sql
CREATE TABLE personel AS
SELECT calisan_id, ad, gorev, sube_id, maas, prim FROM calisan WHERE ayrilis IS NULL;
```

```plsql
DECLARE
  v_sube  personel.sube_id%TYPE := 6;
  v_oran  NUMBER := 0.05;
BEGIN
  UPDATE personel
  SET    maas = maas * (1 + v_oran)
  WHERE  sube_id = v_sube;

  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' kişiye zam yapıldı');
  COMMIT;
END;
```

`SQL%ROWCOUNT` son çalışan komutun kaç satırı etkilediğini söyler. Kardeşleri:

| Ad | Ne der? |
|---|---|
| `SQL%ROWCOUNT` | Kaç satır etkilendi |
| `SQL%FOUND` | En az bir satır var mıydı |
| `SQL%NOTFOUND` | Hiç yok muydu |

Hiçbir satıra denk gelmeyen `UPDATE` **hata vermez**, sessizce 0 der. O yüzden kontrol et:

```plsql
BEGIN
  UPDATE personel SET maas = 60000 WHERE calisan_id = 999;

  IF SQL%NOTFOUND THEN
    DBMS_OUTPUT.PUT_LINE('Böyle bir çalışan yok');
  END IF;
END;
```

## Değiştirdiğini geri okumak

Zam yaptın, yeni maaşı ekrana yazacaksın. Ayrıca `SELECT` atmana gerek yok:

```plsql
DECLARE
  v_ad   personel.ad%TYPE;
  v_maas personel.maas%TYPE;
BEGIN
  UPDATE personel
  SET    maas = maas + 1500
  WHERE  calisan_id = 111
  RETURNING ad, maas INTO v_ad, v_maas;

  DBMS_OUTPUT.PUT_LINE(v_ad || ' artık ' || v_maas || ' alıyor');
END;
```

{23ai+} Eski değeri de isteyebilirsin:

```plsql
DECLARE
  v_eski personel.maas%TYPE;
  v_yeni personel.maas%TYPE;
BEGIN
  UPDATE personel
  SET    maas = maas + 1500
  WHERE  calisan_id = 111
  RETURNING OLD maas, NEW maas INTO v_eski, v_yeni;

  DBMS_OUTPUT.PUT_LINE(v_eski || ' iken ' || v_yeni || ' oldu');
END;
```

`INSERT` için de geçerli. Kendiliğinden verilen numarayı öğrenmenin doğru yolu budur:

```sql
CREATE TABLE gorusme (
  no   NUMBER GENERATED ALWAYS AS IDENTITY,
  konu VARCHAR2(50 CHAR)
);
```

```plsql
DECLARE
  v_no gorusme.no%TYPE;
BEGIN
  INSERT INTO gorusme (konu) VALUES ('Zam talebi')
  RETURNING no INTO v_no;

  DBMS_OUTPUT.PUT_LINE('Yeni kayıt numarası: ' || v_no);
END;
```

`CREATE`, `ALTER`, `DROP` ise bloğun içine doğrudan yazılamaz, onu [[41]]. bölümde çözeceğiz.

## İki dil, tek transaction

Blok bitince `COMMIT` olmaz. PL/SQL'de yaptığın değişiklikler, dışarıda yaptığın gibi, sen `COMMIT` ya da `ROLLBACK` diyene kadar bekler. Yukarıda 111 numaraya iki kere zam yaptık ama `COMMIT` etmedik:

```sql
SELECT maas FROM personel WHERE calisan_id = 111;

ROLLBACK;

SELECT maas FROM personel WHERE calisan_id = 111;
```

`gorusme` tablosunu kuran `CREATE` komutu kendiliğinden `COMMIT` yaptığı için zamlar o anda kalıcı oldu, `ROLLBACK` bir şey değiştirmedi. [[26]]. bölümdeki tuzak burada da var.

> [!is] COMMIT kimin işi?
> Prosedürün içine alışkanlıkla `COMMIT` yazma. Onu çağıran belki dört iş birden yapıyor ve dördüncüsünde hata çıkınca hepsini geri almak istiyor. Genel kural: **`COMMIT`'i işi başlatan yapar.** Prosedür yalnızca kendi işini yapar.

## SQL'de var, PL/SQL'de yok

Bazı şeyler yalnızca SQL cümlesinin içinde çalışır:

```plsql hata
DECLARE
  v_ad VARCHAR2(40);
BEGIN
  v_ad := DECODE(1, 1, 'bir', 'başka');
END;
```

`DECODE`, `SUM`, `COUNT`, `LISTAGG`, `ROW_NUMBER` tek başına atanamaz. Gerekiyorsa `SELECT ... INTO` ile sorarsın. Tersi de var: `BOOLEAN` değişken 23ai'den eski sürümlerde SQL'e verilemez.

## Gidiş gelişin bedeli

PL/SQL ile SQL iki ayrı motor. Bloktan her `UPDATE` çağırdığında bir kapıdan geçilir. Bir kere geçmek bedava sayılır, yüz bin kere geçmek değildir:

```cizim Kapıdan kaç kere geçiyorsun?
boyut: 720 250
kap: 20 20 300 210 k1 | PL/SQL motoru
kap: 400 20 300 210 k2 | SQL motoru
kutu: a 50 70 240 bos | Döngü içinde UPDATE | 60 gidiş, 60 dönüş
kutu: b 50 155 240 bos | Tek UPDATE | 1 gidiş, 1 dönüş
kutu: c 430 110 240 bos | Tablolar
ok: a c cift
ok: b c cift
```

Bu yüzden ilk tercih her zaman tek SQL cümlesidir. Döngü şartsa [[40]]. bölümdeki `FORALL` kapıdan bir kere geçirir.

```tahmin
Bir blokta `UPDATE personel SET prim = 100 WHERE sube_id = 77` çalıştı. 77 numaralı şube yok. Ne olur?
- `NO_DATA_FOUND` hatası çıkar
* Hata çıkmaz, `SQL%ROWCOUNT` 0 olur
- Bütün satırlar güncellenir
> `NO_DATA_FOUND` yalnızca `SELECT INTO`'nun derdidir. `UPDATE` ve `DELETE` için "hiç satır yok" normal bir sonuçtur.
```

```alistirma 33.1 Şubeye zam
`zam_yap` adında bir prosedür yaz. Çalışınca `deneme_personel` tablosunda 4 numaralı şubedeki herkesin maaşını yüzde 10 artırsın ve kaç kişiye zam yaptığını `5 kişiye zam yapıldı` biçiminde yazsın. `COMMIT` yazma.
tur: NESNE
nesne: zam_yap
hazirlik:
DROP TABLE IF EXISTS deneme_personel PURGE;
CREATE TABLE deneme_personel AS SELECT calisan_id, ad, sube_id, maas FROM calisan;
baslangic:
CREATE OR REPLACE PROCEDURE zam_yap IS
BEGIN

END;
/
cozum:
CREATE OR REPLACE PROCEDURE zam_yap IS
BEGIN
  UPDATE deneme_personel
  SET    maas = maas * 1.10
  WHERE  sube_id = 4;

  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' kişiye zam yapıldı');
END;
/
test:
zam_yap;
esit('Maaşı yüzde 10 artan kişi', say('SELECT COUNT(*) FROM deneme_personel d JOIN calisan c ON c.calisan_id = d.calisan_id WHERE d.maas = c.maas * 1.1'), 5);
esit('Maaşı değişmeyen kişi', say('SELECT COUNT(*) FROM deneme_personel d JOIN calisan c ON c.calisan_id = d.calisan_id WHERE d.maas = c.maas'), 21);
---
ROLLBACK;
esit('Prosedür COMMIT yapmamalı: ROLLBACK sonrası maaşı farklı kalan kişi', say('SELECT COUNT(*) FROM deneme_personel d JOIN calisan c ON c.calisan_id = d.calisan_id WHERE d.maas <> c.maas'), 0);
yanlis: Bütün şirkete zam yapılmış.
CREATE OR REPLACE PROCEDURE zam_yap IS
BEGIN
  UPDATE deneme_personel SET maas = maas * 1.10;
END;
/
```

```alistirma 33.2 Varsa artır, yoksa ekle
`sayac_artir` adında bir prosedür yaz. `sayac` tablosunda bugünün satırı (`gun = TRUNC(SYSDATE)`) varsa `adet`'i 1 artırsın, yoksa `adet = 1` ile yeni satır eklesin. `MERGE` kullanmadan, `SQL%ROWCOUNT` ya da `SQL%NOTFOUND` ile çöz.
tur: NESNE
nesne: sayac_artir
hazirlik:
DROP TABLE IF EXISTS sayac PURGE;
CREATE TABLE sayac (gun DATE PRIMARY KEY, adet NUMBER NOT NULL);
ipucu: Önce `UPDATE` dene. Hiçbir satır etkilenmediyse `INSERT` yap.
cozum:
CREATE OR REPLACE PROCEDURE sayac_artir IS
BEGIN
  UPDATE sayac
  SET    adet = adet + 1
  WHERE  gun = TRUNC(SYSDATE);

  IF SQL%NOTFOUND THEN
    INSERT INTO sayac (gun, adet) VALUES (TRUNC(SYSDATE), 1);
  END IF;
END;
/
test:
DELETE FROM sayac;
sayac_artir;
esit('İlk çağrıdan sonra adet', say('SELECT SUM(adet) FROM sayac'), 1);
sayac_artir;
sayac_artir;
esit('Üç çağrıdan sonra adet', say('SELECT SUM(adet) FROM sayac'), 3);
esit('Satır sayısı 1 kalmalı', say('SELECT COUNT(*) FROM sayac'), 1);
yanlis: Yalnızca artırıyor, satır yoksa hiçbir şey olmuyor.
CREATE OR REPLACE PROCEDURE sayac_artir IS
BEGIN
  UPDATE sayac SET adet = adet + 1 WHERE gun = TRUNC(SYSDATE);
END;
/
```
