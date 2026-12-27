---
no: 71
ad: Kalabalık veri: 23 tabloda yolunu bulmak
kisim: 3
ozet: Hayali bir belediyenin personel kayıtları. Tablo haritası, kod tabloları, iki tür geçmiş kaydı ve satırları çoğaltmadan çok tablo birleştirmek.
---
Leylek Kargo'da sekiz tablo vardı, hepsini aklında tutabiliyordun. Gerçek bir sistemde tek ekran için otuz tabloya gidilir. Zor olan SQL'in kendisi değil, **hangi tabloya, hangi yoldan** gidileceğini bulmaktır.

Bunu çalışmak için ikinci bir örnek veri var: hayali **Martı Belediyesi**'nin personel kayıtları. 23 tablo, 48 kişi, 26 birim. Bugün yine 26 Mart 2026. Bütün tabloların adı `ik_` ile başlar (insan kaynakları), DBeaver'da yan yana dururlar. Kişiler, birimler ve okullar uydurmadır.

> [!dikkat] Tablolar sende yok mu?
> `ORA-00942` alıyorsan elindeki kurulum bu bölümden eski. [[0|Kurulum]] bölümündeki "Yeni sürüme geçmek" adımları bu tabloları da yükler, çözdüklerin silinmez.

## Harita

23 tabloyu ezberleme. Üç soruya ayır, her sorunun küçük bir haritası var. Ortada hep `ik_personel` duruyor. Renksiz kutular **kod tablosu**: bir numaranın ne demek olduğunu söylerler, başka işleri yoktur.

```cizim 1. Kişi nerede, ne iş yapıyor?
boyut: 900 400
kutu: p 20 170 190 k1 | ik_personel | personel_id, sicil_no | ad, soyad | giris, ayrilis
kutu: a 310 30 230 k2 | ik_atama | personel_id | birim_id, unvan_id | atama_tur_id | baslama, bitis
kutu: g 310 240 230 k2 | ik_gorevlendirme | personel_id | birim_id, unvan_id | vekalet | baslama, bitis
kutu: t 20 20 190 bos | ik_atama_tur | atama_tur_id, ad
kutu: u 660 20 210 bos | ik_unvan | unvan_id, ad | yonetici, ek_puan
kutu: b 660 150 210 k1 | ik_birim | birim_id, ad | ust_birim_id | acilis, kapanis
kutu: n 660 300 210 k2 | ik_birim_ad | birim_id, ad | baslama, bitis
ok: a p
ok: g p
ok: a t
ok: a u
ok: a b
ok: g u
ok: g b
ok: n b
```

```cizim 2. Kişinin derecesi, okulu, memleketi
boyut: 900 350
kutu: p 20 130 190 k1 | ik_personel | personel_id | dogum_il_id | dogum_tarihi
kutu: t 310 20 230 k2 | ik_terfi | personel_id | tarih, derece
kutu: o 310 200 230 k3 | ik_ogrenim | personel_id | okul_id, duzey_id | bolum, mezuniyet_yili
kutu: d 660 10 210 bos | ik_derece | derece, puan | bekleme_yil
kutu: z 660 105 210 bos | ik_duzey | duzey_id, ad
kutu: k 660 180 210 bos | ik_okul | okul_id, ad | il_id
kutu: i 660 285 210 bos | ik_il | il_id, ad
kutu: s 20 20 190 k2 | ik_katsayi | baslama, katsayi
ok: t p
ok: o p
ok: t d
ok: o z
ok: o k
ok: k i
yazi: 20 300 | dogum_il_id de ik_il tablosuna gider.
yazi: 20 320 | ik_katsayi kimseye bağlı değil, tarihle bulunur.
```

```cizim 3. Başına neler geldi?
boyut: 900 470
kutu: p 20 190 190 k1 | ik_personel | personel_id
kutu: i 310 15 230 k3 | ik_izin | personel_id, izin_tur_id | baslama, bitis | onaylayan_id
kutu: e 310 130 230 k3 | ik_egitim_kaydi | personel_id, egitim_id | tarih, puan
kutu: o 310 225 230 k3 | ik_odul | personel_id, odul_tur_id | tarih
kutu: c 310 320 230 k3 | ik_ceza | personel_id, ceza_tur_id | tarih, silinme
kutu: d 20 370 190 k3 | ik_degerlendirme | personel_id, yil | puan | degerlendiren_id
kutu: it 660 30 210 bos | ik_izin_tur | izin_tur_id, ad | ucretli
kutu: et 660 125 210 bos | ik_egitim | egitim_id, ad, saat | zorunlu, gecerlilik_yil
kutu: ot 660 235 210 bos | ik_odul_tur | odul_tur_id, ad
kutu: ct 660 320 210 bos | ik_ceza_tur | ceza_tur_id, ad | silinme_yil
ok: i p
ok: e p
ok: o p
ok: c p
ok: d p
ok: i it
ok: e et
ok: o ot
ok: c ct
```

`onaylayan_id` ve `degerlendiren_id` de `ik_personel`'e gider: izni onaylayan ve puanı veren de bir çalışan.

## Haritayı kendin çıkar

İş yerinde böyle bir çizim genellikle yoktur ama bağlar veritabanında yazılıdır. [[30|Veri sözlüğüne]] sor:

```sql ad="Hangi sütun hangi tabloya gidiyor?" satir=12
SELECT c.table_name  AS tablo,
       s.column_name AS sutun,
       a.table_name  AS gittigi_tablo
FROM   user_constraints  c
JOIN   user_cons_columns s ON s.constraint_name = c.constraint_name
JOIN   user_constraints  a ON a.constraint_name = c.r_constraint_name
WHERE  c.constraint_type = 'R'
AND    c.table_name LIKE 'IK\_%' ESCAPE '\'
ORDER  BY tablo, sutun;
```

