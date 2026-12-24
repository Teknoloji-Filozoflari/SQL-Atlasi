---
no: 66
ad: Kuyruklar
kisim: 10
ozet: Şimdi yazılsın, birazdan yapılsın. SMS, e-posta, başka sisteme haber gibi işleri kaybetmeden ve iki kez yapmadan sıraya koymak.
---
Kargo teslim edilince müşteriye SMS gidecek. İlk akla gelen, teslim kaydını yazan prosedürün içinden SMS firmasını çağırmak. İki sorun çıkar:

- SMS firması o sırada yavaşsa kurye ekranda bekler, `gonderi` satırı da kilitli kalır.
- SMS gitti, sonra işlem `ROLLBACK` oldu. Teslim edilmemiş kargo için "teslim edildi" mesajı gitti ve **geri alınamaz**.

Çözüm, işi hemen yapmak yerine **yapılacağını yazmak**. Mesaj bir tabloya eklenir, ayrı çalışan bir program tablodan alıp gönderir. Bu tabloya kuyruk denir.

```cizim İşi yazan ve yapan ayrı
boyut: 900 250
kutu: a 20 90 200 k1 | Teslim kaydı | UPDATE gonderi | INSERT sms
kutu: b 330 90 200 k2 | Kuyruk | bekleyen SMS'ler
kutu: c 640 40 220 k3 | Çalışan 1 | alır, gönderir, siler
kutu: d 640 150 220 k3 | Çalışan 2 | alır, gönderir, siler
ok: a b | aynı COMMIT
ok: b c
ok: b d
```

Resimdeki en önemli söz **aynı COMMIT**. Teslim kaydı ile mesaj tek işlemde yazılıyor. İşlem geri alınırsa mesaj da yok olur. İkisi birden vardır ya da ikisi birden yoktur.

## Elle kuyruk: bir tablo yeter

Her sürümde çalışan, iş yerinde en sık göreceğin hali:

```sql ad="Kuyruk tablosu"
DROP TABLE IF EXISTS sms PURGE;

CREATE TABLE sms (
  sms_id  NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  telefon VARCHAR2(20)  NOT NULL,
  metin   VARCHAR2(300) NOT NULL,
  durum   VARCHAR2(10)  DEFAULT 'BEKLIYOR' NOT NULL,
  deneme  NUMBER        DEFAULT 0 NOT NULL,
  eklendi TIMESTAMP     DEFAULT SYSTIMESTAMP NOT NULL
);

INSERT INTO sms (telefon, metin)
SELECT m.telefon, g.takip_no || ' numaralı kargon teslim edildi.'
FROM   gonderi g
JOIN   musteri m ON m.musteri_id = g.gonderen_id
WHERE  g.durum = 'TESLIM' AND m.telefon IS NOT NULL
ORDER  BY g.gonderi_id
FETCH  FIRST 6 ROWS ONLY;

COMMIT;
```

### İki çalışan aynı mesajı almasın

Çalışan "bekleyen ilk iki mesaj" deyip kilitlesin:

```sql ad="Çalışan 1"
SELECT sms_id, telefon
FROM   sms
WHERE  durum = 'BEKLIYOR'
AND    sms_id <= 2
FOR UPDATE;
```

İkinci çalışan aynı satırları isterse, birincinin işi bitene kadar bekler. SMS göndermek saniyeler sürüyorsa ikinci çalışanın hiçbir faydası olmaz. `SKIP LOCKED` tam bunun için: **kilitli satırı görmezden gel, sıradakini ver.**

```sql oturum=2 ad="Çalışan 2"
SELECT sms_id, telefon
FROM   sms
WHERE  durum = 'BEKLIYOR'
ORDER  BY sms_id
FOR UPDATE SKIP LOCKED;
```

İkinci çalışan 1 ve 2'yi hiç görmedi, beklemedi de. İkisi de bıraksın:

```sql ad="Çalışan 1 bıraktı"
ROLLBACK;
```

```sql oturum=2 ad="Çalışan 2 bıraktı"
ROLLBACK;
```

### "İlk iki tanesini ver" tuzağı

Çalışan 2 kalanların **hepsini** kilitledi. Üçüncü çalışana iş kalmadı. Her çalışan ikişer ikişer alsın istiyoruz. Akla ilk gelen `ROWNUM <= 2`:

```sql ad="Çalışan 1"
SELECT sms_id
FROM   sms
WHERE  durum = 'BEKLIYOR' AND ROWNUM <= 2
FOR UPDATE SKIP LOCKED;
```

