---
no: 13
ad: İç içe SELECT: her satır için yeniden
kisim: 2
ozet: İçteki sorgu dıştaki satırın değerini kullanıyorsa tek başına çalışmaz. Dıştaki her satır için bir kere daha çalışır. EXISTS de böyledir.
---
[[12|Önceki bölümde]] içteki sorguyu seçip tek başına çalıştırabiliyorduk. Bazen bunu yapınca Oracle "böyle bir sütun yok" der. Çünkü içerideki sorgu dışarıdaki tablonun bir sütununu kullanıyordur. Buna **bağlı alt sorgu** denir (İngilizcesi *correlated subquery*).

## Dıştaki bir satır verir, içteki cevap verir

Soru: "**Kendi şubesindeki** kuryelerin ortalamasından çok kazanan kuryeler kim?" Ortalama herkes için aynı değil; her kuryenin karşılaştırılacağı sayı şubesine göre değişiyor.

```sahne Kendi şubesinin ortalamasını geçen kuryeler
SELECT c.ad, c.sube_id, c.maas
FROM   calisan c
WHERE  c.gorev = 'Kurye'
AND    c.maas > (SELECT AVG(x.maas)
                 FROM   calisan x
                 WHERE  x.gorev = 'Kurye'
                 AND    x.sube_id = c.sube_id)
=== İçteki dışarıya bağlı
isik: c.sube_id #2
İçerideki `c.sube_id` dıştaki satırdan gelir. Bu kutuyu tek başına çalıştıramazsın, çünkü `c` içeride tanımlı değil. Dıştaki sorgu satırlarını sırayla ele alır ve her satırda kutuyu bir kere çalıştırır.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
=== Birinci satır: Murat, şube 4
koli: 1
isik: AND    x.sube_id = c.sube_id
`c.sube_id` yerine 4 konur. İçteki sorgu şube 4'ün kurye ortalamasını bulur: 51667. Murat'ın maaşı 52000, geçiyor.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE calisan_id WHEN 111 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 4 için
SELECT 'x' || calisan_id AS "_k", 'g1' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 4 ORDER BY calisan_id
=== İkinci satır: Oya, yine şube 4
koli: 1
isik: AND    x.sube_id = c.sube_id
Aynı şube, aynı ortalama. Oya 54000 ile geçiyor.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE calisan_id WHEN 111 THEN 'tut' WHEN 112 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 4 için
SELECT 'x' || calisan_id AS "_k", 'g1' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 4 ORDER BY calisan_id
=== Beşinci satır: Rıza, şube 6
koli: 1
isik: AND    x.sube_id = c.sube_id
Kaan ve Volkan elendi. Sıra Rıza'da ve değer değişti: `c.sube_id` artık 6. İçteki sorgu bu sefer Çankaya kuryelerinin ortalamasını alır: 51500.
--- calisan c (kuryeler)
SELECT 'c' || calisan_id AS "_k", CASE WHEN calisan_id IN (111, 112) THEN 'tut' WHEN calisan_id IN (113, 115) THEN 'sil' WHEN calisan_id = 117 THEN 'isik' END AS "_t", ad, sube_id, maas FROM calisan WHERE gorev = 'Kurye' ORDER BY calisan_id
--- İçteki, şube 6 için
SELECT 'x' || calisan_id AS "_k", 'g3' AS "_t", ad, maas FROM calisan WHERE gorev = 'Kurye' AND sube_id = 6 ORDER BY calisan_id
=== Bütün satırlar bitti
koli: 0
isik: AND    c.maas >
Volkan, Yusuf ve Tuncay şubelerinin tek kuryesi. Ortalama kendi maaşlarına eşit çıktığı için `>` tutmadı.
--- calisan c (kuryeler)
SELECT 'c' || c.calisan_id AS "_k", CASE WHEN c.maas > (SELECT AVG(x.maas) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) THEN 'tut' ELSE 'sil' END AS "_t", c.ad, c.sube_id, c.maas, (SELECT ROUND(AVG(x.maas)) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) AS "içteki" FROM calisan c WHERE c.gorev = 'Kurye' ORDER BY c.calisan_id
=== Sonuç
koli: 0
isik: SELECT c.ad, c.sube_id, c.maas
Dört kurye kaldı.
--- Sonuç
SELECT 'c' || c.calisan_id AS "_k", c.ad, c.sube_id, c.maas FROM calisan c WHERE c.gorev = 'Kurye' AND c.maas > (SELECT AVG(x.maas) FROM calisan x WHERE x.gorev = 'Kurye' AND x.sube_id = c.sube_id) ORDER BY c.calisan_id
```