Kendi tabloların başka bir kullanıcıdaysa `ALL_CONSTRAINTS` ile ara ve `OWNER` koşulunu ekle. Sonuç boş gelirse yabancı anahtar tanımlanmamıştır. O zaman ipucu adlardadır: aynı sütun adı iki tabloda geçiyorsa bağ büyük olasılıkla oradadır.

Tablonun ne tuttuğunu da sor. Açıklama yazan biri çıktıysa iş kolaylaşır:

```sql ad="Bu tablolar ne işe yarıyor?" satir=8
SELECT table_name, comments
FROM   user_tab_comments
WHERE  table_name LIKE 'IK\_%' ESCAPE '\'
ORDER  BY table_name;
```

## Bir satır ne demek?

Bir tabloyu sorguya katmadan önce tek soru sor: **kişi başına kaç satırı var?** Sonucun çoğalıp çoğalmayacağını bu belirler.

```sql ad="Kişi başına en çok kaç satır?"
SELECT 'ik_atama' AS tablo, SUM(adet) AS satir, COUNT(*) AS kisi, MAX(adet) AS en_cok
FROM  (SELECT COUNT(*) AS adet FROM ik_atama GROUP BY personel_id)
UNION  ALL
SELECT 'ik_terfi', SUM(adet), COUNT(*), MAX(adet)
FROM  (SELECT COUNT(*) AS adet FROM ik_terfi GROUP BY personel_id)
UNION  ALL
SELECT 'ik_ogrenim', SUM(adet), COUNT(*), MAX(adet)
FROM  (SELECT COUNT(*) AS adet FROM ik_ogrenim GROUP BY personel_id)
UNION  ALL
SELECT 'ik_odul', SUM(adet), COUNT(*), MAX(adet)
FROM  (SELECT COUNT(*) AS adet FROM ik_odul GROUP BY personel_id)
UNION  ALL
SELECT 'ik_ceza', SUM(adet), COUNT(*), MAX(adet)
FROM  (SELECT COUNT(*) AS adet FROM ik_ceza GROUP BY personel_id);
```

48 kişi var ama `kisi` sütunu her tabloda 48 değil. Bazılarının derece kaydı, okulu ya da ödülü yok. Bu iki sayı, birazdan `JOIN` mu `LEFT JOIN` mi yazacağını söyleyecek.

## İki tür geçmiş

Personel verisinde neredeyse hiçbir şey üzerine yazılmaz, yeni satır eklenir. Geçmiş iki biçimde tutulur ve ikisi farklı okunur.

**Bitişi yazan geçmiş.** `ik_atama`, `ik_gorevlendirme` ve `ik_birim_ad` böyledir. Bitiş **son gündür, dahildir**. Boşsa kayıt sürüyor.

```sql ad="İlhan Kutlu'nun atamaları"
SELECT a.baslama, a.bitis, b.ad AS birim, u.ad AS unvan
FROM   ik_personel p
JOIN   ik_atama a ON a.personel_id = p.personel_id
JOIN   ik_birim b ON b.birim_id    = a.birim_id
JOIN   ik_unvan u ON u.unvan_id    = a.unvan_id
WHERE  p.soyad = 'Kutlu'
ORDER  BY a.baslama;
```

Belli bir gün geçerli olanı bulmak için günün araya düşmesi yeter: `baslama <= gün AND (bitis >= gün OR bitis IS NULL)`.

**Bitişi yazmayan geçmiş.** `ik_terfi` ve `ik_katsayi` böyledir. Satır, kendinden sonraki satıra kadar geçerlidir:

```sql ad="İlhan Kutlu'nun dereceleri"
SELECT t.tarih, t.derece, d.puan
FROM   ik_personel p
JOIN   ik_terfi  t ON t.personel_id = p.personel_id
JOIN   ik_derece d ON d.derece      = t.derece
WHERE  p.soyad = 'Kutlu'
ORDER  BY t.tarih;
```

Burada [[70|o tarihte geçerli kayıt]] kalıbı gerekir: o güne kadarki **en son** satır. [[19|KEEP]] ile tek satırda yazılır:

```sql ad="1 Ocak 2015'te derecesi neydi?"
SELECT MAX(t.derece) KEEP (DENSE_RANK LAST ORDER BY t.tarih) AS derece
FROM   ik_terfi t
JOIN   ik_personel p ON p.personel_id = t.personel_id
WHERE  p.soyad = 'Kutlu'
AND    t.tarih <= DATE '2015-01-01';
```

> [!is] En küçük derece, bugünkü derece değildir
> 9 giriş, 1 en yüksek derece olduğu için bugünkü dereceyi `MIN(derece)` ile bulan sorgular göreceksin. Çoğu kişide doğru çıkar. Derecesi sonradan düzeltilip geri alınan kişide yanlış çıkar, kimse de fark etmez. Son kaydı **tarih** belirler.

## Omurgadan başla, tek tek ekle

Çok tablolu sorgu tek seferde yazılmaz. Önce **omurgayı** seç: sonuçta her satır neyi temsil edecek? "Bugün çalışan her kişi" ise omurga `ik_personel`'dir. Sonra her seferinde bir tablo ekle ve satır sayısına bak.

