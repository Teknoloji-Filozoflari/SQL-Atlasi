---
no: 62
ad: Bitirme projesi
kisim: 8
ozet: Bir e-postayla gelen işi baştan sona kur: tablo, view, paket, trigger, gece işi, rapor ve yetki. Sekiz adım, her birinin kontrolü var.
---
Son bölümde yeni konu yok. Bir iş var ve onu sen yapacaksın. Bölge müdürü Selin Hanım'dan bir e-posta geldi:

> [!is] Gecikme tazminatı
> Merhaba, geç teslim ettiğimiz kargolar için müşteriye ücretin bir kısmını geri vereceğiz. Standartta 1 gün gecikme yüzde 10, 2-3 gün yüzde 25, 4 gün ve sonrası yüzde 50. Hızlıda aynı basamaklar yüzde 25, 50 ve 100. Aynı gün kargosu bir gün bile geciktiyse hepsi. Ama hiçbir kargo için 150 lirayı geçmesin.
>
> Kurumsal müşterinin carisine işleyelim, bireysele geri ödeyelim. Ücretini henüz ödememiş olan tabii beklesin. Ödediğimiz tazminat bir daha değişmesin, kim ne zaman onaylamış görelim. Şube müdürlerine de bir tablo lazım.
>
> Selin

## Önce soruları sor

Gerçek işlerde istek hep böyle gelir: çoğu belli, birkaç yeri açık. Kod yazmadan önce açık yerleri kapat. Selin Hanım'a soruldu, cevaplar şöyle:

| Soru | Cevap |
|---|---|
| Kaç gün geciktiğini neye göre sayıyoruz? | Söz verilen güne göre. Saat önemli değil, gün farkı. |
| Henüz teslim edilmemiş kargolar? | Hayır, yalnızca `TESLIM` olanlar. İadeler de girmiyor. |
| Ücretin yarısını ödemiş olan? | Tamamı ödenene kadar bekler. |
| Aynı kargo iki kere işlenirse? | Olmamalı. Bir kargo, en çok bir tazminat. |
| Oranlar değişir mi? | Değişir. O yüzden koda değil tabloya. |

## Plan

```cizim Kuracağın sistem
boyut: 940 400
kutu: gon 20 40 170 bos | gonderi | geç kalanlar
kutu: ode 20 130 170 bos | odeme | ödendi mi?
kutu: kur 20 220 170 k2 | tazminat_kural | 1. adım
kutu: vw 270 130 190 k1 | geciken_kargo | 2. adım, view
kutu: pk 530 130 180 k1 | tazminat_pkg | 4. adım, paket
kutu: tz 750 130 170 k2 | tazminat | 3. adım
kutu: iz 750 30 170 k3 | tazminat_iz | 5. adım, trigger
kutu: is 530 30 180 k3 | Gece işi | 7. adım
kutu: rp 270 330 190 g1 | Şube raporu | 6. adım
kutu: rl 640 330 170 g1 | Muhasebe rolü | 8. adım
ok: gon vw
ok: ode vw
ok: kur vw
ok: vw pk
ok: pk tz
ok: tz iz
ok: is pk
ok: vw rp
ok: pk rl kesik
ok: tz rl kesik
```

Her adım bir öncekinin üstüne kurulur, o yüzden her sorunun sonunda **Gereken** satırı var. Bir adımı atlamak istersen önce onun çözümünü çalıştır, yoksa sonraki adım `ORA-00942` (tablo yok) verir. Çözümü her sorunun altındaki düğme açıyor. Adları soruda yazdığı gibi kullan, kontrol onları arıyor.

## Kurallar tabloya

```alistirma 62.1 Kural tablosu
`tazminat_kural` tablosunu kur: `hizmet`, `gun_alt`, `gun_ust`, `oran`. `gun_ust` boşsa "ve sonrası" demek, diğerleri boş olamaz. Yanlış kural girilemesin:

- Aynı hizmet için aynı `gun_alt` iki kere olamaz.
- `hizmet` yalnızca `STANDART`, `HIZLI` ya da `AYNI_GUN` olabilir.
- `oran` 0'dan büyük, en çok 100.
- `gun_alt` en az 1, `gun_ust` ondan küçük olamaz.

Sonra e-postadaki kuralları gir: STANDART ve HIZLI için üçer satır, AYNI_GUN için bir satır.
ipucu: Her cümleyi bir kısıta çevir. "Aynı hizmet için aynı `gun_alt` iki kere olamaz" iki sütunlu bir birincil anahtar. `CHECK` koşulu boş değerde itiraz etmez ([[27]]. bölüm).
ipucu: `PRIMARY KEY (hizmet, gun_alt)`, `CHECK (hizmet IN (…))`, `CHECK (oran > 0 AND oran <= 100)`, `CHECK (gun_alt >= 1)`, `CHECK (gun_ust >= gun_alt)`. Sonuncusu `gun_ust` boşken satırı geçirir.
tur: NESNE
nesne: tazminat_kural
hazirlik:
DROP TABLE IF EXISTS tazminat_kural CASCADE CONSTRAINTS PURGE;
cozum:
CREATE TABLE tazminat_kural (
  hizmet  VARCHAR2(10) NOT NULL,
  gun_alt NUMBER(3)    NOT NULL,
  gun_ust NUMBER(3),
  oran    NUMBER(3)    NOT NULL,
  CONSTRAINT tazminat_kural_pk        PRIMARY KEY (hizmet, gun_alt),
  CONSTRAINT tazminat_kural_hizmet_ck CHECK (hizmet IN ('STANDART', 'HIZLI', 'AYNI_GUN')),
  CONSTRAINT tazminat_kural_oran_ck   CHECK (oran > 0 AND oran <= 100),
  CONSTRAINT tazminat_kural_alt_ck    CHECK (gun_alt >= 1),
  CONSTRAINT tazminat_kural_ust_ck    CHECK (gun_ust >= gun_alt)
);

INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES
  ('STANDART', 1, 1,    10),
  ('STANDART', 2, 3,    25),
  ('STANDART', 4, NULL, 50),
  ('HIZLI',    1, 1,    25),
  ('HIZLI',    2, 3,    50),
  ('HIZLI',    4, NULL, 100),
  ('AYNI_GUN', 1, NULL, 100);

COMMIT;
test:
esit('Kural sayısı', say('SELECT COUNT(*) FROM tazminat_kural'), 7);
---
DECLARE
  PROCEDURE sina(p_h VARCHAR2, p_gun NUMBER, p_bek NUMBER) IS
  BEGIN
    esit(p_h || ', ' || p_gun || ' gün', say('SELECT SUM(oran) FROM tazminat_kural WHERE hizmet = ''' || p_h || ''' AND ' || p_gun || ' BETWEEN gun_alt AND NVL(gun_ust, 999)'), p_bek);
  END;
BEGIN
  sina('STANDART', 1, 10); sina('STANDART', 2, 25); sina('STANDART', 3, 25); sina('STANDART', 4, 50); sina('STANDART', 30, 50);
  sina('HIZLI', 1, 25); sina('HIZLI', 2, 50); sina('HIZLI', 3, 50); sina('HIZLI', 4, 100); sina('HIZLI', 9, 100); sina('AYNI_GUN', 1, 100);
END;
---
hata_bekle('Aynı basamak ikinci kez girememeli', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('HIZLI', 2, 5, 60)]', -1);
---
hata_bekle('Olmayan hizmet girememeli', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('GECE', 1, NULL, 50)]', -2290);
---
hata_bekle('Oran 100''den büyük olamaz', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('HIZLI', 9, NULL, 101)]', -2290);
---
hata_bekle('Oran 0 olamaz', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('HIZLI', 9, NULL, 0)]', -2290);
---
hata_bekle('gun_ust, gun_alt''tan küçük olamaz', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('HIZLI', 9, 5, 50)]', -2290);
---
hata_bekle('gun_alt 0 olamaz', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('HIZLI', 0, 0, 50)]', -2290);
---
hata_bekle('Oran boş olamaz', q'[INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust) VALUES ('HIZLI', 9, NULL)]', -1400);
---
hata_bekle('Hizmet boş olamaz', q'[INSERT INTO tazminat_kural (gun_alt, gun_ust, oran) VALUES (9, NULL, 50)]', -1400);
---
INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('AYNI_GUN', 20, 20, 1);
INSERT INTO tazminat_kural (hizmet, gun_alt, gun_ust, oran) VALUES ('AYNI_GUN', 21, NULL, 100);
esit('Oran 1 ve 100 girilebilmeli', say(q'[SELECT COUNT(*) FROM tazminat_kural WHERE hizmet = 'AYNI_GUN' AND gun_alt >= 20]'), 2);
yanlis: Kısıtlar yok, her şey girilebiliyor.
CREATE TABLE tazminat_kural (hizmet VARCHAR2(10), gun_alt NUMBER(3), gun_ust NUMBER(3), oran NUMBER(3));
INSERT INTO tazminat_kural VALUES ('STANDART', 1, 1, 10), ('STANDART', 2, 3, 25), ('STANDART', 4, NULL, 50), ('HIZLI', 1, 1, 25), ('HIZLI', 2, 3, 50), ('HIZLI', 4, NULL, 100), ('AYNI_GUN', 1, NULL, 100);
COMMIT;
yanlis: `BETWEEN 0 AND 100` sıfırı da içeri alır, istenen "0'dan büyük".
CREATE TABLE tazminat_kural (hizmet VARCHAR2(10) NOT NULL CHECK (hizmet IN ('STANDART', 'HIZLI', 'AYNI_GUN')), gun_alt NUMBER(3) NOT NULL CHECK (gun_alt >= 1), gun_ust NUMBER(3),
  oran NUMBER(3) NOT NULL CHECK (oran BETWEEN 0 AND 100), PRIMARY KEY (hizmet, gun_alt), CHECK (gun_ust >= gun_alt));
INSERT INTO tazminat_kural VALUES ('STANDART', 1, 1, 10), ('STANDART', 2, 3, 25), ('STANDART', 4, NULL, 50), ('HIZLI', 1, 1, 25), ('HIZLI', 2, 3, 50), ('HIZLI', 4, NULL, 100), ('AYNI_GUN', 1, NULL, 100);
COMMIT;
dogru: Kısıt adları verilmeden, satırlar tek tek
CREATE TABLE tazminat_kural (hizmet VARCHAR2(10) NOT NULL CHECK (hizmet IN ('STANDART', 'HIZLI', 'AYNI_GUN')), gun_alt NUMBER(3) NOT NULL CHECK (gun_alt > 0), gun_ust NUMBER(3),
  oran NUMBER(5,2) NOT NULL CHECK (oran > 0 AND oran <= 100), PRIMARY KEY (gun_alt, hizmet), CHECK (gun_ust IS NULL OR gun_ust >= gun_alt));
INSERT INTO tazminat_kural VALUES ('STANDART', 1, 1, 10);
INSERT INTO tazminat_kural VALUES ('STANDART', 2, 3, 25);
INSERT INTO tazminat_kural VALUES ('STANDART', 4, NULL, 50);
INSERT INTO tazminat_kural VALUES ('HIZLI', 1, 1, 25);
INSERT INTO tazminat_kural VALUES ('HIZLI', 2, 3, 50);
INSERT INTO tazminat_kural VALUES ('HIZLI', 4, NULL, 100);
INSERT INTO tazminat_kural VALUES ('AYNI_GUN', 1, NULL, 100);
COMMIT;
```

