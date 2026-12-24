---
no: 42
ad: Tablo döndüren fonksiyonlar, SQL macro ve nesne tipleri
kisim: 5
ozet: Fonksiyonu FROM içinde tablo gibi kullanmanın üç yolu.
---
Fonksiyon tek değer döndürür demiştik. Ama bir fonksiyon **bir tablo** da döndürebilir ve onu `FROM` içinde kullanırsın. Bir view'dan farkı parametre alabilmesidir.

## Nesne tipi: satırın şekli

Önce döndürülecek satırın şeklini tarif ederiz. `OBJECT` tipi bir satır, `TABLE OF` tipi onların listesi:

```plsql
CREATE OR REPLACE TYPE t_gun_satiri AS OBJECT (
  gun      DATE,
  kabul    NUMBER,
  teslim   NUMBER
);
/

CREATE OR REPLACE TYPE t_gun_tablosu AS TABLE OF t_gun_satiri;
/
```

## Pipelined fonksiyon: satırları aka aka vermek

`PIPE ROW` her satırı hazır olur olmaz dışarı verir. Bütün listeyi bellekte biriktirmez:

```plsql
CREATE OR REPLACE FUNCTION gun_gun(
  p_bas IN DATE,
  p_son IN DATE
) RETURN t_gun_tablosu PIPELINED IS
  v_kabul  NUMBER;
  v_teslim NUMBER;
  v_gun    DATE := p_bas;
BEGIN
  WHILE v_gun <= p_son LOOP
    SELECT COUNT(CASE WHEN TRUNC(kabul_tarihi)  = v_gun THEN 1 END),
           COUNT(CASE WHEN TRUNC(teslim_tarihi) = v_gun THEN 1 END)
    INTO   v_kabul, v_teslim
    FROM   gonderi;

    PIPE ROW (t_gun_satiri(v_gun, v_kabul, v_teslim));
    v_gun := v_gun + 1;
  END LOOP;
  RETURN;
END;
/
```

```sql
SELECT gun, kabul, teslim
FROM   gun_gun(DATE '2026-03-09', DATE '2026-03-15')
ORDER  BY gun;
```

Kargo olmayan günler de listede, çünkü günleri fonksiyon üretiyor. Eski kodlarda `FROM TABLE(gun_gun(...))` biçimini görürsün, aynı şey.

## SQL macro: fonksiyon değil, sorgu kalıbı

{19c+} Pipelined fonksiyonda PL/SQL çalışır, dolayısıyla iki motor arasında gidip gelinir. **SQL macro** ise sorgunun **metnini** döndürür. Oracle o metni senin sorgunun içine yapıştırır ve hepsini tek sorgu olarak çalıştırır:

```plsql
CREATE OR REPLACE FUNCTION subenin_kargolari(p_sube IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[
    SELECT gonderi_id, takip_no, hizmet, durum, ucret
    FROM   gonderi
    WHERE  cikis_sube_id = subenin_kargolari.p_sube
  ]';
END;
/
```

```sql
SELECT hizmet, COUNT(*) AS adet, SUM(ucret) AS ciro
FROM   subenin_kargolari(7)
GROUP  BY hizmet
ORDER  BY hizmet;
```

Parametreli view gibi. Metnin içinde parametreye `fonksiyon_adi.parametre` diye erişilir. Injection tehlikesi yok, çünkü parametre metne yapıştırılmıyor, bind gibi davranıyor.

{21c+} Tek değerlik hali de var. Aynı hesabı her sorguda yeniden yazmak yerine:

```plsql
CREATE OR REPLACE FUNCTION gecikme(p_soz DATE, p_teslim DATE)
  RETURN VARCHAR2 SQL_MACRO(SCALAR) IS
BEGIN
  RETURN 'GREATEST(TRUNC(p_teslim) - p_soz, 0)';
END;
/
```

```sql
SELECT cikis_sube_id, SUM(gecikme(soz_tarihi, teslim_tarihi)) AS toplam_gecikme
FROM   gonderi
WHERE  teslim_tarihi IS NOT NULL
GROUP  BY cikis_sube_id
ORDER  BY toplam_gecikme DESC, cikis_sube_id;
```

Bu sorguda PL/SQL hiç çalışmadı. Oracle `gecikme(...)` yerine `GREATEST(...)` ifadesini koydu.