```sahne Bugünün kadrosu, tablo tablo
SELECT p.sicil_no, p.soyad, b.ad AS birim, u.ad AS unvan,
       ust.ad AS ust_birim
FROM   ik_personel p
JOIN   ik_atama a        ON a.personel_id = p.personel_id
                        AND a.baslama <= DATE '2026-03-26'
                        AND (a.bitis >= DATE '2026-03-26'
                             OR a.bitis IS NULL)
JOIN   ik_birim b        ON b.birim_id   = a.birim_id
JOIN   ik_unvan u        ON u.unvan_id   = a.unvan_id
LEFT   JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id
WHERE  p.personel_id IN (501, 504, 509, 539)
ORDER  BY p.personel_id
=== Omurga
isik: FROM   ik_personel p
Dört kişiyle deneyelim. Az satırla çalış ki her adımda ne olduğunu gözünle gör.
--- ik_personel p
SELECT 'p' || personel_id AS "_k", personel_id, sicil_no, ad, soyad, ayrilis FROM ik_personel WHERE personel_id IN (501, 504, 509, 539) ORDER BY personel_id
=== Geçmişi olduğu gibi bağlarsan
isik: ON a.personel_id = p.personel_id
Sadece `personel_id` ile bağlasaydık her kişi, geçmişindeki atama kadar satır olurdu. Dört kişi on iki satıra çıkar.
--- ik_atama a
SELECT 'a' || atama_id AS "_k", CASE personel_id WHEN 501 THEN 'g1' WHEN 504 THEN 'g2' WHEN 509 THEN 'g3' ELSE 'g4' END AS "_t", personel_id, birim_id, unvan_id, baslama, bitis FROM ik_atama WHERE personel_id IN (501, 504, 509, 539) ORDER BY personel_id, baslama
=== Bugün geçerli olan
isik: AND a.baslama <= DATE '2026-03-26' || AND (a.bitis >= DATE '2026-03-26' || OR a.bitis IS NULL)
Tarih koşulu geçmişi tek satıra indirir. 509 kayboldu: emekli olmuş, bugün geçerli ataması yok. Kaybolması doğru, çünkü bugünün kadrosunu istiyoruz.
--- ik_atama a
SELECT 'a' || atama_id AS "_k", CASE WHEN bitis < DATE '2026-03-26' THEN 'sil' ELSE 'tut' END AS "_t", personel_id, birim_id, unvan_id, baslama, bitis FROM ik_atama WHERE personel_id IN (501, 504, 509, 539) ORDER BY personel_id, baslama
=== Kod tabloları
isik: JOIN   ik_birim b        ON b.birim_id   = a.birim_id || JOIN   ik_unvan u        ON u.unvan_id   = a.unvan_id
Her numaranın kod tablosunda tek karşılığı var, satır sayısı değişmez. Kişi yine üç.
--- Ad ve unvan geldi
SELECT 'p' || p.personel_id AS "_k", p.sicil_no, p.soyad, b.ad AS birim, u.ad AS unvan, b.ust_birim_id FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.bitis IS NULL JOIN ik_birim b ON b.birim_id = a.birim_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id WHERE p.personel_id IN (501, 504, 509, 539) ORDER BY p.personel_id
=== Aynı tablo ikinci kez
isik: LEFT   JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id
Üst birimin adı da `ik_birim`'de. İkinci kez, **başka bir takma adla** gelir. En tepedeki birimin üstü olmadığı için `LEFT JOIN`.
--- Sonuç
sonuc
```

Bütün veriyle aynı şeyi sayarak yap. Sayı beklemediğin yerde değişirse hata, en son eklediğin satırdadır:

```sql ad="Her JOIN'den sonra say"
SELECT (SELECT COUNT(*) FROM ik_personel p
        WHERE  p.ayrilis IS NULL) AS calisan,
       (SELECT COUNT(*) FROM ik_personel p
        JOIN   ik_atama a ON a.personel_id = p.personel_id) AS tum_atamalar,
       (SELECT COUNT(*) FROM ik_personel p
        JOIN   ik_atama a ON a.personel_id = p.personel_id
        WHERE  a.baslama <= DATE '2026-03-26'
        AND    (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL)) AS bugunku_atama
FROM   dual;
```

## JOIN mi, LEFT JOIN mi?

Kod tablosu masum görünür ama satır yutabilir. Yurt dışında doğan iki kişinin `dogum_il_id`'si boş:

```tahmin
Bugün 44 kişi çalışıyor. Doğum ilini eklemek için `JOIN ik_il` yazıldı. Kaç satır gelir?
~~~
SELECT p.sicil_no, i.ad
FROM   ik_personel p
JOIN   ik_il i ON i.il_id = p.dogum_il_id
WHERE  p.ayrilis IS NULL
~~~
- 44
* 42
- 46
kanit: SELECT COUNT(*) FROM ik_personel p JOIN ik_il i ON i.il_id = p.dogum_il_id WHERE p.ayrilis IS NULL
> Boş numara hiçbir ille eşleşmez, o iki kişi listeden düşer. Hata yok, uyarı yok. Bağlandığın sütun **boş olabiliyorsa** ya da karşı tabloda **kaydı olmayan** varsa `LEFT JOIN` yaz.
```

> [!dikkat] LEFT JOIN zinciri
> `LEFT JOIN` ile gelen tablodan sonrası da `LEFT JOIN` olmalı. `LEFT JOIN ik_ogrenim o ... JOIN ik_okul k ON k.okul_id = o.okul_id` yazarsan okulu olmayan kişi ikinci satırda yine düşer. Aynı şey `WHERE o.duzey_id = 3` gibi bir koşulla da olur: bu koşulun yeri `ON`.

## İki geçmiş yan yana gelince

En sık ve en sinsi hata budur. İlhan Kutlu'nun 4 ödülü, 6 eğitim kaydı var. İkisini de aynı sorguya bağlarsan her ödül her eğitimle eşleşir: 24 satır. Sonra da `COUNT` alınır:

```sql ad="Yanlış ve doğru sayı"
SELECT p.soyad,
       COUNT(o.odul_id)            AS yanlis_odul,
       COUNT(e.kayit_id)           AS yanlis_egitim,
       COUNT(DISTINCT o.odul_id)   AS odul,
       COUNT(DISTINCT e.kayit_id)  AS egitim
FROM   ik_personel p
LEFT   JOIN ik_odul o         ON o.personel_id = p.personel_id
LEFT   JOIN ik_egitim_kaydi e ON e.personel_id = p.personel_id
WHERE  p.personel_id IN (504, 505, 506)
GROUP  BY p.personel_id, p.soyad
ORDER  BY p.personel_id;
```

`COUNT(DISTINCT ...)` sayıyı kurtarır ama toplamı ve ortalamayı kurtarmaz. Güvenli yol, her geçmişi bağlamadan **önce** kişi başına tek satıra indirmek:

```sql ad="Önce indir, sonra bağla" satir=6
SELECT p.soyad, NVL(o.adet, 0) AS odul, NVL(e.saat, 0) AS egitim_saati
FROM   ik_personel p
LEFT   JOIN (SELECT personel_id, COUNT(*) AS adet
             FROM   ik_odul
             GROUP  BY personel_id) o ON o.personel_id = p.personel_id
LEFT   JOIN (SELECT k.personel_id, SUM(g.saat) AS saat
             FROM   ik_egitim_kaydi k
             JOIN   ik_egitim g ON g.egitim_id = k.egitim_id
             GROUP  BY k.personel_id) e ON e.personel_id = p.personel_id
ORDER  BY p.personel_id;
```

Dört adımı bir yere yaz, [[72|sonraki bölümde]] hep bunlarla gideceğiz:

1. **Satır ne?** Omurgayı seç, satır sayısını bil.
2. **Yol nerede?** Her sütun için hangi tabloya, hangi numarayla gidileceğini haritadan bul.
3. **Kişi başına kaç satır?** Birden çoksa ya tarihle ya gruplayarak bire indir.
4. **Say.** Her eklemeden sonra satır sayısı aynı kalıyor mu?

> [!bilgi] Alıştırmalarda bugün
> Hepsinde bugün `DATE '2026-03-26'`. `SYSDATE` yazma, sonuç senin çalıştırdığın güne göre değişir. "Çalışan" denince o gün **geçerli ataması olan** kişi anlaşılır.

```alistirma 71.1 Kadro listesi
Bugün çalışan herkes için `sicil_no`, `soyad`, `unvan`, `birim` ve `ust_birim` (birimin bağlı olduğu birimin adı). Üst birimi olmayan birimde çalışan varsa `ust_birim` boş kalsın.
ipucu: Beş kaynak: `ik_personel`, `ik_atama`, `ik_unvan` ve iki kere `ik_birim`.
ipucu: Atamada iki koşul da gerekir: `baslama <= DATE '2026-03-26'` ve `(bitis >= DATE '2026-03-26' OR bitis IS NULL)`. İkinci `ik_birim`'e `ust` gibi ayrı bir takma ad ver.
cozum:
SELECT p.sicil_no, p.soyad, u.ad AS unvan, b.ad AS birim, ust.ad AS ust_birim
FROM   ik_personel p
JOIN   ik_atama a        ON a.personel_id = p.personel_id
JOIN   ik_unvan u        ON u.unvan_id    = a.unvan_id
JOIN   ik_birim b        ON b.birim_id    = a.birim_id
LEFT   JOIN ik_birim ust ON ust.birim_id  = b.ust_birim_id
WHERE  a.baslama <= DATE '2026-03-26'
AND    (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL);
aciklama: `bitis IS NULL` tek başına bugünkü veride tutar. Ama nisanda başlayacak bir atama bugünden girilmişse iki satır gelir, ya da bugün hâlâ geçerli olan kayıt kaçar. Ay sonunda bu mutlaka olur.
ek:
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=211 baslama=DATE '2020-06-01' bitis=DATE '2026-04-05'
ik_atama personel_id=951 birim_id=212 baslama=DATE '2026-04-06'
ik_personel personel_id=952
ik_atama personel_id=952 birim_id=1 baslama=DATE '2021-06-01'
ik_personel personel_id=953 ayrilis=DATE '2026-03-26'
ik_atama personel_id=953 baslama=DATE '2021-06-01' bitis=DATE '2026-03-26'
ik_personel personel_id=954
ik_atama personel_id=954 baslama=DATE '2026-03-26'
yanlis: Geçmişteki atamalar da gelmiş, bazı kişiler birkaç satır. Bugün geçerli olanı tarihle seç.
SELECT p.sicil_no, p.soyad, u.ad AS unvan, b.ad AS birim, ust.ad AS ust_birim FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim b ON b.birim_id = a.birim_id LEFT JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id
yanlis: Yalnızca bitişi boş olanlara bakılmış. Bitişi ileri bir tarih olan atama bugün hâlâ geçerlidir, başlangıcı ileri olan ise henüz geçerli değildir.
SELECT p.sicil_no, p.soyad, u.ad AS unvan, b.ad AS birim, ust.ad AS ust_birim FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim b ON b.birim_id = a.birim_id LEFT JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id WHERE a.bitis IS NULL
yanlis: Bitiş son gündür ve dahildir. `bitis > DATE '2026-03-26'` bugün son günü olan kişiyi atıyor, `>=` yaz.
SELECT p.sicil_no, p.soyad, u.ad AS unvan, b.ad AS birim, ust.ad AS ust_birim FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim b ON b.birim_id = a.birim_id LEFT JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id WHERE a.baslama <= DATE '2026-03-26' AND (a.bitis > DATE '2026-03-26' OR a.bitis IS NULL)
yanlis: Üst birimi olmayan birimdeki kişi düştü. İkinci `ik_birim` için `LEFT JOIN` gerekir.
SELECT p.sicil_no, p.soyad, u.ad AS unvan, b.ad AS birim, ust.ad AS ust_birim FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id JOIN ik_unvan u ON u.unvan_id = a.unvan_id JOIN ik_birim b ON b.birim_id = a.birim_id JOIN ik_birim ust ON ust.birim_id = b.ust_birim_id WHERE a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL)
```