```sql oturum=2 ad="Çalışan 2, aynı sorgu"
SELECT sms_id
FROM   sms
WHERE  durum = 'BEKLIYOR' AND ROWNUM <= 2
FOR UPDATE SKIP LOCKED;
```

Dört mesaj bekliyor ama ikinci çalışan boş döndü. Sıralama şöyle işliyor: önce `ROWNUM` ilk iki satırı seçiyor, **sonra** kilitliler atlanıyor. Seçilen iki satır da kilitliydi. Yük artınca çalışanların çoğu boşta kalır ve kuyruk uzar.

26ai'de `FETCH FIRST` doğru sırayla çalışıyor:

```sql surum=26ai oturum=2 ad="Çalışan 2, FETCH FIRST ile"
SELECT sms_id
FROM   sms
WHERE  durum = 'BEKLIYOR'
ORDER  BY sms_id
FETCH  FIRST 2 ROWS ONLY
FOR UPDATE SKIP LOCKED;
```

> [!bilgi] 18c ve 21c'de olmuyor
> Aynı sorgu o sürümlerde `ORA-02014` verdi. Orada satırları cursor ile, istediğin kadarını çekerek alırsın. Kilit satır çekildikçe konur, çekmediğin satır serbest kalır. Aşağıdaki prosedür böyle yazıldı, her sürümde çalışır.

```sql ad="Çalışan 1 bıraktı"
ROLLBACK;
```

```sql oturum=2 ad="Çalışan 2 bıraktı"
ROLLBACK;
```

### Çalışanın tamamı

```plsql ad="Al, gönder, işaretle"
CREATE OR REPLACE PROCEDURE sms_isle (p_kac NUMBER DEFAULT 2) IS
  CURSOR bekleyen IS
    SELECT sms_id, telefon, metin
    FROM   sms
    WHERE  durum = 'BEKLIYOR'
    ORDER  BY sms_id
    FOR UPDATE SKIP LOCKED;
  TYPE sms_listesi IS TABLE OF bekleyen%ROWTYPE;
  v_liste sms_listesi;
BEGIN
  OPEN bekleyen;
  FETCH bekleyen BULK COLLECT INTO v_liste LIMIT p_kac;   -- yalnızca bu kadarı kilitlenir

  FOR i IN 1 .. v_liste.COUNT LOOP
    BEGIN
      -- Gerçekte burada SMS firması çağrılır. Denemek için 5 numaralı mesaj hep hata versin:
      IF v_liste(i).sms_id = 5 THEN
        RAISE_APPLICATION_ERROR(-20070, 'SMS firması cevap vermedi');
      END IF;
      UPDATE sms SET durum = 'GITTI' WHERE sms_id = v_liste(i).sms_id;
    EXCEPTION
      WHEN OTHERS THEN
        UPDATE sms
        SET    deneme = deneme + 1,
               durum  = CASE WHEN deneme + 1 >= 3 THEN 'HATALI' ELSE 'BEKLIYOR' END
        WHERE  sms_id = v_liste(i).sms_id;
    END;
  END LOOP;

  CLOSE bekleyen;
  COMMIT;
END;
/
```

```plsql ad="Beş tur çalıştır"
BEGIN
  FOR i IN 1 .. 5 LOOP
    sms_isle;
  END LOOP;
END;
/
```

```sql ad="Kuyruğun son hali"
SELECT sms_id, durum, deneme FROM sms ORDER BY sms_id;
```

5 numaralı mesaj üç kez denendi ve `HATALI` diye kenara ayrıldı. Bunu yapmasaydık hep başta kalır, her turda yeniden denenirdi. Birinin düzenli bakacağı bir `HATALI` listesi, kuyruğun en az kuyruk kadar gerekli parçası.

> [!dikkat] Aynı mesaj iki kez gidebilir
> SMS firması mesajı kabul etti, tam o anda sunucu kapandı, `COMMIT` yetişmedi. Mesaj hâlâ `BEKLIYOR`. Açılınca bir daha gider. Bunu kuyrukla önleyemezsin, çünkü SMS firması senin işleminin parçası değil. Kuyruklar "**en az bir kez**" sözü verir. Çaresi karşı tarafta: her mesajla birlikte `sms_id`'yi de gönder, firma aynı numarayı ikinci kez görürse yok saysın.