## Büyük sorgu

Projenin kalbi bu. İş yerindeki iç içe SELECT'lerin çoğu böyle doğar: önce satırları bul, sonra hesapla, sonra eşleştir, en sonda karar ver. Tek hamlede yazma. En içteki sorguyu yaz, çalıştır, sonucuna bak, sonra bir kat dışına çık.

```alistirma 62.2 Geciken kargolar
`geciken_kargo` view'ını yaz. Geç teslim edilen her kargo için tek satır, şu sütunlarla:

- `gonderi_id`, `takip_no`, `musteri_id` (gönderen), `hizmet`, `ucret`
- `gun`: kaç gün geciktiği
- `oran`: kural tablosundan
- `tutar`: ücretin o yüzdesi, kuruşa yuvarlanmış, en çok 150
- `sekil`: ücretin tamamı ödenmediyse `BEKLE`, müşteri kurumsalsa `MAHSUP`, bireyselse `GERI_ODE`

Gereken: 62.1'deki `tazminat_kural`.
ipucu:
Dört kat düşün:

1. En içte `gonderi` ile `musteri`, yalnızca geç teslim edilenler ve gün farkı.
2. Aynı yerde o kargo için ödenen toplam. `odeme`yi `JOIN` ile bağlarsan iki parça ödenen kargo iki satır olur, bir alt sorgu yaz.
3. Bir dışında gün sayısını kurala bağla.
4. En dışta tutar, sınır ve şekil.
ipucu: `durum = 'TESLIM' AND TRUNC(teslim_tarihi) > soz_tarihi`, `NVL((SELECT SUM(tutar) FROM odeme …), 0)`, `gun BETWEEN gun_alt AND NVL(gun_ust, gun)`, `LEAST(ROUND(…, 2), 150)`
tur: NESNE
nesne: geciken_kargo
hazirlik:
DROP VIEW IF EXISTS geciken_kargo;
cozum:
CREATE OR REPLACE VIEW geciken_kargo AS
SELECT x.gonderi_id,
       x.takip_no,
       x.musteri_id,
       x.hizmet,
       x.ucret,
       x.gun,
       k.oran,
       LEAST(ROUND(x.ucret * k.oran / 100, 2), 150) AS tutar,
       CASE
         WHEN x.odenen < x.ucret    THEN 'BEKLE'
         WHEN x.tip    = 'KURUMSAL' THEN 'MAHSUP'
         ELSE 'GERI_ODE'
       END AS sekil
FROM  (SELECT g.gonderi_id,
              g.takip_no,
              g.gonderen_id AS musteri_id,
              g.hizmet,
              g.ucret,
              m.tip,
              TRUNC(g.teslim_tarihi) - g.soz_tarihi AS gun,
              NVL((SELECT SUM(o.tutar)
                   FROM   odeme o
                   WHERE  o.gonderi_id = g.gonderi_id), 0) AS odenen
       FROM   gonderi g
       JOIN   musteri m ON m.musteri_id = g.gonderen_id
       WHERE  g.durum = 'TESLIM'
       AND    TRUNC(g.teslim_tarihi) > g.soz_tarihi) x
JOIN   tazminat_kural k ON  k.hizmet = x.hizmet
                        AND x.gun BETWEEN k.gun_alt AND NVL(k.gun_ust, x.gun);
test:
dogru('Önce 62.1 adımı gerekiyor: tazminat_kural tablosu', say(q'[SELECT COUNT(*) FROM user_tables WHERE table_name = 'TAZMINAT_KURAL']') = 1);
---
esit('Geciken kargo', say('SELECT COUNT(*) FROM geciken_kargo'), 17);
---
esit('LK2600418: 2 gün geç, 140 liranın yüzde 25''i', say('SELECT tutar FROM geciken_kargo WHERE gonderi_id = 1001'), 35);
esit('LK2601158: kuruşa yuvarlama', say('SELECT tutar FROM geciken_kargo WHERE gonderi_id = 1021'), 21.38);
esit('LK2601491: 150 lira sınırı', say('SELECT tutar FROM geciken_kargo WHERE gonderi_id = 1030'), 150);
esit('LK2601713: hızlı, 1 gün', say('SELECT tutar FROM geciken_kargo WHERE gonderi_id = 1036'), 35);
esit('gun toplamı', say('SELECT SUM(gun) FROM geciken_kargo'), 31);
esit('musteri_id gönderen olmalı', say('SELECT COUNT(*) FROM geciken_kargo k JOIN gonderi g ON g.gonderi_id = k.gonderi_id AND g.gonderen_id = k.musteri_id'), 17);
---
esit('BEKLE', say(q'[SELECT COUNT(*) FROM geciken_kargo WHERE sekil = 'BEKLE']'), 1);
esit('MAHSUP', say(q'[SELECT COUNT(*) FROM geciken_kargo WHERE sekil = 'MAHSUP']'), 10);
esit('GERI_ODE', say(q'[SELECT COUNT(*) FROM geciken_kargo WHERE sekil = 'GERI_ODE']'), 6);
---
UPDATE odeme SET tutar = tutar - 40 WHERE gonderi_id = 1001;
esit('Ücretin 100 lirası ödenmişse BEKLE', say(q'[SELECT COUNT(*) FROM geciken_kargo WHERE gonderi_id = 1001 AND sekil = 'BEKLE']'), 1);
INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (999999, 1001, 'KART', 40, DATE '2026-03-26');
esit('Kalan 40 lira da gelince tek satır, GERI_ODE', say(q'[SELECT COUNT(*) FROM geciken_kargo WHERE gonderi_id = 1001 AND sekil = 'GERI_ODE']'), 1);
---
UPDATE tazminat_kural SET oran = 20 WHERE hizmet = 'STANDART' AND gun_alt = 1;
esit('Kural değişince tutar da değişmeli', say('SELECT tutar FROM geciken_kargo WHERE gonderi_id = 1002'), 19);
---
UPDATE gonderi SET durum = 'IADE' WHERE gonderi_id = 1021;
esit('İade edilen kargo listede olmamalı', say('SELECT COUNT(*) FROM geciken_kargo WHERE gonderi_id = 1021'), 0);
UPDATE gonderi SET teslim_tarihi = soz_tarihi + 23/24 WHERE gonderi_id = 1036;
esit('Söz verilen günün akşamı teslim edilen geç sayılmamalı', say('SELECT COUNT(*) FROM geciken_kargo WHERE gonderi_id = 1036'), 0);
UPDATE gonderi SET teslim_tarihi = soz_tarihi + 1 + 22/24 WHERE gonderi_id = 1036;
esit('Ertesi gün akşamı teslim edilen 1 gün gecikmiştir', say('SELECT gun FROM geciken_kargo WHERE gonderi_id = 1036'), 1);
yanlis: `odeme` JOIN ile bağlanmış: ödemesi olmayan kargo kayboluyor, iki parça ödenen ikiye katlanıyor.
CREATE OR REPLACE VIEW geciken_kargo AS
SELECT g.gonderi_id, g.takip_no, g.gonderen_id AS musteri_id, g.hizmet, g.ucret, TRUNC(g.teslim_tarihi) - g.soz_tarihi AS gun, k.oran,
       LEAST(ROUND(g.ucret * k.oran / 100, 2), 150) AS tutar,
       CASE WHEN o.tutar < g.ucret THEN 'BEKLE' WHEN m.tip = 'KURUMSAL' THEN 'MAHSUP' ELSE 'GERI_ODE' END AS sekil
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
JOIN   odeme o ON o.gonderi_id = g.gonderi_id
JOIN   tazminat_kural k ON k.hizmet = g.hizmet AND TRUNC(g.teslim_tarihi) - g.soz_tarihi BETWEEN k.gun_alt AND NVL(k.gun_ust, 999)
WHERE  g.durum = 'TESLIM';
yanlis: `gun_ust` boşken `BETWEEN` hiçbir satırı tutmaz, 4 gün ve sonrası kayboluyor.
CREATE OR REPLACE VIEW geciken_kargo AS
SELECT x.*, k.oran, LEAST(ROUND(x.ucret * k.oran / 100, 2), 150) AS tutar, 'GERI_ODE' AS sekil
FROM  (SELECT gonderi_id, takip_no, gonderen_id AS musteri_id, hizmet, ucret, TRUNC(teslim_tarihi) - soz_tarihi AS gun FROM gonderi WHERE durum = 'TESLIM') x
JOIN   tazminat_kural k ON k.hizmet = x.hizmet AND x.gun BETWEEN k.gun_alt AND k.gun_ust;
yanlis: Saat farkı da sayılıyor, söz verilen günün akşamı teslim edilen geç görünüyor.
CREATE OR REPLACE VIEW geciken_kargo AS
SELECT x.*, k.oran, LEAST(ROUND(x.ucret * k.oran / 100, 2), 150) AS tutar,
       CASE WHEN (SELECT NVL(SUM(o.tutar), 0) FROM odeme o WHERE o.gonderi_id = x.gonderi_id) < x.ucret THEN 'BEKLE' WHEN m.tip = 'KURUMSAL' THEN 'MAHSUP' ELSE 'GERI_ODE' END AS sekil
FROM  (SELECT gonderi_id, takip_no, gonderen_id AS musteri_id, hizmet, ucret, CEIL(teslim_tarihi - soz_tarihi) AS gun FROM gonderi WHERE durum = 'TESLIM' AND teslim_tarihi > soz_tarihi) x
JOIN   musteri m ON m.musteri_id = x.musteri_id
JOIN   tazminat_kural k ON k.hizmet = x.hizmet AND x.gun BETWEEN k.gun_alt AND NVL(k.gun_ust, x.gun);
dogru: WITH ile, ödemeyi önce toplayarak
CREATE OR REPLACE VIEW geciken_kargo AS
WITH odenen AS (SELECT gonderi_id, SUM(tutar) AS toplam FROM odeme GROUP BY gonderi_id)
SELECT g.gonderi_id, g.takip_no, g.gonderen_id AS musteri_id, g.hizmet, g.ucret, TRUNC(g.teslim_tarihi) - g.soz_tarihi AS gun, k.oran,
       LEAST(ROUND(g.ucret * k.oran / 100, 2), 150) AS tutar,
       CASE WHEN COALESCE(o.toplam, 0) < g.ucret THEN 'BEKLE' WHEN m.tip = 'KURUMSAL' THEN 'MAHSUP' ELSE 'GERI_ODE' END AS sekil
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
LEFT JOIN odenen o ON o.gonderi_id = g.gonderi_id
JOIN   tazminat_kural k ON k.hizmet = g.hizmet AND TRUNC(g.teslim_tarihi) - g.soz_tarihi >= k.gun_alt AND (k.gun_ust IS NULL OR TRUNC(g.teslim_tarihi) - g.soz_tarihi <= k.gun_ust)
WHERE  g.durum = 'TESLIM';
```

