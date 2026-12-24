---
no: 5
ad: ORDER BY ve FETCH FIRST: sırala, ilkleri al
kisim: 1
ozet: Sıra istemezsen sıra yoktur. İlk 5, sayfa sayfa listeleme, boş değerlerin yeri ve Türkçe harf sırası.
---
Tablodaki satırların bir sırası yoktur. Sorgu bugün numara sırasıyla geliyorsa bu bir tesadüftür, yarın değişebilir. Sıra önemliyse `ORDER BY` yazarsın. `ORDER BY` en son çalışan kısımdır ve sorgunun da en sonuna yazılır.

```sahne En pahalı üç kargo
SELECT   gonderi_id, hizmet, ucret
FROM     gonderi
WHERE    durum = 'YOLDA' OR durum = 'DAGITIMDA'
ORDER BY ucret DESC, gonderi_id
FETCH    FIRST 3 ROWS ONLY
=== Satırlar seçilir
isik: FROM     gonderi || WHERE    durum = 'YOLDA' OR durum = 'DAGITIMDA'
Yolda ya da dağıtımda olan dokuz kargo.
--- Seçilenler
SELECT gonderi_id AS "_k", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY gonderi_id
=== Ücrete göre sıralanır
isik: ORDER BY ucret DESC
`DESC` büyükten küçüğe demek. Yazmazsan küçükten büyüğe (`ASC`) sıralar.
--- Ücrete göre
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN 'g' || (DENSE_RANK() OVER (ORDER BY ucret DESC)) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
=== Eşitlik ikinci sütunla bozulur
isik: gonderi_id #2
Ücreti aynı olanlar var. Aralarındaki sırayı `gonderi_id` belirler. Bunu yazmasaydın eşit olanlar her seferinde başka sırada gelebilirdi.
--- Ücrete, sonra numaraya göre
SELECT gonderi_id AS "_k", CASE WHEN COUNT(*) OVER (PARTITION BY ucret) > 1 THEN 'g' || (DENSE_RANK() OVER (ORDER BY ucret DESC)) END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
=== İlk üçü kalır
isik: FETCH    FIRST 3 ROWS ONLY
Sıralama bittikten sonra baştan üç satır alınır.
--- Sonuç
SELECT gonderi_id AS "_k", CASE WHEN ROW_NUMBER() OVER (ORDER BY ucret DESC, gonderi_id) <= 3 THEN 'tut' ELSE 'sil' END AS "_t", gonderi_id, hizmet, ucret FROM gonderi WHERE durum IN ('YOLDA', 'DAGITIMDA') ORDER BY ucret DESC, gonderi_id
```

## ORDER BY'a ne yazılır?

```sql satir=5 ad="Birkaç sütun, her birinin yönü ayrı"
SELECT hizmet, desi, ucret
FROM   gonderi
ORDER  BY hizmet, desi DESC;
```

- Sütun adı, `SELECT`'te verdiğin takma ad ya da bir hesap yazabilirsin.
- `ORDER BY 2` "ikinci sütuna göre" demektir. Kısa denemelerde rahattır, kalıcı sorguda sütun yeri değişince bozulur.
- `SELECT`'te olmayan bir sütuna göre de sıralayabilirsin.

```sql satir=4 ad="Kendi sıran: önce acil olanlar"
SELECT gonderi_id, hizmet, soz_tarihi
FROM   gonderi
WHERE  durum <> 'TESLIM'
ORDER  BY CASE hizmet WHEN 'AYNI_GUN' THEN 1 WHEN 'HIZLI' THEN 2 ELSE 3 END,
          soz_tarihi;
```

## Boş değerler nerede durur?

