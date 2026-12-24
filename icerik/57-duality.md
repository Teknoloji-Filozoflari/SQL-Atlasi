---
no: 57
ad: JSON duality view: tablo ve belge aynı anda
kisim: 8
ozet: Uygulama tek parça belge ister, veritabanı düzgün tablolar. İkisini de aynı veriden, kopya tutmadan veriyoruz. Belgeyi değiştirince tablolar değişiyor.
---
[[22]]. bölümde JSON'u hem okuduk hem ürettik. Bir sorun kalmıştı. Web ya da telefon uygulaması müşteriyi kargolarıyla birlikte **tek belge** olarak ister. Biz ise [[27]]. bölümden beri aynı bilgiyi iki yere yazmamak için tablolara bölüyoruz.

Bugüne kadar arada bir katman olurdu: üç tablodan oku, belgeye çevir, gelen belgeyi parçala, üç tabloya geri yaz. .NET'te bunu Entity Framework yapar, elle yazan da çoktur. **JSON relational duality view** {23ai+} bu katmanı veritabanına taşır.

## İlk belge

Tanım, istediğin belgenin kendisine benzer. Solda belgedeki ad, sağda tablodaki sütun:

```sql
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW musteri_belge AS
SELECT JSON {'_id'      : m.musteri_id,
             'ad'       : m.ad,
             'sehir'    : m.sehir,
             'telefon'  : m.telefon,
             'kargolar' : [SELECT JSON {'no'    : g.gonderi_id,
                                        'takip' : g.takip_no,
                                        'alici' : g.alici_ad,
                                        'durum' : g.durum,
                                        'ucret' : g.ucret WITH NOUPDATE}
                           FROM   gonderi g WITH UPDATE
                           WHERE  g.gonderen_id = m.musteri_id]}
FROM   musteri m WITH UPDATE;
```

- `_id` belgenin kimliğidir, tablonun primary key'ine bağlanır ve zorunludur.
- Köşeli parantez içindeki alt sorgu, belgedeki diziyi verir.
- `WITH UPDATE` izin demektir. Yazmadığın şey yapılamaz: bu belgeyle müşteri ya da kargo silinemez, eklenemez, `ucret` değiştirilemez.

View'ın tek sütunu vardır, adı `data`:

```sql ad="15 numaralı müşterinin belgesi"
SELECT JSON_SERIALIZE(data PRETTY) AS belge
FROM   musteri_belge v
WHERE  v.data."_id" = 15;
```

Belge hiçbir yerde saklanmıyor. Sorduğun anda iki tablodan kuruldu. `_metadata` kısmını biz yazmadık, birazdan işimize yarayacak.

## Belgeye yaz, tablo değişsin

```sahne Tek belge, iki tablo
UPDATE musteri_belge v
SET    v.data = JSON_TRANSFORM(v.data,
         SET '$.telefon' = '0555 111 22 33',
         SET '$.kargolar[0].durum' = 'IADE')
WHERE  v.data."_id" = 15
=== Hangi belge
isik: WHERE  v.data."_id" = 15
Tek bir belge seçiliyor. İçindeki `telefon` bir tablodan, `kargolar` dizisi başka bir tablodan geliyor.
--- Belgede şu an görünen [once]
SELECT v.data.ad.string() AS ad, v.data.telefon.string() AS telefon, v.data.kargolar[0].durum.string() AS "kargolar[0].durum" FROM musteri_belge v WHERE v.data."_id" = 15
=== Müşterinin telefonu
isik: SET '$.telefon' = '0555 111 22 33'
Belgenin üst düzeyindeki alan kök tabloya, yani `musteri`'ye yazıldı.
--- musteri tablosu, önce [once]
SELECT musteri_id, ad, telefon FROM musteri WHERE musteri_id = 15
--- musteri tablosu, sonra
SELECT musteri_id, ad, telefon, 'isik' AS "_t" FROM musteri WHERE musteri_id = 15
=== Kargonun durumu
isik: SET '$.kargolar[0].durum' = 'IADE'
Dizideki ilk eleman `gonderi` tablosunda bir satır. Aynı komut onu da değiştirdi.
--- gonderi tablosu, önce [once]
SELECT gonderi_id, gonderen_id, durum FROM gonderi WHERE gonderen_id = 15
--- gonderi tablosu, sonra
SELECT gonderi_id, gonderen_id, durum, 'isik' AS "_t" FROM gonderi WHERE gonderen_id = 15
```

