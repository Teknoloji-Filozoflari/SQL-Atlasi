---
no: 38
ad: Trigger
kisim: 5
ozet: Tabloya bir şey olunca kendiliğinden çalışan kod. Ne işe yarar, neden dikkat ister.
---
**Trigger**, bir olay olunca Oracle'ın kendiliğinden çalıştırdığı bloktur. "Bu tabloya her satır eklendiğinde şunu yap" dersin. Kimin, hangi programdan eklediği fark etmez, kimse unutamaz.

## İlk trigger: değişikliğin izini tut

Maaşlar değiştiğinde eskisini, yenisini, kimin ne zaman değiştirdiğini kaydedelim:

```sql
CREATE TABLE maas_izi (
  calisan_id  NUMBER,
  eski        NUMBER,
  yeni        NUMBER,
  kim         VARCHAR2(128),
  ne_zaman    TIMESTAMP DEFAULT SYSTIMESTAMP
);
```

```plsql
CREATE OR REPLACE TRIGGER trg_maas_izi
AFTER UPDATE OF maas ON calisan
FOR EACH ROW
WHEN (OLD.maas <> NEW.maas)
BEGIN
  INSERT INTO maas_izi (calisan_id, eski, yeni, kim)
  VALUES (:OLD.calisan_id, :OLD.maas, :NEW.maas, USER);
END;
/
```

```sql
UPDATE calisan SET maas = maas + 2000 WHERE sube_id = 6 AND gorev = 'Kurye';

SELECT calisan_id, eski, yeni, kim FROM maas_izi ORDER BY calisan_id;
```

Biz yalnızca `UPDATE` yazdık, `maas_izi` kendiliğinden doldu. Parça parça:

| Parça | Anlamı |
|---|---|
| `AFTER UPDATE OF maas` | `maas` sütunu güncellendikten sonra |
| `FOR EACH ROW` | Değişen her satır için bir kere |
| `WHEN (...)` | Yalnızca bu şart doğruysa. Burada `:` yok |
| `:OLD`, `:NEW` | Satırın değişmeden önceki ve sonraki hali |

`INSERT`'te `:OLD` boştur, `DELETE`'te `:NEW` boştur.

> [!bilgi] ROLLBACK edersem?
> Trigger'ın yaptığı iş, onu tetikleyen işlemle **aynı transaction**'dadır. Zammı geri alırsan izi de gider. Çoğu zaman istediğin budur.

## BEFORE: yazılmadan önce düzelt ya da engelle

`BEFORE` trigger satır tabloya girmeden çalışır, `:NEW` değerlerini değiştirebilir:

```plsql
CREATE OR REPLACE TRIGGER trg_musteri_duzelt
BEFORE INSERT OR UPDATE ON musteri
FOR EACH ROW
BEGIN
  :NEW.ad     := TRIM(:NEW.ad);
  :NEW.eposta := LOWER(TRIM(:NEW.eposta));

  IF INSERTING THEN
    :NEW.kayit_tarihi := NVL(:NEW.kayit_tarihi, TRUNC(SYSDATE));
  END IF;
END;
/
```

```sql
INSERT INTO musteri (musteri_id, ad, tip, sehir, eposta)
VALUES (90, '  Lale Yıldız ', 'BIREYSEL', 'Bolu', ' Lale@Ornek.COM ');

SELECT '[' || ad || ']' AS ad, eposta, CASE WHEN kayit_tarihi = TRUNC(SYSDATE) THEN 'bugün' END AS kayit
FROM   musteri
WHERE  musteri_id = 90;

ROLLBACK;
```

`INSERTING`, `UPDATING`, `DELETING` hangi olay olduğunu söyler. Engellemek için hata çıkarırsın:

```plsql
CREATE OR REPLACE TRIGGER trg_gonderi_silme
BEFORE DELETE ON gonderi
FOR EACH ROW
WHEN (OLD.durum = 'TESLIM')
BEGIN
  RAISE_APPLICATION_ERROR(-20300, :OLD.takip_no || ' teslim edilmiş, silinemez');
END;
/
```

```sql hata
DELETE FROM gonderi WHERE gonderi_id = 1001;
```

## Satır başına mı, komut başına mı?

`FOR EACH ROW` yazmazsan trigger komut başına bir kere çalışır, kaç satır etkilendiğine bakmaz. `:OLD` ve `:NEW` orada yoktur:

