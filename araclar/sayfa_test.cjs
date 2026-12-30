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
        assert(await p.evaluate(v=>[...document.querySelectorAll('#sql-arac > details:not(#karsilastirma) a[href],.rota a')].every(a=>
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
    assert.deepEqual(hatalar,[]);
    console.log('Sayfa testleri geçti.');
  } finally {
    await browser.close();
  }
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
