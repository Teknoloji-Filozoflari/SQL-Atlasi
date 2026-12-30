// Denemenin bitiş zamanı sabittir. Sekme uyuduğunda geçen süre kaybolmaz.
function mulakatKur(){
  const panel=bul('#mulakat'),al=s=>panel.querySelector(s);
  const seviye=al('[name=seviye]'),konu=al('[name=konu]'),adet=al('[name=adet]'),sure=al('[name=sure]');
  const alan=al('.m-yanitlar'),aciklama=al('.m-aciklama'),ileri=al('.m-ileri');
  const bellek=new Map();
  let banka,kayit,anahtar,deneme,saat;
  const baslik=oge('tr');
  for(const ad of mulakatKolon)baslik.append(oge('th',ad));
  al('thead').append(baslik);
  for(const s of mulakatVeri)satir(al('tbody'),s.map(x=>x??'NULL'),false);
  mulakatSeviyeleri.forEach((ad,i)=>seviye.add(new Option(ad,i)));
  function karistir(dizi){
    const a=dizi.slice();
    for(let i=a.length-1;i>0;i--){
      const j=Math.floor(Math.random()*(i+1));
      [a[i],a[j]]=[a[j],a[i]];
    }
    return a;
  }
  function secenekler(cevap){
    const n=cevap==='NULL'?0:Number(cevap);
    const adaylar=[...new Set([n-1,n+1,n+2,0,1,2,3,5,6].filter(x=>x>=0).map(String))];
    const diger=karistir(adaylar.filter(x=>x!==cevap)).slice(0,2);
    const son=cevap==='NULL'?karistir(adaylar.filter(x=>!diger.includes(x)))[0]:'NULL';
    return karistir([cevap,...diger,son]);
  }
  function sakla(){
    bellek.set(anahtar,kayit);
    try{localStorage.setItem(anahtar,JSON.stringify(kayit))}
    catch(e){al('.m-uyari').hidden=false}
  }
  function yukle(){
    if(bellek.has(anahtar))return bellek.get(anahtar);
    try{
      const k=JSON.parse(localStorage.getItem(anahtar));
      if(Array.isArray(k?.tekrar)&&k.tekrar.every(id=>banka.has(id))&&
        (!k.deneme||(Array.isArray(k.deneme.sorular)&&k.deneme.sorular.length&&
        k.deneme.sorular.every(s=>banka.has(s.id)&&Array.isArray(s.secenekler))&&
        k.deneme.sorular[k.deneme.i])))return k;
    }catch(e){al('.m-uyari').hidden=true}
    return {tekrar:[],deneme:null};
  }
  function gorunum(ad){
    for(const x of ['ayar','oyun','rapor'])al('.m-'+x).hidden=x!==ad;
  }
  function uygun(){
    return [...banka.values()].filter(s=>(!seviye.value||s.seviye===Number(seviye.value))&&(!konu.value||s.konu===konu.value));
  }
  function ilerleme(){
    const tablo=al('.m-dagilim');
    tablo.replaceChildren();
    const dogru=new Set(kayit.dogru),tekrar=new Set(kayit.tekrar);
    al('.m-gecmis summary').textContent='Konu ilerlemem · '+dogru.size+' / '+banka.size+' doğru';
    for(const ad of new Set([...banka.values()].map(x=>x.konu))){
      const sorular=[...banka.values()].filter(x=>x.konu===ad);
      const n=sorular.filter(s=>dogru.has(s.id)).length;
      const kalan=sorular.filter(s=>tekrar.has(s.id)).length;
      const satir=oge('div'),cubuk=oge('progress');
      cubuk.max=sorular.length;cubuk.value=n;
      cubuk.setAttribute('aria-label',ad+' doğru sayısı');
      satir.append(oge('strong',ad),cubuk,oge('span',n+'/'+sorular.length+' doğru · '+kalan+' tekrar'));
      tablo.append(satir);
    }
    const turlar=al('.m-turlar');
    turlar.replaceChildren();
    for(const tur of kayit.gecmis){
      turlar.append(oge('li',tur.tip+' · '+tur.dogru+'/'+tur.adet+' doğru · '+new Date(tur.tarih).toLocaleString('tr-TR')));
    }
    al('.m-son-bes').hidden=!kayit.gecmis.length;
  }
  function ayarla(){
    const n=uygun().length;
    al('.m-havuz').textContent=n?n+' uygun soru · Bu turda '+Math.min(n,Number(adet.value))+' soru':'Bu seçimde soru yok. Konuyu veya seviyeyi değiştir.';
    al('.m-basla').disabled=!n;
    al('.m-tekrar').disabled=!kayit.tekrar.length;
    al('.m-tekrar').textContent='Tekrar çöz ('+Math.min(Number(adet.value),kayit.tekrar.length)+')';
    ilerleme();
    al('.m-bilgi').textContent=secim.selectedOptions[0].textContent+' · '+banka.size+' soru · '+kayit.tekrar.length+' tekrar bekliyor';
  }
  function basla(idler,dk,tip='Tekrar'){
    if(!idler.length)return;
    const sorular=karistir(idler).map(id=>({id,secenekler:secenekler(banka.get(id).cevap),yanit:null}));
    deneme=kayit.deneme={tip,sorular,i:0,bitis:dk?Date.now()+dk*60000:0,bitti:false};
    sakla();oyna();
  }
  function eksikler(){
    return deneme.sorular.filter(s=>s.yanit!==banka.get(s.id).cevap).map(s=>s.id);
  }
  function rapor(){
    gorunum('rapor');
    const liste=deneme.sorular,eksik=eksikler(),dogru=liste.length-eksik.length;
    const bos=liste.filter(s=>s.yanit===null).length;
    al('.m-rapor h3').textContent=(deneme.zaman?'Süre doldu · ':'')+'Puan '+Math.round(100*dogru/liste.length)+'/100';
    al('.m-ozet').textContent=dogru+' doğru · '+(eksik.length-bos)+' yanlış · '+bos+' boş';
    al('.m-duzelt').hidden=!eksik.length;
    const incele=al('.m-incele');
    incele.replaceChildren();
    liste.forEach((s,i)=>{
      const bilgi=banka.get(s.id),d=oge('details'),a=oge('a',bilgi.ders+'. bölüme git');
      const durum=s.yanit===null?'Boş':s.yanit===bilgi.cevap?'Doğru':'Yanlış';
      a.href='#'+onek+'bolum-'+bilgi.ders;
      const kod=oge('div'),kopya=oge('button','Veriyle birlikte kopyala');
      kod.className='kod';kopya.className='kopya';kopya.dataset.metin=mulakatTablo(vt)+bilgi.sql;
      kod.append(oge('pre',bilgi.sql));
      d.append(oge('summary',(i+1)+'. '+bilgi.konu+' · '+durum),kod,kopya,
        oge('p','Cevabın '+(s.yanit??'boş')+' · Doğru cevap '+bilgi.cevap),oge('p',bilgi.neden),a);
      incele.append(d);
    });
    ayarla();
  }
  function ilerlemeBildir(tamamlandi=false){
    document.dispatchEvent(new CustomEvent('atlas-mulakat-ilerleme',{
      detail:{kod:vt,dogru:new Set(kayit.dogru).size,tekrar:kayit.tekrar.length,tamamlandi}
    }));
  }
  function bitir(zaman=false){
    if(!deneme||deneme.bitti)return;
    clearInterval(saat);
    deneme.bitti=true;deneme.zaman=zaman;
    const kalan=new Set(kayit.tekrar);
    for(const s of deneme.sorular)kalan.delete(s.id);
    const eksik=eksikler();
    kayit.tekrar=[...kalan,...eksik];
    const dogru=new Set(kayit.dogru);
    for(const s of deneme.sorular){
      if(s.yanit===banka.get(s.id).cevap)dogru.add(s.id);
      else dogru.delete(s.id);
    }
    kayit.dogru=[...dogru];
    const adet=deneme.sorular.length;
    kayit.gecmis.unshift({adet,dogru:adet-eksik.length,tip:deneme.tip,tarih:Date.now()});
    kayit.gecmis=kayit.gecmis.slice(0,5);
    sakla();rapor();
    ilerlemeBildir(deneme.sorular.some(s=>s.yanit!==null));
    if(panel.open&&!bul('#ana').hidden)al('.m-rapor h3').focus();
  }
  function sayac(){
    if(!deneme||deneme.bitti)return false;
    if(!deneme.bitis){al('[role=timer]').textContent='Süresiz';return true}
    const sn=Math.ceil((deneme.bitis-Date.now())/1000);
    if(sn<=0){bitir(true);return false}
    al('[role=timer]').textContent=Math.floor(sn/60)+':'+String(sn%60).padStart(2,'0');
    return true;
  }
  function soruYaz(){
    const s=deneme.sorular[deneme.i],bilgi=banka.get(s.id),son=deneme.i===deneme.sorular.length-1;
    al('.m-onay').hidden=true;
    al('.m-baslik strong').textContent=(deneme.i+1)+' / '+deneme.sorular.length+' · '+bilgi.konu+' · '+mulakatSeviyeleri[bilgi.seviye];
    al('.m-oyun progress').max=deneme.sorular.length;
    al('.m-oyun progress').value=deneme.i+Number(s.yanit!==null);
    al('.m-oyun pre').textContent=bilgi.sql;
    al('.m-oyun .kopya').dataset.metin=mulakatTablo(vt)+bilgi.sql;
    alan.replaceChildren();
    const kilitli=!deneme.bitis&&s.yanit!==null;
    for(const deger of s.secenekler){
      const b=oge('button',deger);
      b.className='dugme';
      b.disabled=kilitli;
      if(kilitli&&deger===bilgi.cevap)b.classList.add('m-dogru');
      if(kilitli&&deger===s.yanit&&deger!==bilgi.cevap)b.classList.add('m-yanlis');
      b.setAttribute('aria-pressed',String(s.yanit===deger));
      b.onclick=()=>{
        if(!sayac()||deneme.bitti)return;
        s.yanit=deger;sakla();soruYaz();
        if(!deneme.bitis)ileri.focus();
        else alan.querySelector('[aria-pressed=true]').focus();
      };
      alan.append(b);
    }
    aciklama.textContent=kilitli?((s.yanit===bilgi.cevap?'Doğru. ':'Doğru cevap '+bilgi.cevap+'. ')+bilgi.neden):'';
    ileri.textContent=s.yanit===null?(son?'Boş bırak ve bitir':'Boş bırak'):(son?'Sonucu göster':'Sonraki soru');
  }
  function oyna(){
    gorunum('oyun');
    if(!sayac())return;
    clearInterval(saat);
    if(deneme.bitis){
      const aktif=deneme;
      saat=setInterval(()=>{if(aktif===deneme)sayac()},500);
    }
    soruYaz();
    if(panel.open&&!bul('#ana').hidden)al('.m-baslik strong').focus();
  }
  ileri.onclick=()=>{
    if(!sayac()||deneme.bitti)return;
    if(deneme.i===deneme.sorular.length-1)return bitir();
    deneme.i++;sakla();soruYaz();al('.m-baslik strong').focus();
  };
  al('.m-bitir').onclick=()=>{al('.m-onay').hidden=false;al('.m-hayir').focus()};
  al('.m-evet').onclick=()=>bitir(deneme.bitis>0&&Date.now()>=deneme.bitis);
  al('.m-hayir').onclick=()=>{al('.m-onay').hidden=true;al('.m-bitir').focus()};
  al('.m-yeni').onclick=()=>{
    clearInterval(saat);
    kayit.deneme=deneme=null;sakla();gorunum('ayar');ayarla();seviye.focus();
  };
  al('.m-basla').onclick=()=>basla(karistir(uygun()).slice(0,Number(adet.value)).map(s=>s.id),Number(sure.value),Number(sure.value)?'Süreli':'Süresiz');
  al('.m-tekrar').onclick=()=>basla(karistir(kayit.tekrar).slice(0,Number(adet.value)),0);
  al('.m-duzelt').onclick=()=>basla(eksikler(),0);
  for(const e of [seviye,konu,adet])e.onchange=ayarla;
  function secildi(){
    clearInterval(saat);
    banka=new Map(mulakatSorulari(vt).map(x=>[x.id,x]));
    anahtar='sql-atlasi-mulakat-v1-'+vt;
    al('.m-uyari').hidden=true;
    kayit=yukle();
    kayit.dogru=Array.isArray(kayit.dogru)?kayit.dogru.filter(id=>banka.has(id)):[];
    if(!Array.isArray(kayit.gecmis))kayit.gecmis=[];
    deneme=kayit.deneme;
    konu.length=1;
    for(const ad of new Set([...banka.values()].map(x=>x.konu)))konu.add(new Option(ad,ad));
    al('.m-incele').replaceChildren();
    ayarla();
    if(!deneme)gorunum('ayar');
    else if(deneme.bitti)rapor();
    else oyna();
    ilerlemeBildir();
  }
  document.addEventListener('atlas-veritabani',secildi);
  secildi();
}
