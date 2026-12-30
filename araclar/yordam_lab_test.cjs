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
    await sayfa.goto(adres+'#yordam-lab');
    const panel=sayfa.locator('#yordam-lab'),alan=s=>panel.locator(s);
    assert(await panel.evaluate(d=>d.open));
    const ileri=alan('.yordam-ileri'),geri=alan('.yordam-geri');
    const metin=alan('.yordam-aciklama'),kod=alan('pre');
    for(const [vt,ifade] of [
      ['oracle','RAISE yetersiz'],['postgresql',"RAISE SQLSTATE 'P1001'"],
      ['sqlserver','THROW 50001'],['mysql',"SIGNAL SQLSTATE '45000'"]
    ]){
      await sayfa.click('.vt-secim [data-vt='+vt+']');
      await alan('[name=ornek]').selectOption('stok');
      await alan('[name=girdi]').selectOption('8');
      assert(await geri.isDisabled());
      assert((await kod.textContent()).includes(ifade));
      assert.equal(await alan('.kopya').getAttribute('data-metin'),await kod.textContent());
      await ileri.click();
      await ileri.click();
      assert.match(await alan('.yordam-adim').textContent(),/Hata yakalama/);
      await ileri.click();
      assert(await ileri.isDisabled());
      assert.equal(await metin.textContent(),'-1');
      await alan('[name=girdi]').selectOption('5');
      await ileri.click();
      await ileri.click();
      await ileri.click();
      assert.equal(await metin.textContent(),'0');
      await alan('[name=ornek]').selectOption('toplam');
      await alan('[name=girdi]').selectOption('3');
      for(let i=0;i<4;i++)await ileri.click();
      assert.equal(await metin.textContent(),'6');
      await geri.click();
      assert.match(await metin.textContent(),/3 \+ 3 = 6/);
      assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    }
    assert.deepEqual(hatalar,[]);
    console.log('Yordam laboratuvarı testleri geçti.');
  }finally{await tarayici.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