Aynı değişikliği kendin yap. `COMMIT` etmeden tablolara bak:

```sql
UPDATE musteri_belge v
SET    v.data = JSON_TRANSFORM(v.data,
                               SET '$.telefon'           = '0555 111 22 33',
                               SET '$.kargolar[0].durum' = 'IADE')
WHERE  v.data."_id" = 15;

SELECT m.telefon, g.gonderi_id, g.durum
FROM   musteri m
JOIN   gonderi g ON g.gonderen_id = m.musteri_id
WHERE  m.musteri_id = 15;

ROLLBACK;
```

Tablolar üzerindeki her şey yerli yerinde: constraint'ler, trigger'lar, transaction. Raporların `gonderi` tablosunu eskisi gibi okumaya devam eder.

İzin vermediğin alanı değiştirmeye kalkanı Oracle durdurur. Türkçe çeviride adların yeri karışmış, sen koda ve sonundaki `UPDATE` açıklamasına bak:

```sql hata
UPDATE musteri_belge v
SET    v.data = JSON_TRANSFORM(v.data, SET '$.kargolar[0].ucret' = 1)
WHERE  v.data."_id" = 15;
```

```tahmin
`UPDATE … JSON_TRANSFORM(v.data, REMOVE '$.kargolar[0]')` ile dizinin ilk elemanını belgeden çıkarıyorsun. Ne olur?
- Belge kısalır, `gonderi` tablosuna dokunulmaz
- Kargonun `gonderen_id` sütunu NULL olur
* Hata alırsın, çünkü bu bir satır silme isteğidir ve `WITH DELETE` yazmadık
> Bizim tabloda kargo gönderensiz olamaz (`gonderen_id` NOT NULL), o yüzden diziden çıkarmak satırı silmek demektir. Diziye eleman eklemek de satır eklemektir.
```

```sql hata
UPDATE musteri_belge v
SET    v.data = JSON_TRANSFORM(v.data, REMOVE '$.kargolar[0]')
WHERE  v.data."_id" = 15;
```

> [!dikkat] Foreign key boş kalabiliyorsa satır silinmez, bağı kopar
> `gonderen_id` NULL olabilen bir sütun olsaydı aynı komut hata vermezdi. Oracle satırı silmek yerine `gonderen_id` sütununu NULL yapardı ve kargo sahipsiz kalırdı. Duality view kurmadan önce foreign key sütunlarının NOT NULL olup olmadığına bak.

## Başka biri araya girerse: etag

Klasik kaza: iki kişi aynı müşteriyi ekranda açar. Birincisi telefonu düzeltip kaydeder. İkincisi, ekranındaki **eski** telefonla birlikte şehri kaydeder ve birincinin değişikliği sessizce silinir.

`_metadata.etag`, belgenin o anki içeriğinin parmak izidir. Belgeyi okuduğun haliyle, etag'ı da içinde olacak biçimde geri gönderirsen Oracle karşılaştırır:

```plsql hata
DECLARE
  ekrandaki JSON;
BEGIN
  -- 1. Bizim ekran belgeyi açtı
  SELECT data INTO ekrandaki FROM musteri_belge v WHERE v.data."_id" = 15;

  -- 2. Bu sırada başka biri telefonu düzeltti
  UPDATE musteri SET telefon = '0555 111 22 33' WHERE musteri_id = 15;

  -- 3. Biz elimizdeki belgeyi kaydediyoruz
  UPDATE musteri_belge v
  SET    v.data = JSON_TRANSFORM(ekrandaki, SET '$.sehir' = 'İzmir')
  WHERE  v.data."_id" = 15;
END;
/
```

