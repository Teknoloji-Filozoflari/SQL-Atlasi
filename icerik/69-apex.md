---
no: 69
ad: "APEX: veritabanından web uygulaması"
kisim: 10
ozet: SQL bilen birinin tarayıcıda çalışan ekran yapması. APEX'in ne olduğu, bir sayfanın hangi SQL parçalarından kurulduğu ve onları iyi yazmak.
---
Çağrı merkezi bir ekran istiyor: takip numarasını yazsın, konuyu seçsin, şikâyeti açsın. Altında da açık şikâyetlerin listesi dursun. Bunun için normalde web programlama bilen birini beklersin.

**Oracle APEX**, bu tür ekranları tarayıcıdan, sürükleyip ayarlayarak yaptığın bir araç. Web tarafını o üretir. Senden istediği şeyler ise bu atlasta öğrendiklerin: bir `SELECT`, bir kontrol, bir prosedür. İş yerinde Oracle varsa APEX'e de rastlaman olası, çünkü veritabanının bütün sürümlerinde ek ücret olmadan geliyor.

```cizim APEX nerede durur?
boyut: 900 230
kutu: t 20 70 170 k1 | Tarayıcı | senin ekranın
kutu: o 260 70 170 k2 | ORDS | web sunucusu
kutu: a 500 20 370 k3 | APEX | sayfaları üretir, kendisi de PL/SQL
kutu: v 500 130 370 k3 | Leylek Kargo | tabloların, view'ların, paketlerin
ok: t o
ok: o a
ok: a v
```

Ayrı bir uygulama sunucusu yok. APEX'in kendisi veritabanının içinde yaşar, sayfa isteği gelince PL/SQL çalışır ve HTML üretir. Aradaki ORDS yalnızca tarayıcı ile veritabanını konuşturur.

> [!bilgi] Bu bölümde neyi denedim, neyi denemedim
> APEX'in kendisini kurup sayfa yapmadım. Aşağıdaki **bütün SQL ve PL/SQL** çalıştırıldı, APEX ekranlarını anlatan yerler ise belgelerinden. Bu atlasın kurduğu küçük Oracle'da APEX yok.

## Bir sayfa hangi parçalardan oluşur?

| APEX'teki adı | Ne yapar? | Senin yazdığın |
|---|---|---|
| Region: Interactive Report | Süzülen, sıralanan, indirilen liste | `SELECT` |
| Region: Interactive Grid | Excel gibi satır içinde düzenleme | `SELECT` ya da tablo adı |
| Region: Chart, Cards, Map | Grafik, kart, harita | `SELECT` |
| Page item | Kutu, seçim listesi, tarih | Liste için `SELECT` |
| Validation | Kaydetmeden önce kontrol | Hata metni döndüren fonksiyon |
| Process | Düğmeye basınca olan iş | Prosedür çağrısı |
| Authorization | Bu sayfayı kim görür? | Doğru/yanlış döndüren fonksiyon |

Sağdaki sütunda yeni bir şey yok. Şikâyet ekranını parça parça yazalım.

### Liste: bir view

```sql ad="Açık şikâyetler"
CREATE OR REPLACE VIEW ekran_sikayet AS
SELECT s.sikayet_id, g.takip_no, m.ad AS musteri, vs.sehir, s.konu, s.acilis
FROM   sikayet s
JOIN   gonderi g  ON g.gonderi_id = s.gonderi_id
JOIN   musteri m  ON m.musteri_id = g.gonderen_id
JOIN   sube    vs ON vs.sube_id   = g.varis_sube_id
WHERE  s.kapanis IS NULL;

SELECT * FROM ekran_sikayet ORDER BY acilis, sikayet_id;
```

Sorguyu doğrudan sayfaya da yazabilirsin. View'a koyarsan aynı listeyi ikinci bir sayfa ya da başka bir program da kullanır, düzeltmeyi tek yerde yaparsın.

Ekrandaki kutuların değeri sorguya **iki nokta** ile girer. 1. sayfadaki şehir kutusunun adı `P1_SEHIR` olsun:

```sql goster ad="APEX sayfasındaki sorgu"
SELECT *
FROM   ekran_sikayet
WHERE  (:P1_SEHIR IS NULL OR sehir = :P1_SEHIR)
```

İki parçalı koşul, "kutu boşsa hepsini göster" demek. `:P1_SEHIR` bir bind değişkenidir ([[50]]. bölüm), içine yazılan metin komut olarak çalışmaz.

> [!dikkat] &P1_SEHIR. ile :P1_SEHIR aynı şey değil
> APEX'te `&P1_SEHIR.` yazımı da var, o değeri metnin içine **yapıştırır**. Etikette, başlıkta işe yarar. Sorgunun içinde kullanırsan [[50]]. bölümdeki SQL injection açığını kendi elinle koymuş olursun.

### Kontrol: hata metni döndüren fonksiyon

APEX'in beklediği söz şu: sorun yoksa boş, varsa kullanıcıya gösterilecek cümle.

```plsql ad="Şikâyet açılabilir mi?"
CREATE OR REPLACE FUNCTION sikayet_hatasi (p_takip_no VARCHAR2, p_konu VARCHAR2) RETURN VARCHAR2 IS
  v_id   gonderi.gonderi_id%TYPE;
  v_acik NUMBER;
BEGIN
  IF p_konu IS NULL THEN
    RETURN 'Konu seç.';
  END IF;

  SELECT MAX(gonderi_id) INTO v_id FROM gonderi WHERE takip_no = UPPER(TRIM(p_takip_no));
  IF v_id IS NULL THEN
    RETURN 'Bu takip numarasıyla kargo yok.';
  END IF;

  SELECT COUNT(*) INTO v_acik FROM sikayet WHERE gonderi_id = v_id AND kapanis IS NULL;
  IF v_acik > 0 THEN
    RETURN 'Bu kargonun zaten açık bir şikâyeti var.';
  END IF;

  RETURN NULL;
END;
/
```

### İş: prosedür

```plsql ad="Şikâyeti aç"
CREATE OR REPLACE PROCEDURE sikayet_ac (p_takip_no VARCHAR2, p_konu VARCHAR2) IS
BEGIN
  INSERT INTO sikayet (sikayet_id, gonderi_id, konu, acilis)
  SELECT (SELECT MAX(sikayet_id) + 1 FROM sikayet), gonderi_id, p_konu, TRUNC(SYSDATE)
  FROM   gonderi
  WHERE  takip_no = UPPER(TRIM(p_takip_no));
END;
/
```

Numarayı `MAX + 1` ile almak yalnızca bu küçük örnekte sorun çıkarmaz. Gerçek tabloda `IDENTITY` olur ([[27]]. bölüm), yoksa aynı anda basan iki kişi aynı numarayı alır.

### Düğmeye basınca

Kullanıcı "Kaydet"e basınca APEX'in yaptığı aşağı yukarı şu: kontrolleri çalıştır, hata varsa göster ve dur, yoksa işleri çalıştır ve `COMMIT` et. Aynısını üç denemeyle canlandıralım:

```plsql ad="Kaydet düğmesi"
DECLARE
  PROCEDURE kaydet (p_takip_no VARCHAR2, p_konu VARCHAR2) IS
    v_hata VARCHAR2(200) := sikayet_hatasi(p_takip_no, p_konu);
  BEGIN
    IF v_hata IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('Ekranda hata: ' || v_hata);
    ELSE
      sikayet_ac(p_takip_no, p_konu);
      DBMS_OUTPUT.PUT_LINE('Şikâyet açıldı.');
    END IF;
  END;
BEGIN
  kaydet('LK0000000', 'Gecikme');
  kaydet(' lk2600418 ', 'Hasar');
  kaydet('LK2600418', 'Gecikme');
  ROLLBACK;                          -- deneme kaydı kalmasın
END;
/
```

Boşluklu ve küçük harfli yazılan numara kabul edildi, üçüncüsü ise ikinci kez açılamadı.