View doğruysa artık bütün karar tek yerde duruyor. Kural değişirse tabloda bir satır değişir, kod değişmez.

## Kayıt defteri

View hep bugünkü durumu gösterir. Müşteriye söz verilen tutar ise değişmemeli, kural yarın değişse bile. O yüzden onu ayrı bir tabloya yazacağız.

```alistirma 62.3 Tazminat tablosu
`tazminat` tablosunu kur:

- `tazminat_id`: kendiliğinden artan birincil anahtar
- `gonderi_id`: gerçek bir kargo, boş olamaz, **bir kargo için tek satır**
- `gun`, `oran`, `tutar`: boş olamaz, `tutar` 0'dan büyük, en çok 150
- `sekil`: `BEKLE`, `MAHSUP` ya da `GERI_ODE`, boş olamaz
- `durum`: `BEKLIYOR`, `ONAYLANDI` ya da `ODENDI`. Verilmezse `BEKLIYOR` olsun
- `kayit_tarihi`: verilmezse o an
ipucu: "Verilmezse şu olsun" bir `DEFAULT`, "bir kargo için tek satır" bir `UNIQUE` kısıtı. "Gerçek bir kargo" ise yabancı anahtar.
ipucu: `NUMBER GENERATED ALWAYS AS IDENTITY`, `DEFAULT 'BEKLIYOR' NOT NULL`, `DEFAULT SYSDATE NOT NULL`, `CHECK (tutar > 0 AND tutar <= 150)`
tur: NESNE
nesne: tazminat
hazirlik:
DROP TABLE IF EXISTS tazminat CASCADE CONSTRAINTS PURGE;
cozum:
CREATE TABLE tazminat (
  tazminat_id  NUMBER GENERATED ALWAYS AS IDENTITY,
  gonderi_id   NUMBER(8)    NOT NULL,
  gun          NUMBER(3)    NOT NULL,
  oran         NUMBER(3)    NOT NULL,
  tutar        NUMBER(8, 2) NOT NULL,
  sekil        VARCHAR2(10) NOT NULL,
  durum        VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL,
  kayit_tarihi DATE         DEFAULT SYSDATE    NOT NULL,
  CONSTRAINT tazminat_pk         PRIMARY KEY (tazminat_id),
  CONSTRAINT tazminat_gonderi_uk UNIQUE (gonderi_id),
  CONSTRAINT tazminat_gonderi_fk FOREIGN KEY (gonderi_id) REFERENCES gonderi (gonderi_id),
  CONSTRAINT tazminat_tutar_ck   CHECK (tutar > 0 AND tutar <= 150),
  CONSTRAINT tazminat_sekil_ck   CHECK (sekil IN ('BEKLE', 'MAHSUP', 'GERI_ODE')),
  CONSTRAINT tazminat_durum_ck   CHECK (durum IN ('BEKLIYOR', 'ONAYLANDI', 'ODENDI'))
);
test:
INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (1005, 1, 10, 12.5, 'MAHSUP');
esit('Varsayılan durum BEKLIYOR', say(q'[SELECT COUNT(*) FROM tazminat WHERE gonderi_id = 1005 AND durum = 'BEKLIYOR']'), 1);
esit('Tarih kendiliğinden dolmalı', say('SELECT COUNT(*) FROM tazminat WHERE gonderi_id = 1005 AND kayit_tarihi > SYSDATE - 1'), 1);
esit('Numara kendiliğinden gelmeli', say('SELECT COUNT(tazminat_id) FROM tazminat WHERE gonderi_id = 1005'), 1);
hata_bekle('Aynı kargo ikinci kez girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (1005, 1, 10, 10, 'MAHSUP')]', -1);
---
hata_bekle('Olmayan kargo girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (99, 1, 10, 10, 'MAHSUP')]', -2291);
---
hata_bekle('150 lira 1 kuruş girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (1006, 1, 10, 150.01, 'MAHSUP')]', -2290);
---
hata_bekle('0 lira girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (1006, 1, 10, 0, 'MAHSUP')]', -2290);
---
hata_bekle('Bilinmeyen şekil girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) VALUES (1006, 1, 10, 10, 'HEDIYE')]', -2290);
---
hata_bekle('Bilinmeyen durum girememeli', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil, durum) VALUES (1006, 1, 10, 10, 'MAHSUP', 'BELKI')]', -2290);
---
hata_bekle('Tutar boş olamaz', q'[INSERT INTO tazminat (gonderi_id, gun, oran, sekil) VALUES (1006, 1, 10, 'MAHSUP')]', -1400);
hata_bekle('Kargo boş olamaz', q'[INSERT INTO tazminat (gun, oran, tutar, sekil) VALUES (1, 10, 10, 'MAHSUP')]', -1400);
hata_bekle('Gün boş olamaz', q'[INSERT INTO tazminat (gonderi_id, oran, tutar, sekil) VALUES (1006, 10, 10, 'MAHSUP')]', -1400);
hata_bekle('Oran boş olamaz', q'[INSERT INTO tazminat (gonderi_id, gun, tutar, sekil) VALUES (1006, 1, 10, 'MAHSUP')]', -1400);
hata_bekle('Şekil boş olamaz', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar) VALUES (1006, 1, 10, 10)]', -1400);
hata_bekle('Durum boş bırakılamaz', q'[INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil, durum) VALUES (1006, 1, 10, 10, 'MAHSUP', NULL)]', -1400);
---
INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil, durum) VALUES (1006, 1, 10, 150, 'BEKLE', 'ONAYLANDI');
INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil, durum) VALUES (1007, 1, 10, 0.01, 'GERI_ODE', 'ODENDI');
esit('150 lira da 1 kuruş da girilebilmeli', say('SELECT SUM(tutar) FROM tazminat WHERE gonderi_id IN (1006, 1007)'), 150.01);
yanlis: Aynı kargo iki kere girebiliyor.
CREATE TABLE tazminat (tazminat_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY, gonderi_id NUMBER(8) NOT NULL REFERENCES gonderi, gun NUMBER(3) NOT NULL, oran NUMBER(3) NOT NULL,
  tutar NUMBER(8,2) NOT NULL CHECK (tutar > 0 AND tutar <= 150), sekil VARCHAR2(10) NOT NULL CHECK (sekil IN ('BEKLE', 'MAHSUP', 'GERI_ODE')),
  durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL CHECK (durum IN ('BEKLIYOR', 'ONAYLANDI', 'ODENDI')), kayit_tarihi DATE DEFAULT SYSDATE NOT NULL);
yanlis: `tutar < 150` sınırın kendisini dışarıda bırakır, 150 liralık tazminat yazılamaz.
CREATE TABLE tazminat (tazminat_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY, gonderi_id NUMBER(8) NOT NULL UNIQUE REFERENCES gonderi, gun NUMBER(3) NOT NULL, oran NUMBER(3) NOT NULL,
  tutar NUMBER(8,2) NOT NULL CHECK (tutar > 0 AND tutar < 150), sekil VARCHAR2(10) NOT NULL CHECK (sekil IN ('BEKLE', 'MAHSUP', 'GERI_ODE')),
  durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL CHECK (durum IN ('BEKLIYOR', 'ONAYLANDI', 'ODENDI')), kayit_tarihi DATE DEFAULT SYSDATE NOT NULL);
yanlis: `gun`, `oran` ve `sekil` boş kalabiliyor. `CHECK (sekil IN (…))` boş değere itiraz etmez.
CREATE TABLE tazminat (tazminat_id NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY, gonderi_id NUMBER(8) NOT NULL UNIQUE REFERENCES gonderi, gun NUMBER(3), oran NUMBER(3),
  tutar NUMBER(8,2) NOT NULL CHECK (tutar > 0 AND tutar <= 150), sekil VARCHAR2(10) CHECK (sekil IN ('BEKLE', 'MAHSUP', 'GERI_ODE')),
  durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL CHECK (durum IN ('BEKLIYOR', 'ONAYLANDI', 'ODENDI')), kayit_tarihi DATE DEFAULT SYSDATE NOT NULL);
dogru: Kısıtlar sütunun yanında, BY DEFAULT kimlik
CREATE TABLE tazminat (tazminat_id NUMBER GENERATED BY DEFAULT AS IDENTITY PRIMARY KEY, gonderi_id NUMBER(8) NOT NULL UNIQUE REFERENCES gonderi, gun NUMBER(3) NOT NULL, oran NUMBER(5,2) NOT NULL,
  tutar NUMBER(8,2) NOT NULL CHECK (tutar BETWEEN 0.01 AND 150), sekil VARCHAR2(10) NOT NULL CHECK (sekil IN ('BEKLE', 'MAHSUP', 'GERI_ODE')),
  durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL CHECK (durum IN ('BEKLIYOR', 'ONAYLANDI', 'ODENDI')), kayit_tarihi TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL);
```

