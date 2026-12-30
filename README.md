# SQL Atlası

SQL'i ilk `SELECT`'ten başlayıp Türkçe, adım adım öğreten ücretsiz bir çalışma sayfası. Sayfanın üstünden veritabanını seçersin, örnekler, alıştırmalar ve kurulum ona göre değişir:

| Veritabanı | İçinde ne var? |
|---|---|
| **Oracle** | 77 bölüm, 272 alıştırma: SQL, PL/SQL, performans, yönetim |
| **PostgreSQL** | 31 bölüm, 127 alıştırma: kurulumdan uzun sorgulara, tablo kurmaya kadar ortak SQL konuları |
| **SQL Server** | 31 bölüm, 127 alıştırma: aynı ortak konular, T-SQL yazımıyla |
| **MySQL** | 31 bölüm, 127 alıştırma: aynı ortak konular, MySQL yazımıyla |

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="gorseller/sahne-koyu.png">
  <img src="gorseller/sahne-acik.png" alt="İç içe bir SELECT'in adım adım gösterimi: solda sorgunun o an çalışan kutusu, sağda o kutunun verdiği satırlar">
</picture>

- **Görerek:** Sorgu adım adım çalışır. İç içe `SELECT`'lerde hangi parçanın önce çalıştığını ve dışarıya ne verdiğini satır satır izlersin.
- **Yazarak:** Alıştırmaları DBeaver'da, kendi bilgisayarındaki veritabanında çözersin.
- **Kontrol ederek:** `SELECT * FROM kontrol('12.1');` (SQL Server'da `EXEC kontrol '12.1';`, MySQL'de `CALL kontrol('12.1');`) yazınca veritabanı cevabının doğru olup olmadığını, yanlışsa neyin farklı olduğunu söyler.

Örnekler hayali bir kargo şirketinden: 60 kargo, 10 şube, 26 çalışan. Oracle'da bir de hayali bir belediyenin personel sistemi var: 23 tablo, 48 kişi, yirmi yılı aşan atama ve derece geçmişi. Uzun sorgular onun üstünde yazılıyor (71 ve 72. bölümler).

## Başla

