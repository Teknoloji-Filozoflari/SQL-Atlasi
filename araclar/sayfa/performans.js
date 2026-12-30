// Her çift aynı eğitim verisinde, aynı sırayla aynı sonucu üretmeli.
function performansDeneyleri(vt){
  const ms=vt==='sqlserver',ora=vt==='oracle';
  const ay={oracle:"TO_CHAR(kabul_tarihi, 'YYYY-MM')",postgresql:"TO_CHAR(kabul_tarihi, 'YYYY-MM')",
    mysql:"DATE_FORMAT(kabul_tarihi, '%Y-%m')",sqlserver:"CONVERT(char(7), kabul_tarihi, 126)"}[vt];
  const tarih=m=>ms?"'2026"+m+"01'":"DATE '2026-"+m+"-01'";
  const durumlar=baglac=>"SELECT gonderi_id FROM gonderi\nWHERE durum = 'TESLIM'\n"+baglac+"\nSELECT gonderi_id FROM gonderi\nWHERE durum = 'IADE'\nORDER BY gonderi_id;";
  return [
    {
      ad:'Anahtarla tek kayıt bulma',ders:3,sonuc:'1 satır · 1031',
      a:'SELECT gonderi_id\nFROM gonderi\nWHERE gonderi_id + 0 = 1031;',
      b:'SELECT gonderi_id\nFROM gonderi\nWHERE gonderi_id = 1031;',
      soru:'İki koşul da tek satır getiriyor. Planda hangi ayrıntıya bakmalısın?',
      secenek:['Anahtara doğrudan erişilip erişilmediğine','Yalnızca dönen satır sayısına'],dogru:0,
      neden:'Sütuna uygulanan işlem indeksle doğrudan aramayı engelleyebilir. B bu olanağı korur. Küçük tablolarda iki plan da tarama seçebilir.'
    },
    {
      ad:'İki sayımı tek taramada yapma',ders:9,sonuc:'1 satır · 43 teslim, 5 iade',
      a:"SELECT\n  (SELECT COUNT(*) FROM gonderi\n   WHERE durum = 'TESLIM') AS teslim,\n  (SELECT COUNT(*) FROM gonderi\n   WHERE durum = 'IADE') AS iade"+(ora?'\nFROM dual':'')+';',
      b:"SELECT\n  COUNT(CASE WHEN durum = 'TESLIM'\n             THEN 1 END) AS teslim,\n  COUNT(CASE WHEN durum = 'IADE'\n             THEN 1 END) AS iade\nFROM gonderi;",
      soru:'B sorgusunda CASE sonuna ELSE 0 eklemek neyi değiştirir?',
      secenek:['Yalnızca boş grupları etkiler','İki sayaç da tüm satırları sayar'],dogru:1,
      neden:'COUNT, sıfır dahil her dolu değeri sayar. ELSE olmadan eşleşmeyen satır NULL üretir. İki ayrı arama bazen seçici bir indeksle avantajlı olabilir. Tarama sayılarını planda doğrula.'
    },
    {
      ad:'Aylık tarih filtresi',ders:7,sonuc:'1 satır · Mart 2026’da 24 gönderi',
      a:"SELECT COUNT(*) AS adet\nFROM gonderi\nWHERE "+ay+" = '2026-03';",
      b:"SELECT COUNT(*) AS adet\nFROM gonderi\nWHERE kabul_tarihi >= "+tarih('03')+"\n  AND kabul_tarihi < "+tarih('04')+";",
      soru:'B neden nisan ayının ilk gününü dışarıda bırakıyor?',
      secenek:['Martın son günündeki tüm saatleri kapsamak için','Sadece gece yarısındaki kayıtları seçmek için'],dogru:0,
      neden:'Yarı açık aralık, kesirli saniyeleri de kapsar. Normal bir tarih indeksinde aralık aramasına izin verir. Örnek tabloda bu sütunda indeks olmadığı için okuma sayısı aynı kalabilir.'
    },
    {
      ad:'Gönderi başına hareket sayısı',ders:13,sonuc:'60 gönderi · toplam 281 hareket',
      a:'SELECT g.gonderi_id,\n  (SELECT COUNT(*) FROM hareket h\n   WHERE h.gonderi_id = g.gonderi_id) AS adet\nFROM gonderi g\nORDER BY g.gonderi_id;',
      b:'SELECT g.gonderi_id, COUNT(h.hareket_id) AS adet\nFROM gonderi g\nLEFT JOIN hareket h\n  ON h.gonderi_id = g.gonderi_id\nGROUP BY g.gonderi_id\nORDER BY g.gonderi_id;',
      soru:'Hareketi olmayan bir gönderi için B nasıl sıfır döndürür?',
      secenek:['COUNT(*) kullanarak','Eşleşen hareketin anahtarını sayarak'],dogru:1,
      neden:'LEFT JOIN gönderiyi korur. COUNT(h.hareket_id) boş eşleşmeyi saymaz. A planında iç sorgunun kaç kez çalıştığını ve her seferinde indeks kullanıp kullanmadığını kontrol et.'
    },
    {
      ad:'Gereksiz tekilleştirme',ders:15,sonuc:'48 farklı gönderi numarası',
      a:durumlar('UNION'),b:durumlar('UNION ALL'),
      soru:'UNION ALL burada neden aynı sonucu verir?',
      secenek:['Anahtar tekil ve iki durum birbirini dışlıyor','ORDER BY yinelenen satırları siliyor'],dogru:0,
      neden:'UNION yinelenen satırları kaldırır. Burada bir gönderi iki durumda birden olamaz. ALL ile tekilleştirme gereği kalkar, son sıralama yine gerekebilir. Farklı bir sütun seçersen tekilliği yeniden kontrol et.'
    }
  ];
}