```alistirma 71.2 Kimseyi kaybetmeden
`ik_personel`'deki **herkes** için (ayrılanlar dahil) `sicil_no`, `dogum_ili`, `duzey`, `okul` ve `okul_ili`. Okul bilgisi, kişinin **en yüksek düzeydeki** öğreniminden gelsin. Aynı düzeyde iki okul varsa mezuniyeti yeni olan alınsın. Bilinmeyen her şey boş kalsın.
ipucu: `ik_il` iki kere gelecek: biri kişinin doğduğu il, biri okulun ili. İkisi de boş olabilir.
ipucu: Önce kişi başına tek öğrenim seç: `ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY duzey_id DESC, mezuniyet_yili DESC)`. Sonra 1 numaralı olanı `LEFT JOIN` ile bağla, `sira = 1` koşulunu `ON`'a yaz.
cozum:
SELECT p.sicil_no, di.ad AS dogum_ili, d.ad AS duzey, k.ad AS okul, oi.ad AS okul_ili
FROM   ik_personel p
LEFT   JOIN ik_il di ON di.il_id = p.dogum_il_id
LEFT   JOIN (SELECT personel_id, okul_id, duzey_id,
                    ROW_NUMBER() OVER (PARTITION BY personel_id
                                       ORDER BY duzey_id DESC, mezuniyet_yili DESC) AS sira
             FROM   ik_ogrenim) o ON o.personel_id = p.personel_id AND o.sira = 1
LEFT   JOIN ik_duzey d ON d.duzey_id = o.duzey_id
LEFT   JOIN ik_okul  k ON k.okul_id  = o.okul_id
LEFT   JOIN ik_il   oi ON oi.il_id   = k.il_id;
aciklama: Altı tablo, beş `LEFT JOIN`, 48 satır. Zincirin tek halkası `JOIN` kalsaydı sonuç sessizce kısalacaktı.
ek:
ik_personel personel_id=951 dogum_il_id=6
ik_ogrenim personel_id=951 okul_id=6 duzey_id=3 mezuniyet_yili=2010
ik_ogrenim personel_id=951 okul_id=8 duzey_id=3 mezuniyet_yili=2014
ik_ogrenim personel_id=951 okul_id=5 duzey_id=2 mezuniyet_yili=2018
yanlis: Okulu, doğum ili ya da okulunun ili bilinmeyen kişiler kaybolmuş. Bütün zincir `LEFT JOIN` olmalı.
SELECT p.sicil_no, di.ad AS dogum_ili, d.ad AS duzey, k.ad AS okul, oi.ad AS okul_ili FROM ik_personel p JOIN ik_il di ON di.il_id = p.dogum_il_id JOIN (SELECT personel_id, okul_id, duzey_id, ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY duzey_id DESC, mezuniyet_yili DESC) AS sira FROM ik_ogrenim) o ON o.personel_id = p.personel_id AND o.sira = 1 JOIN ik_duzey d ON d.duzey_id = o.duzey_id JOIN ik_okul k ON k.okul_id = o.okul_id JOIN ik_il oi ON oi.il_id = k.il_id
yanlis: Birden çok okulu olan kişi birkaç satır gelmiş. Kişi başına en yüksek düzeydeki tek öğrenimi seç.
SELECT p.sicil_no, di.ad AS dogum_ili, d.ad AS duzey, k.ad AS okul, oi.ad AS okul_ili FROM ik_personel p LEFT JOIN ik_il di ON di.il_id = p.dogum_il_id LEFT JOIN ik_ogrenim o ON o.personel_id = p.personel_id LEFT JOIN ik_duzey d ON d.duzey_id = o.duzey_id LEFT JOIN ik_okul k ON k.okul_id = o.okul_id LEFT JOIN ik_il oi ON oi.il_id = k.il_id
yanlis: En son bitirdiği okul alınmış. İstenen en **yüksek** düzey. Yüksek lisanstan sonra ön lisans bitiren de var.
SELECT p.sicil_no, di.ad AS dogum_ili, d.ad AS duzey, k.ad AS okul, oi.ad AS okul_ili FROM ik_personel p LEFT JOIN ik_il di ON di.il_id = p.dogum_il_id LEFT JOIN (SELECT personel_id, okul_id, duzey_id, ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY mezuniyet_yili DESC) AS sira FROM ik_ogrenim) o ON o.personel_id = p.personel_id AND o.sira = 1 LEFT JOIN ik_duzey d ON d.duzey_id = o.duzey_id LEFT JOIN ik_okul k ON k.okul_id = o.okul_id LEFT JOIN ik_il oi ON oi.il_id = k.il_id
```

