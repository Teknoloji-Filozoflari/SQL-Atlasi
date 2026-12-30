// Üç veritabanında da bulunan alıştırmaları kullan. Başlıkları ilgili dersten al.
const digerIsler=[
  ['Tahsilat kontrolü','Ödemesiz gönderileri koru. Birden çok ödemede müşteri toplamını kontrol et.', ['11.2','11.5','29.1']],
  ['Kargo hareketleri','Bugünkü son hareket ile ödeme sırasındaki konumu karşılaştır.', ['17.1','70.2']],
  ['Ay sonu kapanışı','Birikmiş ödemeyi yöntem bazlı ara toplamla karşılaştır. Şube cirosundaki değişimi hesapla.', ['18.2','19.1','18.3']],
  ['Geciken teslimatlar','Hareketler arasındaki en uzun beklemeleri bul. Her kargonun geçtiği adımları sırala.', ['18.4','19.3']],
  ['Geçmişe dönük inceleme','15 Şubat kapanışını çıkar. 1031 numaralı gönderinin ödemelerini ve hareketlerini tek çizelgede birleştir.', ['70.3','70.4']],
  ['Rapor denetimi','Yanlış süzülen satırları, katlanan toplamları ve kaybolan şikâyetleri araştır.', ['16.1','16.2','70.8']],
  ['Gece veri aktarımı','Yerel eğitim şemasında müşteri listesini işle, ardından her müşterinin özetini yenile.', ['25.1','25.2']],
  ['Şube organizasyonu','Şube ağacını çıkar. Bir çalışanın yöneticilerini ve her yöneticinin ekip büyüklüğünü bul.', ['20.1','20.2','20.3']],
  ['İletişim verisi denetimi','Cep telefonu kayıtlarını ayır, geçersiz e-postaları bul ve alan adlarını çıkar.', ['21.1','21.2','21.3']],
  ['Tablo tasarımı','Kupon tablosunu kur. Bozuk tanımları düzelt ve hangi değerlerin sütuna sığmadığını belirle.', ['27.1','27.2','27.3']]
].map(([ad,istek,nolar])=>[ad,istek,nolar.map(no=>[no])]);

