/* Biçimlendirici yalnız boşlukları, satır sonlarını ve anahtar sözcüklerin harf boyunu değiştirmeli.
   Kütüphanenin böldüğü yazımlar önce geçici adlarla değiştirilir, sonuçta geri konur.
   Son adımda kaynak ile sonucun parçaları karşılaştırılır. Fark varsa sonuç gösterilmez. */
function sqlParcalari(sql,vt){
  const ters=c=>({'[':']','{':'}','(':')','<':'>'})[c]||c;
  const metin=vt==='mysql'?/'(?:[^'\\]|\\[^]|'')*'/y:/'(?:[^']|'')*'/y;
  const kurallar=[
    ['yorum',vt==='mysql'?/--(?=\s|$)[^\n]*|#[^\n]*|\/\*[^]*?\*\//y:/--[^\n]*|\/\*[^]*?\*\//y],
    ...(vt==='postgresql'?[['metin',/(\$(?:[\p{L}_][\p{L}\p{N}_]*)?\$)[^]*?\1/uy],['metin',/e'(?:[^'\\]|\\[^]|'')*'/iy]]:[]),
    ['metin',new RegExp('(?:[nbx]|u&)?'+metin.source,'iy')],
    ['ad',vt==='mysql'?/`(?:[^`]|``)*`|"(?:[^"\\]|\\[^]|"")*"/y:/"(?:[^"]|"")*"/y],
    ...(vt==='sqlserver'?[['ad',/\[(?:[^\]]|\]\])*\]/y]]:[]),
    ['sayi',/(?:\d+(?:\.(?!\.)\d*)?|\.\d+)(?:e[+-]?\d+)?[\p{L}\p{N}_]*/iuy],
    ['sozcuk',vt==='oracle'||vt==='sqlserver'?/(?:@@?|##?|\$|:(?!:))?[\p{L}_][\p{L}\p{M}\p{N}_$#]*|:\d+/uy:
      /(?:@@?|:(?!:))?[\p{L}_][\p{L}\p{M}\p{N}_$]*|[$:]\d+/uy],
    ['isaret',/\.\.|:=|::/y],
    // PostgreSQL işaret dizisini bütün okur, sondaki + ve - ancak özel bir işaret varsa diziye girer.
    ['isaret',vt==='postgresql'?/[-+*\/<>=~!@#%^&|`?]*[~!@#%^&|`?][-+*\/<>=~!@#%^&|`?]*|[-+*\/<>=]*[*\/<>=]|[-+]/y:
      /<=>|<->|<#>|->>|<=|>=|<>|!=|!<|!>|\^=|=>|\|\||\*\*|<<|>>|&&|->|[-+*\/%&|^]=|\/\//y]
  ];
  const liste=[];
  let i=0;
  while(i<sql.length){
    if(/\s/.test(sql[i])){i++;continue}
    let tur='isaret',son=i+1;
    const q=vt==='oracle'&&/n?q'\S/iy;
    if(q&&(q.lastIndex=i,q.test(sql))){
      const bit=sql.indexOf(ters(sql[q.lastIndex-1])+"'",q.lastIndex);
      if(bit>=0){tur='q';son=bit+2}
    }
    if(tur!=='q')for(const [ad,kural] of kurallar){
      kural.lastIndex=i;
      if(kural.test(sql)){tur=ad;son=kural.lastIndex;break}
    }
    liste.push({tur,m:sql.slice(i,son),i});
    i=son;
  }
  return liste;
}

function sqlAyniMi(kaynak,sonuc,vt){
  const oz=sql=>JSON.stringify([
    sqlParcalari(sql,vt).map(p=>p.tur==='yorum'?p.m.replace(/\s+/g,' ').trim():
      p.tur==='sozcuk'||p.tur==='sayi'?p.m.replace(/[a-z]/g,c=>c.toUpperCase()):p.m),
    // Tek başına duran GO ve / satırları komutları ayırır.
    (sql.match(/^[ \t]*(?:GO|\/)[ \t]*\r?$/gim)||[]).length
  ]);
  return oz(kaynak)===oz(sonuc);
}

function sqlBicimle(sql,vt,secenek){
  const lehce={oracle:'plsql',postgresql:'postgresql',sqlserver:'transactsql',mysql:'mysql'}[vt];
  let onad='zq';
  while(sql.toLowerCase().includes(onad))onad+='q';

  function bolum(parca,bas){
    const saklanan=[],konumlar=[];
    let gecici='',son=0;
    for(const p of sqlParcalari(parca,vt)){
      gecici+=parca.slice(son,p.i);
      konumlar.push([gecici.length,p.i]);
      const isaret=/^(?:\.\.|<=>|<->|<#>)$/.test(p.m)&&vt==='oracle';
      const turkce=p.tur==='sozcuk'&&/[^\x00-\x7f]/.test(p.m);
      const boyut=vt==='oracle'&&p.tur==='sayi'&&/^\d+[KMGTPE]$/i.test(p.m);
      if(p.tur==='q'||isaret||turkce||boyut){
        const on=turkce?p.m.match(/^[@#$:]*/)[0]:'';
        const m=p.m.slice(on.length);
        const ad=(onad+saklanan.length+'_').padEnd(m.length,'_');
        saklanan.push(m);
        gecici+=isaret?' '+ad+' ':on+ad;
      }else gecici+=p.m;
      son=p.i+p.m.length;
    }
    gecici+=parca.slice(son);
    try{
      return window.sqlFormatter.format(gecici,{language:lehce,...secenek})
        .replace(new RegExp(onad+'(\\d+)_+','g'),(_,n)=>saklanan[n]);
    }catch(e){
      // Hatanın yerini geçici adlı metinden kaynağa çevir.
      const k=e.message.match(/line (\d+)\s+column (\d+)/i);
      if(!k)throw e;
      const yer=gecici.split('\n').slice(0,k[1]-1).join('\n').length+(k[1]>1)+Number(k[2])-1;
      const [g,p]=konumlar.filter(x=>x[0]<=yer).pop()||[0,0];
      const once=sql.slice(0,bas+p+(saklanan.length?0:yer-g)).split('\n');
      throw Object.assign(new Error('desteklenmiyor'),{satir:once.length,sutun:once.at(-1).length+1});
    }
  }

  /* DELIMITER, SQL*Plus'ın SET komutları ve tek başına duran / satırı veritabanına değil istemciye yazılır.
     Kendi satırlarında kalmaları gerekir. Aralarındaki SQL tek tek biçimlendirilir. */
  const cikti=[],parcalar=sqlParcalari(sql,vt);
  let ayrac=';',bas=0;
  const ekle=(bit,ek)=>{
    const parca=sql.slice(bas,bit);
    if(parca.trim())cikti.push(bolum(parca,bas).trimEnd());
    if(ek)cikti.push((cikti.pop()??'')+'\n'+ek);
  };
  for(const p of parcalar){
    if(p.i<bas||p.tur==='metin'||p.tur==='yorum')continue;
    const satirBasi=!sql.slice(sql.lastIndexOf('\n',p.i-1)+1,p.i).trim();
    const satir=sql.slice(p.i).match(/^[^\r\n]*/)[0].trimEnd();
    const yeni=vt==='mysql'&&satirBasi&&satir.match(/^delimiter[ \t]+(\S+)/i);
    if(yeni){
      ekle(p.i);
      ayrac=yeni[1];
      cikti.push((secenek.keywordCase==='lower'?'delimiter ':secenek.keywordCase==='upper'?'DELIMITER ':p.m+' ')+ayrac);
      bas=p.i+satir.length;
    }else if(vt==='oracle'&&satirBasi&&satir==='/'){
      ekle(p.i,'/');
      bas=p.i+1;
    }else if(vt==='oracle'&&satirBasi&&/^set[ \t]+(?:serveroutput|timing|autotrace|linesize|pagesize|feedback|long|define|echo|heading|verify)\b/i.test(satir)){
      ekle(p.i);
      cikti.push(satir);
      bas=p.i+satir.length;
    }else if(ayrac!==';'&&sql.startsWith(ayrac,p.i)){
      ekle(p.i,ayrac);
      bas=p.i+ayrac.length;
    }
  }
  ekle(sql.length);
  const sonuc=cikti.join('\n\n').trim();
  if(!sqlAyniMi(sql,sonuc,vt))throw new Error('degisti');
  return sonuc;
}

function bicimlendiriciKur(){
  const panel=bul('#sql-bicimlendirici'),form=panel.querySelector('form');
  const {lehce,girinti,yazim,kaynak,sonuc}=form.elements;
  const durum=panel.querySelector('.bicim-durum'),kopya=form.querySelector('.kopya');
  const temel='select gonderi_id, durum from gonderi where ucret >= 100 order by gonderi_id';
  const ornekler={
    oracle:temel+' fetch first 5 rows only;',
    postgresql:temel+' limit 5;',
    sqlserver:temel.replace('select ','select top (5) ')+';',
    mysql:temel+' limit 5;'
  };

  function sonucYaz(sql,mesaj){
    sonuc.value=sql;
    kopya.disabled=!sql;
    kopya.dataset.metin=sql;
    durum.textContent=mesaj;
  }

  function bicimlendir(){
    if(!kaynak.value.trim())return sonucYaz('','Biçimlendirmek için bir SQL sorgusu gir.');
    if(kaynak.value.length>kaynak.maxLength)return sonucYaz('','En fazla 50.000 karakter biçimlendirilebilir.');
    try{
      const sql=sqlBicimle(kaynak.value,lehce.value,{
        keywordCase:yazim.value,
        tabWidth:girinti.value==='tab'?2:Number(girinti.value),
        useTabs:girinti.value==='tab'
      });
      sonucYaz(sql,'Biçimlendirme tamamlandı. Kaynak metin olduğu gibi duruyor.');
    }catch(e){
      sonucYaz('',(e.satir?e.satir+'. satır, '+e.sutun+'. sütundan sonrası biçimlendirilemedi. ':'Sorgu biçimlendirilemedi. ')+
        'Biçimlendirici her yazımı desteklemez, sorgun doğru olabilir. Lehçeyi ve o satırı kontrol et.');
    }
  }

  function guncelle(){
    lehce.value=vt;
    sonucYaz('','');
  }

  for(const o of secim.options)lehce.add(new Option(o.textContent,o.value));
  form.onsubmit=e=>{e.preventDefault();bicimlendir()};
  form.querySelector('.bicim-ornek').onclick=()=>{
    if(kaynak.value.trim()){
      durum.textContent='Örnek yüklemek için önce kaynak alanını boşalt.';
      return;
    }
    kaynak.value=ornekler[lehce.value];
    bicimlendir();
  };
  kaynak.oninput=()=>sonucYaz('','');
  for(const e of [lehce,girinti,yazim])e.onchange=()=>sonucYaz('','');
  kaynak.addEventListener('keydown',e=>{
    if((e.ctrlKey||e.metaKey)&&e.key==='Enter'){
      e.preventDefault();
      bicimlendir();
    }
  });
  document.addEventListener('atlas-veritabani',guncelle);
  guncelle();
}
