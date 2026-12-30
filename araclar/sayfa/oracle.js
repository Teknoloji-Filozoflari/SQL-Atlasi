(function(){
'use strict';
const bul=s=>document.querySelector(s);
function oge(t,m){
  const e=document.createElement(t);
  if(m!=null)e.textContent=m;
  return e;
}
const fonksiyonlar=[
  ['NVL',4,'NULL yerine başka bir değer göster.',"NVL(NULL, 0)","0"],
  ['COALESCE',4,'Soldan ilk dolu değeri seç.',"COALESCE(NULL, NULL, 'Yok')","Yok"],
  ['NULLIF',4,'İki değer eşitse NULL döndür. Sıfıra bölmeyi önleyebilirsin.',"10 / NULLIF(0, 0)","NULL"],
  ['SUBSTR',6,'Metinden belirli bir parçayı al.',"SUBSTR('TR-452', 4, 3)","452"],
  ['INSTR',6,'Aranan metnin ilk konumunu bul.',"INSTR('TR-452', '-')","3"],
  ['TRIM',6,'Baştaki ve sondaki boşlukları temizle.',"TRIM('  Kargo  ')","Kargo"],
  ['REPLACE',6,'Metindeki eşleşmeleri değiştir.',"REPLACE('TR-452', '-', '/')","TR/452"],
  ['LENGTH',6,'Karakterleri say.',"LENGTH('Atlas')","5"],
  ['ROUND',6,'Sayıyı belirtilen basamağa yuvarla.',"ROUND(125.76, 1)","125,8 (ondalık ayırıcı oturuma bağlı)"],
  ['MOD',6,'Bölümden kalanı getir.',"MOD(17, 5)","2"],
  ['TRUNC',7,'Tarihi ayın ilk gününe indir.',"TO_CHAR(TRUNC(DATE '2025-04-19','MM'),'YYYY-MM-DD')","2025-04-01"],
  ['TO_CHAR',7,'Tarihi rapor için metne çevir.',"TO_CHAR(DATE '2025-04-19','DD.MM.YYYY')","19.04.2025"],
  ['TO_DATE',7,'Metni açık biçimle tarihe dönüştür.',"TO_DATE('19/04/2025','DD/MM/YYYY')","19 Nisan 2025"],
  ['ADD_MONTHS',7,'Tarihe ay ekle. Ay sonuna dikkat et.',"ADD_MONTHS(DATE '2025-01-31',1)","28 Şubat 2025 (Miladi takvim)"],
  ['LAST_DAY',7,'Ayın son gününü bul.',"LAST_DAY(DATE '2024-02-10')","29 Şubat 2024 (Miladi takvim)"],
  ['COUNT',9,'Satır sayısı ile dolu değer sayısını karşılaştır.',"COUNT(*), COUNT(NULL)","1 ve 0"],
  ['ROW_NUMBER',17,'Sıralanan satırlara sıra numarası ver.',"LEVEL AS n, ROW_NUMBER() OVER (ORDER BY LEVEL) AS sira","1, 2, 3"," CONNECT BY LEVEL <= 3 ORDER BY n"],
  ['LAG',18,'Bir önceki satırın değerini al.',"LEVEL AS n, LAG(LEVEL) OVER (ORDER BY LEVEL) AS onceki","NULL, 1, 2"," CONNECT BY LEVEL <= 3 ORDER BY n"],
  ['LISTAGG',19,'Sıralı değerleri tek metinde birleştir.',"LISTAGG(LEVEL, ', ') WITHIN GROUP (ORDER BY LEVEL)","1, 2, 3"," CONNECT BY LEVEL <= 3"]
];
const hatalar=[
  ['ORA-00904',13,'Geçersiz sütun veya ad. Tablo takma adını ve sütunun hangi sorgu katmanında göründüğünü kontrol et.'],
  ['ORA-00942',44,'Tablo veya görünüm bulunamadı. Şema adını, nesnenin varlığını ve erişim yetkini kontrol et.'],
  ['ORA-00998',9,'Görünümdeki hesaplanan sütuna AS ile bir ad ver.'],
  ['ORA-01427',12,'Tek değer beklenen alt sorgu birden fazla satır döndürdü. Alt sorguyu ayrı çalıştır. Birden çok eşleşme isteniyorsa IN kullan.'],
  ['ORA-01017',0,'Oturum açılamadı. Kullanıcı adını, parolayı ve bağlandığın servisi kontrol et.'],
  ['ORA-12514',50,'Listener servis adını tanımıyor. Bağlantıdaki servis adını doğrula.'],
  ['ORA-12541',50,'Listener bağlantısı kurulamadı. Sunucu adresini ve portu doğrula.'],
  ['ORA-00054',67,'Kaynak kilitli. İşlemi engelleyen oturumu yöneticinle incele.'],
  ['ORA-01555',26,'Tutarlı okuma için gereken eski veri artık yok. Sorgu süresini ve UNDO kullanımını incele.'],
  ['ORA-01000',34,'Açık cursor sınırı aşıldı. Uygulamada kapatılmayan cursor ve sonuç kümelerini kontrol et.'],
  ['ORA-01653',52,'Tablo için yeni alan ayrılamadı. Tablespace ve veri dosyası sınırlarını yöneticinle kontrol et.'],
  ['ORA-04068',37,'Paketin oturumdaki durumu kaybedildi. Yeniden derlemeleri ve uygulamanın başlangıç adımlarını kontrol et.']
];
const arama=bul('#rehber input'),tur=bul('#rehber select'),sonuc=bul('.eslesmeler');
function sade(m){return m.toLocaleLowerCase('tr').replace(/ı/g,'i').normalize('NFD').replace(/[\u0300-\u036f]/g,'')}
function ara(){
  const q=sade(arama.value.trim()).replace(/^ora[ -]?(\d+)/,'$1');
  sonuc.replaceChildren();
  for(const [ad,no,metin,ifade,beklenen,ek] of tur.selectedIndex?hatalar:fonksiyonlar){
    if(!sade(ad+' '+metin).includes(q))continue;
    const d=oge('details'),a=oge('a',no+'. bölüme git');
    a.href='#bolum-'+no;
    d.append(oge('summary',ad+' · '+metin.split('.')[0]),oge('p',metin));
    if(ifade){
      const sql='SELECT '+ifade+' FROM dual'+(ek||'')+';';
      const kutu=oge('div'),buton=oge('button','Kopyala');
      kutu.className='kod';buton.className='kopya';buton.dataset.metin=sql;
      kutu.append(oge('pre',sql),buton);d.append(kutu,oge('p','Beklenen sonuç — '+beklenen));
    }
    d.append(a);sonuc.append(d);
  }
  bul('#rehber [role=status]').textContent=sonuc.childElementCount+' sonuç';
  if(sonuc.childElementCount===1)sonuc.firstChild.open=true;
  sonuc.scrollTop=0;
}
arama.oninput=function(){
  if(/^(ora[ \d-]|\d)/i.test(this.value.trim()))tur.selectedIndex=1;
  else if(this.value&&fonksiyonlar.some(f=>f[0]===this.value.toUpperCase()))tur.selectedIndex=0;
  ara();
};
tur.onchange=function(){arama.value='';ara()};
ara();

// Her adım aynı veri kümesinde sınanan bir soruya gider.
for(const [ad,istek,adimlar] of [
  ['Tahsilat kontrolü','Finans ekibi eksik ödemeleri araştırıyor. Ödeme bulunmayan gönderileri de rapora kat. Aynı tutarda iki ödeme varsa ikisini de say.',[['11.2','Hiç ödeme almayanlar'],['11.5','Müşteri bazında tahsilat']]],
  ['Kargo hareketleri','Destek ekibi bir gönderinin bugün nerede olduğunu ve ödeme anında nerede bulunduğunu ayrı ayrı görmek istiyor. Son hareketi seçerken eşit tarihlere dikkat et.',[['17.1','Son hareket'],['70.2','Ödeme anındaki konum']]],
  ['Personel raporu','İnsan kaynakları geçmişte verilen ödülleri denetliyor. Bugünkü görevle ödül günündeki görevi birbirine karıştırma.',[['72.2','Güncel görev'],['72.1','Ödül tarihindeki görev'],['72.8','Personel dosyası']]],
  ['Yavaş rapor','Raporun sonucunu değiştirmeden gereksiz taramaları azalt. Önce 46. bölümdeki arşiv örneğini kur ve değişiklik öncesi planı sakla.',[['46.1','Tek tarama'],['46.2','Sıralama maliyeti'],['46.3','OR koşulu']]]
]){
  const d=oge('details'),ol=oge('ol');
  d.append(oge('summary',ad),oge('p',istek),ol);
  for(const [no,m] of adimlar){
    const li=oge('li'),a=oge('a',no+' · '+m);a.href='#soru-'+no.replace('.','-');li.append(a);ol.append(li);
  }
  bul('#isler').append(d);
}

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
