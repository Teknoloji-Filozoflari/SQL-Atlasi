---
no: 0
ad: Kurulum: MySQL, DBeaver ve örnek veri
kisim: 0
ozet: Kendi bilgisayarına ücretsiz MySQL kurar, DBeaver ile bağlanır, örnek kargo şirketini yüklersin. Windows ve Linux için ayrı ayrı.
---
Bu sayfa her şeyi gösterir ama öğrenme asıl DBeaver'da yazınca olur. Kurulumu bir kere yapacaksın.

Şu an **MySQL** seçili. Üstteki kutudan başka bir veritabanına geçersen bütün örnekler, alıştırmalar ve bu kurulum sayfası da ona göre değişir. Her veritabanının "Çözdüm" işaretleri ayrı tutulur.

> [!dikkat] İş yerindeki veritabanında çalışma
> Buradaki alıştırmalar tablo oluşturur, siler, veri değiştirir. Hepsini kendi bilgisayarındaki MySQL'de yap.

## 1. SQL Atlası'nı indir

Bu sayfayı okumak için bir şey indirmen gerekmez, [web adresinden](https://teknoloji-filozoflari.github.io/SQL-Atlasi/) de açılır. Alıştırmaları çözmek için dosyalar gerekir: örnek veri ve cevap denetleyicisi onların içinde.

[GitHub sayfasında](https://github.com/Teknoloji-Filozoflari/SQL-Atlasi) yeşil **Code** düğmesine bas, **Download ZIP** seç ve bir klasöre aç. Git kullanıyorsan `git clone` da olur. MySQL için şunlar lazım:

| Dosya | Ne işe yarar |
|---|---|
| `index.html` | Şu an okuduğun sayfa. İnternetsiz de açılır |
| `mysql/kurulum/` | Çalışacağın kullanıcıyı, örnek tabloları ve cevap denetleyicisini yükleyen dosyalar |
| `mysql/alistirmalar/` | Bölüm bölüm alıştırma dosyaları |

Üst klasördeki `kurulum/` ve `alistirmalar/` Oracle içindir, MySQL'de çalışmaz.

"Çözdüm" işaretlerin tarayıcında saklanır. Web adresi ile indirdiğin `index.html` bunları ayrı ayrı tutar, o yüzden hep aynısını aç. Değiştirmek istersen ana sayfadaki **İlerlemeni başka bilgisayara taşı** bölümü işaretlerini öbürüne geçirir.

## 2. MySQL'i kur

Sayfa **MySQL 9.7** ile yazıldı. Ücretsiz sürümünün adı **MySQL Community Server**. İki yoldan birini izle.

### Windows'a doğrudan kurmak

1. [MySQL'in indirme sayfasını](https://dev.mysql.com/downloads/mysql/) aç. Sürüm kutusundan yanında **LTS** yazan **9.7**'yi, işletim sisteminden **Microsoft Windows**'u seç, **MSI Installer** satırındaki dosyayı indir. Hesap açman istenirse gerek yok, altta indirmeyi hesapsız başlatan küçük bir bağlantı var.
2. Dosyayı çalıştır. "Microsoft Visual C++ Redistributable" eksik derse önce onu Microsoft'un sitesinden kur, sonra yeniden dene.
3. Kurulum bitince **MySQL Configurator** açılır. Port `3306` kalsın. **root** kullanıcısı için bir parola ister: root yöneticidir, parolayı bir yere yaz, 3. adımda lazım. Öteki ekranlarda bir şey değiştirmen gerekmez, MySQL Windows ile birlikte kendiliğinden açılır.

### Docker ile kurmak (Linux, Windows, Mac)

Docker kuruluysa SQL Atlası klasöründe tek komut yeter. Kullanıcıyı ve örnek veriyi de kendisi yükler, 3. adımı atlarsın:

```metin
docker compose -f mysql/docker-compose.yml up -d
```

İlk seferde MySQL'i indirir. `docker compose -f mysql/docker-compose.yml logs -f` yazıp **SQL Atlası hazır** satırını bekle, sonra Ctrl+C ile günlükten çık. Bu yolda root parolası `atlas`. Öbür veritabanlarını da Docker'da kurduysan hepsi yan yana çalışır, birbirine karışmaz.

> [!dikkat] "address already in use" ya da "port is already allocated" derse
> 3306 portunu başka bir MySQL ya da MariaDB kullanıyordur. Başka bir port ver, DBeaver'da da Port alanına onu yaz:
>
> - **Linux, Mac:** `ATLAS_MYSQL_PORT=3307 docker compose -f mysql/docker-compose.yml up -d`
> - **Windows PowerShell:** önce `$env:ATLAS_MYSQL_PORT=3307`, sonra yukarıdaki komut
> - **Windows Komut İstemi:** önce `set ATLAS_MYSQL_PORT=3307`, sonra yukarıdaki komut

Sonraki günlerde aynı klasörde şunlar yeter. Üçü de `docker compose -f mysql/docker-compose.yml` ile başlar:

| Sonuna yaz | Ne yapar |
|---|---|
| `stop` | MySQL'i kapatır, veri kalır |
| `start` | Yeniden açar. Bilgisayarı kapatıp açtıktan sonra da bunu yaz |
| `down -v` | Her şeyi siler: tablolar, yazdıkların, çözdüğün soruların kaydı. Geri gelmez |

### Linux'a doğrudan kurmak

Dağıtımının deposundaki `mysql` paketi çoğu zaman eskidir, bazılarında yerine **MariaDB** gelir. MariaDB MySQL'den ayrılmış başka bir üründür, buradaki alıştırmaların bir kısmı onda çalışmaz. Kısa yol Docker. Doğrudan kurmak istersen MySQL'in kendi [apt](https://dev.mysql.com/downloads/repo/apt/) ya da [yum](https://dev.mysql.com/downloads/repo/yum/) deposunu kullan, 9.7 LTS'i seç.

## 3. Kullanıcıyı ve veriyi yükle

**Docker yolunu seçtiysen bu adımı geç**, veri yüklendi bile.

MySQL'i doğrudan kurduysan bunu DBeaver ile değil, MySQL ile gelen `mysql` programıyla yaparsın. Tek komut `ogren` adında bir kullanıcı açar (parolası da `ogren`), `atlas` adlı veritabanını kurar, tabloları, veriyi ve cevap denetleyicisini yükler.

**Windows:** Başlat menüsünden **Komut İstemi**'ni aç. `cd` satırına SQL Atlası'nı açtığın klasörü yaz, içinde `mysql` klasörü görünmeli:

```metin
cd C:\Users\KULLANICI\Downloads\SQL-Atlasi-main
"C:\Program Files\MySQL\MySQL Server 9.7\bin\mysql" -u root -p --default-character-set=utf8mb4 --commands -e "source mysql/kurulum/yukle.sql"
```

**Linux:** SQL Atlası klasöründe:

```metin
sudo mysql --default-character-set=utf8mb4 --commands -e "source mysql/kurulum/yukle.sql"
```

Linux'ta kurulum sana bir root parolası sorduysa komutu `mysql -u root -p` diye başlat. Parolayı yazarken ekranda bir şey görünmez. Sonunda **Kurulum tamam** ile başlayan satırı görürsen iş bitti. Türkçe harfler o satırda bozuk görünebilir, tablolara doğru yazılır.

> [!bilgi] "unknown option '--commands'" derse
> Sürümün 9.7'den eski. O sürümlerde bu seçeneğe gerek yoktur, komuttan `--commands` sözünü sil. Yenilerde silme: `source` ancak onunla çalışır.

> [!bilgi] Komut neyi değiştirir?
> `ogren` kullanıcısını ve `atlas` veritabanını ekler. Sunucunda saat dilimi listesi boşsa (Windows'ta öyle gelir) [[7]]. bölümde kullanılan dört bölgeyi de ona yazar. Başka veritabanlarına dokunmaz.

## 4. DBeaver'ı kur ve bağlan

[dbeaver.io](https://dbeaver.io/download/) adresinden **DBeaver Community** sürümünü indir. Windows'ta kurulum dosyası, Linux'ta `.deb`, `.rpm`, Flatpak ya da Snap var.

DBeaver'ın menüleri İngilizce, Türkçe dil seçeneği yok. O yüzden düğme adlarını olduğu gibi yazıyorum.

İlk açılışta **Product Configuration** diye bir ayar penceresi gelebilir. Sayfaları **Next** ile geç, son sayfada **Apply** de. Kullanım verisi göndermek istemezsen o sayfada **Do not share anonymous usage statistics** seçeneğini işaretle.

**Database** menüsünden **New Database Connection**, listeden **MySQL** seç, **Next** de. Karşına **Select a driver** ekranı gelir. İlki, yalnızca **MySQL** yazanı seçili kalsın, yine **Next** de. Sonra şunları yaz (**Username** alanında hazır gelen `root` yazısını sil):

| Alan | Değer |
|---|---|
| Server Host | `localhost` |
| Port | `3306` |
| Database | `atlas` |
| Username | `ogren` |
| Password | `ogren` |

Sonra **Driver properties** sekmesine geç, `allowPublicKeyRetrieval` satırını bul. Yanındaki `false` değerine tıkla, `true` yaz, Enter'a bas. DBeaver bu sırada sürücü indirmek isterse **Download** de. MySQL parolayı şifreli ister, bu ayar DBeaver'ın şifreleme anahtarını sunucudan almasına izin verir. Kendi bilgisayarında bunda sakınca yok.

**Test Connection** düğmesine bas. Sürücü daha inmediyse burada sorar, yine **Download** de. **Connected** yazısını görünce **Finish** ile bitir. Hep bu bağlantıyla çalışacaksın.

Soldaki listede bağlantıya tıkla, F2'ye bas, adını `ATLAS` yap.

Bağlanamıyorsan ya da komut çalışmıyorsa hataya bak:

| Hata | Nedeni |
|---|---|
| `Public Key Retrieval is not allowed` | Yukarıdaki `allowPublicKeyRetrieval` ayarı `true` değil |
| `Communications link failure` | O adreste MySQL yok. Kapalıdır ya da port yanlıştır. Docker'da `start` komutunu yaz |
| `Access denied for user 'ogren'` | Parola yanlış ya da 3. adım yapılmadı. Bilgisayarında başka bir MySQL daha varsa ona bağlanıyor da olabilirsin, portu kontrol et |
| `Unknown database '...'` | Database alanındaki ad yanlış. `atlas` yaz |
| `No database selected` | Bağlantının Database alanı boş kalmış. `atlas` yaz |
| `No active connection` | Açtığın dosya bir bağlantıya bağlı değil. Ctrl+9'a bas, `ATLAS` seç |

> [!bilgi] MySQL Workbench kullanıyorsan
> Workbench, MySQL'in kendi programıdır. İş yerinde onu görebilirsin. Buradaki her şey onda da yazılır, imlecin olduğu komutu orada da Ctrl+Enter çalıştırır.

## 5. Çalıştığını gör

Bağlantında yeni bir SQL sayfası aç (**SQL Editor**, **New SQL Editor**), aşağıdakini yapıştır, imleç üstündeyken **Ctrl+Enter**'a bas:

```sql satir=4
SELECT sube_id, ad, sehir
FROM   sube
ORDER  BY sube_id;
```

DBeaver'da en çok kullanacağın üç tuş:

| Tuş | Ne yapar |
|---|---|
| Ctrl+Enter | İmlecin olduğu komutu çalıştırır. Bir parça seçiliyse sadece onu |
| Alt+X | Dosyanın tamamını, bir parça seçiliyse yalnızca onu sırayla çalıştırır |
| Ctrl+\ | Ctrl+Enter ile aynı, ama sonucu yeni sekmede açar. İki sonucu karşılaştırırken işe yarar |

> [!dikkat] Komutun ortasında boş satır bırakma
> DBeaver boş satırı komutun sonu sayar. `FROM` ile `WHERE` arasında boş satır varsa yalnızca üst yarısı çalışır, hata da çıkmaz: şartın yokmuş gibi fazla satır gelir.

`DROP` ile başlayan ya da `WHERE` yazmadığın bir `UPDATE` ve `DELETE` komutunda DBeaver "emin misin?" diye sorar. Hazırlık komutlarında **OK**, birkaçını birden çalıştırıyorsan **Yes To All** de. Yandaki **Output** bölmesinde çıkan `Unknown table` satırları hata değildir, silinecek eski tablo olmadığını söyler.

`mysql/alistirmalar/` klasöründeki bir dosyayı **File**, **Open File** ile açarsın. **Choose file action** diye bir soru çıkarsa seçili olanı değiştirme, **OK** de. Dosya bağlantısız açılır: Ctrl+9'a basıp `ATLAS` seç, üstteki araç çubuğunda adı görünsün.

## Cevabını kontrol etmek

Her bölümün sonunda alıştırma var. Çözümünü `cevap` adında bir görünüm olarak kaydeder, sonra MySQL'e "doğru mu?" diye sorarsın. `CALL`, sunucuda hazır duran bir işi çağırır. İkisi de Ctrl+Enter ile çalışır. Hemen dene:

```alistirma 0.1 İlk kontrol
Örnek veride kaç kargo olduğunu tek sayı olarak getir. Sütunun adı `adet` olsun. Bu sefer cevabı veriyorum, olduğu gibi yaz.
baslangic:
CREATE OR REPLACE VIEW cevap AS
SELECT COUNT(*) AS adet
FROM   gonderi
;
cozum:
SELECT COUNT(*) AS adet
FROM   gonderi;
yanlis: Bu, kargoların kendisi. Kaç tane oldukları isteniyor, `COUNT(*)` yaz.
SELECT * FROM gonderi
```

Doğruysa `DOĞRU` yazar. Yanlışsa neyin farklı olduğunu söyler: fazla ya da eksik satır, yanlış sıra, eksik sütun. Tanıdığı bir hataysa nedenini de yazar. Örneğin şöyle:

```sql ad="Yanlış bir cevap kaydedelim"
CREATE OR REPLACE VIEW cevap AS
SELECT COUNT(*) AS adet
FROM   odeme;
```

```sql
CALL kontrol('0.1');
```

> [!dikkat] Cevabı kaydederken "Duplicate column name" çıkarsa
> İki sütunun adı aynı olmuş. En sık, birleştirdiğin iki tablonun ikisinden de `ad` seçince olur. `cevap` görünümünde her sütunun adı ayrı olmalı, birine `AS` ile başka ad ver.

Hangi bölümde kaç soru çözdüğünü görmek için:

```sql satir=3
SELECT * FROM ilerleme;
```

## Veriyi ilk haline döndürmek

Alıştırmalarda tabloları bozmaktan korkma. Tek komut örnek tabloları ilk haline döndürür, çözdüğün soruların kaydı kalır. DBeaver'da `COMMIT` ya da `ROLLBACK` demediğin bir değişiklik varsa önce onu bitir, yoksa komut onu bekler.

**Docker** kullanıyorsan:

```metin
docker exec sql-atlasi-mysql bash /atlas/docker/yukle.sh
```

**Docker kullanmıyorsan** 3. adımdaki komutu yeniden yaz.

SQL Atlası'nın yeni sürümünü indirdiğinde de yol aynı: yeni klasörde önce, Docker kullanıyorsan `up -d` komutunu, sonra bu komutu yaz. Yeni sorular yüklenir, çözdüklerinin kaydı kaybolmaz.

## Oracle'dan geliyorsan

İkisinin de SQL'i aynı standarttan gelir, çoğu sorgu olduğu gibi çalışır. En çok takılacağın farklar:

| Oracle'da | MySQL'de | Bölüm |
|---|---|---|
| Boş metin `''` ile NULL aynıdır | Ayrı şeylerdir | [[4]] |
| `NVL(x, 0)` | `IFNULL(x, 0)` ya da `COALESCE(x, 0)` | [[4]] |
| `ad \|\| soyad` | `CONCAT(ad, soyad)`. `\|\|` MySQL'de "veya" demektir | [[2]] |
| `'Kurye'` ile `'KURYE'` farklıdır | Aynı sayılır, büyük küçük harfe bakılmaz | [[3]] |
| `FETCH FIRST 5 ROWS ONLY` | `LIMIT 5` | [[5]] |
| Artan sırada NULL sonda | NULL **başta**, `NULLS LAST` yazımı da yok | [[5]] |
| `DATE` saat de tutar | `date` yalnızca gündür, saat için `datetime` | [[7]] |
| `SYSDATE` | `CURRENT_DATE`, `NOW()` | [[7]] |
| İki tarihi çıkarınca gün sayısı | Anlamsız bir sayı çıkar, `DATEDIFF(a, b)` kullan | [[7]] |
| `LISTAGG` | `GROUP_CONCAT` | [[9]] |
| `MINUS` | `EXCEPT` | [[15]] |
| `CONNECT BY` | `WITH RECURSIVE` | [[20]] |
| `MERGE` | `INSERT ... ON DUPLICATE KEY UPDATE` | [[25]] |
| `SEQUENCE` | Yok, sütuna `AUTO_INCREMENT` | [[28]] |
| Materialized view | Yok, elle doldurulan tablo | [[29]] |

## Sürümün daha eskiyse

Bağlı olduğun MySQL'in sürümünü şu sorgu söyler:

```sql
SELECT VERSION() AS surum;
```

Sayfa yalnızca 9.7 ile denendi. `WITH` ve pencere fonksiyonları ([[14]], [[18]]) 8.0'dan önce yoktu, `INTERSECT` ve `EXCEPT` ([[15]]) ise 8.0.31 ile geldi. 8.0'dan eskisinde cevap kontrolü de çalışmaz.

Sonuçta `MariaDB` yazıyorsa bağlandığın yer MySQL değil, ondan ayrılmış bir akrabası. Günlük sorguların çoğu aynıdır ama bu sayfa onunla denenmedi.