```plsql
CREATE OR REPLACE TRIGGER trg_tarife_haber
AFTER INSERT OR UPDATE OR DELETE ON tarife
BEGIN
  DBMS_OUTPUT.PUT_LINE('Tarife değişti, değiştiren: ' || USER);
END;
/
```

```plsql
BEGIN
  UPDATE tarife SET fiyat = fiyat * 1.1;
  DBMS_OUTPUT.PUT_LINE(SQL%ROWCOUNT || ' satır değişti');
  ROLLBACK;
END;
```

On satır değişti ama trigger bir kere konuştu. Sıra şöyledir:

```cizim Bir UPDATE sırasında çalışma sırası
boyut: 720 150
kap: 150 15 420 115 bos | Her satır için tekrar
kutu: a 5 55 120 k1 | BEFORE | komut, 1 kere
kutu: b 170 55 115 k2 | BEFORE | her satırda
kutu: c 305 55 110 k4 | Değişim | satır yazılır
kutu: d 435 55 115 k2 | AFTER | her satırda
kutu: e 595 55 120 k1 | AFTER | komut, 1 kere
ok: a b
ok: b c
ok: c d
ok: d e
```

## Mutating table hatası

İşte trigger yazan herkesin bir gün gördüğü hata. Satır trigger'ı içinden, o sırada değişmekte olan tabloya bakmaya çalışırsan:

```plsql
CREATE OR REPLACE TRIGGER trg_maas_tavan
AFTER UPDATE OF maas ON calisan
FOR EACH ROW
DECLARE
  v_ort NUMBER;
BEGIN
  SELECT AVG(maas) INTO v_ort FROM calisan;
  IF :NEW.maas > v_ort * 5 THEN
    RAISE_APPLICATION_ERROR(-20302, 'Maaş ortalamanın 5 katını geçemez');
  END IF;
END;
/
```

```sql hata
UPDATE calisan SET maas = 60000 WHERE calisan_id = 111;
```

Tablo değişimin ortasında, ortalaması henüz belli değil, Oracle da "bakamazsın" diyor. Çözüm **bileşik trigger** (compound trigger): satırlar geçerken not al, komut bitince kontrol et.

```plsql
CREATE OR REPLACE TRIGGER trg_maas_tavan
FOR UPDATE OF maas ON calisan
COMPOUND TRIGGER

  g_en_yuksek NUMBER := 0;

  AFTER EACH ROW IS
  BEGIN
    g_en_yuksek := GREATEST(g_en_yuksek, :NEW.maas);
  END AFTER EACH ROW;

  AFTER STATEMENT IS
    v_ort NUMBER;
  BEGIN
    SELECT AVG(maas) INTO v_ort FROM calisan;
    IF g_en_yuksek > v_ort * 5 THEN
      RAISE_APPLICATION_ERROR(-20302, 'Maaş ortalamanın 5 katını geçemez');
    END IF;
  END AFTER STATEMENT;

END;
/
```

```sql
UPDATE calisan SET maas = 60000 WHERE calisan_id = 111;

ROLLBACK;
```

```sql hata
UPDATE calisan SET maas = 900000 WHERE calisan_id = 111;
```

## View'ın trigger'ı: INSTEAD OF

İki tablodan oluşan view'a `INSERT` atılamaz. `INSTEAD OF` trigger "onun yerine şunu yap" der:

```plsql
CREATE OR REPLACE VIEW ekip AS
SELECT c.calisan_id, c.ad, s.ad AS sube
FROM   calisan c JOIN sube s ON s.sube_id = c.sube_id;

CREATE OR REPLACE TRIGGER trg_ekip_tasi
INSTEAD OF UPDATE ON ekip
FOR EACH ROW
BEGIN
  UPDATE calisan
  SET    sube_id = (SELECT sube_id FROM sube WHERE ad = :NEW.sube)
  WHERE  calisan_id = :OLD.calisan_id;
END;
/
```

```sql
UPDATE ekip SET sube = 'Nilüfer' WHERE calisan_id = 111;

SELECT ad, sube_id FROM calisan WHERE calisan_id = 111;

ROLLBACK;
```

## Trigger yazmadan önce

