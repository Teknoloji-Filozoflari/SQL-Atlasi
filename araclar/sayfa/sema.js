function semaKur(){
  const panel=bul('#tablo-haritasi'),alan=s=>panel.querySelector(s);
  const veriler=JSON.parse(bul('#sema-verisi').textContent);
  const kumeler=alan('.sema-kume'),arama=alan('.sema-ara'),tablolar=alan('.sema-tablolar');
  const odak=alan('.sema-odak'),baglar=alan('.sema-baglar ul'),join=alan('.sema-join');
  const yontem=join.querySelector('select'),ders=alan('.sema-ders');
  const adlar={kargo:'Leylek Kargo',personel:'Martı Belediyesi'};
  const tercihler=new Map();
  let sema,tablo,iliski,ters=false;

  function dugme(metin,islem){
    const b=oge('button',metin);
    b.type='button';
    b.className='dugme';
    b.onclick=islem;
    return b;
  }

  function joinGoster(){
    join.hidden=!iliski;
    if(!iliski)return;
    const {kaynak,hedef,sutunlar,hedefSutunlar,istegeBagli}=iliski;
    const sol=ters?hedef:kaynak,sag=ters?kaynak:hedef;
    const solSutunlar=ters?hedefSutunlar:sutunlar;
    const sagSutunlar=ters?sutunlar:hedefSutunlar;
    const esitlik=solSutunlar.map((ad,i)=>'a.'+ad+' = b.'+sagSutunlar[i]).join('\n AND ');
    // Anahtarları göster ve self join sırasında sonuç sütunlarına ayrı ad ver.
    const secilen=['a','b'].flatMap((takma,i)=>{
      const adlar=sema.tablolar[i?sag:sol].anahtar;
      return adlar.map(ad=>takma+'.'+ad+' AS '+takma+'_'+ad);
    });
    join.querySelector('pre').textContent='SELECT '+secilen.join(',\n       ')+'\nFROM '+sol+' a\n'+
      yontem.value+' '+sag+' b\n  ON '+esitlik+';';
    alan('.sema-join-aciklama').textContent=(istegeBagli?'Yabancı anahtar NULL olabilir. ':'Yabancı anahtar zorunlu. ')+
      (yontem.selectedIndex?'LEFT JOIN, eşleşme olmasa da soldaki '+sol+' satırlarını korur.':'INNER JOIN yalnızca eşleşen satırları getirir.');
  }

  function odagiGoster(){
    odak.hidden=!tablo;
    join.hidden=true;
    iliski=null;
    if(!tablo)return;
    alan('.sema-kart h3').textContent=tablo;
    const tbody=alan('.sema-kart tbody');
    tbody.replaceChildren();
    const {sutunlar,anahtar}=sema.tablolar[tablo];
    const ilgili=sema.iliskiler.filter(b=>b.kaynak===tablo||b.hedef===tablo);
    for(const s of Object.values(sutunlar)){
      const roller=[];
      if(anahtar.includes(s.ad))roller.push('PK');
      if(ilgili.some(b=>b.kaynak===tablo&&b.sutunlar.includes(s.ad)))roller.push('FK');
      const satir=tbody.insertRow(),baslik=oge('th',s.ad);
      baslik.scope='row';
      satir.append(baslik);
      for(const metin of [s.tur,roller.join(' / ')||'—',s.zorunlu?'Hayır':'Evet']){
        satir.insertCell().textContent=metin;
      }
    }
    baglar.replaceChildren();
    if(!ilgili.length)baglar.append(oge('li','Tanımlı yabancı anahtar ilişkisi yok.'));
    for(const bag of ilgili){
      const li=oge('li');
      const uzak=bag.kaynak===tablo?bag.hedef:bag.kaynak;
      const etiket=bag.kaynak+'.'+bag.sutunlar.join(', ')+' → '+bag.hedef+'.'+bag.hedefSutunlar.join(', ');
      const b=dugme(etiket,()=>{
        iliski=bag;ters=false;yontem.selectedIndex=0;
        for(const secim of baglar.querySelectorAll('[aria-pressed]')){
          secim.setAttribute('aria-pressed',String(secim===b));
        }
        joinGoster();
      });
      b.setAttribute('aria-pressed','false');
      li.append(b);
      if(uzak!==tablo){
        const git=dugme(uzak+' tablosunu aç',()=>{
          arama.value='';
          listele(uzak);
          alan('.sema-kart h3').focus();
        });
        git.classList.add('sade');
        li.append(git);
      }
      baglar.append(li);
    }
  }

  function listele(istenen=tablo){
    const terim=sade(arama.value.trim());
    const eslesen=Object.entries(sema.tablolar).filter(([ad,t])=>
      sade([ad,...Object.keys(t.sutunlar)].join(' ')).includes(terim));
    tablo=eslesen.some(([ad])=>ad===istenen)?istenen:eslesen[0]?.[0];
    tablolar.replaceChildren();
    for(const [ad] of eslesen){
      const b=dugme(ad,()=>{
        listele(ad);
        tablolar.querySelector('[aria-pressed=true]').focus();
      });
      b.setAttribute('aria-pressed',String(ad===tablo));
      tablolar.append(b);
    }
    alan('.sema-sayac').textContent=eslesen.length?
      eslesen.length+' / '+Object.keys(sema.tablolar).length+' tablo · '+sema.iliskiler.length+' ilişki':
      'Eşleşen tablo veya sütun bulunamadı.';
    odagiGoster();
  }

  function kumeSec(){
    tercihler.set(vt,kumeler.value);
    sema=veriler[vt][kumeler.value];
    arama.value='';
    const personel=kumeler.value==='personel';
    ders.href='#'+onek+'bolum-'+(personel?'71':'10');
    ders.textContent=personel?'Personel tabloları dersine git':'INNER JOIN dersine git';
    listele(personel?'ik_personel':'gonderi');
  }

  function veritabaniSec(){
    kumeler.replaceChildren(...Object.keys(veriler[vt]).map(k=>new Option(adlar[k],k)));
    kumeler.value=tercihler.get(vt)??'kargo';
    kumeSec();
  }
  arama.oninput=()=>listele();
  kumeler.onchange=kumeSec;
  yontem.onchange=joinGoster;
  alan('.sema-yon').onclick=()=>{ters=!ters;joinGoster()};
  document.addEventListener('atlas-veritabani',veritabaniSec);
  veritabaniSec();
}