## İşi yapan paket

Uygulama tabloya doğrudan dokunmayacak, bu paketi çağıracak. Dikkat edeceğin iki şey var. Birincisi, iki kere çalıştırmak zarar vermemeli: gece işi yarıda kalır, biri elle bir daha başlatır. İkincisi, paket `COMMIT` yazmamalı: kaydetmeye çağıran karar verir ([[33]]. bölüm).

```alistirma 62.4 tazminat_pkg
Üç iş yapan paketi yaz:

- `olustur(p_adet OUT)`: `geciken_kargo`daki kargolardan `tazminat`ta olmayanları ekler, kaç tane eklediğini `p_adet`e yazar. Eskiden `BEKLE` olanların ödemesi geldiyse `sekil`lerini de günceller (bunlar `p_adet`e sayılmaz).
- `onayla(p_tazminat_id)`: `BEKLIYOR` olanı `ONAYLANDI` yapar. Kayıt yoksa `-20621`, `BEKLIYOR` değilse ya da şekli `BEKLE` ise `-20620` hatası verir.
- `bekleyen(p_musteri_id)`: o müşterinin henüz `ODENDI` olmamış tazminatlarının toplamını döndürür, yoksa 0.

Paket `COMMIT` yazmasın, kaydetmek çağıranın işi. Gereken: 62.2'deki `geciken_kargo` ve 62.3'teki `tazminat`.
ipucu: `olustur` için döngü gerekmez, tek bir `INSERT … SELECT` yeni kargoları ekler, ardından tek bir `UPDATE` bekleyenlere bakar. `onayla`da önce kaydı oku ve kilitle, sonra karar ver.
ipucu: `WHERE NOT EXISTS (…)`, hemen ardından `p_adet := SQL%ROWCOUNT`. `SELECT … INTO … FOR UPDATE`, `EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20621, …)`. Toplamda `NVL(SUM(…), 0)`.
tur: NESNE
nesne: tazminat_pkg
baslangic:
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur  (p_adet OUT NUMBER);
  PROCEDURE onayla   (p_tazminat_id IN NUMBER);
  FUNCTION  bekleyen (p_musteri_id  IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/

CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  ...
END tazminat_pkg;
/
cozum:
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur  (p_adet OUT NUMBER);
  PROCEDURE onayla   (p_tazminat_id IN NUMBER);
  FUNCTION  bekleyen (p_musteri_id  IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/

CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS

  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil)
    SELECT k.gonderi_id, k.gun, k.oran, k.tutar, k.sekil
    FROM   geciken_kargo k
    WHERE  NOT EXISTS (SELECT 1
                       FROM   tazminat t
                       WHERE  t.gonderi_id = k.gonderi_id);
    p_adet := SQL%ROWCOUNT;

    UPDATE tazminat t
    SET    t.sekil = (SELECT k.sekil
                      FROM   geciken_kargo k
                      WHERE  k.gonderi_id = t.gonderi_id)
    WHERE  t.sekil = 'BEKLE'
    AND    EXISTS (SELECT 1
                   FROM   geciken_kargo k
                   WHERE  k.gonderi_id = t.gonderi_id
                   AND    k.sekil <> 'BEKLE');
  END olustur;

  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
    v_durum tazminat.durum%TYPE;
    v_sekil tazminat.sekil%TYPE;
  BEGIN
    SELECT durum, sekil
    INTO   v_durum, v_sekil
    FROM   tazminat
    WHERE  tazminat_id = p_tazminat_id
    FOR UPDATE;

    IF v_durum <> 'BEKLIYOR' OR v_sekil = 'BEKLE' THEN
      RAISE_APPLICATION_ERROR(-20620, 'Bu tazminat onaylanamaz: ' || v_durum || ', ' || v_sekil);
    END IF;

    UPDATE tazminat
    SET    durum = 'ONAYLANDI'
    WHERE  tazminat_id = p_tazminat_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20621, 'Böyle bir tazminat yok: ' || p_tazminat_id);
  END onayla;

  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS
    v_toplam NUMBER;
  BEGIN
    SELECT NVL(SUM(t.tutar), 0)
    INTO   v_toplam
    FROM   tazminat t
    JOIN   gonderi g ON g.gonderi_id = t.gonderi_id
    WHERE  g.gonderen_id = p_musteri_id
    AND    t.durum <> 'ODENDI';
    RETURN v_toplam;
  END bekleyen;

END tazminat_pkg;
/
test:
dogru('Önce 62.2 ve 62.3 adımları gerekiyor: geciken_kargo ve tazminat', say(q'[SELECT COUNT(*) FROM user_objects WHERE object_name IN ('GECIKEN_KARGO', 'TAZMINAT') AND object_type IN ('VIEW', 'TABLE')]') = 2);
---
DECLARE
  n NUMBER; v_once NUMBER := say('SELECT COUNT(*) FROM tazminat');
BEGIN
  tazminat_pkg.olustur(n);
  esit('İlk çalıştırmada eklenen', n, 17 - v_once);
  esit('Tablodaki satır', say('SELECT COUNT(*) FROM tazminat'), 17);
  dogru('olustur COMMIT ya da ROLLBACK yazmamalı', DBMS_TRANSACTION.LOCAL_TRANSACTION_ID IS NOT NULL);
  tazminat_pkg.olustur(n);
  esit('İkinci çalıştırmada eklenen', n, 0);
  esit('Tutarlar view ile aynı', say('SELECT COUNT(*) FROM tazminat t JOIN geciken_kargo k ON k.gonderi_id = t.gonderi_id AND k.tutar = t.tutar AND k.sekil = t.sekil'), 17);
END;
---
DECLARE
  n NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  INSERT INTO odeme (odeme_id, gonderi_id, yontem, tutar, odeme_tarihi) VALUES (999999, 1010, 'HAVALE', 184.5, DATE '2026-03-26');
  tazminat_pkg.olustur(n);
  esit('Ödemesi gelen 1010 artık MAHSUP', say(q'[SELECT COUNT(*) FROM tazminat WHERE gonderi_id = 1010 AND sekil = 'MAHSUP']'), 1);
  esit('Bu, yeni kayıt sayılmamalı', n, 0);
END;
---
DECLARE
  n NUMBER; v_kalan NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  DELETE FROM tazminat WHERE durum <> 'ODENDI' AND gonderi_id <> 1002;
  UPDATE tazminat SET sekil = CASE sekil WHEN 'MAHSUP' THEN 'GERI_ODE' ELSE 'MAHSUP' END WHERE gonderi_id = 1002 AND durum <> 'ODENDI';
  v_kalan := say('SELECT COUNT(*) FROM tazminat');
  tazminat_pkg.olustur(n);
  esit('Bir kısmı zaten varken yalnızca eksikler eklenmeli', n, 17 - v_kalan);
  esit('BEKLE olmayan kaydın şekline dokunulmamalı', say(q'[SELECT COUNT(*) FROM tazminat t JOIN geciken_kargo k ON k.gonderi_id = t.gonderi_id WHERE t.gonderi_id = 1002 AND (t.sekil <> k.sekil OR t.durum = 'ODENDI')]'), 1);
END;
---
DECLARE
  n NUMBER; v_id NUMBER; v_bekle NUMBER; v_onayli NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  UPDATE tazminat SET durum = 'BEKLIYOR' WHERE gonderi_id IN (1001, 1010) AND durum <> 'BEKLIYOR';
  UPDATE tazminat SET sekil = 'BEKLE' WHERE gonderi_id = 1010;
  SELECT MAX(CASE WHEN gonderi_id = 1001 THEN tazminat_id END), MAX(CASE WHEN gonderi_id = 1010 THEN tazminat_id END) INTO v_id, v_bekle FROM tazminat;
  v_onayli := say(q'[SELECT COUNT(*) FROM tazminat WHERE durum = 'ONAYLANDI']');
  tazminat_pkg.onayla(v_id);
  esit('Yalnızca bir kayıt onaylanmalı', say(q'[SELECT COUNT(*) FROM tazminat WHERE durum = 'ONAYLANDI']'), v_onayli + 1);
  esit('Onaylanan kayıt', say(q'[SELECT COUNT(*) FROM tazminat WHERE gonderi_id = 1001 AND durum = 'ONAYLANDI']'), 1);
  hata_bekle('İkinci kez onaylanamaz', 'BEGIN tazminat_pkg.onayla(' || v_id || '); END;', -20620);
  hata_bekle('Ödemesi gelmemiş olan onaylanamaz', 'BEGIN tazminat_pkg.onayla(' || v_bekle || '); END;', -20620);
  hata_bekle('Olmayan kayıt', 'BEGIN tazminat_pkg.onayla(-5); END;', -20621);
END;
---
DECLARE
  n NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  esit('Defne Kitabevi''nin bekleyeni', tazminat_pkg.bekleyen(1), say(q'[SELECT SUM(tutar) FROM geciken_kargo WHERE musteri_id = 1]'));
  esit('Tazminatı olmayan müşteri', tazminat_pkg.bekleyen(18), 0);
  UPDATE tazminat SET durum = 'ODENDI' WHERE gonderi_id = 1001;
  esit('Ödenen sayılmamalı (Cansu Erol)', tazminat_pkg.bekleyen(10), 0);
END;
yanlis: İkinci çalıştırmada aynı kargoları yeniden eklemeye çalışıyor.
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER); PROCEDURE onayla (p_tazminat_id IN NUMBER); FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/
CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil) SELECT gonderi_id, gun, oran, tutar, sekil FROM geciken_kargo;
    p_adet := SQL%ROWCOUNT;
  END;
  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
  BEGIN
    UPDATE tazminat SET durum = 'ONAYLANDI' WHERE tazminat_id = p_tazminat_id;
  END;
  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS v NUMBER;
  BEGIN
    SELECT SUM(tutar) INTO v FROM tazminat t JOIN gonderi g ON g.gonderi_id = t.gonderi_id WHERE g.gonderen_id = p_musteri_id;
    RETURN v;
  END;
END tazminat_pkg;
/
yanlis: `BEKLE` olanlar hiç güncellenmiyor, ödemesi gelen müşteri sonsuza kadar bekler.
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER); PROCEDURE onayla (p_tazminat_id IN NUMBER); FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/
CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil)
    SELECT gonderi_id, gun, oran, tutar, sekil FROM geciken_kargo WHERE gonderi_id NOT IN (SELECT gonderi_id FROM tazminat);
    p_adet := SQL%ROWCOUNT;
    NULL;
  END;
  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
    v_durum tazminat.durum%TYPE; v_sekil tazminat.sekil%TYPE;
  BEGIN
    SELECT durum, sekil INTO v_durum, v_sekil FROM tazminat WHERE tazminat_id = p_tazminat_id FOR UPDATE;
    IF v_durum <> 'BEKLIYOR' OR v_sekil = 'BEKLE' THEN RAISE_APPLICATION_ERROR(-20620, 'Onaylanamaz'); END IF;
    UPDATE tazminat SET durum = 'ONAYLANDI' WHERE tazminat_id = p_tazminat_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20621, 'Kayıt yok');
  END;
  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS v NUMBER;
  BEGIN
    SELECT NVL(SUM(t.tutar), 0) INTO v FROM tazminat t JOIN gonderi g ON g.gonderi_id = t.gonderi_id WHERE g.gonderen_id = p_musteri_id AND t.durum <> 'ODENDI';
    RETURN v;
  END;
END tazminat_pkg;
/
yanlis: `onayla` tek kaydı değil, müşterinin gördüğü her bekleyeni onaylıyor.
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER); PROCEDURE onayla (p_tazminat_id IN NUMBER); FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/
CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil)
    SELECT gonderi_id, gun, oran, tutar, sekil FROM geciken_kargo WHERE gonderi_id NOT IN (SELECT gonderi_id FROM tazminat);
    p_adet := SQL%ROWCOUNT;
    MERGE INTO tazminat t USING geciken_kargo k ON (t.gonderi_id = k.gonderi_id)
    WHEN MATCHED THEN UPDATE SET t.sekil = k.sekil WHERE t.sekil = 'BEKLE' AND k.sekil <> 'BEKLE';
  END;
  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
    v_durum tazminat.durum%TYPE; v_sekil tazminat.sekil%TYPE;
  BEGIN
    SELECT durum, sekil INTO v_durum, v_sekil FROM tazminat WHERE tazminat_id = p_tazminat_id FOR UPDATE;
    IF v_durum <> 'BEKLIYOR' OR v_sekil = 'BEKLE' THEN RAISE_APPLICATION_ERROR(-20620, 'Onaylanamaz'); END IF;
    UPDATE tazminat SET durum = 'ONAYLANDI' WHERE durum = 'BEKLIYOR';
  EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20621, 'Kayıt yok');
  END;
  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS v NUMBER;
  BEGIN
    SELECT NVL(SUM(t.tutar), 0) INTO v FROM tazminat t JOIN gonderi g ON g.gonderi_id = t.gonderi_id WHERE g.gonderen_id = p_musteri_id AND t.durum <> 'ODENDI';
    RETURN v;
  END;
END tazminat_pkg;
/
yanlis: Tazminatı olmayan müşteride 0 yerine boş değer dönüyor.
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER); PROCEDURE onayla (p_tazminat_id IN NUMBER); FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/
CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil)
    SELECT gonderi_id, gun, oran, tutar, sekil FROM geciken_kargo WHERE gonderi_id NOT IN (SELECT gonderi_id FROM tazminat);
    p_adet := SQL%ROWCOUNT;
    MERGE INTO tazminat t USING geciken_kargo k ON (t.gonderi_id = k.gonderi_id)
    WHEN MATCHED THEN UPDATE SET t.sekil = k.sekil WHERE t.sekil = 'BEKLE' AND k.sekil <> 'BEKLE';
  END;
  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
    v_durum tazminat.durum%TYPE; v_sekil tazminat.sekil%TYPE;
  BEGIN
    SELECT durum, sekil INTO v_durum, v_sekil FROM tazminat WHERE tazminat_id = p_tazminat_id FOR UPDATE;
    IF v_durum <> 'BEKLIYOR' OR v_sekil = 'BEKLE' THEN RAISE_APPLICATION_ERROR(-20620, 'Onaylanamaz'); END IF;
    UPDATE tazminat SET durum = 'ONAYLANDI' WHERE tazminat_id = p_tazminat_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20621, 'Kayıt yok');
  END;
  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS v NUMBER;
  BEGIN
    SELECT SUM(t.tutar) INTO v FROM tazminat t JOIN gonderi g ON g.gonderi_id = t.gonderi_id WHERE g.gonderen_id = p_musteri_id AND t.durum <> 'ODENDI';
    RETURN v;
  END;
END tazminat_pkg;
/
dogru: MERGE ile güncelleyerek
CREATE OR REPLACE PACKAGE tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER); PROCEDURE onayla (p_tazminat_id IN NUMBER); FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER;
END tazminat_pkg;
/
CREATE OR REPLACE PACKAGE BODY tazminat_pkg AS
  PROCEDURE olustur (p_adet OUT NUMBER) IS
  BEGIN
    INSERT INTO tazminat (gonderi_id, gun, oran, tutar, sekil)
    SELECT gonderi_id, gun, oran, tutar, sekil FROM geciken_kargo WHERE gonderi_id NOT IN (SELECT gonderi_id FROM tazminat);
    p_adet := SQL%ROWCOUNT;
    MERGE INTO tazminat t USING geciken_kargo k ON (t.gonderi_id = k.gonderi_id)
    WHEN MATCHED THEN UPDATE SET t.sekil = k.sekil WHERE t.sekil = 'BEKLE' AND k.sekil <> 'BEKLE';
  END;
  PROCEDURE onayla (p_tazminat_id IN NUMBER) IS
    v_durum tazminat.durum%TYPE; v_sekil tazminat.sekil%TYPE;
  BEGIN
    SELECT durum, sekil INTO v_durum, v_sekil FROM tazminat WHERE tazminat_id = p_tazminat_id FOR UPDATE;
    IF v_durum <> 'BEKLIYOR' OR v_sekil = 'BEKLE' THEN RAISE_APPLICATION_ERROR(-20620, 'Onaylanamaz'); END IF;
    UPDATE tazminat SET durum = 'ONAYLANDI' WHERE tazminat_id = p_tazminat_id;
  EXCEPTION WHEN NO_DATA_FOUND THEN RAISE_APPLICATION_ERROR(-20621, 'Kayıt yok');
  END;
  FUNCTION bekleyen (p_musteri_id IN NUMBER) RETURN NUMBER IS v NUMBER;
  BEGIN
    SELECT NVL(SUM(t.tutar), 0) INTO v FROM tazminat t JOIN gonderi g ON g.gonderi_id = t.gonderi_id WHERE g.gonderen_id = p_musteri_id AND t.durum <> 'ODENDI';
    RETURN v;
  END;
END tazminat_pkg;
/
```