> [!dikkat] Görünmeyen kod
> Biri `UPDATE` yazar, arkada altı trigger çalışır, üçü başka tabloları günceller, onların da trigger'ı vardır. "Bu değer nereden değişti?" sorusunun cevabı saatler sürer. Trigger güçlüdür ama **görünmezdir**.

- Kural sütun kuralıyla ([[27]]. bölüm) yazılabiliyorsa trigger yazma. `CHECK`, `NOT NULL`, foreign key daha hızlı ve açıktır. İki tabloya birden bakan kuralda ise trigger, aynı anda yazan iki kişiyi kaçırabilir. Doğru yolları [[65]]. bölümde.
- Numara vermek için `IDENTITY` var, trigger gerekmez.
- İş kuralını prosedüre koy. Trigger'ı iz tutmaya ve asla atlanmaması gereken kontrollere sakla.
- Trigger satır başına çalışır. Milyon satırlık toplu yükleme, trigger yüzünden dakikalar yerine saatler sürebilir.

Bir tabloda beklemediğin bir şey oluyorsa ilk bakacağın yer:

```sql
SELECT trigger_name, trigger_type, triggering_event, status
FROM   user_triggers
WHERE  table_name = 'CALISAN'
ORDER  BY trigger_name;
```

Geçici olarak kapatmak: `ALTER TRIGGER trg_maas_izi DISABLE`, açmak: `ENABLE`.

Bu bölümün trigger'ları ana tablolarımızın üstünde duruyor ve sonraki bölümlerde şaşırtabilir. Denemelerin bitince sil:

```sql
DROP TRIGGER trg_maas_izi;
DROP TRIGGER trg_maas_tavan;
DROP TRIGGER trg_musteri_duzelt;
DROP TRIGGER trg_gonderi_silme;
DROP TRIGGER trg_tarife_haber;
```

```tahmin
`FOR EACH ROW` olan bir `AFTER UPDATE` trigger'ı var. `UPDATE calisan SET maas = maas WHERE sube_id = 99` çalıştı (99 numaralı şube yok). Trigger kaç kere çalışır?
* 0
- 1
- Hata çıkar
> Satır trigger'ı değişen satır kadar çalışır, burada hiç satır yok. Komut trigger'ı olsaydı (`FOR EACH ROW` yazmasaydı) yine de bir kere çalışırdı.
```

```alistirma 38.1 Durum değişikliğinin izi
`deneme_kargo` tablosunda `durum` her **değiştiğinde** `durum_izi` tablosuna kargo numarasını, eski ve yeni durumu yazan `trg_durum_izi` trigger'ını yaz. Aynı değer yeniden yazılırsa iz oluşmasın.
tur: NESNE
nesne: trg_durum_izi
ipucu: Güncellemeden sonra, her satır için çalışan bir trigger. Eski ve yeni değer aynıysa hiç çalışmasın.
ipucu: `AFTER UPDATE OF durum ON deneme_kargo FOR EACH ROW WHEN (OLD.durum <> NEW.durum)`. Gövdede `:OLD.durum` ve `:NEW.durum`.
hazirlik:
DROP TABLE IF EXISTS deneme_kargo PURGE;
CREATE TABLE deneme_kargo AS SELECT gonderi_id, durum FROM gonderi;
DROP TABLE IF EXISTS durum_izi PURGE;
CREATE TABLE durum_izi (gonderi_id NUMBER, eski VARCHAR2(20), yeni VARCHAR2(20), ne_zaman DATE DEFAULT SYSDATE);
cozum:
CREATE OR REPLACE TRIGGER trg_durum_izi
AFTER UPDATE OF durum ON deneme_kargo
FOR EACH ROW
WHEN (OLD.durum <> NEW.durum)
BEGIN
  INSERT INTO durum_izi (gonderi_id, eski, yeni)
  VALUES (:OLD.gonderi_id, :OLD.durum, :NEW.durum);
END;
/
test:
UPDATE deneme_kargo SET durum = 'TESLIM' WHERE gonderi_id = 1050;
esit('Bir değişiklik, bir iz', say(q'[SELECT COUNT(*) FROM durum_izi WHERE gonderi_id = 1050 AND yeni = 'TESLIM' AND eski <> 'TESLIM']'), 1);
---
DELETE FROM durum_izi;
UPDATE deneme_kargo SET durum = 'IADE' WHERE gonderi_id IN (1001, 1002, 1003);
esit('Üç satır, üç iz', say('SELECT COUNT(*) FROM durum_izi'), 3);
esit('Her izde kargonun kendi eski durumu yazmalı', say(q'[SELECT COUNT(*) FROM durum_izi i JOIN gonderi g ON g.gonderi_id = i.gonderi_id WHERE i.eski = g.durum AND i.yeni = 'IADE']'), 3);
---
DELETE FROM durum_izi;
UPDATE deneme_kargo SET durum = durum;
esit('Değer değişmeden yazılırsa iz olmamalı', say('SELECT COUNT(*) FROM durum_izi'), 0);
yanlis: Değer aynı kalsa da iz yazıyor.
CREATE OR REPLACE TRIGGER trg_durum_izi
AFTER UPDATE OF durum ON deneme_kargo
FOR EACH ROW
BEGIN
  INSERT INTO durum_izi (gonderi_id, eski, yeni) VALUES (:OLD.gonderi_id, :OLD.durum, :NEW.durum);
END;
/
yanlis: Eski ve yeni durum yer değiştirmiş.
CREATE OR REPLACE TRIGGER trg_durum_izi
AFTER UPDATE OF durum ON deneme_kargo
FOR EACH ROW
WHEN (OLD.durum <> NEW.durum)
BEGIN
  INSERT INTO durum_izi (gonderi_id, eski, yeni) VALUES (:OLD.gonderi_id, :NEW.durum, :OLD.durum);
END;
/
```