| | View | Pipelined | SQL macro |
|---|---|---|---|
| Parametre alır | Hayır | Evet | Evet |
| Döngü, `IF` yazılır | Hayır | Evet | Hayır (yalnızca metni kurarken) |
| Hız | Düz sorgu | PL/SQL gidiş gelişi | Düz sorgu |
| Sürüm | Hepsi | Hepsi | `TABLE` {19c+}, `SCALAR` {21c+} |

## Nesne tipinin metodu da olur

Oracle nesne tipine fonksiyon da konabilir. Gündelik işte seyrek görürsün, tanıman yeter:

```plsql
CREATE OR REPLACE TYPE t_koli AS OBJECT (
  en NUMBER, boy NUMBER, yukseklik NUMBER,
  MEMBER FUNCTION desi RETURN NUMBER
);
/

CREATE OR REPLACE TYPE BODY t_koli AS
  MEMBER FUNCTION desi RETURN NUMBER IS
  BEGIN
    RETURN CEIL(en * boy * yukseklik / 3000);
  END;
END;
/

DECLARE
  k t_koli := t_koli(40, 30, 20);
BEGIN
  DBMS_OUTPUT.PUT_LINE('Desi: ' || k.desi());
END;
/
```

Tabloda sütun tipi olarak nesne kullanmak mümkündür ama önermem: araçların çoğu gösteremez, sonradan değiştirmesi zordur. Nesne tipini veri taşımak için kullan, saklamak için değil.

```tahmin
Bir raporda `subenin_kargolari(7)` SQL macro'su ile aynı işi yapan pipelined fonksiyon var. Tabloda milyonlarca satır var ve sorgunun sonunda `WHERE durum = 'IADE'` yazıyor. Hangisi genelde daha hızlıdır?
- Pipelined, çünkü satırları aka aka verir
* SQL macro, çünkü Oracle `durum = 'IADE'` şartını sorgunun içine işleyip index kullanabilir
- Fark etmez
> Pipelined fonksiyon kapalı kutudur, Oracle içini göremez: fonksiyon bütün satırları üretir, eleme sonra yapılır.
```

```alistirma 42.1 Parametreli liste
`musteri_gecmisi` adında bir **SQL macro** (tablo) yaz: `p_musteri` alsın, o müşterinin kargolarını (`takip_no`, `kabul_tarihi`, `durum`, `ucret`) versin.
tur: NESNE
nesne: musteri_gecmisi
sart: SQL_MACRO => SQL macro olmalı.
ipucu: SQL macro sonucu değil, sorgunun metnini döndürür. Parametreyi metnin içine değer olarak yapıştırmazsın, adıyla yazarsın.
ipucu: Metnin içi: `SELECT takip_no, kabul_tarihi, durum, ucret FROM gonderi WHERE gonderen_id = musteri_gecmisi.p_musteri`
baslangic:
CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[

  ]';
END;
/
cozum:
CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[
    SELECT takip_no, kabul_tarihi, durum, ucret
    FROM   gonderi
    WHERE  gonderen_id = musteri_gecmisi.p_musteri
  ]';
END;
/
test:
esit('1 numaralı müşterinin kargo sayısı', say('SELECT COUNT(*) FROM musteri_gecmisi(1)'), 9);
esit('Hiç kargosu olmayan müşteri', say('SELECT COUNT(*) FROM musteri_gecmisi(13)'), 0);
esit('Ücret sütunu gelmeli', say('SELECT COUNT(ucret) FROM musteri_gecmisi(3)'), 5);
esit('Bütün sütunları gerçek kargoyla aynı olan satır', say('SELECT COUNT(*) FROM musteri_gecmisi(3) m JOIN gonderi g ON g.takip_no = m.takip_no AND g.durum = m.durum AND g.ucret = m.ucret AND g.kabul_tarihi = m.kabul_tarihi AND g.gonderen_id = 3'), 5);
yanlis: Yazım yanlış sütuna bakıyor.
CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[
    SELECT takip_no, kabul_tarihi, durum, ucret FROM gonderi WHERE kurye_id = musteri_gecmisi.p_musteri
  ]';
END;
/
yanlis: Müşterinin gönderdiklerine değil, ona gelenlere bakıyor.
CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN VARCHAR2 SQL_MACRO(TABLE) IS
BEGIN
  RETURN q'[
    SELECT takip_no, kabul_tarihi, durum, ucret FROM gonderi WHERE varis_sube_id = musteri_gecmisi.p_musteri
  ]';
END;
/
dogru: Parametre fonksiyon adı olmadan yazılmış
CREATE OR REPLACE FUNCTION musteri_gecmisi(p_musteri IN NUMBER)
  RETURN CLOB SQL_MACRO IS
BEGIN
  RETURN 'SELECT g.takip_no, g.kabul_tarihi, g.durum, g.ucret FROM gonderi g WHERE g.gonderen_id = p_musteri';
END;
/
```

