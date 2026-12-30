// Sayfayı ürettikten sonra Playwright ile: node araclar/mulakat_test.cjs
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const { readFileSync } = require('node:fs');
const vm = require('node:vm');

const kaynak=readFileSync(resolve(__dirname,'sayfa/mulakat-sorular.js'),'utf8');
const {mulakatSorulari,mulakatTablo}=vm.runInNewContext(kaynak+'\n;({mulakatSorulari,mulakatTablo})');

async function denetle(){
  const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const p=await browser.newPage({viewport:{width:360,height:800}});
    const hatalar=[];
    p.on('pageerror',e=>hatalar.push(e.stack));
    await p.clock.install();
    await p.goto(process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href);
    const m=p.locator('#mulakat'),alan=s=>m.locator(s);
    const ac=()=>alan(':scope > summary').click();
    const sec=v=>p.click('.vt-secim [data-vt='+v+']');
    const cevaplar=alan('.m-yanitlar button');
    const yanitla=async (banka,dogru)=>{
      const sql=await alan('.m-oyun pre').textContent();
      const cevap=banka.find(s=>s.sql===sql).cevap;
      const metinler=await cevaplar.allTextContents();
      assert.equal(new Set(metinler).size,4);
      assert(metinler.includes(cevap));
      await cevaplar.nth(metinler.findIndex(x=>(x===cevap)===dogru)).click();
    };
    await ac();
    for(const vt of ['oracle','postgresql','mysql','sqlserver']){
      await sec(vt);
      const banka=mulakatSorulari(vt);
      assert.equal(new Set(banka.map(x=>x.id)).size,200);
      assert.equal(new Set(banka.map(x=>x.sql)).size,200);
      assert.deepEqual([0,1,2,3].map(n=>banka.filter(s=>s.seviye===n).length),[50,75,50,25]);
      assert(await p.evaluate(({dersler,vt})=>dersler.every(n=>document.getElementById((vt==='oracle'?'':vt+'-')+'bolum-'+n)),{dersler:banka.map(x=>x.ders),vt}));
      assert.match(await alan('.m-bilgi').textContent(),/200 soru · 0 tekrar/);
      await alan('[name=seviye]').selectOption('3');
      await alan('[name=konu]').selectOption('Filtreler');
      assert(await alan('.m-basla').isDisabled());
      await alan('[name=konu]').selectOption('Gruplama');
      await alan('[name=adet]').selectOption('5');
      await alan('.m-basla').click();
      assert.equal(await alan('tbody tr').count(),6);
      assert(await m.evaluate(e=>e.scrollWidth<=e.clientWidth+1));
      assert.equal(await alan('.m-oyun .kopya').getAttribute('data-metin'),mulakatTablo(vt)+await alan('.m-oyun pre').textContent());
      await yanitla(banka,false);
      assert(await cevaplar.first().isDisabled());
      assert.match(await alan('.m-aciklama').textContent(),/^Doğru cevap/);
      await alan('.m-ileri').click();
      await yanitla(banka,true);
      await alan('.m-bitir').click();
      await alan('.m-hayir').click();
      await alan('.m-bitir').click();
      await alan('.m-evet').click();
      assert.match(await alan('.m-ozet').innerText(),/1 doğru · 1 yanlış · 3 boş/);
      assert.equal(await alan('.m-incele details').count(),5);
      assert.equal(await alan('.m-incele a').first().getAttribute('href'),'#'+(vt==='oracle'?'':vt+'-')+'bolum-14');
      await alan('.m-duzelt').click();
      for(let i=0;i<4;i++){
        await yanitla(banka,true);
        await alan('.m-ileri').click();
      }
      assert.match(await alan('.m-rapor h3').innerText(),/100\/100/);
      await alan('.m-yeni').click();
      assert(await alan('.m-tekrar').isDisabled());
      assert.match(await alan('.m-gecmis summary').textContent(),/5 \/ 200 doğru/);
      assert.equal(await alan('.m-turlar li').count(),2);
    }
    await alan('[name=sure]').selectOption('5');
    await alan('.m-basla').click();
    await yanitla(mulakatSorulari('sqlserver'),true);
    assert.equal(await alan('.m-aciklama').textContent(),'');
    await alan('.m-ileri').click();
    const soru=await alan('.m-oyun pre').textContent();
    await sec('oracle');
    assert(await alan('.m-ayar').isVisible());
    await sec('sqlserver');
    await p.reload();
    if(!await m.evaluate(e=>e.open))await ac();
    assert.equal(await alan('.m-oyun pre').textContent(),soru);
    await p.clock.setFixedTime(new Date(Date.now()+310000));
    await alan('.m-rapor').waitFor({timeout:5000});
    assert.match(await alan('.m-rapor h3').innerText(),/Süre doldu · Puan 20/);
    await alan('.m-yeni').click();
    await alan('.m-tekrar').click();
    assert.equal(await alan('[role=timer]').innerText(),'Süresiz');
    assert.deepEqual(hatalar,[]);
    console.log('Mülakat testleri geçti.');
  }finally{await browser.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