> [!bilgi] Gerçekte her satır için mi çalışır?
> Sonucu anlamak için böyle düşün, hep doğru çıkar. Oracle ise arka planda aynı değer için ikinci kere hesaplamaz, çoğu zaman da sorguyu bir `JOIN`'e çevirir. Hızı [[46|çalışma planı bölümünde]] konuşacağız.

Bağlı alt sorguyu okurken yöntem: dıştakinden **bir satır seç**, içeride `c.` ile başlayan yerlere o satırın değerini yaz, sonra içtekini çalıştır. DBeaver'da `c.sube_id` yerine elle 4 yazıp deneyebilirsin.

## EXISTS: var mı, yok mu?

Bazen içteki sorgunun **ne** döndürdüğü değil, **bir şey döndürüp döndürmediği** önemlidir. `EXISTS` tam bunu sorar: en az bir satır varsa doğru, yoksa yanlış.

```sahne En az bir şikâyeti olan müşteriler
SELECT m.ad
FROM   musteri m
WHERE  EXISTS (SELECT 1
               FROM   gonderi g
               JOIN   sikayet s ON s.gonderi_id = g.gonderi_id
               WHERE  g.gonderen_id = m.musteri_id)
=== Defne Kitabevi için sorulur
koli: 1
isik: WHERE  g.gonderen_id = m.musteri_id
`m.musteri_id` yerine 1 konur. İçteki bir satır buldu, bu yeter. `EXISTS` doğru, Defne sonuca girer.
--- musteri m (ilk 8)
SELECT 'm' || musteri_id AS "_k", CASE musteri_id WHEN 1 THEN 'isik' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id <= 8 ORDER BY musteri_id
--- İçteki, müşteri 1 için
SELECT 'g1' AS "_t", g.gonderi_id, s.konu FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 1
=== Mavi Fincan için sorulur
koli: 1
isik: WHERE  g.gonderen_id = m.musteri_id
Bu sefer 2 konur. İçteki hiç satır bulamadı. `EXISTS` yanlış, Mavi Fincan elenir.
--- musteri m (ilk 8)
SELECT 'm' || musteri_id AS "_k", CASE musteri_id WHEN 1 THEN 'tut' WHEN 2 THEN 'isik' END AS "_t", musteri_id, ad FROM musteri WHERE musteri_id <= 8 ORDER BY musteri_id
--- İçteki, müşteri 2 için
SELECT 'g1' AS "_t", g.gonderi_id, s.konu FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = 2
=== Her müşteri için aynısı
koli: 0
isik: WHERE  EXISTS
18 müşterinin hepsine aynı soru sorulur. Müşterinin beş şikâyeti olsa bile sonuçta bir kere görünür, çünkü `EXISTS` satır eklemez, sadece evet ya da hayır der.
--- musteri m (ilk 8)
SELECT 'm' || m.musteri_id AS "_k", CASE WHEN EXISTS (SELECT 1 FROM gonderi g JOIN sikayet s ON s.gonderi_id = g.gonderi_id WHERE g.gonderen_id = m.musteri_id) THEN 'tut' ELSE 'sil' END AS "_t", m.musteri_id, m.ad FROM musteri m WHERE m.musteri_id <= 8 ORDER BY m.musteri_id
```

İçteki `SELECT 1` seni şaşırtmasın. `EXISTS` sütunlara bakmaz; `SELECT 1`, `SELECT *` ya da `SELECT NULL` aynı sonucu verir.

## NOT EXISTS ve NOT IN: boş değer tuzağı

"Hiç kargo taşımamış kuryeler" sorusunu iki türlü yazabilirsin. Biri doğru cevap verir, diğeri hiçbir şey vermez.

```sql ad="NOT EXISTS: doğru sonuç"
SELECT c.ad, c.soyad
FROM   calisan c
WHERE  c.gorev = 'Kurye'
AND    NOT EXISTS (SELECT 1
                   FROM   gonderi g
                   WHERE  g.kurye_id = c.calisan_id);
```

