function canliOracleAnahtari(){
  return document.querySelector('meta[name="atlas-oracle"]').content;
}

// Taslaklar cevabı bir view olarak kurar, canlı alan yalnızca sorgu çalıştırır. View'ın içindeki sorguyu döndürür.
// Yordam, tablo veya veri değiştiren taslaklarda sorgu yoktur, sonuç boş kalır.
function canliOracleSorgusu(metin){
  const yorum=/^(?:\s|--[^\n]*(?:\n|$)|\/\*[^]*?\*\/)*/;
  const bas=yorum.exec(metin)[0];
  let sorgu=metin.slice(bas.length).replace(/^create\s+(?:or\s+replace\s+)?(?:(?:no\s+)?force\s+)?(?:(?:non)?editionable\s+)?view\s+[^\s(]+\s*(?:\([^)]*\)\s*)?as\b\s*/i,'');
  if(!/^(?:select|with)\b/i.test(sorgu.slice(yorum.exec(sorgu)[0].length)))return '';
  sorgu=sorgu.trimEnd().replace(/\n[ \t]*\/$/,'').trimEnd();
  return bas+sorgu.replace(/\s+with\s+(?:read\s+only|check\s+option)(?:\s+constraint\s+[\w$#]+)?\s*(;?)$/i,'$1');
}

function canliOracleAktar(metin){
  const kutu=bul('#canli-oracle-sql');
  kutu.value=canliOracleSorgusu(metin);
  kutu.dispatchEvent(new Event('input'));
  if(location.hash==='#canli-oracle')kutu.focus();
  else location.hash='canli-oracle';
}

function canliOracleKur(){
  const panel=bul('#canli-oracle'),form=panel.querySelector('form'),kutu=form.elements.sql;
  const durum=panel.querySelector('.canli-durum'),sonuc=panel.querySelector('.canli-sonuc');
  const dugme=form.querySelector('button'),anahtar=canliOracleAnahtari();
  if(!anahtar)return;
  panel.querySelector('.canli-kurulum').hidden=true;
  form.hidden=false;
  const tablo=sonuc.querySelector('table');
  let istekNo=0,bekliyor=false;
  function temizle(){
    durum.textContent='';
    sonuc.hidden=true;
  }
  function yaz(veri){
    const baslik=oge('tr');
    for(const ad of veri.sutunlar){
      const th=oge('th',ad);th.scope='col';baslik.append(th);
    }
    tablo.tHead.replaceChildren(baslik);
    const govde=tablo.tBodies[0];
    govde.replaceChildren();
    for(const satir of veri.satirlar){
      const tr=govde.insertRow();
      for(const deger of satir){
        const td=tr.insertCell();
        td.textContent=deger===null?'NULL':String(deger);
        td.classList.toggle('canli-null',deger===null);
      }
    }
    durum.textContent=veri.sinirlandi?'İlk '+veri.satirlar.length+' satır gösteriliyor.':
      veri.satirlar.length+' satır döndü.';
    sonuc.hidden=false;
  }
  kutu.oninput=()=>{istekNo++;temizle()};
  form.onsubmit=async e=>{
    e.preventDefault();
    if(bekliyor)return;
    temizle();
    if(!kutu.value.trim()){durum.textContent='Bir SELECT sorgusu gir.';return}
    bekliyor=dugme.disabled=true;
    const no=++istekNo;
    durum.textContent='Oracle sorguyu çalıştırıyor…';
    const iptal=new AbortController();
    const saat=setTimeout(()=>iptal.abort(),15000);
    try{
      const yanit=await fetch('/api/oracle/sorgu',{
        method:'POST',
        headers:{'Content-Type':'application/json','X-Atlas-Oracle':anahtar},
        body:JSON.stringify({sql:kutu.value}),
        signal:iptal.signal
      });
      const veri=await yanit.json();
      if(no!==istekNo)return;
      if(!yanit.ok)durum.textContent=veri.hata||'Oracle sorgusu çalıştırılamadı.';
      else yaz(veri);
    }catch(e){
      if(no===istekNo)durum.textContent=e.name==='AbortError'?
        'Yanıt zaman aşımına uğradı. Sorguyu daraltıp yeniden dene.':'Yerel Oracle servisine ulaşılamadı.';
    }finally{
      clearTimeout(saat);
      bekliyor=dugme.disabled=false;
    }
  };
}
