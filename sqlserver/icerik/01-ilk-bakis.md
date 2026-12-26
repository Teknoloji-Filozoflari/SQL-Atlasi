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

Bir SQL Server sunucusunda birden çok **veritabanı** olur. Seninkinin adı `atlas`.

Her veritabanının içinde **şemalar** vardır. Şema, tabloları koyduğun klasördür. Adını söylemezsen tabloların `dbo` şemasına gider. Bir tablonun tam adı üç parçadır: veritabanı, şema, tablo.

```sql satir=2
SELECT sube_id, ad FROM atlas.dbo.sube;
```

`atlas` veritabanındayken `sube` yazman yeter. İş yerinde ise `Muhasebe.dbo.Fatura` gibi tam adları sık görürsün: yetkin varsa tek sorguda iki veritabanının tablosunu birleştirebilirsin.

Sunucuya **giriş** (login) ile bağlanırsın, veritabanının içinde ise bir **kullanıcı** (user) olursun. İkisi ayrı şeydir. Sen `ogren` girişiyle bağlandın, `atlas` veritabanının sahibi olduğun için içeride adın `dbo`:

```sql
SELECT SUSER_SNAME()  AS giris,
       USER_NAME()    AS kullanici,
       DB_NAME()      AS veritabani,
       SCHEMA_NAME()  AS sema;
```

Bu sorguda `FROM` yok. SQL Server'da tablo gerekmeyen bir şey soracaksan `SELECT` tek başına yeter.

> [!is] Oracle'dan gelenlere
> Oracle'da her kullanıcının kendi şeması vardır ve ikisinin adı aynıdır. SQL Server'da kullanıcı ile şema birbirinden bağımsızdır.

## Adlarda büyük küçük harf

SQL Server adı yazdığın gibi saklar, ararken ise büyük küçük harfe bakıp bakmayacağına veritabanının **harf kuralı** (collation) karar verir. `atlas` bakmayan bir kuralla kuruldu, `SUBE`, `Sube` ve `sube` aynı tablodur:

```sql satir=2
SELECT Ad, Bolge FROM SUBE;
```

Kural Türkçe olduğu için bir tuzağı var. Türkçede `i`'nin büyüğü `İ`'dir, `I` ise `ı`'nın büyüğü. Yani `sehir` ile `SEHIR` **farklı** adlardır:

```sql hata
SELECT SEHIR FROM sube;
```

Türkçe kurulmuş sunucularda `CustomerID` sütununu `customerid` yazınca alınan "Invalid column name" hatası da bundandır. Adları tablodaki gibi yazarsan hiç karşılaşmazsın.

Adında boşluk olan ya da `Order` gibi SQL kelimesiyle çakışan sütunlar köşeli paranteze alınır: `[Order]`, `[Sipariş Tarihi]`. Çift tırnak da aynı işi görür. Kendi tablolarında ikisine de gerek bırakma.

## DBeaver'da gezinmek

Sol taraftaki ağaçta bağlantının altında **Databases**, **atlas**, **Schemas**, **dbo**, **Tables** yolunu izle. Bir tabloya çift tıklarsan sütunlarını (**Columns**), satırlarını (**Data**) ve bağlarını çizim olarak (**ER Diagram**) görürsün. İş yerinde tanımadığın bir tabloyla karşılaşınca ilk bakacağın yer burası.

> [!is] Kaydetmek: COMMIT
> `SELECT` veriyi değiştirmez, istediğin kadar çalıştır. `INSERT`, `UPDATE`, `DELETE` ise değiştirir ve `COMMIT` diyene kadar değişikliği sadece sen görürsün. SQL Server'da ise başka bir şey söylemezsen her komut **kendiliğinden** kaydedilir, DBeaver'ın **Auto** modu da böyle çalışır. İş yerinde bağlandığında üst çubukta **Auto** yazmadığından emin ol. Ayrıntısı [[26]]. bölümde.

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