```alistirma 42.2 Metni satırlara böl
`parcala` adında, `t_metinler` (`TABLE OF VARCHAR2(200)`) döndüren pipelined bir fonksiyon yaz: `p_metin` içindeki virgülle ayrılmış parçaları, başındaki ve sonundaki boşlukları silerek satır satır versin. `'Ankara, İzmir,Bursa'` üç satır olsun. `p_metin` boşsa hiç satır gelmesin.
tur: NESNE
nesne: parcala
ipucu: Bir döngüde sırayla birinci, ikinci, üçüncü parçayı al. Parça kalmayınca döngüden çık.
ipucu: `REGEXP_SUBSTR(p_metin, '[^,]+', 1, i)` i'inci parçayı verir, parça kalmayınca `NULL` olur. Her parçayı `PIPE ROW (TRIM(…))` ile yolla.
baslangic:
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
BEGIN

  RETURN;
END;
/
cozum:
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
  v_parca VARCHAR2(200);
  i       PLS_INTEGER := 1;
BEGIN
  LOOP
    v_parca := REGEXP_SUBSTR(p_metin, '[^,]+', 1, i);
    EXIT WHEN v_parca IS NULL;
    PIPE ROW (TRIM(v_parca));
    i := i + 1;
  END LOOP;
  RETURN;
END;
/
test:
esit('Üç parça', say(q'[SELECT COUNT(*) FROM TABLE(parcala('Ankara, İzmir,Bursa'))]'), 3);
esit('Boşluklar silinmeli', say(q'[SELECT COUNT(*) FROM TABLE(parcala('Ankara, İzmir,Bursa')) WHERE column_value = 'İzmir']'), 1);
esit('Virgülsüz tek parça', say(q'[SELECT COUNT(*) FROM TABLE(parcala('Van')) WHERE column_value = 'Van']'), 1);
esit('Parçanın içindeki boşluk durmalı', say(q'[SELECT COUNT(*) FROM TABLE(parcala('Afyon Merkez , Van')) WHERE column_value = 'Afyon Merkez']'), 1);
esit('Boş metin', say('SELECT COUNT(*) FROM TABLE(parcala(NULL))'), 0);
yanlis: Boşlukları silmiyor.
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
  v VARCHAR2(200); i PLS_INTEGER := 1;
BEGIN
  LOOP
    v := REGEXP_SUBSTR(p_metin, '[^,]+', 1, i);
    EXIT WHEN v IS NULL;
    PIPE ROW (v);
    i := i + 1;
  END LOOP;
  RETURN;
END;
/
yanlis: Son virgülden sonrası unutulmuş.
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
  v VARCHAR2(4000) := p_metin; n PLS_INTEGER;
BEGIN
  LOOP
    n := INSTR(v, ',');
    EXIT WHEN n = 0 OR n IS NULL;
    PIPE ROW (TRIM(SUBSTR(v, 1, n - 1)));
    v := SUBSTR(v, n + 1);
  END LOOP;
  RETURN;
END;
/
yanlis: Bütün boşlukları siliyor, `Afyon Merkez` de `AfyonMerkez` oluyor.
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
  v VARCHAR2(200); i PLS_INTEGER := 1;
BEGIN
  LOOP
    v := REGEXP_SUBSTR(REPLACE(p_metin, ' '), '[^,]+', 1, i);
    EXIT WHEN v IS NULL;
    PIPE ROW (v);
    i := i + 1;
  END LOOP;
  RETURN;
END;
/
dogru: INSTR ve SUBSTR ile
CREATE OR REPLACE TYPE t_metinler AS TABLE OF VARCHAR2(200);
/
CREATE OR REPLACE FUNCTION parcala(p_metin IN VARCHAR2) RETURN t_metinler PIPELINED IS
  v VARCHAR2(4000) := p_metin; n PLS_INTEGER;
BEGIN
  WHILE v IS NOT NULL LOOP
    n := INSTR(v || ',', ',');
    PIPE ROW (TRIM(SUBSTR(v, 1, n - 1)));
    v := SUBSTR(v, n + 1);
  END LOOP;
  RETURN;
END;
/
```