```tahmin
Çalışan programın içinde, mesajı gönderdikten **önce** `COMMIT` etsek ne değişirdi?
- Daha güvenli olurdu, kilit kısa sürer
* Sunucu arada kapanırsa mesaj "gitti" görünür ama hiç gitmemiştir
- Hiçbir şey, sıra önemli değil
> Önce `COMMIT`, sonra gönder: **en çok bir kez**. Önce gönder, sonra `COMMIT`: **en az bir kez**. SMS'te iki kez gitmesi hiç gitmemesinden iyidir. Para çekmede ise karşı tarafın aynı isteği tanıması şart.
```

## Oracle'ın kendi kuyruğu

Oracle'da kuyruk için hazır bir yapı var. Adı yıllar içinde değişti, iş yerinde üçünü de duyabilirsin: Advanced Queuing (AQ), Sharded Queue, şimdi **Transactional Event Queues** (TxEventQ). Yaptığı iş elle yazdığımızla aynı: mesaj senin işleminin parçasıdır. Üstüne şunları ekler: mesaj gelene kadar **boş sorgu atmadan** bekleme, geciktirme, kendiliğinden yeniden deneme, süresi dolanı atma, bir mesajı birden çok uygulamaya dağıtma.

Paketleri kullanmak için yetki gerekiyor. Yönetici bağlantısında:

```sql oturum=yonetici ad="Yetki ver"
GRANT EXECUTE ON sys.dbms_aq    TO ogren;
GRANT EXECUTE ON sys.dbms_aqadm TO ogren;
```

Kuyruğu kur. Mesajların içi JSON olsun:

```plsql surum=21c ad="Kuyruğu kur ve aç"
BEGIN
  DBMS_AQADM.CREATE_TRANSACTIONAL_EVENT_QUEUE(
    queue_name         => 'sms_kuyrugu',
    queue_payload_type => 'JSON',
    max_retries        => 2);
  DBMS_AQADM.START_QUEUE('sms_kuyrugu');
END;
/
```

`DBMS_AQ` çağrıları çok parametre ister. Uygulama bunlarla uğraşmasın diye iki küçük prosedürün arkasına koyalım:

```plsql surum=21c ad="Koy ve al"
CREATE OR REPLACE PACKAGE sms_kutusu AS
  PROCEDURE koy (p_mesaj JSON, p_gecikme_sn NUMBER DEFAULT 0);
  PROCEDURE al  (p_bekle_sn NUMBER DEFAULT 0);
END;
/

CREATE OR REPLACE PACKAGE BODY sms_kutusu AS
  PROCEDURE koy (p_mesaj JSON, p_gecikme_sn NUMBER DEFAULT 0) IS
    v_ayar  DBMS_AQ.ENQUEUE_OPTIONS_T;
    v_bilgi DBMS_AQ.MESSAGE_PROPERTIES_T;
    v_no    RAW(16);
  BEGIN
    v_bilgi.delay := p_gecikme_sn;
    DBMS_AQ.ENQUEUE('sms_kuyrugu', v_ayar, v_bilgi, p_mesaj, v_no);
  END;

  PROCEDURE al (p_bekle_sn NUMBER DEFAULT 0) IS
    v_ayar  DBMS_AQ.DEQUEUE_OPTIONS_T;
    v_bilgi DBMS_AQ.MESSAGE_PROPERTIES_T;
    v_mesaj JSON;
    v_no    RAW(16);
    kuyruk_bos EXCEPTION;
    PRAGMA EXCEPTION_INIT(kuyruk_bos, -25228);
  BEGIN
    v_ayar.wait := p_bekle_sn;
    DBMS_AQ.DEQUEUE('sms_kuyrugu', v_ayar, v_bilgi, v_mesaj, v_no);
    DBMS_OUTPUT.PUT_LINE(JSON_SERIALIZE(v_mesaj) || ', önceki deneme: ' || v_bilgi.attempts);
  EXCEPTION
    WHEN kuyruk_bos THEN
      DBMS_OUTPUT.PUT_LINE('Kuyruk boş');
  END;
END;
/
```

Bir mesaj koyalım ama `COMMIT` etmeyelim:

```plsql surum=21c ad="Sen: mesajı koydun"
BEGIN
  sms_kutusu.koy(JSON('{"telefon": "0532 000 10 01", "metin": "Kargon yola çıktı"}'));
END;
/
```

```plsql surum=21c oturum=2 ad="Çalışan: kuyrukta ne var?"
BEGIN sms_kutusu.al; END;
/
```

Çalışan görmedi. Mesaj senin işleminin parçası, henüz yok sayılır:

```sql surum=21c ad="COMMIT"
COMMIT;
```

```plsql surum=21c oturum=2 ad="Çalışan bir daha sordu"
BEGIN sms_kutusu.al; END;
/
```

Mesajı aldı. Gönderirken hata çıktığını düşün, çalışan `ROLLBACK` etti:

```plsql surum=21c oturum=2 ad="Gönderemedi, geri bıraktı, yeniden aldı"
BEGIN
  ROLLBACK;
  sms_kutusu.al;
  ROLLBACK;
  sms_kutusu.al;
END;
/
```

Mesaj bir kez daha geldi, bu kez "önceki deneme: 1" bilgisiyle. İkinci geri bırakmadan sonra gelmedi, çünkü `max_retries => 2` demiştik. Kaybolmadı, kenara ayrıldı:

```sql surum=21c ad="Kuyruktaki mesajlar"
SELECT msg_state, retry_count, JSON_VALUE(user_data, '$.telefon') AS telefon
FROM   aq$sms_kuyrugu;
```

Elle yazdığımız `deneme` sütununu ve `HATALI` durumunu burada kuyruğun kendisi tutuyor.

### Gecikmeli mesaj ve beklemek

"Teslimden bir saat sonra memnuniyet sorusu gönder" için saate bakan bir iş yazmana gerek yok. Üç saniye gecikmeyle deneyelim:

```plsql surum=21c ad="3 saniye sonra görünsün"
BEGIN
  sms_kutusu.koy(JSON('{"telefon": "0532 000 10 02", "metin": "Bizi puanla"}'), p_gecikme_sn => 3);
  COMMIT;
END;
/
```

```plsql surum=21c oturum=2 ad="Çalışan 10 saniyeye kadar bekler"
DECLARE
  t NUMBER := DBMS_UTILITY.GET_TIME;
BEGIN
  sms_kutusu.al(p_bekle_sn => 10);
  COMMIT;
  DBMS_OUTPUT.PUT_LINE('Bekledi: ' || ROUND((DBMS_UTILITY.GET_TIME - t) / 100) || ' saniye');
END;
/
```

Çalışan on saniyenin dolmasını beklemedi, mesaj görünür olur olmaz uyandı. Elle kuyrukta bunun için sürekli `SELECT` atman gerekir.

Kuyruğu kaldırmak da kendi komutunu ister. `DROP TABLE` burada `ORA-24005` verir:

```plsql surum=21c ad="Kuyruğu kaldır"
BEGIN
  DBMS_AQADM.STOP_QUEUE('sms_kuyrugu');
  DBMS_AQADM.DROP_TRANSACTIONAL_EVENT_QUEUE('sms_kuyrugu');
END;
/
```

```sql surum=21c ad="Paketi ve tabloyu kaldır"
DROP PACKAGE sms_kutusu;
DROP PROCEDURE sms_isle;
DROP TABLE sms PURGE;
```

```sql oturum=yonetici ad="Yetkileri geri al"
REVOKE EXECUTE ON sys.dbms_aq    FROM ogren;
REVOKE EXECUTE ON sys.dbms_aqadm FROM ogren;
```

> [!bilgi] İş yerindeki sürümde
> 19c'de aynı kuyruğun komutu `CREATE_SHARDED_QUEUE`, JSON yerine de `RAW`, metin ya da senin tanımladığın bir `TYPE` taşır. Daha eski kodlarda `CREATE_QUEUE_TABLE` ve `CREATE_QUEUE` görürsün, o da klasik AQ. Kuyruklar Standard Edition dahil bütün sürümlerde var.

## Hangisini seçmeli?

| Durum | Seçim |
|---|---|
| Günde birkaç bin mesaj, tek uygulama, herkes SQL biliyor | Kendi tablon ve `SKIP LOCKED` |
| Saniyede yüzlerce mesaj, birden çok okuyan, gecikme, bekleme | TxEventQ |
| Mesajlar şirketin her yerine gidiyor, çoğu Oracle dışında | Kafka, RabbitMQ gibi ayrı bir sistem |

Üçüncüsünde baştaki sorun geri gelir: veritabanına yazmak ile Kafka'ya yazmak **aynı `COMMIT`'te olmaz**. Yaygın çözüm, mesajı yine önce kendi tablona yazmak (buna "outbox" denir) ve ayrı bir programla dışarı taşımak. Yani bu bölümün ilk yarısı orada da gerekir.

## Alıştırmalar