## Bekçi

Paket düzgün davranıyor ama tabloya bir gün başka biri DBeaver'dan dokunacak. "Ödenen değişmesin" ve "kim onayladı" kurallarını tablonun yanına koyuyoruz ki kimse atlayamasın.

```alistirma 62.5 İz bırakan trigger
`trg_tazminat` trigger'ını yaz. `tazminat`ta satır güncellenirken ya da silinirken çalışsın:

- Satırın eski durumu `ODENDI` ise `-20622` hatası versin, değişiklik olmasın.
- `durum` değiştiyse `tazminat_iz` tablosuna `tazminat_id`, `eski`, `yeni` yazsın. `kim` ve `zaman` kendiliğinden doluyor.

Gereken: 62.3'teki `tazminat` ve 62.4'teki `tazminat_pkg`.
ipucu: Tek trigger iki işi de görür. Önce eski duruma bak, ödenmişse hata ver. Sonra durum değiştiyse izi yaz. Güncelleme mi silme mi olduğunu içeride ayırabilirsin ([[38]]. bölüm).
ipucu: `BEFORE UPDATE OR DELETE ON tazminat FOR EACH ROW`, `:OLD.durum = 'ODENDI'`, `IF UPDATING AND :OLD.durum <> :NEW.durum THEN …`
tur: NESNE
nesne: trg_tazminat
hazirlik:
DROP TABLE IF EXISTS tazminat_iz PURGE;

CREATE TABLE tazminat_iz (
  tazminat_id NUMBER       NOT NULL,
  eski        VARCHAR2(10) NOT NULL,
  yeni        VARCHAR2(10) NOT NULL,
  kim         VARCHAR2(60) DEFAULT SYS_CONTEXT('USERENV', 'SESSION_USER') NOT NULL,
  zaman       DATE         DEFAULT SYSDATE NOT NULL
);
cozum:
CREATE OR REPLACE TRIGGER trg_tazminat
BEFORE UPDATE OR DELETE ON tazminat
FOR EACH ROW
BEGIN
  IF :OLD.durum = 'ODENDI' THEN
    RAISE_APPLICATION_ERROR(-20622, 'Ödenen tazminat değiştirilemez: ' || :OLD.tazminat_id);
  END IF;

  IF UPDATING AND :OLD.durum <> :NEW.durum THEN
    INSERT INTO tazminat_iz (tazminat_id, eski, yeni)
    VALUES (:OLD.tazminat_id, :OLD.durum, :NEW.durum);
  END IF;
END;
/
test:
dogru('Önce 62.3 ve 62.4 adımları gerekiyor: tazminat ve tazminat_pkg', say(q'[SELECT COUNT(*) FROM user_objects WHERE object_name IN ('TAZMINAT', 'TAZMINAT_PKG') AND object_type IN ('TABLE', 'PACKAGE')]') = 2);
---
DECLARE
  n NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  DELETE FROM tazminat_iz;
  UPDATE tazminat SET durum = 'BEKLIYOR' WHERE gonderi_id = 1001;
  DELETE FROM tazminat_iz;
  UPDATE tazminat SET durum = 'ONAYLANDI' WHERE gonderi_id = 1001;
  esit('Durum değişince bir iz', say(q'[SELECT COUNT(*) FROM tazminat_iz WHERE eski = 'BEKLIYOR' AND yeni = 'ONAYLANDI' AND kim IS NOT NULL]'), 1);
  UPDATE tazminat SET tutar = tutar WHERE gonderi_id = 1001;
  esit('Durum aynı kalırsa iz olmamalı', say('SELECT COUNT(*) FROM tazminat_iz'), 1);
  UPDATE tazminat SET durum = 'ODENDI' WHERE gonderi_id = 1001;
  hata_bekle('Ödenenin tutarı değişmemeli', 'BEGIN UPDATE tazminat SET tutar = 1 WHERE gonderi_id = 1001; END;', -20622);
  hata_bekle('Ödenenin durumu geri dönmemeli', q'[BEGIN UPDATE tazminat SET durum = 'BEKLIYOR' WHERE gonderi_id = 1001; END;]', -20622);
  hata_bekle('Ödenen silinememeli', 'BEGIN DELETE FROM tazminat WHERE gonderi_id = 1001; END;', -20622);
END;
---
DECLARE
  n NUMBER;
BEGIN
  tazminat_pkg.olustur(n);
  DELETE FROM tazminat WHERE gonderi_id = 1002;
  esit('Ödenmemiş olan silinebilmeli', say('SELECT COUNT(*) FROM tazminat WHERE gonderi_id = 1002'), 0);
END;
yanlis: Silme durumu unutulmuş.
CREATE OR REPLACE TRIGGER trg_tazminat
BEFORE UPDATE ON tazminat
FOR EACH ROW
BEGIN
  IF :OLD.durum = 'ODENDI' THEN RAISE_APPLICATION_ERROR(-20622, 'Değiştirilemez'); END IF;
  IF :OLD.durum <> :NEW.durum THEN
    INSERT INTO tazminat_iz (tazminat_id, eski, yeni) VALUES (:OLD.tazminat_id, :OLD.durum, :NEW.durum);
  END IF;
END;
/
yanlis: Durum değişmese de iz yazılıyor.
CREATE OR REPLACE TRIGGER trg_tazminat
BEFORE UPDATE OR DELETE ON tazminat
FOR EACH ROW
BEGIN
  IF :OLD.durum = 'ODENDI' THEN RAISE_APPLICATION_ERROR(-20622, 'Değiştirilemez'); END IF;
  IF UPDATING THEN
    INSERT INTO tazminat_iz (tazminat_id, eski, yeni) VALUES (:OLD.tazminat_id, :OLD.durum, :NEW.durum);
  END IF;
END;
/
dogru: AFTER trigger, hata yine değişikliği geri alır
CREATE OR REPLACE TRIGGER trg_tazminat
AFTER DELETE OR UPDATE ON tazminat
FOR EACH ROW
BEGIN
  IF :OLD.durum = 'ODENDI' THEN RAISE_APPLICATION_ERROR(-20622, 'Değiştirilemez'); END IF;
  IF UPDATING('DURUM') AND :NEW.durum <> :OLD.durum THEN
    INSERT INTO tazminat_iz (tazminat_id, eski, yeni) VALUES (:NEW.tazminat_id, :OLD.durum, :NEW.durum);
  END IF;
END;
/
```

