// Playwright kurulu bir ortamda: node araclar/sayfa_test.cjs
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const { readFile } = require('node:fs/promises');

async function performansiDenetle(p,vt){
  const lab=p.locator('#performans');
  const komut={oracle:'DBMS_XPLAN.DISPLAY_CURSOR',postgresql:'EXPLAIN (ANALYZE, BUFFERS)',sqlserver:'SET STATISTICS IO ON',mysql:'SHOW SESSION STATUS'}[vt];
  const alan=lab.locator('input[type=number]'),kip=lab.locator('input[type=checkbox]');
  const sonuc=lab.locator('.olcum-sonuc');
  await lab.locator(':scope > summary').click();
  assert.equal(await kip.isChecked(),false);
  const adet=vt==='oracle'?6:5;
  assert.equal(await lab.locator('option').count(),adet);
  if(vt==='oracle'){
    assert.deepEqual(await alan.evaluateAll(es=>es.map(e=>e.value)),['3283','62']);
    assert.match(await sonuc.innerText(),/3.221 daha az/);
  }
  await kip.check();
  for(let index=0;index<adet;index++){
    await lab.locator('select').selectOption({index});
    const sql=await lab.locator('pre').allTextContents();
    assert.equal(sql.length,2);
    assert(sql.every(q=>q.includes(komut)));
    assert.notEqual(sql[0],sql[1]);
    assert.equal(await lab.locator('.deney-cevap').textContent(),'');
    assert(await lab.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
  }
  await kip.uncheck();
  await lab.locator('select').selectOption({index:3});
  assert((await lab.locator('pre').allTextContents()).every(q=>q.startsWith('SELECT ')&&!q.includes(komut)));
  const degerler=()=>alan.evaluateAll(es=>es.map(e=>e.value));
  const kayit={postgresql:['182','7'],mysql:['403','403']}[vt]||['',''];
  assert.deepEqual(await degerler(),kayit);
  await alan.first().fill('100');
  await alan.last().fill('25');
  assert.match(await sonuc.innerText(),/75 daha az.*%75/);
  assert.equal(await lab.locator('.olcum-cubuk span').last().evaluate(e=>e.style.width),'25%');
  await alan.first().fill('0');
  assert.match(await sonuc.innerText(),/25 daha fazla/);
  assert.doesNotMatch(await sonuc.innerText(),/Infinity|NaN|%/);
  for(const gecersiz of ['-1','1.5','']){
    await alan.first().fill(gecersiz);
    assert.match(await sonuc.innerText(),/tam sayı/);
  }
  await lab.locator('.olcum-sifirla').click();
  assert.deepEqual(await degerler(),kayit);
  await lab.locator('.deney-secim button').first().click();
  assert.match(await lab.locator('.deney-cevap').innerText(),/^Tekrar/);
  await lab.locator('.deney-secim button').last().click();
  assert.match(await lab.locator('.deney-cevap').innerText(),/^Doğru/);
  await lab.locator(':scope > summary').click();
}

async function karsilastirmayiDenetle(p){
  const panel=p.locator('#karsilastirma');
  await panel.locator('summary').click();
  const ara=panel.locator('input'),islem=panel.locator('.kiyas-islem');
  const kartlar=panel.locator('article');
  assert.equal(await islem.locator('option').count(),32);
  assert(await panel.evaluate(d=>{
    const s=d.querySelector('.kiyas-islem');
    return [...s.options].every(o=>{
      s.value=o.value;s.dispatchEvent(new Event('change'));
      const liste=[...d.querySelectorAll('article')];
      return liste.length===4&&liste.every(k=>{
        const b=document.querySelector(k.querySelector('a').hash);
        return b?.dataset.vt===k.dataset.sistem&&b.querySelector('.soru')&&
          /^SELECT [^;]+;$/.test(k.querySelector('pre').textContent);
      });
    });
  }));
  await ara.fill('listagg');
  assert.equal(await islem.locator('option').count(),1);
  assert.match(await kartlar.last().innerText(),/GROUP_CONCAT/);
  await panel.locator('.kiyas-tur').selectOption('Metin');
  assert.equal(await kartlar.count(),0);
  assert(await islem.isDisabled());
  await panel.locator('.kiyas-temizle').click();
  await ara.fill('ayin son');
  assert.match(await panel.locator('.kiyas-sonuc').innerText(),/29 Şubat/);
  await panel.locator('button[value=mysql]').click();
  await panel.locator('button[value=postgresql]').click();
  assert.equal(await kartlar.count(),2);
  assert(await panel.locator('button[value=oracle]').isDisabled());
  assert.equal(await p.locator('.vt select').inputValue(),'oracle');
  await kartlar.last().locator('a').click();
  await p.waitForSelector('#sqlserver-bolum-7:not([hidden])');
  await p.goBack();
  await panel.locator('.kiyas-temizle').click();
  await p.setViewportSize({width:360,height:800});
  await ara.fill('string_agg');
  assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
  await panel.locator('summary').click();
  await p.click('.vt-secim [data-vt=oracle]');
  await p.setViewportSize({width:1280,height:720});
}

async function taslagiDenetle(kutu){
  const soru=kutu.locator('..');
  const ilk=await kutu.inputValue();
  const kod='SELECT 1\nFROM ornek\nWHERE id = 2';
  const baslik=soru.locator('.taslak-arac');
  await kutu.fill(kod);
  await kutu.evaluate(t=>t.setSelectionRange(0,9));
  await baslik.getByText('Girintile',{exact:true}).click();
  assert.equal(await kutu.inputValue(),'  '+kod);
  await baslik.getByText('Girintiyi azalt').click();
  assert.equal(await kutu.inputValue(),kod);
  await kutu.press('Control+/');
  assert.equal(await kutu.inputValue(),'-- '+kod);
  await baslik.getByText('Yorum aç / kapat').click();
  assert.equal(await kutu.inputValue(),kod);
  assert.equal(await baslik.locator('.kopya').getAttribute('data-metin'),'SELECT 1');
  await baslik.getByText('Genişlet').click();
  await baslik.getByText('Daralt').click();
  await baslik.getByText('Başlangıca dön').click();
  assert.equal(await kutu.inputValue(),ilk);
  await baslik.getByText('Taslağı geri getir').click();
  assert.equal(await kutu.inputValue(),kod);
}

// Oracle ölçümünde ipucu ilk SELECT sözcüğünden hemen sonra ve bir kez yazılmalı.
async function ipucunuDenetle(p){
  const komutlar=await p.evaluate(()=>{
    const lab=document.querySelector('#performans'),sec=lab.querySelector('select'),kip=lab.querySelector('input[type=checkbox]');
    const degis=e=>e.dispatchEvent(new Event('change',{bubbles:true}));
    lab.open=true;kip.checked=true;degis(kip);
    const s=[...sec.options].map((o,i)=>{sec.selectedIndex=i;degis(sec);return [...lab.querySelectorAll('pre')].map(x=>x.textContent)});
    kip.checked=false;degis(kip);sec.selectedIndex=0;degis(sec);
    return s.flat();
  });
  assert.equal(komutlar.length,12);
  for(const komut of komutlar){
    assert.match(komut,/^SELECT \/\*\+ gather_plan_statistics \*\/\s/);
    assert.equal(komut.split('gather_plan_statistics').length,2);
  }
}

// Aynı tarayıcıda açık iki sekme birbirinin kaydını silmemeli.
async function ikiSekmeyiDenetle(baglam,adres){
  let a=await baglam.newPage();
  const b=await baglam.newPage();
  const isaretle=(p,no)=>p.evaluate(n=>document.querySelector('#soru-'+n+' .cozdum input').click(),no);
  const notYaz=(p,no,metin)=>p.evaluate(async ([n,m])=>{
    location.hash='soru-'+n;
    const bul=()=>document.querySelector('#soru-'+n+' .not-kutu textarea');
    while(!bul())await new Promise(r=>setTimeout(r,20));
    bul().value=m;
    bul().dispatchEvent(new Event('input',{bubbles:true}));
  },[no,metin]);
  const kayit=()=>a.evaluate(()=>JSON.parse(localStorage.getItem('sql-atlasi')));
  // Sekmeler önceki ziyaretten kalan kayıtla açılsın.
  await a.goto(adres);
  await isaretle(a,'1-1');
  await notYaz(a,'1-1','eski not');
  await a.close();
  a=await baglam.newPage();
  await a.goto(adres);await b.goto(adres);
  await notYaz(b,'2-2','ilk hâli');
  await notYaz(a,'2-1','birinci sekme');
  await isaretle(a,'3-1');
  await isaretle(b,'5-1');
  let k=await kayit();
  assert.equal(k.defter['soru-2-1'].not,'birinci sekme');
  assert.equal(k.defter['soru-2-2'].not,'ilk hâli');
  assert.deepEqual(Object.keys(k.cozulen).sort(),['1.1','3.1','5.1']);
  await b.waitForFunction(()=>document.querySelector('#soru-3-1 .cozdum input').checked);
  await notYaz(b,'2-1','birinci sekme, ikincide düzeltildi');
  await a.waitForFunction(()=>document.querySelector('#soru-2-1 .not-kutu textarea').value.endsWith('düzeltildi'));
  // Silinen not ve kaldırılan işaret, öteki sekme kaydedince geri gelmemeli.
  await notYaz(a,'2-1','');
  await isaretle(a,'3-1');
  await isaretle(b,'7-1');
  k=await kayit();
  assert.equal(k.defter['soru-2-1'],undefined);
  assert.equal(k.defter['soru-1-1'].not,'eski not');
  assert.equal(k.defter['soru-2-2'].not,'ilk hâli');
  assert.deepEqual(Object.keys(k.cozulen).sort(),['1.1','5.1','7.1']);
  await b.waitForFunction(()=>document.querySelector('#soru-2-1 .not-kutu textarea').value===''&&
    !document.querySelector('#soru-3-1 .cozdum input').checked);
  await a.close();await b.close();
}

// Rehbere harf harf yazar, seçili listeyi ve bulunan adları verir.
function rehberdeAra(p,terim){
  return p.evaluate(m=>{
    const kutu=document.querySelector('#rehber input'),tur=document.querySelector('#rehber select');
    tur.selectedIndex=0;tur.dispatchEvent(new Event('change'));
    for(let i=1;i<=m.length;i++){kutu.value=m.slice(0,i);kutu.dispatchEvent(new Event('input'))}
    return {hata:tur.selectedIndex===1,adlar:[...document.querySelectorAll('.eslesmeler summary')].map(s=>s.textContent.split(' · ')[0])};
  },terim);
}
async function aramayiDenetle(p){
  for(const sozcuk of ['oran','ora','oracle'])assert.equal((await rehberdeAra(p,sozcuk)).hata,false,sozcuk);
  for(const kod of ['ORA-942','ora 942','ORA-00942','ora00942','942']){
    const s=await rehberdeAra(p,kod);
    assert.equal(s.hata,true,kod);
    assert(s.adlar.includes('ORA-00942'),kod);
    if(kod!=='942')assert.deepEqual(s.adlar,['ORA-00942'],kod);
  }
}

// İndirilen dosyada PL/SQL bloğu ile kontrol komutu birbirine karışmamalı.
async function indirmeyiDenetle(p){
  const indir=metin=>p.evaluate(async m=>{
    location.hash='soru-31-1';
    const bul=()=>document.querySelector('#soru-31-1 .taslak');
    while(!bul())await new Promise(r=>setTimeout(r,20));
    const t=bul().querySelector('textarea'),eski=URL.createObjectURL,tikla=HTMLAnchorElement.prototype.click;
    let dosya;
    URL.createObjectURL=b=>{dosya=b;return 'blob:deneme'};
    HTMLAnchorElement.prototype.click=()=>{};
    t.value=m;t.dispatchEvent(new Event('input'));
    [...bul().querySelectorAll('button')].find(b=>b.textContent==='.sql indir').click();
    URL.createObjectURL=eski;HTMLAnchorElement.prototype.click=tikla;
    return dosya.text();
  },metin);
  const kontrol="\n\nSELECT * FROM kontrol('31.1');\n";
  for(const blok of ['BEGIN\n  NULL;\nEND;','CREATE OR REPLACE PROCEDURE p IS\nBEGIN\n  NULL;\nEND p;\n-- bitti']){
    assert.equal(await indir(blok),blok+'\n/'+kontrol);
    assert.equal(await indir(blok+'\n/'),blok+'\n/'+kontrol);
  }
  for(const sorgu of ['SELECT 1 AS n FROM dual;','SELECT durum FROM gonderi\nORDER BY CASE WHEN durum IS NULL THEN 1 END;','BEGIN\n  NULL;\nEND;\n/\nSELECT 1 AS n FROM dual;']){
    assert.equal(await indir(sorgu),sorgu+kontrol);
  }
}

async function denetle() {
  const browser = await chromium.launch({ executablePath: process.env.ATLAS_CHROMIUM, channel: process.env.ATLAS_TARAYICI || undefined });
  try {
    const p = await browser.newPage();
    const hatalar = [];
    p.on('pageerror', e => hatalar.push(e.message));
    p.setDefaultTimeout(6000);
    const adres = process.env.ATLAS_TEST_URL || pathToFileURL(resolve(__dirname, '../index.html')).href;
    await p.goto(adres);
    await karsilastirmayiDenetle(p);
    assert.equal(await p.locator('.rota').count(), 4);
    await p.locator('.rota .dugme').first().click();
    await p.check('#soru-2-1 .cozdum input');
    await p.goBack();
    await p.reload();
    assert.equal(await p.locator('.rota .dugme').first().getAttribute('href'), '#soru-2-2');
    await p.setViewportSize({width: 360, height: 800});
    await p.locator('.rota .dugme').first().click();
    await p.locator('#bolum-2 > .not-kutu button').first().click();
    const panel = p.locator('#soru-2-2 .not-kutu');
    const not = 'LEFT JOIN <b>metin</b>';
    await panel.locator('button').last().click();
    await panel.locator('textarea').fill(not);
    await panel.locator('a').click();
    await p.reload();
    assert.equal(await p.locator('#defter li').count(), 2);
    await p.fill('#defter input[type=search]', 'left');
    assert.equal(await p.locator('#defter li').count(), 1);
    await p.click('#defter summary');
    const yedek = p.waitForEvent('download');
    await p.click('.yedekle');
    const dosya = await (await yedek).path();
    await p.click('#defter li a');
    await panel.locator('button').last().click();
    await panel.locator('textarea').fill('');
    await panel.locator('a').click();
    await p.setInputFiles('#defter input[type=file]', dosya);
    await p.waitForSelector('#defter li p');
    assert.equal(await p.locator('#defter li p').textContent(), not);
    assert.equal(await p.locator('#defter li b').count(), 0);
    for (const vt of ['mysql','sqlserver','postgresql']) {
      await p.click('.vt-secim [data-vt='+vt+']');
      await performansiDenetle(p,vt);
      assert.equal(await p.locator('#defter li').count(), 0);
      assert.equal(await p.locator('.rota').count(),4);
      assert.equal(await p.locator('#isler details').count(),10);
      const [hata,mesaj,fonksiyon,plan,baslangic,kontrol]={
        postgresql:['SQLSTATE 42P01','Tablo veya görünüm','DATE_TRUNC','EXPLAIN (ANALYZE','CREATE OR REPLACE VIEW',"SELECT * FROM kontrol('2.1');"],
        mysql:['Error 1205','Kilit alınamadı','IFNULL','EXPLAIN ANALYZE','CREATE OR REPLACE VIEW',"CALL kontrol('2.1');"],
        sqlserver:['Msg 1205','Kilitlenme döngüsü','ISNULL','SET STATISTICS XML','CREATE OR ALTER PROCEDURE',"EXEC kontrol '2.1';"]
      }[vt];
      const baslik='#rehber > summary';
      await p.click(baslik);
      for(const index of [0,1]){
        await p.selectOption('#rehber select:first-child',{index});
        const adlar=await p.locator('.eslesmeler summary').allTextContents();
        assert(adlar.length>=100);
        assert.equal(new Set(adlar.map(ad=>ad.split(' · ')[0])).size,adlar.length);
        assert(await p.evaluate(v=>[...document.querySelectorAll('#sql-arac > details:not(#karsilastirma, #canli-oracle) a[href],.rota a')].every(a=>
          a.hash.startsWith('#'+v+'-')&&document.getElementById(a.hash.slice(1))&&!a.textContent.includes('undefined')),vt));
      }
      await p.fill('#rehber input',fonksiyon);
      assert((await p.locator('.eslesmeler details[open] pre').first().textContent()).includes(fonksiyon));
      await p.fill('#rehber input',hata);
      assert((await p.locator('.eslesmeler details[open]').innerText()).includes(mesaj));
      await p.click(baslik);
      await p.click('#plan-lab summary');
      for(const index of [0,1,2]){
        await p.selectOption('#plan-lab select',{index});
        assert((await p.locator('#plan-lab pre').textContent()).startsWith(plan));
        assert(await p.locator('#plan-lab tbody tr').count()>0);
        if(vt==='mysql'&&index===2)assert.deepEqual(await p.locator('#plan-lab tr.secili td').allTextContents(),['Sort','60','5']);
      }
      await p.click('#plan-lab summary');
      await p.click('#esleme summary');
      await p.selectOption('#esleme select:first-child',{index:1});
      assert.equal(await p.locator('#esleme tbody tr').count(),4);
      await p.click('#esleme summary');
      await p.click('#meydan summary');
      for(const index of [0,1,2]){
        await p.selectOption('#meydan select',{index});
        assert((await p.locator('#meydan a').getAttribute('href')).startsWith('#'+vt+'-soru-'));
      }
      await p.click('#meydan summary');
      const ilk=p.locator('.rota .dugme').first();
      assert.equal(await ilk.getAttribute('href'),'#'+vt+'-soru-2-1');
      await ilk.click();
      const soru=p.locator('#'+vt+'-soru-2-1');
      await soru.locator('.taslak summary').click();
      const kutu=soru.locator('.taslak textarea');
      assert((await kutu.inputValue()).startsWith(baslangic));
      await taslagiDenetle(kutu);
      const metin='SELECT 1; -- '+vt;
      await kutu.fill(metin);
      const indirme=p.waitForEvent('download');
      await soru.getByRole('button',{name:'.sql indir',exact:true}).click();
      const dosya=await indirme;
      assert.equal(dosya.suggestedFilename(),vt+'-2.1.sql');
      assert.equal(await readFile(await dosya.path(),'utf8'),metin+(vt==='sqlserver'?'\nGO\n\n':'\n\n')+kontrol+'\n');
      await soru.locator('.cozdum input').check();
      await p.goBack();
      assert.equal(await ilk.getAttribute('href'),'#'+vt+'-soru-2-2');
    }
    for(const vt of ['postgresql','mysql','sqlserver']){
      assert.equal(await p.evaluate(v=>localStorage.getItem('sql-atlasi-taslak-'+v+'-soru-2-1'),vt),'SELECT 1; -- '+vt);
    }
    await p.click('.vt-secim [data-vt=oracle]');
    await performansiDenetle(p,'oracle');
    await p.click('#rehber > summary');
    const kartlar = p.locator('.eslesmeler details');
    const rehber = p.locator('#rehber input');
    for (const [tur,adet,kategori] of [[0,122,10],[1,107,5]]) {
      await p.selectOption('#rehber select:first-child',{index:tur});
      assert.equal(await p.locator('#konu option').count(),kategori+1);
      const adlar = await kartlar.evaluateAll(liste=>liste.map(d=>{
        if(!document.querySelector(d.querySelector('a').hash))throw Error('Ders bulunamadı: '+d.innerText);
        return d.querySelector('summary').textContent.split(' · ')[0];
      }));
      assert.equal(adlar.length,adet);
      assert.equal(new Set(adlar).size,adet);
      if(!tur)assert(await kartlar.evaluateAll(liste=>liste.every(d=>{
        const sql=d.querySelector('pre').textContent;
        return sql.startsWith('SELECT ') && sql.endsWith(';') &&
          sql===d.querySelector('button').dataset.metin && d.innerText!=='' &&
          d.textContent.includes('Beklenen sonuç — ');
      })));
      let toplam=0;
      for(let index=1;index<=kategori;index++){
        await p.selectOption('#konu',{index});
        const sayi=await kartlar.count();
        assert(sayi>0);
        toplam+=sayi;
      }
      assert.equal(toplam,adet);
      await p.selectOption('#konu',{index:0});
    }
    for(const kod of ['ora-00904','ORA 00904','00904']){
      await rehber.fill(kod);
      assert.equal(await kartlar.count(),1);
      assert.match(await kartlar.locator('summary').innerText(),/^ORA-00904/);
    }
    await rehber.fill('NVL');
    assert.equal(await kartlar.count(),2);
    assert.equal(await kartlar.first().getAttribute('open'),'');
    assert.equal(await kartlar.first().locator('pre').textContent(),'SELECT NVL(NULL, 0) FROM dual;');
    await p.selectOption('#konu','Pencere fonksiyonları');
    assert.equal(await kartlar.count(),0);
    await rehber.fill('onceki');
    assert.match(await kartlar.first().innerText(),/LAG/);
    await p.setViewportSize({width:375,height:760});
    await rehber.fill('LAST_VALUE');
    assert(await p.locator('#rehber').evaluate(d=>d.scrollWidth<=d.clientWidth));
    await p.setViewportSize({width:1280,height:720});
    await p.click('#isler > summary');
    assert.equal(await p.locator('#isler details').count(),10);
    const kapanis=p.locator('#isler details').filter({hasText:'Ay sonu kapanışı'});
    await kapanis.locator('summary').click();
    await kapanis.locator('a').first().click();
    await p.check('#soru-18-2 .cozdum input');
    await p.goBack();
    assert.match(await kapanis.locator('summary').textContent(),/1\/3 tamamlandı/);
    await p.click('#esleme summary');
    await p.selectOption('#esleme select:first-child', {index:1});
    for (const [index, adet] of [4,3,1].entries()) {
      await p.selectOption('#esleme select:last-child', {index});
      assert.equal(await p.locator('#esleme tbody tr').count(), adet);
    }
    await p.click('#plan-lab summary');
    const n = await p.locator('#plan-lab option').count();
    assert(n>0);
    for (let index=0; index<n; index++) {
      await p.selectOption('#plan-lab select',{index});
      assert(await p.locator('#plan-lab tbody tr').count()>0);
      assert(await p.evaluate(()=>[...document.querySelectorAll('#sql-arac a[href],.rota a')].every(a=>a.hash&&document.querySelector(a.hash))));
    }
    await p.click('#meydan summary');
    await p.click('#meydan button');
    await p.click('#meydan a');
    await p.waitForSelector('.bolum:not([hidden]) .taslak');
    await p.goto(adres+'#soru-11-2');
    await p.click('#soru-11-2 .taslak summary');
    const editor = p.locator('#soru-11-2 .taslak textarea');
    assert((await editor.inputValue()).includes('VIEW cevap'));
    const sql = 'CREATE OR REPLACE VIEW cevap AS SELECT 1 AS n FROM dual;';
    await taslagiDenetle(editor);
    await editor.fill(sql);
    const indirme = p.waitForEvent('download');
    await p.locator('#soru-11-2').getByRole('button',{name:'.sql indir',exact:true}).click();
    assert.equal(await readFile(await (await indirme).path(),'utf8'),sql+"\n\nSELECT * FROM kontrol('11.2');\n");
    await p.reload();
    assert.equal(await editor.inputValue(),sql);
    await aramayiDenetle(p);
    await ipucunuDenetle(p);
    await indirmeyiDenetle(p);
    const baglam=await browser.newContext();
    await ikiSekmeyiDenetle(baglam,adres);
    await baglam.close();
    assert.deepEqual(hatalar,[]);
    console.log('Sayfa testleri geçti.');
  } finally {
    await browser.close();
  }
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
