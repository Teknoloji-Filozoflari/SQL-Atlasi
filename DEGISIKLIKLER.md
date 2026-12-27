# Değişiklikler

## Yayınlanmadı (27 Aralık 2026)

**Dört ileri performans bölümü (yalnızca Oracle).** 49. bölümden sonra geliyorlar, 21 yeni alıştırmayla Oracle içeriği 77 bölüm ve 272 alıştırma oldu.

- 73. bölüm: index'i baştan sona okumak, tabloya hiç gitmemek, skip scan, iki index'i birleştirmek ve clustering factor. 5 alıştırma.
- 74. bölüm: bitmap ve bitmap join index, ters çevrilmiş index, index sıkıştırma, index-organized table ve cluster. 5 alıştırma.
- 75. bölüm: Oracle iç içe sorguyu nasıl düzleştiriyor, şart ne zaman içeri iniyor, hazır özet ve yıldız sorgular. 6 alıştırma.
- 76. bölüm: tahminin hesabı, birbirine bağlı sütunlar, yolda değişen planlar ve adından anlaşılmayan plan satırları. 5 alıştırma.
- Yalnızca Enterprise Edition'da çalışan özellikler bölümlerin içinde işaretli.

**İkinci örnek veri: personel sistemi (yalnızca Oracle).** Çok tablolu, uzun sorgulara alışmak için hayali bir belediyenin personel kayıtları eklendi: 23 tablo, 48 kişi, 1.099 satır.

- 71. bölüm: tabloların haritası, hangi tablonun neye bağlandığını bulmak, her `JOIN`'den sonra satır saymak. 6 alıştırma.
- 72. bölüm: uzun bir raporu katman katman yazmak. 8 alıştırma, sonuncusu 17 tablodan personel dosyası çıkarıyor.
- Yeni tabloların adı `IK_` ile başlıyor. Aynı kurulum komutuyla yükleniyor, aynı komutla ilk haline dönüyor.
- Eski sürümden geliyorsan 0. bölümdeki **Yeni sürüme geçmek** başlığını izle. Çözdüğün soruların kaydı kalır.
- Kargo verisi, eski bölümler, alıştırma numaraları ve "Çözdüm" işaretlerin değişmedi. PostgreSQL, SQL Server ve MySQL içeriği de aynı.

## 1.1 (26 Aralık 2026)

**MySQL desteği.** Dördüncü veritabanı olarak MySQL seçilebiliyor; örnekler, alıştırmalar, cevap kontrolü ve kurulum ona göre değişiyor.

- MySQL'de de 31 bölüm ve 127 alıştırma var: 0-22, 24-30 ve 70. Kalan bölümler Oracle'a özgü.
- Farklar yeri geldikçe anlatılıyor: `CONCAT`, `LIMIT`, `FULL JOIN` yerine `UNION ALL`, `INSERT IGNORE` ve `ON DUPLICATE KEY UPDATE`, `AUTO_INCREMENT`, kendiliğinden işlenen `CREATE TABLE`, büyük küçük harf ayırmayan karşılaştırma.
- MySQL'de karşılığı olmayanlar yerine en yakın yol var: sequence yerine `AUTO_INCREMENT` (28.3), materialized view yerine özet tablo ve zamanlanmış iş (29. bölüm).
- Cevap yine `cevap` view'ına yazılıyor, kontrol `CALL kontrol('12.1');` ile.
- MySQL dosyaları `mysql/` klasöründe. DBeaver bağlantısında `allowPublicKeyRetrieval` ayarı gerekiyor, adımı Kurulum bölümünde.
- 127 çözümün hepsi DBeaver 26.3.1'de de doğru çıktı (Linux).
- Oracle, PostgreSQL ve SQL Server içeriği, numaralar ve "Çözdüm" işaretlerin değişmedi.

**SQL Server desteği.** Üçüncü veritabanı olarak SQL Server seçilebiliyor; örnekler, alıştırmalar, cevap kontrolü ve kurulum ona göre değişiyor.

