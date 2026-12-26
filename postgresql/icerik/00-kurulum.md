---
no: 0
ad: Kurulum: PostgreSQL, DBeaver ve örnek veri
kisim: 0
ozet: Kendi bilgisayarına ücretsiz PostgreSQL kurar, DBeaver ile bağlanır, örnek kargo şirketini yüklersin. Windows ve Linux için ayrı ayrı.
---
Bu sayfa her şeyi gösterir ama öğrenme asıl DBeaver'da yazınca olur. Kurulumu bir kere yapacaksın.

Şu an **PostgreSQL** seçili. Üstteki kutudan Oracle'a geçersen bütün örnekler, alıştırmalar ve bu kurulum sayfası da ona göre değişir. İkisinin "Çözdüm" işaretleri ayrı tutulur.

> [!dikkat] İş yerindeki veritabanında çalışma
> Buradaki alıştırmalar tablo oluşturur, siler, veri değiştirir. Hepsini kendi bilgisayarındaki PostgreSQL'de yap.

## 1. SQL Atlası'nı indir

Bu sayfayı okumak için bir şey indirmen gerekmez, [web adresinden](https://teknoloji-filozoflari.github.io/SQL-Atlasi/) de açılır. Alıştırmaları çözmek için dosyalar gerekir: örnek veri ve cevap denetleyicisi onların içinde.

[GitHub sayfasında](https://github.com/Teknoloji-Filozoflari/SQL-Atlasi) yeşil **Code** düğmesine bas, **Download ZIP** seç ve bir klasöre aç. Git kullanıyorsan `git clone` da olur. PostgreSQL için şunlar lazım:

| Dosya | Ne işe yarar |
|---|---|
| `index.html` | Şu an okuduğun sayfa. İnternetsiz de açılır |
| `postgresql/kurulum/` | Çalışacağın kullanıcıyı, örnek tabloları ve cevap denetleyicisini yükleyen dosyalar |
| `postgresql/alistirmalar/` | Bölüm bölüm alıştırma dosyaları |

Üst klasördeki `kurulum/` ve `alistirmalar/` Oracle içindir, PostgreSQL'de çalışmaz.

"Çözdüm" işaretlerin tarayıcında saklanır. Web adresi ile indirdiğin `index.html` bunları ayrı ayrı tutar, o yüzden hep aynısını aç. Değiştirmek istersen ana sayfadaki **İlerlemeni başka bilgisayara taşı** bölümü işaretlerini öbürüne geçirir.

## 2. PostgreSQL'i kur

Sayfa **PostgreSQL 19** ile yazıldı. Ücretsizdir, veri sınırı yoktur. İki yoldan birini seç.

### Windows'a doğrudan kurmak

1. [postgresql.org'un Windows sayfasından](https://www.postgresql.org/download/windows/) kurulum programına git, 19 sürümünün Windows x86-64 dosyasını indir.
2. Dosyayı çalıştır, bileşen listesinde **PostgreSQL Server** ve **Command Line Tools** seçili kalsın. pgAdmin istersen kalsın, burada DBeaver kullanacağız.
3. Senden bir parola ister. Bu, `postgres` adlı yönetici kullanıcının parolası olacak. Bir yere yaz, 3. adımda lazım.
4. Port `5432` gelir. O port doluysa başka bir sayı önerir, not et.
5. Dil (**Locale**) sorusunu olduğu gibi bırak. Türkçe sıralamayı 3. adımda kendi veritabanımıza vereceğiz.
6. En sonda **Stack Builder** açılırsa kapat, gerekmiyor.

PostgreSQL, Windows servisi olarak kendiliğinden açılır.

### Docker ile kurmak (Linux, Windows, Mac)

Docker kuruluysa SQL Atlası klasöründe tek komut yeter. Kullanıcıyı ve örnek veriyi de kendisi yükler, 3. adımı atlarsın:

```metin
docker compose -f postgresql/docker-compose.yml up -d
```

`docker compose -f postgresql/docker-compose.yml logs -f` yazıp **SQL Atlası hazır** satırını bekle, sonra Ctrl+C ile günlükten çık. Bu yolda `postgres` kullanıcısının parolası `atlas`. Oracle'ı da Docker'da kurduysan ikisi yan yana çalışır, birbirine karışmaz.

> [!dikkat] "address already in use" ya da "port is already allocated" derse
> 5432 portunu başka bir PostgreSQL kullanıyordur. SQL Atlası'nı 5433 portunda aç, DBeaver'da da Port alanına `5433` yaz:
> - **Linux, Mac:** `ATLAS_PG_PORT=5433 docker compose -f postgresql/docker-compose.yml up -d`
> - **Windows PowerShell:** `$env:ATLAS_PG_PORT=5433; docker compose -f postgresql/docker-compose.yml up -d`
> - **Windows Komut İstemi:** `set ATLAS_PG_PORT=5433&& docker compose -f postgresql/docker-compose.yml up -d`

Sonraki günlerde aynı klasörde şunlar yeter. Üçü de `docker compose -f postgresql/docker-compose.yml` ile başlar:

| Sonuna yaz | Ne yapar |
|---|---|
| `stop` | PostgreSQL'i kapatır, veri kalır |
| `start` | Yeniden açar. Bilgisayarı kapatıp açtıktan sonra da bunu yaz |
| `down -v` | Her şeyi siler: tablolar, yazdıkların, çözdüğün soruların kaydı. Geri gelmez |

### Linux'a doğrudan kurmak

Dağıtımının paketi genelde daha eski bir sürümdür. 19 için [postgresql.org'un Linux sayfasında](https://www.postgresql.org/download/linux/) dağıtımını seç, oradaki komutları uygula. Sonra `postgres` kullanıcısına bir parola ver, 3. adımda soracak:

```metin
sudo -u postgres psql -c "\password postgres"
```

## 3. Kullanıcıyı ve veriyi yükle

**Docker yolunu seçtiysen bu adımı geç**, veri yüklendi bile.

PostgreSQL'i doğrudan kurduysan bunu DBeaver ile değil, PostgreSQL'le gelen `psql` programıyla yaparsın. Tek komut `ogren` adında bir kullanıcı açar (parolası da `ogren`), `atlas` adlı veritabanını kurar, tabloları, veriyi ve cevap denetleyicisini yükler.

**Windows:** Başlat menüsünden **Komut İstemi**'ni aç (PowerShell değil). `cd` satırına SQL Atlası'nı açtığın klasörü yaz, içinde `postgresql` klasörü görünmeli:

```metin
cd C:\Users\KULLANICI\Downloads\SQL-Atlasi-main
"C:\Program Files\PostgreSQL\19\bin\psql" -h localhost -U postgres -f postgresql/kurulum/yukle.sql
```

**Linux:** SQL Atlası klasöründe:

```metin
psql -h localhost -U postgres -f postgresql/kurulum/yukle.sql
```

Kurulumda verdiğin parolayı sorar; yazarken ekranda bir şey görünmez. Sonunda **Kurulum tamam** ile başlayan satırı görürsen iş bitti. Türkçe harfler o satırda bozuk görünebilir, tablolara doğru yazılır. Kurulum sana başka bir port verdiyse komuta `-p 5433` gibi ekle.

> [!bilgi] Bu komut sunucunda neyi değiştirir
> `ogren` kullanıcısını ve `atlas` veritabanını ekler, başka veritabanlarına dokunmaz. `atlas` içine iki küçük olay tetikleyicisi (event trigger) koyar, ne işe yaradıkları aşağıda **Cevabını kontrol etmek** başlığında yazıyor.

## 4. DBeaver'ı kur ve bağlan

[dbeaver.io](https://dbeaver.io/download/) adresinden **DBeaver Community** sürümünü indir. Windows'ta kurulum dosyası, Linux'ta `.deb`, `.rpm`, Flatpak ya da Snap var.

DBeaver'ın menüleri İngilizce, Türkçe dil seçeneği yok. O yüzden düğme adlarını olduğu gibi yazıyorum.

**Database** menüsünden **New Database Connection**, listeden **PostgreSQL** seç. Şunları yaz:

| Alan | Değer |
|---|---|
| Host | `localhost` |
| Port | `5432` |
| Database | `atlas` |
| Username | `ogren` |
| Password | `ogren` |

**Test Connection** düğmesine bas. DBeaver ilk seferde sürücü indirmek ister, **Download** de. **Connected** yazısını görünce **Finish** ile bitir. Hep bu bağlantıyla çalışacaksın.

Soldaki listede bağlantıya tıkla, F2'ye bas, adını `ATLAS` yap.

Bağlanamıyorsan ya da komut çalışmıyorsa hataya bak:

| Hata | Nedeni |
|---|---|
| `Connection to localhost:5432 refused` | O adreste PostgreSQL yok. Kapalıdır ya da port yanlıştır. Docker'da `start` komutunu yaz |
| `database "..." does not exist` | Database alanındaki ad yanlış. `atlas` yaz. O da yok diyorsa 3. adım yarıda kalmıştır, yeniden çalıştır |
| `password authentication failed for user "ogren"` | Parola yanlış. Bilgisayarında başka bir PostgreSQL daha varsa ona bağlanıyor da olabilirsin, portu kontrol et |
| `relation "sube" does not exist` | Yanlış veritabanındasın. `postgres` değil `atlas` olmalı |
| `No active connection` | Açtığın dosya bir bağlantıya bağlı değil. Ctrl+9'a bas, `ATLAS` seç |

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

`DROP` ile başlayan ya da `WHERE` yazmadığın bir `UPDATE` ve `DELETE` komutunda DBeaver "emin misin?" diye sorar. Hazırlık komutlarında **OK**, birkaçını birden çalıştırıyorsan **Yes To All** de.

`postgresql/alistirmalar/` klasöründeki bir dosyayı **File**, **Open File** ile açarsın. **Choose file action** diye bir soru çıkarsa seçili olanı değiştirme, **OK** de. Dosya bağlantısız açılır: Ctrl+9'a basıp `ATLAS` seç, üstteki araç çubuğunda adı görünsün.

## Cevabını kontrol etmek

Her bölümün sonunda alıştırma var. Çözümünü `cevap` adında bir görünüm olarak kaydeder, sonra PostgreSQL'e "doğru mu?" diye sorarsın. İkisi de Ctrl+Enter ile çalışır. Hemen dene:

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
SELECT * FROM kontrol('0.1');
```

> [!dikkat] Cevabı kaydederken "column specified more than once" çıkarsa
> İki sütunun adı aynı olmuş. En sık iki hesaba ad vermeyince olur: PostgreSQL adsız hesapların hepsine `?column?` der. `cevap` görünümünde her sütunun adı ayrı olmalı, hesaplara `AS` ile ad ver.

> [!bilgi] Kendi görünümlerinde CREATE OR REPLACE bu kadar rahat değil
> PostgreSQL normalde sütunları değişen bir görünümü `CREATE OR REPLACE VIEW` ile yenilemene izin vermez. Her soruda `DROP VIEW cevap` yazmayasın diye kurulum, yalnızca adı `cevap` olan görünümü senin yerine silen bir olay tetikleyicisi koydu. Başka adla açtığın görünümlerde gerçek kural işler, onu [[29]]. bölümde görürsün.

Hangi bölümde kaç soru çözdüğünü görmek için:

```sql satir=3
SELECT * FROM ilerleme;
```

## Veriyi ilk haline döndürmek

Alıştırmalarda tabloları bozmaktan korkma. Tek komut örnek tabloları ilk haline döndürür, çözdüğün soruların kaydı kalır. DBeaver'da `COMMIT` ya da `ROLLBACK` demediğin bir değişiklik varsa önce onu bitir, yoksa komut onu bekler.

**Docker** kullanıyorsan:

```metin
docker exec sql-atlasi-postgresql bash /atlas/docker/yukle.sh
```

**Docker kullanmıyorsan** 3. adımdaki komutu yeniden yaz.

SQL Atlası'nın yeni sürümünü indirdiğinde de yol aynı: yeni klasörde önce, Docker kullanıyorsan `up -d` komutunu, sonra bu komutu yaz. Yeni sorular yüklenir, çözdüklerinin kaydı kaybolmaz.

## Oracle'dan geliyorsan

İkisinin de SQL'i aynı standarttan gelir, çoğu sorgu olduğu gibi çalışır. En çok takılacağın farklar:

| Oracle'da | PostgreSQL'de | Bölüm |
|---|---|---|
| Boş metin `''` ile NULL aynıdır | Ayrı şeylerdir | [[4]] |
| `NVL(x, 0)` | `COALESCE(x, 0)` | [[4]] |
| `SELECT ... FROM dual` | `FROM` yazılmaz, `dual` yoktur | [[2]] |
| `5 / 2` sonucu 2,5 | Tam sayılarda sonuç 2 | [[6]] |
| `DATE` saat de tutar | `date` yalnızca gündür, saat için `timestamp` | [[7]] |
| `SYSDATE` | `current_date`, `now()` | [[7]] |
| Artan sırada NULL sonda, azalanda başta | Aynı, ikisinde de böyle | [[5]] |
| `MINUS` | `EXCEPT` | [[15]] |
| `CONNECT BY` | `WITH RECURSIVE` | [[20]] |
| Adlar büyük harfe çevrilir | Adlar küçük harfe çevrilir | [[1]] |
| `CREATE TABLE` kendiliğinden `COMMIT` eder | Geri alınabilir | [[26]] |

## Sürümün daha eskiyse

Bağlı olduğun PostgreSQL'in sürümünü şu sorgu söyler:

```sql
SELECT current_setting('server_version') AS surum;
```

Yanında {17+} gibi bir işaret olan özellikler o sürümle geldi, daha eskisinde hata verir. Sayfadaki sorgular 16, 17 ve 18 sürümlerinde de denendi: işaretsiz olanların hepsi üçünde de çalıştı. 16'dan eskisini denemedim, orada cevap kontrolü çalışmayabilir.
