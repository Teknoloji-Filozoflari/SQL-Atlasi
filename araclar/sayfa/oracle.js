(function(){
'use strict';
const bul=s=>document.querySelector(s);
function oge(t,m){
  const e=document.createElement(t);
  if(m!=null)e.textContent=m;
  return e;
}
// Ad, ders, açıklama, SELECT ifadesi, beklenen sonuç ve isteğe bağlı veri kümesi.
// Grup ve pencere örneklerinde LEVEL ile 1, 2, 3 değerlerini üret.
const ucSatir=' CONNECT BY LEVEL <= 3';
const fonksiyonlar=[];
function kategoriEkle(kategori, satirlar){
  for(const [ad,no,metin,ifade,beklenen,kume] of satirlar){
    const ek=kume==='pencere'?ucSatir+' ORDER BY LEVEL':kume==='grup'?ucSatir:'';
    fonksiyonlar.push({ad,no,metin,kategori,sql:'SELECT '+ifade+' FROM dual'+ek+';',beklenen});
  }
}
kategoriEkle('NULL ve koşullar',[
  ["COALESCE", 4, "Soldan ilk dolu değeri seç.", "COALESCE(NULL, NULL, 'Yok')", "Yok"],
  ["DECODE", 8, "Kodu etikete çevir. Eşleşme yoksa son değeri kullan.", "DECODE(2, 1, 'Yeni', 2, 'Yolda', 'Diğer')", "Yolda"],
  ["GREATEST", 8, "Aynı satırdaki en büyük değeri bul.", "GREATEST(12, 19, 7)", "19"],
  ["LEAST", 8, "Aynı satırdaki en küçük değeri bul.", "LEAST(12, 19, 7)", "7"],
  ["NULLIF", 4, "İki değer eşitse NULL döndür. Sıfıra bölmeyi önleyebilirsin.", "10 / NULLIF(0, 0)", "NULL"],
  ["NVL", 4, "NULL yerine başka bir değer göster.", "NVL(NULL, 0)", "0"],
  ["NVL2", 4, "Değer doluysa ikinci, NULL ise üçüncü ifadeyi seç.", "NVL2(NULL, 'Var', 'Yok')", "Yok"],
]);
kategoriEkle('Metin',[
  ["ASCII", 6, "İlk karakterin sayısal kodunu bul.", "ASCII('ABC')", "65 (AL32UTF8)"],
  ["ASCIISTR", 6, "ASCII dışındaki karakterleri kaçış dizisiyle göster.", "ASCIISTR('Ağ')", "A\\011F"],
  ["CHR", 6, "Sayısal kodu karaktere çevir.", "CHR(65)", "A (AL32UTF8)"],
  ["CONCAT", 6, "İki metni birleştir.", "CONCAT('TR-', '452')", "TR-452"],
  ["INITCAP", 6, "Sözcüklerin ilk harflerini büyüt.", "INITCAP('ankara merkez')", "Ankara Merkez"],
  ["INSTR", 6, "Aranan metnin ilk konumunu bul.", "INSTR('TR-452', '-')", "3"],
  ["INSTRB", 6, "Ayıracın bayt konumunu bul.", "INSTRB('TR-452', '-')", "3 (AL32UTF8)"],
  ["LENGTH", 6, "Karakterleri say.", "LENGTH('Atlas')", "5"],
  ["LENGTHB", 6, "Metnin bayt uzunluğunu ölç.", "LENGTHB('Atlas')", "5 (AL32UTF8)"],
  ["LOWER", 6, "Metni küçük harfe çevir.", "LOWER('ATLAS')", "atlas"],
  ["LPAD", 6, "Kodu soldan sıfırla tamamla.", "LPAD('42', 5, '0')", "00042"],
  ["LTRIM", 6, "Baştaki sıfırları kaldır.", "LTRIM('00042', '0')", "42"],
  ["REPLACE", 6, "Metindeki eşleşmeleri değiştir.", "REPLACE('TR-452', '-', '/')", "TR/452"],
  ["RPAD", 6, "Metni sağdan belirtilen uzunluğa tamamla.", "RPAD('TR', 5, '-')", "TR---"],
  ["RTRIM", 6, "Sondaki ayraçları kaldır.", "RTRIM('Kargo---', '-')", "Kargo"],
  ["SUBSTR", 6, "Metinden belirli bir parçayı al.", "SUBSTR('TR-452', 4, 3)", "452"],
  ["SUBSTRB", 6, "Bayt konumuna göre parça al.", "SUBSTRB('TR-452', 4, 3)", "452 (AL32UTF8)"],
  ["TRANSLATE", 6, "Karakterleri konumlarına göre bire bir değiştir.", "TRANSLATE('A-1/B', '-/', '__')", "A_1_B"],
  ["TRIM", 6, "Baştaki ve sondaki boşlukları temizle.", "TRIM('  Kargo  ')", "Kargo"],
  ["UNISTR", 6, "Unicode kaçış dizisini karaktere çevir.", "UNISTR('A\\0042')", "AB"],
  ["UPPER", 6, "Metni büyük harfe çevir.", "UPPER('kargo')", "KARGO"],
]);
kategoriEkle('Düzenli ifadeler',[
  ["REGEXP_COUNT", 21, "Metindeki rakamları say.", "REGEXP_COUNT('TR-452', '[0-9]')", "3"],
  ["REGEXP_INSTR", 21, "İlk rakamın konumunu bul.", "REGEXP_INSTR('TR-452', '[0-9]')", "4"],
  ["REGEXP_REPLACE", 21, "Telefon numarasından rakam dışındaki karakterleri kaldır.", "REGEXP_REPLACE('555 12-34', '[^0-9]', '')", "5551234"],
  ["REGEXP_SUBSTR", 21, "Takip kodunun sayısal bölümünü çıkar.", "REGEXP_SUBSTR('TR-452', '[0-9]+')", "452"],
]);
kategoriEkle('Sayı',[
  ["ABS", 6, "Farkın mutlak değerini hesapla.", "ABS(-42)", "42"],
  ["ATAN", 6, "Ters tanjantı radyan olarak bul.", "ATAN(0)", "0"],
  ["ATAN2", 6, "İki koordinattan yön açısını radyan olarak bul.", "ATAN2(0, 1)", "0"],
  ["CEIL", 6, "Gerekli kutu sayısını yukarı yuvarla.", "CEIL(25 / 6)", "5"],
  ["COS", 6, "Radyan cinsinden açının kosinüsünü bul.", "COS(0)", "1"],
  ["EXP", 6, "e sayısının kuvvetini hesapla.", "EXP(0)", "1"],
  ["FLOOR", 6, "Tam dolan kutu sayısını aşağı yuvarla.", "FLOOR(25 / 6)", "4"],
  ["LN", 6, "Doğal logaritma hesapla.", "LN(1)", "0"],
  ["LOG", 6, "Belirtilen tabanda logaritma hesapla.", "LOG(10, 100)", "2"],
  ["MOD", 6, "Bölümden kalanı getir.", "MOD(17, 5)", "2"],
  ["POWER", 6, "Bir sayının kuvvetini al.", "POWER(2, 10)", "1024"],
  ["REMAINDER", 6, "Bölümü en yakın tam sayıya yuvarlayıp kalanı hesapla.", "REMAINDER(17, 5)", "2"],
  ["ROUND", 6, "Sayıyı belirtilen basamağa yuvarla.", "ROUND(125.76, 1)", "125,8 (ondalık ayırıcı oturuma bağlı)"],
  ["SIGN", 6, "Değerin işaretini bul.", "SIGN(-42)", "-1"],
  ["SIN", 6, "Radyan cinsinden açının sinüsünü bul.", "SIN(0)", "0"],
  ["SQRT", 6, "Karekök hesapla.", "SQRT(144)", "12"],
  ["TAN", 6, "Radyan cinsinden açının tanjantını bul.", "TAN(0)", "0"],
]);
kategoriEkle('Tarih ve zaman',[
  ["ADD_MONTHS", 7, "Tarihe ay ekle. Ay sonuna dikkat et.", "ADD_MONTHS(DATE '2025-01-31',1)", "28 Şubat 2025 (Miladi takvim)"],
  ["CURRENT_DATE", 7, "Oturum saat dilimindeki tarihi ve saati al.", "CURRENT_DATE", "Oturumun güncel tarihi ve saati (DATE)"],
  ["CURRENT_TIMESTAMP", 7, "Oturum zamanını saat dilimiyle getir.", "CURRENT_TIMESTAMP", "Güncel zaman damgası ve oturum saat dilimi"],
  ["DBTIMEZONE", 7, "Veritabanı saat dilimini öğren.", "DBTIMEZONE", "Veritabanında tanımlı saat dilimi"],
  ["EXTRACT", 7, "Tarihten yılı çıkar.", "EXTRACT(YEAR FROM DATE '2025-04-19')", "2025"],
  ["FROM_TZ", 7, "Zaman damgasına saat dilimi ata.", "FROM_TZ(TIMESTAMP '2025-01-01 12:00:00', '+03:00')", "1 Ocak 2025, 12:00 (+03:00)"],
  ["LAST_DAY", 7, "Ayın son gününü bul.", "LAST_DAY(DATE '2024-02-10')", "29 Şubat 2024 (Miladi takvim)"],
  ["LOCALTIMESTAMP", 7, "Oturum zamanını saat dilimi bilgisi olmadan al.", "LOCALTIMESTAMP", "Oturumun güncel zaman damgası (TIMESTAMP)"],
  ["MONTHS_BETWEEN", 7, "İki ay sonu arasındaki ay sayısını hesapla.", "MONTHS_BETWEEN(DATE '2025-03-31', DATE '2025-02-28')", "1 (Miladi takvim)"],
  ["NUMTODSINTERVAL", 7, "Sayıyı gün veya saat türünde süreye çevir.", "NUMTODSINTERVAL(90, 'MINUTE')", "1 saat 30 dakika"],
  ["NUMTOYMINTERVAL", 7, "Sayıyı yıl ve ay cinsinden süreye çevir.", "NUMTOYMINTERVAL(15, 'MONTH')", "1 yıl 3 ay"],
  ["SESSIONTIMEZONE", 7, "Oturumun saat dilimini öğren.", "SESSIONTIMEZONE", "Oturuma göre bölge adı veya UTC farkı"],
  ["SYSDATE", 7, "Veritabanı sunucusunun tarih ve saatini getir.", "SYSDATE", "Sunucunun o anki tarihi ve saati (DATE)"],
  ["SYSTIMESTAMP", 7, "Sunucu zamanını saat dilimi ve kesirli saniyeyle getir.", "SYSTIMESTAMP", "Sunucunun güncel zaman damgası ve saat dilimi"],
  ["SYS_EXTRACT_UTC", 7, "Saat dilimli zaman damgasını UTC’ye çevir.", "SYS_EXTRACT_UTC(TIMESTAMP '2025-01-01 12:00:00 +03:00')", "1 Ocak 2025, 09:00 UTC"],
  ["TO_CHAR", 7, "Tarihi rapor için metne çevir.", "TO_CHAR(DATE '2025-04-19','DD.MM.YYYY')", "19.04.2025"],
  ["TO_DATE", 7, "Metni açık biçimle tarihe dönüştür.", "TO_DATE('19/04/2025','DD/MM/YYYY')", "19 Nisan 2025"],
  ["TO_DSINTERVAL", 7, "Metinden gün ve saat aralığı oluştur.", "TO_DSINTERVAL('2 03:00:00')", "2 gün 3 saat"],
  ["TO_TIMESTAMP", 7, "Metni zaman damgasına çevir.", "TO_TIMESTAMP('2025-03-10 08:45', 'YYYY-MM-DD HH24:MI')", "10 Mart 2025, 08:45"],
  ["TO_TIMESTAMP_TZ", 7, "Saat dilimi içeren metni zaman damgasına çevir.", "TO_TIMESTAMP_TZ('2025-03-10 08:45 +03:00', 'YYYY-MM-DD HH24:MI TZH:TZM')", "10 Mart 2025, 08:45 (+03:00)"],
  ["TO_YMINTERVAL", 7, "Metinden yıl ve ay aralığı oluştur.", "TO_YMINTERVAL('02-06')", "2 yıl 6 ay"],
  ["TRUNC", 7, "Tarihi ayın ilk gününe indir.", "TO_CHAR(TRUNC(DATE '2025-04-19','MM'),'YYYY-MM-DD')", "2025-04-01"],
]);
kategoriEkle('Tür dönüşümü',[
  ["CAST", 6, "Hedef veri türünü açıkça belirt.", "CAST('42' AS NUMBER)", "42"],
  ["HEXTORAW", 6, "Onaltılık metni ham baytlara çevir.", "HEXTORAW('4142')", "4142 (RAW, iki bayt)"],
  ["RAWTOHEX", 6, "Ham baytları onaltılık metne çevir.", "RAWTOHEX(HEXTORAW('4142'))", "4142"],
  ["TO_CLOB", 6, "Metni büyük karakter nesnesine dönüştür.", "TO_CLOB('Kargo')", "Kargo (CLOB)"],
  ["TO_NCHAR", 6, "Metni ulusal karakter kümesine çevir.", "TO_NCHAR('Atlas')", "Atlas"],
  ["TO_NUMBER", 6, "Metni sayıya çevir.", "TO_NUMBER('0042')", "42"],
  ["VALIDATE_CONVERSION", 6, "Metnin sayıya dönüşebilirliğini sınayıp 1 veya 0 döndür (12.2+).", "VALIDATE_CONVERSION('ABC' AS NUMBER)", "0"],
]);
kategoriEkle('Gruplama ve istatistik',[
  ["AVG", 9, "Aritmetik ortalamayı hesapla.", "AVG(LEVEL)", "2", "grup"],
  ["CORR", 9, "Doğrusal ilişkinin gücünü ve yönünü ölç.", "CORR(LEVEL, 2 * LEVEL)", "1", "grup"],
  ["COUNT", 9, "Satır sayısı ile dolu değer sayısını karşılaştır.", "COUNT(*), COUNT(NULL)", "1 ve 0"],
  ["COVAR_POP", 9, "Anakütle kovaryansını hesapla.", "COVAR_POP(LEVEL, 2 * LEVEL)", "Yaklaşık 1,3333", "grup"],
  ["COVAR_SAMP", 9, "Örneklem kovaryansını hesapla.", "COVAR_SAMP(LEVEL, 2 * LEVEL)", "2", "grup"],
  ["LISTAGG", 19, "Sıralı değerleri tek metinde birleştir.", "LISTAGG(LEVEL, ', ') WITHIN GROUP (ORDER BY LEVEL)", "1, 2, 3", "grup"],
  ["MAX", 9, "En büyük değeri bul.", "MAX(LEVEL)", "3", "grup"],
  ["MEDIAN", 9, "Ortanca değeri bul.", "MEDIAN(LEVEL)", "2", "grup"],
  ["MIN", 9, "En küçük değeri bul.", "MIN(LEVEL)", "1", "grup"],
  ["PERCENTILE_CONT", 9, "Sürekli dağılımda ara değer hesaplayarak ilk çeyreği bul.", "PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY LEVEL)", "1,5", "grup"],
  ["PERCENTILE_DISC", 9, "İlk çeyreği veri kümesindeki değerlerden seç.", "PERCENTILE_DISC(0.25) WITHIN GROUP (ORDER BY LEVEL)", "1", "grup"],
  ["REGR_COUNT", 9, "Her iki değeri de dolu veri çiftlerini say.", "REGR_COUNT(LEVEL, LEVEL + 1)", "3", "grup"],
  ["REGR_INTERCEPT", 9, "Regresyon doğrusunun dikey ekseni kestiği değeri bul.", "REGR_INTERCEPT(2 * LEVEL + 1, LEVEL)", "1", "grup"],
  ["REGR_SLOPE", 9, "Doğrusal regresyon doğrusunun eğimini bul.", "REGR_SLOPE(2 * LEVEL + 1, LEVEL)", "2", "grup"],
  ["STATS_MODE", 9, "En sık tekrarlanan değeri bul.", "STATS_MODE(MOD(LEVEL, 2))", "1", "grup"],
  ["STDDEV", 9, "Örneklem standart sapmasını hesapla. Tek değer için sıfır döner.", "STDDEV(LEVEL)", "1", "grup"],
  ["STDDEV_POP", 9, "Anakütle standart sapmasını hesapla.", "STDDEV_POP(LEVEL)", "Yaklaşık 0,8165", "grup"],
  ["STDDEV_SAMP", 9, "Örneklem standart sapmasını hesapla. Tek değer için NULL döner.", "STDDEV_SAMP(LEVEL)", "1", "grup"],
  ["SUM", 9, "Değerleri topla.", "SUM(LEVEL)", "6", "grup"],
  ["VARIANCE", 9, "Varyansı bul. Tek değer için sıfır döner.", "VARIANCE(LEVEL)", "1", "grup"],
  ["VAR_POP", 9, "Anakütle varyansını hesapla.", "VAR_POP(LEVEL)", "Yaklaşık 0,6667", "grup"],
  ["VAR_SAMP", 9, "Örneklem varyansını hesapla.", "VAR_SAMP(LEVEL)", "1", "grup"],
  ["WIDTH_BUCKET", 9, "Değeri eşit genişlikteki aralıklardan birine yerleştir.", "WIDTH_BUCKET(35, 0, 100, 10)", "4"],
]);
kategoriEkle('Pencere fonksiyonları',[
  ["CUME_DIST", 17, "Birikimli dağılımı hesapla.", "CUME_DIST() OVER (ORDER BY LEVEL)", "1/3, 2/3, 1", "pencere"],
  ["DENSE_RANK", 17, "Eşit değerlere aynı sırayı ver, sıra atlama.", "DENSE_RANK() OVER (ORDER BY CEIL(LEVEL / 2))", "1, 1, 2", "pencere"],
  ["FIRST_VALUE", 18, "Pencerenin ilk değerini getir.", "FIRST_VALUE(LEVEL) OVER (ORDER BY LEVEL)", "1, 1, 1", "pencere"],
  ["LAG", 18, "Bir önceki satırın değerini al.", "LAG(LEVEL) OVER (ORDER BY LEVEL)", "NULL, 1, 2", "pencere"],
  ["LAST_VALUE", 18, "Tüm pencerenin son değerini getir. Çerçeveyi sona kadar genişlet.", "LAST_VALUE(LEVEL) OVER (ORDER BY LEVEL ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING)", "3, 3, 3", "pencere"],
  ["LEAD", 18, "Bir sonraki satırın değerini getir.", "LEAD(LEVEL) OVER (ORDER BY LEVEL)", "2, 3, NULL", "pencere"],
  ["NTH_VALUE", 18, "O anki pencerenin ikinci değerini bul.", "NTH_VALUE(LEVEL, 2) OVER (ORDER BY LEVEL)", "NULL, 2, 2", "pencere"],
  ["NTILE", 17, "Satırları iki dengeli gruba böl.", "NTILE(2) OVER (ORDER BY LEVEL)", "1, 1, 2", "pencere"],
  ["PERCENT_RANK", 17, "Sıralamadaki göreli konumu hesapla.", "PERCENT_RANK() OVER (ORDER BY LEVEL)", "0, 0.5, 1", "pencere"],
  ["RANK", 17, "Eşit değerlere aynı sırayı ver, sonraki sırayı atla.", "RANK() OVER (ORDER BY CEIL(LEVEL / 2))", "1, 1, 3", "pencere"],
  ["RATIO_TO_REPORT", 17, "Her değerin toplamdaki payını bul.", "RATIO_TO_REPORT(LEVEL) OVER ()", "1/6, 1/3, 1/2", "pencere"],
  ["ROW_NUMBER", 17, "Sıralanan satırlara sıra numarası ver.", "ROW_NUMBER() OVER (ORDER BY LEVEL)", "1, 2, 3", "pencere"],
]);
kategoriEkle('JSON',[
  ["JSON_ARRAY", 22, "Değerlerden JSON dizisi üret (12.2+).", "JSON_ARRAY(1, 2, 3)", "[1,2,3]"],
  ["JSON_ARRAYAGG", 22, "Satırları sıralı JSON dizisinde topla (12.2+).", "JSON_ARRAYAGG(LEVEL ORDER BY LEVEL)", "[1,2,3]", "grup"],
  ["JSON_OBJECT", 22, "Alan ve değerden JSON nesnesi üret (12.2+).", "JSON_OBJECT('id' VALUE 42)", "{\"id\":42}"],
  ["JSON_QUERY", 22, "JSON belgesinden dizi çıkar (12c+).", "JSON_QUERY('{\"ids\":[1,2]}', '$.ids')", "[1,2]"],
  ["JSON_VALUE", 22, "JSON belgesinden tek değer oku (12c+).", "JSON_VALUE('{\"id\":42}', '$.id' RETURNING NUMBER)", "42"],
]);
kategoriEkle('Oturum ve sistem',[
  ["DUMP", 6, "İfadenin iç veri türünü ve baytlarını incele.", "DUMP('A')", "Typ=96 Len=1: 65 (AL32UTF8)"],
  ["SYS_CONTEXT", 51, "Oturumu açan kullanıcı adını öğren.", "SYS_CONTEXT('USERENV', 'SESSION_USER')", "Bağlantıyı açan kullanıcı"],
  ["USER", 51, "Geçerli kullanıcı adını getir.", "USER", "Sorguyu çalıştıran kullanıcı"],
  ["VSIZE", 6, "Değerin kapladığı bayt sayısını bul.", "VSIZE('ABC')", "3 (AL32UTF8)"],
]);
const hatalar=[];
function hataEkle(kategori,satirlar){
  for(const [ad,no,metin] of satirlar)hatalar.push({ad,no,metin,kategori});
}
hataEkle('Sorgu yazımı',[
  ["ORA-00900", 2, "Geçersiz SQL deyimi. DBeaver’da komutun tamamını seç. SQL*Plus komutlarını doğrudan SQL olarak gönderme."],
  ["ORA-00903", 2, "Geçersiz tablo adı. FROM sonrasında nesne adını ve çift tırnak kullanımını kontrol et."],
  ["ORA-00904", 13, "Geçersiz sütun veya ad. Tablo takma adını ve sütunun hangi sorgu katmanında göründüğünü kontrol et."],
  ["ORA-00905", 2, "Anahtar sözcük eksik. JOIN sonrasında ON, CASE içinde THEN gibi gerekli sözcükleri kontrol et."],
  ["ORA-00906", 2, "Sol parantez eksik. Fonksiyon çağrısı veya sütun listesinin başlangıcını kontrol et."],
  ["ORA-00907", 2, "Sağ parantez eksik. İç içe çağrıları içeriden dışarıya incele ve parantez içindeki sözdizimini doğrula."],
  ["ORA-00909", 6, "Fonksiyona yanlış sayıda parametre verildi. Örneğin NVL iki ifade bekler."],
  ["ORA-00911", 2, "Geçersiz karakter. Kopyalanan tipografik tırnakları ve sürücüye gönderilen sondaki noktalı virgülü kontrol et."],
  ["ORA-00913", 12, "Fazla değer var. INSERT hedef sütunlarıyla SELECT listesini veya alt sorgunun sütun sayısını karşılaştır."],
  ["ORA-00917", 2, "Virgül eksik. Sütun ve değer listelerindeki ayraçları kontrol et."],
  ["ORA-00918", 11, "Sütun adı belirsiz. Birden fazla tabloda bulunan sütuna tablo takma adını ekle."],
  ["ORA-00919", 6, "Geçersiz fonksiyon çağrısı. Adın ve parametre biçiminin Oracle sürümünde desteklendiğini doğrula."],
  ["ORA-00920", 3, "Karşılaştırma işleci geçersiz. WHERE ve ON koşullarındaki işleçleri denetle. Eşitlik için tek = kullan."],
  ["ORA-00921", 2, "SQL deyimi beklenmedik yerde bitti. Komutun son satırının da seçildiğini doğrula."],
  ["ORA-00923", 2, "FROM beklenen yerde bulunamadı. SELECT listesindeki virgülleri ve takma adları kontrol et."],
  ["ORA-00928", 12, "SELECT eksik. WITH tanımından sonra ana sorguyu veya görünümün AS sonrasını kontrol et."],
  ["ORA-00932", 8, "Veri türleri uyuşmuyor. CASE dalları ve karşılaştırmalarda aynı türü kullan veya açık dönüşüm yap."],
  ["ORA-00933", 5, "SQL komutu uygun biçimde bitmedi. Fazladan sözcükleri, LIMIT kullanımını ve ORDER BY konumunu kontrol et."],
  ["ORA-00934", 9, "Grup fonksiyonu burada kullanılamaz. Toplamı süzen koşulu WHERE yerine HAVING içinde değerlendir."],
  ["ORA-00936", 2, "İfade eksik. FROM öncesinde fazladan virgül veya işleçten sonra eksik değer ara."],
  ["ORA-00937", 9, "Toplamla birlikte gruplandırılmamış sütun seçildi. İstenen satır düzeyine göre GROUP BY veya OVER kullan."],
  ["ORA-00947", 24, "Değer sayısı yetersiz. INSERT sütunlarıyla VALUES listesini aynı sırada karşılaştır."],
  ["ORA-00979", 9, "İfade GROUP BY içinde yok. SELECT, HAVING ve ORDER BY ifadelerini gruplama düzeyiyle karşılaştır."],
  ["ORA-00998", 9, "Görünümdeki hesaplanan sütuna AS ile bir ad ver."],
  ["ORA-01427", 12, "Tek değer beklenen alt sorgu birden fazla satır döndürdü. Alt sorguyu ayrı çalıştır. Birden çok eşleşme isteniyorsa IN kullan."],
  ["ORA-01489", 19, "Birleştirilmiş metin çok uzun. LISTAGG çıktısının uzunluğunu ölç. Kısaltma kabul ediliyorsa 12.2 ve üstünde ON OVERFLOW TRUNCATE kullan."],
  ["ORA-01741", 2, "Boş tanımlayıcı kullanıldı. İki çift tırnak arasına geçerli bir ad yaz. Metin sabitleri için tek tırnak kullan."],
  ["ORA-01756", 3, "Metnin kapanış tırnağı eksik. Metin içindeki tek tırnağı iki kez yaz."],
  ["ORA-01785", 15, "Küme sorgusunun sıralama ifadesi geçersiz. Sonuç listesindeki bir sütun konumunu veya dış sorguyu kullan."],
  ["ORA-01789", 15, "Birleştirilen sorguların sütun sayıları farklı. UNION, INTERSECT veya MINUS taraflarını karşılaştır."],
  ["ORA-01790", 15, "Küme sorgusunda aynı sıradaki sütun türleri uyuşmuyor. Gerekirse CAST ile ortak türe dönüştür."],
  ["ORA-01791", 5, "DISTINCT ile seçilmeyen ifade sıralamada kullanıldı. Sıralamanın tekil sonuçlarda ne anlama geldiğini belirle."],
  ["ORA-01795", 3, "IN listesinin sürüme özgü sınırı aşıldı. Değerleri satırlardan okuyan bir alt sorgu kullan."],
  ["ORA-30483", 17, "Pencere fonksiyonu bu konumda kullanılamaz. Analitik değeri iç sorguda hesaplayıp dış sorguda filtrele."],
]);
hataEkle('Veri ve tarih',[
  ["ORA-01476", 4, "Sıfıra bölme. Paydası sıfır olan satırları bul. Tanımsız oran NULL olacaksa paydada NULLIF kullan."],
  ["ORA-01722", 6, "Geçersiz sayı. Metin sütunundaki sayısal olmayan değerleri, örtük dönüşümleri ve ondalık ayırıcıyı kontrol et."],
  ["ORA-01821", 7, "Tarih biçimi tanınmadı. Biçim maskesinde ay için MM, dakika için MI kullandığından emin ol."],
  ["ORA-01830", 7, "Biçim maskesi tüm girdiyi kapsamıyor. Tarihten sonra saat bilgisi kalıp kalmadığını incele."],
  ["ORA-01839", 7, "Bu ay için gün geçersiz. Özellikle 29 Şubat üzerine yıl aralığı eklenen hesapları kontrol et."],
  ["ORA-01840", 7, "Tarih metni biçimden kısa. Eksik gün, ay veya yıl parçalarını denetle."],
  ["ORA-01841", 7, "Yıl aralık dışında veya sıfır. Kaynaktaki yıl bilgisini ve tarih maskesini kontrol et."],
  ["ORA-01843", 7, "Geçersiz ay. Ay ve gün sırasını, yazılı ay adlarında NLS_DATE_LANGUAGE değerini kontrol et."],
  ["ORA-01847", 7, "Gün ayın sınırları dışında. Kaynak tarihin ay uzunluğunu ve artık yılı kontrol et."],
  ["ORA-01858", 7, "Sayı beklenen yerde başka karakter bulundu. Tarih maskesinde MM ile MON kullanımını karşılaştır."],
  ["ORA-01861", 7, "Metin biçim maskesiyle eşleşmiyor. Açık bir maske kullan. DATE sütununa tekrar TO_DATE uygulama."],
  ["ORA-01878", 7, "Belirtilen zaman mevcut değil. Saat dilimi geçişinde atlanan yerel saatleri incele."],
  ["ORA-01882", 7, "Saat dilimi bölgesi bulunamadı. Bölge adını ve istemci ile sunucunun saat dilimi dosyalarını kontrol et."],
  ["ORA-12704", 6, "Karakter kümeleri uyuşmuyor. VARCHAR2 ve NVARCHAR2 ifadelerinin birleştiği noktayı bul."],
  ["ORA-40441", 22, "JSON sözdizimi hatalı. Anahtar tırnaklarını, kaçışları ve son elemandan sonraki virgülleri kontrol et."],
  ["ORA-40478", 22, "JSON çıktısı dönüş türüne sığmıyor. Destekleyen sürüm ve fonksiyonlarda RETURNING CLOB seçeneğini incele."],
]);
hataEkle('Tablolar ve işlemler',[
  ["ORA-00001", 24, "Tekillik kısıtı ihlal edildi. Kısıtın sütunlarını bul ve aynı anahtarı taşıyan kayıtları karşılaştır."],
  ["ORA-00054", 26, "Kaynak kilitli. İşlemi engelleyen oturumu yöneticinle incele."],
  ["ORA-00060", 26, "Kilitlenme döngüsü oluştu. İşlemlerin kaynaklara erişim sırasını karşılaştır ve geri alma kapsamını incele."],
  ["ORA-01002", 34, "Cursor okuma sırası bozuldu. FOR UPDATE döngüsündeki COMMIT ile sonraki FETCH arasındaki ilişkiyi incele."],
  ["ORA-01400", 24, "Zorunlu sütuna NULL ekleniyor. INSERT eşlemesini ve Oracle’ın boş metni NULL kabul ettiğini kontrol et."],
  ["ORA-01407", 24, "Zorunlu sütun NULL olarak güncelleniyor. SET ifadesini ve satır döndürmeyen alt sorguları incele."],
  ["ORA-01438", 24, "Sayı sütunun hassasiyetini aşıyor. NUMBER(p,s) tanımıyla yuvarlama sonrası basamak sayısını karşılaştır."],
  ["ORA-01555", 26, "Tutarlı okuma için gereken eski veri artık yok. Sorgu süresini ve UNDO kullanımını incele."],
  ["ORA-02290", 24, "CHECK koşulu sağlanmadı. Adı verilen kısıtın koşulunu girilen değerlerle karşılaştır."],
  ["ORA-02291", 24, "Üst kayıt bulunamadı. Yabancı anahtar değerinin başvurduğu kaydı ve işlem sırasını kontrol et."],
  ["ORA-02292", 24, "Bağlı alt kayıtlar var. Üst kaydı değiştirmeden önce ilişkili satırları ve iş kuralını incele."],
  ["ORA-08177", 26, "Serileştirilebilir işlem eşzamanlı değişiklikle çakıştı. Uygulamanın işlemi baştan güvenle deneyip deneyemeyeceğini kontrol et."],
  ["ORA-12899", 24, "Değer sütuna sığmıyor. LENGTH ve LENGTHB sonuçlarını sütunun CHAR veya BYTE sınırıyla karşılaştır."],
  ["ORA-30926", 25, "Kaynak satırlar kararlı bir eşleşme vermiyor. MERGE anahtarında aynı hedefe giden birden çok kaynak satırı ara."],
  ["ORA-38104", 25, "MERGE eşleşmesinde kullanılan sütun güncellenemez. ON ve UPDATE SET listelerini karşılaştır."],
]);
hataEkle('PL/SQL',[
  ["ORA-01000", 34, "Açık cursor sınırı aşıldı. Uygulamada kapatılmayan cursor ve sonuç kümelerini kontrol et."],
  ["ORA-01008", 41, "Bazı bağlama değişkenlerine değer verilmedi. SQL içindeki yer tutucularla USING listesini karşılaştır."],
  ["ORA-01036", 41, "Bağlama değişkeninin adı veya konumu hatalı. Sürücüye verilen parametreleri sorguyla eşleştir."],
  ["ORA-01403", 33, "Kayıt bulunamadı. SELECT INTO koşulunu kontrol et ve boş sonuç bekleniyorsa NO_DATA_FOUND durumunu işle."],
  ["ORA-01422", 33, "Tek satır bekleyen sorgu birden fazla satır döndürdü. Anahtarı kontrol et veya çoklu sonuç için cursor kullan."],
  ["ORA-04068", 37, "Paketin oturumdaki durumu kaybedildi. Yeniden derlemeleri ve uygulamanın başlangıç adımlarını kontrol et."],
  ["ORA-04091", 38, "Satır tetikleyicisi değişmekte olan tabloya erişiyor. Satır değerleri için :NEW ve :OLD kullan, toplu okumayı deyim sonuna taşı."],
  ["ORA-04098", 38, "Tetikleyici geçersiz ve yeniden doğrulanamadı. USER_ERRORS içindeki tetikleyici mesajlarını incele."],
  ["ORA-06502", 31, "Sayısal değer veya atama hatası. Değişken uzunluğunu, basamak sınırını ve tür dönüşümlerini kontrol et."],
  ["ORA-06503", 36, "Fonksiyon değer döndürmeden bitti. Tüm başarılı dallarda RETURN bulunduğunu doğrula."],
  ["ORA-06508", 37, "Çağrılan program birimi bulunamadı. Paket gövdesinin durumuna ve derleme hatalarına bak."],
  ["ORA-06511", 34, "Cursor zaten açık. Yeniden OPEN öncesinde açma ve kapatma akışını incele."],
  ["ORA-06512", 35, "PL/SQL çağrı yığınındaki satır bilgisi. Asıl nedeni bulmak için eşlik eden hata kodunu ve belirtilen satırı oku."],
  ["ORA-06530", 42, "Başlatılmamış nesneye erişildi. Alan atamasından önce nesne kurucusunun çağrıldığını doğrula."],
  ["ORA-06531", 39, "Koleksiyon başlatılmadı. İç içe tablo veya VARRAY için önce kurucuyu çağır."],
  ["ORA-06532", 39, "Koleksiyon indisi izin verilen sınırın dışında. Başlangıç indisini ve VARRAY üst sınırını kontrol et."],
  ["ORA-06533", 39, "İndis ayrılmış eleman sayısını aşıyor. Atamadan önce koleksiyonun boyutunu ve EXTEND kullanımını incele."],
  ["ORA-06550", 31, "PL/SQL derleme hatası. Satır ve sütun bilgisini takip eden PLS mesajını oku."],
  ["ORA-24381", 40, "Toplu DML sırasında hata oluştu. SAVE EXCEPTIONS sonrasında SQL%BULK_EXCEPTIONS ile satır indislerini ve kodları eşleştir."],
]);
hataEkle('Bağlantı ve yönetim',[
  ["ORA-00942", 44, "Tablo veya görünüm bulunamadı. Şema adını, nesnenin varlığını ve erişim yetkini kontrol et."],
  ["ORA-00955", 24, "Nesne adı zaten kullanımda. USER_OBJECTS içinde aynı isimle kayıtlı nesnenin türünü kontrol et."],
  ["ORA-01013", 49, "İşlem iptal edildi. İstemcideki iptal isteğini ve sorgu zaman aşımını kontrol et."],
  ["ORA-01017", 0, "Oturum açılamadı. Kullanıcı adını, parolayı ve bağlandığın servisi kontrol et."],
  ["ORA-01031", 51, "Yetki yetersiz. İşlem için gerekli en dar nesne yetkisini kontrol et. Saklı yordamda doğrudan verilen yetkileri incele."],
  ["ORA-01033", 50, "Veritabanı açılıyor veya kapanıyor. Hizmetin hazır olduğunu yöneticinle doğrula."],
  ["ORA-01034", 50, "Oracle örneği kullanılamıyor. Hedef örneği ve servis durumunu kontrol et."],
  ["ORA-01045", 51, "Kullanıcının oturum açma yetkisi yok. Hedef PDB ve CREATE SESSION yetkisini yöneticinle doğrula."],
  ["ORA-01652", 52, "Geçici segment genişletilemedi. Hata mesajındaki alanı ve sorgunun sıralama veya hash işlemlerini incele."],
  ["ORA-01653", 52, "Tablo için yeni alan ayrılamadı. Tablespace ve veri dosyası sınırlarını yöneticinle kontrol et."],
  ["ORA-01950", 52, "Tablo alanında kota yetersiz. Nesne sahibinin ilgili tablespace kotasını yöneticinle incele."],
  ["ORA-03113", 50, "Sunucuyla iletişim beklenmedik biçimde kesildi. Zamanı kaydet ve sunucu günlüğünü yöneticinle incele."],
  ["ORA-03114", 50, "Oracle bağlantısı yok. Önceki bağlantı hatasını ve açık işlemin durumunu kontrol et."],
  ["ORA-04063", 37, "Görünüm veya program biriminde hata var. USER_ERRORS kayıtlarını ve bağımlılıkların durumunu incele."],
  ["ORA-12154", 0, "Bağlantı adı çözülemedi. TNS takma adını ve istemcinin kullandığı yapılandırma dizinini doğrula."],
  ["ORA-12170", 0, "Bağlantı zaman aşımına uğradı. Adresi, portu ve gerekli ağ bağlantısını kontrol et."],
  ["ORA-12505", 0, "Listener istenen SID bilgisini tanımıyor. DBeaver’da SID ile servis adı seçimini kontrol et."],
  ["ORA-12514", 50, "Listener servis adını tanımıyor. Bağlantıdaki servis adını doğrula."],
  ["ORA-12541", 50, "Listener bağlantısı kurulamadı. Sunucu adresini ve portu doğrula."],
  ["ORA-12545", 0, "Hedef adres bulunamadı. Sunucu adının yazımını ve isim çözümlemesini kontrol et."],
  ["ORA-28000", 51, "Hesap kilitli. Tekrarlayan hatalı girişleri durdur ve hesap durumunu yöneticinle kontrol et."],
  ["ORA-28001", 51, "Parola süresi doldu. Kurumun onaylı parola yenileme sürecini kullan."],
  ["ORA-28002", 51, "Parola yakında sona erecek. Bildirilen süre içinde kurumun parola yenileme sürecini uygula."],
]);
const arama=bul('#rehber input'),tur=bul('#rehber select'),sonuc=bul('.eslesmeler');
function sade(m){return m.toLocaleLowerCase('tr').replace(/ı/g,'i').normalize('NFD').replace(/[\u0300-\u036f]/g,'')}
const konu=bul('#rehber #konu');
function kategorileriYukle(){
  konu.length=1;
  konu.value='';
  const kaynak=tur.selectedIndex?hatalar:fonksiyonlar;
  for(const ad of new Set(kaynak.map(f=>f.kategori)))konu.add(new Option(ad,ad));
}
function ara(){
  const q=sade(arama.value.trim()).replace(/^ora[ -]?(\d+)/,'ora-$1');
  // ORA-942 yazan da ORA-00942 kaydını bulsun.
  const tamAd=q.replace(/^ora-(\d+)$/,(_,no)=>'ora-'+no.padStart(5,'0'));
  const kaynak=tur.selectedIndex?hatalar:fonksiyonlar;
  const liste=kaynak.filter(f=>
    (!konu.value||konu.value===f.kategori) &&
    [q,tamAd].some(t=>sade([f.ad,f.metin,f.kategori].join(' ')).includes(t))
  );
  const tam=liste.find(f=>sade(f.ad)===tamAd);
  if(tam)liste.sort((a,b)=>Number(b===tam)-Number(a===tam));
  sonuc.replaceChildren();
  for(const kayit of liste){
    const {ad,no,metin,kategori,sql,beklenen}=kayit;
    const d=oge('details'),a=oge('a',no+'. bölüme git');
    a.href='#bolum-'+no;
    d.open=liste.length===1||kayit===tam;
    d.append(oge('summary',ad+' · '+metin.split('. ')[0].replace(/\.$/,'')));
    if(sql){
      const kutu=oge('div'),buton=oge('button','Kopyala');
      kutu.className='kod';buton.className='kopya';buton.dataset.metin=sql;
      kutu.append(oge('pre',sql),buton);
      d.append(oge('p',kategori+' · '+metin),kutu,oge('p','Beklenen sonuç — '+beklenen));
    }else d.append(oge('p',metin));
    d.append(a);sonuc.append(d);
  }
  bul('#rehber [role=status]').textContent=liste.length?liste.length+' sonuç':'Sonuç bulunamadı. Aramayı veya filtreyi değiştir.';
  sonuc.scrollTop=0;
}
arama.oninput=function(){
  const q=sade(this.value.trim());
  const onceki=tur.selectedIndex;
  if(/^(ora(?:-| ?\d)\d*|\d+)$/.test(q))tur.selectedIndex=1;
  else if(q&&fonksiyonlar.some(f=>sade(f.ad)===q))tur.selectedIndex=0;
  if(onceki!==tur.selectedIndex)kategorileriYukle();
  ara();
};
tur.onchange=function(){arama.value='';kategorileriYukle();ara()};
konu.onchange=ara;
kategorileriYukle();
ara();

// Senaryolar derslerdeki mevcut çözüm kayıtlarını paylaşır.
const senaryolar=[];
for(const [ad,istek,adimlar] of [
  ['Tahsilat kontrolü','Finans ekibi eksik ödemeleri araştırıyor. Ödeme bulunmayan gönderileri de rapora kat. Aynı tutarda iki ödeme varsa ikisini de say.',[['11.2','Hiç ödeme almayanlar'],['11.5','Müşteri bazında tahsilat']]],
  ['Kargo hareketleri','Destek ekibi bir gönderinin bugün nerede olduğunu ve ödeme anında nerede bulunduğunu ayrı ayrı görmek istiyor. Son hareketi seçerken eşit tarihlere dikkat et.',[['17.1','Son hareket'],['70.2','Ödeme anındaki konum']]],
  ['Personel raporu','İnsan kaynakları geçmişte verilen ödülleri denetliyor. Bugünkü görevle ödül günündeki görevi birbirine karıştırma.',[['72.2','Güncel görev'],['72.1','Ödül tarihindeki görev'],['72.8','Personel dosyası']]],
  ['Yavaş rapor','Raporun sonucunu değiştirmeden gereksiz taramaları azalt. Önce 46. bölümdeki arşiv örneğini kur ve değişiklik öncesi planı sakla.',[['46.1','Tek tarama'],['46.2','Sıralama maliyeti'],['46.3','OR koşulu']]],
  ['Ay sonu kapanışı','Finans ekibi Mart ödemelerini kontrol ediyor. Aynı anda gelen ödemeleri kimlik sırasıyla biriktir. Ayın son bakiyesini yöntem raporundaki Mart ara toplamıyla karşılaştır. Şube cirosunda ise önceki faaliyet ayını esas al.',[['18.2','Birikmiş ödeme'],['19.1','Yönteme göre ara toplamlar'],['18.3','Şube cirosunun değişimi']]],
  ['Geciken teslimatlar','Operasyon ekibi en uzun beş beklemeyi araştırıyor. Varıştan dağıtıma geçişi 96 saati aşan gönderileri ayrıca bul. Araya başka bir hareket girdiyse bu ikinci listeye alma.',[['18.4','En uzun beş bekleme'],['23.2','Varıştan dağıtıma gecikme']]],
  ['Geçmişe dönük inceleme','Destek ekibine 15 Şubat 2026 kapanışındaki durumu ver. Sonra 1031 numaralı gönderinin hareketleriyle ödemelerini zaman sırasına diz. Ödeme satırında o anda geçerli şubeyi göster.',[['70.3','Gün sonu görüntüsü'],['70.4','Ödeme ve hareket çizelgesi']]],
  ['Rapor denetimi','İki rapor hata vermeden yanlış sonuç üretiyor. İlkinde şikâyeti olduğu bilinen bir kuryeyi seç. İkincisinde bir çalışanın geçmiş derece ve birim bilgilerini kaynak kayıtlarla karşılaştır. Satır sayısı aynı kaldığında bile içerik değişebilir.',[['70.8','Kaybolan şikâyetler'],['72.7','Tarihsel personel bilgileri']]],
  ['Gece veri aktarımı','Yalnızca yerel eğitim şemasında çalış. Yeni müşterileri eklerken mevcut kayıtları güncelle. Ardından kargo gönderen her müşteri için tek özet satırı üret. Hareketleri 50 satırlık paketlerle okurken son eksik paketi de say.',[['25.1','Müşteri listesini birleştir'],['25.2','Müşteri özetini yenile'],['40.2','Paketleri ve toplamı doğrula']]],
  ['Plan tahminlerini doğrulama','İki raporda beklenen ve gerçek satır sayılarını karşılaştır. İlkinde unvan ile sınıf arasındaki bağı, ikincisinde UPPER uygulanmış durum değerlerinin dağılımını incele. Her değişiklikten önce ve sonra tahmini kaydet.',[['76.1','Birbirine bağlı sütunlar'],['76.2','Fonksiyon uygulanmış sütun']]]
]){
  const d=oge('details'),ol=oge('ol');
  d.append(oge('summary',ad),oge('p',istek),ol);
  for(const [no,m] of adimlar){
    const li=oge('li'),a=oge('a',no+' · '+m);a.href='#soru-'+no.replace('.','-');li.append(a);ol.append(li);
  }
  const sayac=oge('span');
  d.firstChild.append(sayac);
  const kutular=adimlar.map(([no])=>bul('#soru-'+no.replace('.','-')+' .cozdum input'));
  senaryolar.push(()=>{
    sayac.textContent=' · '+kutular.filter(k=>k.checked).length+'/'+kutular.length+' tamamlandı';
  });
  bul('#isler').append(d);
}

function senaryolariGuncelle(){senaryolar.forEach(guncelle=>guncelle())}
document.addEventListener('atlas-ilerleme',senaryolariGuncelle);
senaryolariGuncelle();

function satir(tbody,degerler,vurgu){
  const tr=tbody.insertRow();
  for(const x of degerler)tr.insertCell().textContent=x;
  tr.classList.toggle('secili',vurgu);
}
const musteriler=['Ada','Ece','Can'],gonderiler=[[1,101,'TESLIM'],[1,102,'YOLDA'],[2,103,'YOLDA']];
let secili=1;
function birlestir(){
  const [yontem,filtre]=document.querySelectorAll('#esleme select');
  const f=filtre.selectedIndex,t=bul('#esleme tbody'),kosul="g.durum = 'TESLIM'";
  bul('#esleme pre').textContent='SELECT m.ad, g.gonderi_id, g.durum\nFROM musteri m\n'+yontem.value+' gonderi g ON g.gonderen_id = m.musteri_id'+(f===1?' AND '+kosul:f===2?'\nWHERE '+kosul:'')+';';
  t.replaceChildren();
  let adet=0;
  musteriler.forEach((ad,i)=>{
    const id=i+1,aktif=id===secili;
    bul('.musteriler').children[i].setAttribute('aria-pressed',String(aktif));
    const es=gonderiler.filter(g=>g[0]===id&&(f!==1||g[2]==='TESLIM'));
    if(!es.length&&yontem.selectedIndex)es.push([id,'NULL','NULL']);
    for(const g of es){
      if(f===2&&g[2]!=='TESLIM')continue;
      if(aktif)adet++;
      satir(t,[ad,g[1],g[2]],aktif);
    }
  });
  bul('#esleme [role=status]').textContent=musteriler[secili-1]+' için '+adet+' satır. Toplam '+t.rows.length+' satır. '+(f===2?'WHERE, NULL gelen satırları da eler.':yontem.selectedIndex?'Eşi olmayan müşteri NULL ile korunur.':'Yalnızca eşleşenler kalır.');
}
musteriler.forEach((ad,i)=>{
  const b=oge('button',ad);b.className='dugme';b.onclick=()=>{secili=i+1;birlestir()};bul('.musteriler').append(b);
});
for(const s of document.querySelectorAll('#esleme select'))s.onchange=birlestir;
birlestir();

const planlar=[...document.querySelectorAll('#bolum-46 .plan')],sec=bul('#plan-lab select');
for(const p of planlar)sec.append(oge('option',p.getAttribute('aria-label')));
function incele(){
  const fig=planlar[sec.selectedIndex],t=bul('#plan-lab tbody');
  if(!fig)return;
  t.replaceChildren();
  let fark=0,enBuyuk=null;
  for(const r of fig.querySelectorAll('tbody tr')){
    const [tah,ger,kez,blok]=[...r.querySelectorAll('td.s')].map(c=>c.textContent?Number(c.textContent.replaceAll('.','')):null);
    const bek=tah==null||kez==null?null:tah*kez;
    satir(t,[r.cells[1].textContent,bek??'—',ger??'—',blok??'—'],false);
    if(bek!=null&&ger!=null&&Math.abs(ger-bek)>fark){fark=Math.abs(ger-bek);enBuyuk=t.lastChild}
  }
  if(enBuyuk)enBuyuk.classList.add('secili');
  bul('#plan-lab [role=status]').textContent=enBuyuk?'En büyük mutlak fark '+fark.toLocaleString('tr')+' satır. Vurgulanan işlemin koşullarını planda incele.':'Karşılaştırılabilen satırlarda tahmin farkı yok.';
  bul('#plan-lab a').href='#'+fig.id;
}
sec.onchange=incele;incele();

const seviye=bul('#meydan select'),gorev=bul('#meydan a');
function soruSec(){
  const bolumler=[[2,3,4,5,6,7,8],[9,10,11,12,13,14,15,16],[17,18,19,20,23,70,71,72]][seviye.selectedIndex];
  const tum=bolumler.flatMap(no=>[...document.querySelectorAll('#bolum-'+no+' .soru')]);
  const kalan=tum.filter(s=>!s.querySelector('.cozdum input').checked);
  const aday=kalan.length>1?kalan.filter(s=>'#'+s.id!==gorev.hash):kalan;
  bul('#meydan [role=status]').textContent=kalan.length?kalan.length+' / '+tum.length+' soru kaldı.':'Bu seviyeyi tamamladın!';
  gorev.hidden=!aday.length;
  if(aday.length){
    const s=aday[Math.floor(Math.random()*aday.length)];
    gorev.href='#'+s.id;gorev.textContent=s.querySelector('h3').textContent;
  }
}
seviye.onchange=soruSec;bul('#meydan button').onclick=soruSec;
bul('#meydan').ontoggle=soruSec;
window.addEventListener('hashchange',()=>{if(!bul('#ana').hidden&&bul('#meydan').open)soruSec()});

// PL/SQL bloğu tek başına / satırıyla biter. Öğrenci silmişse indirilen dosyaya eklenir.
function blokSonu(sql){
  const son=sql.split(/^[ \t]*\/[ \t]*$/m).pop();
  const blok=/^\s*(begin|declare|create\s+(or\s+replace\s+)?((non)?editionable\s+)?(procedure|function|package|trigger|type\s+body))\b/im;
  return blok.test(son)&&/\bend(\s+[\w$#"]+)?\s*;(\s*--.*)*$/i.test(son)?'\n/':'';
}
// Taslaklar cihazda kalır. SQL yalnızca öğrencinin kendi ortamında çalışır.
function editorKur(){
  const b=bul('.bolum[data-vt="oracle"]:not([hidden])');
  if(!b)return;
  for(const s of b.querySelectorAll('.soru')){
    if(s.querySelector('.taslak'))continue;
    const d=oge('details'),t=oge('textarea'),eylem=oge('div'),durum=oge('small');
    const bas=s.querySelector('.baslangic pre'),anahtar='sql-atlasi-taslak-'+s.id;
    d.className='taslak';eylem.className='eylem';t.rows=8;t.spellcheck=false;
    t.setAttribute('aria-label',s.dataset.soru+' SQL taslağı');
    t.value=bas?bas.textContent:'';
    try{t.value=localStorage.getItem(anahtar)??t.value}catch(e){}
    const kopya=oge('button','SQL kopyala'),indir=oge('button','.sql indir');
    kopya.className='dugme kopya';indir.className='dugme';
    function guncelle(){
      kopya.dataset.metin=t.value;
      kopya.disabled=indir.disabled=!t.value.trim();
    }
    t.oninput=function(){
      guncelle();
      try{
        localStorage.setItem(anahtar,t.value);durum.textContent='Taslak bu tarayıcıya kaydedildi.';
      }catch(e){durum.textContent='Kaydedilemedi. Kapatmadan önce dosyayı indir.'}
    };
    guncelle();
    indir.onclick=function(){
      const taslak=t.value.trim(),sql=taslak+blokSonu(taslak)+'\n\n'+s.querySelector('.kontrol').textContent+'\n';
      const a=oge('a');a.href=URL.createObjectURL(new Blob([sql],{type:'text/plain;charset=utf-8'}));
      a.download='oracle-'+s.dataset.soru+'.sql';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4000);
    };
    eylem.append(kopya,indir);
    d.append(oge('summary','SQL taslağını yaz'),oge('p','Burada kod çalışmaz. Gerekli hazırlıkları tamamla. İndirilen dosyada taslağın ve kontrol komutu bulunur. Komutları yalnızca yerel eğitim veritabanında DBeaver ile tek tek çalıştır.'),t,eylem,durum);
    const once=s.querySelector(':scope > details.beklenen, :scope > details:last-of-type');
    if(bas)bas.closest('.baslangic').after(d);else (once||s.querySelector('.soru-alt')).before(d);
  }
}
window.addEventListener('hashchange',editorKur);editorKur();
})();
