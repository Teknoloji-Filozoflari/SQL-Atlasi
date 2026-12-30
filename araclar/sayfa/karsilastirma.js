// Sıra: Oracle, PostgreSQL, SQL Server, MySQL. Sabit ifadelerde Oracle için DUAL eklenir.
function karsilastirmaOrnekleri(){
  const liste=[];
  function ekle(kategori,ders,ad,sonuc,not,sql){
    const [oracle,postgresql,sqlserver,mysql]=sql.map(q=>q+';');
    liste.push({kategori,ders,ad,sonuc,not,sql:{oracle,postgresql,sqlserver,mysql}});
  }
  function ifade(kategori,ders,ad,sonuc,not,...ifadeler){
    ekle(kategori,ders,ad,sonuc,not,ifadeler.map((x,i)=>'SELECT '+x+(i===0?' FROM dual':'')));
  }
  function metin(ad,sonuc,not,...sql){ifade('Metin',6,ad,sonuc,not,...sql)}
  function tarih(ad,sonuc,not,...sql){ifade('Tarih ve zaman',7,ad,sonuc,not,...sql)}
  function sayi(ad,sonuc,not,...sql){ifade('Sayı ve dönüşüm',6,ad,sonuc,not,...sql)}
  const sec='SELECT gonderi_id\nFROM gonderi\nORDER BY gonderi_id';
  ekle('Sıralama',5,'İlk 5 gönderiyi getir','1001, 1002, 1003, 1004, 1005',
    'Tekil sütunla sıralama hangi beş satırın geleceğini belirler. Oracle’da FETCH FIRST için 12c veya sonrası gerekir.',
    [sec+'\nFETCH FIRST 5 ROWS ONLY',sec+'\nLIMIT 5',sec.replace('SELECT','SELECT TOP (5)'),sec+'\nLIMIT 5']);
  ekle('Sıralama',5,'İlk 5 satırı atla, sonraki 5 satırı getir','1006, 1007, 1008, 1009, 1010',
    'Sayfalama için sıralamayı sabit tut. SQL Server’da OFFSET, ORDER BY ile kullanılır.',
    [sec+'\nOFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY',sec+'\nLIMIT 5 OFFSET 5',sec+'\nOFFSET 5 ROWS FETCH NEXT 5 ROWS ONLY',sec+'\nLIMIT 5 OFFSET 5']);
  const bos='SELECT gonderi_id, teslim_tarihi\nFROM gonderi\nORDER BY ';
  ekle('Sıralama',5,'Teslim tarihi boş olanları sona al','Önce teslim tarihi bilinen gönderiler',
    'NULL değerlerin varsayılan sırası değişir. Son sütun eşit tarihleri kendi içinde sıralar.',
    ['teslim_tarihi NULLS LAST','teslim_tarihi NULLS LAST','CASE WHEN teslim_tarihi IS NULL\n              THEN 1 ELSE 0 END, teslim_tarihi','teslim_tarihi IS NULL, teslim_tarihi'].map(x=>bos+x+', gonderi_id'));
  ifade('NULL ve koşullar',4,'Boş tutarı sıfırla değiştir','0',
    'COALESCE dört sistemde de kullanılabilir. SQL Server ISNULL dönüş türünü genellikle ilk parametreden alır.',
    'NVL(NULL, 0)','COALESCE(NULL, 0)','ISNULL(NULL, 0)','IFNULL(NULL, 0)');
  ifade('NULL ve koşullar',4,'Boş metni eksik değer olarak göster','Yok',
    'Oracle boş karakter dizisini NULL kabul eder. Diğerlerinde NULLIF ile boş metni önce NULL yap.',
    "NVL('', 'Yok')",...Array(3).fill("COALESCE(NULLIF('', ''), 'Yok')"));
  ifade('NULL ve koşullar',8,'Durum kodunu etikete çevir','Yolda',
    'CASE dört sistemde de çalışır. Burada kısa yazımların karşılıklarını görebilirsin.',
    "DECODE(2, 2, 'Yolda', 'Yeni')","CASE WHEN 2 = 2 THEN 'Yolda' ELSE 'Yeni' END","IIF(2 = 2, 'Yolda', 'Yeni')","IF(2 = 2, 'Yolda', 'Yeni')");
  metin('Metinleri birleştir','TR-452','MySQL’de || varsayılan olarak mantıksal VEYA işlemidir. CONCAT kullan.',
    "'TR-' || '452'","'TR-' || '452'","'TR-' + '452'","CONCAT('TR-', '452')");
  metin('Karakter sayısını bul','5','SQL Server LEN sondaki boşlukları saymaz. MySQL LENGTH ise baytları sayar.',
    "LENGTH('Atlas')","CHAR_LENGTH('Atlas')","LEN('Atlas')","CHAR_LENGTH('Atlas')");
  metin('Takip kodundan parça al','452','İlk karakterin konumu 1’dir. PostgreSQL örneği standart FROM ve FOR yazımını kullanır.',
    "SUBSTR('TR-452', 4, 3)","SUBSTRING('TR-452' FROM 4 FOR 3)","SUBSTRING('TR-452', 4, 3)","SUBSTRING('TR-452', 4, 3)");
  metin('Ayıracın konumunu bul','3','INSTR ve STRPOS içinde metin önce gelir. CHARINDEX ve LOCATE aranan parçayı önce alır.',
    "INSTR('TR-452', '-')","STRPOS('TR-452', '-')","CHARINDEX('-', 'TR-452')","LOCATE('-', 'TR-452')");
  metin('Kodu soldan sıfırla tamamla','00042','Örnek en çok beş haneli kodlar içindir. Daha uzun girdilerde RIGHT ve LPAD farklı uçları kesebilir.',
    "LPAD('42', 5, '0')","LPAD('42', 5, '0')","RIGHT('00000' + '42', 5)","LPAD('42', 5, '0')");
  metin('Son üç karakteri al','452','Oracle SUBSTR içinde negatif başlangıç konumu sondan sayar.',
    "SUBSTR('TR-452', -3)",...Array(3).fill("RIGHT('TR-452', 3)"));
  metin('Karakteri tekrarla','XXX','Oracle örneğinde başlangıç karakteri de hedef uzunluğa dahildir.',
    "RPAD('X', 3, 'X')","REPEAT('X', 3)","REPLICATE('X', 3)","REPEAT('X', 3)");
  metin('İlk karakterin kodunu bul','65','Bu örnek ASCII uyumlu karakter kümeleri içindir. Diğer alfabelerde kodlama önemlidir.',
    "ASCII('A')","ASCII('A')","UNICODE(N'A')","ASCII('A')");
  sayi('Bölümden kalanı bul','2','Oracle yüzde işareti yerine MOD kullanır. Negatif sayılarda işaret kuralına dikkat et.',
    'MOD(17, 5)','17 % 5','17 % 5','MOD(17, 5)');
  sayi('Yukarı yuvarla','3','CEIL ve CEILING bir üst tam sayıya yuvarlar.',
    'CEIL(2.1)','CEIL(2.1)','CEILING(2.1)','CEIL(2.1)');
  sayi('Yuvarlamadan basamak at','12,7','SQL Server ROUND üçüncü parametresi sıfırdan farklıysa keser. Görüntüde sondaki sıfırlar korunabilir.',
    'TRUNC(12.78, 1)','TRUNC(12.78, 1)','ROUND(12.78, 1, 1)','TRUNCATE(12.78, 1)');
  sayi('Metni tam sayıya çevir','42','PostgreSQL :: kısa dönüşüm yazımıdır. MySQL SIGNED işaretli tam sayı üretir.',
    "TO_NUMBER('0042')","'0042'::integer","CONVERT(int, '0042')","CAST('0042' AS SIGNED)");
  sayi('Kesirli bölüm hesapla','2,5','PostgreSQL ve SQL Server’da iki tam sayının bölümü kesirli kısmı atar. Birini ondalıklı yaz.',
    '5 / 2','5.0 / 2','5.0 / 2','5 / 2');
  tarih('Bugünün tarihini getir','Güncel takvim günü','Oracle CURRENT_DATE oturum saat dilimini kullanır. SQL Server GETDATE sunucu zamanını temel alır.',
    'TRUNC(CURRENT_DATE)','CURRENT_DATE','CAST(GETDATE() AS date)','CURDATE()');
  tarih('Zaman damgasını getir','Çalıştırma anına bağlı','PostgreSQL CURRENT_TIMESTAMP işlem başlangıcını gösterir. Hassasiyet ve saat dilimi bilgisi sisteme göre değişir.',
    'SYSTIMESTAMP','CURRENT_TIMESTAMP','SYSDATETIMEOFFSET()','NOW(6)');
  tarih('Ayın ilk gününü bul','1 Nisan 2025','SQL Server DATETRUNC için 2022 veya sonrası gerekir. PostgreSQL örneği saat kısmını sıfırlar.',
    "TRUNC(DATE '2025-04-19', 'MM')","DATE_TRUNC('month', TIMESTAMP '2025-04-19')","DATETRUNC(month, CAST('20250419' AS date))","DATE_SUB('2025-04-19', INTERVAL (DAY('2025-04-19') - 1) DAY)");
  tarih('Ayın son gününü bul','29 Şubat 2024','PostgreSQL’de sonraki ayın başından bir gün çıkar. Örnek Miladi takvimi kullanır.',
    "LAST_DAY(DATE '2024-02-10')","(DATE_TRUNC('month', TIMESTAMP '2024-02-10')\n + INTERVAL '1 month' - INTERVAL '1 day')::date","EOMONTH('20240210')","LAST_DAY('2024-02-10')");
  tarih('Tarihe bir ay ekle','28 Şubat 2025','Oracle ADD_MONTHS başlangıç ayının son gününü korur. Örneğin 28 Şubat’tan mart ayına geçince diğer sistemlerle sonuç değişebilir.',
    "ADD_MONTHS(DATE '2025-01-31', 1)","DATE '2025-01-31' + INTERVAL '1 month'","DATEADD(month, 1, '20250131')","DATE_ADD('2025-01-31', INTERVAL 1 MONTH)");
  tarih('İki tarih arasındaki gün farkı','2','SQL Server başlangıcı, MySQL bitişi önce alır. Saat içeren girdilerde gün sınırı ile geçen süre farklıdır.',
    "DATE '2025-04-03' - DATE '2025-04-01'","DATE '2025-04-03' - DATE '2025-04-01'","DATEDIFF(day, '20250401', '20250403')","DATEDIFF('2025-04-03', '2025-04-01')");
  tarih('Tarihi metin olarak biçimlendir','19.04.2025','SQL Server’da 104 gün.ay.yıl biçimidir. Biçimlenen değer metindir.',
    "TO_CHAR(DATE '2025-04-19', 'DD.MM.YYYY')","TO_CHAR(DATE '2025-04-19', 'DD.MM.YYYY')","CONVERT(char(10), CAST('20250419' AS date), 104)","DATE_FORMAT('2025-04-19', '%d.%m.%Y')");
  tarih('Metni tarihe çevir','19 Nisan 2025','Açık biçim kullanarak oturumun ay ve gün sırasına bağımlılığı azalt.',
    "TO_DATE('19/04/2025', 'DD/MM/YYYY')","TO_DATE('19/04/2025', 'DD/MM/YYYY')","CONVERT(date, '19/04/2025', 103)","STR_TO_DATE('19/04/2025', '%d/%m/%Y')");
  tarih('Tarihten yılı çıkar','2025','EXTRACT alan adını FROM öncesinde alır. YEAR tek tarih parametresi bekler.',
    "EXTRACT(YEAR FROM DATE '2025-04-19')","EXTRACT(YEAR FROM DATE '2025-04-19')","YEAR('20250419')","YEAR('2025-04-19')");
  ekle('Raporlama',19,'Gönderileri sıralı metinde topla','1001, 1002, 1003',
    'Liste sırasını toplama fonksiyonunda belirt. MySQL’de group_concat_max_len uzun listeleri sınırlayabilir.',
    ["LISTAGG(gonderi_id, ', ')\n  WITHIN GROUP (ORDER BY gonderi_id)","STRING_AGG(gonderi_id::text, ', '\n  ORDER BY gonderi_id)","STRING_AGG(CAST(gonderi_id AS varchar(12)), ', ')\n  WITHIN GROUP (ORDER BY gonderi_id)","GROUP_CONCAT(gonderi_id\n  ORDER BY gonderi_id SEPARATOR ', ')"].map(x=>'SELECT '+x+'\nFROM gonderi\nWHERE gonderi_id BETWEEN 1001 AND 1003'));
  ekle('Raporlama',9,'Koşullu sayım yap','43','COUNT yalnızca dolu değerleri sayar. PostgreSQL FILTER ile aynı koşulu toplama işlemine uygular.',
    ["COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END)","COUNT(*) FILTER (WHERE durum = 'TESLIM')","COUNT(CASE WHEN durum = 'TESLIM' THEN 1 END)","SUM(durum = 'TESLIM')"].map(x=>'SELECT '+x+'\nFROM gonderi'));
  ifade('JSON ve desenler',21,'Düzenli ifadeyle rakamları çıkar','452','SQL Server REGEXP_SUBSTR için 2025 ve uyumluluk düzeyi 170 kullan.',
    ...Array(4).fill("REGEXP_SUBSTR('TR-452', '[0-9]+')"));
  ifade('JSON ve desenler',22,'JSON alanını oku','42','Tek değer için JSON_VALUE, PostgreSQL’de metin sonucu için ->> kullanılabilir.',
    "JSON_VALUE('{\"id\":42}', '$.id')","'{\"id\":42}'::jsonb ->> 'id'","JSON_VALUE('{\"id\":42}', '$.id')","JSON_VALUE('{\"id\":42}', '$.id')");
  return liste;
}

