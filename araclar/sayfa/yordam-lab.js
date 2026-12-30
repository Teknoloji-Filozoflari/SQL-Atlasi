const yordamDilleri={
  oracle:'Oracle PL/SQL',postgresql:'PostgreSQL PL/pgSQL',sqlserver:'SQL Server T-SQL',mysql:'MySQL yordamı'
};

function yordamOrnegi(vt,ornek,girdi){
  const pg=vt==='postgresql',ms=vt==='sqlserver',my=vt==='mysql';
  const ad=my?'atlas_lab_'+ornek:'';
  const bildirim=(isim,deger)=>{
    if(ms)return 'DECLARE @'+isim+' int = '+deger+';';
    if(my)return '  DECLARE '+isim+' INT DEFAULT '+deger+';';
    return '  '+isim+' INTEGER := '+deger+';';
  };
  const degisken=isim=>ms?'@'+isim:isim;
  const yaz=isim=>ms||my?'SELECT '+degisken(isim)+' AS sonuc;':
    pg?"RAISE NOTICE 'Sonuç %', "+isim+';':'DBMS_OUTPUT.PUT_LINE('+isim+');';
  const ata=(isim,deger)=>ms||my?'SET '+degisken(isim)+' = '+deger+';':isim+' := '+deger+';';
  const kod=[];
  let adimlar,ders,sonuc;
  if(ornek==='ucret'){
    const indirim=girdi>=100;
    sonuc=indirim?girdi-10:girdi;
    ders=32;
    adimlar=[
      ['Başlangıç','Sipariş tutarı '+girdi+', sonuç başlangıçta aynı tutar.'],
      ['Koşul','Tutar ≥ 100 karşılaştırması '+(indirim?'doğru':'yanlış')+'.'],
      ['Atama',indirim?'Sonuçtan 10 çıkarılır.':'İndirim ataması atlanır.'],
      ['Çıktı',String(sonuc)]
    ];
    kod.push(bildirim('tutar',girdi),bildirim('sonuc',girdi));
    const kosul=degisken('tutar')+' >= 100',islem=ata('sonuc',degisken('tutar')+' - 10');
    kod.push(ms?'IF '+kosul+'\n  '+islem:'  IF '+kosul+' THEN\n    '+islem+'\n  END IF;');
  }else if(ornek==='toplam'){
    sonuc=girdi*(girdi+1)/2;
    ders=32;
    adimlar=[['Başlangıç','Sayaç 1, toplam 0.']];
    let toplam=0;
    for(let i=1;i<=girdi;i++){
      adimlar.push(['Tur '+i,toplam+' + '+i+' = '+(toplam+i)]);
      toplam+=i;
    }
    adimlar.push(['Çıktı',String(sonuc)]);
    kod.push(bildirim('sinir',girdi),bildirim('sayac',1),bildirim('sonuc',0));
    const kosul=degisken('sayac')+' <= '+degisken('sinir');
    const ekle=ata('sonuc',degisken('sonuc')+' + '+degisken('sayac'));
    const artir=ata('sayac',degisken('sayac')+' + 1');
    kod.push(ms?'WHILE '+kosul+'\nBEGIN\n  '+ekle+'\n  '+artir+'\nEND;':
      '  WHILE '+kosul+(my?' DO':' LOOP')+'\n    '+ekle+'\n    '+artir+'\n  END '+(my?'WHILE':'LOOP')+';');
  }else{
    const kabul=girdi<=5;
    sonuc=kabul?5-girdi:-1;ders=35;
    adimlar=[
      ['Başlangıç','Stok 5, istenen adet '+girdi+'.'],
      ['Kontrol',kabul?'Stok isteği karşılıyor.':'İstek stoku aşıyor. Beklenen hata tetiklenir.'],
      [kabul?'Atama':'Hata yakalama',kabul?'İstenen miktar stoktan çıkarılır.':'Hata işleyicisi sonuç değerini -1 yapar.'],
      ['Çıktı',String(sonuc)]
    ];
    const kosul=degisken('istenen')+' > 5';
    kod.push(bildirim('istenen',girdi),bildirim('sonuc',5));
    if(ms)kod.push('BEGIN TRY\n  IF '+kosul+"\n  BEGIN\n    THROW 50001, 'Yetersiz stok', 1;\n  END;\n  "+
      ata('sonuc','5 - @istenen')+'\nEND TRY\nBEGIN CATCH\n  IF ERROR_NUMBER() <> 50001\n  BEGIN\n    THROW;\n  END;\n  '+ata('sonuc','-1')+'\nEND CATCH;');
    else if(my)kod.push("  DECLARE CONTINUE HANDLER FOR SQLSTATE '45000'\n    SET sonuc = -1;\n  IF "+kosul+" THEN\n    SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Yetersiz stok';\n  ELSE\n    "+ata('sonuc','5 - istenen')+'\n  END IF;');
    else if(pg)kod.push("  BEGIN\n    IF "+kosul+" THEN\n      RAISE SQLSTATE 'P1001';\n    END IF;\n    "+ata('sonuc','5 - istenen')+"\n  EXCEPTION WHEN SQLSTATE 'P1001' THEN\n    "+ata('sonuc','-1')+'\n  END;');
    else{
      kod.push('  yetersiz EXCEPTION;');
      kod.push('  BEGIN\n    IF '+kosul+' THEN\n      RAISE yetersiz;\n    END IF;\n    '+ata('sonuc','5 - istenen')+'\n  EXCEPTION WHEN yetersiz THEN\n    '+ata('sonuc','-1')+'\n  END;');
    }
  }
  const govde=kod.pop();
  const tanim=kod.join('\n');
  let sql;
  if(ms)sql=tanim+'\n\n'+govde+'\n'+yaz('sonuc');
  else if(my)sql='DELIMITER //\nCREATE PROCEDURE '+ad+'()\nBEGIN\n'+tanim+'\n'+govde+'\n  '+yaz('sonuc')+
    '\nEND//\nDELIMITER ;\nCALL '+ad+'();\nDROP PROCEDURE '+ad+';';
  else sql=(pg?'DO $atlas$\n':'')+'DECLARE\n'+tanim+'\nBEGIN\n'+govde+'\n  '+yaz('sonuc')+'\nEND;\n'+(pg?'$atlas$;':'/');
  return {sql,adimlar,ders};
}