```sql ad="NOT IN: hiç satır gelmedi"
SELECT ad, soyad
FROM   calisan
WHERE  gorev = 'Kurye'
AND    calisan_id NOT IN (SELECT kurye_id FROM gonderi);
```

`gonderi` tablosunda kuryesi henüz atanmamış kargolar var, yani listede `NULL` da geçiyor. `NOT IN` her eleman için "farklı mı?" diye sorar. `113 <> NULL` sorusunun cevabı "bilinmiyor"dur, o yüzden hiçbir kurye geçemez. Hata da çıkmaz, sadece boş sonuç görürsün.

> [!dikkat] NOT IN yazarken
> İçteki sütun boş olabiliyorsa `NOT IN` kullanma. Ya `NOT EXISTS` yaz ya da içeriye `WHERE kurye_id IS NOT NULL` ekle. `IN` (olumlu hali) bu tuzağa düşmez.

```tahmin
`NOT IN` listesine boşları elersek kaç kurye gelir?
~~~
calisan_id NOT IN (SELECT kurye_id FROM gonderi
                   WHERE  kurye_id IS NOT NULL)
~~~
- 0
* 2
- 10
kanit: SELECT COUNT(*) FROM calisan WHERE gorev = 'Kurye' AND calisan_id NOT IN (SELECT kurye_id FROM gonderi WHERE kurye_id IS NOT NULL)
> Kaan ve Sibel. `NOT EXISTS` ile aynı sonuç.
```

## SELECT satırında bağlı alt sorgu

İş yerindeki sorgularda çok sık görürsün: her satırın yanına başka bir tablodan tek bir bilgi getirmek.

```sql satir=6
SELECT g.gonderi_id, g.durum,
       (SELECT MAX(h.zaman)
        FROM   hareket h
        WHERE  h.gonderi_id = g.gonderi_id) AS son_hareket,
       (SELECT SUM(o.tutar)
        FROM   odeme o
        WHERE  o.gonderi_id = g.gonderi_id) AS odenen
FROM   gonderi g
WHERE  g.gonderi_id >= 1050
ORDER  BY g.gonderi_id;
```

Buradaki iki alt sorgu `LEFT JOIN` gibi davranır: bir şey bulamazsa `NULL` verir, satırı atmaz. Birden çok değer dönerse `ORA-01427` alırsın; `MAX`, `SUM` gibi bir hesap bunu önler.

## En son kaydı bulmak

"Her kargonun **son** hareketi" klasik bir sorudur. Bağlı alt sorguyla: o kargonun en büyük zamanına eşit olan hareketi al.

```sql satir=6
SELECT h.gonderi_id, h.islem, h.zaman
FROM   hareket h
WHERE  h.zaman = (SELECT MAX(x.zaman)
                  FROM   hareket x
                  WHERE  x.gonderi_id = h.gonderi_id)
ORDER  BY h.gonderi_id DESC;
```

Aynı soruyu [[17|pencere fonksiyonlarıyla]] tabloyu tek sefer okuyarak çözeceğiz. Ama bu yazılışı iş yerinde bolca göreceksin.

## Hangisini seçmeli?

| İhtiyacın | Yaz |
|---|---|
| Karşı tabloda var mı? | `EXISTS` ya da `IN` |
| Karşı tabloda yok mu? | `NOT EXISTS` |
| Karşı tablodan sütun da lazım | `JOIN` ya da `LEFT JOIN` |
| Satırın yanına tek bir sayı | `SELECT` satırında alt sorgu ya da `LEFT JOIN` + `GROUP BY` |

```alistirma 13.1 Kendi türünün ortalamasını geçenler
Ücreti, **aynı hizmetteki** kargoların ücret ortalamasından yüksek olan kargoların `gonderi_id`, `hizmet`, `ucret` değerlerini getir.
ipucu: İçteki sorgu `WHERE x.hizmet = g.hizmet` ile dışa bağlansın.
cozum:
SELECT g.gonderi_id, g.hizmet, g.ucret
FROM   gonderi g
WHERE  g.ucret > (SELECT AVG(x.ucret)
                  FROM   gonderi x
                  WHERE  x.hizmet = g.hizmet);
yanlis: Bütün kargoların ortalamasıyla karşılaştırmışsın. İç sorguyu dıştaki satıra bağla: x.hizmet = g.hizmet. Takma ad koymadan hizmet = hizmet yazarsan iki taraf da içteki tabloyu gösterir ve koşul hep doğru olur.
SELECT g.gonderi_id, g.hizmet, g.ucret FROM gonderi g WHERE g.ucret > (SELECT AVG(x.ucret) FROM gonderi x)
```

