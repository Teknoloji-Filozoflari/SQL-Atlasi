---
no: 0
ad: Kurulum: SQL Server, DBeaver ve örnek veri
kisim: 0
ozet: Kendi bilgisayarına ücretsiz SQL Server kurar, DBeaver ile bağlanır, örnek kargo şirketini yüklersin. Windows ve Linux için ayrı ayrı.
---
Bu sayfa her şeyi gösterir ama öğrenme asıl DBeaver'da yazınca olur. Kurulumu bir kere yapacaksın.

Şu an **SQL Server** seçili. Üstteki kutudan başka bir veritabanına geçersen bütün örnekler, alıştırmalar ve bu kurulum sayfası da ona göre değişir. Her veritabanının "Çözdüm" işaretleri ayrı tutulur.

> [!dikkat] İş yerindeki veritabanında çalışma
> Buradaki alıştırmalar tablo oluşturur, siler, veri değiştirir. Hepsini kendi bilgisayarındaki SQL Server'da yap.

## 1. SQL Atlası'nı indir

Bu sayfayı okumak için bir şey indirmen gerekmez, [web adresinden](https://teknoloji-filozoflari.github.io/SQL-Atlasi/) de açılır. Alıştırmaları çözmek için dosyalar gerekir: örnek veri ve cevap denetleyicisi onların içinde.

[GitHub sayfasında](https://github.com/Teknoloji-Filozoflari/SQL-Atlasi) yeşil **Code** düğmesine bas, **Download ZIP** seç ve bir klasöre aç. Git kullanıyorsan `git clone` da olur. SQL Server için şunlar lazım:

| Dosya | Ne işe yarar |
|---|---|
| `index.html` | Şu an okuduğun sayfa. İnternetsiz de açılır |
| `sqlserver/kurulum/` | Çalışacağın kullanıcıyı, örnek tabloları ve cevap denetleyicisini yükleyen dosyalar |
| `sqlserver/alistirmalar/` | Bölüm bölüm alıştırma dosyaları |

Üst klasördeki `kurulum/` ve `alistirmalar/` Oracle içindir, SQL Server'da çalışmaz.

"Çözdüm" işaretlerin tarayıcında saklanır. Web adresi ile indirdiğin `index.html` bunları ayrı ayrı tutar, o yüzden hep aynısını aç. Değiştirmek istersen ana sayfadaki **İlerlemeni başka bilgisayara taşı** bölümü işaretlerini öbürüne geçirir.

## 2. SQL Server'ı kur

Sayfa **SQL Server 2025** ile yazıldı. SQL Server ücretli bir üründür, ama öğrenmek için ücretsiz sürümleri var:

| Sürüm | Kime uygun |
|---|---|
| **Developer** | Bütün özellikler açık. Yalnızca geliştirme ve deneme için, gerçek bir uygulamayı çalıştıramazsın |
| **Express** | Küçük uygulamalarda gerçekten de kullanılabilir. Bellek ve veri boyutu sınırlı |

Bu sayfa için **Developer** seç. İki yoldan birini izle.

> [!dikkat] Lisans şartlarını sen kabul edersin
> SQL Server'ı kuran herkes Microsoft'un lisans şartlarını kabul etmiş olur. Windows'ta kurulum programı bunu sorar, Docker'da ise bir dosyaya kendin yazarsın. SQL Atlası senin yerine kabul etmez.

### Windows'a doğrudan kurmak

1. [Microsoft'un indirme sayfasında](https://www.microsoft.com/en-us/sql-server/sql-server-downloads) **Developer** başlığının altındaki **Download Standard Developer edition** düğmesine bas.
2. İnen dosyayı çalıştır, **Basic** seç. Lisans şartlarını okuyup kabul edersen kurulum başlar.
3. Bitince pencerede **Instance Name** yazar. `MSSQLSERVER` ise her şey olağan. Başka bir ad gördüysen not et, 3. adımda lazım.
4. DBeaver'ın bağlanabilmesi için iki ayar gerekiyor. İkisi de kurulumda kapalı gelir, bir kere açarsın:

**Ağ bağlantısı.** Başlat menüsünde **SQL Server 2025 Configuration Manager**'ı aç. **SQL Server Network Configuration** altında **Protocols for MSSQLSERVER** satırına gel, **TCP/IP**'ye sağ tıkla, **Enable** de. Sonra **SQL Server Services** altında **SQL Server (MSSQLSERVER)** satırına sağ tıkla, **Restart** de.

**Parolayla giriş.** SQL Server ilk kurulduğunda yalnızca Windows kullanıcını tanır. Başlat menüsünden **Komut İstemi**'ni **yönetici olarak** aç, şu iki satırı yaz:

```metin
sqlcmd -S localhost -E -C -Q "EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE', N'Software\Microsoft\MSSQLServer\MSSQLServer', N'LoginMode', REG_DWORD, 2"
net stop MSSQLSERVER && net start MSSQLSERVER
```

`sqlcmd` tanınmıyor derse önce `winget install sqlcmd` ile kur, pencereyi kapatıp yeniden aç.

### Docker ile kurmak (Linux, Windows, Mac)

Docker kuruluysa bu yol daha kısa: ağ ve parola ayarı gerekmez, kullanıcıyı ve örnek veriyi de kendisi yükler, 3. adımı atlarsın.

Önce [lisans şartlarını](https://go.microsoft.com/fwlink/?LinkId=746388) oku. Kabul ediyorsan SQL Atlası klasöründe bunu söyleyen dosyayı oluştur:

- **Linux, Mac:** `echo "ACCEPT_EULA=Y" > sqlserver/.env`
- **Windows PowerShell:** `Set-Content sqlserver/.env "ACCEPT_EULA=Y"`

Sonra aynı klasörde başlat:

```metin
docker compose -f sqlserver/docker-compose.yml up -d
```

`docker compose -f sqlserver/docker-compose.yml logs -f` yazıp **SQL Atlası hazır** satırını bekle, sonra Ctrl+C ile günlükten çık. Bu yolda yönetici kullanıcının adı `sa`, parolası `Atlas_2026`. Öbür veritabanlarını da Docker'da kurduysan hepsi yan yana çalışır, birbirine karışmaz.

SQL Server en az 2 GB boş bellek ister. Mac'te Apple işlemci varsa imaj öykünmeyle çalışır, daha yavaş açılır.

> [!dikkat] "address already in use" ya da "port is already allocated" derse
> 1433 portunu başka bir SQL Server kullanıyordur. `sqlserver/.env` dosyasını bir düzenleyicide aç, altına `ATLAS_MSSQL_PORT=1434` satırını ekle, komutu yeniden yaz. DBeaver'da da Port alanına `1434` yaz.

Sonraki günlerde aynı klasörde şunlar yeter. Üçü de `docker compose -f sqlserver/docker-compose.yml` ile başlar:

| Sonuna yaz | Ne yapar |
|---|---|
| `stop` | SQL Server'ı kapatır, veri kalır |
| `start` | Yeniden açar. Bilgisayarı kapatıp açtıktan sonra da bunu yaz |
| `down -v` | Her şeyi siler: tablolar, yazdıkların, çözdüğün soruların kaydı. Geri gelmez |

## 3. Kullanıcıyı ve veriyi yükle

**Docker yolunu seçtiysen bu adımı geç**, veri yüklendi bile.

SQL Server'ı doğrudan kurduysan bunu DBeaver ile değil `sqlcmd` programıyla yaparsın. Tek komut `ogren` adında bir kullanıcı açar (parolası da `ogren`), `atlas` adlı veritabanını kurar, tabloları, veriyi ve cevap denetleyicisini yükler.

**Komut İstemi**'nde `cd` satırına SQL Atlası'nı açtığın klasörü yaz, içinde `sqlserver` klasörü görünmeli:

```metin
cd C:\Users\KULLANICI\Downloads\SQL-Atlasi-main
sqlcmd -S localhost -E -C -f 65001 -i sqlserver/kurulum/yukle.sql
```

Sonunda **Kurulum tamam** ile başlayan satırı görürsen iş bitti. **Instance Name** başka bir ad verdiyse `localhost` yerine `localhost\O_AD` yaz.

> [!bilgi] Komuttaki harfler
> `-E` Windows kullanıcınla bağlanır. `-C` sunucunun kendi ürettiği sertifikaya güvenir, kendi bilgisayarında bunda sakınca yok. `-f 65001` dosyanın Türkçe harflerini doğru okutur. Komut yalnızca `ogren` kullanıcısını ve `atlas` veritabanını ekler, başka veritabanlarına dokunmaz.

## 4. DBeaver'ı kur ve bağlan

[dbeaver.io](https://dbeaver.io/download/) adresinden **DBeaver Community** sürümünü indir. Windows'ta kurulum dosyası, Linux'ta `.deb`, `.rpm`, Flatpak ya da Snap var.

DBeaver'ın menüleri İngilizce, Türkçe dil seçeneği yok. O yüzden düğme adlarını olduğu gibi yazıyorum.

**Database** menüsünden **New Database Connection**, listeden **SQL Server** seç, **Next** de. Karşına **Select a driver** ekranı gelir ve üç ad gösterir. İlki, yalnızca **SQL Server** yazanı seçili kalsın, yine **Next** de. Sonra şunları yaz:

| Alan | Değer |
|---|---|
| Host | `localhost` |
| Port | `1433` |
| Database/Schema | `atlas` |
| Authentication | `SQL Server Authentication` |
| Username | `ogren` |
| Password | `ogren` |
| Trust Server Certificate | işaretli |

**Test Connection** düğmesine bas. DBeaver ilk seferde sürücü indirmek ister, **Download** de. **Connected** yazısını görünce **Finish** ile bitir. Hep bu bağlantıyla çalışacaksın.

Soldaki listede bağlantıya tıkla, F2'ye bas, adını `ATLAS` yap.

Bağlanamıyorsan ya da komut çalışmıyorsa hataya bak:

| Hata | Nedeni |
|---|---|
| `The TCP/IP connection to the host localhost, port 1433 has failed` | O adreste SQL Server yok ya da ağ bağlantısı kapalı. Docker'da `start` komutunu yaz, Windows'ta 2. adımdaki **TCP/IP** ayarına bak |
| `Login failed for user 'ogren'` | Parola yanlış ya da 3. adım yapılmadı. Windows'ta parolayla giriş ayarı da açık olmalı |
| `Cannot open database "..." requested by the login` | Database alanındaki ad yanlış. `atlas` yaz |
| `PKIX path building failed` ya da `certificate` geçen bir hata | **Trust Server Certificate** kutusu işaretli değil |
| `Invalid object name 'sube'` | Yanlış veritabanındasın. `master` değil `atlas` olmalı |
| `Must declare the scalar variable "@..."` | Değişkenli örnek parça parça gitti. Hepsini seç, Ctrl+Enter'a bas |
| `No active connection` | Açtığın dosya bir bağlantıya bağlı değil. Ctrl+9'a bas, `ATLAS` seç |

> [!bilgi] SSMS kullanıyorsan
> SQL Server Management Studio, Microsoft'un kendi programıdır ve yalnızca Windows'ta çalışır. İş yerinde onu görebilirsin. Buradaki her şey onda da yazılır: seçtiğin parçayı çalıştırma tuşu F5'tir.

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

> [!dikkat] `DECLARE @...` ile başlayan parçayı bütün olarak seç
> Adı `@` ile başlayan değişken yalnızca birlikte gönderilen komutlarda yaşar. DBeaver ise `;` gördüğü yerde komutu bölüp ayrı gönderir. Böyle bir örnekte ilk satırdan son satıra kadar hepsini seç, **Ctrl+Enter**'a bas. Seçmezsen ya da Alt+X kullanırsan `Must declare the scalar variable` hatası alırsın.

`DROP` ile başlayan ya da `WHERE` yazmadığın bir `UPDATE` ve `DELETE` komutunda DBeaver "emin misin?" diye sorar. Hazırlık komutlarında **OK**, birkaçını birden çalıştırıyorsan **Yes To All** de.

`sqlserver/alistirmalar/` klasöründeki bir dosyayı **File**, **Open File** ile açarsın. **Choose file action** diye bir soru çıkarsa seçili olanı değiştirme, **OK** de. Dosya bağlantısız açılır: Ctrl+9'a basıp `ATLAS` seç, üstteki araç çubuğunda adı görünsün.

## Cevabını kontrol etmek

Her bölümün sonunda alıştırma var. Çözümünü `cevap` adında bir **prosedür** olarak kaydeder, sonra SQL Server'a "doğru mu?" diye sorarsın. Prosedür, sunucuda adıyla saklanan bir komuttur; `EXEC` onu çalıştırır. İkisi de Ctrl+Enter ile çalışır. Hemen dene:

```alistirma 0.1 İlk kontrol
Örnek veride kaç kargo olduğunu tek sayı olarak getir. Sütunun adı `adet` olsun. Bu sefer cevabı veriyorum, olduğu gibi yaz.
baslangic:
CREATE OR ALTER PROCEDURE cevap AS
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
CREATE OR ALTER PROCEDURE cevap AS
SELECT COUNT(*) AS adet
FROM   odeme;
```

```sql
EXEC kontrol '0.1';
```

> [!dikkat] Cevabın kaydedildi, bu doğru yazdığın anlamına gelmez
> SQL Server bir prosedürü kaydederken yazımına bakar, ama tablonun gerçekten var olup olmadığına bakmaz. `gonderi` yerine `gonderiler` yazsan da "kaydedildi" der, hatayı ancak `EXEC kontrol` yazınca görürsün.

> [!bilgi] Neden görünüm değil?
> Sorguyu adıyla saklamanın alışılmış yolu görünümdür (`VIEW`). SQL Server görünümün içinde `ORDER BY`'a izin vermez, oysa bazı sorular sırayı da soruyor. Prosedürde böyle bir sınır yok. Görünümü [[29]]. bölümde göreceksin.

Hangi bölümde kaç soru çözdüğünü görmek için:

```sql satir=3
SELECT * FROM ilerleme;
```

## Veriyi ilk haline döndürmek

Alıştırmalarda tabloları bozmaktan korkma. Tek komut örnek tabloları ilk haline döndürür, çözdüğün soruların kaydı kalır. DBeaver'da `COMMIT` ya da `ROLLBACK` demediğin bir değişiklik varsa önce onu bitir, yoksa komut onu bekler.

**Docker** kullanıyorsan:

```metin
docker exec sql-atlasi-sqlserver bash /atlas/docker/yukle.sh
```

**Docker kullanmıyorsan** 3. adımdaki komutu yeniden yaz.

SQL Atlası'nın yeni sürümünü indirdiğinde de yol aynı: `sqlserver/.env` dosyanı yeni klasöre kopyala, orada önce, Docker kullanıyorsan `up -d` komutunu, sonra bu komutu yaz. Yeni sorular yüklenir, çözdüklerinin kaydı kaybolmaz.

## Oracle'dan geliyorsan

İkisinin de SQL'i aynı standarttan gelir, çoğu sorgu olduğu gibi çalışır. En çok takılacağın farklar:

| Oracle'da | SQL Server'da | Bölüm |
|---|---|---|
| Boş metin `''` ile NULL aynıdır | Ayrı şeylerdir | [[4]] |
| `NVL(x, 0)` | `ISNULL(x, 0)` ya da `COALESCE(x, 0)` | [[4]] |
| `SELECT ... FROM dual` | `FROM` yazılmaz, `dual` yoktur | [[2]] |
| `ad \|\| soyad` | `ad + soyad` ya da `CONCAT(ad, soyad)` | [[2]] |
| `'Kurye'` ile `'KURYE'` farklıdır | Aynı sayılır, büyük küçük harfe bakılmaz | [[3]] |
| `FETCH FIRST 5 ROWS ONLY` | `SELECT TOP (5)` | [[5]] |
| Artan sırada NULL sonda | NULL **başta**, `NULLS LAST` yazımı da yok | [[5]] |
| `5 / 2` sonucu 2,5 | Tam sayılarda sonuç 2 | [[6]] |
| `DATE` saat de tutar | `date` yalnızca gündür, saat için `datetime2` | [[7]] |
| `SYSDATE` | `SYSDATETIME()`, `GETDATE()` | [[7]] |
| `MINUS` | `EXCEPT` | [[15]] |
| `CONNECT BY` | Kendini çağıran `WITH` | [[20]] |
| Bekleyen değişikliği okuyan beklemez | Okuyan da **bekler** | [[26]] |
| `CREATE TABLE` kendiliğinden `COMMIT` eder | Geri alınabilir | [[26]] |

## Sürümün daha eskiyse

Bağlı olduğun SQL Server'ın sürümünü şu sorgu söyler:

```sql
SELECT CAST(SERVERPROPERTY('ProductMajorVersion') AS int) AS surum,
       CAST(SERVERPROPERTY('Edition') AS nvarchar(60))    AS cesit;
```

| Sayı | Adı |
|---|---|
| 17 | SQL Server 2025 |
| 16 | SQL Server 2022 |
| 15 | SQL Server 2019 |

Yanında {2025+} gibi bir işaret olan özellikler o sürümle geldi, daha eskisinde hata verir. Sayfa yalnızca 2025 ile denendi.
