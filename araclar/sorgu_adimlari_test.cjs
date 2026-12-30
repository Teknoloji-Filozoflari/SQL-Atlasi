const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');

async function denetle(){
  const tarayici=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const sayfa=await tarayici.newPage({viewport:{width:375,height:820}});
    const hatalar=[];
    sayfa.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href;
    await sayfa.goto(adres+'#sorgu-adimlari');
    const panel=sayfa.locator('#sorgu-adimlari'),alan=s=>panel.locator(s);
    const dugmeler=alan('.adim-sec button');
    const satirlar=()=>alan('.adim-sonuc tbody tr').evaluateAll(l=>l.map(r=>Array.from(r.cells,c=>c.textContent)));
    assert(await panel.evaluate(d=>d.open));
    assert.equal(await dugmeler.count(),8);
    assert.equal(await alan('.adim-veri tbody tr').count(),9);
    assert(await alan('.adim-geri').isDisabled());
    await alan('.adim-ileri').click();
    assert.equal(await alan('.adim-baslik').innerText(),'JOIN');
    assert((await satirlar()).some(s=>s[1]==='Can'&&s[2]==='NULL'));
    await dugmeler.nth(7).click();
    assert(await alan('.adim-ileri').isDisabled());
    assert.deepEqual(await satirlar(),[['1','Ada','2'],['2','Ece','1'],['3','Can','0']]);
    await alan('[name=sayim]').selectOption('satir');
    assert.deepEqual(await satirlar(),[['1','Ada','2'],['2','Ece','1'],['3','Can','1']]);
    await alan('[name=filtre]').selectOption('where');
    assert.deepEqual(await satirlar(),[['1','Ada','2'],['2','Ece','1']]);
    await alan('[name=esik]').selectOption('3');
    assert.deepEqual(await satirlar(),[]);
    assert.equal(await alan('.adim-sonuc caption').innerText(),'0 satır');
    await alan('[name=esik]').selectOption('2');
    for(const [vt,son] of [['oracle','FETCH FIRST 3 ROWS ONLY'],['postgresql','LIMIT 3'],['sqlserver','TOP (3)'],['mysql','LIMIT 3']]){
      await sayfa.click('.vt-secim [data-vt='+vt+']');
      assert.equal(await dugmeler.last().innerText(),son);
      const metin=await alan('.adim-sql .kopya').getAttribute('data-metin');
      assert(metin.startsWith('WITH musteri_ornek'));
      assert(metin.includes(son));
      assert.equal(metin.includes('FROM dual'),vt==='oracle');
      assert.deepEqual(await satirlar(),[['1','Ada','2']]);
      assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    }
    assert.deepEqual(hatalar,[]);
    console.log('Sorgu adımları testleri geçti.');
  }finally{await tarayici.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