Oracle boşları **en büyük** sayar: küçükten büyüğe sıralarken en sonda, `DESC` derken en **başta** gelirler. "En çok prim alan kurye" listesinin tepesinde primi boş olanları görmek bu yüzdendir.

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC;
```

`NULLS LAST` ya da `NULLS FIRST` ile yerlerini sen söylersin:

```sql satir=4
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC NULLS LAST;
```

## İlk N satır

| Yazım | Anlamı |
|---|---|
| `FETCH FIRST 5 ROWS ONLY` | İlk 5 satır |
| `FETCH FIRST 5 ROWS WITH TIES` | İlk 5 ve beşinciyle eşit olanlar |
| `FETCH FIRST 10 PERCENT ROWS ONLY` | Satırların ilk yüzde 10'u |
| `OFFSET 10 ROWS FETCH NEXT 5 ROWS ONLY` | 10 satır atla, sonraki 5 |

```tahmin
Kuryelerin primleri 7200, 6500, 6100, 5800, 5200, 4300, 3900, 3600 ve ikisi boş. Bu sorgunun **ilk** satırında kim var?
~~~
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC, ad
FETCH  FIRST 3 ROWS ONLY
~~~
- Primi 7200 olan Oya
* Primi boş olan Kaan
- Primi 3600 olan Tuncay
> Boşlar `DESC` sıralamada başa gelir. İki boş kuryeden adı önce gelen Kaan birinci, Sibel ikinci, Oya ancak üçüncü olur.
```

`WITH TIES` haksızlığı önler: üçüncü ile dördüncü aynı ücretteyse ikisi de gelir. Üç satır istedik, dört geldi:

```sql
SELECT gonderi_id, ucret
FROM   gonderi
WHERE  durum = 'TESLIM'
ORDER  BY ucret DESC
FETCH  FIRST 3 ROWS WITH TIES;
```

> [!is] Eski kodda ROWNUM göreceksin
> `FETCH FIRST` 12c ile geldi. Daha eski sorgularda `ROWNUM` vardır ve sırası bir tuzaktır: `WHERE ROWNUM <= 3 ORDER BY ucret` **önce** rastgele üç satır alır, **sonra** onları sıralar. Doğrusu önce içeride sıralamaktır.

```sql ad="Yanlış: önce kesti, sonra sıraladı"
SELECT gonderi_id, ucret
FROM   gonderi
WHERE  ROWNUM <= 3
ORDER  BY ucret DESC;
```

```sql ad="Doğru: içeride sırala, dışarıda kes"
SELECT *
FROM  (SELECT gonderi_id, ucret
       FROM   gonderi
       ORDER  BY ucret DESC, gonderi_id)
