function bicimlendiriciKur(){
  const panel=bul('#sql-bicimlendirici'),form=panel.querySelector('form');
  const {lehce,girinti,yazim,kaynak,sonuc}=form.elements;
  const durum=panel.querySelector('.bicim-durum'),kopya=form.querySelector('.kopya');
  const lehceler={oracle:'plsql',postgresql:'postgresql',sqlserver:'transactsql',mysql:'mysql'};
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
      const sql=window.sqlFormatter.format(kaynak.value,{
        language:lehceler[lehce.value],
        keywordCase:yazim.value,
        tabWidth:girinti.value==='tab'?2:Number(girinti.value),
        useTabs:girinti.value==='tab'
      });
      sonucYaz(sql,'Biçimlendirme tamamlandı. Kaynak metin olduğu gibi duruyor.');
    }catch(e){
      const konum=e.message.match(/line (\d+)\s+column (\d+)/i);
      sonucYaz('',konum?'Sorgu '+konum[1]+'. satır, '+konum[2]+'. sütunda biçimlendirilemedi. Lehçeyi ve sözdizimini kontrol et.':
        'Sorgu biçimlendirilemedi. Lehçeyi ve sözdizimini kontrol et.');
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