Sayfayı hemen oku, bir şey indirmene gerek yok: **[teknoloji-filozoflari.github.io/SQL-Atlasi](https://teknoloji-filozoflari.github.io/SQL-Atlasi/)**

Alıştırmaları çözmek için dosyaları da indir, örnek veri ve cevap denetleyicisi içinde:

1. Bu sayfadaki yeşil **Code** düğmesinden **Download ZIP** ile indir, bir klasöre aç.
2. `index.html` dosyasına çift tıkla. İnternetsiz de çalışır.
3. Üstten veritabanını seç, **Kurulum** bölümünü izle: veritabanı, DBeaver ve örnek veri. Windows ve Linux için ayrı anlatılıyor.

Docker kuruluysa veritabanı ve örnek veri, indirdiğin klasörde tek komutla hazır olur. Dördü aynı anda da çalışabilir:

| | Komut | DBeaver'da bağlantı |
|---|---|---|
| **Oracle** | `docker compose up -d` | `localhost`, `1521`, servis adı `FREEPDB1` |
| **PostgreSQL** | `docker compose -f postgresql/docker-compose.yml up -d` | `localhost`, `5432`, veritabanı `atlas` |
| **SQL Server** | `docker compose -f sqlserver/docker-compose.yml up -d` | `localhost`, `1433`, veritabanı `atlas` |
| **MySQL** | `docker compose -f mysql/docker-compose.yml up -d` | `localhost`, `3306`, veritabanı `atlas` |

SQL Server ilk açılıştan önce Microsoft'un lisans şartlarını kabul etmeni ister. Bunu `sqlserver/.env` dosyasına senin yazman gerekir, nasıl yapılacağı Kurulum bölümünde. MySQL'de DBeaver bağlantısına bir sürücü ayarı eklenir, o da aynı bölümde.

Hepsinde kullanıcı `ogren`, parola `ogren`.

Eski bir sürümden mi geliyorsun? Kurulum bölümündeki **Yeni sürüme geçmek** başlığı, çözdüğün soruların kaydını kaybetmeden geçirir. Nelerin değiştiği [DEGISIKLIKLER.md](DEGISIKLIKLER.md) dosyasında.

> İş yerindeki veritabanında deneme yapma. Alıştırmalar tablo açar, siler, veri değiştirir.

## İş hayatında SQL

Ana sayfada veritabanını seç. Günlük sorgular ve aylık raporlama dört sistemde de var. Oracle’da PL/SQL ile otomasyon ve yavaş sorgu analizi, diğerlerinde veri kalitesi ve tablo ve işlem yönetimi yolları bulunur. Her listede ilk eksik soruya geçebilirsin. İlerleme, sayfada çözdüm diye işaretlediğin sorulardan hesaplanır.

### Favoriler ve kişisel notlar

Bölüm veya soru başlığının altındaki yıldızla favori ekle. Not yazdıkça tarayıcı kaydeder. Silmek için metni temizle. Ana sayfadaki **Favorilerim ve notlarım** seçili veritabanının kayıtlarını gösterir. Başlıkta veya not içinde arama yapabilirsin.

Defter yedeği dört veritabanındaki favorileri ve notları tek bir JSON dosyasına yazar. Yükleme mevcut notları korur. Notlara ve taslaklara parola, kurum verisi veya kişisel veri yazma. İlerleme dosyası (.txt) yalnızca çözdüğün soruları taşır.

### Veritabanına göre çalışma araçları

Rehberde kategori seç, Türkçe açıklamalarda ara veya doğrudan fonksiyon adını ya da hata kodunu yaz. Her kayıttan seçili veritabanının ilgili dersine geçebilirsin. Beklenen sonuçların görünümü oturum ayarlarına göre değişebilir.

| Veritabanı | Fonksiyon ve ifade | Hata kodu | Örnek aramalar | Planlar |
| --- | ---: | ---: | --- | --- |
| Oracle | 122 | 107 | `NVL`, `ORA-00904` | 46. bölümden 7 kayıt |
| PostgreSQL | 108 | 103 | `DATE_TRUNC`, `SQLSTATE 42P01` | PostgreSQL 19 üzerinde 3 kayıt |
| SQL Server | 104 | 100 | `ISNULL`, `Msg 1205` | 3 temsili plan |
| MySQL | 111 | 104 | `IFNULL`, `Error 1205` | MySQL 9.7 üzerinde 3 kayıt |

**İş senaryoları** her veritabanında 10 görev dizisini mevcut derslere bağlar. Çözdüğün adımlar otomatik sayılır. **SQL Challenge** seçtiğin seviyedeki çözülmemiş sorulardan birini açar. **JOIN laboratuvarında** filtreyi ON ile WHERE arasında taşıyıp müşteri satırlarını karşılaştırabilirsin.

**Çalışma planı laboratuvarında** PostgreSQL ve MySQL için 60 gönderilik eğitim verisinden alınan satır sayıları gösterilir. Eğitim veritabanında aynı sorguyu çalıştırarak planı karşılaştırabilirsin. İstatistikler ve sürümler planı değiştirebilir. SQL Server örneklerinde kendi planını görmek için SHOWPLAN yetkisi gerekir.

**SQL taslağını yaz** alanı kodu veritabanı ve soru bazında bu tarayıcıda saklar. Taslaklar defter yedeğine dahil değildir. İndirilen SQL dosyasında taslağın ve ilgili kontrol komutu bulunur. Ön hazırlıkları dersten takip et ve komutları yerel eğitim veritabanında ayrı ayrı çalıştır. SQL Server dosyalarında `GO` iki komut grubunu ayırır. İstemci bu ayıracı tanımıyorsa önceki ve sonraki bölümleri ayrı seçerek çalıştır. Yerel Oracle oturumunda taslağını isteğe bağlı olarak canlı sorgu alanına aktarabilirsin.

Taslakta seçtiğin satırları girintileyebilir ve **Yorum aç / kapat** düğmesiyle veya `Ctrl+/` (Mac’te `⌘+/`) ile satır yorumu ekleyip kaldırabilirsin. Seçim yoksa işlem imlecin bulunduğu satıra uygulanır. **Seçimi kopyala** yalnızca seçili metni, **SQL kopyala** taslağın tamamını alır. **Başlangıca dön** veya **Temizle** sonrasında başka bir düzenleme yapmadan ve sayfayı yenilemeden **Taslağı geri getir** ile önceki koda dönebilirsin.

### Oracle’da canlı sorgu çalıştırma

1. Yerel Oracle eğitim veritabanını aç ve Leylek Kargo verisini yükle. Docker kullanıyorsan `docker compose up -d` komutu bunu yapar.
2. Yerel `FREEPDB1` servisine yönetici olarak bağlan. [Okuyucu hesabı kurulum dosyasındaki](kurulum/7-web-okuyucu.sql) parola yer tutucusunu değiştir ve dosyanın tamamını bir kez çalıştır. Bu hesap Leylek Kargo ve Martı Belediyesi tablolarını yalnızca okuyabilir. Eğitim tablolarını sonradan ilk haline döndürürsen izinler kendiliğinden geri gelir.
3. Proje kökünde bir sanal ortam aç ve Oracle sürücüsünü kur. Linux ve macOS'ta:

   ```bash
   python3 -m venv .venv
   . .venv/bin/activate
   python3 -m pip install "oracledb>=3.4,<5"
   ```

   Ubuntu, Debian ve Pardus'ta ilk satır `ensurepip` hatası verirse önce `sudo apt install python3-venv` komutunu çalıştır. Windows'ta (PowerShell):

   ```powershell
   py -m venv .venv
   .venv\Scripts\python -m pip install "oracledb>=3.4,<5"
   ```

4. Aynı terminalde `python3 araclar/oracle_web.py` komutunu çalıştır. Windows'ta `.venv\Scripts\python araclar\oracle_web.py` yaz. Okuyucu parolasını gir ve terminalde gösterilen `http://127.0.0.1:8760/#canli-oracle` adresini aç. Yeni bir terminalde önce `. .venv/bin/activate` satırını tekrarla. Farklı Oracle portu için `--oracle-port`, farklı eğitim servisi için `--servis` kullan.

Canlı alanda `SELECT COUNT(*) FROM gonderi;` ile başlayabilirsin. Oracle taslaklarındaki **Oracle’a aktar** düğmesi `CREATE VIEW` satırını çıkarıp içindeki sorguyu bu alana taşır. Yordam, tablo ve veri değiştiren taslaklarda düğme görünmez. Sıralama, tarih ve sayı biçimi derslerdeki gibi Türkiye ayarını kullanır. `USER_` ve `V$` ile başlayan görünümleri DBeaver’da sorgula. İlk 100 satır gösterilir. Oracle hata kodları sonuç alanında görünür. Servis sadece yerel adreste çalışır. DBeaver’da alıştırma denetleyicisi, DML ve PL/SQL çalıştırmaya devam edebilirsin.

### PL/SQL ve yordam laboratuvarı

**PL/SQL ve yordam laboratuvarı** bölümünde sipariş indirimi, döngüyle toplam ve yetersiz stok örneklerini incele. Girdiyi değiştirip hangi adımların çalıştığını ve beklenen çıktıyı gör. Örnekler Oracle PL/SQL, PostgreSQL PL/pgSQL, SQL Server T-SQL ve MySQL sözdizimiyle kopyalanabilir.

Tarayıcı örnek akışı gösterir. Betiği çalıştırmak için seçtiğin veritabanının eğitim bağlantısını kullan. Oracle’da DBMS Output, PostgreSQL’de istemcinin mesaj alanı sonucu gösterir. MySQL betiği `DELIMITER` destekleyen mysql istemcisinde bir örnek yordam oluşturur, çağırır ve siler.

### İşlem laboratuvarı

Ana sayfadaki **İşlem laboratuvarı** bölümünde iki depo arasında ürün aktar. Çıkış ve giriş hareketlerini ayrı ayrı uygula. Tabloda işlem içindeki stok ve son kaydedilen stok yan yana görünür. Bir kayıt noktası koyup sonraki değişiklikleri geri alabilir, ardından işlemi COMMIT veya ROLLBACK ile kapatabilirsin.

**Kurulumla birlikte kopyala** seçili sisteme uygun geçici tabloyu ve oturum komutlarını alır. Betiği yeni bir eğitim bağlantısında çalıştır. Oracle’da özel geçici tablo için varsayılan `ORA_PTT_` öneki kullanılır. SQL Server kayıt noktası için `SAVE TRANSACTION`, diğer sistemler `SAVEPOINT` kullanır. Laboratuvar bir oturumdaki stok değişikliklerini modeller.

### SQL sorgusu adım adım

Ana sayfada **SQL sorgusu adım adım** bölümünü aç. Örnek gönderi raporunda `FROM` ile başlayan ve satır sınırıyla biten sekiz mantıksal adımı incele. Filtreyi `ON` ile `WHERE` arasında taşı, `COUNT(g.id)` ile `COUNT(*)` sonuçlarını karşılaştır ve `HAVING` eşiğini değiştir. Ara tablolar seçtiğin ayarlara göre güncellenir.

**Örnek veriyle kopyala** düğmesi sorguyu iki geçici tablo ifadesiyle birlikte kopyalar. SQL Server `TOP`, Oracle `FETCH FIRST`, PostgreSQL ve MySQL `LIMIT` kullanır. Tarayıcı örnek adımları hesaplar. Fiziksel plan için çalışma planı laboratuvarına bak.

### SQL sorgu analizi

**SQL sorgu analizi** bölümüne bir SELECT, UPDATE veya DELETE deyimi yapıştır ve lehçeyi seç. Araç dış sorguda tüm sütunların seçilmesi, sıralama olmadan satır sınırı, UPDATE veya DELETE içinde WHERE bulunmaması, başta jokere sahip LIKE ve UNION ile tekilleştirme için satır numarası ve ders bağlantısı gösterir.

Bu kurallar sorgu metni üzerinde çalışır. Şema, indeks ve veri dağılımı için çalışma planı laboratuvarını kullan. Sorgu bu sayfadan çalıştırılmaz.

### SQL biçimlendirici

Ana sayfadaki **SQL biçimlendirici** bölümünde sorguyu yapıştır, lehçe ve girinti seç, ardından **Biçimlendir** düğmesine bas. Kaynak metin ve kopyalanabilir çıktı ayrı alanlarda görünür. `Ctrl+Enter` veya Mac’te `⌘+Enter` de biçimlendirmeyi başlatır. İşlem tek dosyalık sayfanın içinde, çevrimdışı çalışır.

Biçimlendirme için [SQL Formatter 15.10.1](https://github.com/sql-formatter-org/sql-formatter/tree/v15.10.1) kullanılıyor. Paket ve MIT lisansı `araclar/sayfa/ucuncu-taraf/` altında, lisans metni üretilen sayfanın içinde de bulunuyor.

### Tablo ilişki haritası

Ana sayfadaki **Tablo haritası** bağlantısından Leylek Kargo şemasını aç. Oracle’da Martı Belediyesi personel şemasını da seçebilirsin. Tablo veya sütun adıyla ara. Seçilen tablonun sütun türleri, anahtarları ve NULL durumu kurulum SQL dosyalarından gelir.

Bir ilişkiye tıklayıp **INNER JOIN** veya **LEFT JOIN** örneğini kopyalayabilirsin. Ok yabancı anahtardan başvurulan anahtara gider. Tabloların sırasını değiştirerek LEFT JOIN’de hangi satırların korunduğunu incele. Örneği ilgili eğitim şemasında çalıştır.

### Kişisel ilerleme

Ana sayfadaki **İlerlemem** bağlantısı seçili veritabanının ders ve mülakat durumunu açar. Çözülen her ders sorusu 10 XP, son tamamlanan denemede doğru cevaplanan her farklı mülakat sorusu 5 XP değerindedir. Her 100 XP bir seviye eder.

Günlük görevlerde üç farklı ders sorusu ve en az bir cevapla tamamlanan bir mülakat denemesi hedeflenir. Çalışma serisi, bugün veya dün biten ardışık çalışma günlerini sayar. Önceki ilerleme kayıtları XP’ye katılır. Günlük etkinlikler bu tarayıcıda veritabanı başına tutulur ve yeni etkinliklerle birikir.

### SQL mülakatı

Ana sayfada veritabanını seçip **SQL mülakatı** bölümünü aç. Dört sistem aynı 200 soruyu paylaşır. Her soru altı satırlık bir satış tablosundan tek bir değer istiyor. **Veriyle birlikte kopyala** düğmesi geçici sorgu ifadesini (CTE) ve soruyu birlikte kopyalar. Kalıcı tablo kurmadan DBeaver’da çalıştırabilirsin.

| Seviye | Soru | Örnek konular |
| --- | ---: | --- |
| Başlangıç | 50 | Filtreleme, NULL, CASE, fonksiyonlar |
| Orta | 75 | Gruplama, alt sorgular, JOIN |
| İleri | 50 | Pencere çerçeveleri, ilişkili alt sorgular, çoğalan satırlar |
| Uzman | 25 | Analitik hesapları süzme, iç içe toplama |

- 5, 10 veya 20 soru seçebilirsin. Filtreye daha az soru uyarsa o kadar soru gelir.
- Süresiz çalışmada ilk cevabın ardından açıklama açılır. 5, 10 veya 20 dakikalık denemede cevabını sonraki soruya geçene kadar değiştirebilirsin. Süre, sayfa kapalıyken de ilerler.
- Puan, doğru sayısının toplam soru sayısına oranıdır. Süre dolunca veya erken bitirince cevapsız sorular boş sayılır. Sonuç ekranında yanlış ve boş soruları süresiz tekrar çözebilirsin.
- **Konu ilerlemem** tamamladığın denemelerde her soruya verdiğin son cevabı ve son beş denemenin özetini gösterir. Denemeler, cevaplar ve tekrar listesi bu tarayıcıda her veritabanı için ayrı saklanır. Derslerin Çözdüm kutularını değiştirmez ve defter yedeğine dahil edilmez.

Cevaplar PostgreSQL 19 ve MySQL 9.7 üzerinde doğrulandı. Oracle ve SQL Server sorguları söz dizimi kontrolünden geçti. Tarayıcı cevap anahtarını kullanır. Playwright kuruluysa mülakat testleri için `node araclar/mulakat_test.cjs` çalıştır. Biçimlendiricinin kod testleri tarayıcı istemez: `node araclar/bicimlendirici_kod_test.cjs`.

### SQL karşılaştırma

Ana sayfadaki **SQL karşılaştırma** ekranında 32 işlem için Oracle, PostgreSQL, SQL Server ve MySQL sorgularını yan yana görebilirsin. Örneğin `LISTAGG` ara ve PostgreSQL ile SQL Server’daki `STRING_AGG` yazımlarını karşılaştır. Kategoriyle süzebilir, iki veya daha fazla sistemi görünür tutabilir ve her sorguyu ayrı kopyalayabilirsin. **Bölüme git** bağlantısı seçtiğin sistemdeki dersi açar.

Sorgular projenin eğitim verileri ve belirtilen sürümler için hazırlandı. PostgreSQL 19 ve MySQL 9.7 örnekleri çalıştırıldı. Oracle ve SQL Server örnekleri söz dizimi kontrolünden geçti. Beklenen sonuçlar tarih, saat dilimi ve sayı gösterimine göre farklı görünebilir.

### Performans laboratuvarı

Ana sayfada **Performans laboratuvarı** bölümünü aç. Dört veritabanında aynı beş deneyi yapabilirsin. Tekil anahtarla aramayı, iki sayımı birleştirmeyi, ay aralığıyla süzmeyi, gönderi başına hareket sayısını ve UNION ALL kullanımını karşılaştır.

1. A ve B sorgularını önce ölçüm komutları kapalıyken yerel eğitim veritabanında çalıştır. Sonuçların aynı olduğunu kontrol et.
2. **Ölçüm komutlarını göster** seçeneğini aç. İki sorguyu aynı veride birkaç kez çalıştır. **Nasıl ölçerim?** bölümündeki yöntemi izle.
3. İki ölçümü de kutulara yaz. Çubuklar büyük değere göre ölçeklenir. Yüzde farkı A üzerinden hesaplanır. A sıfırsa yalnızca mutlak fark gösterilir. Kendi girişlerin geçicidir ve deney değiştiğinde temizlenir.

| Sistem | Ölçüm | Örneğin kaynağı |
| --- | --- | --- |
| PostgreSQL 19 | En üst plan işlemindeki shared hit ve read toplamı | Beş deneyde EXPLAIN ANALYZE |
| MySQL 9.7 | Oturumun Handler_read sayaçları toplamındaki artış | Beş deneyde sorgu öncesi ve sonrası sayaçlar |
| Oracle | En üst işlemdeki Buffers | Beş deneyde kendi ölçümün ve ek olarak 45. bölümdeki kayıtlı tarih indeksi deneyi |
| SQL Server | STATISTICS IO çıktısındaki logical reads toplamı | Kendi ölçümün |

Aynı sistemde karşılaştır. Örneğin gönderi başına hareket sayısı deneyinde iki sorgu da 60 gönderi için toplam 281 hareket buldu. PostgreSQL’de 182 ve 7 blok erişimi, MySQL’de ise her iki sorguda 403 okuma isteği kaydedildi. Bunlar farklı sayaçlardır. Sorgunun hızını değerlendirmek için aynı koşullarda geçen süreyi de ölç.

## Bölümler

### Oracle

<!-- bölümler: oracle -->
| Kısım | Bölümler |
|---|---|
| **Başlangıç** | 0. Kurulum: Oracle, DBeaver ve örnek veri<br>1. Veritabanının içine ilk bakış |
| **Tek tablodan okumak** | 2. SELECT: hangi sütunlar?<br>3. WHERE, AND, OR: hangi satırlar?<br>4. NULL: bilinmeyen değer<br>5. ORDER BY ve FETCH FIRST: sıra ve sınır<br>6. Metin ve sayı fonksiyonları<br>7. Tarih ve zaman<br>8. CASE WHEN: satıra göre karar vermek |
| **Tabloları ve sorguları birleştirmek** | 9. GROUP BY ve HAVING: özet çıkarmak<br>10. INNER JOIN: iki tabloyu eşleştirmek<br>11. LEFT JOIN: eşi olmayanı da tutmak<br>12. İç içe SELECT: önce içteki çalışır<br>13. İç içe SELECT: her satır için yeniden<br>14. WITH: sorguyu adım adım adlandırmak<br>15. UNION, INTERSECT, MINUS: sonuçları birleştirmek<br>16. Uzun bir sorguyu sökmek |
| **Analiz sorguları** | 17. Pencere fonksiyonları: sıra numarası ve toplam<br>18. Pencere fonksiyonları: önceki satır ve çerçeve<br>19. ROLLUP, PIVOT, LISTAGG: rapor biçimleri<br>70. Çok katlı sorgular: o tarihte geçerli kayıt<br>71. Kalabalık veri: 23 tabloda yolunu bulmak<br>72. Uzun sorgu yazmak: katman katman rapor<br>20. Hiyerarşi: ağaç gibi veriyi gezmek<br>21. Düzenli ifadeler: metinde desen aramak<br>22. JSON ve XML<br>23. MATCH_RECOGNIZE: satırlar arasında desen aramak |
| **Veriyi değiştirmek ve tablo kurmak** | 24. INSERT, UPDATE, DELETE<br>25. MERGE: varsa güncelle, yoksa ekle<br>26. Transaction, kilit ve geçmişe bakmak<br>27. Tablo kurmak: veri tipleri ve kurallar<br>28. Tabloyu değiştirmek, numara üretmek, hesaplanan sütun<br>29. View, materialized view ve synonym<br>30. Veri sözlüğü: veritabanına kendini sormak |
| **PL/SQL** | 31. İlk PL/SQL bloğu<br>32. IF, CASE ve döngüler<br>33. PL/SQL içinde SQL<br>34. Cursor: satırları tek tek işlemek<br>35. Hata yönetimi<br>36. Prosedür ve fonksiyon<br>37. Paket<br>38. Trigger<br>39. Record ve koleksiyonlar<br>40. BULK COLLECT ve FORALL<br>41. Dinamik SQL ve SQL injection<br>42. Tablo döndüren fonksiyonlar, SQL macro ve nesne tipleri<br>43. Hazır paketler ve zamanlanmış işler<br>44. Sağlam PL/SQL: yetki, kayıt, test ve ölçüm |
| **Performans** | 45. Index: aradığını taramadan bulmak<br>46. Çalışma planını okumak<br>47. İstatistik, bind değişkeni ve hint<br>48. Partition: büyük tabloyu bölmek<br>49. Yavaş sorguyu bulmak<br>73. Index okuma yolları: tablosuz cevap, sıralı okuma, dağınıklık<br>74. Özel index ve tablolar: bitmap, IOT, cluster<br>75. Sorgu dönüşümü: Oracle yazdığını değil, eşdeğerini çalıştırır<br>76. Tahminler ve plan satırları: Oracle kaç satır bekliyordu? |
| **Yönetim ve güvenlik** | 50. Oracle'ın içi: bellek, süreçler ve dosyalar<br>51. Kullanıcı, yetki, rol ve profil<br>52. Tablespace, segment ve disk alanı<br>53. Yedek, geri dönüş ve flashback<br>54. Veri taşımak: Data Pump, SQL*Loader, external table<br>55. Güvenlik: satır gizleme, maskeleme ve denetim<br>56. Büyük kurulumlar: RAC, Data Guard ve ötesi |
| **Yeni alanlar ve uygulama** | 57. JSON duality view: tablo ve belge aynı anda<br>58. Vektör arama<br>59. Graf sorguları<br>60. Metin arama ve konum verisi<br>61. Uygulamadan bağlanmak: .NET, Java, Python<br>62. Bitirme projesi |
| **İleri konular** | 63. Yaklaşık ve hazır cevaplar<br>64. MODEL: satırlar arasında formül<br>65. Tablolar arası kural: assertion<br>66. Kuyruklar<br>67. Çalışan sistemi durdurmadan değiştirmek<br>68. Şemayı sürümlemek: Liquibase ve Flyway<br>69. APEX: veritabanından web uygulaması |
<!-- /bölümler -->

Bu bölümler **Oracle AI Database 26ai Free** ile yazıldı. Yeni sürümlerde gelen özelliklerin yanında hangi sürümde geldiği yazar, böylece iş yerinde eski bir Oracle kullanıyorsan neyin çalışmayacağını bilirsin. En sık takılacağın farklar ve eskisinde ne yazacağın 0. bölümün sonundaki tabloda.

### PostgreSQL

Bölüm numaraları Oracle'dakiyle aynı, bu yüzden arada boşluk var. PostgreSQL hâli olmayan bölümü açarsan sayfa bunu ve nedenini söyler.

<!-- bölümler: postgresql -->
| Kısım | Bölümler |
|---|---|
| **Başlangıç** | 0. Kurulum: PostgreSQL, DBeaver ve örnek veri<br>1. Veritabanının içine ilk bakış |
| **Tek tablodan okumak** | 2. SELECT: hangi sütunlar?<br>3. WHERE, AND, OR: hangi satırlar?<br>4. NULL: bilinmeyen değer<br>5. ORDER BY ve LIMIT: sırala, ilkleri al<br>6. Metin ve sayı fonksiyonları<br>7. Tarih ve zaman<br>8. CASE WHEN: satıra göre karar vermek |
| **Tabloları ve sorguları birleştirmek** | 9. GROUP BY ve HAVING<br>10. INNER JOIN: iki tabloyu yan yana getirmek<br>11. LEFT JOIN: eşi olmayanı da tutmak<br>12. İç içe SELECT: önce içteki çalışır<br>13. İç içe SELECT: her satır için yeniden<br>14. WITH: iç içeyi yukarıdan aşağı yazmak<br>15. UNION, INTERSECT, EXCEPT: sonuçları alt alta koymak<br>16. Uzun bir sorguyu sökmek |
| **Analiz sorguları** | 17. Pencere fonksiyonları: sıra numarası ve toplam<br>18. Pencere fonksiyonları: önceki satır ve çerçeve<br>19. ROLLUP, FILTER, STRING_AGG: rapor biçimleri<br>70. Çok katlı sorgular: o tarihte geçerli kayıt<br>20. Hiyerarşi: ağaç gibi veriyi gezmek<br>21. Düzenli ifadeler: metinde desen aramak<br>22. JSON ve XML |
| **Veriyi değiştirmek ve tablo kurmak** | 24. INSERT, UPDATE, DELETE<br>25. MERGE: varsa güncelle, yoksa ekle<br>26. Transaction ve kilit<br>27. Tablo kurmak: veri tipleri ve kurallar<br>28. Tabloyu değiştirmek, numara üretmek, hesaplanan sütun<br>29. View ve materialized view<br>30. Veri sözlüğü: veritabanına kendini sormak |
<!-- /bölümler -->

Bu bölümler **PostgreSQL 19** ile yazıldı. Oracle'dan geliyorsan en çok takılacağın farklar 0. bölümdeki tabloda.

### SQL Server

Bölüm numaraları burada da Oracle'dakiyle aynı.

<!-- bölümler: sqlserver -->
| Kısım | Bölümler |
|---|---|
| **Başlangıç** | 0. Kurulum: SQL Server, DBeaver ve örnek veri<br>1. Veritabanının içine ilk bakış |
| **Tek tablodan okumak** | 2. SELECT: hangi sütunlar?<br>3. WHERE, AND, OR: hangi satırlar?<br>4. NULL: bilinmeyen değer<br>5. ORDER BY ve TOP: sırala, ilkleri al<br>6. Metin ve sayı fonksiyonları<br>7. Tarih ve zaman<br>8. CASE WHEN: satıra göre karar vermek |
| **Tabloları ve sorguları birleştirmek** | 9. GROUP BY ve HAVING<br>10. INNER JOIN: iki tabloyu yan yana getirmek<br>11. LEFT JOIN: eşi olmayanı da tutmak<br>12. İç içe SELECT: önce içteki çalışır<br>13. İç içe SELECT: her satır için yeniden<br>14. WITH: iç içeyi yukarıdan aşağı yazmak<br>15. UNION, INTERSECT, EXCEPT: sonuçları alt alta koymak<br>16. Uzun bir sorguyu sökmek |
| **Analiz sorguları** | 17. Pencere fonksiyonları: sıra numarası ve toplam<br>18. Pencere fonksiyonları: önceki satır ve çerçeve<br>19. ROLLUP, PIVOT, STRING_AGG: rapor biçimleri<br>70. Çok katlı sorgular: o tarihte geçerli kayıt<br>20. Hiyerarşi: ağaç gibi veriyi gezmek<br>21. Düzenli ifadeler: metinde desen aramak<br>22. JSON ve XML |
| **Veriyi değiştirmek ve tablo kurmak** | 24. INSERT, UPDATE, DELETE<br>25. MERGE: varsa güncelle, yoksa ekle<br>26. Transaction ve kilit<br>27. Tablo kurmak: veri tipleri ve kurallar<br>28. Tabloyu değiştirmek, numara üretmek, hesaplanan sütun<br>29. View ve indexed view<br>30. Veri sözlüğü: veritabanına kendini sormak |
<!-- /bölümler -->

Bu bölümler **SQL Server 2025** ile yazıldı. Yeni sürümlerde gelen özelliklerin yanında hangi sürümde geldiği yazar. Oracle'dan geliyorsan en çok takılacağın farklar 0. bölümdeki tabloda.

### MySQL

Bölüm numaraları burada da Oracle'dakiyle aynı.

<!-- bölümler: mysql -->
| Kısım | Bölümler |
|---|---|
| **Başlangıç** | 0. Kurulum: MySQL, DBeaver ve örnek veri<br>1. Veritabanının içine ilk bakış |
| **Tek tablodan okumak** | 2. SELECT: hangi sütunlar?<br>3. WHERE, AND, OR: hangi satırlar?<br>4. NULL: bilinmeyen değer<br>5. ORDER BY ve LIMIT: sırala, ilkleri al<br>6. Metin ve sayı fonksiyonları<br>7. Tarih ve zaman<br>8. CASE WHEN: satıra göre karar vermek |
| **Tabloları ve sorguları birleştirmek** | 9. GROUP BY ve HAVING<br>10. INNER JOIN: iki tabloyu yan yana getirmek<br>11. LEFT JOIN: eşi olmayanı da tutmak<br>12. İç içe SELECT: önce içteki çalışır<br>13. İç içe SELECT: her satır için yeniden<br>14. WITH: iç içeyi yukarıdan aşağı yazmak<br>15. UNION, INTERSECT, EXCEPT: sonuçları alt alta koymak<br>16. Uzun bir sorguyu sökmek |
| **Analiz sorguları** | 17. Pencere fonksiyonları: sıra numarası ve toplam<br>18. Pencere fonksiyonları: önceki satır ve çerçeve<br>19. ROLLUP, GROUP_CONCAT: rapor biçimleri<br>70. Çok katlı sorgular: o tarihte geçerli kayıt<br>20. Hiyerarşi: ağaç gibi veriyi gezmek<br>21. Düzenli ifadeler: metinde desen aramak<br>22. JSON ve XML |
| **Veriyi değiştirmek ve tablo kurmak** | 24. INSERT, UPDATE, DELETE<br>25. Varsa güncelle, yoksa ekle<br>26. Transaction ve kilit<br>27. Tablo kurmak: veri tipleri ve kurallar<br>28. Tabloyu değiştirmek, numara üretmek, hesaplanan sütun<br>29. View ve özet tablo<br>30. Veri sözlüğü: veritabanına kendini sormak |
<!-- /bölümler -->

Bu bölümler **MySQL 9.7** ile yazıldı. MySQL'de karşılığı olmayan özellikler (`MERGE`, `SEQUENCE`, materialized view gibi) yerine ne kullanıldığı kendi bölümünde yazar. Oracle'dan geliyorsan en çok takılacağın farklar 0. bölümdeki tabloda.

## Ne denendi, ne denenmedi

- Yeni sözlük örnekleri için PostgreSQL 19 ve MySQL 9.7 üzerinde sorgular çalıştırıldı. SQL Server ve Oracle sözlük örneklerinde söz dizimi kontrolü yapıldı.
- Derslerdeki sonuçlar elle yazılmadı. Sorgular, PL/SQL kodları, alıştırmaların çözümleri ve bilerek yanlış yazılmış cevaplar gerçek bir Oracle 26ai, PostgreSQL 19, SQL Server 2025 (Developer, Linux) ve MySQL 9.7 üzerinde çalıştırıldı, sonuçlar oradan alındı. .NET, Java ve Python programları da çalıştırıldı.
- Dört Docker kurulumu da baştan sona denendi. Oracle'da yedek (53) ile metin arama ve konum (60) bölümleri daha büyük olan tam kurulumu ister: `docker compose --profile tam up -d tam`.
- Şunlar yalnızca anlatıldı, çalıştırılmadı: RAC ve Data Guard (56), ağ ve disk şifreleme (55), ORDS ile MongoDB bağlantısı (57), veritabanının içinde metinden vektör üretmek (58), Flyway ve Liquibase (68), APEX ekranları (69). Çoğu birden fazla sunucu ya da ayrı bir kurulum ister. 68 ve 69'daki SQL ve PL/SQL ise çalıştırıldı.
- DBeaver adımları dört veritabanıyla da, 26.3.1 sürümünde Linux'ta denendi: bağlantı, dosya açma, alıştırma çözme ve kontrol. Oracle'da personel verisinin iki bölümü (71 ve 72) da orada denendi, 14 çözümün hepsi doğru çıktı. İleri performans bölümleri (73-76) de öyle: 21 çözümün hepsi doğru çıktı, örnekler hatasız çalıştı. SQL Server'da ve MySQL'de 127 çözümün hepsi ve bölümlerdeki örnekler çalıştı; bilerek hata verenler ile iki ayrı bağlantı isteyenler orada denenmedi, sunucuda denendi.
- Windows'a doğrudan Oracle, PostgreSQL, SQL Server ve MySQL kurma adımları kendi belgelerinden yazıldı, gerçek bir Windows'ta denenmedi.

Bir adım sende farklıysa ya da bir soru yanlış değerlendirildiyse [buradan haber ver](https://github.com/Teknoloji-Filozoflari/SQL-Atlasi/issues/new/choose). Form hangi bölüm, hangi komut ve hangi hata olduğunu sorar.

## Katkı

Oracle içeriği `icerik/`, PostgreSQL içeriği `postgresql/icerik/`, SQL Server içeriği `sqlserver/icerik/`, MySQL içeriği `mysql/icerik/` klasöründe düz metin olarak duruyor. Bir bölümü değiştirdikten sonra:

```
docker compose up -d
python3 -m venv .venv && . .venv/bin/activate     # Windows'ta: .venv\Scripts\activate
python3 -m pip install oracledb
python3 araclar/calistir.py 12     # 12. bölümün sorgularını Oracle'da çalıştırır, sonuçları kaydeder
python3 araclar/uret.py            # index.html, kurulum ve alıştırma dosyalarını yeniden üretir
```

**`calistir.py` her seferinde `ogren` kullanıcısının bütün tablolarını siler ve örnek veriyi yeniden kurar.** Kendi açtığın tablolar ve çözdüğün soruların kaydı da gider. Neyin silineceğini söyler ve önce sorar. Sormasın istersen `--evet` ekle.

- **53 ve 60:** tam kurulum ister, `docker compose --profile tam up -d tam`.
- **61:** .NET 10 SDK, Java (21 ile denendi) ve Oracle'ın Java sürücüsü (`ojdbc11.jar`) ister. Sürücünün yolunu `ATLAS_OJDBC` ile ver.
- **Alıştırma yazdıysan:** `python3 araclar/saglamlik.py 12`, çözümleri küçük küçük bozup kontrolün yakalayıp yakalamadığına bakar.

PostgreSQL bölümlerinde aynı komutlara `--vt=postgresql` ekle:

```
docker compose -f postgresql/docker-compose.yml up -d
python3 -m pip install "psycopg[binary]"
python3 araclar/calistir.py --vt=postgresql 12
python3 araclar/uret.py
```

SQL Server bölümlerinde `--vt=sqlserver` ekle. Önce `sqlserver/docker-compose.yml` dosyasının başındaki lisans adımını yap:

```
docker compose -f sqlserver/docker-compose.yml up -d
python3 -m pip install pymssql
python3 araclar/calistir.py --vt=sqlserver 12
python3 araclar/uret.py
```

MySQL bölümlerinde `--vt=mysql` ekle:

```
docker compose -f mysql/docker-compose.yml up -d
python3 -m pip install "pymysql[rsa]"
python3 araclar/calistir.py --vt=mysql 12
python3 araclar/uret.py
```

Yeni bir veritabanı `proje.json`'daki `veritabanlari` listesine bir satır, kendi klasörü (`icerik/`, `kaynak/`, `kurulum/`) ve `araclar/` içinde bir sürücü dosyasıyla eklenir. `araclar/surucu_postgresql.py` örnek alınabilir.

`index.html`, `2-leylek.sql` dosyaları, `alistirmalar/` klasörleri ve bu sayfadaki bölüm listeleri üretilen dosyalardır, elle değiştirme. Gönderdiğin her değişiklikte GitHub bunların kaynakla aynı olduğuna bakar.

## Lisans

SQL Atlası [MIT lisanslıdır](LICENSE). Kullanabilir, değiştirebilir, kendi çalışmana katabilirsin. Tek şart, telif satırını ve lisans metnini kopyanın yanında tutman.

Yazı tiplerinin lisansı ayrı: Atkinson Hyperlegible Next ve Mono, SIL Open Font License ile gelir, metni `araclar/sayfa/yazi/OFL.txt` dosyasında. Oracle, MySQL, PostgreSQL, Microsoft SQL Server ve DBeaver kendi sahiplerinin markalarıdır, bu çalışmanın onlarla bir bağı yoktur.
