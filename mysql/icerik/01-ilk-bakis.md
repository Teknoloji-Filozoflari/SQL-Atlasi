---
no: 1
ad: Veritabanının içine ilk bakış
kisim: 0
ozet: Tablo, satır, sütun, anahtar ve şema ne demek? Kitap boyunca kullanacağımız kargo şirketinin haritası.
---
Veritabanı, verileri tablolarda tutan bir programdır. Excel sayfasına benzer ama üç farkı var: her sütunun türü bellidir, kurallara uymayan veri içeri alınmaz ve aynı anda yüzlerce kişi çalışabilir. Sen ona **ne istediğini** SQL diliyle söylersin, **nasıl bulacağına** o karar verir.

## Bir tablonun parçaları

```sql satir=4
SELECT *
FROM   sube;
```

- Her **satır** bir şeyi anlatır: burada bir şubeyi.
- Her **sütun** o şeyin bir özelliğidir ve tek bir türü vardır. `sube_id` sayı, `ad` metin, `acilis` tarih.
- **Birincil anahtar** satırı tek başına belirleyen sütundur. İki şubenin `sube_id` değeri aynı olamaz.
- **Yabancı anahtar** başka bir satırı işaret eder. `ust_sube_id`, şubenin bağlı olduğu merkezin `sube_id` değeridir.

> [!bilgi] NULL ne demek?
> DBeaver boş hücreleri `[NULL]` diye gösterir. "Değer yok" ya da "bilinmiyor" anlamına gelir. Sıfır ya da boş metin değildir. Genel Merkez'in üstünde kimse olmadığı için `ust_sube_id` değeri boş. NULL'a [[4|ayrı bir bölüm]] ayırdık.

## Leylek Kargo

Bütün örnekler hayali bir kargo şirketinden: Leylek Kargo. Veride "bugün" 26 Mart 2026. Sekiz tablo var, ortada `gonderi` (kargo) duruyor:

```cizim Tablolar ve aralarındaki bağlar
boyut: 900 470
kutu: musteri 20 30 200 k1 | musteri | musteri_id | ad, tip, sehir | telefon, eposta
kutu: gonderi 330 110 240 k2 | gonderi | gonderi_id, takip_no | gonderen_id, kurye_id | cikis_sube_id, varis_sube_id | hizmet, desi, durum, ucret | kabul, söz, teslim tarihi
kutu: calisan 20 200 200 k1 | calisan | calisan_id | ad, soyad, gorev | sube_id, yonetici_id | maas, prim
kutu: sube 330 340 240 k1 | sube | sube_id | ad, sehir, bolge | ust_sube_id
kutu: hareket 680 20 200 k3 | hareket | gonderi_id, sube_id | islem, zaman
kutu: odeme 680 140 200 k3 | odeme | gonderi_id | yontem, tutar
kutu: sikayet 680 260 200 k3 | sikayet | gonderi_id | konu, acilis, kapanis
kutu: tarife 680 380 200 bos | tarife | hizmet, desi aralığı | fiyat
ok: gonderi musteri | gönderen
ok: gonderi calisan | kurye
ok: gonderi sube | çıkış, varış
ok: calisan sube | çalıştığı
ok: hareket gonderi
ok: odeme gonderi
ok: sikayet gonderi
```

Ok, "bunun içinde şunun numarası var" demek. Örneğin her ödeme satırında hangi kargoya ait olduğunu söyleyen `gonderi_id` yazar.

| Tablo | Bir satırı neyi anlatır | Satır |
|---|---|---|
| `sube` | Bir şube ya da aktarma merkezi | 10 |
| `calisan` | Bir çalışan. Kuryeler de burada | 26 |
| `musteri` | Kargo gönderen kişi ya da firma | 18 |
| `gonderi` | Bir kargo | 60 |
| `hareket` | Kargonun yolda geçtiği her adım | 281 |
| `odeme` | Bir ödeme. Bir kargo iki parçada ödenebilir | 49 |
| `sikayet` | Müşteri şikâyeti | 9 |
| `tarife` | Hizmet ve desiye göre fiyat listesi | 10 |

**Desi**, paketin ne kadar yer kapladığını anlatan kargo ölçüsüdür. Kargonun `durum` sütununda beş değerden biri yazar: `KABUL`, `YOLDA`, `DAGITIMDA`, `TESLIM`, `IADE`.

## Bir kargonun hikâyesi

Tablolar arasındaki bağın ne işe yaradığını tek bir kargoda gör. 1004 numaralı kargo:

```sql
SELECT gonderi_id, gonderen_id, alici_ad, cikis_sube_id, varis_sube_id, kurye_id, durum
FROM   gonderi
WHERE  gonderi_id = 1004;
```

Bu satırda gönderenin adı yok, numarası var: 3. Adı `musteri` tablosunda bulunur. Yolda geçtiği yerler de `hareket` tablosunda:

```sql
SELECT hareket_id, sube_id, islem, zaman
FROM   hareket
WHERE  gonderi_id = 1004
ORDER  BY zaman;
```