function lehceRehberi(vt){
  const pg=vt==='postgresql',ms=vt==='sqlserver',my=vt==='mysql';
  const fonksiyonlar=[],hatalar=[];
  const sec=(p,s,m)=>pg?p:ms?s:m;
  const veri=' FROM (SELECT 1 AS n UNION ALL SELECT 2 UNION ALL SELECT 3) AS ornek';
  function ekle(no,kategori,metin,ifade,beklenen,ek=''){
    if(!ifade)return;
    const ad=ifade.split('(')[0].trim();
    fonksiyonlar.push({ad,no,kategori,metin,sql:'SELECT '+ifade+ek+';',beklenen});
  }
  function grup(no,kategori,satirlar,ek=''){
    for(const [metin,ifade,beklenen] of satirlar)ekle(no,kategori,metin,ifade,beklenen,ek);
  }
  grup(4,'NULL ve koşullar',[
    ['İlk dolu değeri seç.','COALESCE(NULL, 7, 8)','7'],
    ['Eşit değerleri NULL yap.','NULLIF(5, 5)','NULL'],
    ['Boş tutarı sıfırla değiştir.',sec(null,'ISNULL(NULL, 0)','IFNULL(NULL, 0)'),'0'],
    ['Koşula göre ücret seç.',sec(null,'IIF(2 > 1, 10, 5)','IF(2 > 1, 10, 5)'),'10'],
    ['Satırdaki en büyük değeri bul.','GREATEST(8, 2, 6)','8'],
    ['Satırdaki en küçük değeri bul.','LEAST(8, 2, 6)','2']
  ]);
  grup(6,'Metin',[
    ['Büyük harfe çevir.',"UPPER('atlas')",'ATLAS'],
    ['Küçük harfe çevir.',"LOWER('KARGO')",'kargo'],
    ['Takip kodunu birleştir.',"CONCAT('TR-', '42')",'TR-42'],
    ['Parçaları ayraçla birleştir.',"CONCAT_WS('-', 'TR', '42')",'TR-42'],
    ['Soldaki karakterleri al.',"LEFT('TR-452', 2)",'TR'],
    ['Sağdaki karakterleri al.',"RIGHT('TR-452', 3)",'452'],
    ['Belirli konumdan parça al.',"SUBSTRING('TR-452', 4, 3)",'452'],
    ['Metindeki eşleşmeleri değiştir.',"REPLACE('TR-452', '-', '/')",'TR/452'],
    ['İki uçtaki boşlukları kaldır.',"TRIM('  Atlas  ')",'Atlas'],
    ['Soldaki boşlukları kaldır.',"LTRIM('  Atlas')",'Atlas'],
    ['Sağdaki boşlukları kaldır.',"RTRIM('Atlas  ')",'Atlas'],
    ['Karakter sayısını bul.',ms?"LEN('Atlas')":"CHAR_LENGTH('Atlas')",'5'],
    ['Bayt sayısını bul.',ms?"DATALENGTH('Atlas')":"OCTET_LENGTH('Atlas')",'5'],
    ['İlk karakterin kodunu bul.',"ASCII('A')",'65'],
    ['Koddan karakter üret.',pg?'CHR(65)':'CHAR(65)','A'],
    ['Metni ters çevir.',"REVERSE('TR')",'RT'],
    ['Karakteri tekrarla.',ms?"REPLICATE('X', 3)":"REPEAT('X', 3)",'XXX'],
    ['Ayıracın konumunu bul.',sec("STRPOS('TR-42', '-')","CHARINDEX('-', 'TR-42')","LOCATE('-', 'TR-42')"),'3'],
    ['Metni soldan tamamla.',ms?null:"LPAD('42', 5, '0')",'00042'],
    ['Metni sağdan tamamla.',ms?null:"RPAD('TR', 4, '-')",'TR--'],
    ['Alanları ayır.',sec("SPLIT_PART('TR-42', '-', 2)","STUFF('TR-42', 1, 3, '')","SUBSTRING_INDEX('TR-42', '-', -1)"),'42'],
    ['Sözcük başlarını büyüt.',pg?"INITCAP('atlas kargo')":null,'Atlas Kargo'],
    ['Karakterleri eşleştir.',my?null:"TRANSLATE('A-B/C', '-/', '__')",'A_B_C'],
    ['İlk rakamın konumunu bul.',ms?"PATINDEX('%[0-9]%', 'TR42')":null,'3'],
    ['Unicode kod noktasını getir.',ms?"UNICODE(N'A')":null,'65'],
    ['Unicode karakter üret.',ms?'NCHAR(65)':null,'A'],
    ['Tanımlayıcıyı sınırla.',ms?"QUOTENAME('ad')":null,'[ad]'],
    ['Bit sayısını bul.',ms?null:"BIT_LENGTH('AB')",'16'],
    ['Metni onaltılık göster.',my?"HEX('AB')":null,'4142'],
    ['Listede konumu bul.',my?"FIND_IN_SET('TR', 'DE,TR,NL')":null,'2'],
    ['Sıradaki metni getir.',my?"ELT(2, 'DE', 'TR')":null,'TR']
  ]);
  grup(6,'Sayı',[
    ['Mutlak değer al.','ABS(-12)','12'],
    ['İşareti bul.','SIGN(-7)','-1'],
    ['Yukarı yuvarla.','CEILING(2.1)','3'],
    ['Aşağı yuvarla.','FLOOR(2.9)','2'],
    ['İki basamağa yuvarla.','ROUND(12.346, 2)','12,35'],
    ['Kesirli basamakları at.',sec('TRUNC(12.78, 1)',null,'TRUNCATE(12.78, 1)'),'12,7'],
    ['Bölümden kalanı bul.',ms?null:'MOD(17, 5)','2'],
    ['Kuvvet hesapla.','POWER(2, 8)','256'],
    ['Karekök al.','SQRT(81)','9'],
    ['Pi sayısını getir.','PI()','Yaklaşık 3,14159'],
    ['Doğal logaritma hesapla.',ms?'LOG(1)':'LN(1)','0'],
    ['On tabanında logaritma hesapla.','LOG10(100)','2'],
    ['Üstel değer hesapla.','EXP(0)','1'],
    ['Radyanı dereceye çevir.','DEGREES(PI())','Yaklaşık 180'],
    ['Dereceyi radyana çevir.','RADIANS(180.000000)','Yaklaşık 3,14159'],
    ['Radyan cinsinden sinüs hesapla.','SIN(0)','0'],
    ['Radyan cinsinden kosinüs hesapla.','COS(0)','1'],
    ['Radyan cinsinden tanjant hesapla.','TAN(0)','0'],
    ['Ters sinüsü hesapla.','ASIN(0)','0'],
    ['Ters kosinüsü hesapla.','ACOS(1)','0'],
    ['Ters tanjantı hesapla.','ATAN(0)','0'],
    ['Koordinatlardan açıyı bul.',ms?'ATN2(0, 1)':'ATAN2(0, 1)','0'],
    ['Sayıya dönüştür.',my?"CAST('42' AS SIGNED)":"CAST('42' AS INTEGER)",'42'],
    ['Kesirli veriyi dönüştür.',ms?"CONVERT(int, '42')":null,'42'],
    ['Dönüşüm hatasında NULL üret.',ms?"TRY_CAST('abc' AS int)":null,'NULL'],
    ['Dönüşümü tür belirterek dene.',ms?"TRY_CONVERT(int, 'abc')":null,'NULL'],
    ['Karesini hesapla.',ms?'SQUARE(9)':null,'81'],
    ['Küp kök hesapla.',pg?'CBRT(27)':null,'3'],
    ['En büyük ortak böleni bul.',pg?'GCD(12, 18)':null,'6'],
    ['En küçük ortak katı bul.',pg?'LCM(12, 18)':null,'36'],
    ['Faktöriyel hesapla.',pg?'FACTORIAL(5)':null,'120'],
    ['Sayı tabanını değiştir.',my?"CONV('FF', 16, 10)":null,'255'],
    ['İkilik gösterime çevir.',my?'BIN(10)':null,'1010']
  ]);
  grup(7,'Tarih ve zaman',[
    ['Güncel zaman damgasını getir.','CURRENT_TIMESTAMP','Oturum veya sunucu zamanı'],
    ['Bugünün tarihini al.',ms?null:'CURRENT_DATE','Bugünün tarihi'],
    ['Geçerli zamanı getir.',ms?'GETDATE()':'NOW()','Güncel tarih ve saat'],
    ['Yılı çıkar.',sec("EXTRACT(YEAR FROM DATE '2025-04-19')","YEAR('20250419')","YEAR('2025-04-19')"),'2025'],
    ['Ayı çıkar.',sec("DATE_PART('month', DATE '2025-04-19')","MONTH('20250419')","MONTH('2025-04-19')"),'4'],
    ['Günü çıkar.',sec(null,"DAY('20250419')","DAY('2025-04-19')"),'19'],
    ['Ay başına indir.',sec("DATE_TRUNC('month', TIMESTAMP '2025-04-19 12:00:00')","DATETRUNC(month, CAST('20250419' AS date))",null),'1 Nisan 2025'],
    ['Ay sonunu bul.',sec(null,"EOMONTH('20240201')","LAST_DAY('2024-02-01')"),'29 Şubat 2024'],
    ['Bir gün ekle.',sec(null,"DATEADD(day, 1, '20250331')","DATE_ADD('2025-03-31', INTERVAL 1 DAY)"),'1 Nisan 2025'],
    ['Gün farkını bul.',sec(null,"DATEDIFF(day, '20250401', '20250403')","DATEDIFF('2025-04-03','2025-04-01')"),'2'],
    ['Tarihi metne çevir.',sec("TO_CHAR(DATE '2025-04-19', 'DD.MM.YYYY')","FORMAT(CAST('20250419' AS date), 'dd.MM.yyyy', 'en-US')","DATE_FORMAT('2025-04-19', '%d.%m.%Y')"),'19.04.2025'],
    ['Metinden tarih oluştur.',sec("TO_DATE('19/04/2025', 'DD/MM/YYYY')",null,"STR_TO_DATE('19/04/2025', '%d/%m/%Y')"),'19 Nisan 2025'],
    ['Parçalardan tarih oluştur.',sec('MAKE_DATE(2025,4,19)','DATEFROMPARTS(2025,4,19)','MAKEDATE(2025,109)'),'19 Nisan 2025'],
    ['Parçalardan saat oluştur.',sec('MAKE_TIME(12,30,0)','TIMEFROMPARTS(12,30,0,0,0)','MAKETIME(12,30,0)'),'12:30:00'],
    ['İki zaman arasındaki süreyi hesapla.',sec("AGE(TIMESTAMP '2025-04-01', TIMESTAMP '2024-04-01')",null,"TIMESTAMPDIFF(YEAR,'2024-04-01','2025-04-01')"),'1 yıl'],
    ['Gerçek zamanı oku.',sec('CLOCK_TIMESTAMP()','SYSDATETIME()','SYSDATE()'),'Çalışma anı'],
    ['Yılın kaçıncı günü olduğunu bul.',sec(null,"DATEPART(dayofyear, '20250201')","DAYOFYEAR('2025-02-01')"),'32'],
    ['UTC zamanını al.',sec(null,'GETUTCDATE()','UTC_TIMESTAMP()'),'UTC tarih ve saati'],
    ['Takvim çeyreğini bul.',my?"QUARTER('2025-04-19')":null,'2'],
    ['Zaman aralığı oluştur.',pg?'MAKE_INTERVAL(days => 2)':null,'2 gün']
  ]);
  grup(9,'Gruplama ve istatistik',[
    ['Satırları say.','COUNT(*)','3'],['Toplamı bul.','SUM(n)','6'],
    ['Ortalamayı hesapla.','AVG(n)','2'],['En küçük değeri seç.','MIN(n)','1'],['En büyük değeri seç.','MAX(n)','3'],
    ['Örneklem standart sapmasını bul.',ms?'STDEV(n)':'STDDEV_SAMP(n)','1'],
    ['Anakütle standart sapmasını bul.',ms?'STDEVP(n)':'STDDEV_POP(n)','Yaklaşık 0,8165'],
    ['Örneklem varyansını hesapla.',ms?'VAR(n)':'VAR_SAMP(n)','1'],
    ['Anakütle varyansını hesapla.',ms?'VARP(n)':'VAR_POP(n)','Yaklaşık 0,6667'],
    ['Korelasyon katsayısını bul.',pg?'CORR(n, 2*n)':null,'1'],
    ['Regresyon eğimini hesapla.',pg?'REGR_SLOPE(2*n, n)':null,'2'],
    ['En az bir satır koşulu sağlıyor mu?',pg?'BOOL_OR(n > 2)':null,'true'],
    ['Tüm satırlar koşulu sağlıyor mu?',pg?'BOOL_AND(n > 2)':null,'false'],
    ['Büyük sonuç kümelerinde satırları say.',ms?'COUNT_BIG(*)':null,'3'],
    ['Bit düzeyinde birleşim al.',my?'BIT_OR(n)':null,'3'],
    ['Bit düzeyinde kesişim al.',my?'BIT_AND(n)':null,'0']
  ],veri);
  ekle(19,'Gruplama ve istatistik','Sıralı değerleri birleştir.',sec("STRING_AGG(n::text, ',' ORDER BY n)","STRING_AGG(CAST(n AS varchar(10)), ',') WITHIN GROUP (ORDER BY n)","GROUP_CONCAT(n ORDER BY n SEPARATOR ',')"),'1,2,3',veri);
  for(const [no,ad,metin,sonuc] of [
    [17,'ROW_NUMBER()','Satır numarası ver.','1, 2, 3'],
    [17,'RANK()','Eşit değerlerden sonra sıra atla.','1, 1, 3'],
    [17,'DENSE_RANK()','Sıra atlamadan derecelendir.','1, 1, 2'],
    [17,'NTILE(2)','İki dengeli grup oluştur.','1, 1, 2'],
    [17,'PERCENT_RANK()','Göreli sırayı bul.','0, 0.5, 1'],
    [17,'CUME_DIST()','Birikimli dağılımı bul.','1/3, 2/3, 1'],
    [18,'LAG(n)','Önceki satırı getir.','NULL, 1, 2'],
    [18,'LEAD(n)','Sonraki satırı getir.','2, 3, NULL'],
    [18,'FIRST_VALUE(n)','İlk değeri bul.','1, 1, 1'],
    [18,'LAST_VALUE(n)','Tüm pencerenin son değerini bul.','3, 3, 3'],
    [18,'NTH_VALUE(n, 2)','Penceredeki ikinci değeri bul.','NULL, 2, 2']
  ]){
    if(ms&&ad.startsWith('NTH'))continue;
    const sira=['RANK()','DENSE_RANK()'].includes(ad)?'CEILING(n / 2.0)':'n';
    const cerceve=ad.startsWith('LAST')?' ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING':'';
    ekle(no,'Pencere fonksiyonları',metin,ad+' OVER (ORDER BY '+sira+cerceve+')',sonuc,veri+' ORDER BY n');
  }
  grup(21,'Düzenli ifadeler',[
    ['İlk rakamı bul.',"REGEXP_INSTR('TR42', '[0-9]')",'3'],
    ['Rakamları çıkar.',"REGEXP_SUBSTR('TR42', '[0-9]+')",'42'],
    ['Sayıyı maskele.',"REGEXP_REPLACE('TR42', '[0-9]+', 'XX')",'TRXX'],
    ['Rakamları say.',my?null:"REGEXP_COUNT('TR42', '[0-9]')",'2']
  ]);
  grup(22,'JSON',[
    ['Dizideki eleman sayısını bul.',sec("JSON_ARRAY_LENGTH('[1,2]')",null,"JSON_LENGTH('[1,2]')"),'2'],
    ['Belgeden tek değer oku.',pg?"JSON_EXTRACT_PATH_TEXT('{\"id\":42}', 'id')":"JSON_VALUE('{\"id\":42}', '$.id')",'42'],
    ['Dizi oluştur.','JSON_ARRAY(1, 2)','[1, 2]'],
    ['Nesne oluştur.',sec("JSON_BUILD_OBJECT('id', 42)","JSON_OBJECT('id':42)","JSON_OBJECT('id', 42)"),'{"id":42}'],
    ['Belgenin geçerliliğini kontrol et.',sec(null,"ISJSON('[1,2]')","JSON_VALID('[1,2]')"),'1'],
    ['Dizi parçasını çıkar.',sec(null,"JSON_QUERY('{\"a\":[1,2]}', '$.a')","JSON_EXTRACT('{\"a\":[1,2]}', '$.a')"),'[1,2]'],
    ['Değerin JSON türünü bul.',sec("JSON_TYPEOF('[1,2]')",null,"JSON_TYPE('[1,2]')"),my?'ARRAY':'array']
  ]);
  grup(30,'Oturum ve sistem',[
    ['Veritabanı adını öğren.',sec('CURRENT_DATABASE()','DB_NAME()','DATABASE()'),'Seçili veritabanı'],
    ['Oturum kullanıcısını bul.',sec('SESSION_USER','SUSER_SNAME()','USER()'),'Oturumun kullanıcı adı'],
    ['Oturum kimliğini öğren.',sec('PG_BACKEND_PID()',null,'CONNECTION_ID()'),'Bağlantıya özgü sayı'],
    ['Sunucu sürümünü öğren.',ms?null:'VERSION()','Sunucunun sürümü'],
    ['Şema adını öğren.',sec('CURRENT_SCHEMA()','SCHEMA_NAME()',null),'Geçerli veya varsayılan şema'],
    ['Türü incele.',pg?'PG_TYPEOF(42)':null,'integer'],
    ['Nesne kimliğini bul.',ms?"OBJECT_ID('gonderi')":null,'Tablonun kimliği veya NULL']
  ]);
  hataListesi(vt,hatalar);
  return {fonksiyonlar,hatalar};
}