```alistirma 13.2 Aynı gün hizmeti almış müşteriler
En az bir kere `AYNI_GUN` hizmetiyle kargo göndermiş müşterilerin `ad` ve `tip` değerlerini `EXISTS` kullanarak getir.
sart: EXISTS => Bu soruyu EXISTS ile çözmen isteniyor.
ipucu: `WHERE g.gonderen_id = m.musteri_id AND g.hizmet = 'AYNI_GUN'`
cozum:
SELECT m.ad, m.tip
FROM   musteri m
WHERE  EXISTS (SELECT 1
               FROM   gonderi g
               WHERE  g.gonderen_id = m.musteri_id
               AND    g.hizmet = 'AYNI_GUN');
yanlis: Bütün müşteriler gelmiş. İçteki sorguyu dıştaki müşteriye bağlamayı unutmuşsun: g.gonderen_id = m.musteri_id.
SELECT m.ad, m.tip FROM musteri m WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.hizmet = 'AYNI_GUN')
```

```alistirma 13.3 Sorunsuz şubeler
Çıkış yaptığı kargolardan **hiçbirine** şikâyet gelmemiş şubelerin adını getir. Hiç kargo çıkarmamış şubeler de sayılsın.
ipucu: `NOT EXISTS` içinde `gonderi` ile `sikayet` tablolarını birleştir, `g.cikis_sube_id = s.sube_id` ile dışa bağla.
cozum:
SELECT s.ad
FROM   sube s
WHERE  NOT EXISTS (SELECT 1
                   FROM   gonderi g
                   JOIN   sikayet k ON k.gonderi_id = g.gonderi_id
                   WHERE  g.cikis_sube_id = s.sube_id);
yanlis: Şikâyeti olan şubeler de gelmiş. "En az bir şikâyetsiz kargosu var" ile "hiç şikâyeti yok" aynı şey değil.
SELECT s.ad FROM sube s WHERE EXISTS (SELECT 1 FROM gonderi g WHERE g.cikis_sube_id = s.sube_id AND g.gonderi_id NOT IN (SELECT gonderi_id FROM sikayet))
```

```alistirma 13.4 Eksik ödemeler
Ödenen toplamı ücretinden az olan kargoların `gonderi_id`, `ucret` ve `odenen` değerlerini getir. Hiç ödemesi olmayanlar da listeye girsin ve `odenen` 0 görünsün.
ipucu: `NVL((SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), 0)` hem `SELECT` hem `WHERE` içinde gerekir.
cozum:
SELECT g.gonderi_id, g.ucret,
       NVL((SELECT SUM(o.tutar)
            FROM   odeme o
            WHERE  o.gonderi_id = g.gonderi_id), 0) AS odenen
FROM   gonderi g
WHERE  g.ucret > NVL((SELECT SUM(o.tutar)
                      FROM   odeme o
                      WHERE  o.gonderi_id = g.gonderi_id), 0);
yanlis: Hiç ödemesi olmayanlar eksik. SUM boş dönünce karşılaştırma tutmaz, WHERE içindekini de NVL ile sar.
SELECT g.gonderi_id, g.ucret, NVL((SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id), 0) FROM gonderi g WHERE g.ucret > (SELECT SUM(o.tutar) FROM odeme o WHERE o.gonderi_id = g.gonderi_id)
```

```alistirma 13.5 Kurye başına son teslimat
Her kuryenin en son teslim ettiği kargoyu getir: `kurye_id`, `gonderi_id`, `teslim_tarihi`.
ipucu: Teslim tarihi, aynı kuryenin en büyük teslim tarihine eşit olan satır. `MAX` boş tarihleri zaten atlar.
cozum:
SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi
FROM   gonderi g
WHERE  g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi)
                          FROM   gonderi x
                          WHERE  x.kurye_id = g.kurye_id);
yanlis: Tek satır geldi. İçteki sorguyu kuryeye bağlamadığın için bütün tablonun son teslimatını bulmuş.
SELECT g.kurye_id, g.gonderi_id, g.teslim_tarihi FROM gonderi g WHERE g.teslim_tarihi = (SELECT MAX(x.teslim_tarihi) FROM gonderi x)
```
