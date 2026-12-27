---
no: 0
ad: Kurulum: Oracle, DBeaver ve örnek veri
kisim: 0
ozet: Kendi bilgisayarına ücretsiz Oracle kurar, DBeaver ile bağlanır, örnek veriyi yüklersin. Windows ve Linux için ayrı ayrı.
---
Bu sayfa her şeyi gösterir ama öğrenme asıl DBeaver'da yazınca olur. Kurulumu bir kere yapacaksın. İnternet hızına göre en uzun süren iş Oracle'ı indirmektir.

> [!dikkat] İş yerindeki veritabanında çalışma
> Buradaki alıştırmalar tablo oluşturur, siler, veri değiştirir. Hepsini kendi bilgisayarındaki Oracle'da yap.

## 1. SQL Atlası'nı indir

Bu sayfayı okumak için bir şey indirmen gerekmez, [web adresinden](https://teknoloji-filozoflari.github.io/SQL-Atlasi/) de açılır. Alıştırmaları çözmek için dosyalar gerekir: örnek veri ve cevap denetleyicisi onların içinde.

[GitHub sayfasında](https://github.com/Teknoloji-Filozoflari/SQL-Atlasi) yeşil **Code** düğmesine bas, **Download ZIP** seç ve bir klasöre aç. Git kullanıyorsan `git clone` da olur. İçinde şunlar var:

| Dosya | Ne işe yarar |
|---|---|
| `index.html` | Şu an okuduğun sayfa. İnternetsiz de açılır |
| `kurulum/` | Çalışacağın kullanıcıyı, örnek tabloları ve cevap denetleyicisini yükleyen dosyalar |
| `alistirmalar/` | Bölüm bölüm alıştırma dosyaları |

"Çözdüm" işaretlerin tarayıcında saklanır. Web adresi ile indirdiğin `index.html` bunları ayrı ayrı tutar, o yüzden hep aynısını aç. Değiştirmek istersen ana sayfadaki **İlerlemeni başka bilgisayara taşı** bölümü işaretlerini öbürüne geçirir.

## 2. Oracle'ı kur

Sürümün adı **Oracle AI Database 26ai Free**. Ücretsizdir, en çok 12 GB veri tutar; bu iş için fazlasıyla yeter. İki yoldan birini seç.

### Windows'a doğrudan kurmak

Windows 10 ya da 11 (Home dışındaki sürümler), 64 bit, en az 2 GB bellek gerekir. Diskte 15 GB boş yer olsun: kurulum 8,5 GB tutar, indirilen dosya, açılmış hali ve geçici dosyalar da yer ister.

Başlamadan önce üç şeye bak:

- **Eski Oracle:** Bilgisayarında Oracle XE ya da Free'nin eski sürümü varsa önce onu kaldır. İçinde sana gereken veri varsa önce yedekle.
- **Ortam değişkenleri:** Windows'un ortam değişkenlerinde `ORACLE_HOME` ya da `TNS_ADMIN` varsa sil. Bunları iş yerinin bir programı eklemiş olabilir, öyleyse silme, Docker yolunu seç.
- **Yönetici hesabı:** Windows kullanıcın **Administrators** grubunda olmalı.

1. [Oracle'ın indirme sayfasından](https://www.oracle.com/database/free/get-started/) Windows x64 paketini indir.
2. ZIP'i yolunda boşluk ve Türkçe karakter olmayan bir klasöre aç, örneğin `C:\oracle-kurulum`.
3. `setup.exe` dosyasına sağ tıkla, **Yönetici olarak çalıştır** de.
4. Senden bir parola ister. Bu, `SYS` ve `SYSTEM` adlı yönetici kullanıcıların parolası olacak. Bir yere yaz, 3. adımda lazım.
5. Son ekranda bağlantı adresi yazar. Portu `1521` değilse not et: o port doluysa kurulum başka bir port seçer.
6. Kurulum bitince Oracle, Windows servisi olarak kendiliğinden açılır.

### Docker ile kurmak (Linux, Windows, Mac)

Docker kuruluysa SQL Atlası klasöründe tek komut yeter. Kullanıcıyı ve örnek veriyi de kendisi yükler, 3. adımı atlarsın:

```metin
docker compose up -d
```

İlk açılış veriyi yüklediği için biraz sürer. `docker compose logs -f` yazıp **SQL Atlası hazır** satırını bekle, sonra Ctrl+C ile günlükten çık. Bu yolda `SYSTEM` parolası `atlas`.

> [!dikkat] "address already in use" ya da "port is already allocated" derse
> 1521 portunu başka bir Oracle kullanıyordur. SQL Atlası'nı 1525 portunda aç, DBeaver'da da Port alanına `1525` yaz:
> - **Linux, Mac:** `ATLAS_PORT=1525 docker compose up -d`
> - **Windows PowerShell:** `$env:ATLAS_PORT=1525; docker compose up -d`
> - **Windows Komut İstemi:** `set ATLAS_PORT=1525&& docker compose up -d`

Sonraki günlerde aynı klasörde şunlar yeter:

| Komut | Ne yapar |
|---|---|
| `docker compose stop` | Oracle'ı kapatır, veri kalır |
| `docker compose start` | Yeniden açar. Bilgisayarı kapatıp açtıktan sonra da bunu yaz |
| `docker compose down -v` | Her şeyi siler: tablolar, yazdıkların, çözdüğün soruların kaydı. Geri gelmez |

> [!bilgi] Linux'ta Docker istemiyorsan
> Oracle'ın hazır RPM paketi Oracle Linux ve Red Hat 8, 9 ile 10 içindir. Ubuntu, Debian, Pardus, Fedora gibi dağıtımlarda en az uğraştıran yol Docker ya da Podman.

## 3. Kullanıcıyı ve veriyi yükle

**Docker yolunu seçtiysen bu adımı geç**, veri yüklendi bile.

Oracle'ı doğrudan kurduysan bunu DBeaver ile değil, Oracle'la gelen `sqlplus` programıyla yaparsın. Tek komut `ogren` adında bir kullanıcı açar (parolası da `ogren`), tabloları, veriyi ve cevap denetleyicisini yükler.

**Windows:** Başlat menüsünden **Komut İstemi**'ni aç (PowerShell değil). `cd` satırına SQL Atlası'nı açtığın klasörü yaz, içinde `kurulum` klasörü görünmeli:

```metin
cd C:\Users\KULLANICI\Downloads\SQL-Atlasi-main
set NLS_LANG=AMERICAN_AMERICA.AL32UTF8
sqlplus system@localhost:1521/FREEPDB1 @kurulum/yukle.sql
```

**Linux (RPM):** SQL Atlası klasöründe:

```metin
export ORACLE_HOME=/opt/oracle/product/26ai/dbhomeFree
export NLS_LANG=AMERICAN_AMERICA.AL32UTF8
$ORACLE_HOME/bin/sqlplus system@localhost:1521/FREEPDB1 @kurulum/yukle.sql
```

Kurulumda verdiğin parolayı sorar; yazarken ekranda bir şey görünmez. Sonunda **Kurulum tamam** ile başlayan satırı görürsen iş bitti. Türkçe harfler o satırda bozuk görünebilir, tablolara doğru yazılır. Kurulum sana başka bir port verdiyse `1521` yerine onu yaz.

## 4. DBeaver'ı kur ve bağlan

[dbeaver.io](https://dbeaver.io/download/) adresinden **DBeaver Community** sürümünü indir. Windows'ta kurulum dosyası, Linux'ta `.deb`, `.rpm`, Flatpak ya da Snap var.

DBeaver'ın menüleri İngilizce, Türkçe dil seçeneği yok. O yüzden düğme adlarını olduğu gibi yazıyorum.

**Database** menüsünden **New Database Connection**, listeden **Oracle** seç ("Oracle (Legacy)" eski sürümler içindir). Şunları yaz:

| Alan | Değer |
|---|---|
| Host | `localhost` |
| Port | `1521` |
| Database | `FREEPDB1` |
| Yanındaki seçenek | **Service Name** (SID değil) |
| Username | `ogren` |
| Password | `ogren` |

**Test Connection** düğmesine bas. DBeaver ilk seferde sürücü indirmek ister, **Download** de. **Connected** yazısını görünce **Finish** ile bitir. Hep bu bağlantıyla çalışacaksın.

Soldaki listede bağlantıya tıkla, F2'ye bas, adını `OGREN` yap. 49. bölümden sonra bazı komutlar yönetici ister. O zaman aynı değerlerle ikinci bir bağlantı açarsın: kullanıcı adı `SYSTEM`, parola kurulumda verdiğin (Docker'da `atlas`), adı da `SYSTEM`. Adları vermezsen DBeaver ikisine de neredeyse aynı adı koyar, karıştırırsın.

Bağlanamıyorsan ya da komut çalışmıyorsa hataya bak:

| Hata | Nedeni |
|---|---|
| `ORA-12505` | **SID** seçili kalmış. **Service Name** seç |
| `ORA-12514` | Database alanındaki ad yanlış, örneğin `XE` ya da `ORCL`. `FREEPDB1` yaz |
| `ORA-01017` | Kullanıcı adı ya da parola yanlış. Parolandan eminsen Database alanına bak: orada `FREE` yazarken `ogren` ile bağlanınca da bu hata çıkar |
| `ORA-12541` | O adreste Oracle yok. Kapalıdır ya da port yanlıştır. Docker'da `docker compose start` yaz |
| `No active connection` | Açtığın dosya bir bağlantıya bağlı değil. Ctrl+9'a bas, `OGREN` seç |

> [!dikkat] `FREE` değil `FREEPDB1`
> `FREE` yazarsan `SYSTEM` yine bağlanır, hata da görmezsin. Ama başka bir yere, Oracle'ın kendi yönetim bölümüne girmiş olursun ve `ogren` kullanıcısı orada yoktur. İkisinin farkı [[50]]. bölümde.

## 5. Çalıştığını gör

`ogren` bağlantısında yeni bir SQL sayfası aç (**SQL Editor**, **New SQL Editor**), aşağıdakini yapıştır, imleç üstündeyken **Ctrl+Enter**'a bas:

```sql satir=4
SELECT sube_id, ad, sehir
FROM   sube
ORDER  BY sube_id;
```

Sol listede tablolara bakarsan adı `IK_` ile başlayan 23 tablo da görürsün. Onlar ikinci örnek veri: uydurma bir personel sistemi. [[71]]. bölüme gelene kadar işin yok, öbür bölümler onları kullanmaz.

DBeaver'da en çok kullanacağın üç tuş:

| Tuş | Ne yapar |
|---|---|
| Ctrl+Enter | İmlecin olduğu komutu çalıştırır. Bir parça seçiliyse sadece onu |
| Alt+X | Dosyanın tamamını, bir parça seçiliyse yalnızca onu sırayla çalıştırır |
| Ctrl+\ | Ctrl+Enter ile aynı, ama sonucu yeni sekmede açar. İki sonucu karşılaştırırken işe yarar |

> [!dikkat] Komutun ortasında boş satır bırakma
> DBeaver boş satırı komutun sonu sayar. `FROM` ile `WHERE` arasında boş satır varsa yalnızca üst yarısı çalışır, hata da çıkmaz: şartın yokmuş gibi fazla satır gelir.

`DROP` ile başlayan ya da `WHERE` yazmadığın bir `UPDATE` ve `DELETE` komutunda DBeaver "emin misin?" diye sorar. Hazırlık komutlarında **OK**, birkaçını birden çalıştırıyorsan **Yes To All** de.

`alistirmalar/` klasöründeki bir dosyayı **File**, **Open File** ile açarsın. **Choose file action** diye bir soru çıkarsa seçili olanı değiştirme, **OK** de. Dosya bağlantısız açılır: Ctrl+9'a basıp `OGREN` seç, üstteki araç çubuğunda adı görünsün.

## Cevabını kontrol etmek

Her bölümün sonunda alıştırma var. Çözümünü `cevap` adında bir görünüm olarak kaydeder, sonra Oracle'a "doğru mu?" diye sorarsın. İkisi de Ctrl+Enter ile çalışır. Hemen dene:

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

> [!dikkat] Cevabı kaydederken ORA-00998 çıkarsa
> Bir hesaba ad vermemişsindir. `cevap` görünümünün her sütununun adı olmalı: `COUNT(*)` değil, `COUNT(*) AS adet`. Sorgu tek başına çalışır, hata yalnızca `CREATE OR REPLACE VIEW` ile kaydederken görünür. İki sütuna aynı adı verirsen de `ORA-00957` çıkar, birinin adını `AS` ile değiştir.

Hangi bölümde kaç soru çözdüğünü görmek için:

```sql satir=3
SELECT * FROM ilerleme;
```

## Veriyi ilk haline döndürmek

Alıştırmalarda tabloları bozmaktan korkma. Tek komut örnek tabloları, kargo şirketininkileri de personel sistemininkileri de, ilk haline döndürür. Çözdüğün soruların kaydı kalır. DBeaver'da `COMMIT` ya da `ROLLBACK` demediğin bir değişiklik varsa önce onu bitir.

**Docker** kullanıyorsan:

```metin
docker exec sql-atlasi bash /atlas/docker/yukle.sh
```

**Docker kullanmıyorsan** 3. adımdaki komutları yeniden yaz.

`kurulum/2-leylek.sql` dosyasını DBeaver'da Alt+X ile çalıştırma. DBeaver o dosyayı yarıda bırakır.

## Yeni sürüme geçmek

SQL Atlası'nın yenisini indirdiğinde çözdüğün soruların kaydı kaybolmaz.

**Docker** kullanıyorsan yeni ZIP'i aç, yeni klasörde sırayla:

```metin
docker compose up -d
docker exec sql-atlasi bash /atlas/docker/yukle.sh
```

İkinci komut yeni soruları ve yeni örnek tabloları yükler. Oracle'ın açılması biraz sürer; `ORA-` ile başlayan bir hata verirse bir dakika sonra yeniden yaz. 1525 portunda açtıysan ilk komutu 2. adımdaki port satırıyla yaz.

**Docker kullanmıyorsan** yeni klasörde 3. adımdaki komutları yaz.

> [!dikkat] `ogren` kullanıcısında kendi tabloların varsa
> Yükleme, örnek tablolarla aynı adı taşıyan tabloyu silip yeniden kurar. Bunlar sekiz kargo tablosu ve `IK_` ile başlayan 23 personel tablosu. Aynı adda kendi tablon varsa önce adını değiştir. Başka adlı tablolarına dokunmaz.

"Çözdüm" işaretlerini indirdiğin `index.html` üzerinde tutuyorsan, önce eskisinde ana sayfadaki **İlerlemeni başka bilgisayara taşı** bölümünden kaydet, sonra yenisinde yükle.

> [!dikkat] "The container name "/sql-atlasi" is already in use" derse
> 25 Aralık 2026'dan önce indirdiğin sürümden geçiyorsun. O sürüm veriyi klasörün adıyla saklıyordu. Bir kereye mahsus şu dört komutla eski verini yeni yere kopyala:

```metin
docker stop sql-atlasi
docker rm sql-atlasi
docker run --rm -u root --entrypoint cp -v sql-atlasi-main_veri:/eski -v sql-atlasi_veri:/yeni gvenzl/oracle-free:slim-faststart -a /eski/. /yeni/
docker compose up -d
```

Sonra yukarıdaki `docker exec` komutunu yaz. Eski klasörünün adı `SQL-Atlasi-main` değilse `docker volume ls` yaz, sonu `_veri` ile biten adı `sql-atlasi-main_veri` yerine koy. Eski kopya silinmez. Yenisi çalışınca yer açmak istersen `docker volume rm` ile silebilirsin.

## Docker kullanmıyorsan

Bunu da şimdi okuman gerekmez. 49. bölümden sonra birkaç yerde DBeaver'dan çıkıp Oracle'ın çalıştığı bilgisayarın komut satırına geçiyoruz. O örnekler Docker'daki Linux'a göre yazıldı. Oracle'ı Windows'a doğrudan kurduysan karşılıkları şöyle:

| Bölümde yazan | Windows'ta |
|---|---|
| `docker exec -it sql-atlasi bash` | Başlat menüsünden **Komut İstemi**. `sqlplus`, `tkprof`, `sqlldr`, `expdp`, `impdp`, `rman`, `lsnrctl` orada adıyla çalışır |
| `docker exec -it sql-atlasi sqlplus ...` | Baştaki üç kelimeyi at, `sqlplus` ile başla |
| `sqlplus -s / as sysdba <<'SON'` | Önce `sqlplus / as sysdba`, sonra `SON` satırına kadar olanları elle yaz |
| `/opt/oracle/oradata/takas` ve `/opt/oracle/oradata/yedek` | `C:\takas` ve `C:\yedek`. Klasörü `mkdir C:\takas` ile aç |
| `/opt/oracle/oradata/FREE/FREEPDB1/...` | Veri dosyalarının klasörü. `SYSTEM` ile sor: `SELECT file_name FROM dba_data_files` |
| `$ORACLE_BASE/diag/rdbms/free/FREE/trace` | Günlük klasörü. Sor: `SELECT value FROM v$diag_info WHERE name = 'Diag Trace'` |
| `/tmp/ekran.txt` | `C:\takas\ekran.txt` |
| `ls`, `cat`, `head`, `rm` | `dir`, `type`, `more`, `del`. Uzun dosyayı Not Defteri'nde aç |

Program adı tanınmazsa Oracle'ın programlarının durduğu klasöre geç: `cd C:\app\KULLANICI\product\26ai\dbhomeFree\bin`. `KULLANICI`, kurulumu yapan Windows kullanıcısıdır.

Linux'a RPM ile kurduysan klasörler Docker'dakiyle aynıdır, komut satırına `sudo su - oracle` ile geçersin.

> [!bilgi] Bu tablo Windows'ta denenmedi
> Klasör adları Oracle'ın kurulum belgesinden. Komutların hepsi Docker kurulumunda çalıştırıldı.

## İş yerindeki Oracle daha eskiyse

Bu bölümü şimdi okuman gerekmez, bir sorgu iş yerinde hata verince dön bak. Bağlı olduğun Oracle'ın sürümünü şu sorgu söyler:

```sql
SELECT banner_full FROM v$version;
```

Buradaki sorguların çoğu eski sürümlerde de çalışır. İlk 52 bölümün ve son yedi bölümün senin `ogren` bağlantında çalışan sorguları 21c ve 18c'de de denendi, 19c için Oracle'ın belgesine bakıldı. En sık şunlara takılırsın, daha seyrek olanların kendi bölümünde yanında sürümü yazar:

| Burada gördüğün | Sürüm | Eskisinde ne yazarsın |
|---|---|---|
| `FROM` yazmadan `SELECT` | {23ai+} | Sonuna `FROM dual` |
| `DROP TABLE IF EXISTS`, `CREATE TABLE IF NOT EXISTS` | {23ai+}, 19c'de 19.28 ile | `IF EXISTS` olmadan. Tablo yoksa çıkan hatayı geç |
| Tek `INSERT` ile çok satır | {23ai+} | Her satıra ayrı `INSERT` |
| `GROUP BY ALL` ya da takma adla `GROUP BY` | {23ai+} | Sütunları, hesapları tek tek yaz |
| `UPDATE ... FROM` | {23ai+} | `MERGE`, [[25]]. bölüm |
| `BOOLEAN` sütun, `CREATE DOMAIN` | {23ai+} | `NUMBER(1)` ve `CHECK` kuralı |
| `QUALIFY` | {26ai+} | Bir kat dışarıda `WHERE`, [[17]]. bölüm |
| `COUNT(*) FILTER (WHERE ...)` | {26ai+} | `COUNT(CASE WHEN ... THEN 1 END)` |
| `DATEDIFF`, `DATEADD` | {26ai+} | Tarihleri çıkar, `ADD_MONTHS`, [[7]]. bölüm |
| `GRANT ... ON SCHEMA` | {23ai+} | Tablo tablo `GRANT` |
| `EXCEPT`, `EXCEPT ALL` | {21c+} | `MINUS` |
| `JSON` veri tipi | {21c+} | `CLOB` ve `CHECK (belge IS JSON)` |
| PL/SQL'de `FOR i IN 0 .. 20 BY 5` | {21c+} | Döngünün içinde çarp ya da `WHILE` |
| `FETCH FIRST` ile `FOR UPDATE SKIP LOCKED` yan yana | {26ai+} | Cursor'dan istediğin kadar satır al, [[66]]. bölüm |
| `CREATE ASSERTION` | {26ai+} | Üst satırı kilitleyen prosedür, [[65]]. bölüm |
| Mesajı `JSON` olan TxEventQ kuyruğu | {21c+} | Kendi kuyruk tablon, [[66]]. bölüm |

57, 58 ve 59. bölümlerin konusu (duality view, vektör arama, graf sorgusu) baştan sona {23ai+} ister.