// Her satırda PostgreSQL SQLSTATE, SQL Server ileti numarası ve MySQL hata numarası.
// Karşılığı olmayan veya anlamı farklı olan kodları boş bırak.
function hataListesi(vt,hatalar){
  const sutun={postgresql:0,sqlserver:1,mysql:2}[vt];
  function grup(kategori,satirlar){
    for(const satir of satirlar){
      const kod=satir[sutun];
      if(kod)hatalar.push({kategori,ad:String(kod),no:satir[3],metin:satir[4]});
    }
  }
  grup('Sorgu yazımı',[
    ['42601',102,1064,2,'Sözdizimi hatası. Bildirilen konumdan önceki virgülü, parantezi ve anahtar sözcüğü incele.'],
    ['42703',207,1054,2,'Sütun bulunamadı. Yazımı, tablo takma adını ve sütunun görünür olduğu sorgu katmanını kontrol et.'],
    ['42P01',208,1146,2,'Tablo veya görünüm bulunamadı. Seçili veritabanını, şemayı ve nesne adını doğrula.'],
    ['42702',209,1052,10,'Sütun adı belirsiz. Ortak sütunu tablo takma adıyla belirt.'],
    ['42712',1011,1066,10,'Aynı tablo takma adı tekrarlandı. Her katılımcıya ayrı bir ad ver.'],
    ['42803',8120,1055,9,'Gruplama düzeyiyle uyuşmayan sütun var. Seçilen sütunları GROUP BY listesiyle karşılaştır.'],
    ['42883',null,null,6,'Fonksiyon veya işleç bulunamadı. Adı, şemayı ve parametre türlerini doğrula.'],
    [null,null,1305,6,'Çağrılan nesne bulunamadı. Yordam veya fonksiyonun adını, kayıt noktası kullanıyorsan işlem kapsamını kontrol et.'],
    ['21000',512,1242,12,'Tek değer beklenen yerde birden çok satır geldi. Alt sorgunun hangi anahtarda çoğaldığını bul.'],
    ['42P10',145,3065,5,'Sıralama veya sütun başvurusu geçersiz. DISTINCT kullanıyorsan sıralama ifadesini sonuç listesiyle karşılaştır.'],
    [null,205,1222,15,'Birleştirilen sorguların sütun sayısı farklı. Her SELECT listesini sırayla karşılaştır.'],
    [null,116,1241,12,'Alt sorgudaki sütun sayısı uygun değil. Tek değer gereken yerde tek ifade seç.'],
    [null,120,1136,24,'Hedef ile kaynak sütun sayıları farklı. INSERT listesini girilen değerlerle karşılaştır.'],
    [null,4104,null,10,'Birden parçalı ad çözümlenemedi. FROM içinde tanımlı tablo takma adını kullan.'],
    [null,195,null,6,'Yerleşik fonksiyon tanınmadı. Sunucu sürümünü ve T-SQL karşılığını kontrol et.'],
    [null,156,null,2,'Anahtar sözcük yakınında yazım hatası var. Önceki ifadeyi ve ayrılmış adları incele.'],
    [null,105,null,3,'Kapanmamış metin sabiti var. İç tırnakları iki kez yaz.'],
    [null,137,null,14,'Skaler değişken tanımlı değil. DECLARE ile kullanımın aynı komut grubunda olduğunu doğrula.'],
    [null,111,null,29,'Bu deyim komut grubunun başında olmalı. CREATE veya ALTER komutunu ayrı çalıştır.'],
    [null,147,1111,9,'Grup fonksiyonu uygun olmayan yerde. Toplamı süzen koşulu HAVING veya dış sorguya taşı.'],
    [null,4108,3593,17,'Pencere fonksiyonu bu konumda kullanılamıyor. İç sorguda hesaplayıp dış sorguda süz.'],
    [null,1033,null,29,'İç sorguda sıralama geçersiz. Son gösterim sırasını dış SELECT içinde belirt.'],
    [null,530,3636,20,'Özyineleme sınırı aşıldı. Hiyerarşideki döngüleri ve durma koşulunu denetle.'],
    [null,174,1582,6,'Fonksiyonun parametre sayısı hatalı. Beklenen imzayı kontrol et.'],
    ['42P02',null,null,3,'Parametre tanımsız. Hazırlanmış sorgudaki konum numaralarını denetle.'],
    ['42P08',null,null,3,'Parametre türü belirsiz. Kullanım yerlerine ortak bir tür ver.'],
    ['42P18',null,null,3,'Parametre türü çıkarılamadı. CAST ile beklenen türü açıkça belirt.'],
    ['42725',null,null,6,'Birden çok fonksiyon imzası eşleşiyor. Argümanları hedef türe dönüştür.'],
    ['42P20',null,null,17,'Pencere tanımı geçersiz. OVER konumunu ve çerçeve sınırlarını incele.'],
    ['42P19',null,null,20,'Özyinelemeli başvuru hatalı. Başlangıç ve tekrar adımlarını ayır.'],
    ['42P09',null,null,10,'Takma ad belirsiz. İç ve dış sorgulara farklı adlar ver.'],
    ['42602',null,1103,27,'Nesne adı geçersiz. Tanımlayıcı kurallarını ve tırnak kullanımını kontrol et.'],
    ['42622',103,1059,27,'Tanımlayıcı çok uzun. Daha kısa bir nesne adı seç.'],
    [null,null,1050,27,'Tablo zaten var. Mevcut tablo tanımını incele ve doğru şemada olduğunu doğrula.'],
    [null,null,1046,0,'Veritabanı seçilmedi. DBeaver bağlantısındaki aktif veritabanını belirle.'],
    [null,null,1140,9,'Grupsuz toplamla birlikte tekil sütun seçildi. Gruplama düzeyini belirle.'],
    [null,null,1248,12,'Türetilmiş tablonun adı eksik. Parantez sonuna bir takma ad ekle.'],
    [null,null,1051,27,'Tablo tanınmadı. Şema ve tablo adının harf büyüklüğünü kontrol et.']
  ]);
  grup('Veri ve dönüşüm',[
    ['22012',8134,1365,4,'Sıfıra bölme. Tanımsız oranın NULL olması isteniyorsa paydayı NULLIF ile koru.'],
    ['22003',8115,1264,6,'Sayı hedef aralığını aşıyor. Ara hesapların türünü ve basamak sınırlarını incele.'],
    ['22001',2628,1406,6,'Metin sütuna sığmıyor. Hedef uzunluğu ve kaynak değeri karşılaştır.'],
    ['22P02',245,1366,6,'Değer hedef türe çevrilemedi. Geçersiz karakterleri ve sütun türünü incele.'],
    ['22007',241,1292,7,'Tarih veya değer biçimi geçersiz. Girdi biçimini ve dönüşümün uygulandığı sütunu doğrula.'],
    ['22008',242,null,7,'Tarih alanı sınır dışında. Gün ve ay sırasını ve hedef tarih aralığını incele.'],
    ['42804',206,null,8,'Veri türleri uyuşmuyor. CASE dallarıyla atama hedeflerini aynı türe getir.'],
    ['42846',529,null,6,'İstenen tür dönüşümü desteklenmiyor. Kaynak ve hedef türü karşılaştır.'],
    ['42P21',468,1267,6,'Karşılaştırma kuralları uyuşmuyor. Metinlerin collation ayarlarını incele.'],
    ['2201B',null,1139,21,'Düzenli ifade geçersiz. Kaçışları ve eşleşmeyen parantezleri kontrol et.'],
    [null,13609,3140,22,'JSON belgesi geçersiz. Anahtarların çift tırnaklarını ve dizi ayraçlarını incele.'],
    [null,13607,3143,22,'JSON yolu geçersiz. Kök işaretini ve dizi indislerini kontrol et.'],
    ['22011',537,null,6,'Alt metin uzunluğu geçersiz. Ayıracın bulunmadığı satırları ayrı ele al.'],
    ['2201E',3623,null,6,'Matematiksel girdi tanım kümesi dışında. Logaritma için pozitif değerleri kullan.'],
    ['2201F',null,null,6,'Kuvvet fonksiyonunun argümanı geçersiz. Tabanı ve üssü kontrol et.'],
    ['2201W',null,null,5,'LIMIT veya FETCH satır sayısı geçersiz. Negatif değerleri incele.'],
    ['2201X',10742,null,5,'Satır atlama miktarı geçersiz. OFFSET için negatif olmayan sayı kullan.'],
    ['22015',null,null,7,'Zaman aralığı kapasiteyi aşıyor. Birimleri ve girdi büyüklüğünü kontrol et.'],
    ['22021',null,null,6,'Karakter kodlaması geçersiz. İstemci ve dosya kodlamasını karşılaştır.'],
    ['22P05',null,null,6,'Karakter hedef kodlamada gösterilemiyor. Kaynak metnin kodlamasını incele.'],
    ['22023',null,null,6,'Parametre değeri geçersiz. Fonksiyonun kabul ettiği sınırları kontrol et.'],
    ['22P04',null,null,24,'COPY verisi beklenen biçimde değil. Ayraç, tırnak ve alan sayısını kontrol et.'],
    [null,8152,1265,6,'Değer kesiliyor. Uzunluk ve hassasiyet kaybına yol açan dönüşümü bul.'],
    [null,8114,null,6,'Tür dönüşümünde hata oluştu. TRY_CONVERT ile sorunlu satırları belirle.'],
    [null,248,null,6,'Metindeki sayı tam sayı sınırını aşıyor. Hedef türün aralığını incele.'],
    [null,null,1411,7,'Fonksiyon girdisi geçersiz. STR_TO_DATE kullanıyorsan tarih maskesini karşılaştır.'],
    [null,null,1525,7,'Geçersiz tarih veya zaman değeri. Ay uzunluğunu ve artık yılı kontrol et.'],
    [null,null,1300,6,'Karakter dizisi geçersiz. Bağlantı ve sütun karakter kümelerini karşılaştır.']
  ]);
  grup('Tablo ve bütünlük',[
    ['23505',2627,1062,27,'Tekillik ihlali. Aynı anahtarı taşıyan kaynak ve hedef kayıtlarını bul.'],
    ['23502',515,1048,4,'Zorunlu sütuna NULL yazılıyor. Eksik değerin hangi adımda oluştuğunu bul.'],
    ['23503',547,1452,27,'Bütünlük kısıtı ihlal edildi. Kısıt adını, üst kaydı ve işlem sırasını kontrol et.'],
    ['23514',null,3819,27,'CHECK koşulu sağlanmadı. Kısıt ifadesini yeni satırın değerleriyle karşılaştır.'],
    ['42P07',2714,null,27,'Nesne adı zaten kullanılıyor. Oluşturma öncesinde şemadaki nesneleri incele.'],
    ['42701',2705,1060,27,'Sütun adı yinelenmiş. Tablo tanımındaki adları karşılaştır.'],
    ['42P16',null,null,27,'Tablo tanımı geçersiz. Anahtarları, sütunları ve kısıtları birlikte incele.'],
    ['42P17',null,null,27,'Nesne tanımı geçersiz. İfadelerin bu nesne türünde desteklendiğini doğrula.'],
    ['42710',null,1061,28,'Nesne adı çakışıyor. Aynı adlı kısıt veya indeksi denetle.'],
    ['42704',null,1091,28,'Başvurulan nesne bulunamadı. Nesnenin gerçek adını ve şemasını kontrol et.'],
    ['2BP01',3726,3730,28,'Nesneye bağlı başka kayıt veya tanımlar var. Önce bağımlılıkları listele.'],
    ['42830',1776,1822,27,'Yabancı anahtar hedefi uygun değil. Üst tablodaki anahtar sırasını kontrol et.'],
    ['42P06',null,null,30,'Şema zaten var. Etkin arama yolunu ve şema listesini incele.'],
    ['3F000',2760,null,30,'Şema bulunamadı veya kullanılamıyor. Adını ve erişim iznini doğrula.'],
    ['23P01',null,null,27,'Dışlama kısıtı ihlal edildi. Çakışan aralıkları kontrol et.'],
    [null,2601,null,27,'Tekil indekste çakışma var. İndeksin kapsadığı sütunları incele.'],
    [null,544,null,24,'Otomatik kimlik alanına açık değer verildi. INSERT sütun listesini doğrula.'],
    [null,8102,null,24,'Kimlik sütunu güncellenemez. SET listesindeki otomatik alanları kontrol et.'],
    [null,8672,null,25,'MERGE aynı hedef satırı birden çok kez değiştiriyor. Kaynak anahtarlarını grupla.'],
    [null,4902,null,28,'Değiştirilecek nesne görünmüyor. Şema, nesne adı ve yetkiyi doğrula.'],
    [null,null,1451,27,'Üst kayda bağlı alt satırlar var. Değişiklikten önce ilişkileri listele.'],
    [null,null,1364,24,'Varsayılanı olmayan zorunlu alan eksik. INSERT listesini kontrol et.'],
    [null,null,1068,27,'Birden çok birincil anahtar tanımlandı. Bileşik anahtarı tek tanımda yaz.'],
    [null,null,1072,27,'Anahtar sütunu tabloda yok. Sütun adını tablo tanımıyla karşılaştır.'],
    [null,null,1075,27,'Otomatik artan sütun tanımı geçersiz. AUTO_INCREMENT sayısını ve indeksini denetle.'],
    [null,null,3780,27,'Yabancı anahtar sütunları uyumsuz. Tür, işaret ve karakter kümesini karşılaştır.'],
    [null,null,1824,27,'Üst tablo açılamadı. Şema adını ve oluşturma sırasını kontrol et.'],
    [null,null,1093,24,'Hedef tablo aynı alt sorguda okunuyor. Kaynak ve güncelleme aşamalarını ayır.']
  ]);
  grup('İşlem ve bağlantı',[
    ['40P01',1205,1213,26,'Kilitlenme döngüsü oluştu. Erişim sırasını ve işlemin geri alınan kısmını kontrol et.'],
    ['55P03',1222,1205,26,'Kilit alınamadı. Bekleyen ve kilidi tutan işlemleri incele.'],
    ['40001',3960,null,26,'Eşzamanlı değişiklik işlemi engelledi. İşlemi baştan denemenin güvenli olup olmadığını değerlendir.'],
    ['25006',3906,1792,26,'Salt okunur ortamda yazma denendi. Hedefi ve işlem kipini doğrula.'],
    ['25P02',3930,null,26,'İşlem hata durumunda. Önceki hata mesajını bul ve geri alma kapsamını incele.'],
    ['25001',null,null,26,'Komut açık işlem içinde çalışamıyor. İşlem sınırlarını kontrol et.'],
    ['25P01',3902,null,26,'Etkin işlem bulunamadı. Başlangıç ve bitiş komutlarının aynı bağlantıda olduğunu doğrula.'],
    ['3B001',6401,null,26,'Kayıt noktası bulunamadı. Adını ve geçerli işlem kapsamını kontrol et.'],
    ['57014',null,1317,26,'Sorgu iptal edildi. İstemci zaman aşımı ve iptal isteğini kontrol et.'],
    ['42501',229,1142,30,'Yetki yetersiz. Hedef nesne ve gerekli en dar izni yöneticinle doğrula.'],
    ['28P01',18456,1045,0,'Oturum açılamadı. Kullanıcı, bağlantı hedefi ve kimlik doğrulama ayarlarını kontrol et.'],
    ['3D000',4060,1049,0,'Veritabanı açılamadı. Adını, sunucu adresini ve erişim iznini doğrula.'],
    ['53300',null,1040,0,'Bağlantı sınırına ulaşıldı. Boşta kalan oturumları ve bağlantı havuzunu incele.'],
    ['08006',null,2013,0,'Bağlantı kesildi. İşlemi tekrarlamadan önce son durumunu doğrula.'],
    ['08001',null,2003,0,'Sunucuya bağlantı kurulamadı. Servis, adres ve portu doğrula.'],
    ['57P03',null,null,0,'Sunucu henüz oturum kabul etmiyor. Başlatma veya kurtarma durumunu kontrol et.'],
    ['53100',1105,1114,30,'Depolama alanı yetersiz. İlgili veri dosyasının boş alanını kontrol et.'],
    ['53200',701,null,30,'Bellek yetersiz. Büyük sıralama ve birleştirmelerin kaynak kullanımını incele.'],
    [null,9002,null,26,'İşlem günlüğü dolu. Açık işlemleri ve günlük yeniden kullanım durumunu yöneticinle incele.'],
    [null,null,1044,0,'Veritabanına erişim reddedildi. Hesabın hedef veritabanındaki izinlerini doğrula.'],
    [null,null,2006,0,'Sunucu bağlantısı kapandı. Boşta kalma süresini ve sunucu günlüğünü incele.']
  ]);
  // Ürüne özgü tanılar. Her kaydı en yakın derse bağla.
  function yerel(kategori,liste){
    for(const [ad,no,metin] of liste)hatalar.push({ad:String(ad),no,metin,kategori});
  }
  if(vt==='postgresql')yerel('PostgreSQL',[
    ['08003',0,'Bağlantı yok. Oturumun hâlâ açık olduğunu doğrula.'],
    ['08004',0,'Sunucu bağlantıyı reddetti. Sunucu kayıtlarını ve kabul kurallarını incele.'],
    ['08007',26,'İşlemin sonucu bilinmiyor. Yeniden göndermeden önce kalıcı kayıtları denetle.'],
    ['08P01',0,'Protokol ihlali. İstemci sürümü ve bağlantı aracısını kontrol et.'],
    ['0A000',0,'Özellik desteklenmiyor. Sunucu sürümünü ve komut bağlamını incele.'],
    ['22004',4,'Bu konumda NULL kabul edilmiyor. Eksik değerin kaynağını bul.'],
    ['22005',6,'Atama türü geçersiz. Hedef sütun ile ifadeyi karşılaştır.'],
    ['2200H',30,'Sıra üreteci sınırına ulaştı. Sequence sınırlarını kontrol et.'],
    ['22009',7,'Saat dilimi farkı geçersiz. Saat ve dakika aralığını denetle.'],
    ['2200L',22,'Beklenen XML belgesi bulunamadı. Tek kök elemanı doğrula.'],
    ['2200M',22,'XML belgesi geçersiz. Etiketleri ve kaçışları incele.'],
    ['2200N',22,'XML içeriği geçersiz. Özel karakterleri kontrol et.'],
    ['22025',21,'Kaçış dizisi geçersiz. Desenin sonundaki kaçış karakterini incele.'],
    ['2202E',22,'Dizi indisi hatalı. Alt ve üst sınırları kontrol et.'],
    ['22P03',24,'İkili veri gösterimi geçersiz. Gönderilen türün biçimini doğrula.'],
    ['25P03',26,'İşlem boşta kalma süresini aştı. İşlemin nerede açık kaldığını bul.'],
    ['2D000',26,'İşlem sonlandırma komutu bu bağlamda geçersiz. COMMIT konumunu incele.'],
    ['40003',26,'Deyimin tamamlanıp tamamlanmadığı bilinmiyor. Sonucu doğrulamadan tekrar deneme.'],
    ['42P05',2,'Hazırlanmış sorgu adı kullanılıyor. Aynı oturumdaki sorguları incele.'],
    ['42P11',29,'Cursor tanımı geçersiz. Kaynak sorguyu ve seçenekleri kontrol et.'],
    ['42P13',30,'Fonksiyon tanımı geçersiz. Dönüş türüyle gövdeyi karşılaştır.'],
    ['42P15',30,'Şema tanımı geçersiz. İçindeki nesne adlarını incele.'],
    ['42809',30,'Nesne türü komuta uygun değil. Tablo ve görünüm ayrımını kontrol et.'],
    ['54000',16,'Sunucu uygulama sınırına ulaşıldı. Sorgunun boyutunu ve karmaşıklığını incele.'],
    ['54001',20,'Deyim çok karmaşık. İç içe çağrıları ve özyinelemeyi gözden geçir.'],
    ['54011',27,'Sütun sınırı aşıldı. Gereksiz sütunları belirle.'],
    ['55006',26,'Nesne kullanımda. Açık oturum ve işlemleri incele.'],
    ['57P01',0,'Sunucu yönetim işlemiyle kapatıldı. Servis durumunu doğrula.'],
    ['57P02',0,'Sunucu beklenmedik şekilde durdu. Kurtarma ve günlük kayıtlarını kontrol et.'],
    ['57P05',0,'Boş oturum zaman aşımına uğradı. Bağlantı havuzundaki süreleri incele.'],
    ['P0002',12,'Sorgu satır döndürmedi. Tek sonuç bekleyen koşulu kontrol et.'],
    ['P0003',12,'Beklenenden fazla satır geldi. Tekillik varsayımını denetle.']
  ]);
  if(vt==='sqlserver')yerel('SQL Server',[
    [107,10,'Sütun öneki bir tabloyla eşleşmiyor. Takma adları karşılaştır.'],
    [109,24,'INSERT sütunları değerlerden fazla. Eksik girdiyi belirle.'],
    [110,24,'VALUES listesinde fazla değer var. Hedef sütunları say.'],
    [119,2,'Adlı parametreden sonra konumsal parametre kullanıldı. Kalan adları belirt.'],
    [121,24,'SELECT listesi INSERT hedefinden uzun. Fazla sütunu bul.'],
    [134,2,'Değişken aynı komut grubunda iki kez tanımlanmış. DECLARE satırlarını incele.'],
    [141,2,'Değişken ataması ve sonuç döndürme aynı SELECT içinde. İki komuta ayır.'],
    [144,9,'GROUP BY içinde alt sorgu veya toplama var. Önce iç sorguda hesapla.'],
    [164,9,'Gruplama ifadesi yalnız dış başvurular içeriyor. Yerel sütunları denetle.'],
    [201,2,'Beklenen parametre verilmedi. Yordamın zorunlu parametrelerini kontrol et.'],
    [213,24,'Verilen sütun veya değer sayısı tabloyla uyuşmuyor. Hedef listeyi açık yaz.'],
    [217,20,'İç içe çağrı sınırı aşıldı. Görünüm ve yordam bağımlılıklarını incele.'],
    [257,6,'Örtük dönüşüm desteklenmiyor. Uygun açık dönüşümü belirle.'],
    [262,27,'Veritabanında oluşturma izni yok. Hedef şemayı ve izinleri doğrula.'],
    [319,14,'WITH yakınında hata var. CTE öncesindeki deyimin noktalı virgülünü kontrol et.'],
    [443,29,'Fonksiyonda yan etkili işlem var. Veri değiştiren adımı ayır.'],
    [493,22,'XML nodes sonucu doğrudan kullanıldı. Sütuna bir XML yöntemi uygula.'],
    [535,7,'DATEDIFF sonucu taşma üretti. Birimi veya DATEDIFF_BIG kullanımını değerlendir.'],
    [8117,9,'İşlenen türü bu fonksiyona uygun değil. Toplam alınan sütunu incele.'],
    [8124,13,'Toplamada dış başvuru başka sütunlarla birlikte kullanıldı. Hesabı ayrı katmanda yap.'],
    [8144,2,'Çok fazla parametre verildi. Çağrıyı yordam imzasıyla karşılaştır.'],
    [8155,14,'Türetilmiş sütunun adı yok. Hesaplanan ifadeye AS ile ad ver.'],
    [8156,14,'Aynı sütun adı birden çok kez kullanılmış. CTE sütunlarına farklı adlar ver.'],
    [8169,6,'Metin uniqueidentifier türüne çevrilemedi. GUID biçimini kontrol et.'],
    [8178,3,'Parametreli sorguda beklenen değer verilmedi. Bağlama listesini kontrol et.'],
    [1750,27,'Kısıt veya indeks oluşturulamadı. Önceki hata mesajındaki asıl nedeni incele.'],
    [1753,27,'İlişkili sütunların uzunluğu veya ölçeği farklı. İki tanımı karşılaştır.'],
    [1767,27,'Yabancı anahtar geçersiz tabloya başvuruyor. Şema adını kontrol et.'],
    [1770,27,'Yabancı anahtar geçersiz sütuna başvuruyor. Üst tablonun sütunlarını doğrula.'],
    [1785,27,'Zincirleme değişiklikte döngü veya birden çok yol var. İlişki ağını incele.'],
    [1913,27,'İndeks veya istatistik adı zaten var. Mevcut nesneleri listele.'],
    [3701,28,'Silinmek istenen nesne bulunamadı veya erişilemiyor. Adı ve izni doğrula.'],
    [3903,26,'ROLLBACK için açık işlem yok. Önceki işlem sonlandırmasını bul.'],
    [2812,0,'Saklı yordam bulunamadı. Kontrol sisteminin doğru veritabanına kurulduğunu doğrula.']
  ]);
  if(vt==='mysql')yerel('MySQL',[
    [1007,0,'Veritabanı zaten var. Bağlanılan sunucudaki şemaları kontrol et.'],
    [1008,0,'Belirtilen veritabanı yok. Şema adını doğrula.'],
    [1005,27,'Tablo oluşturulamadı. Alt hata kodunu ve yabancı anahtar tanımlarını incele.'],
    [1016,27,'Tablo dosyası açılamadı. Sunucu günlüğünü kontrol et.'],
    [1022,27,'Anahtar çakışması oluştu. Tekillik kısıtlarını ve mevcut satırları incele.'],
    [1036,24,'Tablo salt okunur. Depolama motoru ve sunucu durumunu kontrol et.'],
    [1041,0,'Sunucu kaynakları yetersiz. Bellek ve bağlantı sayısını incele.'],
    [1053,0,'Sunucu kapanıyor. Yeniden bağlanmadan önce servis durumunu doğrula.'],
    [1056,9,'Bu ifade ile gruplama yapılamıyor. Toplam içeren takma adları kontrol et.'],
    [1063,27,'Sütun özellikleri geçersiz. Tür ile seçeneklerin uyumunu kontrol et.'],
    [1065,2,'Boş sorgu gönderildi. Editörde seçili SQL metnini kontrol et.'],
    [1067,27,'Varsayılan değer geçersiz. Sütun türü ve SQL kipini denetle.'],
    [1069,27,'Çok fazla anahtar tanımlandı. Yinelenen indeksleri incele.'],
    [1070,27,'İndekste çok fazla sütun var. Anahtar uzunluğunu ve sırasını kontrol et.'],
    [1071,27,'İndeks anahtarı çok uzun. Karakter kümesi başına bayt sayısını incele.'],
    [1074,27,'Sütun uzunluğu desteklenen sınırı aşıyor. Metin türünü kontrol et.'],
    [1094,0,'Bağlantı kimliği bulunamadı. Oturumun hâlâ açık olduğunu doğrula.'],
    [1102,0,'Veritabanı adı geçersiz. Adlandırma kurallarını denetle.'],
    [1109,10,'Sorgu tablosu tanınmadı. Takma adın kapsamını kontrol et.'],
    [1110,24,'Sütun birden çok kez belirtildi. INSERT hedef listesini incele.'],
    [1113,27,'Tabloda en az bir sütun olmalı. CREATE TABLE tanımını kontrol et.'],
    [1115,6,'Karakter kümesi tanınmadı. Sunucunun desteklediği adları doğrula.'],
    [1117,27,'Sütun sayısı sınırı aşıldı. Tablo tasarımını gözden geçir.'],
    [1118,27,'Satır boyutu çok büyük. Değişken uzunluklu sütunları incele.'],
    [1130,0,'İstemci adresinden bağlantı kabul edilmiyor. Hesabın sunucu kapsamını kontrol et.'],
    [1143,30,'Sütun erişimi reddedildi. Hesabın ilgili sütundaki iznini doğrula.'],
    [1153,24,'Paket boyutu sınırı aşıldı. Toplu veri aktarımını küçük parçalara ayır.'],
    [1175,24,'Güvenli güncelleme kipi işlemi durdurdu. Önce SELECT ile doğrulanmış anahtar koşulu kullan.'],
    [1215,27,'Yabancı anahtar eklenemedi. İki tablonun motorunu, sütunlarını ve indekslerini karşılaştır.'],
    [1227,30,'İşlem için gerekli yetki yok. Gerekli izni yöneticinle doğrula.'],
    [1235,0,'Bu sürüm özelliği desteklemiyor. Sunucu sürümüyle komutu karşılaştır.'],
    [1253,6,'Karşılaştırma kuralı karakter kümesine uygun değil. İki ayarı birlikte denetle.'],
    [1273,6,'Karşılaştırma kuralı tanınmıyor. Sunucuda kullanılabilir kuralları kontrol et.'],
    [1290,24,'Sunucu seçeneği bu komutu engelliyor. Mesajdaki ayarı ve hedef ortamı doğrula.'],
    [1329,12,'Satır bulunamadı. SELECT INTO koşulunu kontrol et.'],
    [1426,27,'Ondalık hassasiyet çok büyük. DECIMAL tanımını kontrol et.'],
    [1442,24,'Tetikleyici veya fonksiyon aynı tabloyu değiştirmeye çalışıyor. Çağrı zincirini incele.'],
    [1449,29,'Nesnenin tanımlayıcı hesabı bulunamadı. DEFINER bilgisini yöneticinle doğrula.']
  ]);
}