```alistirma 71.3 Bugünkü derece
Bugün çalışan herkes için `sicil_no`, bugünkü `derece`, o derecenin `puan`'ı ve o dereceye geçtiği `tarih`. Derece kaydı olmayan kişi de listede kalsın, üç sütunu boş gelsin.
ipucu: `ik_terfi`'de bitiş yok. Kişinin 26 Mart 2026'ya kadarki en son satırı geçerli.
ipucu: `ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY tarih DESC)` ile son satırı seç, `WHERE tarih <= DATE '2026-03-26'` koşulunu numaralamadan önce uygula.
cozum:
SELECT p.sicil_no, t.derece, d.puan, t.tarih
FROM   ik_personel p
JOIN   ik_atama a ON a.personel_id = p.personel_id
                 AND a.baslama <= DATE '2026-03-26'
                 AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL)
LEFT   JOIN (SELECT personel_id, derece, tarih,
                    ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY tarih DESC) AS sira
             FROM   ik_terfi
             WHERE  tarih <= DATE '2026-03-26') t ON t.personel_id = p.personel_id AND t.sira = 1
LEFT   JOIN ik_derece d ON d.derece = t.derece;
aciklama: Bir kişinin derecesi sonradan bir geri alınmış. `MIN(derece)` onu olduğundan yüksek gösterir.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_terfi personel_id=951 tarih=DATE '2020-06-01' derece=7
ik_terfi personel_id=951 tarih=DATE '2023-06-01' derece=6
ik_terfi personel_id=951 tarih=DATE '2026-06-01' derece=5
ik_personel personel_id=952
ik_atama personel_id=952
yanlis: En küçük derece alınmış. Derecesi düzeltilen kişide bugünkü derece o değil, en son **tarihli** satıra bak.
SELECT p.sicil_no, t.derece, d.puan, t.tarih FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) LEFT JOIN (SELECT personel_id, derece, tarih, ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY derece) AS sira FROM ik_terfi WHERE tarih <= DATE '2026-03-26') t ON t.personel_id = p.personel_id AND t.sira = 1 LEFT JOIN ik_derece d ON d.derece = t.derece
yanlis: Derece kaydı olmayan kişi kaybolmuş. İşe yeni girenin kaydı henüz yok, `LEFT JOIN` yaz.
SELECT p.sicil_no, t.derece, d.puan, t.tarih FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) JOIN (SELECT personel_id, derece, tarih, ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY tarih DESC) AS sira FROM ik_terfi WHERE tarih <= DATE '2026-03-26') t ON t.personel_id = p.personel_id AND t.sira = 1 JOIN ik_derece d ON d.derece = t.derece
yanlis: İleri tarihli bir terfi de sayılmış. Haziranda geçeceği derece bugünkü derecesi değil.
SELECT p.sicil_no, t.derece, d.puan, t.tarih FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) LEFT JOIN (SELECT personel_id, derece, tarih, ROW_NUMBER() OVER (PARTITION BY personel_id ORDER BY tarih DESC) AS sira FROM ik_terfi) t ON t.personel_id = p.personel_id AND t.sira = 1 LEFT JOIN ik_derece d ON d.derece = t.derece
dogru: `KEEP` ile de olur.
SELECT p.sicil_no, t.derece, d.puan, t.tarih FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) LEFT JOIN (SELECT personel_id, MAX(tarih) AS tarih, MAX(derece) KEEP (DENSE_RANK LAST ORDER BY tarih) AS derece FROM ik_terfi WHERE tarih <= DATE '2026-03-26' GROUP BY personel_id) t ON t.personel_id = p.personel_id LEFT JOIN ik_derece d ON d.derece = t.derece
```

```alistirma 71.4 Müdürlük mevcudu
Başkan yardımcılıklarına (2 ve 3 numaralı birimler) doğrudan bağlı her birim için `birim` ve `kisi`: o birimde **ve altındaki bütün birimlerde** bugün çalışan kişi sayısı. Kimsenin çalışmadığı birim de 0 ile gelsin.
ipucu: Önce her müdürlüğün altındaki birimleri bul. [[21|Ağaç sorgusunda]] kökü `CONNECT_BY_ROOT` verir.
ipucu: `SELECT CONNECT_BY_ROOT birim_id AS kok, birim_id FROM ik_birim START WITH ust_birim_id IN (2, 3) CONNECT BY PRIOR birim_id = ust_birim_id`. Bunu bugünkü atamalarla `LEFT JOIN` yap, kökte grupla, `COUNT(a.personel_id)` say.
cozum:
SELECT m.ad AS birim, COUNT(a.personel_id) AS kisi
FROM  (SELECT CONNECT_BY_ROOT birim_id AS kok, birim_id
       FROM   ik_birim
       START  WITH ust_birim_id IN (2, 3)
       CONNECT BY PRIOR birim_id = ust_birim_id) x
JOIN   ik_birim m ON m.birim_id = x.kok
LEFT   JOIN ik_atama a ON a.birim_id = x.birim_id
                      AND a.baslama <= DATE '2026-03-26'
                      AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL)
GROUP  BY m.birim_id, m.ad;
aciklama: Tarih koşulu `WHERE`'e taşınırsa kimsesi olmayan birim düşer. `COUNT(*)` yazılırsa da boş birim 0 yerine 1 görünür.
ek:
ik_birim birim_id=951 ad='Deneme Müdürlüğü' ust_birim_id=3
ik_birim birim_id=952 ad='Alt Şeflik' ust_birim_id=211
ik_birim birim_id=953 ad='Alt Büro' ust_birim_id=952
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=953
ik_personel personel_id=952
ik_atama personel_id=952 birim_id=20 baslama=DATE '2021-06-01' bitis=DATE '2026-03-26'
ik_atama personel_id=952 birim_id=21 baslama=DATE '2026-03-27'
ik_personel personel_id=953
ik_atama personel_id=953 birim_id=20 baslama=DATE '2026-03-26'
yanlis: Yalnızca birimin kendisinde çalışanlar sayılmış. Altındaki şefliklerin çalışanlarını da kat.
SELECT m.ad AS birim, COUNT(a.personel_id) AS kisi FROM ik_birim m LEFT JOIN ik_atama a ON a.birim_id = m.birim_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) WHERE m.ust_birim_id IN (2, 3) GROUP BY m.birim_id, m.ad
yanlis: Boş birim 0 yerine 1 görünüyor ya da satırı kayboluyor. `COUNT(*)` değil `COUNT(a.personel_id)`.
SELECT m.ad AS birim, COUNT(*) AS kisi FROM (SELECT CONNECT_BY_ROOT birim_id AS kok, birim_id FROM ik_birim START WITH ust_birim_id IN (2, 3) CONNECT BY PRIOR birim_id = ust_birim_id) x JOIN ik_birim m ON m.birim_id = x.kok LEFT JOIN ik_atama a ON a.birim_id = x.birim_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) GROUP BY m.birim_id, m.ad
yanlis: Yalnızca bir alt kata bakılmış. Şefliğin altına bir büro açılırsa oradakiler sayılmaz.
SELECT m.ad AS birim, COUNT(a.personel_id) AS kisi FROM ik_birim m JOIN ik_birim x ON x.birim_id = m.birim_id OR x.ust_birim_id = m.birim_id LEFT JOIN ik_atama a ON a.birim_id = x.birim_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) WHERE m.ust_birim_id IN (2, 3) GROUP BY m.birim_id, m.ad
```