```alistirma 66.1 Sıradaki bildirimi al
`bildirim` tablosunda `bildirim_id`, `metin` ve `durum` var. `bildirim_al(p_id OUT NUMBER)` prosedürünü yaz: durumu `BEKLIYOR` olan bildirimlerin en küçük numaralısını **başka çalışanın kilitlediklerini atlayarak** alsın, durumunu `ISLENIYOR` yapsın, numarasını `p_id` ile versin. Bekleyen yoksa `p_id` boş kalsın. `COMMIT` etme, onu çağıran yapacak.
tur: NESNE
nesne: bildirim_al
ipucu: Bir cursor aç, ondan **bir** satır çek. Çekmediğin satır kilitlenmez.
ipucu: `CURSOR c IS SELECT bildirim_id FROM bildirim WHERE durum = 'BEKLIYOR' ORDER BY bildirim_id FOR UPDATE SKIP LOCKED;` sonra `FETCH c INTO p_id;`
hazirlik:
DROP TABLE IF EXISTS bildirim PURGE;
CREATE TABLE bildirim (bildirim_id NUMBER PRIMARY KEY, metin VARCHAR2(100), durum VARCHAR2(10) DEFAULT 'BEKLIYOR' NOT NULL);
INSERT INTO bildirim VALUES (3, 'Kargon yola çıktı', 'BEKLIYOR');
INSERT INTO bildirim VALUES (1, 'Kargon teslim edildi', 'GITTI');
INSERT INTO bildirim VALUES (2, 'Kargon şubede', 'BEKLIYOR');
COMMIT;
cozum:
CREATE OR REPLACE PROCEDURE bildirim_al (p_id OUT NUMBER) IS
  CURSOR c IS
    SELECT bildirim_id
    FROM   bildirim
    WHERE  durum = 'BEKLIYOR'
    ORDER  BY bildirim_id
    FOR UPDATE SKIP LOCKED;
BEGIN
  OPEN c;
  FETCH c INTO p_id;
  IF c%FOUND THEN
    UPDATE bildirim SET durum = 'ISLENIYOR' WHERE CURRENT OF c;
  END IF;
  CLOSE c;
END;
/
test:
DECLARE v NUMBER; BEGIN
  EXECUTE IMMEDIATE 'BEGIN bildirim_al(:1); END;' USING OUT v;
  esit('İlk çağrının verdiği numara', v, 2);
  esit('Alınan bildirimin durumu ISLENIYOR olmalı', say('SELECT COUNT(*) FROM bildirim WHERE bildirim_id = 2 AND durum = ''ISLENIYOR'''), 1);
  EXECUTE IMMEDIATE 'BEGIN bildirim_al(:1); END;' USING OUT v;
  esit('İkinci çağrının verdiği numara', v, 3);
  EXECUTE IMMEDIATE 'BEGIN bildirim_al(:1); END;' USING OUT v;
  dogru('Bekleyen kalmayınca p_id boş olmalı', v IS NULL);
END;
---
esit('Kilitli satırı atlayan prosedür (SKIP LOCKED)', say(q'[SELECT COUNT(DISTINCT name) FROM user_source WHERE name = 'BILDIRIM_AL' AND REGEXP_LIKE(text, 'SKIP\s+LOCKED', 'i')]'), 1);
yanlis: Tek başına doğru çalışır. İkinci çalışan ise birincinin kilitlediği satırda bekler, `SKIP LOCKED` yok.
CREATE OR REPLACE PROCEDURE bildirim_al (p_id OUT NUMBER) IS
  CURSOR c IS SELECT bildirim_id FROM bildirim WHERE durum = 'BEKLIYOR' ORDER BY bildirim_id FOR UPDATE;
BEGIN
  OPEN c;
  FETCH c INTO p_id;
  IF c%FOUND THEN
    UPDATE bildirim SET durum = 'ISLENIYOR' WHERE CURRENT OF c;
  END IF;
  CLOSE c;
END;
/
temizlik:
DROP PROCEDURE bildirim_al;
DROP TABLE IF EXISTS bildirim PURGE;
```