// PostgreSQL ve MySQL ölçümleri eğitim verisinin ilk hâlinden alınmıştır.
// Sistemler farklı sayaçlar kullanır. A ve B yalnızca aynı sistemde karşılaştırılır.
const olcumYontemleri={
  postgresql:{
    birim:'Blok erişimi',kayit:[[1,1],[2,1],[1,1],[182,7],[5,5]],
    kaynak:'PostgreSQL 19 · Kaydedilmiş ölçüm',
    nasil:'EXPLAIN ANALYZE sorguyu çalıştırır. Planın en üst işlemindeki Buffers satırında shared hit ve read değerlerini topla. Alt adımlar bu sayıya dahil. Planning bölümünü ekleme.',
    komut:q=>'EXPLAIN (ANALYZE, BUFFERS)\n'+q
  },
  mysql:{
    birim:'Okuma isteği',kayit:[[62,1],[126,63],[63,63],[403,403],[175,175]],
    kaynak:'MySQL 9.7 · Kaydedilmiş ölçüm',
    nasil:'Aynı oturumda araya başka sorgu girmeden üç komutu çalıştır. Son Handler_read sayaçları toplamından ilk toplamı çıkar. Bu değer depolama motoruna giden istekleri sayar, fiziksel disk okumasını göstermez.',
    komut:q=>"SHOW SESSION STATUS LIKE 'Handler_read%';\n"+q+"\nSHOW SESSION STATUS LIKE 'Handler_read%';"
  },
  oracle:{
    birim:'Mantıksal okuma',kaynak:'Oracle · Kendi ölçümünü gir',
    nasil:'Sorgunun tüm satırlarını getir. Aynı oturumda hemen ardından DISPLAY_CURSOR komutunu çalıştır. En üst işlemdeki Buffers değerini al. Planı okumak için ilgili V$ görünümlerine erişim gerekir. Kayıtlı örnek için 46. bölümdeki planlara bak.',
    komut:q=>q.replace(/^SELECT(?=\s)/,'SELECT /*+ gather_plan_statistics */')+"\n\nSELECT * FROM TABLE(\n  DBMS_XPLAN.DISPLAY_CURSOR(NULL, NULL, 'ALLSTATS LAST')\n);"
  },
  sqlserver:{
    birim:'Mantıksal okuma',kaynak:'SQL Server · Kendi ölçümünü gir',
    nasil:'Komutları aynı oturumda çalıştır. İletilerde bu sorguya ait logical reads değerlerini topla. Worktable dahil tüm tabloları hesaba kat. Son komutla istatistik gösterimini kapat.',
    komut:q=>'SET STATISTICS IO ON;\n'+q+'\nSET STATISTICS IO OFF;'
  }
};

// Sorgu ve blok sayılarını aynı kaynaktan al. Üst satır alt işlemleri zaten içerir.
function arsivDeneyi(){
  const planlar=[...document.querySelectorAll('#bolum-45 .plan')];
  const cift=['TRUNC(kabul_tarihi)',"kabul_tarihi >= DATE '2024-03-05'"].map(parca=>
    planlar.find(p=>p.querySelector('.kopya').dataset.metin.includes(parca)));
  if(cift.some(p=>!p))return null;
  const kayit=cift.map(p=>Number(p.querySelector('tbody tr td:last-child').textContent.replaceAll('.','')));
  return {
    ad:'Oracle arşivinde tarih indeksi',ders:45,kayit,
    kaynak:'Oracle · 45. bölümün kayıtlı planları',
    sonuc:'110 satır · Önce 45. bölümdeki arsiv tablosunu ve arsiv_tarih_ix indeksini hazırla.',
    a:cift[0].querySelector('.kopya').dataset.metin,
    b:cift[1].querySelector('.kopya').dataset.metin,
    soru:'Bu planda B sorgusunun daha az blok okumasını ne sağladı?',
    secenek:['Daha az gönderi döndürmesi','Tarih indeksinde aralık taraması yapması'],dogru:1,
    neden:'A, TRUNC uygulanan tarihleri tabloyu tarayarak buluyor. B aynı 110 satır için indeksin ilgili aralığını okuyor. Farklı veri dağılımlarında plan değişebilir.'
  };
}

