function islemLehcesi(vt){
  const tablo={oracle:'ora_ptt_atlas_islem',postgresql:'atlas_islem',mysql:'atlas_islem',sqlserver:'#atlas_islem'}[vt];
  const olustur={
    oracle:'CREATE PRIVATE TEMPORARY TABLE',postgresql:'CREATE TEMP TABLE',
    mysql:'CREATE TEMPORARY TABLE',sqlserver:'CREATE TABLE'
  }[vt];
  const son={oracle:' ON COMMIT PRESERVE DEFINITION',postgresql:'',mysql:' ENGINE=InnoDB',sqlserver:''}[vt];
  const komutlar={
    oracle:['SET TRANSACTION READ WRITE;','SAVEPOINT aktarim;','ROLLBACK TO aktarim;'],
    postgresql:['BEGIN;','SAVEPOINT aktarim;','ROLLBACK TO SAVEPOINT aktarim;'],
    mysql:['START TRANSACTION;','SAVEPOINT aktarim;','ROLLBACK TO SAVEPOINT aktarim;'],
    sqlserver:['BEGIN TRANSACTION;','SAVE TRANSACTION aktarim;','ROLLBACK TRANSACTION aktarim;']
  }[vt];
  const [basla,kaydet,don]=komutlar;
  const kurulum=[
    olustur+' '+tablo+' (depo_id INTEGER, stok INTEGER)'+son+';',
    'INSERT INTO '+tablo+' (depo_id, stok) VALUES (1, 40);',
    'INSERT INTO '+tablo+' (depo_id, stok) VALUES (2, 20);'
  ];
  if(vt==='oracle')kurulum.push('COMMIT;');
  return {
    kurulum:kurulum.join('\n'),
    oku:'SELECT depo_id, stok FROM '+tablo+' ORDER BY depo_id;',
    komut:{
      basla,kaydet,don,
      cikar:'UPDATE '+tablo+' SET stok = stok - 10 WHERE depo_id = 1 AND stok >= 10;',
      ekle:'UPDATE '+tablo+' SET stok = stok + 10 WHERE depo_id = 2;',
      onay:'COMMIT;',geri:'ROLLBACK;'
    }
  };
}

function islemLabKur(){
  const panel=bul('#islem-lab'),alan=s=>panel.querySelector(s);
  const tuslar=[...panel.querySelectorAll('[data-islem]')];
  const durum=alan('.islem-durum'),merkez=alan('.islem-stok tbody');
  let kalici,stok,kayit,acik,gunluk,sql,bilgi;
  function secilebilir(ad){
    if(ad==='basla')return !acik;
    if(!acik)return false;
    if(ad==='don')return kayit!==null;
    if(ad==='cikar')return stok[0]>=10;
    return true;
  }
  function goster(){
    merkez.replaceChildren();
    for(const [i,ad] of ['Merkez','Şube'].entries())satir(merkez,[ad,stok[i],kalici[i]],stok[i]!==kalici[i]);
    const toplam=stok[0]+stok[1];
    satir(merkez,['Toplam',toplam,kalici[0]+kalici[1]],false);
    for(const b of tuslar)b.disabled=!secilebilir(b.dataset.islem);
    alan('.islem-ozet').textContent=(acik?'İşlem açık':'İşlem kapalı')+
      (kayit?' · Kayıt noktası '+kayit[0]+' / '+kayit[1]:'');
    durum.textContent=bilgi+(toplam===60?'':' Stok toplamı 60’tan farklı. Aktarımın iki tarafını kontrol et.');
    alan('.islem-kod pre').textContent=[...gunluk,sql.oku].join('\n');
    alan('.islem-kod .kopya').dataset.metin=sql.kurulum+'\n\n'+[...gunluk,sql.oku].join('\n');
    alan('.islem-ders').href='#'+onek+'bolum-26';
  }
  function uygula(ad){
    if(!secilebilir(ad))return;
    if(ad==='basla'){
      acik=true;
      bilgi='İşlem başladı. Değişiklikler son kaydedilen stoka henüz yansımaz.';
    }else if(ad==='cikar'){
      stok[0]-=10;
      bilgi='Merkez deposundan 10 ürün çıkarıldı.';
    }else if(ad==='ekle'){
      stok[1]+=10;
      bilgi='Şube deposuna 10 ürün eklendi.';
    }else if(ad==='kaydet'){
      kayit=stok.slice();
      bilgi='Kayıt noktası oluşturuldu. İşlem açık.';
    }else if(ad==='don'){
      stok=kayit.slice();
      bilgi='Kayıt noktasından sonraki değişiklikler geri alındı. İşlem açık.';
    }else{
      if(ad==='onay')kalici=stok.slice();
      else stok=kalici.slice();
      acik=false;kayit=null;
      bilgi=ad==='onay'?'İşlem kaydedildi.':'İşlemin tamamı geri alındı.';
    }
    gunluk.push(sql.komut[ad]);
    goster();
  }
  function sifirla(){
    kalici=[40,20];stok=kalici.slice();
    acik=false;kayit=null;gunluk=[];bilgi='';
    sql=islemLehcesi(vt);
    alan('.islem-istemci').textContent=vt==='oracle'?
      'DBeaver’da otomatik kaydı kapat. Kurulumun sonundaki COMMIT başlangıç stokunu kaydeder.':
      'Bu örnek işlemi açık bir başlatma komutuyla açar. DBeaver’da Auto modunda tek bağlantıda çalıştır.';
    goster();
  }
  for(const b of tuslar)b.onclick=()=>{
    uygula(b.dataset.islem);
    if(b.disabled)tuslar.find(t=>!t.disabled)?.focus();
  };
  alan('.islem-sifirla').onclick=sifirla;
  document.addEventListener('atlas-veritabani',sifirla);
  sifirla();
}