Hata iyi haberdir, kimsenin emeği kaybolmadı. Uygulama "bu kayıt sen bakarken değişti, yeniden aç" der. Kayıt ekranda açık dururken satırı kilitlemen de gerekmez.

> [!dikkat] _metadata'yı atarsan koruma da gider
> Gelen belgede `_metadata.etag` yoksa Oracle karşılaştırma yapmaz, son yazan kazanır. Belgeyi istemcide yeniden kuran kodlar bu alanı çoğu zaman unutur.

## Aynı tablolar, başka belge

Kurye ekranı müşteriyle değil kargoyla ilgilenir. Onun belgesi kargodan başlasın, gönderenin adı ayrı bir nesne açmadan üst düzeyde dursun. Bunu `UNNEST` yapar:

```sql
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW kargo_belge AS
SELECT JSON {'_id'   : g.gonderi_id,
             'takip' : g.takip_no,
             'durum' : g.durum,
             UNNEST (SELECT JSON {'gonderenNo' : m.musteri_id,
                                  'gonderen'   : m.ad}
                     FROM   musteri m
                     WHERE  m.musteri_id = g.gonderen_id),
             'hareketler' : [SELECT JSON {'hareketNo' : h.hareket_id,
                                          'subeNo'    : h.sube_id,
                                          'islem'     : h.islem,
                                          'zaman'     : h.zaman}
                             FROM   hareket h WITH INSERT
                             WHERE  h.gonderi_id = g.gonderi_id]}
FROM   gonderi g WITH UPDATE;
```

Kurye kargoyu teslim etti. Tek belge değişikliği hem durumu yazıyor hem hareket ekliyor:

```sql
UPDATE kargo_belge v
SET    v.data = JSON_TRANSFORM(v.data,
         SET '$.durum' = 'TESLIM',
         APPEND '$.hareketler' = JSON {'hareketNo' : 9001, 'subeNo' : 4,
                                       'islem' : 'TESLIM', 'zaman' : '2026-03-26T14:05:00'})
WHERE  v.data."_id" = 1056;

SELECT hareket_id, gonderi_id, sube_id, islem, zaman
FROM   hareket
WHERE  gonderi_id = 1056
ORDER  BY zaman DESC
FETCH  FIRST 2 ROWS ONLY;

ROLLBACK;
```

`gonderi_id` sütununu yazmadık. Oracle onu `WHERE h.gonderi_id = g.gonderi_id` bağından kendisi doldurdu.

## Hızı ve arkasındaki plan

Belge kurmak pahalı görünür, ama Oracle yalnızca istediğin kısmı kurar. Müşterinin adını soran sorgu `gonderi` tablosuna hiç dokunmaz:

```plan Belgeden yalnızca ad okununca
SELECT v.data.ad.string() AS ad
FROM   musteri_belge v
WHERE  v.data."_id" = 15
===
2: `_id`, primary key'in kendisi. Index'ten tek satırın yeri bulunuyor.
1: O tek satır `musteri` tablosundan okunuyor. `gonderi` planda yok.
```

Belgenin tamamını istersen dizi için ikinci tabloya da gidilir. [[45]]. bölümdeki kural burada da geçerli: `gonderi.gonderen_id` üzerinde index yoksa her belge için tablo baştan sona taranır.

## Tablosu olmayan belgeler

Biçimi baştan belli olmayan veri için ilişkisel tablo kurmak zorunda değilsin. **JSON collection table** yalnızca belge tutar, `_id` vermezsen kendisi üretir:

```sql
CREATE JSON COLLECTION TABLE geri_bildirim;

INSERT INTO geri_bildirim VALUES ('{"_id" : 1, "kim" : "Oya",   "puan" : 4}');

INSERT INTO geri_bildirim VALUES ('{"_id" : 2, "kim" : "Kerem", "puan" : 2, "konular" : ["gecikme", "paket"]}');

SELECT b.data.kim.string() AS kim, b.data.puan.number() AS puan, b.data.konular
FROM   geri_bildirim b
ORDER  BY puan;
```