## Müdürlerin tablosu

```alistirma 62.6 Şube raporu
Teslim edilen kargolar (`durum = 'TESLIM'`) için çıkış şubesine göre bir rapor: `sube`, `teslim` (kaç kargo), `geciken` (kaçı geç), `yuzde` (gecikme yüzdesi, bir ondalık), `tazminat` (toplam tutar). Hiç gecikmesi olmayan şubede 0 yazsın. Tazminatı çok olan üstte, eşitse ada göre. En altta `TOPLAM` satırı olsun.

Gereken: 62.2'deki `geciken_kargo`.
ipucu: Bütün teslimleri sayacağın için `gonderi`den başla, `geciken_kargo`yu gecikmesi olmayanı kaybetmeyecek biçimde bağla. Alt toplam satırını `GROUP BY` kendisi üretebilir ([[19]]. bölüm).
ipucu: `LEFT JOIN geciken_kargo`, `GROUP BY ROLLUP (s.ad)`, toplam satırını `GROUPING(s.ad)` ile tanı, `NVL(SUM(k.tutar), 0)`
sirali: evet
cozum:
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'TOPLAM' ELSE s.ad END AS sube,
       COUNT(*)                                       AS teslim,
       COUNT(k.gonderi_id)                            AS geciken,
       ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde,
       NVL(SUM(k.tutar), 0)                           AS tazminat
FROM   gonderi g
JOIN   sube s ON s.sube_id = g.cikis_sube_id
LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id
WHERE  g.durum = 'TESLIM'
GROUP BY ROLLUP (s.ad)
ORDER BY GROUPING(s.ad), tazminat DESC, sube;
ek:
gonderi cikis_sube_id=10 durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-24 11:00:00' soz_tarihi=DATE '2026-03-24' kabul_tarihi=TIMESTAMP '2026-03-21 10:00:00'
gonderi cikis_sube_id=91 durum='TESLIM' teslim_tarihi=TIMESTAMP '2026-03-28 11:00:00' soz_tarihi=DATE '2026-03-27' ucret=333.33
gonderi cikis_sube_id=92 durum='IADE' teslim_tarihi=TIMESTAMP '2026-03-28 11:00:00' soz_tarihi=DATE '2026-03-27'
yanlis: `LEFT JOIN` yerine `JOIN` kullanılmış: yalnızca geciken kargolar sayılıyor, yüzde hep 100.
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'TOPLAM' ELSE s.ad END AS sube, COUNT(*) AS teslim, COUNT(k.gonderi_id) AS geciken,
       ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde, NVL(SUM(k.tutar), 0) AS tazminat
FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id
WHERE g.durum = 'TESLIM' GROUP BY ROLLUP (s.ad) ORDER BY GROUPING(s.ad), tazminat DESC, sube
yanlis: Teslim edilmemiş kargolar da sayılmış. Payda yalnızca `TESLIM` olanlar olmalı.
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'TOPLAM' ELSE s.ad END AS sube, COUNT(*) AS teslim, COUNT(k.gonderi_id) AS geciken,
       ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde, NVL(SUM(k.tutar), 0) AS tazminat
FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id
GROUP BY ROLLUP (s.ad) ORDER BY GROUPING(s.ad), tazminat DESC, sube
yanlis: `TOPLAM` satırı en altta değil. Sıralamaya önce `GROUPING(s.ad)` yaz.
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'TOPLAM' ELSE s.ad END AS sube, COUNT(*) AS teslim, COUNT(k.gonderi_id) AS geciken,
       ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde, NVL(SUM(k.tutar), 0) AS tazminat
FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id
WHERE g.durum = 'TESLIM' GROUP BY ROLLUP (s.ad) ORDER BY tazminat DESC, sube
yanlis: Gecikmesi olmayan şubede tazminat 0 değil, boş görünüyor.
SELECT CASE WHEN GROUPING(s.ad) = 1 THEN 'TOPLAM' ELSE s.ad END AS sube, COUNT(*) AS teslim, COUNT(k.gonderi_id) AS geciken,
       ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde, SUM(k.tutar) AS tazminat
FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id
WHERE g.durum = 'TESLIM' GROUP BY ROLLUP (s.ad) ORDER BY GROUPING(s.ad), tazminat DESC NULLS LAST, sube
dogru: UNION ALL ile
SELECT sube, teslim, geciken, yuzde, tazminat FROM (
  SELECT 0 AS sira, s.ad AS sube, COUNT(*) AS teslim, COUNT(k.gonderi_id) AS geciken, ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1) AS yuzde, NVL(SUM(k.tutar), 0) AS tazminat
  FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id WHERE g.durum = 'TESLIM' GROUP BY s.ad
  UNION ALL
  SELECT 1, 'TOPLAM', COUNT(*), COUNT(k.gonderi_id), ROUND(100 * COUNT(k.gonderi_id) / COUNT(*), 1), NVL(SUM(k.tutar), 0)
  FROM gonderi g LEFT JOIN geciken_kargo k ON k.gonderi_id = g.gonderi_id WHERE g.durum = 'TESLIM')
ORDER BY sira, tazminat DESC, sube
```