function karsilastirmaKur(){
  const panel=bul('#karsilastirma');
  const ara=panel.querySelector('input[type=search]'),kategori=panel.querySelector('.kiyas-tur');
  const islem=panel.querySelector('.kiyas-islem'),icerik=panel.querySelector('.kiyas-icerik');
  const tumu=karsilastirmaOrnekleri();
  const alanlar=['oracle','postgresql','sqlserver','mysql'];
  const adlar={oracle:'Oracle 26ai',postgresql:'PostgreSQL 19',sqlserver:'SQL Server 2025',mysql:'MySQL 9.7'};
  const gorunen=new Set(alanlar);
  let aktif=tumu[0];
  for(const ad of new Set(tumu.map(x=>x.kategori)))kategori.add(new Option(ad,ad));
  function goster(){
    const kartlar=panel.querySelector('.kiyas-kartlar');
    kartlar.replaceChildren();
    icerik.hidden=!aktif;
    if(!aktif)return;
    panel.querySelector('.kiyas-sonuc').textContent=aktif.sonuc;
    panel.querySelector('.kiyas-not').textContent=aktif.not;
    for(const kod of alanlar){
      if(!gorunen.has(kod))continue;
      const kart=oge('article'),ust=oge('div'),baslik=oge('h3',adlar[kod]);
      const kopya=oge('button','Kopyala'),ders=oge('a',aktif.ders+'. bölüme git');
      kart.className='kod';
      kart.dataset.sistem=kod;
      kopya.className='kopya';
      kopya.setAttribute('aria-label',adlar[kod]+' sorgusunu kopyala');
      ders.href='#'+(kod==='oracle'?'':kod+'-')+'bolum-'+aktif.ders;
      ders.setAttribute('aria-label',adlar[kod]+' · '+ders.textContent);
      ust.append(baslik,kopya);
      kart.append(ust,oge('pre',aktif.sql[kod]),ders);
      kartlar.append(kart);
    }
  }
  function filtrele(){
    const terimler=sade(ara.value.trim()).split(/\s+/);
    islem.replaceChildren();
    for(const [i,x] of tumu.entries()){
      if(kategori.value&&kategori.value!==x.kategori)continue;
      const metin=sade([x.ad,x.kategori,...Object.values(x.sql)].join(' '));
      if(terimler.every(t=>metin.includes(t)))islem.add(new Option(x.ad,i,false,x===aktif));
    }
    const adet=islem.options.length;
    islem.disabled=!adet;
    aktif=adet?tumu[islem.value]:null;
    panel.querySelector('[role=status]').textContent=adet?adet+' işlem':'Eşleşme yok. Aramayı veya kategoriyi değiştir.';
    goster();
  }
  const secimler=panel.querySelector('.kiyas-sistemler');
  function sistemleriGuncelle(){
    for(const b of secimler.children){
      const secili=gorunen.has(b.value);
      b.setAttribute('aria-pressed',String(secili));
      b.disabled=secili&&gorunen.size===2;
    }
    goster();
  }
  for(const kod of alanlar){
    const b=oge('button',adlar[kod]);
    b.value=kod;b.className='dugme';
    b.onclick=()=>{
      if(gorunen.has(kod))gorunen.delete(kod);else gorunen.add(kod);
      sistemleriGuncelle();
    };
    secimler.append(b);
  }
  panel.querySelector('.kiyas-temizle').onclick=()=>{
    ara.value='';kategori.value='';aktif=tumu[0];
    alanlar.forEach(k=>gorunen.add(k));
    sistemleriGuncelle();filtrele();
  };
  ara.oninput=kategori.onchange=filtrele;
  islem.onchange=()=>{aktif=tumu[islem.value];goster()};
  sistemleriGuncelle();
  filtrele();
}
