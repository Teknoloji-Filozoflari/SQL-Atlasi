// Bu tarama dış sorgunun sözcüklerini ve konumlarını çıkarır. SQL grameri denetlemez.
function analizSozcukleri(sql,vt){
  const ogeler=[];
  const mysql=vt==='mysql',pg=vt==='postgresql',oracle=vt==='oracle',ms=vt==='sqlserver';
  const sozcuk=/[\p{L}_][\p{L}\p{N}_$#]*/uy;
  const dolar=/\$(?:[a-z_][a-z_0-9]*)?\$/iy;
  let derinlik=0,i=0;
  function bolum(bas,son,tur){
    if(!derinlik)ogeler.push({metin:sql.slice(bas,son),konum:bas,tur});
  }
  while(i<sql.length){
    const bas=i,kar=sql[i];
    if(/\s/u.test(kar)){i++;continue}
    if((sql.startsWith('--',i)&&(!mysql||i+2===sql.length||/\s/u.test(sql[i+2])))||(mysql&&kar==='#')){
      const son=sql.indexOf('\n',i);
      i=son<0?sql.length:son;
      continue;
    }
    if(sql.startsWith('/*',i)){
      if(mysql&&sql.startsWith('/*!',i))throw new Error('MySQL’in çalıştırılabilir yorumlarını içeren sorgular bu araçta incelenemez.');
      let sayi=1;
      i+=2;
      while(i<sql.length&&sayi){
        if(sql.startsWith('*/',i)){sayi--;i+=2}
        else if((pg||ms)&&sql.startsWith('/*',i)){sayi++;i+=2}
        else i++;
      }
      if(sayi)throw new Error('Kapanmamış blok yorumu var.');
      continue;
    }
    dolar.lastIndex=i;
    const etiket=pg&&kar==='$'?dolar.exec(sql)?.[0]:null;
    const alternatif=oracle&&/[qQ]/.test(kar)&&sql[i+1]==="'"&&sql[i+2];
    if(etiket||alternatif){
      const baslangic=etiket?i+etiket.length:i+3;
      const sonEtiket=etiket||(({ '[':']','{':'}','(':')','<':'>' })[sql[i+2]]||sql[i+2])+"'";
      const son=sql.indexOf(sonEtiket,baslangic);
      if(son<0)throw new Error('Kapanmamış metin sabiti var.');
      i=son+sonEtiket.length;
      bolum(bas,i,'metin');
      continue;
    }
    const pgKacis=pg&&/[eE]/.test(kar)&&sql[i+1]==="'";
    if(kar==="'"||kar==='"'||(ms&&kar==='[')||(mysql&&kar==='`')||pgKacis){
      const kapat=kar==='['?']':pgKacis?"'":kar;
      i+=pgKacis?2:1;
      let kapandi=false;
      while(i<sql.length){
        if((mysql||pgKacis)&&sql[i]==='\\'){i+=2;continue}
        if(sql[i]===kapat){
          if(sql[i+1]!==kapat){i++;kapandi=true;break}
          i+=2;
        }else i++;
      }
      if(!kapandi)throw new Error('Kapanmamış tırnak veya köşeli parantez var.');
      bolum(bas,i,kapat==="'"?'metin':'ad');
      continue;
    }
    if(kar==='('){bolum(i,i+1,'isaret');derinlik++}
    else if(kar===')'){
      if(!derinlik)throw new Error('Parantezler dengeli görünmüyor.');
      derinlik--;bolum(i,i+1,'isaret');
    }else{
      sozcuk.lastIndex=i;
      const eslesen=sozcuk.exec(sql)?.[0];
      if(eslesen){
        i+=eslesen.length;
        bolum(bas,i,'sozcuk');
        continue;
      }
      bolum(i,i+1,'isaret');
    }
    i++;
  }
  if(derinlik)throw new Error('Parantezler dengeli görünmüyor.');
  return ogeler;
}

function sorguyuIncele(sql,vt){
  const ogeler=analizSozcukleri(sql,vt);
  if(ogeler[0]?.metin===';'&&vt==='sqlserver'&&ogeler[1]?.metin.toUpperCase()==='WITH')ogeler.shift();
  if(ogeler.at(-1)?.metin===';')ogeler.pop();
  if(ogeler.some(o=>o.metin===';'&&o.tur==='isaret'))throw new Error('Her seferinde tek bir SQL deyimi gir.');
  const kelime=i=>ogeler[i]?.tur==='sozcuk'?ogeler[i].metin.toUpperCase():ogeler[i]?.tur==='isaret'?ogeler[i].metin:'';
  if(vt==='sqlserver'&&ogeler.some((o,i)=>kelime(i)==='GO'&&
    /^GO(?:[ \t]+\d+)?[ \t]*(?:--[^\n]*)?\r?$/i.test(
      sql.slice(sql.lastIndexOf('\n',o.konum-1)+1,sql.indexOf('\n',o.konum)<0?sql.length:sql.indexOf('\n',o.konum)).trim()
    )))throw new Error('GO ile ayrılan komut gruplarını tek tek incele.');
  const deyimler=['SELECT','UPDATE','DELETE'];
  const ana=kelime(0)==='WITH'?
    ogeler.findIndex((_,i)=>[...deyimler,'INSERT','MERGE'].includes(kelime(i))):0;
  const tur=kelime(ana);
  if(!deyimler.includes(tur))throw new Error('Bu araç SELECT, UPDATE ve DELETE deyimlerini inceler.');
  const ara=(ad,ikinci)=>ogeler.findIndex((_,i)=>i>ana&&kelime(i)===ad&&(!ikinci||kelime(i+1)===ikinci));
  const sinir=vt==='sqlserver'&&kelime(ana+1)==='TOP'?ana+1:
    vt==='sqlserver'&&['ALL','DISTINCT'].includes(kelime(ana+1))&&kelime(ana+2)==='TOP'?ana+2:
    ['postgresql','mysql'].includes(vt)?ara('LIMIT'):ara('FETCH');
  const where=ara('WHERE'),order=ara('ORDER','BY');
  const bulgular=[];
  function ekle(i,ad,aciklama,ders){
    const satir=sql.slice(0,ogeler[i].konum).split('\n').length;
    bulgular.push({satir,ad,aciklama,ders});
  }
  if(tur==='SELECT'){
    const from=ara('FROM');
    let ilk=ana+1;
    if(['DISTINCT','ALL'].includes(kelime(ilk)))ilk++;
    if(vt==='sqlserver'&&kelime(ilk)==='TOP'){
      ilk++;
      if(kelime(ilk)==='('&&kelime(ilk+1)===')')ilk+=2;
      else while(/^\d$/.test(kelime(ilk)))ilk++;
      if(kelime(ilk)==='PERCENT')ilk++;
      if(kelime(ilk)==='WITH'&&kelime(ilk+1)==='TIES')ilk+=2;
    }
    const yildiz=ogeler.findIndex((_,i)=>i>=ilk&&(from<0||i<from)&&kelime(i)==='*'&&
      (i===ilk||[',','.'].includes(kelime(i-1))));
    if(yildiz>=0)ekle(yildiz,'Tüm sütunlar seçiliyor','İhtiyacın olan sütunları açıkça yazmak sonucu okumayı kolaylaştırır ve taşınan veriyi azaltabilir.',2);
    if(sinir>=0&&order<0)ekle(sinir,'Satır sınırı var, ORDER BY yok','İlk satırlar tekrarlanabilir bir sırada seçilmeyebilir. Sabit bir sonuç için ORDER BY ve eşitlikleri bozan tekil bir sütun kullan.',5);
  }else if(where<0){
    ekle(ana,'Dış deyimde WHERE bulunamadı','Etkilenecek satırları eğitim verisinde eşdeğer bir SELECT ile kontrol et. JOIN, USING veya satır sınırı varsa onlar da hedefi etkileyebilir.',24);
  }
  for(const [i,o] of ogeler.entries()){
    if(i>ana&&kelime(i)==='LIKE'&&kelime(i+2)!=='ESCAPE'&&ogeler[i+1]?.tur==='metin'&&ogeler[i+1].metin.startsWith("'%")){
      ekle(i,'LIKE deseni % ile başlıyor','Başta joker karakter varsa sıradan bir B-tree indeksi önek araması yapamaz. Gerçek erişim yolunu çalışma planından doğrula.',3);
    }
    if(i>ana&&kelime(i)==='UNION'&&!['ALL','DISTINCT'].includes(kelime(i+1))){
      ekle(i,'UNION yinelenen satırları eler','Tekrarları korumak istiyorsan UNION ALL kullan. Tekilleştirme, sorgu sonucunu değiştirebilir ve ek işlem gerektirebilir.',15);
    }
  }
  return {tur,bulgular};
}

function sorguAnaliziKur(){
  const panel=bul('#sorgu-analizi'),form=panel.querySelector('form');
  const {lehce,kaynak}=form.elements;
  const durum=panel.querySelector('[role=status]'),liste=panel.querySelector('.analiz-bulgular');
  function temizle(){
    durum.textContent='';
    liste.replaceChildren();
  }
  function incele(){
    temizle();
    if(!kaynak.value.trim()){durum.textContent='İncelemek için bir SQL deyimi gir.';return}
    if(kaynak.value.length>kaynak.maxLength){durum.textContent='En fazla 50.000 karakter incelenebilir.';return}
    try{
      const {tur,bulgular}=sorguyuIncele(kaynak.value,lehce.value);
      durum.textContent=bulgular.length?tur+' · '+bulgular.length+' gözlem':'Bu kurallara göre gözlem bulunamadı.';
      for(const b of bulgular){
        const li=oge('li'),a=oge('a',b.ders+'. derse git');
        a.href='#'+(lehce.value==='oracle'?'':lehce.value+'-')+'bolum-'+b.ders;
        li.append(oge('h3',b.ad),oge('p','Satır '+b.satir+' · '+b.aciklama),a);
        liste.append(li);
      }
    }catch(e){durum.textContent=e.message}
  }
  for(const o of secim.options)lehce.add(new Option(o.textContent,o.value));
  function guncelle(){lehce.value=vt;temizle()}
  document.addEventListener('atlas-veritabani',guncelle);
  kaynak.oninput=lehce.onchange=temizle;
  form.onsubmit=e=>{e.preventDefault();incele()};
  form.querySelector('.analiz-ornek').onclick=()=>{
    if(kaynak.value.trim()){
      durum.textContent='Örnek yüklemek için önce kaynak alanını boşalt.';
      return;
    }
    kaynak.value={
      oracle:"SELECT *\nFROM musteri\nWHERE ad LIKE '%a'\nFETCH FIRST 5 ROWS ONLY;",
      sqlserver:"SELECT TOP (5) *\nFROM musteri\nWHERE ad LIKE '%a';",
      mysql:"SELECT *\nFROM musteri\nWHERE ad LIKE '%a'\nLIMIT 5;",
      postgresql:"SELECT *\nFROM musteri\nWHERE ad LIKE '%a'\nLIMIT 5;"
    }[lehce.value];
    incele();
  };
  guncelle();
}