```alistirma 71.5 Üç ayrı geçmiş, tek satır
Bugün çalışan herkes için `sicil_no`, aldığı `odul` sayısı, toplam `egitim_saati` ve değerlendirme puanlarının ortalaması `ortalama` (tam sayıya yuvarla). Ödülü ya da eğitimi olmayanda 0, hiç değerlendirilmemişte `ortalama` boş kalsın.
ipucu: Üç tabloyu birden `ik_personel`'e bağlarsan satırlar birbirini çarpar. Eğitim saati ve ortalama yanlış çıkar.
ipucu: Her biri için ayrı bir `GROUP BY personel_id` kutusu yaz, sonra üçünü de `LEFT JOIN` ile bağla. Saat `ik_egitim` tablosunda.
cozum:
SELECT p.sicil_no, NVL(o.adet, 0) AS odul, NVL(e.saat, 0) AS egitim_saati, d.ortalama
FROM   ik_personel p
JOIN   ik_atama a ON a.personel_id = p.personel_id
                 AND a.baslama <= DATE '2026-03-26'
                 AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL)
LEFT   JOIN (SELECT personel_id, COUNT(*) AS adet
             FROM   ik_odul GROUP BY personel_id) o ON o.personel_id = p.personel_id
LEFT   JOIN (SELECT k.personel_id, SUM(g.saat) AS saat
             FROM   ik_egitim_kaydi k
             JOIN   ik_egitim g ON g.egitim_id = k.egitim_id
             GROUP  BY k.personel_id) e ON e.personel_id = p.personel_id
LEFT   JOIN (SELECT personel_id, ROUND(AVG(puan)) AS ortalama
             FROM   ik_degerlendirme GROUP BY personel_id) d ON d.personel_id = p.personel_id;
aciklama: `COUNT(DISTINCT ...)` yalnızca sayımı kurtarırdı. Aynı saatte iki eğitim olabileceği için `SUM(DISTINCT saat)` toplamı bozar.
ek:
ik_personel personel_id=951
ik_atama personel_id=951
ik_odul personel_id=951
ik_odul personel_id=951 tarih=DATE '2025-03-04'
ik_egitim_kaydi personel_id=951 egitim_id=1
ik_egitim_kaydi personel_id=951 egitim_id=3 puan=NULL
ik_degerlendirme personel_id=951 yil=2024 puan=60
ik_degerlendirme personel_id=951 yil=2025 puan=90
yanlis: Satırlar birbirini çarpmış, sayılar olduğundan büyük. Her geçmişi bağlamadan önce kişi başına tek satıra indir.
SELECT p.sicil_no, COUNT(o.odul_id) AS odul, NVL(SUM(g.saat), 0) AS egitim_saati, ROUND(AVG(d.puan)) AS ortalama FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) LEFT JOIN ik_odul o ON o.personel_id = p.personel_id LEFT JOIN ik_egitim_kaydi k ON k.personel_id = p.personel_id LEFT JOIN ik_egitim g ON g.egitim_id = k.egitim_id LEFT JOIN ik_degerlendirme d ON d.personel_id = p.personel_id GROUP BY p.personel_id, p.sicil_no
yanlis: `DISTINCT` aynı saatteki iki ayrı eğitimi bir sayıyor. Toplamı önce kendi kutusunda al.
SELECT p.sicil_no, COUNT(DISTINCT o.odul_id) AS odul, NVL(SUM(DISTINCT g.saat), 0) AS egitim_saati, ROUND(AVG(DISTINCT d.puan)) AS ortalama FROM ik_personel p JOIN ik_atama a ON a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL) LEFT JOIN ik_odul o ON o.personel_id = p.personel_id LEFT JOIN ik_egitim_kaydi k ON k.personel_id = p.personel_id LEFT JOIN ik_egitim g ON g.egitim_id = k.egitim_id LEFT JOIN ik_degerlendirme d ON d.personel_id = p.personel_id GROUP BY p.personel_id, p.sicil_no
dogru: Üç kutuyu `SELECT` satırına da yazabilirsin.
SELECT p.sicil_no, (SELECT COUNT(*) FROM ik_odul o WHERE o.personel_id = p.personel_id) AS odul, NVL((SELECT SUM(g.saat) FROM ik_egitim_kaydi k JOIN ik_egitim g ON g.egitim_id = k.egitim_id WHERE k.personel_id = p.personel_id), 0) AS egitim_saati, (SELECT ROUND(AVG(d.puan)) FROM ik_degerlendirme d WHERE d.personel_id = p.personel_id) AS ortalama FROM ik_personel p WHERE EXISTS (SELECT 1 FROM ik_atama a WHERE a.personel_id = p.personel_id AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL))
```