WHERE  ROWNUM <= 3;
```

`ROWNUM > 3` ise hiçbir zaman satır vermez: numara, satır **geçince** verilir. İlk satır 1 numarayı alır, koşulu tutturamaz, sıradaki satır yine 1 olur.

## Türkçe harfler doğru sırada mı?

Türkçede Ç harfi C'den, İ harfi I'dan hemen sonra gelir. Oracle'ın bunu bilip bilmediği **bağlantının diline** bağlıdır. Dil Türkçe değilse Ç, İ, Ş gibi harfler listenin sonuna gider:

```sql ad="Dilden bağımsız, harf koduna göre"
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY NLSSORT(sehir, 'NLS_SORT = BINARY');
```

```sql ad="Türkçe sırayla"
SELECT DISTINCT sehir
FROM   musteri
ORDER  BY NLSSORT(sehir, 'NLS_SORT = XTURKISH');
```

`NLSSORT`'u her yere yazmak yerine bağlantının ayarını değiştirebilirsin: `ALTER SESSION SET NLS_SORT = XTURKISH`. Bilgisayarının dili Türkçeyse DBeaver bağlantıyı zaten Türkçe sırayla açar.

> [!bilgi] `TURKISH` mi, `XTURKISH` mi?
> Kendiliğinden açılan ayarın adı `TURKISH`. Sıralarken ikisi aynı sonucu verir. Fark harf çevirirken çıkar: i'yi İ yapan yalnızca `XTURKISH`, onu [[6]]. bölümde göreceksin.

Oracle 12.2'den beri kısa bir yazımı da var: `ORDER BY sehir COLLATE XTURKISH`.

```alistirma 5.1 En yeni müşteriler
En son kaydolan **beş** müşterinin `ad` ve `kayit_tarihi` değerlerini, en yeniden eskiye getir.
sirali: evet
ipucu: Önce tarihe göre yeniden eskiye sırala, sonra ilk beşini al.
ipucu: `ORDER BY kayit_tarihi DESC`, ardından `FETCH FIRST 5 ROWS ONLY`.
cozum:
SELECT ad, kayit_tarihi
FROM   musteri
ORDER  BY kayit_tarihi DESC
FETCH  FIRST 5 ROWS ONLY;
yanlis: En eskiler gelmiş. Yeniden eskiye için DESC gerekir.
SELECT ad, kayit_tarihi FROM musteri ORDER BY kayit_tarihi FETCH FIRST 5 ROWS ONLY
```

```alistirma 5.2 Prim sıralaması
Kuryeleri primi çok olandan az olana sırala. Primi boş olanlar en sonda dursun. Primi aynı ya da boş olanları ada göre diz. Sütunlar: `ad`, `prim`.
sirali: evet
ipucu: İki sıralama ölçütü var, virgülle ayrılır. Boşların yerini söyleyen `NULLS` ile başlayan iki kelimelik bir ek var.
ipucu: `ORDER BY prim DESC NULLS LAST, ad`
cozum:
SELECT ad, prim
FROM   calisan
WHERE  gorev = 'Kurye'
ORDER  BY prim DESC NULLS LAST, ad;
ek:
calisan ad='Ali' prim=5000
calisan ad='Zeki' prim=5000
yanlis: Primi boş olanlar en başta. Oracle boşu en büyük sayar, `NULLS LAST` ekle.
SELECT ad, prim FROM calisan WHERE gorev = 'Kurye' ORDER BY prim DESC, ad
```

```alistirma 5.3 İkinci sayfa
Şikâyetler sayfa sayfa, 4'er 4'er gösteriliyor. En yeni açılandan eskiye doğru sıralanınca **ikinci** sayfada görünecek şikâyetlerin `sikayet_id`, `konu`, `acilis` değerlerini getir. Aynı gün açılanlarda numarası büyük olan önce gelsin.
sirali: evet
ipucu: İki sıralama ölçütü yaz. İlk sayfadaki satırları atlamak için `OFFSET` var.
ipucu: `OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY`
cozum:
SELECT sikayet_id, konu, acilis
FROM   sikayet
ORDER  BY acilis DESC, sikayet_id DESC
OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY;
ek:
sikayet sikayet_id=9510 acilis=DATE '2026-02-08'
sikayet sikayet_id=9511 acilis=DATE '2026-02-08'
yanlis: Bu ilk sayfa. İlk 4 satırı atlaman gerekiyor.
SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id DESC FETCH FIRST 4 ROWS ONLY
yanlis: Aynı gün açılanlarda küçük numara önce gelmiş. `sikayet_id` için de `DESC` yaz.
SELECT sikayet_id, konu, acilis FROM sikayet ORDER BY acilis DESC, sikayet_id OFFSET 4 ROWS FETCH NEXT 4 ROWS ONLY
```

```alistirma 5.4 Eşitleri de al
Desisi en büyük üç kargonun `gonderi_id` ve `desi` değerlerini getir. Üçüncüyle aynı desiye sahip başka kargo varsa o da listede olsun.
ipucu: `FETCH FIRST 3 ROWS`'un sonuna eşitlikleri de getiren iki kelime yazılır.
ipucu: `ONLY` yerine `WITH TIES`.
cozum:
SELECT gonderi_id, desi
FROM   gonderi
ORDER  BY desi DESC
FETCH  FIRST 3 ROWS WITH TIES;
ek:
gonderi desi=90
gonderi desi=88
gonderi desi=85
gonderi desi=85
gonderi desi=80
yanlis: Tam üç satır gelmiş, ama üçüncüyle eşit bir kargo dışarıda kalmış.
SELECT gonderi_id, desi FROM gonderi ORDER BY desi DESC, gonderi_id FETCH FIRST 3 ROWS ONLY
```
