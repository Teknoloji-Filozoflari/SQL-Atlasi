const adimMusterileri=[[1,'Ada'],[2,'Ece'],[3,'Can'],[4,'Deniz']];
const adimGonderileri=[[101,1,'TESLIM'],[102,1,'TESLIM'],[103,1,'YOLDA'],[104,2,'TESLIM'],[105,4,'YOLDA']];

function sorguAdimlari(veritabani,filtre,sayim,esik){
  const kosul="g.durum = 'TESLIM'";
  const kolon=sayim==='satir'?'*':'g.id';
  const on='ON g.musteri_id = m.id'+(filtre==='on'?' AND '+kosul:'');
  const tik=(ad,m,parca,baslik,satirlar)=>({ad,m,parca,baslik,satirlar});

  const eslesmeler=adimMusterileri.flatMap(([id,ad])=>{
    const liste=adimGonderileri.filter(g=>g[1]===id&&(filtre!=='on'||g[2]==='TESLIM'));
    if(!liste.length)return [[id,ad,null,null]];
    return liste.map(g=>[id,ad,g[0],g[2]]);
  });
  const suzulen=eslesmeler.filter(s=>filtre!=='where'||s[3]==='TESLIM');
  const gruplar=new Map();
  for(const [id,ad,gonderi] of suzulen){
    if(!gruplar.has(id))gruplar.set(id,{ad,adet:0,satir:0});
    const grup=gruplar.get(id);
    grup.satir++;
    if(sayim==='satir'||gonderi!==null)grup.adet++;
  }
  const toplu=[...gruplar].map(([id,g])=>[id,g.ad,g.satir,g.adet]);
  const kalan=toplu.filter(s=>s[3]>=esik);
  const secilen=kalan.map(([id,ad,,adet])=>[id,ad,adet]);
  const sirali=secilen.slice().sort((a,b)=>b[2]-a[2]||a[0]-b[0]);
  const birlesikBaslik=['Müşteri no','Müşteri','Gönderi no','Durum'];
  const grupBaslik=['Müşteri no','Müşteri','Gruptaki satır','Adet'];
  const sonucBaslik=['Müşteri no','Müşteri','Adet'];

  const tsql=veritabani==='sqlserver';
  const son=tsql?'TOP (3)':veritabani==='oracle'?'FETCH FIRST 3 ROWS ONLY':'LIMIT 3';
  const sec='SELECT '+(tsql?son+' ':'')+'m.id, m.ad, COUNT('+kolon+') AS adet';
  const sorgu=[
    sec,'FROM musteri_ornek m','LEFT JOIN gonderi_ornek g '+on,
    filtre==='where'?'WHERE '+kosul:'',
    'GROUP BY m.id, m.ad','HAVING COUNT('+kolon+') >= '+esik,
    'ORDER BY adet DESC, m.id'+(tsql?';':''),
    tsql?'':son+';'
  ].filter(Boolean).join('\n');
  return {sorgu,adimlar:[
    tik('FROM','Müşteri tablosu satırlarıyla başla. Gönderiler sonraki adımda eşleşecek.',
      'FROM musteri_ornek m',['Müşteri no','Müşteri'],adimMusterileri),
    tik('JOIN','Sol taraftaki her müşteri korunur. Eşleşme yoksa gönderi sütunları NULL olur.',
      'LEFT JOIN gonderi_ornek g '+on,birlesikBaslik,eslesmeler),
    tik('WHERE',filtre==='on'?'Durum filtresi JOIN koşulunda uygulandı. Bu aşamada ek filtre yok.':
      'Yalnızca TESLIM olan satırlar kalır. Gönderi durumu NULL gelen müşteriler de elenir.',
      filtre==='on'?'—':'WHERE '+kosul,birlesikBaslik,suzulen),
    tik('GROUP BY','Aynı müşterinin satırları tek grupta toplanır. '+
      (sayim==='satir'?'COUNT(*) boş eşleşme satırını da sayar.':'COUNT(g.id), gönderi kimliği NULL olan satırı saymaz.'),
      'GROUP BY m.id, m.ad',grupBaslik,toplu),
    tik('HAVING','Sayım eşik değerini karşılamayan müşteri grupları elenir.',
      'HAVING COUNT('+kolon+') >= '+esik,grupBaslik,kalan),
    tik('SELECT','Çıktıya girecek sütunlar seçilir. Adet, sayımın takma adıdır.',
      sec.replace('TOP (3) ',''),sonucBaslik,secilen),
    tik('ORDER BY','Adet azalan sırada gelir. Eşitlikte müşteri numarası küçük olan öne çıkar.',
      'ORDER BY adet DESC, m.id',sonucBaslik,sirali),
    tik(son,'Sıralanan sonuçtaki ilk üç satır alınır.',son,sonucBaslik,sirali.slice(0,3))
  ]};
}

