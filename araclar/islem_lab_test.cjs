const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');

async function denetle(){
  const tarayici=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const sayfa=await tarayici.newPage({viewport:{width:375,height:810}});
    const hatalar=[];
    sayfa.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href;
    await sayfa.goto(adres+'#islem-lab');
    const panel=sayfa.locator('#islem-lab'),alan=s=>panel.locator(s);
    const tus=ad=>alan('[data-islem='+ad+']');
    const stok=()=>alan('tbody').evaluate(b=>[...b.rows].slice(0,2).map(r=>[...r.cells].slice(1).map(c=>Number(c.textContent))));
    assert(await panel.evaluate(d=>d.open));
    for(const [vt,kaydet,don] of [
      ['oracle','SAVEPOINT aktarim;','ROLLBACK TO aktarim;'],
      ['postgresql','SAVEPOINT aktarim;','ROLLBACK TO SAVEPOINT aktarim;'],
      ['sqlserver','SAVE TRANSACTION aktarim;','ROLLBACK TRANSACTION aktarim;'],
      ['mysql','SAVEPOINT aktarim;','ROLLBACK TO SAVEPOINT aktarim;']
    ]){
      await sayfa.click('.vt-secim [data-vt='+vt+']');
      assert(await tus('onay').isDisabled());
      assert.deepEqual(await stok(),[[40,40],[20,20]]);
      await tus('basla').click();
      assert(await tus('don').isDisabled());
      await tus('cikar').click();
      assert.deepEqual(await stok(),[[30,40],[20,20]]);
      assert.match(await alan('.islem-durum').innerText(),/60’tan farklı/);
      await tus('kaydet').click();
      await tus('ekle').click();
      await tus('don').click();
      assert.deepEqual(await stok(),[[30,40],[20,20]]);
      await tus('ekle').click();
      await tus('onay').click();
      assert.deepEqual(await stok(),[[30,30],[30,30]]);
      await tus('basla').click();
      assert(await tus('don').isDisabled());
      await tus('cikar').click();
      await tus('geri').click();
      assert.deepEqual(await stok(),[[30,30],[30,30]]);
      const betik=await alan('.islem-kod .kopya').getAttribute('data-metin');
      assert(betik.includes(kaydet)&&betik.includes(don));
      assert.match(betik,/ROLLBACK;\nSELECT depo_id, stok/);
      assert.equal(await alan('.islem-ders').getAttribute('href'),'#'+(vt==='oracle'?'':vt+'-')+'bolum-26');
      assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    }
    await alan('.islem-sifirla').click();
    assert.deepEqual(await stok(),[[40,40],[20,20]]);
    assert(!(await alan('.islem-kod .kopya').getAttribute('data-metin')).includes('ROLLBACK'));
    assert.deepEqual(hatalar,[]);
    console.log('İşlem laboratuvarı testleri geçti.');
  }finally{await tarayici.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