```tahmin
Bu kontrolü fonksiyona yazmak yerine doğrudan APEX sayfasındaki kontrol kutusuna yazsaydık ne kaybederdik?
- Bir şey kaybetmezdik, sonuç aynı
* Şikâyet başka bir yoldan açıldığında kontrol çalışmazdı
- Sayfa daha yavaş açılırdı
> Yarın bir mobil uygulama ya da gece işi de şikâyet açacak. Kontrol sayfanın içindeyse onlar bilmez. Kural veritabanında durursa her kapıda aynı kural geçerli olur. Sayfaya kalan iş, kuralı **çağırmak**.
```

## İyi yazılmış bir APEX uygulaması

- **Sayfada tek satır:** Process kutusunda `sikayet_ac(:P1_TAKIP_NO, :P1_KONU);` yazsın, elli satır PL/SQL değil. Paketin içindekini Git'te görürsün, test edersin ([[62]]. bölüm), sayfanın içindekini zor bulursun.
- **Yetki sunucuda:** Düğmeyi gizlemek yetki değildir. Adresi bilen sayfayı yine açar. Sayfaya **authorization scheme** koy, satır bazında kısıt için [[55]]. bölümdeki VPD'yi kullan.
- **Kullanıcı kim?** APEX'te herkes veritabanına aynı kullanıcıyla bağlanır. `USER` hep aynı çıkar. Kimin bastığını `:APP_USER`, prosedürün içinde `SYS_CONTEXT('APEX$SESSION', 'APP_USER')` söyler. İz tutan trigger'da bunu kullanmazsan bütün kayıtların altında aynı ad yazar.
- **HTML yapıştırma:** Müşterinin yazdığı metni "escape" ayarını kapatarak gösterirsen metnin içindeki kod başkasının tarayıcısında çalışır.
- **Yavaş sayfa, yavaş sorgudur.** Planına bakmak ([[46]]. bölüm) ilk iş. Sayfadaki liste yalnızca ilk satırları gösterse bile sorgu bütün tabloyu sıralıyor olabilir.

Uygulamanı da dosya olarak saklayabilirsin. APEX bir uygulamayı SQL dosyası halinde dışarı verir, SQLcl'in `lb generate-apex-object` komutu da aynı işi [[68]]. bölümdeki araçla birleştirir.

## Denemek istersen

1. **Kurmadan:** oracleapex.com adresinde ücretsiz bir çalışma alanı açabilirsin. Tarayıcı yeter. Oraya gerçek müşteri verisi koyma.
2. **Kendi Oracle'ında:** Önce ORDS, sonra APEX kurulur. APEX 26.1 en az 19c'nin 19.18 güncellemesini ya da 26ai'nin 23.26.0 sürümünü, yanında ORDS 26.1.1'i ister. Free sürümde de çalışır.
3. **İş yerinde:** Büyük ihtimalle veritabanı yöneticinin açtığı bir çalışma alanı vardır. Sor.

İlk ekranın için en kolay yol, "Create App" sihirbazına bir tablo ya da view adı vermek. Liste ve form sayfasını kendisi kurar, sen değiştirerek öğrenirsin.

> [!bilgi] 26.1 ile gelenler
> Yeni sürümde rapora "geçen ayın geciken kargoları" gibi düz cümleyle süzgeç yazdırmak, onaylı işleri yapabilen yapay zekâ yardımcıları kurmak ve uygulamayı okunur bir metin (APEXlang) olarak saklamak var. Yazılan SQL'in doğruluğuna bakmak yine sana kalıyor.

APEX her işe uymaz. Yüz binlerce dış müşterinin girdiği bir site ya da özel tasarımlı bir mobil uygulama için ayrı bir web ekibi daha doğru. Şirket içi ekranlarda, Excel'le dönen işlerde ise SQL bilen tek kişi ekranı baştan sona kendisi çıkarabilir.

```sql ad="Topla"
DROP PROCEDURE sikayet_ac;
DROP FUNCTION sikayet_hatasi;
DROP VIEW ekran_sikayet;
```

## Alıştırmalar