function performansKur(vt,onek){
  const lab=document.querySelector('#performans');
  const sec=lab.querySelector('select'),kip=lab.querySelector('input[type=checkbox]');
  const deneyler=performansDeneyleri(vt),yontem=olcumYontemleri[vt];
  const arsiv=vt==='oracle'&&arsivDeneyi();
  if(arsiv)deneyler.push(arsiv);
  const kartlar=[...lab.querySelectorAll('.deney')];
  const alanlar=kartlar.map(k=>k.querySelector('input'));
  const sonuc=lab.querySelector('.olcum-sonuc'),cevap=lab.querySelector('.deney-cevap');
  const sifirla=lab.querySelector('.olcum-sifirla');
  const bicim=new Intl.NumberFormat('tr-TR',{maximumFractionDigits:2});
  sec.replaceChildren(...deneyler.map((d,i)=>new Option((i+1)+'. '+d.ad,i)));
  if(arsiv)sec.selectedIndex=deneyler.length-1;
  kip.checked=false;
  lab.querySelector('.olcum-yontem').textContent=yontem.nasil;

  function sorgular(){
    const d=deneyler[sec.selectedIndex];
    kartlar.forEach((k,i)=>{
      const sql=i?d.b:d.a;
      k.querySelector('pre').textContent=kip.checked?yontem.komut(sql):sql;
    });
  }
  function karsilastir(){
    const [a,b]=alanlar.map(e=>e.valueAsNumber);
    const uygun=alanlar.every(e=>e.validity.valid&&Number.isSafeInteger(e.valueAsNumber));
    kartlar.forEach((k,i)=>{
      const oran=uygun?100*[a,b][i]/Math.max(1,a,b):0;
      k.querySelector('.olcum-cubuk span').style.width=oran+'%';
    });
    if(!uygun){
      sonuc.textContent='Karşılaştırmak için A ve B alanlarına sıfır veya daha büyük iki tam sayı gir.';
      return;
    }
    const fark=Math.abs(a-b);
    const yuzde=a>0?100*fark/a:0;
    const pay=a===0?'': ' (%'+(yuzde<0.01?'0,01’den az':bicim.format(yuzde))+')';
    sonuc.textContent=a===b?'İki sorguda da aynı sayıda okuma var.':
      'B sorgusunda A’ya göre '+bicim.format(fark)+(b<a?' daha az':' daha fazla')+' okuma var'+pay+'.';
    sonuc.textContent+=' Okuma sayısı tek başına çalışma süresini göstermez.';
  }
  function yukle(){
    const deney=deneyler[sec.selectedIndex];
    const kayit=deney.kayit??yontem.kayit?.[sec.selectedIndex];
    sifirla.textContent=kayit?'Kayıtlı ölçüme dön':'Değerleri temizle';
    alanlar.forEach((e,i)=>{e.value=kayit?kayit[i]:''});
    lab.querySelector('.olcum-kaynak').textContent=deney.kaynak??yontem.kaynak;
    karsilastir();
  }
  function deneySec(){
    const d=deneyler[sec.selectedIndex];
    sorgular();
    yukle();
    lab.querySelector('.deney-sonuc').textContent='Eğitim verisinde beklenen sonuç · '+d.sonuc;
    lab.querySelector('a').href='#'+onek+'bolum-'+d.ders;
    lab.querySelector('a').textContent=d.ders+'. bölüme git';
    lab.querySelector('.deney-soru').textContent=d.soru;
    cevap.textContent='';
    const dugmeler=[...lab.querySelectorAll('.deney-secim button')];
    dugmeler.forEach((b,i)=>{
      b.textContent=d.secenek[i];
      b.setAttribute('aria-pressed','false');
      b.onclick=()=>{
        dugmeler.forEach(x=>x.setAttribute('aria-pressed',String(x===b)));
        cevap.textContent=(i===d.dogru?'Doğru. ':'Tekrar düşün. ')+d.neden;
      };
    });
  }
  alanlar.forEach((e,i)=>{
    kartlar[i].querySelector('label span').textContent=yontem.birim+' · '+(i?'B':'A');
    e.oninput=()=>{
      lab.querySelector('.olcum-kaynak').textContent='Elle girilen değerler';
      karsilastir();
    };
  });
  sec.onchange=deneySec;
  kip.onchange=sorgular;
  sifirla.onclick=yukle;
  deneySec();
}