function yordamLabKur(){
  const panel=bul('#yordam-lab'),alan=s=>panel.querySelector(s);
  const ornek=alan('[name=ornek]'),girdi=alan('[name=girdi]');
  const geri=alan('.yordam-geri'),ileri=alan('.yordam-ileri');
  let model,adim;
  function goster(){
    const [baslik,aciklama]=model.adimlar[adim];
    alan('.yordam-adim').textContent=(adim+1)+' / '+model.adimlar.length+' · '+baslik;
    alan('.yordam-aciklama').textContent=aciklama;
    geri.disabled=adim===0;
    ileri.disabled=adim===model.adimlar.length-1;
  }
  function yenile(){
    model=yordamOrnegi(vt,ornek.value,Number(girdi.value));
    adim=0;
    alan('.yordam-dil').textContent=yordamDilleri[vt];
    alan('.yordam-kod pre').textContent=model.sql;
    alan('.yordam-kod .kopya').dataset.metin=model.sql;
    const ders=alan('.yordam-ders');
    ders.href=vt==='oracle'?'#bolum-'+model.ders:'#'+onek+'bolum-8';
    ders.textContent=vt==='oracle'?'İlgili PL/SQL dersine git':'CASE dersine git';
    alan('.yordam-istemci').textContent={
      oracle:'DBMS Output’u aç ve bloğu çalıştır. SQL*Plus’ta önce SET SERVEROUTPUT ON komutunu kullan.',
      postgresql:'DO bloğunu çalıştır. RAISE NOTICE çıktısı istemcinin mesaj alanında görünür.',
      sqlserver:'Betiği tek komut grubu olarak çalıştır. SELECT çıktısı sonuç tablosunda görünür.',
      mysql:'DELIMITER komutlarını destekleyen mysql istemcisiyle yeni bir eğitim şemasında çalıştır. Betik örnek yordamı oluşturur, çağırır ve siler.'
    }[vt];
    goster();
  }
  function girdileriYukle(){
    const degerler={ucret:[80,100,120],toplam:[1,3,5],stok:[2,5,8]}[ornek.value];
    girdi.replaceChildren(...degerler.map(n=>new Option(n,n)));
    yenile();
  }
  function ilerlet(yon,tus){
    adim+=yon;goster();
    if(tus.disabled)(yon>0?geri:ileri).focus();
  }
  geri.onclick=()=>ilerlet(-1,geri);
  ileri.onclick=()=>ilerlet(1,ileri);
  ornek.onchange=girdileriYukle;
  girdi.onchange=yenile;
  document.addEventListener('atlas-veritabani',yenile);
  girdileriYukle();
}