| Durum | Seçim |
|---|---|
| Veri paylaşılıyor, raporlanıyor, kuralları var | tablolar, üstüne duality view |
| Her kayıt başka biçimde, tek uygulama kullanıyor | JSON collection table |
| Dışarıdan gelen belgeyi olduğu gibi saklamak | tabloda bir `JSON` sütunu, [[22]]. bölüm |

> [!is] MongoDB kullanan ekip
> Oracle'ın REST ve MongoDB uyumlu bir bağlantı katmanı var (ORDS). Mongo sürücüsüyle yazılmış bir uygulama duality view'ı kendi koleksiyonu sanır, okur ve yazar. Arkada ise herkesin raporladığı tablolar durur. Bu katmanı bu kurulumda açmadık, denemedik.

## Alıştırmalar

```alistirma 57.1 Şube belgesi
soru:
`odev_57_sube` adında bir duality view oluştur. Kökü `odev_57_s` tablosu: `_id` (sube_id), `ad`, `sehir`. İçinde `calisanlar` dizisi, `odev_57_c` tablosundan: `no` (calisan_id), `ad`, `maas`. Bu belgeyle **yalnızca `maas`** değiştirilebilsin. Silme ve ekleme olmasın.
ipucu: Yazmadığın izin yok sayılır. Kök tabloda hiçbir izin yazma, yalnızca çalışanların tablosuna güncelleme izni ver, sonra adı kapat.
ipucu: `calisanlar` alt sorgusunda `FROM odev_57_c c WITH UPDATE` yaz ve `ad` alanını `WITH NOUPDATE` ile kapat.
tur: NESNE
nesne: ODEV_57_SUBE
hazirlik:
DROP VIEW IF EXISTS odev_57_sube;
DROP TABLE IF EXISTS odev_57_c PURGE;
DROP TABLE IF EXISTS odev_57_s PURGE;
CREATE TABLE odev_57_s (sube_id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, sehir VARCHAR2(40) NOT NULL);
CREATE TABLE odev_57_c (calisan_id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, maas NUMBER, sube_id NUMBER NOT NULL REFERENCES odev_57_s);
INSERT INTO odev_57_s SELECT sube_id, ad, sehir FROM sube WHERE sube_id IN (4, 6);
INSERT INTO odev_57_c SELECT calisan_id, ad, maas, sube_id FROM calisan WHERE sube_id IN (4, 6);
COMMIT;
cozum:
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_sube AS
SELECT JSON {'_id'   : s.sube_id,
             'ad'    : s.ad,
             'sehir' : s.sehir,
             'calisanlar' : [SELECT JSON {'no'   : c.calisan_id,
                                          'ad'   : c.ad WITH NOUPDATE,
                                          'maas' : c.maas}
                             FROM   odev_57_c c WITH UPDATE
                             WHERE  c.sube_id = s.sube_id]}
FROM   odev_57_s s;
aciklama:
İzinler view tanımının içinde olduğu için uygulamanın hangi dilde yazıldığı fark etmez. Ekranda gizlenen değil, veritabanında yasak olan bir alan elde ettin.
yanlis: Çalışan adını açık bırakmak
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_sube AS
SELECT JSON {'_id' : s.sube_id, 'ad' : s.ad, 'sehir' : s.sehir,
             'calisanlar' : [SELECT JSON {'no' : c.calisan_id, 'ad' : c.ad, 'maas' : c.maas}
                             FROM odev_57_c c WITH UPDATE WHERE c.sube_id = s.sube_id]}
FROM odev_57_s s;
yanlis: Hiç izin vermemek
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_sube AS
SELECT JSON {'_id' : s.sube_id, 'ad' : s.ad, 'sehir' : s.sehir,
             'calisanlar' : [SELECT JSON {'no' : c.calisan_id, 'ad' : c.ad, 'maas' : c.maas}
                             FROM odev_57_c c WHERE c.sube_id = s.sube_id]}
FROM odev_57_s s;
yanlis: Silmeye ve eklemeye de izin vermek
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_sube AS
SELECT JSON {'_id' : s.sube_id, 'ad' : s.ad, 'sehir' : s.sehir,
             'calisanlar' : [SELECT JSON {'no' : c.calisan_id, 'ad' : c.ad WITH NOUPDATE, 'maas' : c.maas}
                             FROM odev_57_c c WITH INSERT UPDATE DELETE WHERE c.sube_id = s.sube_id]}
FROM odev_57_s s;
test:
esit('Belge sayısı', say('SELECT COUNT(*) FROM odev_57_sube'), 2);
esit('Kadıköy çalışanları', say(q'~SELECT COUNT(*) FROM odev_57_sube v, JSON_TABLE(v.data, '$.calisanlar[*]' COLUMNS (no NUMBER, ad, maas NUMBER)) WHERE v.data."_id" = 4 AND no IS NOT NULL AND ad IS NOT NULL AND maas IS NOT NULL~'), say('SELECT COUNT(*) FROM odev_57_c WHERE sube_id = 4'));
---
EXECUTE IMMEDIATE q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, SET '$.calisanlar[0].maas' = 77777) WHERE v.data."_id" = 4~';
esit('Belgedeki şube adı ve şehri', say(q'~SELECT COUNT(*) FROM odev_57_sube v JOIN odev_57_s s ON s.sube_id = v.data."_id".number() AND s.ad = v.data.ad.string() AND s.sehir = v.data.sehir.string()~'), 2);
esit('Maaş tabloya yazıldı', say('SELECT COUNT(*) FROM odev_57_c WHERE maas = 77777'), 1);
---
hata_bekle('Çalışan adı değişmemeli', q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, SET '$.calisanlar[0].ad' = 'X') WHERE v.data."_id" = 4~', -40940);
hata_bekle('Şube adı değişmemeli', q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, SET '$.ad' = 'X') WHERE v.data."_id" = 4~', -40939);
hata_bekle('Şehir değişmemeli', q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, SET '$.sehir' = 'X') WHERE v.data."_id" = 4~', -40939);
hata_bekle('Çalışan silinmemeli', q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, REMOVE '$.calisanlar[0]') WHERE v.data."_id" = 4~', -40938);
hata_bekle('Çalışan eklenmemeli', q'~UPDATE odev_57_sube v SET v.data = JSON_TRANSFORM(v.data, APPEND '$.calisanlar' = JSON('{"no" : 9999, "ad" : "Yeni", "maas" : 1}')) WHERE v.data."_id" = 4~', -40937);
hata_bekle('Şube belgesi silinmemeli', q'~DELETE FROM odev_57_sube v WHERE v.data."_id" = 4~', -40938);
hata_bekle('Yeni şube belgesi eklenmemeli', q'~INSERT INTO odev_57_sube VALUES ('{"_id" : 77, "ad" : "X", "sehir" : "Y", "calisanlar" : []}')~', -40937);
dogru: GraphQL yazımıyla
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_sube AS
odev_57_s {
  _id        : sube_id
  ad         : ad
  sehir      : sehir
  calisanlar : odev_57_c @update [ { no : calisan_id  ad : ad @noupdate  maas : maas } ]
};
```