```alistirma 66.2 Takılanları kurtar
Çalışan program mesajı `ISLENIYOR` yapıp kapandıysa mesaj sonsuza kadar öyle kalır. `is_kuyrugu` tablosunda durumu `ISLENIYOR` olan ve `alindi` zamanı **10 dakikadan eski** satırları tek `UPDATE` ile kurtar: `deneme` bir artsın, yeni `deneme` 3 ya da üstüyse durum `HATALI`, değilse `BEKLIYOR` olsun. Diğer satırlara dokunma.
tur: VERI
ipucu: Hangi satırlar sorusunu `WHERE`, yeni durum sorusunu `SET` içindeki `CASE` cevaplar.
ipucu: On dakika önce: `SYSDATE - INTERVAL '10' MINUTE`. `SET` içinde `deneme` hâlâ **eski** değerdir, o yüzden `deneme + 1 >= 3` diye sor.
hazirlik:
DROP TABLE IF EXISTS is_kuyrugu PURGE;
CREATE TABLE is_kuyrugu (is_id NUMBER PRIMARY KEY, durum VARCHAR2(10) NOT NULL, deneme NUMBER NOT NULL, alindi DATE);
INSERT INTO is_kuyrugu VALUES (1, 'ISLENIYOR', 0, SYSDATE - INTERVAL '40' MINUTE);
INSERT INTO is_kuyrugu VALUES (2, 'ISLENIYOR', 2, SYSDATE - INTERVAL '25' MINUTE);
INSERT INTO is_kuyrugu VALUES (3, 'ISLENIYOR', 1, SYSDATE - INTERVAL '30' MINUTE);
INSERT INTO is_kuyrugu VALUES (4, 'ISLENIYOR', 2, SYSDATE);
INSERT INTO is_kuyrugu VALUES (5, 'GITTI', 1, SYSDATE - INTERVAL '90' MINUTE);
INSERT INTO is_kuyrugu VALUES (6, 'BEKLIYOR', 0, NULL);
COMMIT;
cozum:
UPDATE is_kuyrugu
SET    deneme = deneme + 1,
       durum  = CASE WHEN deneme + 1 >= 3 THEN 'HATALI' ELSE 'BEKLIYOR' END
WHERE  durum = 'ISLENIYOR'
AND    alindi < SYSDATE - INTERVAL '10' MINUTE;
test:
esit('Yeniden sıraya giren, denemesi bir artmış satır (1 ve 3)', say(q'[SELECT COUNT(*) FROM is_kuyrugu WHERE (is_id, durum, deneme) IN ((1, 'BEKLIYOR', 1), (3, 'BEKLIYOR', 2))]'), 2);
esit('Üçüncü denemesi de boşa giden satır (2) HATALI olmalı', say(q'[SELECT COUNT(*) FROM is_kuyrugu WHERE is_id = 2 AND durum = 'HATALI' AND deneme = 3]'), 1);
esit('Dokunulmaması gereken satırlar (4, 5, 6)', say(q'[SELECT COUNT(*) FROM is_kuyrugu WHERE (is_id, durum, deneme) IN ((4, 'ISLENIYOR', 2), (5, 'GITTI', 1), (6, 'BEKLIYOR', 0))]'), 3);
yanlis: `SET` içindeki `deneme` eski değer. 2 numaralı satır üçüncü kez denendi ama yeniden sıraya girdi.
UPDATE is_kuyrugu SET deneme = deneme + 1, durum = CASE WHEN deneme >= 3 THEN 'HATALI' ELSE 'BEKLIYOR' END WHERE durum = 'ISLENIYOR' AND alindi < SYSDATE - INTERVAL '10' MINUTE;
yanlis: Az önce alınmış, hâlâ üzerinde çalışılan mesajı da geri almışsın. O mesaj iki kez gider.
UPDATE is_kuyrugu SET deneme = deneme + 1, durum = CASE WHEN deneme + 1 >= 3 THEN 'HATALI' ELSE 'BEKLIYOR' END WHERE durum = 'ISLENIYOR';
temizlik:
DROP TABLE IF EXISTS is_kuyrugu PURGE;
```

## Özet

- Veritabanı dışındaki işi işlemin içinde yapma. Yapılacağını **aynı `COMMIT`** ile kuyruğa yaz.
- `FOR UPDATE SKIP LOCKED` ile birden çok çalışan birbirini beklemeden iş alır. `ROWNUM` ile birleştirme, cursor'dan istediğin kadarını çek.
- Kuyruklar "en az bir kez" sözü verir. Karşı taraf aynı mesajı ikinci kez görünce tanıyabilmeli.
- Yeniden deneme sayısı ve `HATALI` listesi olmayan kuyruk eninde sonunda tıkanır.
- TxEventQ beklemeyi, gecikmeyi ve yeniden denemeyi hazır verir. Mesaj yine senin işleminin parçasıdır.
