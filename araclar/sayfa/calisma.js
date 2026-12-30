const bul=s=>document.querySelector(s);
function oge(t,m){
  const e=document.createElement(t);
  if(m!=null)e.textContent=m;
  return e;
}
const secim=bul('.vt select');
let vt,onek,fonksiyonlar,hatalar;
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
  const q=aramaTerimi().replace(/^ora[ -]?(\d+)/,'ora-$1');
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
    a.href='#'+onek+'bolum-'+no;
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
function aramaTerimi(){
  const q=sade(arama.value.trim());
  if(vt==='postgresql')return q.replace(/^sqlstate[ :]+/,'');
  if(vt==='sqlserver')return q.replace(/^msg\s+/,'');
  if(vt==='mysql')return q.replace(/^error\s+/,'');
  return q;
}
arama.oninput=function(){
  const q=aramaTerimi();
  const onceki=tur.selectedIndex;
  if(hatalar.some(h=>sade(h.ad)===q)||/^(ora(?:-| ?\d)\d*|\d+)$/.test(q))tur.selectedIndex=1;
  else if(q&&fonksiyonlar.some(f=>sade(f.ad)===q))tur.selectedIndex=0;
  if(onceki!==tur.selectedIndex)kategorileriYukle();
  ara();
};
tur.onchange=function(){arama.value='';kategorileriYukle();ara()};
konu.onchange=ara;

// Senaryolar derslerdeki mevcut çözüm kayıtlarını paylaşır.
const senaryolar=[];
const oracleIsleri=[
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
];
function isleriKur(){
  bul('#isler').querySelectorAll('details').forEach(d=>d.remove());
  senaryolar.length=0;
  for(const [ad,istek,adimlar] of vt==='oracle'?oracleIsleri:digerIsler){
    const d=oge('details'),ol=oge('ol');
    d.append(oge('summary',ad),oge('p',istek),ol);
    for(const [no,m] of adimlar){
      const id=onek+'soru-'+no.replace('.','-');
      const li=oge('li'),a=oge('a',m?no+' · '+m:bul('#'+id+' h3').textContent);
      a.href='#'+id;
      li.append(a);ol.append(li);
    }
    const sayac=oge('span');
    d.firstChild.append(sayac);
    const kutular=adimlar.map(([no])=>bul('#'+onek+'soru-'+no.replace('.','-')+' .cozdum input'));
    senaryolar.push(()=>{
      sayac.textContent=' · '+kutular.filter(k=>k.checked).length+'/'+kutular.length+' tamamlandı';
    });
    bul('#isler').append(d);
  }
  senaryolariGuncelle();
}

function senaryolariGuncelle(){senaryolar.forEach(guncelle=>guncelle())}
document.addEventListener('atlas-ilerleme',senaryolariGuncelle);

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
const planMetni=bul('#plan-lab p').textContent;
const ornekler=[
  ['Tek gönderi','gonderi_id FROM gonderi WHERE gonderi_id = 1031',2,
    [['Seq Scan',1,1]], [['Index Seek',1,1]], [['Rows fetched before execution',1,1]],
    '1031 numaralı gönderiyi tekil anahtarla ara. Küçük bir tabloda tarama seçilmesi de normaldir.'],
  ['Duruma göre toplam','durum, COUNT(*) FROM gonderi GROUP BY durum',9,
    [['HashAggregate',5,5],['Seq Scan',60,60]], [['Hash Match (Aggregate)',4,5],['Clustered Index Scan',60,60]], [['Table scan on <temporary>','—',5],['Aggregate using temporary table','—',5],['Table scan on gonderi',60,60]],
    'Girdi satırlarını alttan başlayarak oku. 60 gönderi, 5 farklı durum için birer sonuç üretir.'],
  ['En yüksek beş ücret','gonderi_id, ucret FROM gonderi ORDER BY ucret DESC, gonderi_id',5,
    [['Limit',5,5],['Sort',5,5],['Seq Scan',60,60]], [['Top',5,5],['Sort',60,60],['Clustered Index Scan',60,60]], [['Limit',5,5],['Sort',60,5],['Table scan on gonderi',60,60]],
    'İlk beş satır için kaç gönderinin okunduğuna bak. Eşit ücretlerde gönderi numarası sırayı belirler.']
];
function planKur(){
  const oracle=vt==='oracle';
  if(oracle)bul("#plan-lab a").textContent="Planı adım adım izle";
  const kayit=' üzerinde 60 gönderiyle kaydedilen planlar. EXPLAIN ANALYZE sorguyu çalıştırır. Her adım bir kez çalıştı.';
  bul('#plan-lab p').textContent={
    oracle:planMetni,
    postgresql:'PostgreSQL 19'+kayit,
    mysql:'MySQL 9.7'+kayit+' Çizgi, tahmini belirtilmeyen adımı gösterir.',
    sqlserver:'Temsili plan. İşlemler ve tahminler eğitim örneğidir. Gerçek plan için komutları eğitim veritabanında sırayla çalıştır. SET STATISTICS XML için SHOWPLAN yetkisi gerekir.'
  }[vt];
  bul('#plan-lab .kod').hidden=oracle;
  bul('#plan-lab th:last-child').hidden=!oracle;
  bul('#plan-lab th:nth-child(2)').textContent=oracle?'Tahmin × kez':'Tahmin';
  bul('#plan-lab th:nth-child(3)').textContent=vt==='sqlserver'?'Örnek sonuç':'Gerçek';
  sec.replaceChildren();
  const adlar=oracle?planlar.map(p=>p.getAttribute('aria-label')):ornekler.map(o=>o[0]);
  for(const ad of adlar)sec.append(oge('option',ad));
  incele();
}
function ornekPlan(){
  const [,ifade,no,pg,ms,my,ipucu]=ornekler[sec.selectedIndex];
  const ilkBes=no===5;
  const sql='SELECT '+(ilkBes&&vt==='sqlserver'?'TOP (5) ':'')+ifade+(ilkBes&&vt!=='sqlserver'?' LIMIT 5':'')+';';
  bul('#plan-lab pre').textContent=vt==='sqlserver'?'SET STATISTICS XML ON;\n'+sql+'\nSET STATISTICS XML OFF;':
    (vt==='postgresql'?'EXPLAIN (ANALYZE, BUFFERS)\n':'EXPLAIN ANALYZE\n')+sql;
  const t=bul('#plan-lab tbody');
  t.replaceChildren();
  for(const r of {postgresql:pg,sqlserver:ms,mysql:my}[vt])satir(t,r,r[1]!=='—'&&r[1]!==r[2]);
  bul('#plan-lab [role=status]').textContent=ipucu;
  bul('#plan-lab a').href='#'+onek+'bolum-'+no;
  bul('#plan-lab a').textContent='İlgili derse git';
}