## Kendi kendine çalışsın

```alistirma 62.7 Gece işi
`TAZMINAT_GECE` adında bir scheduler işi kur. Türkiye saatiyle her gece **02:30**'da `tazminat_pkg.olustur`u çağırsın ve kaydetsin, açık olsun. Paket `COMMIT` yazmadığı için kaydetmeyi işin bloğuna yaz.

Gereken: 62.4'teki `tazminat_pkg`.
ipucu: `olustur`un `OUT` parametresi var, işi adıyla çağıramazsın. İşin gövdesi küçük bir blok olsun: değişkeni tanımla, paketi çağır, kaydet. Saat dilimini takvime değil başlangıç zamanına yazarsın.
ipucu: `job_type => 'PLSQL_BLOCK'`, `repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0'`, `start_date => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul'`
tur: VERI
hazirlik:
BEGIN
  FOR j IN (SELECT job_name FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE') LOOP
    DBMS_SCHEDULER.DROP_JOB(j.job_name);
  END LOOP;
END;
/
cozum:
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(
    job_name        => 'TAZMINAT_GECE',
    job_type        => 'PLSQL_BLOCK',
    job_action      => 'DECLARE v_adet NUMBER; BEGIN tazminat_pkg.olustur(v_adet); COMMIT; END;',
    start_date      => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul',
    repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0',
    enabled         => TRUE,
    comments        => 'Geciken kargolara tazminat kaydı açar'
  );
END;
/
test:
esit('İş kurulmuş ve açık mı', say(q'[SELECT COUNT(*) FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE' AND enabled = 'TRUE']'), 1);
esit('olustur çağrılıyor mu', say(q'[SELECT COUNT(*) FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE' AND UPPER(job_action) LIKE '%OLUSTUR%']'), 1);
esit('COMMIT var mı', say(q'[SELECT COUNT(*) FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE' AND UPPER(job_action) LIKE '%COMMIT%']'), 1);
---
DECLARE
  v_kural VARCHAR2(4000); v_ilk TIMESTAMP WITH TIME ZONE; v_iki TIMESTAMP WITH TIME ZONE;
BEGIN
  SELECT MAX(repeat_interval) INTO v_kural FROM user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE';
  DBMS_SCHEDULER.EVALUATE_CALENDAR_STRING(v_kural, TIMESTAMP '2026-03-26 12:00:00 +03:00', TIMESTAMP '2026-03-26 12:00:00 +03:00', v_ilk);
  DBMS_SCHEDULER.EVALUATE_CALENDAR_STRING(v_kural, TIMESTAMP '2026-03-26 12:00:00 +03:00', v_ilk, v_iki);
  esit('26 Mart öğleden sonraki ilk çalışma', TO_CHAR(v_ilk, 'YYYY-MM-DD HH24:MI'), '2026-03-27 02:30');
  esit('Ondan sonraki', TO_CHAR(v_iki, 'YYYY-MM-DD HH24:MI'), '2026-03-28 02:30');
END;
---
DECLARE
  v_saat VARCHAR2(10);
BEGIN
  SELECT MAX(TO_CHAR(next_run_date AT TIME ZONE 'Europe/Istanbul', 'HH24:MI')) INTO v_saat
  FROM   user_scheduler_jobs WHERE job_name = 'TAZMINAT_GECE';
  esit('Türkiye saatiyle kaçta çalışacak (start_date''in saat dilimine bak)', v_saat, '02:30');
END;
yanlis: Saat dilimi UTC, iş Türkiye'de 05:30'da çalışır.
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'TAZMINAT_GECE', job_type => 'PLSQL_BLOCK',
    job_action => 'DECLARE v_adet NUMBER; BEGIN tazminat_pkg.olustur(v_adet); COMMIT; END;',
    start_date => SYSTIMESTAMP AT TIME ZONE 'UTC', repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0', enabled => TRUE);
END;
/
yanlis: `COMMIT` yazılmamış. Zamanlayıcı başarıyla biten işi kendisi de kaydeder, ama aynı bloğu elle çalıştıran biri kaydı kaybeder. Açıkça yaz.
BEGIN
  DBMS_SCHEDULER.CREATE_JOB(job_name => 'TAZMINAT_GECE', job_type => 'PLSQL_BLOCK',
    job_action => 'DECLARE v_adet NUMBER; BEGIN tazminat_pkg.olustur(v_adet); END;',
    start_date => SYSTIMESTAMP AT TIME ZONE 'Europe/Istanbul', repeat_interval => 'FREQ=DAILY; BYHOUR=2; BYMINUTE=30; BYSECOND=0', enabled => TRUE);
END;
/
```