```alistirma 71.6 Yöneticisi olmayan birimler
Bugün **açık** olan ama kadrolu yöneticisi (`ik_unvan.yonetici = 'E'` unvanıyla atanmış kişi) bulunmayan birimler: `birim` ve `vekil`. `vekil`, o birime bugün vekaleten bakan kişinin soyadı. Vekili de yoksa boş kalsın.
ipucu: "Bulunmayan" için `NOT EXISTS`. İçinde atama ile unvan birleşir, tarih koşulu da oradadır.
ipucu: Vekil `ik_gorevlendirme`'den gelir: `vekalet = 'E'` ve bugün geçerli. `LEFT JOIN` yazacağın için bu koşulların hepsi `ON`'da dursun. Kapanan birimi de ele.
cozum:
SELECT b.ad AS birim, p.soyad AS vekil
FROM   ik_birim b
LEFT   JOIN ik_gorevlendirme g ON g.birim_id = b.birim_id
                              AND g.vekalet  = 'E'
                              AND g.baslama <= DATE '2026-03-26'
                              AND (g.bitis >= DATE '2026-03-26' OR g.bitis IS NULL)
LEFT   JOIN ik_personel p ON p.personel_id = g.personel_id
WHERE  (b.kapanis IS NULL OR b.kapanis >= DATE '2026-03-26')
AND    NOT EXISTS (SELECT 1
                   FROM   ik_atama a
                   JOIN   ik_unvan u ON u.unvan_id = a.unvan_id
                   WHERE  a.birim_id = b.birim_id
                   AND    u.yonetici = 'E'
                   AND    a.baslama <= DATE '2026-03-26'
                   AND    (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL));
aciklama: Dört birim çıkar, ikisine vekil bakıyor. Koşullar `WHERE`'e yazılsaydı vekili olmayan ikisi görünmezdi, oysa asıl aranan onlar.
ek:
ik_birim birim_id=951
ik_personel personel_id=951
ik_atama personel_id=951 birim_id=951 unvan_id=3 baslama=DATE '2020-06-01' bitis=DATE '2026-03-01'
ik_gorevlendirme personel_id=501 birim_id=951 unvan_id=13 vekalet='H'
ik_birim birim_id=952
ik_gorevlendirme personel_id=501 birim_id=952 baslama=DATE '2025-01-06' bitis=DATE '2025-02-07'
ik_birim birim_id=953
ik_atama personel_id=951 birim_id=953 unvan_id=3 baslama=DATE '2026-03-27'
ik_gorevlendirme personel_id=501 birim_id=953 vekalet='E' baslama=DATE '2026-03-26'
ik_birim birim_id=954
ik_gorevlendirme personel_id=501 birim_id=954 vekalet='E' baslama=DATE '2026-04-01'
yanlis: Vekili olmayan birimler kaybolmuş. Vekalet ve tarih koşulları `WHERE`'de duruyor, `ON`'a taşı.
SELECT b.ad AS birim, p.soyad AS vekil FROM ik_birim b LEFT JOIN ik_gorevlendirme g ON g.birim_id = b.birim_id LEFT JOIN ik_personel p ON p.personel_id = g.personel_id WHERE g.vekalet = 'E' AND g.baslama <= DATE '2026-03-26' AND (g.bitis >= DATE '2026-03-26' OR g.bitis IS NULL) AND b.kapanis IS NULL AND NOT EXISTS (SELECT 1 FROM ik_atama a JOIN ik_unvan u ON u.unvan_id = a.unvan_id WHERE a.birim_id = b.birim_id AND u.yonetici = 'E' AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL))
yanlis: Yıllar önce kapanmış birim de listede. `kapanis` koşulunu ekle.
SELECT b.ad AS birim, p.soyad AS vekil FROM ik_birim b LEFT JOIN ik_gorevlendirme g ON g.birim_id = b.birim_id AND g.vekalet = 'E' AND g.baslama <= DATE '2026-03-26' AND (g.bitis >= DATE '2026-03-26' OR g.bitis IS NULL) LEFT JOIN ik_personel p ON p.personel_id = g.personel_id WHERE NOT EXISTS (SELECT 1 FROM ik_atama a JOIN ik_unvan u ON u.unvan_id = a.unvan_id WHERE a.birim_id = b.birim_id AND u.yonetici = 'E' AND a.baslama <= DATE '2026-03-26' AND (a.bitis >= DATE '2026-03-26' OR a.bitis IS NULL))
yanlis: Eskiden yöneticisi olmuş birimler listeye girmemiş. `NOT EXISTS` içindeki atamanın da **bugün** geçerli olması gerekir.
SELECT b.ad AS birim, p.soyad AS vekil FROM ik_birim b LEFT JOIN ik_gorevlendirme g ON g.birim_id = b.birim_id AND g.vekalet = 'E' AND g.baslama <= DATE '2026-03-26' AND (g.bitis >= DATE '2026-03-26' OR g.bitis IS NULL) LEFT JOIN ik_personel p ON p.personel_id = g.personel_id WHERE b.kapanis IS NULL AND NOT EXISTS (SELECT 1 FROM ik_atama a JOIN ik_unvan u ON u.unvan_id = a.unvan_id WHERE a.birim_id = b.birim_id AND u.yonetici = 'E')
```