function adimOrnekVerisi(vt){
  const tablo=(ad,sutunlar,veri)=>ad+' ('+sutunlar+') AS (\n'+veri.map(s=>
    '  SELECT '+s.map(x=>typeof x==='string'?"'"+x+"'":x).join(', ')+(vt==='oracle'?' FROM dual':'')
  ).join('\n  UNION ALL\n')+'\n)';
  return 'WITH '+tablo('musteri_ornek','id, ad',adimMusterileri)+',\n'+
    tablo('gonderi_ornek','id, musteri_id, durum',adimGonderileri)+'\n';
}

function sorguAdimlariKur(){
  const panel=bul('#sorgu-adimlari'),alan=s=>panel.querySelector(s);
  const filtre=alan('[name=filtre]'),sayim=alan('[name=sayim]'),esik=alan('[name=esik]');
  const gecis=alan('.adim-sec'),geri=alan('.adim-geri'),ileri=alan('.adim-ileri');
  let model,indis=0;
  for(const [ad,sutunlar,kayitlar] of [
    ['musteri_ornek',['id','ad'],adimMusterileri],
    ['gonderi_ornek',['id','musteri_id','durum'],adimGonderileri]
  ]){
    const kutu=oge('div'),tablo=oge('table');
    kutu.className='kaydir';tablo.className='veri';
    tablo.createCaption().textContent=ad;
    const baslik=tablo.createTHead().insertRow();
    for(const sutun of sutunlar){
      const th=oge('th',sutun);
      th.scope='col';baslik.append(th);
    }
    const govde=tablo.createTBody();
    for(const s of kayitlar)satir(govde,s,false);
    kutu.append(tablo);alan('.adim-veri').append(kutu);
  }
  function sec(i){
    indis=i;
    const adim=model.adimlar[i];
    const baslik=alan('.adim-baslik');
    baslik.textContent=adim.ad;
    alan('.adim-sira').textContent=(i+1)+' / '+model.adimlar.length;
    alan('.adim-aciklama').textContent=adim.m;
    alan('.adim-parca').textContent=adim.parca;
    const tablo=alan('.adim-sonuc'),ust=oge('tr');
    for(const ad of adim.baslik){
      const th=oge('th',ad);
      th.scope='col';ust.append(th);
    }
    tablo.querySelector('caption').textContent=adim.satirlar.length+' satır';
    tablo.querySelector('thead').replaceChildren(ust);
    const tbody=tablo.querySelector('tbody');
    tbody.replaceChildren();
    for(const s of adim.satirlar)satir(tbody,s.map(x=>x??'NULL'),false);
    for(const [j,b] of [...gecis.children].entries()){
      if(j===i)b.setAttribute('aria-current','step');
      else b.removeAttribute('aria-current');
    }
    geri.disabled=i===0;
    ileri.disabled=i===model.adimlar.length-1;
  }
  function yenile(){
    model=sorguAdimlari(vt,filtre.value,sayim.value,Number(esik.value));
    alan('.adim-sql pre').textContent=model.sorgu;
    alan('.adim-sql .kopya').dataset.metin=adimOrnekVerisi(vt)+model.sorgu;
    gecis.replaceChildren(...model.adimlar.map((a,i)=>{
      const b=oge('button',a.ad);
      b.type='button';b.className='dugme';
      b.onclick=()=>sec(i);
      return b;
    }));
    sec(indis);
  }
  function yonlendir(i,dugme){
    sec(i);
    if(dugme.disabled)gecis.children[i].focus();
  }
  geri.onclick=()=>yonlendir(indis-1,geri);
  ileri.onclick=()=>yonlendir(indis+1,ileri);
  filtre.onchange=sayim.onchange=esik.onchange=yenile;
  document.addEventListener('atlas-veritabani',yenile);
  yenile();
}