```alistirma 69.1 Kontrol fonksiyonu
Kargo kabul ekranı için `kabul_hatasi(p_telefon VARCHAR2, p_desi NUMBER) RETURN VARCHAR2` yaz. Sorun yoksa boş dönsün. `p_telefon` içindeki rakamların sayısı 10 değilse `Telefon 10 haneli olmalı.`, `p_desi` boşsa ya da 1 ile 150 arasında değilse `Desi 1 ile 150 arasında olmalı.` dönsün. İkisi de yanlışsa telefon mesajı gelsin. Boş telefon da hatalıdır.
tur: NESNE
nesne: kabul_hatasi
ipucu: Kontrolleri sırayla yaz, ilk sorunda `RETURN` et. Boş değer hiçbir karşılaştırmada "doğru" vermez, onu ayrıca düşün.
ipucu: `IF NVL(LENGTH(REGEXP_REPLACE(p_telefon, '[^0-9]')), 0) <> 10 THEN RETURN '...'; END IF;`
cozum:
CREATE OR REPLACE FUNCTION kabul_hatasi (p_telefon VARCHAR2, p_desi NUMBER) RETURN VARCHAR2 IS
BEGIN
  IF NVL(LENGTH(REGEXP_REPLACE(p_telefon, '[^0-9]')), 0) <> 10 THEN
    RETURN 'Telefon 10 haneli olmalı.';
  END IF;

  IF p_desi IS NULL OR p_desi NOT BETWEEN 1 AND 150 THEN
    RETURN 'Desi 1 ile 150 arasında olmalı.';
  END IF;

  RETURN NULL;
END;
/
test:
DECLARE
  v VARCHAR2(200);
  FUNCTION f (t VARCHAR2, d NUMBER) RETURN VARCHAR2 IS r VARCHAR2(200); BEGIN
    EXECUTE IMMEDIATE 'BEGIN :1 := kabul_hatasi(:2, :3); END;' USING OUT r, t, d; RETURN r; END;
BEGIN
  dogru('Doğru bilgide boş dönmeli', f('(532) 000 10 01', 5) IS NULL);
  dogru('1 ve 150 desi kabul edilmeli', f('5320001001', 1) IS NULL AND f('5320001001', 150) IS NULL);
  dogru('9 haneli telefon', f('532 000 10 0', 5) = 'Telefon 10 haneli olmalı.');
  dogru('11 haneli telefon', f('0532 000 10 01', 5) = 'Telefon 10 haneli olmalı.');
  dogru('Boş telefon', f(NULL, 5) = 'Telefon 10 haneli olmalı.');
  dogru('151 desi', f('5320001001', 151) = 'Desi 1 ile 150 arasında olmalı.');
  dogru('0 desi', f('5320001001', 0) = 'Desi 1 ile 150 arasında olmalı.');
  dogru('Boş desi', f('5320001001', NULL) = 'Desi 1 ile 150 arasında olmalı.');
  dogru('İkisi de yanlışsa telefon mesajı', f('12', 500) = 'Telefon 10 haneli olmalı.');
END;
yanlis: Boş telefon ve boş desi kontrolden geçiyor. `NULL <> 10` ve `NULL NOT BETWEEN ...` "doğru" değil "bilinmiyor"dur, `IF` atlar.
CREATE OR REPLACE FUNCTION kabul_hatasi (p_telefon VARCHAR2, p_desi NUMBER) RETURN VARCHAR2 IS BEGIN IF LENGTH(REGEXP_REPLACE(p_telefon, '[^0-9]')) <> 10 THEN RETURN 'Telefon 10 haneli olmalı.'; END IF; IF p_desi NOT BETWEEN 1 AND 150 THEN RETURN 'Desi 1 ile 150 arasında olmalı.'; END IF; RETURN NULL; END;
/
temizlik:
DROP FUNCTION kabul_hatasi;
```