## Kapıları kapat

```alistirma 62.8 Muhasebenin rolü
`tazminat_muhasebe` rolünü aç. Muhasebe tazminatları ve geciken kargoları **okuyabilsin** (kilitlemeden) ve paketi **çalıştırabilsin**. Tabloya doğrudan yazamasın: bütün değişiklik paketten geçsin.

Gereken: 62.2, 62.3 ve 62.4'te kurduğun `geciken_kargo`, `tazminat` ve `tazminat_pkg`.
ipucu: Üç yetki yeter: iki okuma, bir çalıştırma. `SELECT` yetkisi satırı `FOR UPDATE` ile kilitlemeye de izin verir, buna izin vermeyen bir okuma yetkisi var ([[51]]. bölüm).
ipucu: `GRANT READ ON …` ve `GRANT EXECUTE ON …`. Paket senin yetkinle çalıştığı için rolün tabloya yazma yetkisine ihtiyacı yok.
tur: NESNE
nesne: tazminat_pkg
hazirlik:
BEGIN
  FOR r IN (SELECT granted_role FROM user_role_privs WHERE granted_role = 'TAZMINAT_MUHASEBE') LOOP
    EXECUTE IMMEDIATE 'DROP ROLE ' || r.granted_role;
  END LOOP;
END;
/
cozum:
CREATE ROLE tazminat_muhasebe;

GRANT READ    ON tazminat      TO tazminat_muhasebe;
GRANT READ    ON geciken_kargo TO tazminat_muhasebe;
GRANT EXECUTE ON tazminat_pkg  TO tazminat_muhasebe;
test:
esit('tazminat ve geciken_kargo okunuyor mu', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'TAZMINAT_MUHASEBE' AND privilege = 'READ' AND table_name IN ('TAZMINAT', 'GECIKEN_KARGO')]'), 2);
esit('Paket çalıştırılabiliyor mu', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'TAZMINAT_MUHASEBE' AND privilege = 'EXECUTE' AND table_name = 'TAZMINAT_PKG']'), 1);
esit('Fazladan yetki', say(q'[SELECT COUNT(*) FROM user_tab_privs_made WHERE grantee = 'TAZMINAT_MUHASEBE' AND privilege NOT IN ('READ', 'EXECUTE')]'), 0);
yanlis: Tabloya doğrudan yazma yetkisi de verilmiş, paketin kontrolü atlanabilir.
CREATE ROLE tazminat_muhasebe;
GRANT SELECT, UPDATE ON tazminat TO tazminat_muhasebe;
GRANT READ ON geciken_kargo TO tazminat_muhasebe;
GRANT EXECUTE ON tazminat_pkg TO tazminat_muhasebe;
yanlis: `SELECT` verilmiş. Muhasebe satırları kilitleyebilir, gece işi onları bekler.
CREATE ROLE tazminat_muhasebe;
GRANT SELECT ON tazminat TO tazminat_muhasebe;
GRANT SELECT ON geciken_kargo TO tazminat_muhasebe;
GRANT EXECUTE ON tazminat_pkg TO tazminat_muhasebe;
```

## Düğmeye bas

Sekiz adım tamamsa sistem hazır. Tazminatları oluştur ve onaylanabilecek olanları onayla:

```plsql
DECLARE
  v_adet NUMBER;
  v_onay PLS_INTEGER := 0;
BEGIN
  tazminat_pkg.olustur(v_adet);
  DBMS_OUTPUT.PUT_LINE(v_adet || ' yeni tazminat');

  FOR r IN (SELECT tazminat_id FROM tazminat
            WHERE  durum = 'BEKLIYOR' AND sekil <> 'BEKLE')
  LOOP
    tazminat_pkg.onayla(r.tazminat_id);
    v_onay := v_onay + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(v_onay || ' tanesi onaylandı');
  COMMIT;
END;
/
```

Selin Hanım'a gidecek özet:

```sql satir=12
SELECT m.ad                AS musteri,
       COUNT(*)            AS kargo,
       SUM(t.tutar)        AS tutar,
       LISTAGG(DISTINCT t.sekil, ', ') WITHIN GROUP (ORDER BY t.sekil) AS sekil,
       SUM(CASE WHEN t.durum = 'BEKLIYOR' THEN t.tutar ELSE 0 END)     AS bekleyen
FROM   tazminat t
JOIN   gonderi  g ON g.gonderi_id = t.gonderi_id
JOIN   musteri  m ON m.musteri_id = g.gonderen_id
GROUP BY m.musteri_id, m.ad
ORDER BY tutar DESC, musteri;
```

```sql ad="Kim, neyi, ne zaman?"
SELECT kim, eski, yeni, COUNT(*) AS adet
FROM   tazminat_iz
GROUP BY kim, eski, yeni;
```

Bir e-posta geldi, içinden iki tablo, bir view, bir paket, bir trigger, bir gece işi, bir rapor ve bir rol çıktı. İş yerindeki sistemler de bu parçalardan kurulu. Artık birini açtığında neyin nerede durduğunu biliyorsun.

## Repoya koy

Bu kodu saklarken dosyaları çalışma sırasına göre numarala. Yeni bir ortama kurmak, onları sırayla çalıştırmak demek olur:

```metin
gecikme-tazminati/
  01_tablolar.sql      tazminat_kural, tazminat, tazminat_iz
  02_kurallar.sql      yedi kural satırı
  03_view.sql          geciken_kargo
  04_paket.sql         tazminat_pkg
  05_trigger.sql       trg_tazminat
  06_is.sql            TAZMINAT_GECE
  07_yetki.sql         tazminat_muhasebe
  geri_al.sql          hepsini kaldıran betik
```

View, paket ve trigger `CREATE OR REPLACE` ile yazıldığı için dosyayı değiştirip yeniden çalıştırabilirsin. Tablolar öyle değil: içinde veri var. Tablodaki her değişiklik kendi dosyasını ister (`08_tazminat_aciklama_sutunu.sql`), eskisine dokunulmaz. Hangi dosyanın hangi veritabanında çalıştığını senin yerine takip eden araçlar da var, [[68]]. bölümde.

## Buradan sonra

Atlasın son kısmı, **İleri konular** ([[63]] ve sonrası), her gün gerekmeyen ama karşına çıkınca tanımak isteyeceğin konulardan oluşuyor. Sırayla okuman gerekmez.

Bu projeyi kendin büyütmek istersen, zorluk sırasıyla:

1. **Ekran:** [[61]]. bölümdeki programlardan birini al, takip numarası sorsun, tazminatı ve durumunu göstersin.
2. **Belge:** Bir müşterinin bütün tazminatlarını tek JSON olarak veren fonksiyon yaz ([[22]]. bölüm).
3. **Hız:** `arsiv` tablosunda ([[45]]. bölüm) 200.000 kargo var. Geciken sorgusunu ona uyarla, planına bak, hızlandır.
4. **Bütçe:** Kural değişseydi ne olurdu? Oranları parametre alan ve toplam maliyeti veren bir SQL macro ya da fonksiyon yaz ([[42]]. bölüm).

İş yerinde ise bugün açtığın ilk uzun sorguyla başla. En içteki SELECT'i seç, tek başına çalıştır, sonucuna bak, bir kat dışına çık. Bu atlasın öğrettiği en faydalı alışkanlık bu.