function incele(){
  if(vt!=='oracle')return ornekPlan();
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
sec.onchange=incele;

const seviye=bul('#meydan select'),gorev=bul('#meydan a');
function soruSec(){
  const bolumler=[[2,3,4,5,6,7,8],[9,10,11,12,13,14,15,16],vt==='oracle'?[17,18,19,20,23,70,71,72]:[17,18,19,20,21,22,24,25,26,27,28,29,30,70]][seviye.selectedIndex];
  const tum=bolumler.flatMap(no=>[...document.querySelectorAll('#'+onek+'bolum-'+no+' .soru')]);
  const kalan=tum.filter(s=>!s.querySelector('.cozdum input').checked);
  const aday=kalan.length>1?kalan.filter(s=>'#'+s.id!==gorev.hash):kalan;
  bul('#meydan [role=status]').textContent=kalan.length?kalan.length+' / '+tum.length+' soru kaldı.':'Bu seviyeyi tamamladın!';
  gorev.hidden=!aday.length;
  if(!aday.length)gorev.removeAttribute('href');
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
// Satır araçları yalnızca seçilen satırlara uygulanır. Tab tuşu odak geçişine ayrılır.
function taslakAraclari(d,t,ilk,kaydet){
  const arac=oge('div'),konum=oge('small');
  arac.className='eylem taslak-arac';
  function dugme(ad,is){
    const b=oge('button',ad);
    b.type='button';b.className='dugme';b.onclick=is;
    arac.append(b);
    return b;
  }
  function secim(){
    const a=t.selectionStart,b=t.selectionEnd,once=t.value.slice(0,a);
    konum.textContent='Satır '+once.split('\n').length+' · Sütun '+(a-once.lastIndexOf('\n'))+
      (a===b?'':' · '+(b-a)+' karakter seçildi');
    secili.disabled=a===b;
    secili.dataset.metin=t.value.slice(a,b);
  }
  function satirlar(islem){
    const a=t.selectionStart,b=t.selectionEnd;
    const bas=t.value.slice(0,a).lastIndexOf('\n')+1;
    const son=t.value.indexOf('\n',b>a?b-1:b);
    const bit=son<0?t.value.length:son;
    const satir=t.value.slice(bas,bit).split('\n');
    const kaldir=satir.every(x=>/^\s*--/.test(x));
    const yeni=satir.map(x=>{
      if(islem==='girinti')return '  '+x;
      if(islem==='azalt')return x.replace(/^( {1,2}|\t)/,'');
      return kaldir?x.replace(/^(\s*)-- ?/,'$1'):'-- '+x;
    }).join('\n');
    t.setRangeText(yeni,bas,bit,'select');
    t.focus();
    kaydet();degisti();
  }
  dugme('Girintile',()=>satirlar('girinti'));
  dugme('Girintiyi azalt',()=>satirlar('azalt'));
  dugme('Yorum aç / kapat',()=>satirlar('yorum'));
  const secili=dugme('Seçimi kopyala',null);
  secili.classList.add('kopya');
  const genis=dugme('Genişlet',()=>{
    const acik=d.classList.toggle('genis');
    genis.textContent=acik?'Daralt':'Genişlet';
    genis.setAttribute('aria-pressed',String(acik));
  });
  genis.setAttribute('aria-pressed','false');
  // Başlangıca dönmeden önce taslağı aynı oturumda geri alınabilir tut.
  let onceki=null;
  const don=dugme(ilk?'Başlangıca dön':'Temizle',()=>{
    if(t.value===ilk)return;
    onceki=t.value;t.value=ilk;
    geri.hidden=false;don.disabled=true;
    kaydet();secim();
  });
  const geri=dugme('Taslağı geri getir',()=>{
    t.value=onceki;onceki=null;geri.hidden=true;
    kaydet();degisti();t.focus();
  });
  geri.hidden=true;
  function degisti(){
    geri.hidden=true;onceki=null;
    don.disabled=t.value===ilk;
    secim();
  }
  t.addEventListener('input',degisti);
  for(const olay of ['selectionchange','select','keyup','click'])t.addEventListener(olay,secim);
  t.addEventListener('keydown',e=>{
    if((e.ctrlKey||e.metaKey)&&e.key==='/'){
      e.preventDefault();satirlar('yorum');
    }
  });
  degisti();
  t.before(arac);
  t.after(konum);
}

function editorKur(){
  const b=bul('.bolum:not([hidden])');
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
    let calistir=null;
    if(b.dataset.vt==='oracle'&&canliOracleAnahtari()){
      calistir=oge('button','Oracle’a aktar');
      calistir.className='dugme';
      calistir.onclick=()=>canliOracleAktar(t.value);
      eylem.append(calistir);
    }
    function guncelle(){
      kopya.dataset.metin=t.value;
      if(calistir)calistir.hidden=!canliOracleSorgusu(t.value);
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
      // T-SQL yordam tanımı ile EXEC farklı komut gruplarında çalışmalı.
      const ayirac=b.dataset.vt==='sqlserver'?'\nGO\n\n':'\n\n';
      const taslak=t.value.trim(),bitis=b.dataset.vt==='oracle'?blokSonu(taslak):'';
      const sql=taslak+bitis+ayirac+s.querySelector('.kontrol').textContent+'\n';
      const a=oge('a');a.href=URL.createObjectURL(new Blob([sql],{type:'text/plain;charset=utf-8'}));
      a.download=b.dataset.vt+'-'+s.dataset.soru.split(':').pop()+'.sql';a.click();setTimeout(()=>URL.revokeObjectURL(a.href),4000);
    };
    eylem.append(kopya,indir);
    d.append(oge('summary','SQL taslağını yaz'),oge('p',(calistir?'SELECT sorgusunu Oracle’a aktar düğmesiyle canlı alanda deneyebilirsin. ':'Burada kod çalışmaz. ')+'Gerekli hazırlıkları tamamla. İndirilen dosyada taslağın ve kontrol komutu bulunur. Komutları yalnızca yerel eğitim veritabanında DBeaver ile tek tek çalıştır.'),t,eylem,durum);
    taslakAraclari(d,t,bas?bas.textContent:'',t.oninput);
    const once=s.querySelector(':scope > details.beklenen, :scope > details:last-of-type');
    if(bas)bas.closest('.baslangic').after(d);else (once||s.querySelector('.soru-alt')).before(d);
  }
}
window.addEventListener('hashchange',editorKur);editorKur();
function araclariKur(){
  vt=secim.value;
  onek=vt==='oracle'?'':vt+'-';
  const ad=secim.selectedOptions[0].textContent;
  ({fonksiyonlar,hatalar}=vt==='oracle'?oracleRehberi():lehceRehberi(vt));
  bul('#rehber summary').textContent=ad+' fonksiyonları ve hata kodları';
  bul('#rehber .surum-notu').textContent=vt==='sqlserver'?
    'Örnekler SQL Server 2025 içindir. REGEXP fonksiyonları için uyumluluk düzeyi 170 kullan.':
    vt==='mysql'?'Örnekler MySQL 9.7 içindir.':vt==='postgresql'?'Örnekler PostgreSQL 19 içindir.':'Örnekler Oracle 26ai içindir.';
  bul('#meydan summary').textContent=ad+' SQL Challenge';
  arama.placeholder={oracle:'NVL, tarih, ORA-00904…',postgresql:'DATE_TRUNC, tarih, 42P01…',mysql:'IFNULL, tarih, 1062…',sqlserver:'ISNULL, tarih, 208…'}[vt];
  tur.selectedIndex=0;
  tur.onchange();
  bul('#esleme a').href='#'+onek+'bolum-11';
  isleriKur();
  planKur();
  performansKur(vt,onek);
  soruSec();
}
document.addEventListener('atlas-veritabani',araclariKur);
araclariKur();
karsilastirmaKur();
ilerlemePaneliKur();
mulakatKur();
semaKur();
bicimlendiriciKur();
sorguAdimlariKur();
islemLabKur();
yordamLabKur();
sorguAnaliziKur();
canliOracleKur();