```alistirma 69.2 Boş kutu "hepsi" demek
Panodaki kart, iki süzgece göre kargo sayısını gösterecek. `kargo_sayisi(p_sehir VARCHAR2, p_durum VARCHAR2) RETURN NUMBER` yaz: varış şubesinin şehri `p_sehir`, durumu `p_durum` olan kargoların sayısını döndürsün. Bir parametre boşsa o süzgeç uygulanmasın. İkisi de boşsa bütün kargolar sayılsın.
tur: NESNE
nesne: kargo_sayisi
ipucu: Her süzgeç kendi parantezinde iki seçenekli: ya parametre boş ya da değer tutuyor.
ipucu: `WHERE (p_sehir IS NULL OR s.sehir = p_sehir) AND (p_durum IS NULL OR g.durum = p_durum)`
cozum:
CREATE OR REPLACE FUNCTION kargo_sayisi (p_sehir VARCHAR2, p_durum VARCHAR2) RETURN NUMBER IS
  v NUMBER;
BEGIN
  SELECT COUNT(*)
  INTO   v
  FROM   gonderi g
  JOIN   sube s ON s.sube_id = g.varis_sube_id
  WHERE  (p_sehir IS NULL OR s.sehir = p_sehir)
  AND    (p_durum IS NULL OR g.durum = p_durum);

  RETURN v;
END;
/
test:
DECLARE
  FUNCTION f (s VARCHAR2, d VARCHAR2) RETURN NUMBER IS r NUMBER; BEGIN
    EXECUTE IMMEDIATE 'BEGIN :1 := kargo_sayisi(:2, :3); END;' USING OUT r, s, d; RETURN r; END;
BEGIN
  esit('İki süzgeç de boş', f(NULL, NULL), say('SELECT COUNT(*) FROM gonderi'));
  esit('Yalnızca şehir: İstanbul', f('İstanbul', NULL), say(q'[SELECT COUNT(*) FROM gonderi WHERE varis_sube_id IN (SELECT sube_id FROM sube WHERE sehir = 'İstanbul')]'));
  esit('Yalnızca durum: TESLIM', f(NULL, 'TESLIM'), say(q'[SELECT COUNT(*) FROM gonderi WHERE durum = 'TESLIM']'));
  esit('İkisi birden: Ankara ve TESLIM', f('Ankara', 'TESLIM'), say(q'[SELECT COUNT(*) FROM gonderi WHERE durum = 'TESLIM' AND varis_sube_id IN (SELECT sube_id FROM sube WHERE sehir = 'Ankara')]'));
  esit('Olmayan şehir', f('Kars', NULL), 0);
END;
yanlis: `AND`, `OR`'dan önce hesaplanır. Parantez olmadığı için şehir boşken durum süzgeci hiç uygulanmıyor.
CREATE OR REPLACE FUNCTION kargo_sayisi (p_sehir VARCHAR2, p_durum VARCHAR2) RETURN NUMBER IS v NUMBER; BEGIN SELECT COUNT(*) INTO v FROM gonderi g JOIN sube s ON s.sube_id = g.varis_sube_id WHERE p_sehir IS NULL OR s.sehir = p_sehir AND p_durum IS NULL OR g.durum = p_durum; RETURN v; END;
/
yanlis: Çıkış şubesine bakmışsın. İstenen **varış** şubesinin şehri.
CREATE OR REPLACE FUNCTION kargo_sayisi (p_sehir VARCHAR2, p_durum VARCHAR2) RETURN NUMBER IS v NUMBER; BEGIN SELECT COUNT(*) INTO v FROM gonderi g JOIN sube s ON s.sube_id = g.cikis_sube_id WHERE (p_sehir IS NULL OR s.sehir = p_sehir) AND (p_durum IS NULL OR g.durum = p_durum); RETURN v; END;
/
temizlik:
DROP FUNCTION kargo_sayisi;
```

## Özet

- APEX, veritabanının içinde yaşayan bir ekran yapma aracı. Oracle'ın bütün sürümlerinde ek ücretsiz.
- Bir sayfa = `SELECT` + kontrol fonksiyonu + prosedür. Üçünü de zaten yazabiliyorsun.
- Kutudaki değeri sorguya `:P1_AD` ile ver. `&P1_AD.` metin yapıştırır, injection açar.
- Kuralı ve işi pakete koy, sayfadan yalnızca çağır.
- Düğme gizlemek yetki değildir. `USER` herkes için aynıdır, kişi `:APP_USER` içindedir.