- SQL Server'da da 31 bölüm ve 127 alıştırma var: 0-22, 24-30 ve 70. Kalan bölümler Oracle'a özgü.
- Farklar yeri geldikçe anlatılıyor: `TOP` ve `OFFSET`, `+` ile metin birleştirme, tam sayı bölmesi, `CROSS APPLY`, `OUTPUT`, `IDENTITY`, okuyanı bekleten kilitler, `GO`.
- Cevap view yerine prosedüre yazılıyor (`CREATE OR ALTER PROCEDURE cevap AS`), kontrol `EXEC kontrol '12.1';` ile.
- SQL Server dosyaları `sqlserver/` klasöründe. Kurmadan önce Microsoft'un lisans şartlarını kendin kabul ediyorsun, adımı Kurulum bölümünde.
- 127 çözümün hepsi DBeaver 26.3.1'de de doğru çıktı (Linux). Oradan çıkan iki düzeltme: Kurulum bölümüne sürücü seçme ekranı eklendi, `DECLARE @...` ile başlayan örneklerin bütün olarak seçilip çalıştırılması gerektiği yazıldı. Ana sayfadaki kontrol komutu da artık seçtiğin veritabanına göre değişiyor.
- Oracle ve PostgreSQL içeriği, numaralar ve "Çözdüm" işaretlerin değişmedi.

**PostgreSQL desteği.** Sayfanın üstünden Oracle ya da PostgreSQL seçiliyor; örnekler, alıştırmalar, cevap kontrolü ve kurulum ona göre değişiyor.

- PostgreSQL'de 31 bölüm ve 127 alıştırma var: 0-22, 24-30 ve 70. Kalan bölümler Oracle'a özgü, PostgreSQL seçiliyken bunu nedeniyle söylüyor.
- İki veritabanının farkları yeri geldikçe anlatılıyor: `''` ile NULL, tam sayı bölmesi, saatsiz `date`, `LIMIT`, `WITH RECURSIVE`, hata sonrası duran transaction, geri alınabilen `DROP TABLE`.
- PostgreSQL dosyaları `postgresql/` klasöründe. Kurulumu Docker ile tek komut, Docker'sız da tek `psql` komutu.
- Oracle içeriği, bölüm ve alıştırma numaraları değişmedi. "Çözdüm" işaretlerin yerinde duruyor, PostgreSQL'inkiler ayrı tutuluyor.

Yeni bölüm: **70. Çok katlı sorgular: o tarihte geçerli kayıt**. Şimdi 71 bölüm, 237 alıştırma var. Eski bölüm ve alıştırma numaraları değişmedi. Yeni bölüm "Analiz sorguları" kısmında, 19. bölümden sonra duruyor, çünkü orada öğrenilenleri kullanıyor.

- Beş kat iç içe tek bir sorgu baştan sona sökülüyor, sonra kısaltılıyor.
- Bir kaydın geçmiş bir tarihteki hali, `CASE` içinde `SELECT`, birkaç tarihten en yenisi ve kopyalanmış alt sorgular anlatılıyor.
- 8 yeni alıştırma var. Yeni soruların kontrol edilmesi için `kurulum/2-leylek.sql` dosyası değişti: klasörü daha önce indirdiysen Kurulum bölümündeki **Yeni sürüme geçmek** başlığını izle.
- 16. bölümdeki "Şüpheli yerler listesi"ne iki satır eklendi.
- Geniş ekranda uzun sorgular artık kendi kutusunda kayıyor, böylece adımın açıklaması ve düğmeler sorguyla birlikte görünüyor.

## 1.0 (25 Aralık 2026)

İlk numaralı sürüm: 70 bölüm, 229 alıştırma. Bölüm ve alıştırma numaraları değişmedi.

Daha önce indirdiysen önce Kurulum bölümündeki **Yeni sürüme geçmek** başlığını oku.

- **Docker'sız kurulum:** Örnek veri artık `sqlplus` ile, tek komutla yüklenir. DBeaver ile yükleme yarıda kalıyordu.
- **Veriyi ilk haline döndürmek:** Yeni ve çalışan bir komutu var. Eski yol tabloları silip geri kurmuyordu.
- **45.2, 45.3, 45.4, 46.2, 46.3 ve 48.2:** Hazırlık komutları DBeaver'da hata veriyordu, düzeldi.
- **Güncelleme:** Docker'daki veri artık klasör adına bağlı değil. Yeni sürümü başka klasöre açınca çözdüğün soruların kaydı kalır.
- **Kurulum bölümü:** Dolu port, Oracle'ı kapatıp açma, Windows'ta kurulumdan önce bakılacaklar, komut içindeki boş satır ve bağlantısız açılan dosya anlatıldı.
- **"ESKİ CEVAP" mesajı:** Birkaç cevabı aynı anda çalıştırınca doğru cevaba da çıkıyordu, artık çıkmıyor. Yeni cevabın hata verdiği durumu da söylüyor.
- **Sorun bildirme:** GitHub'da form var.
