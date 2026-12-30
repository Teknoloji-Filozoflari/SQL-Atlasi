// Yerel takvim günlerini kullan. Gün farkı yaz ve kış saati geçişlerinden etkilenmez.
function ilerlemeGunu(tarih=new Date()){
  return Math.floor(Date.UTC(tarih.getFullYear(),tarih.getMonth(),tarih.getDate())/86400000);
}

function ilerlemePaneliKur(){
  const panel=bul('#kisisel-ilerleme'),alan=s=>panel.querySelector(s);
  const bicim=new Intl.NumberFormat('tr-TR');
  const gunBicimi=new Intl.DateTimeFormat('tr-TR',{weekday:'short',day:'numeric',month:'short',timeZone:'UTC'});
  const bellek=new Map();
  const mulakat=new Map();
  const gecici=new Set();
  const bolumler=[...document.querySelectorAll('.bolum[data-vt]')].map(b=>({
    el:b,sorular:[...b.querySelectorAll('.soru')].map(s=>({el:s,kutu:s.querySelector('.cozdum input')}))
  })).filter(b=>b.sorular.length);
  let sonGun=ilerlemeGunu();

  function etkinlikler(kod){
    if(gecici.has(kod))return bellek.get(kod);
    try{
      const veri=JSON.parse(localStorage.getItem('sql-atlasi-gunluk-v1-'+kod));
      if(veri&&typeof veri==='object'&&!Array.isArray(veri))bellek.set(kod,veri);
    }catch(e){}
    if(!bellek.has(kod))bellek.set(kod,{});
    return bellek.get(kod);
  }

  function etkinlikEkle(kod,soru,tarih){
    const veri=etkinlikler(kod);
    const gun=ilerlemeGunu(tarih);
    const kayit=veri[gun]??{ders:[],deneme:false};
    if(soru)kayit.ders=[...new Set([...kayit.ders,soru])];
    else kayit.deneme=true;
    veri[gun]=kayit;
    try{
      localStorage.setItem('sql-atlasi-gunluk-v1-'+kod,JSON.stringify(veri));
      gecici.delete(kod);
    }catch(e){gecici.add(kod)}
  }

  function goster(){
    const bugun=ilerlemeGunu();
    sonGun=bugun;
    const liste=bolumler.filter(b=>b.el.dataset.vt===vt);
    const sorular=liste.flatMap(b=>b.sorular);
    const cozulen=sorular.filter(s=>s.kutu.checked).length;
    const bilgi=mulakat.get(vt)??{dogru:0,tekrar:0};
    const xp=cozulen*10+bilgi.dogru*5;
    const seviye=Math.floor(xp/100)+1;
    const gunler=etkinlikler(vt);
    const bugununKaydi=gunler[bugun]??{ders:[],deneme:false};
    let seri=0;
    for(let gun=gunler[bugun]?bugun:bugun-1;gunler[gun];gun--)seri++;
    const tamamlanan=liste.filter(b=>b.sorular.every(s=>s.kutu.checked)).length;
    const rozetler=[
      ['İlk çözüm',cozulen>=1,'1 ders sorusu'],
      ['Ders tamamlandı',tamamlanan>=1,'Bir dersteki tüm sorular'],
      ['Mülakat hazırlığı',bilgi.dogru>=10,'10 doğru mülakat sorusu'],
      ['Üç gün üst üste',seri>=3,'3 günlük çalışma serisi']
    ];

    alan('.ilerleme-uyari').hidden=!gecici.has(vt);
    alan('.ip-veritabani').textContent=secim.selectedOptions[0].textContent;
    alan('.ip-ders').textContent=cozulen+' / '+sorular.length;
    alan('.ip-mulakat').textContent=bilgi.dogru+' / 200';
    alan('.ip-seri').textContent=seri+' gün';
    alan('.ip-xp').textContent=bicim.format(xp)+' XP · Seviye '+seviye;
    alan('.ip-seviye').value=xp%100;
    alan('.ip-sonraki').textContent=(100-xp%100)+' XP sonra seviye '+(seviye+1);
    const siradaki=sorular.find(s=>!s.kutu.checked);
    const devam=alan('.ip-devam');
    devam.href=siradaki?'#'+siradaki.el.id:'#harita';
    devam.textContent=siradaki?'İlk eksik soru · '+siradaki.el.querySelector('h3').textContent:'Konu haritasına git';
    alan('.ip-tekrar').textContent=bilgi.tekrar?'Mülakata git · '+bilgi.tekrar+' tekrar':'Mülakata git';

    const gorevler=alan('.ip-gorevler');
    gorevler.replaceChildren(
      oge('li','3 farklı ders sorusu çöz · '+Math.min(3,bugununKaydi.ders.length)+'/3'),
      oge('li','En az bir soruyu cevapladığın bir denemeyi tamamla · '+Number(bugununKaydi.deneme)+'/1')
    );
    const hafta=alan('.ip-hafta');
    hafta.replaceChildren();
    for(let gun=bugun-6;gun<=bugun;gun++){
      const tarih=gunBicimi.format(new Date(gun*86400000));
      const li=oge('li',(gunler[gun]?'✓ ':'')+tarih);
      li.dataset.calisildi=String(!!gunler[gun]);
      li.append(oge('span',gunler[gun]?'Çalışıldı':'Kayıt yok'));
      hafta.append(li);
    }
    alan('.ip-rozetler').replaceChildren(...rozetler.map(([ad,kazanildi,sart])=>{
      const li=oge('li');
      li.append(oge('strong',ad),oge('span',(kazanildi?'✓ Kazanıldı':'Hedef')+' · '+sart));
      return li;
    }));
  }

  document.addEventListener('atlas-ilerleme',goster);
  document.addEventListener('atlas-veritabani',goster);
  document.addEventListener('atlas-ders-cozuldu',e=>{
    etkinlikEkle(e.detail.kod,e.detail.soru);
    goster();
  });
  document.addEventListener('atlas-mulakat-ilerleme',e=>{
    const bilgi=e.detail;
    mulakat.set(bilgi.kod,bilgi);
    if(bilgi.tamamlandi)etkinlikEkle(bilgi.kod,null,new Date(bilgi.tarih));
    goster();
  });
  function gunKontrol(){
    if(sonGun!==ilerlemeGunu())goster();
  }
  window.addEventListener('focus',gunKontrol);
  document.addEventListener('visibilitychange',gunKontrol);
  setInterval(gunKontrol,30000);
  goster();
}
