// Soru kimlikleri tekrar listesinde kullanılır. Her sorgu tek hücre döndürür.
const mulakatVeri=[
  [1,'A',1,10],[2,'A',2,20],[3,'A',1,null],
  [4,'B',1,20],[5,'B',3,40],[6,'C',2,0]
];
const mulakatKolon=['id','sube','musteri','tutar'];
const mulakatSeviyeleri=['Başlangıç','Orta','İleri','Uzman'];
function mulakatTablo(vt){
  const ek=vt==='oracle'?' FROM dual':'';
  const satirlar=mulakatVeri.map(r=>'  SELECT '+r.map(x=>typeof x==='string'?"'"+x+"'":x??'NULL').join(', ')+ek);
  return 'WITH satis ('+mulakatKolon.join(', ')+') AS (\n'+satirlar.join('\n  UNION ALL\n')+'\n)\n';
}
function mulakatSorulari(vt){
  const havuz=[];
  function grup(seviye,konu,ders,satirlar,sablon=x=>x){
    for(const [id,ifade,cevap,neden] of satirlar){
      havuz.push({id,seviye,konu,ders,sql:sablon(ifade)+';',cevap:String(cevap),neden});
    }
  }
  const say=x=>'SELECT COUNT(*) FROM satis\nWHERE '+x;
  const hesap=x=>'SELECT '+x+'\nFROM satis';
  const tek=x=>'SELECT '+x.replace(' @ ','\nFROM satis\nWHERE ');
  const gruplar=x=>'SELECT COUNT(*) FROM (\n  SELECT '+x.replace(' @ ','\n  FROM satis GROUP BY ')+'\n) g';
  const pencere=([islem,sira,filtre])=>'SELECT deger FROM (\n  SELECT id, '+islem+' OVER (\n    '+sira+'\n  ) AS deger FROM satis\n) p WHERE id = '+filtre;
  grup(0,'Filtreler',3,[
    [1,"sube = 'A'",3,'A şubesinin kayıtları 1, 2 ve 3.'],
    [2,'tutar > 20',1,'20 sınırda kalır. Yalnızca 40 büyüktür.'],
    [3,'tutar BETWEEN 10 AND 20',3,'İki sınır da dahil. 10 ve iki tane 20 var.'],
    [4,"sube IN ('B','C')",3,'B iki, C bir satır getirir.'],
    [5,'musteri = 1 AND tutar > 10',1,'1 numaralı müşterinin 10, NULL ve 20 değerlerinden yalnızca 20 geçer.'],
    [6,"sube = 'B' OR tutar = 20",3,'2, 4 ve 5 geçer. 4 iki koşulu da sağlasa bile bir kez sayılır.'],
    [7,"sube <> 'A' AND musteri <> 2",2,'A dışında kalan üç kayıttan C satırı da elenir.'],
    [8,'id IN (1,1,2,7)',2,'IN üyelik sınar. Aynı sabitin tekrarı satır üretmez.'],
    [9,'tutar NOT BETWEEN 10 AND 20',2,'0 ve 40 dışarıda kalır. NULL koşulu sağlamaz.'],
    [10,"sube = 'C' OR sube = 'B' AND tutar > 20",2,'AND önce hesaplanır. C satırı ve B’nin 40 tutarlı satırı kalır.'],
    [11,'musteri <= 2',5,'Yalnızca müşteri 3 elenir.'],
    [12,'id > 3 AND id < 6',2,'Açık aralıkta 4 ve 5 bulunur.'],
    [13,"sube LIKE '_'",6,'Alt çizgi tek karakterle eşleşir. Üç şube adı da birer karakterdir.'],
    [14,'id = musteri',2,'İlk iki satırın kimlik ve müşteri numaraları aynıdır.'],
    [15,'NOT (tutar = 20 OR tutar = 40)',2,'10 ve 0 kalır. NULL için NOT da bilinmeyen sonuç verir.']
  ],say);
  grup(0,'NULL',4,[
    [16,'tutar IS NULL',1,'Yalnızca 3 numaralı satırın tutarı bilinmiyor.'],
    [17,'tutar IS NOT NULL',5,'Sıfır da dolu bir değerdir.'],
    [18,'tutar = NULL',0,'NULL ile eşitlik doğru olmaz. IS NULL kullan.'],
    [19,'tutar <> 0',4,'Sıfır elenir. NULL ile karşılaştırma da doğru olmaz.'],
    [20,'COALESCE(tutar,0) = 0',2,'3 numaralı satırın NULL değeri ve 6 numaralı satırın sıfırı eşleşir.'],
    [21,'NULLIF(tutar,20) IS NULL',3,'İki 20 değeri NULL olur. Başlangıçta bir NULL daha vardı.'],
    [22,'tutar + 5 > 20',3,'İki 20 ve bir 40 bu koşulu sağlar.'],
    [23,'tutar IN (10,NULL)',1,'Yalnızca 10 için kesin eşleşme vardır.'],
    [24,'tutar = tutar',5,'NULL kendiyle karşılaştırıldığında da sonuç bilinmez.'],
    [25,'COALESCE(tutar, id) = 3',1,'Üçüncü satırda tutar yerine id kullanılır.']
  ],say);
  grup(0,'Toplama',9,[
    [26,'COUNT(*)',6,'Bütün satırlar, tutarı boş olan dahil sayılır.'],
    [27,'COUNT(tutar)',5,'COUNT ifadenin NULL olmadığı satırları sayar.'],
    [28,'COUNT(DISTINCT tutar)',4,'Farklı dolu tutarlar 0, 10, 20 ve 40.'],
    [29,'SUM(tutar)',90,'10 + 20 + 20 + 40 + 0 = 90.'],
    [30,'AVG(tutar)',18,'90 toplamı dolu beş tutara bölünür.'],
    [31,'MIN(tutar)',0,'Sıfır geçerli en küçük tutardır.'],
    [32,'MAX(tutar) - MIN(tutar)',40,'En büyük değer 40, en küçük 0.'],
    [33,'SUM(DISTINCT tutar)',70,'Tekrarlanan 20 yalnızca bir kez eklenir.'],
    [34,'COUNT(DISTINCT sube)',3,'Şubeler A, B ve C.'],
    [35,'SUM(id)',21,'1 ile 6 arasındaki sayıların toplamı 21.']
  ],hesap);
  grup(0,'Koşullar',8,[
    [36,'COALESCE(tutar,99) @ id = 3',99,'İlk ifade NULL olduğundan ikinci değer seçilir.'],
    [37,'NULLIF(tutar,20) @ id = 4','NULL','İki argüman eşit olduğunda NULLIF boş değer döndürür.'],
    [38,'tutar + 100 @ id = 3','NULL','Bilinmeyen tutara sayı eklemek sonucu bilinir yapmaz.'],
    [39,'CASE WHEN tutar >= 20 THEN 1 ELSE 0 END @ id = 2',1,'20 sınırı dahildir.'],
    [40,'CASE WHEN tutar > 0 THEN 1 END @ id = 6','NULL','Koşul sağlanmadı ve ELSE belirtilmedi.'],
    [41,"CASE sube WHEN 'A' THEN 10 WHEN 'B' THEN 20 ELSE 30 END @ id = 5",20,'Beşinci satır B şubesinde.'],
    [42,'COALESCE(NULLIF(tutar,0),7) @ id = 6',7,'Sıfır önce NULL olur, sonra 7 ile değiştirilir.'],
    [43,'CASE WHEN tutar > 5 THEN 1 WHEN tutar > 15 THEN 2 ELSE 0 END @ id = 4',1,'CASE ilk doğru koşulda durur.'],
    [44,'CASE WHEN tutar = 0 THEN 0 ELSE 1 END @ id = 3',1,'NULL = 0 doğru değildir, ELSE uygulanır.'],
    [45,'COALESCE(tutar,0) + id @ id = 3',3,'Boş tutar sıfır yapılır ve 3 eklenir.']
  ],tek);
  const lehce=(o,p,s,m)=>({oracle:o,postgresql:p,sqlserver:s,mysql:m})[vt];
  grup(0,'Fonksiyonlar',6,[
    [46,lehce('MOD(id,4)','id % 4','id % 4','MOD(id,4)')+' @ id = 6',2,'6 sayısının 4 ile bölümünden kalan 2.'],
    [47,lehce('LENGTH(sube)','CHAR_LENGTH(sube)','LEN(sube)','CHAR_LENGTH(sube)')+' @ id = 1',1,'A tek karakterdir.'],
    [48,'ABS(tutar - 25) @ id = 1',15,'Mutlak değer işareti kaldırır.'],
    [49,'POWER(musteri,2) @ id = 5',9,'Müşteri numarası 3, karesi 9.'],
    [50,lehce('CEIL','CEIL','CEILING','CEIL')+'(tutar / 3.0) @ id = 2',7,'20 / 3 yukarı yuvarlanır.']
  ],tek);
  grup(1,'Toplama',9,[
    [51,'SUM(COALESCE(tutar,10))',100,'Eksik tutar 10 olarak toplama eklenir.'],
    [52,'AVG(COALESCE(tutar,0))',15,'Payda artık altıdır. 90 / 6 = 15.'],
    [53,'COUNT(NULLIF(tutar,0))',4,'Sıfır ve NULL dışarıda kalır.'],
    [54,'COUNT(DISTINCT COALESCE(tutar,0))',4,'Sıfır zaten mevcuttu. Yeni bir farklı değer oluşmaz.'],
    [55,'SUM(tutar + 1)',95,'Beş dolu satıra birer eklenir.'],
    [56,'SUM(tutar) + COUNT(*)',96,'90 üzerine altı satır eklenir.'],
    [57,'COUNT(CASE WHEN tutar > 10 THEN 1 ELSE 0 END)',6,'ELSE 0 da sayılır.'],
    [58,'COUNT(CASE WHEN tutar > 10 THEN 1 END)',3,'Koşula uymayan satırlar NULL üretir.'],
    [59,"SUM(CASE WHEN sube = 'A' THEN tutar ELSE 0 END)",30,'A için 10 ve 20 toplanır.'],
    [60,'SUM(CASE WHEN tutar IS NULL THEN id ELSE 0 END)',3,'Yalnızca id 3 toplama girer.'],
    [61,'COUNT(DISTINCT CASE WHEN tutar >= 20 THEN musteri END)',3,'Müşteri 2, 1 ve 3 eşleşir.'],
    [62,'SUM(NULLIF(tutar,20))',50,'Her iki 20 de elenir. 10 + 40 + 0 kalır.'],
    [63,'MAX(CASE WHEN tutar < 0 THEN tutar END)','NULL','Hiçbir satır negatif olmadığı için MAX yalnızca NULL görür.'],
    [64,'MIN(NULLIF(tutar,0))',10,'Sıfır çıkarılınca en küçük dolu tutar 10.'],
    [65,'COUNT(*) - COUNT(DISTINCT musteri)',3,'Altı işlemden üç farklı müşteri çıkarılır.']
  ],hesap);
  grup(1,'Gruplama',9,[
    [66,'sube @ sube HAVING COUNT(*) > 1',2,'A ve B birden fazla işlem içerir.'],
    [67,'musteri @ musteri HAVING SUM(tutar) >= 30',2,'Toplamlar 30, 20 ve 40.'],
    [68,'tutar @ tutar',5,'GROUP BY, NULL için de bir grup açar.'],
    [69,'tutar @ tutar HAVING COUNT(*) > 1',1,'Sadece 20 tekrar eder.'],
    [70,'sube @ sube HAVING COUNT(tutar) = COUNT(*)',2,'B ve C’de boş tutar yoktur.'],
    [71,'musteri @ musteri HAVING COUNT(DISTINCT sube) > 1',2,'Müşteri 1 ve 2 farklı şubelerde işlem yapmıştır.'],
    [72,'sube @ sube HAVING MIN(tutar) = MAX(tutar)',1,'Yalnızca C’deki en küçük ve en büyük tutar eşittir.'],
    [73,'sube, musteri @ sube, musteri',5,'A ve 1 ikilisi iki kez geçer.'],
    [74,'sube @ sube HAVING SUM(tutar) > 30',1,'A tam 30 olduğu için yalnızca B kalır.'],
    [75,'musteri @ musteri HAVING COUNT(tutar) < 2',1,'Müşteri 3 tek dolu tutara sahiptir.'],
    [76,'sube @ sube HAVING AVG(tutar) >= 15',2,'A ortalaması 15, B ortalaması 30.'],
    [77,'tutar @ tutar HAVING COUNT(tutar) = 0',1,'NULL grubunda COUNT(tutar) sıfırdır.'],
    [78,'sube @ sube HAVING COUNT(DISTINCT musteri) = 2',2,'A ve B’de ikişer farklı müşteri var.'],
    [79,'musteri @ musteri HAVING MAX(tutar) > 20',1,'40 yalnızca müşteri 3’te var.'],
    [80,'sube @ sube HAVING SUM(COALESCE(tutar,0)) = 0',1,'C’nin tek satırı sıfırdır.']
  ],gruplar);
  grup(1,'Alt sorgular',12,[
    [81,'tutar > (SELECT AVG(tutar) FROM satis)',3,'18 ortalamasını iki 20 ve 40 aşar.'],
    [82,'tutar = (SELECT MAX(tutar) FROM satis)',1,'40 tek bir satırdadır.'],
    [83,'tutar < (SELECT MAX(tutar) FROM satis)',4,'NULL ile en büyük tutar dışarıda kalır.'],
    [84,"musteri IN (SELECT musteri FROM satis WHERE sube = 'C')",2,'C’deki müşteri 2’nin iki kaydı var.'],
    [85,"sube NOT IN (SELECT sube FROM satis WHERE tutar = 20)",1,'A ve B elenir. C kalır.'],
    [86,'tutar NOT IN (SELECT tutar FROM satis WHERE id <= 3)',0,'Alt sorguda NULL olduğu için hiçbir karşılaştırma kesin olarak doğru olmaz.'],
    [87,'id > (SELECT COUNT(DISTINCT musteri) FROM satis)',3,'Kimliği 3’ten büyük üç satır var.'],
    [88,'tutar >= ALL (SELECT tutar FROM satis WHERE tutar IS NOT NULL)',1,'Bütün dolu tutarlardan küçük olmayan tek değer 40.'],
    [89,'tutar > ANY (SELECT tutar FROM satis WHERE id <= 2)',3,'10’dan büyük olmak yeterlidir.'],
    [90,'EXISTS (SELECT 1 FROM satis WHERE tutar < 0)',0,'Alt sorgu boş.'],
    [91,'EXISTS (SELECT COUNT(*) FROM satis WHERE tutar < 0)',6,'Gruplamasız COUNT sıfır içeren bir satır üretir. EXISTS her satır için doğrudur.'],
    [92,'tutar = (SELECT tutar FROM satis WHERE id = 7)',0,'Boş tekil alt sorgu NULL verir.'],
    [93,'id IN (SELECT MIN(id) FROM satis GROUP BY sube)',3,'Her şubenin en küçük kimliği 1, 4 veya 6.'],
    [94,"musteri NOT IN (SELECT musteri FROM satis WHERE sube = 'A')",1,'A şubesinde görülmeyen müşteri 3.'],
    [95,'tutar IN (SELECT tutar FROM satis GROUP BY tutar HAVING COUNT(*) > 1)',2,'Tekrarlanan 20’nin iki satırı da döner.']
  ],say);
  grup(1,'JOIN',11,[
    [96,'JOIN satis b ON a.id = b.id',6,'Her satır yalnızca kendisiyle eşleşir.'],
    [97,'CROSS JOIN satis b',36,'6 × 6 olası çift var.'],
    [98,'JOIN satis b ON a.sube = b.sube',14,'Şube büyüklüklerinin kareleri toplamı 9 + 4 + 1.'],
    [99,'JOIN satis b ON a.tutar = b.tutar',7,'20 dört eşleşme üretir. 0, 10 ve 40 birer tane üretir.'],
    [100,'JOIN satis b ON a.id < b.id',15,'Altı satırdan sırasız ikili seçimi 6 × 5 / 2.'],
    [101,'JOIN satis b ON a.id + 1 = b.id',5,'Son satırın ardılı yoktur.'],
    [102,'LEFT JOIN satis b ON a.id + 1 = b.id',6,'Son satır da boş eşleşmeyle korunur.'],
    [103,'LEFT JOIN satis b ON a.id + 1 = b.id WHERE b.id IS NULL',1,'Ardılı olmayan son satır kalır.'],
    [104,"LEFT JOIN satis b ON a.id = b.id AND b.sube = 'B'",6,'ON sağ tarafı sınırlar. Soldaki altı kayıt korunur.'],
    [105,"LEFT JOIN satis b ON a.id = b.id WHERE b.sube = 'B'",2,'WHERE B dışındaki sonuçları eler.'],
    [106,'JOIN satis b ON a.musteri = b.musteri AND a.id < b.id',4,'Müşteri 1 üç çift, müşteri 2 bir çift verir.'],
    [107,'JOIN satis b ON a.tutar = b.tutar AND a.id <> b.id',2,'2 ile 4 iki farklı yönde eşleşir.'],
    [108,'JOIN satis b ON a.sube = b.sube AND a.id < b.id',4,'A içinde üç çift, B içinde bir çift oluşur.'],
    [109,'LEFT JOIN satis b ON a.tutar = b.tutar WHERE b.id IS NULL',1,'NULL tutarlı satır kendisiyle bile eşleşmez.'],
    [110,'CROSS JOIN satis b WHERE a.id = 1 AND b.tutar IS NOT NULL',5,'Sol tarafta bir, sağda beş uygun satır vardır.']
  ],x=>'SELECT COUNT(*) FROM satis a\n'+x);
  grup(1,'Pencere',17,[
    [111,['ROW_NUMBER()','ORDER BY id DESC',2],5,'Azalan sıra 6, 5, 4, 3, 2, 1.'],
    [112,['ROW_NUMBER()','PARTITION BY sube ORDER BY id',4],1,'4, B grubunun ilk kaydıdır.'],
    [113,['ROW_NUMBER()','PARTITION BY musteri ORDER BY id',4],3,'Müşteri 1 kayıtları 1, 3 ve 4.'],
    [114,['COUNT(*)','PARTITION BY sube',2],3,'A grubunun üç satırı var.'],
    [115,['COUNT(tutar)','PARTITION BY sube',3],2,'A grubundaki iki tutar doludur.'],
    [116,['SUM(tutar)','PARTITION BY musteri',6],20,'Müşteri 2 için 20 + 0.'],
    [117,['MAX(tutar)','PARTITION BY sube',4],40,'B grubunda 20 ve 40 var.'],
    [118,['MIN(id)','PARTITION BY musteri',6],2,'Müşteri 2 ilk kez id 2’de görünür.'],
    [119,['SUM(tutar)','ORDER BY id ROWS UNBOUNDED PRECEDING',4],50,'10 + 20 + 20, NULL atlanır.'],
    [120,['AVG(tutar)','PARTITION BY sube',1],15,'30 iki dolu tutara bölünür.'],
    [121,['COUNT(*)','ORDER BY id ROWS UNBOUNDED PRECEDING',5],5,'İlk beş satır çerçevededir.'],
    [122,['DENSE_RANK()','ORDER BY COALESCE(tutar,-1) DESC',1],3,'Farklı seviyeler 40, 20, 10 şeklinde başlar.'],
    [123,['RANK()','ORDER BY COALESCE(tutar,-1) DESC',1],4,'İki 20 aynı sıradadır ve sonraki sıra 4 olur.'],
    [124,['NTILE(2)','ORDER BY id',4],2,'İlk üç kayıt birinci, geri kalanlar ikinci dilimde.'],
    [125,['SUM(tutar)','',1],90,'OVER () tüm tabloyu tek pencere olarak alır.']
  ],pencere);
  grup(2,'Pencere',18,[
    [126,['LAG(tutar)','ORDER BY id',4],'NULL','Önceki satır vardır ama tutarı NULL.'],
    [127,['LAG(tutar,1,99)','ORDER BY id',4],'NULL','Varsayılan yalnız önceki satır yoksa kullanılır.'],
    [128,['LAG(tutar,1,99)','PARTITION BY sube ORDER BY id',4],99,'B grubunun önceki satırı yoktur.'],
    [129,['LEAD(id,2)','PARTITION BY musteri ORDER BY id',1],4,'Müşteri 1 içinde iki satır sonrası 4.'],
    [130,['LEAD(tutar,1,0)','ORDER BY id',6],0,'Son satırdan sonra kayıt bulunmadığından varsayılan değer alınır.'],
    [131,['LAG(id,2)','ORDER BY id DESC',3],5,'Azalan dizide 3’ten iki sıra önce 5 bulunur.'],
    [132,['FIRST_VALUE(tutar)','PARTITION BY musteri ORDER BY id',4],10,'Müşteri 1 için ilk tutar 10.'],
    [133,['LAST_VALUE(tutar)','ORDER BY id',2],20,'Varsayılan çerçeve geçerli sıralama değerinde biter.'],
    [134,['LAST_VALUE(tutar)','ORDER BY id ROWS BETWEEN UNBOUNDED PRECEDING AND UNBOUNDED FOLLOWING',2],0,'Tam çerçeve id 6’ya kadar uzanır.'],
    [135,['SUM(tutar)','ORDER BY id ROWS BETWEEN 1 PRECEDING AND 1 FOLLOWING',3],40,'2 ve 4 numaralı komşular 20’şer ekler.'],
    [136,['COUNT(tutar)','ORDER BY id ROWS BETWEEN 1 PRECEDING AND CURRENT ROW',3],1,'2 ve 3 içinde tek dolu tutar bulunur.'],
    [137,['SUM(tutar)','ORDER BY id ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING',1],'NULL','İlk satırdan önce çerçeve boştur. SUM boş kümede NULL verir.'],
    [138,['COUNT(*)','ORDER BY id ROWS BETWEEN 2 PRECEDING AND 1 PRECEDING',1],0,'COUNT boş çerçevede sıfır verir.'],
    [139,['SUM(tutar)','PARTITION BY sube ORDER BY id DESC ROWS UNBOUNDED PRECEDING',4],60,'B içinde önce 5, sonra 4 okunur.'],
    [140,['NTILE(4)','ORDER BY id',5],3,'Altı satır dört dilime 2, 2, 1, 1 şeklinde dağılır.'],
    [141,['RANK()','PARTITION BY sube ORDER BY COALESCE(tutar,-1)',1],2,'A içinde sıralı değerler -1, 10, 20.'],
    [142,['DENSE_RANK()','ORDER BY musteri DESC',6],2,'3 ilk, 2 ikinci müşteri seviyesidir.'],
    [143,['COUNT(*)','ORDER BY musteri',1],3,'Varsayılan RANGE çerçevesi müşteri 1’in tüm eşlerini kapsar.'],
    [144,['SUM(tutar)','ORDER BY musteri',2],50,'Müşteri 1 ve 2 birlikte 30 + 20 tutar.'],
    [145,['MAX(tutar)','ORDER BY id ROWS BETWEEN CURRENT ROW AND 1 FOLLOWING',3],20,'3 ve 4 numaralı satırlarda tek dolu değer 20.']
  ],pencere);
  grup(2,'Alt sorgular',13,[
    [146,'EXISTS (SELECT 1 FROM satis b WHERE b.musteri=a.musteri AND b.id<a.id)',3,'Her müşterinin ilk kaydı dışarıda kalır.'],
    [147,'NOT EXISTS (SELECT 1 FROM satis b WHERE b.sube=a.sube AND b.id>a.id)',3,'Şubelerin son kayıtları 3, 5 ve 6.'],
    [148,'a.tutar > (SELECT AVG(b.tutar) FROM satis b WHERE b.sube=a.sube)',2,'A’da 20 ve B’de 40 ortalamanın üzerindedir.'],
    [149,'a.tutar = (SELECT MAX(b.tutar) FROM satis b WHERE b.musteri=a.musteri)',3,'Her müşterinin birer en büyük değeri var.'],
    [150,'(SELECT COUNT(*) FROM satis b WHERE b.musteri=a.musteri) >= 2',5,'Müşteri 1 ve 2’ye ait beş satır seçilir.'],
    [151,'NOT EXISTS (SELECT 1 FROM satis b WHERE b.tutar=a.tutar)',1,'Kendiyle bile eşleşmeyen tek kayıt NULL tutarlıdır.'],
    [152,'EXISTS (SELECT 1 FROM satis b WHERE b.tutar=a.tutar AND b.id<a.id)',1,'20’nin yalnız ikinci kaydı önceki eşini bulur.'],
    [153,'a.id = (SELECT MIN(b.id) FROM satis b WHERE b.tutar=a.tutar)',4,'Dört farklı dolu tutarın ilk satırları seçilir.'],
    [154,'a.tutar > ALL (SELECT b.tutar FROM satis b WHERE b.id<a.id)',2,'İlk satır boş kümeye karşı geçer. İkinci 10’u aşar. Sonrakiler NULL veya daha büyük değerle karşılaşır.'],
    [155,'a.tutar < ANY (SELECT b.tutar FROM satis b WHERE b.sube=a.sube)',2,'A’da 10 ve B’de 20 daha büyük bir komşu bulur.'],
    [156,'EXISTS (SELECT 1 FROM satis b WHERE b.musteri=a.musteri AND b.sube<>a.sube)',5,'Yalnızca müşteri 3 tek şubede kalır.'],
    [157,'NOT EXISTS (SELECT 1 FROM satis b WHERE b.sube=a.sube AND b.tutar IS NULL)',3,'A elenir. B ve C toplam üç satır verir.'],
    [158,'(SELECT SUM(b.tutar) FROM satis b WHERE b.id<=a.id) >= 50',3,'Birikimli tutarlar 10, 30, 30, 50, 90 ve 90.'],
    [159,'a.id IN (SELECT MAX(b.id) FROM satis b WHERE b.musteri=a.musteri GROUP BY b.sube)',5,'Beş farklı müşteri ve şube çifti vardır.'],
    [160,'a.tutar = (SELECT SUM(b.tutar) FROM satis b WHERE b.musteri=a.musteri)',2,'Müşteri 2’nin 20 ve müşteri 3’ün 40 tutarlı satırları geçer.']
  ],x=>'SELECT COUNT(*) FROM satis a\nWHERE '+x);
  grup(2,'JOIN',11,[
    [161,'SUM(a.tutar) @ a.sube=b.sube',210,'A toplamı üç, B toplamı iki kez sayılır. 30 × 3 + 60 × 2.'],
    [162,'SUM(DISTINCT a.tutar) @ a.sube=b.sube',70,'İki farklı işlemdeki 20 de tekilleşir. Bu yöntem asıl toplamı geri getirmez.'],
    [163,'COUNT(b.tutar) @ a.musteri=b.musteri',11,'Müşteri başına sol kayıt sayısı ile sağdaki dolu tutar sayısını çarp. 3×2 + 2×2 + 1.'],
    [164,'COUNT(*) @ a.tutar=b.tutar',8,'Yedi gerçek eşleşmeye NULL tutarlı sol kayıt eklenir.'],
    [165,'COUNT(b.id) @ a.tutar=b.tutar',7,'Eşleşmemiş sol satırın sağ kimliği sayılmaz.'],
    [166,'COUNT(*) @ a.id<b.id',16,'15 sıralı çifte son kaydın boş eşleşmesi eklenir.'],
    [167,'COUNT(b.id) @ a.id<b.id',15,'Boş eşleşmeler COUNT(b.id) sonucuna eklenmez.'],
    [168,'COUNT(DISTINCT a.id) @ a.id<b.id',6,'LEFT JOIN her sol kimliği en az bir kez korur.'],
    [169,'COUNT(DISTINCT b.id) @ a.id<b.id',5,'Sağda id 1 için daha küçük sol id yoktur.'],
    [170,'SUM(b.tutar) @ a.id+1=b.id',80,'Sağdaki ilk tutar 10 hariç tüm tutarlar birer kez eklenir.'],
    [171,'COUNT(*) @ a.sube=b.sube AND a.id<>b.id',9,'A altı, B iki, eşsiz C bir satır verir.'],
    [172,'SUM(a.id) @ a.tutar=b.tutar',27,'21 toplamına ikinci kez görünen id 2 ve 4 eklenir.'],
    [173,'COUNT(b.id) @ a.sube=b.sube AND b.tutar IS NULL',3,'A’nın her satırı sağdaki 3 ile eşleşir.'],
    [174,'COUNT(*) @ a.musteri=b.musteri AND a.sube=b.sube',8,'A’daki müşteri 1 dört eşleşme, diğer çiftler birer eşleşme verir.'],
    [175,'COUNT(b.id) @ a.id=b.id AND a.tutar<>b.tutar',0,'Kendi tutarından kesin olarak farklı bir kayıt yoktur.']
  ],x=>'SELECT '+x.replace(' @ ','\nFROM satis a LEFT JOIN satis b\n  ON '));
  grup(3,'Pencere',18,[
    [176,'SUM(tutar) @ ROW_NUMBER() OVER (PARTITION BY sube ORDER BY id DESC) @ r=1',40,'Son kayıtlar NULL, 40 ve 0.'],
    [177,'SUM(tutar) @ ROW_NUMBER() OVER (PARTITION BY musteri ORDER BY id) @ r=1',70,'İlk müşteri kayıtları 10, 20 ve 40.'],
    [178,'COUNT(*) @ RANK() OVER (ORDER BY COALESCE(tutar,-1) DESC) @ r<=3',3,'Sıralar 1, 2, 2, 4, 5, 6 olur.'],
    [179,'COUNT(*) @ DENSE_RANK() OVER (ORDER BY COALESCE(tutar,-1) DESC) @ r<=3',4,'İlk üç farklı tutar 40, 20 ve 10. İki 20 de sayılır.'],
    [180,'SUM(id) @ LAG(tutar) OVER (ORDER BY id) @ r IS NULL',5,'İlk kayıt ile NULL tutarın hemen ardındaki id 4 seçilir.'],
    [181,'COUNT(*) @ LEAD(tutar) OVER (PARTITION BY musteri ORDER BY id) @ r IS NULL',4,'Üç son kayda ek olarak id 1’in sonraki tutarı NULL.'],
    [182,'SUM(id) @ SUM(tutar) OVER (ORDER BY id ROWS UNBOUNDED PRECEDING) @ r=30',5,'Birikimli tutar 2 ve 3 numaralı satırlarda 30.'],
    [183,'COUNT(*) @ COUNT(*) OVER (PARTITION BY sube ORDER BY musteri) @ r=2',3,'A’daki iki müşteri 1 kaydı ile B’deki son satır seçilir.'],
    [184,'SUM(tutar) @ MAX(tutar) OVER (PARTITION BY musteri) @ tutar=r',80,'Her müşterinin en yüksek tutarı 20, 20 ve 40.'],
    [185,'COUNT(*) @ SUM(tutar) OVER (PARTITION BY sube) @ tutar*2>=r',3,'A’da 20, B’de 40 ve C’de 0 eşik değerini karşılar.'],
    [186,'SUM(id) @ FIRST_VALUE(id) OVER (PARTITION BY musteri ORDER BY id) @ id<>r',13,'İlk kayıt olmayan satırlar 3, 4 ve 6.'],
    [187,'SUM(r) @ COUNT(tutar) OVER (ORDER BY id ROWS BETWEEN 1 PRECEDING AND CURRENT ROW) @ id>=2',8,'Son beş pencerenin dolu sayıları 2, 1, 1, 2 ve 2.'],
    [188,'COUNT(*) @ LAG(tutar,1,0) OVER (ORDER BY id) @ tutar>r',3,'Artışlar 1, 2 ve 5 numaralı satırlarda. 4’ün önceki değeri NULL.'],
    [189,'SUM(r) @ DENSE_RANK() OVER (PARTITION BY sube ORDER BY musteri) @ id<=5',7,'A sıraları 1, 2, 1 ve B sıraları 1, 2.'],
    [190,'SUM(tutar) @ NTILE(3) OVER (ORDER BY id DESC) @ r=2',20,'Orta dilimde 4 ve 3 var. NULL toplama katılmaz.']
  ],x=>{
    const [sonuc,islem,filtre]=x.split(' @ ');
    return 'SELECT '+sonuc+' FROM (\n  SELECT id, tutar,\n    '+islem+' AS r\n  FROM satis\n) p WHERE '+filtre;
  });
  grup(3,'Gruplama',14,[
    [191,'SUM(n) @ COUNT(DISTINCT musteri) @ sube',5,'Şubelerin farklı müşteri sayıları 2, 2, 1.'],
    [192,'MAX(n)-MIN(n) @ SUM(tutar) @ musteri',20,'Müşteri toplamları 30, 20 ve 40.'],
    [193,'SUM(n) @ MAX(tutar)-MIN(tutar) @ sube',30,'Şubelerin tutar aralıkları 10, 20 ve 0.'],
    [194,'COUNT(DISTINCT n) @ COUNT(tutar) @ musteri',2,'Dolu işlem sayıları 2, 2 ve 1.'],
    [195,'SUM(n*n) @ COUNT(*) @ tutar',8,'NULL dahil grup boyutları 1, 1, 2, 1, 1. Kareleri toplamı 8.'],
    [196,'SUM(n) @ MIN(id) @ sube, musteri',18,'A ve müşteri 1 grubundan yalnız 1 kalır. 21’den 3 çıkar.'],
    [197,'COUNT(n) @ SUM(tutar) @ tutar',4,'NULL grubunun toplamı NULL. Dış COUNT onu atlar.'],
    [198,'SUM(n) @ COUNT(*)-COUNT(tutar) @ musteri HAVING COUNT(*)>1',1,'İki uygun müşteri grubu içinde tek eksik tutar var.'],
    [199,'MAX(n) @ SUM(CASE WHEN tutar>=20 THEN id ELSE 0 END) @ sube',9,'B şubesinde 4 ve 5, A’da yalnızca 2 uygundur.'],
    [200,'SUM(n) @ COUNT(DISTINCT sube) @ musteri HAVING SUM(tutar)>=30',3,'Müşteri 1 iki, müşteri 3 tek şubede işlem yapmış.']
  ],x=>{
    const [sonuc,islem,grup]=x.split(' @ ');
    return 'SELECT '+sonuc+' FROM (\n  SELECT '+islem+' AS n\n  FROM satis GROUP BY '+grup+'\n) g';
  });
  return havuz;
}