```alistirma 57.2 Belgeden rapor
soru:
Hazır `odev_57_musteri` duality view'ında belgeler `{_id, ad, kargolar: [{no, durum, ucret}]}` biçiminde. **Yalnızca bu view'ı** kullanarak, kargosu olan her müşteri için `ad`, `adet` (kargo sayısı) ve `iade` (durumu `IADE` olan kargo sayısı) getir.
ipucu: Diziyi satırlara aç, sonra müşteriye göre grupla. İki müşterinin adı aynı olabilir, gruplamaya numarayı da koy.
ipucu: [[22]]. bölümdeki `JSON_TABLE(v.data, '$.kargolar[*]' COLUMNS (…))`. Virgülle yazılınca boş dizileri kendiliğinden dışarıda bırakır.
sart: odev_57_musteri => Yalnızca odev_57_musteri view'ını kullan.
hazirlik:
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_musteri AS
SELECT JSON {'_id' : m.musteri_id, 'ad' : m.ad,
             'kargolar' : [SELECT JSON {'no' : g.gonderi_id, 'durum' : g.durum, 'ucret' : g.ucret}
                           FROM gonderi g WHERE g.gonderen_id = m.musteri_id]}
FROM musteri m;
cozum:
SELECT v.data.ad.string() AS ad,
       COUNT(*) AS adet,
       COUNT(CASE WHEN k.durum = 'IADE' THEN 1 END) AS iade
FROM   odev_57_musteri v,
       JSON_TABLE(v.data, '$.kargolar[*]' COLUMNS (no NUMBER, durum VARCHAR2(10))) k
GROUP  BY v.data."_id".number(), v.data.ad.string();
aciklama:
Aynı rapor tablolardan daha kısa yazılır. Burada amaç, elinde yalnızca belge varken de çaresiz olmadığını görmek.
yanlis: Kargosu olmayan müşterileri de saymak
SELECT v.data.ad.string() AS ad, COUNT(*) AS adet, COUNT(CASE WHEN k.durum = 'IADE' THEN 1 END) AS iade FROM odev_57_musteri v LEFT JOIN JSON_TABLE(v.data, '$.kargolar[*]' COLUMNS (no NUMBER, durum VARCHAR2(10))) k ON 1 = 1 GROUP BY v.data."_id".number(), v.data.ad.string();
dogru: NESTED PATH ile
SELECT k.ad, COUNT(k.no) AS adet, COUNT(DECODE(k.durum, 'IADE', 1)) AS iade
FROM   odev_57_musteri v,
       JSON_TABLE(v.data, '$' COLUMNS (id NUMBER PATH '$._id', ad VARCHAR2(60) PATH '$.ad',
                  NESTED PATH '$.kargolar[*]' COLUMNS (no NUMBER, durum VARCHAR2(10)))) k
WHERE  k.no IS NOT NULL
GROUP  BY k.id, k.ad;
```