Neden hepsi tek tabloda değil? Çünkü o zaman Toros Zeytin'in adı gönderdiği her kargoda yeniden yazılırdı. Telefonu değişince hepsini tek tek düzeltmek gerekirdi. Her bilgi **bir yerde** durur, diğerleri numarasıyla işaret eder. Parçaları yeniden bir araya getirmenin adı [[10|JOIN]].

## Sunucu, veritabanı, şema, kullanıcı

Bir MySQL sunucusunda birden çok **veritabanı** olur. Seninkinin adı `atlas`. MySQL'de **şema** ile veritabanı aynı şeyin iki adıdır: `CREATE SCHEMA` yazsan da veritabanı açılır, programlar aynı listeyi kimi yerde "Schemas" kimi yerde "Databases" diye gösterir.

Bağlantın bir anda tek bir veritabanının içindedir, adını söylemediğin tablolar orada aranır. Başka bir veritabanındaki tabloya bakarken önüne onun adını yazarsın: `muhasebe.fatura` gibi. Yetkin varsa tek sorguda iki veritabanının tablosunu birleştirebilirsin.

```sql satir=2
SELECT sube_id, ad FROM atlas.sube;
```

Kullanıcı ayrı bir şeydir: `ogren` sensin, `atlas` ise tabloların durduğu yer. MySQL kullanıcıyı nereden bağlanabileceğiyle birlikte yazar, `%` "her yerden" demektir:

```sql
SELECT CURRENT_USER() AS ben,
       DATABASE()     AS veritabani;
```

Bu sorguda `FROM` yok. MySQL'de tablo gerekmeyen bir şey soracaksan `SELECT` tek başına yeter.

> [!is] Oracle'dan gelenlere
> Oracle'da her kullanıcının kendi şeması vardır ve ikisinin adı aynıdır. MySQL'de kullanıcının tablosu olmaz, tablolar veritabanınındır.

## Adlarda büyük küçük harf

Sütun adında büyük küçük harf hiç fark etmez, `Ad` da `SEHIR` de olur:

```sql satir=2
SELECT Ad, SEHIR FROM sube;
```

**Tablo** adında ise sunucunun kurulu olduğu sisteme bağlıdır. Linux'ta ve Docker'da `Sube` ile `sube` ayrı tablolardır, bu yüzden aşağıdaki sorgu hata verir. Windows'a kurulan MySQL ikisini aynı sayar ve sorgu çalışır:

```sql hata
SELECT * FROM Sube;
```

Windows'ta yazılıp denenen bir uygulamanın Linux sunucuda "table doesn't exist" demesinin en sık nedeni budur. Tablo adlarını her yerde küçük harfle yazarsan hiç karşılaşmazsın.

Adında boşluk olan ya da `order` gibi SQL kelimesiyle çakışan adlar **ters tırnak** içine alınır: `` `order` ``. Bu işaret MySQL'e özgüdür, Türkçe Q klavyede AltGr ile virgül tuşundadır. Kendi tablolarında ona gerek bırakma.

## DBeaver'da gezinmek

Sol taraftaki ağaçta bağlantının altında **Databases**, **atlas**, **Tables** yolunu izle. Bir tabloya çift tıklarsan sütunlarını (**Columns**), satırlarını (**Data**) ve bağlarını çizim olarak (**ER Diagram**) görürsün. İş yerinde tanımadığın bir tabloyla karşılaşınca ilk bakacağın yer burası.

> [!is] Kaydetmek: COMMIT
> `SELECT` veriyi değiştirmez, istediğin kadar çalıştır. `INSERT`, `UPDATE`, `DELETE` ise değiştirir ve `COMMIT` diyene kadar değişikliği sadece sen görürsün. MySQL'de ise başka bir şey söylemezsen her komut **kendiliğinden** kaydedilir, DBeaver'ın **Auto** modu da böyle çalışır. İş yerinde bağlandığında üst çubukta **Auto** yazmadığından emin ol. Ayrıntısı [[26]]. bölümde.

```alistirma 1.1 Tabloyu tanı
`musteri` tablosundaki bütün satırları ve bütün sütunları getir.
ipucu: Sütunları tek tek saymak yerine hepsi demenin bir işareti var.
ipucu: `*` bütün sütunlar demek.
cozum:
SELECT * FROM musteri;
yanlis: Bu, satırların sayısı. Satırların kendisi isteniyor, `COUNT(*)` yerine `*` yaz.
SELECT COUNT(*) FROM musteri
```

```alistirma 1.2 Bir kargonun ödemesi
1006 numaralı kargonun ödemelerini `odeme` tablosundan bütün sütunlarıyla getir. Kaç parçada ödendiğine dikkat et.
ipucu: Bir satırı seçmek için `SELECT * FROM tablo` yazdıktan sonra `WHERE` ile koşul eklersin. Kargonun numarası `gonderi_id` sütununda.
ipucu: `WHERE gonderi_id = 1006`
cozum:
SELECT * FROM odeme WHERE gonderi_id = 1006;
yanlis: Bütün ödemeler gelmiş. Sadece 1006 numaralı kargonunkiler isteniyor, `WHERE` ile süz.
SELECT * FROM odeme
yanlis: `odeme_id` ödemenin kendi numarası. Kargonun numarası `gonderi_id` sütununda.
SELECT * FROM odeme WHERE odeme_id = 6
```
