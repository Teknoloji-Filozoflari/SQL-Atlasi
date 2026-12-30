(function(){
'use strict';
var $=function(s,k){return (k||document).querySelector(s)}, $$=function(s,k){return Array.prototype.slice.call((k||document).querySelectorAll(s))};
var ANAHTAR='sql-atlasi', kayit={cozulen:{}}, sonKayit=oku()||{};
Object.assign(kayit,oku());
function oku(){try{return JSON.parse(localStorage.getItem(ANAHTAR)||'{}')||{}}catch(e){return null}}
/* Sayfa iki sekmede açık olabilir. Bu sekmede son okumadan beri değişmeyen her değer tarayıcıdaki kayıttan alınır.
   Böylece öteki sekmenin yazdığı kaybolmaz, orada silinen de geri gelmez. */
function uclu(bizim,once,oteki){
  var s={};
  Object.keys(Object.assign({},oteki,bizim)).forEach(function(k){
    var d=JSON.stringify(bizim[k])===JSON.stringify(once[k])?oteki[k]:bizim[k];
    if(d!==undefined)s[k]=d;
  });
  return s;
}
function birlestir(oteki){
  var s=uclu(kayit,sonKayit,oteki);
  ['cozulen','defter'].forEach(function(k){s[k]=uclu(kayit[k]||{},sonKayit[k]||{},oteki[k]||{})});
  return s;
}
function yerlestir(s){
  /* notlar değişkeni kayit.defter nesnesini gösterir. Nesne aynı kalır, içi yenilenir. */
  ['cozulen','defter'].forEach(function(k){
    var h=kayit[k]=kayit[k]||{};
    Object.keys(h).forEach(function(n){delete h[n]});
    s[k]=Object.assign(h,s[k]);
  });
  Object.assign(kayit,s);
}
function sakla(){
  try{
    var s=birlestir(oku()||sonKayit),metin=JSON.stringify(s);
    localStorage.setItem(ANAHTAR,metin);
    sonKayit=JSON.parse(metin);yerlestir(s);
    return true;
  }catch(e){return false}
}
var sakin=window.matchMedia&&matchMedia('(prefers-reduced-motion:reduce)').matches;
function el(ad,sinif,ic){var e=document.createElement(ad);if(sinif)e.className=sinif;if(ic!=null)e.innerHTML=ic;return e}
var duyuruP=$('.duyuru'),duyuruZ;
/* Ekran okuyucuya söylenecek kısa cümle. Aynı cümle ikinci kez de okunsun diye önce boşaltılır. */
function duyur(m){clearTimeout(duyuruZ);duyuruP.textContent='';duyuruZ=setTimeout(function(){duyuruP.textContent=m},120)}
function odakla(e){if(!e)return;if(!e.matches('a,button,input,select,textarea,summary,[tabindex]'))e.tabIndex=-1;e.focus({preventScroll:true})}
function kac(m){return String(m).replace(/[&<>]/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;'}[c]})}

/* tema */
var temaD=$('.tema');
function koyuMu(){var t=document.documentElement.getAttribute('data-theme');return t?t==='dark':matchMedia('(prefers-color-scheme:dark)').matches}
function temaYaz(){$('span',temaD).textContent=koyuMu()?'Açık tema':'Koyu tema'}
temaD.addEventListener('click',function(){var t=koyuMu()?'light':'dark';document.documentElement.setAttribute('data-theme',t);kayit.tema=t;sakla();temaYaz()});
temaYaz();

/* veri tablosu */
function tablo(t){
  var h='<div class="kaydir"><table class="veri"><thead><tr>'+t.kolon.map(function(k,i){return '<th class="'+t.tip[i]+'">'+kac(k)+'</th>'}).join('')+'</tr></thead><tbody>';
  t.satir.forEach(function(s){
    h+='<tr'+(s.t?' class="'+s.t+'"':'')+(s.k!=null?' data-k="'+kac(s.k)+'"':'')+(s.b!=null?' data-b="'+kac(s.b)+'"':'')+'>'+
      s.h.map(function(v,i){return v==null?'<td class="bos">[NULL]</td>':'<td class="'+t.tip[i]+'">'+kac(v)+'</td>'}).join('')+'</tr>'});
  h+='</tbody></table></div>';
  if(!t.satir.length)h+='<p class="adet">Hiç satır yok</p>';
  return h;
}

/* satırların eski yerinden yeni yerine kayması */
function yerler(k){var m={};$$('tr[data-k]',k).forEach(function(r){m[r.dataset.k]=r.getBoundingClientRect()});return m}
function kaydir(k,eski){
  if(sakin)return;
  $$('tr[data-k]',k).forEach(function(r){
    var e=eski[r.dataset.k];if(!r.animate)return;
    if(!e){r.animate([{opacity:0},{opacity:1}],{duration:320,easing:'ease-out'});return}
    var y=r.getBoundingClientRect(),dx=e.left-y.left,dy=e.top-y.top;
    if(dx||dy)r.animate([{transform:'translate('+dx+'px,'+dy+'px)'},{transform:'none'}],{duration:420,easing:'cubic-bezier(.3,.7,.2,1)'});
  });
}
function baglar(kap){
  var eski=$('.baglar',kap);if(eski)eski.remove();
  var p=$$('.pano',kap);if(p.length<2)return;
  var K=kap.getBoundingClientRect(),yol='';
  $$('tr[data-b]',p[0]).forEach(function(a){
    a.dataset.b.split(',').forEach(function(x){
      $$('tr[data-b]',p[1]).forEach(function(b){
        if(b.dataset.b!==x)return;
        var A=a.getBoundingClientRect(),B=b.getBoundingClientRect();
        if(B.left<=A.right)return;
        var x1=Math.min(A.right,$('.kaydir',p[0]).getBoundingClientRect().right)-K.left,y1=A.top+A.height/2-K.top,x2=B.left-K.left,y2=B.top+B.height/2-K.top,o=(x2-x1)/2;
        yol+='<path d="M'+x1+' '+y1+'C'+(x1+o)+' '+y1+' '+(x2-o)+' '+y2+' '+x2+' '+y2+'"/>';
      })})});
  if(yol){var s=el('div');s.innerHTML='<svg class="baglar" aria-hidden="true">'+yol+'</svg>';kap.appendChild(s.firstChild)}
}
function dugmeler(fig,git,durum){
  var alt=$('.sahne-alt',fig),g=el('button','dugme geri','Geri'),i=el('button','dugme ana ileri','İleri');
  g.type=i.type='button';alt.prepend(g);
  var say=el('span','kacinci');alt.appendChild(say);alt.appendChild(i);
  g.addEventListener('click',function(){git(durum.i-1)});
  i.addEventListener('click',function(){git(durum.i>=durum.n-1?0:durum.i+1)});
  fig.addEventListener('keydown',function(e){
    if(e.target.tagName==='INPUT')return;
    if(e.key==='ArrowRight'){e.preventDefault();git(Math.min(durum.i+1,durum.n-1))}
    if(e.key==='ArrowLeft'){e.preventDefault();git(durum.i-1)}});
  return function(){g.disabled=durum.i<=0;i.textContent=durum.i>=durum.n-1?'Baştan izle':'İleri';say.textContent=(durum.i+1)+' / '+durum.n};
}
function sahneKur(fig){
  var adim=JSON.parse($('script',fig).textContent),D={i:-1,n:adim.length},kap=$('.sahne-tablo',fig),an=$('.sahne-adim',fig),nok=$('.noktalar',fig);
  nok.innerHTML='';
  adim.forEach(function(a,i){var li=el('li'),b=el('button',null,String(i+1));b.type='button';b.setAttribute('aria-label',(i+1)+'. adım: '+a.ad.replace(/<[^>]+>/g,''));b.title=a.ad.replace(/<[^>]+>/g,'');b.addEventListener('click',function(){git(i)});li.appendChild(b);nok.appendChild(li)});
  var tazele=dugmeler(fig,function(i){git(i)},D),enYuksek=0;
  an.setAttribute('aria-live','polite');
  function git(i){
    if(i<0||i>=adim.length)return;
    var a=adim[i],eski=yerler(kap),ilk=D.i<0;D.i=i;
    an.innerHTML='<p class="adim-ad">'+(i+1)+'. '+a.ad+'</p>'+a.anlat;
    kap.innerHTML=a.tablo.map(function(t){return '<div class="pano">'+(t.ad?'<h4>'+kac(t.ad)+'</h4>':'')+tablo(t)+'</div>'}).join('');
    $$('.kaydir',kap).forEach(function(d){if(d.clientWidth&&d.scrollWidth>d.clientWidth+1)d.classList.add('dar')});
    $$('[data-a]',fig).forEach(function(x){x.classList.toggle('acik',x.dataset.a.split(' ').indexOf(String(i))>=0)});
    var gecen={};for(var j=0;j<i;j++)if(adim[j].koli>=0)gecen[adim[j].koli]=1;
    $$('.koli',fig).forEach(function(k){var n=+k.dataset.n;k.classList.toggle('etkin',n===a.koli);k.classList.toggle('bitti',n!==a.koli&&!!gecen[n]&&!$('.koli[data-n="'+a.koli+'"]',k)&&i<adim.length)});
    $$('button',nok).forEach(function(b,j){b.classList.toggle('gecti',j<i);if(j===i)b.setAttribute('aria-current','step');else b.removeAttribute('aria-current')});
    var sag=$('.sahne-sag',fig);
    if(innerWidth>820){sag.style.minHeight='';enYuksek=Math.max(enYuksek,sag.offsetHeight);sag.style.minHeight=enYuksek+'px'}else sag.style.minHeight='';
    if(!ilk)kaydir(kap,eski);
    baglar(kap);tazele();
    var ac=$('[data-a].acik',fig),kod=$('.sahne-kod',fig);
    if(ac&&!ilk&&kod.scrollHeight>kod.clientHeight+4){var q=kod.getBoundingClientRect(),kt=ac.closest('.koli.etkin'),r=(kt&&kt.offsetHeight<q.height-60?kt:ac).getBoundingClientRect();if(r.top<q.top||r.bottom>q.bottom)kod.scrollTop+=r.top-q.top-40}
  }
  git(0);
  fig._baglar=function(){baglar(kap)};
}
function izKur(fig){
  var v=JSON.parse($('script',fig).textContent),A=v.adim,D={i:-1,n:A.length+1},deg=$('.iz-deg',fig),cik=$('.iz-cikti',fig),alt=$('.sahne-alt',fig);
  var sur=el('input');sur.type='range';sur.min=0;sur.max=A.length;sur.setAttribute('aria-label','Adım');alt.appendChild(sur);
  var tazele=dugmeler(fig,git,D);
  sur.addEventListener('input',function(){git(+sur.value)});
  var gorulen=[];A.forEach(function(a){a.deger.forEach(function(d){if(gorulen.indexOf(d[0])<0)gorulen.push(d[0])})});
  function git(i){
    if(i<0||i>A.length)return;D.i=i;sur.value=i;
    var son=i===A.length,simdi=son?null:A[i],d={},yeni={};
    for(var j=0;j<=Math.min(i,A.length-1);j++)A[j].deger.forEach(function(x){yeni[x[0]]=j===i&&d[x[0]]!==x[1];d[x[0]]=x[1]});
    $$('.izkod li',fig).forEach(function(l){l.classList.toggle('su',!!simdi&&+l.dataset.s===simdi.satir)});
    var h='<p class="iz-anlat">'+(son?(v.hata?'Blok hatayla bitti.':'Blok bitti.'):(simdi.n||''))+'</p>';
    if(gorulen.length)h+='<h4>Değişkenler</h4><table class="veri"><tbody>'+gorulen.map(function(k){return '<tr><th>'+kac(k)+'</th><td class="'+(yeni[k]?'yeni':'')+'">'+(k in d?(d[k]===''?'NULL':kac(d[k])):'')+'</td></tr>'}).join('')+'</tbody></table>';
    deg.innerHTML=h;
    var c=v.cikti.slice(0,son?v.cikti.length:simdi.cikti);
    cik.innerHTML='<h4>Ekrana yazılan</h4><pre class="cikti">'+(c.length?kac(c.join('\n')):'(henüz bir şey yok)')+'</pre>'+(son&&v.hata?'<pre class="hata">'+kac(v.hata)+'</pre>':'');
    var sag=$('.sahne-sag',fig);if(innerWidth>820)sag.style.minHeight=Math.max(parseInt(sag.style.minHeight)||0,sag.offsetHeight)+'px';
    var l=$('.izkod li.su',fig),kod=$('.sahne-kod',fig);
    if(l&&kod.scrollHeight>kod.clientHeight+4){var r=l.getBoundingClientRect(),q=kod.getBoundingClientRect();if(r.top<q.top+20||r.bottom>q.bottom-10)kod.scrollTop+=r.top-q.top-60}
    tazele();
  }
  git(0);
}
function planKur(fig){
  var adim=JSON.parse($('script',fig).textContent),D={i:-1,n:adim.length},an=$('.sahne-adim',fig),nok=$('.noktalar',fig),enY=0;
  adim.forEach(function(a,i){var li=el('li'),b=el('button',null,String(i+1));b.type='button';b.setAttribute('aria-label',(i+1)+'. adım: '+a.ad);b.addEventListener('click',function(){git(i)});li.appendChild(b);nok.appendChild(li)});
  var tazele=dugmeler(fig,git,D);an.setAttribute('aria-live','polite');
  $$('tbody tr',fig).forEach(function(r){var j=adim.findIndex(function(a){return a.no===+r.dataset.n});if(j>=0)r.addEventListener('click',function(){git(j)})});
  function git(i){
    if(i<0||i>=adim.length)return;D.i=i;
    an.innerHTML='<p class="adim-ad">'+(i+1)+'. '+adim[i].ad+'</p>'+adim[i].m;
    $$('tbody tr',fig).forEach(function(r){var j=adim.findIndex(function(a){return a.no===+r.dataset.n});r.classList.toggle('isik',j===i);r.classList.toggle('bekler',j>i||j<0)});
    $$('button',nok).forEach(function(b,j){b.classList.toggle('gecti',j<i);if(j===i)b.setAttribute('aria-current','step');else b.removeAttribute('aria-current')});
    an.style.minHeight='';enY=Math.max(enY,an.offsetHeight);an.style.minHeight=enY+'px';tazele();
  }
  git(0);
}
function kur(kok){$$('.sahne',kok).forEach(function(f){if(f._k||f.closest('[data-yalniz][hidden]'))return;f._k=1;(f.classList.contains('iz')?izKur:f.classList.contains('plan')?planKur:sahneKur)(f)})}
addEventListener('resize',function(){$$('.sahne').forEach(function(f){if(f._baglar&&f.offsetParent)f._baglar()})});

/* tahmin, kopyalama, çözdüm */
function kopyala(m,d){
  var bitti=function(){var e=d.textContent;d.textContent='Kopyalandı';setTimeout(function(){d.textContent=e},1400)};
  var elle=function(){var t=el('textarea');t.value=m;t.style.cssText='position:fixed;opacity:0';document.body.appendChild(t);t.select();try{document.execCommand('copy');bitti()}catch(e){}t.remove()};
  if(navigator.clipboard&&navigator.clipboard.writeText)navigator.clipboard.writeText(m).then(bitti,elle);else elle();
}
/* .NET, Java, Python sekmeleri: birinde seçilen dil hepsinde açılır */
function dilSec(ad){$$('.uygulama').forEach(function(u){
  var var_=$$('.diller button',u).some(function(b){return b.dataset.dil===ad});if(!var_)return;
  $$('.diller button',u).forEach(function(b){b.setAttribute('aria-pressed',b.dataset.dil===ad)});
  $$('div[data-dil]',u).forEach(function(p){p.hidden=p.dataset.dil!==ad});
})}
if(kayit.dil)dilSec(kayit.dil);
document.addEventListener('click',function(e){
  var d=e.target.closest('.diller button');
  if(d){var y=d.getBoundingClientRect().top;kayit.dil=d.dataset.dil;sakla();dilSec(kayit.dil);scrollBy({top:d.getBoundingClientRect().top-y,behavior:'instant'});return}
  d=e.target.closest('.kopya');
  if(d){kopyala(d.dataset.metin||$('pre',d.closest('.kod')).textContent,d);return}
  d=e.target.closest('.tahmin li button');
  if(d){
    if(d.getAttribute('aria-disabled'))return;
    var t=d.closest('.tahmin'),n=$('.neden',t),dogru='';
    $$('li button',t).forEach(function(b){b.setAttribute('aria-disabled','true');if(b.dataset.d==='1'){dogru=b.textContent.trim();b.classList.add('dogru')}});
    var bildi=d.dataset.d==='1';if(!bildi)d.classList.add('yanlis');n.hidden=false;
    duyur((bildi?'Doğru bildin. ':'Değil. Doğru cevap: '+dogru+'. ')+n.textContent.trim());return}
  if(!e.target.closest('.ara'))$('.ara-sonuc').hidden=true;
  if(menu.classList.contains('acik')&&!e.target.closest('.menu')&&!e.target.closest('.menu-ac'))menuKapa();
});
/* Rotalar yalnızca seçilen veritabanının derslerini kullanır. */
var rotalar=[];
function rotaKur(v){
  var oracle=v==='oracle',onek=oracle?'':v+'-';
  $('.rotalar').replaceChildren();
  $('#rota-baslik').textContent='İş hayatında '+vtD.selectedOptions[0].textContent;
  var gunluk=['Günlük sorgular','Tarihe göre gönderileri bul, eksik değerleri ayırt et ve müşterileri eşleştir.',[2,3,4,5,7,8,10,11]];
  rotalar=(oracle?[
    gunluk,
  ['Aylık raporlama', 'Şube toplamlarını hesapla, önceki ayla karşılaştır ve çok katmanlı bir personel raporu hazırla.', [9,12,14,16,17,18,19,70,71,72]],
  ['PL/SQL ile otomasyon', 'Bir sorguyu prosedüre dönüştür, hataları yönet ve kodu bir pakette topla.', [31,32,33,34,35,36,37]],
  ['Yavaş sorgu analizi', 'Çalışma planını oku, index kullanımını incele ve tahminleri gerçek satır sayılarıyla karşılaştır.', [45,46,47,49,75,76]]
]:[
  gunluk,
  ['Aylık raporlama','Şube toplamlarını hesapla, önceki ayla karşılaştır ve son hareketleri bul.',[9,12,14,16,17,18,19,70]],
  ['Veri kalitesi','Metinleri temizle, alt sorguları birleştir, hiyerarşi ve JSON verisini incele.',[6,13,15,20,21,22]],
  ['Tablo ve işlem yönetimi','Kayıtları güncelle, işlemleri geri al ve tablolar için kısıtlar tanımla.',[24,25,26,27,28,29,30]]
]).map(function(r){
  var kart=el('div','rota'),baslik=el('h3'),aciklama=el('p'),durum=el('span'),cubuk=el('progress'),
      ayrinti=el('details'),ozet=el('summary'),liste=el('ul'),git=el('a','dugme'),sorular=[];
  baslik.textContent=r[0];aciklama.textContent=r[1];
  cubuk.setAttribute('aria-label',r[0]+' ilerlemesi');
  ozet.textContent=r[2].length+' bölüm';
  r[2].forEach(function(no){
    var b=$('#'+onek+'bolum-'+no),li=el('li'),a=el('a');
    a.href='#'+b.id;a.textContent=no+'. '+b.dataset.ad;
    li.append(a);liste.append(li);
    sorular=sorular.concat($$('.soru',b));
  });
  ayrinti.append(ozet,liste);kart.append(baslik,aciklama,durum,cubuk,ayrinti,git);$('.rotalar').append(kart);
  cubuk.max=sorular.length;
  return function(){
    var kalan=sorular.filter(function(s){return !kayit.cozulen[s.dataset.soru]});
    cubuk.value=sorular.length-kalan.length;
    durum.textContent=kalan.length?cubuk.value+' / '+cubuk.max+' soru çözüldü':'Tüm sorular çözüldü ✓';
    git.href=kalan.length?'#'+kalan[0].id:'#'+onek+'bolum-'+r[2][0];
    git.textContent=kalan.length?'Soru '+kalan[0].dataset.soru.split(':').pop()+' →':'Baştan gözden geçir';
    git.setAttribute('aria-label',r[0]+' · '+git.textContent);
  };
});
  rotalar.forEach(function(guncelle){guncelle()});
}
function say(){
  document.dispatchEvent(new Event('atlas-ilerleme'));
  rotalar.forEach(function(guncelle){guncelle()});
  $$('.harita a[data-sorular]').forEach(function(a){
    var s=a.dataset.sorular?a.dataset.sorular.split(' '):[],n=s.filter(function(x){return kayit.cozulen[x]}).length,k=$('.kac',a);
    if(s.length)k.textContent=n?n+' / '+s.length+' çözüldü':s.length+' soru';
    var tam=s.length&&n===s.length;a.classList.toggle('tam',!!tam);
    $$('.menu a[href="'+a.getAttribute('href')+'"]').forEach(function(m){m.classList.toggle('tam',!!tam)});
  });
}
var kutu={};
$$('.soru').forEach(function(s){
  var c=$('.cozdum input',s),n=s.dataset.soru;
  kutu[n]=c;
  c.checked=!!kayit.cozulen[n];
  c.addEventListener('change',function(){
    if(c.checked)kayit.cozulen[n]=1;
    else delete kayit.cozulen[n];
    sakla();say();listeYaz();
    if(c.checked)document.dispatchEvent(new CustomEvent('atlas-ders-cozuldu',{
      detail:{kod:s.closest('.bolum').dataset.vt,soru:n}
    }));
  });
});
say();

/* ilerlemeyi dosyayla ya da kopyalayarak taşıma: soru numaralarından oluşan düz bir liste. Oracle 12.1, ötekiler postgresql:12.1 diye yazılır */
var ilerleme=$('.ilerleme'),liste=$('textarea',ilerleme),dosya=$('input[type=file]',ilerleme),ilDurum=$('.ilerleme-durum',ilerleme);
function cozulenler(){return Object.keys(kutu).filter(function(n){return kayit.cozulen[n]})}
function listeYaz(){liste.value=cozulenler().join(', ')}
function listeOku(m){
  var yeni=0,vardi=0,gorulen={};
  (String(m).match(/(?:[a-z]+:)?\d+\.\d+/g)||[]).forEach(function(n){if(!kutu[n]||gorulen[n])return;gorulen[n]=1;if(kayit.cozulen[n])vardi++;else{kayit.cozulen[n]=1;kutu[n].checked=true;yeni++}});
  if(yeni){sakla();say()}
  listeYaz();
  ilDurum.textContent=yeni?yeni+' soru daha işaretlendi. Toplam '+cozulenler().length+' soru çözülmüş görünüyor.':vardi?'Bu sorular burada zaten işaretli.':'Soru numarası bulunamadı. Liste 1.1, 1.2 gibi numaralardan oluşmalı.';
}
listeYaz();
$('.kaydet',ilerleme).addEventListener('click',function(){
  var c=cozulenler();if(!c.length){ilDurum.textContent='Henüz işaretli soru yok.';return}
  var u=URL.createObjectURL(new Blob(['SQL Atlası, çözülen sorular\n'+c.join('\n')+'\n'],{type:'text/plain'})),a=el('a');
  a.href=u;a.download='sql-atlasi-ilerleme.txt';a.hidden=true;ilerleme.appendChild(a);a.click();setTimeout(function(){ilerleme.removeChild(a);URL.revokeObjectURL(u)},4000);
  ilDurum.textContent=c.length+' soru sql-atlasi-ilerleme.txt dosyasına yazıldı. İndirilenler klasörüne bak.';
});
$('.yukle',ilerleme).addEventListener('click',function(){dosya.click()});
dosya.addEventListener('change',function(){var f=dosya.files[0];if(!f)return;var o=new FileReader();o.onload=function(){listeOku(o.result);dosya.value=''};o.onerror=function(){ilDurum.textContent='Dosya okunamadı. Listeyi kutuya yapıştırmayı dene.'};o.readAsText(f)});
$('.isaretle',ilerleme).addEventListener('click',function(){listeOku(liste.value)});

/* Defter anahtarları veritabanı önekli kalıcı bölüm ve soru kimlikleridir. */
var defter=$('#defter'),notlar=kayit.defter=kayit.defter||{},hedefler=new Map();
$$('.bolum').forEach(function(b){
  if(!$('.gec',b))return;
  hedefler.set(b.id,{vt:b.dataset.vt,ad:b.dataset.no+'. '+b.dataset.ad});
  $$('.soru',b).forEach(function(s){hedefler.set(s.id,{vt:b.dataset.vt,ad:$('h3',s).textContent})});
});
function defterYaz(){
  var tur=$('select',defter).value,ara=kucuk($('[type=search]',defter).value.trim()),ul=$('ul',defter),adet=0;
  ul.replaceChildren();
  hedefler.forEach(function(h,id){
    var n=notlar[id];if(h.vt!==vt||!n)return;
    adet++;
    if((tur!=='hepsi'&&!n[tur])||!kucuk(h.ad+' '+n.not).includes(ara))return;
    var li=el('li'),a=el('a');a.href='#'+id;a.textContent=(n.favori?'★ ':'')+h.ad;li.append(a);
    if(n.not){var p=el('p');p.textContent=n.not;li.append(p)}
    ul.append(li);
  });
  $('.defter-ozet').textContent=vtD.selectedOptions[0].textContent+' · '+adet+' kayıt';
  $('.defter-bos').textContent=!adet?'Bir bölüm veya soruda ☆ Favoriye ekle ya da Not ekle düğmesini kullan.':ul.children.length?'':'Eşleşen kayıt yok.';
  defter.hidden=!adet&&location.hash!=='#defter';
}
$('select',defter).addEventListener('change',defterYaz);
$('[type=search]',defter).addEventListener('input',defterYaz);
function notKur(x){
  var id=x.id,h=hedefler.get(id);if(!h||h.yenile)return;
  var panel=el('div','not-kutu','<div class="not-arac"><button class="dugme"></button><button class="dugme"></button><a href="#defter">Kayıtlarım</a></div><div hidden><textarea rows="4" placeholder="Örneğin bu sorguda WHERE yerine ON kullanmamın nedeni…"></textarea><small>Otomatik kaydedilir. Silmek için metni temizle. Şirket verisi veya parola yazma.</small></div><div role="status"></div>');
  var tuslar=$$('button',panel),fav=tuslar[0],acma=tuslar[1],t=$('textarea',panel),durum=$('[role=status]',panel);
  t.setAttribute('aria-label',h.ad+' için kişisel not');
  t.id='not-'+id;acma.setAttribute('aria-controls',t.id);
  function etiket(){
    var f=!!notlar[id]?.favori;
    fav.setAttribute('aria-pressed',String(f));fav.textContent=f?'★ Favoride':'☆ Favoriye ekle';
    fav.title=f?'Favorilerden çıkar':'Favoriye ekle';
    acma.setAttribute('aria-expanded',String(!t.parentNode.hidden));
    acma.textContent=!t.parentNode.hidden?'Notu kapat':t.value.trim()?'Notu düzenle':'Not ekle';
  }
  h.yenile=function(){t.value=notlar[id]?.not||'';etiket()};
  $('a',panel).onclick=function(){$('select',defter).selectedIndex=0;$('[type=search]',defter).value=''};
  function yaz(f){
    var m=t.value.trim()?t.value:'';
    if(f||m)notlar[id]={favori:f,not:m};else delete notlar[id];
    durum.textContent=sakla()?'':'Tarayıcıya kaydedilemedi. Sayfayı kapatmadan yedeği indir.';
    etiket();
  }
  fav.onclick=function(){yaz(!notlar[id]?.favori)};
  acma.onclick=function(){t.parentNode.hidden=!t.parentNode.hidden;etiket();if(!t.parentNode.hidden)t.focus()};
  t.oninput=function(){yaz(!!notlar[id]?.favori)};
  h.yenile();$(x.classList.contains('soru')?'h3':'header',x).after(panel);
}
var yedekGirdi=$('[type=file]',defter),yedekDurum=$('[role=status]',defter);
$('.yedekle',defter).onclick=function(){
  var a=el('a'),metin=JSON.stringify({sqlAtlasiDefter:1,kayitlar:notlar},null,2);
  a.href=URL.createObjectURL(new Blob([metin],{type:'application/json'}));
  a.download='sql-atlasi-defter.json';a.click();setTimeout(function(){URL.revokeObjectURL(a.href)},4000);
};
$('.geri-al',defter).onclick=function(){yedekGirdi.click()};
yedekGirdi.onchange=async function(){
  var f=this.files[0];if(!f)return;this.value='';
  try{
    var veri=JSON.parse(await f.text()),y=veri.kayitlar;
    if(veri.sqlAtlasiDefter!==1||!y||typeof y!=='object'||Array.isArray(y))throw Error();
    var yeni=Object.assign({},notlar),korunan=0,adet=0;
    Object.keys(y).forEach(function(id){
      if(!hedefler.has(id))return;
      var n=y[id],eski=notlar[id];
      if(typeof n.favori!=='boolean'||typeof n.not!=='string')throw Error();
      if(!n.favori&&!n.not.trim())return;
      if(eski?.not&&n.not&&eski.not!==n.not)korunan++;
      yeni[id]={favori:!!(eski?.favori||n.favori),not:eski?.not||n.not};adet++;
    });
    kayit.defter=yeni;
    if(!sakla()){kayit.defter=notlar;yedekDurum.textContent='Yedek kaydedilemedi. Tarayıcı depolama alanını kontrol et.';return}
    notlar=yeni;hedefler.forEach(function(h){if(h.yenile)h.yenile()});defterYaz();
    yedekDurum.textContent=adet+' kayıt okundu. '+korunan+' farklı yerel not korundu.';
  }catch(e){yedekDurum.textContent='Geçerli bir SQL Atlası defter yedeği seç.'}
};

/* Öteki sekmede yapılan değişiklik burada da görünsün */
function esitle(){
  var o=oku();if(!o)return;
  var temiz=liste.value===cozulenler().join(', ');
  yerlestir(birlestir(o));sonKayit=o;
  Object.keys(kutu).forEach(function(n){kutu[n].checked=!!kayit.cozulen[n]});
  if(temiz)listeYaz();
  say();
  hedefler.forEach(function(h){if(h.yenile)h.yenile()});
  defterYaz();
}
addEventListener('storage',function(e){if(e.key===ANAHTAR||e.key===null)esitle()});
addEventListener('pageshow',function(e){if(e.persisted)esitle()});

/* veritabanı seçimi: adresteki bölüm hangisininse o, yoksa son seçilen */
var vtD=$('.vt select'),vt=$$('option',vtD).some(function(o){return o.value===kayit.vt})?kayit.vt:vtD.value;
function vtYaz(v){
  if(v!==vt){vt=v;kayit.vt=v;sakla()}
  vtD.value=v;
  if($('#sql-arac').dataset.vt!==v){
    $('#sql-arac').dataset.vt=v;
    rotaKur(v);
    document.dispatchEvent(new Event('atlas-veritabani'));
  }
  defterYaz();
  $$('[data-yalniz]').forEach(function(x){x.hidden=x.dataset.yalniz!==v});
  $$('.vt-secim button').forEach(function(b){b.setAttribute('aria-pressed',b.dataset.vt===v)});
  $('.kontrol-ornek').textContent=v==='sqlserver'?"EXEC kontrol '12.1';":v==='mysql'?"CALL kontrol('12.1');":"SELECT * FROM kontrol('12.1');";
}
function vtSec(v){
  var b=$('.bolum:not([hidden])');
  if(b){location.hash=(v===vtD.options[0].value?'':v+'-')+'bolum-'+b.dataset.no;return}
  vtYaz(v);kur($('#ana'));duyur(vtD.selectedOptions[0].textContent+' seçildi.');
}
vtD.addEventListener('change',function(){vtSec(vtD.value)});
$$('.vt-secim button').forEach(function(b){b.addEventListener('click',function(){vtSec(b.dataset.vt)})});
vtYaz(vt);

/* menü ve sayfa geçişi */
var menu=$('#menu'),menuD=$('.menu-ac');
function menuKapa(){menu.classList.remove('acik');menuD.setAttribute('aria-expanded','false')}
menuD.addEventListener('click',function(){var a=menu.classList.toggle('acik');menuD.setAttribute('aria-expanded',a)});
addEventListener('keydown',function(e){
  if(e.key!=='Escape')return;
  var s=$('.ara-sonuc'),o=document.activeElement;
  if(!s.hidden){if(s.contains(o))$('.ara input').focus();s.hidden=true}
  if(menu.classList.contains('acik')){if(menu.contains(o))menuD.focus();menuKapa()}
});
/* "İçeriğe geç": adresi değiştirmez, açık olan sayfanın başlığına gider */
$('.atla').addEventListener('click',function(e){e.preventDefault();var h=$('.bolum:not([hidden]) h1')||$('#ana h1');h.scrollIntoView({block:'center'});odakla(h)});
var baslik=document.title;
var acildi=false;
function ac(){
  if(acildi&&location.hash==='#icerik')return;
  var x=document.getElementById(location.hash.slice(1)),ana=$('#ana'),b=x&&x.closest('.bolum'),ayni=b&&!b.hidden,ilk=!acildi;
  acildi=true;
  vtYaz(b?b.dataset.vt:vt);
  if(!ayni){
    $$('.bolum').forEach(function(a){a.hidden=a!==b});ana.hidden=!!b;
    document.title=b?b.dataset.ad+' | '+baslik:baslik;
    $$('.menu a').forEach(function(a){if(b&&a.getAttribute('href')==='#'+b.id){a.setAttribute('aria-current','page');var r=a.getBoundingClientRect();if(r.top<80||r.bottom>innerHeight)menu.scrollTop+=r.top-innerHeight/3}else a.removeAttribute('aria-current')});
    if(b){notKur(b);$$('.soru',b).forEach(notKur)}
    kur(b||ana);
  }
  menuKapa();
  if(x&&(x.id==='mulakat'||x.id==='tablo-haritasi'||x.id==='sql-bicimlendirici'||x.id==='sorgu-adimlari'||x.id==='islem-lab'||x.id==='yordam-lab'||x.id==='sorgu-analizi'||x.id==='canli-oracle'))x.open=true;
  if(x&&x!==b&&x!==ana&&x.id!=='icerik'&&!x.closest('header,nav')){x.scrollIntoView();if(!ilk)odakla(/^H\d$/.test(x.tagName)?x:$('h1,h2,h3',x)||x);return}
  scrollTo(0,0);
  if(!ilk)odakla($('h1',b||ana));
}
addEventListener('hashchange',ac);ac();

/* arama */
var ara=$('.ara input'),sonuc=$('.ara-sonuc'),dizin=null;
var es={'c#':'.net',dotnet:'.net','ado.net':'.net',jdbc:'java',paging:'offset',sayfalama:'offset',limit:'fetch first',top:'fetch first',indeks:'index',tetikleyici:'trigger',imlec:'cursor','stored procedure':'prosedur',procedure:'prosedur',package:'paket',function:'fonksiyon','alt sorgu':'ic ice',subquery:'ic ice',cte:'with',backup:'yedek','execution plan':'calisma plani'};
/* bir sözün o veritabanındaki karşılığı */
var esVt={postgresql:{paging:'limit',sayfalama:'limit',limit:'limit',top:'limit',minus:'except',nvl:'coalesce',decode:'case when',sysdate:'current_date','connect by':'with recursive'},sqlserver:{paging:'offset',sayfalama:'offset',limit:'top',minus:'except',nvl:'isnull',decode:'case when',sysdate:'getdate','connect by':'with',listagg:'string_agg','dirty read':'nolock',auto_increment:'identity'},mysql:{paging:'limit',sayfalama:'limit',limit:'limit',top:'limit',minus:'except',nvl:'ifnull',decode:'case when',sysdate:'now','connect by':'with recursive',listagg:'group_concat',string_agg:'group_concat',merge:'on duplicate key',upsert:'on duplicate key',sequence:'auto_increment',identity:'auto_increment'}};
function kucuk(m){return m.toLocaleLowerCase('tr').replace(/ı/g,'i').replace(/[çğöşü]/g,function(c){return{'ç':'c','ğ':'g','ö':'o','ş':'s','ü':'u'}[c]})}
function dizinle(){dizin=[];$$('.bolum').forEach(function(b){
  dizin.push({vt:b.dataset.vt,no:b.dataset.no,ad:b.dataset.ad,alt:$('.ozet',b).textContent,yer:b.id,m:kucuk(b.dataset.ad),g:kucuk(b.textContent),p:3});
  $$('h2[id],.soru',b).forEach(function(h){var ad=h.tagName==='H2'?h.textContent:$('h3',h).textContent;dizin.push({vt:b.dataset.vt,no:b.dataset.no,ad:ad,alt:b.dataset.no+'. bölüm, '+b.dataset.ad,yer:h.id,m:kucuk(ad),g:'',p:2})})})}
ara.addEventListener('focus',function(){if(!dizin)dizinle()});
ara.addEventListener('input',function(){
  if(!dizin)dizinle();
  var s=kucuk(ara.value.trim());s=((esVt[vt]||{})[s]||es[s]||s).split(/\s+/).filter(Boolean);sonuc.hidden=!s.length;if(!s.length){duyur('');return}
  var kac_=function(x){return x.replace(/[^a-z0-9_]/g,'\\$&')},bas='(^|[^a-z0-9_])',tam=new RegExp(bas+s.map(kac_).join('\\s+')+'(?![a-z0-9_])'),tamlar=new RegExp(tam.source,'g'),baslar=s.map(function(x){return new RegExp(bas+kac_(x))});
  var hepsi=function(m){return baslar.every(function(x){return x.test(m)})};
  var r=dizin.filter(function(d){return d.vt===vt}).map(function(d){var p=0,n=d.g?(d.g.match(tamlar)||[]).length:0;
    if(tam.test(d.m))p=d.p+6;else if(hepsi(d.m))p=d.p+3;
    else if(n)p=2+Math.min(n/100,.9);
    else if(s.every(function(x){return d.m.indexOf(x)>=0}))p=1.5;
    else if(d.g&&hepsi(d.g))p=1;
    return{d:d,p:p}}).filter(function(x){return x.p}).sort(function(a,b){return b.p-a.p}).slice(0,12);
  sonuc.innerHTML=r.length?r.map(function(x){return '<a href="#'+x.d.yer+'">'+kac(x.d.ad)+'<small>'+kac(x.d.alt)+'</small></a>'}).join(''):'<p>Bu kelimeyle bir şey bulunamadı. Daha kısa bir kelime dene.</p>';
  duyur(r.length?r.length+' sonuç. Aşağı okla gez.':'Sonuç yok.');
});
sonuc.addEventListener('click',function(e){if(e.target.closest('a')){sonuc.hidden=true;ara.value=''}});
ara.addEventListener('keydown',function(e){
  var a=$('a',sonuc);if(!a||sonuc.hidden)return;
  if(e.key==='Enter')a.click();
  if(e.key==='ArrowDown'){e.preventDefault();a.focus()}
});
sonuc.addEventListener('keydown',function(e){
  var l=$$('a',sonuc),i=l.indexOf(document.activeElement);if(i<0)return;
  if(e.key==='ArrowDown'){e.preventDefault();if(l[i+1])l[i+1].focus()}
  if(e.key==='ArrowUp'){e.preventDefault();(l[i-1]||ara).focus()}
});
$('.ara').addEventListener('focusout',function(e){if(e.relatedTarget&&!this.contains(e.relatedTarget))sonuc.hidden=true});
})();