```alistirma 57.3 Eskimiş belgeyi reddet
soru:
`odev_57_kaydet(p_belge JSON) RETURN VARCHAR2` fonksiyonunu yaz. `odev_57_kart` duality view'ında, gelen belgenin `_id`'sine ait belgeyi `p_belge` ile değiştirsin. Kaydettiyse `KAYDEDILDI`, belge bu arada değişmişse `ESKIMIS`, böyle bir kayıt yoksa `YOK` döndürsün. Başka hatalar yutulmasın.
ipucu: Üç durum var: güncelleme olur, etag uymaz, satır bulunmaz. Yalnızca etag hatasını yakala, ötekiler dışarı çıksın.
ipucu: Etag uyuşmazlığı `ORA-42699`, `PRAGMA EXCEPTION_INIT` ile ona ad ver. Kaydın olmadığını `SQL%ROWCOUNT` söyler. Belgenin numarası: `JSON_VALUE(p_belge, '$._id' RETURNING NUMBER)`.
tur: NESNE
nesne: ODEV_57_KAYDET
hazirlik:
DROP FUNCTION IF EXISTS odev_57_kaydet;
DROP VIEW IF EXISTS odev_57_kart;
DROP TABLE IF EXISTS odev_57_k PURGE;
CREATE TABLE odev_57_k (id NUMBER PRIMARY KEY, ad VARCHAR2(40) NOT NULL, puan NUMBER CHECK (puan BETWEEN 0 AND 100));
INSERT INTO odev_57_k VALUES (1, 'Defne', 10), (2, 'Kerem', 20);
CREATE OR REPLACE JSON RELATIONAL DUALITY VIEW odev_57_kart AS
SELECT JSON {'_id' : k.id, 'ad' : k.ad, 'puan' : k.puan} FROM odev_57_k k WITH UPDATE;
COMMIT;
cozum:
CREATE OR REPLACE FUNCTION odev_57_kaydet (p_belge JSON) RETURN VARCHAR2 IS
  eskimis EXCEPTION;
  PRAGMA EXCEPTION_INIT(eskimis, -42699);
  v_id NUMBER := JSON_VALUE(p_belge, '$._id' RETURNING NUMBER);
BEGIN
  UPDATE odev_57_kart v SET v.data = p_belge WHERE v.data."_id" = v_id;
  RETURN CASE WHEN SQL%ROWCOUNT = 0 THEN 'YOK' ELSE 'KAYDEDILDI' END;
EXCEPTION
  WHEN eskimis THEN
    RETURN 'ESKIMIS';
END;
/
aciklama:
Yalnızca beklediğin hatayı yakaladın. `WHEN OTHERS` yazsaydın, puanı 500 olan bir belge de "eskimiş" görünürdü ve kullanıcı ekranı boşuna yenileyip dururdu.
yanlis: Bütün hataları eskimiş saymak
CREATE OR REPLACE FUNCTION odev_57_kaydet (p_belge JSON) RETURN VARCHAR2 IS
  v_id NUMBER := JSON_VALUE(p_belge, '$._id' RETURNING NUMBER);
BEGIN
  UPDATE odev_57_kart v SET v.data = p_belge WHERE v.data."_id" = v_id;
  RETURN CASE WHEN SQL%ROWCOUNT = 0 THEN 'YOK' ELSE 'KAYDEDILDI' END;
EXCEPTION
  WHEN OTHERS THEN RETURN 'ESKIMIS';
END;
/
yanlis: Etag'ı atıp son yazanı kazandırmak
CREATE OR REPLACE FUNCTION odev_57_kaydet (p_belge JSON) RETURN VARCHAR2 IS
  v_id NUMBER := JSON_VALUE(p_belge, '$._id' RETURNING NUMBER);
BEGIN
  UPDATE odev_57_kart v SET v.data = JSON_TRANSFORM(p_belge, REMOVE '$._metadata') WHERE v.data."_id" = v_id;
  RETURN CASE WHEN SQL%ROWCOUNT = 0 THEN 'YOK' ELSE 'KAYDEDILDI' END;
END;
/
test:
DECLARE
  d JSON; r VARCHAR2(40);
BEGIN
  SELECT data INTO d FROM odev_57_kart v WHERE v.data."_id" = 1;
  SELECT JSON_TRANSFORM(d, SET '$.puan' = 55) INTO d;
  EXECUTE IMMEDIATE 'BEGIN :r := odev_57_kaydet(:d); END;' USING OUT r, IN d;
  dogru('Taze belge KAYDEDILDI döndürür', r = 'KAYDEDILDI');
  esit('Puan tabloya yazıldı', say('SELECT puan FROM odev_57_k WHERE id = 1'), 55);
  EXECUTE IMMEDIATE 'BEGIN :r := odev_57_kaydet(:d); END;' USING OUT r, IN d;
  dogru('Aynı belge ikinci kez gelince ESKIMIS', r = 'ESKIMIS');
END;
---
DECLARE
  r VARCHAR2(40);
BEGIN
  EXECUTE IMMEDIATE q'[BEGIN :r := odev_57_kaydet(JSON('{"_id" : 999, "ad" : "Yok", "puan" : 1}')); END;]' USING OUT r;
  dogru('Olmayan kayıt YOK döndürür', r = 'YOK');
END;
---
hata_bekle('Başka hata yutulmamalı', q'[DECLARE r VARCHAR2(40); BEGIN r := odev_57_kaydet(JSON('{"_id" : 2, "ad" : "Kerem", "puan" : 500}')); END;]', -42692);
```