```alistirma 38.2 Yazılırken düzelt
`deneme_telefon` tablosuna kayıt eklenirken ya da güncellenirken `telefon` içindeki rakam olmayan her şeyi silen ve başındaki `0`'ı atan `trg_telefon` trigger'ını yaz. `0 (532) 111-22 33` şuna dönsün: `5321112233`.
tur: NESNE
nesne: trg_telefon
hazirlik:
DROP TABLE IF EXISTS deneme_telefon PURGE;
CREATE TABLE deneme_telefon (no NUMBER, telefon VARCHAR2(30));
ipucu: Yazılacak değeri değiştirmek için trigger **önce** çalışmalı. Hem eklemede hem güncellemede.
ipucu: `BEFORE INSERT OR UPDATE OF telefon`. Gövdede `REGEXP_REPLACE(:NEW.telefon, '[^0-9]', '')` rakam dışını siler, `LTRIM(..., '0')` baştaki sıfırı.
cozum:
CREATE OR REPLACE TRIGGER trg_telefon
BEFORE INSERT OR UPDATE OF telefon ON deneme_telefon
FOR EACH ROW
BEGIN
  :NEW.telefon := LTRIM(REGEXP_REPLACE(:NEW.telefon, '[^0-9]', ''), '0');
END;
/
test:
INSERT INTO deneme_telefon VALUES (1, '0 (532) 111-22 33');
esit('Eklerken', say('SELECT TO_NUMBER(telefon) FROM deneme_telefon WHERE no = 1'), 5321112233);
UPDATE deneme_telefon SET telefon = '0212-444 0 444' WHERE no = 1;
esit('Güncellerken', say('SELECT TO_NUMBER(telefon) FROM deneme_telefon WHERE no = 1'), 2124440444);
esit('Baştaki sıfır kalmamalı', say('SELECT LENGTH(telefon) FROM deneme_telefon WHERE no = 1'), 10);
yanlis: Yalnızca eklerken çalışıyor, güncellemede bozuk hali kalıyor.
CREATE OR REPLACE TRIGGER trg_telefon
BEFORE INSERT ON deneme_telefon
FOR EACH ROW
BEGIN
  :NEW.telefon := LTRIM(REGEXP_REPLACE(:NEW.telefon, '[^0-9]', ''), '0');
END;
/
yanlis: Yalnızca boşluklar ve ayraçlar silinmiş, tire kalıyor. "Rakam olmayan her şey" için `[^0-9]`.
CREATE OR REPLACE TRIGGER trg_telefon
BEFORE INSERT OR UPDATE OF telefon ON deneme_telefon
FOR EACH ROW
BEGIN
  :NEW.telefon := LTRIM(TRANSLATE(:NEW.telefon, '1 ()', '1'), '0');
END;
/
```
