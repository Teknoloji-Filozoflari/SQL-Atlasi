const { chromium } = require('playwright');
const assert = require('node:assert/strict');

async function denetle(){
  const tarayici=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const sayfa=await tarayici.newPage({viewport:{width:375,height:810}});
    const hatalar=[];
    sayfa.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL;
    const canli=process.env.ATLAS_TEST_ORACLE_LIVE==='1';
    await sayfa.goto(adres+'#canli-oracle');
    const panel=sayfa.locator('#canli-oracle'),alan=s=>panel.locator(s);
    assert(await panel.evaluate(d=>d.open));
    assert.equal(await alan('.canli-kurulum a').getAttribute('href'),'#bolum-0');
    await alan('[type=submit]').click();
    await alan('tbody tr').waitFor();
    assert.deepEqual(await alan('tbody td').allTextContents(),canli?['60']:['60','NULL']);
    await alan('textarea').fill('SELECT olmayan_sutun FROM gonderi;');
    assert(!(await alan('.canli-sonuc').isVisible()));
    await alan('[type=submit]').click();
    await sayfa.waitForFunction(()=>document.querySelector('.canli-durum').textContent.includes('ORA-00904'));
    if(canli){
      await alan('textarea').fill('SELECT LEVEL AS n, CAST(NULL AS NUMBER) AS bos FROM dual CONNECT BY LEVEL <= 101');
      await alan('[type=submit]').click();
      await sayfa.waitForFunction(()=>document.querySelector('.canli-durum').textContent.includes('İlk 100'));
      assert.equal(await alan('tbody tr').count(),100);
      assert.deepEqual(await alan('tbody tr').first().locator('td').allTextContents(),['1','NULL']);
    }
    await sayfa.goto(adres+'#soru-2-1');
    const editor=sayfa.locator('#soru-2-1 .taslak');
    await editor.locator('summary').click();
    const aktar=editor.getByRole('button',{name:'Oracle’a aktar'});
    assert(await aktar.isVisible());
    await editor.locator('textarea').fill('CREATE OR REPLACE PROCEDURE p IS BEGIN NULL; END;');
    assert(!(await aktar.isVisible()));
    await editor.locator('textarea').fill('CREATE OR REPLACE VIEW cevap AS\nSELECT DISTINCT sehir FROM musteri ORDER BY sehir;');
    await aktar.click();
    await alan('textarea').waitFor();
    assert.equal(await alan('textarea').inputValue(),'SELECT DISTINCT sehir FROM musteri ORDER BY sehir;');
    await alan('[type=submit]').click();
    await alan('tbody tr').first().waitFor();
    if(canli){
      // Türkçe sıralamada İ, T harfinden önce gelir.
      const sehirler=await alan('tbody td').allTextContents();
      assert(sehirler.indexOf('İstanbul')<sehirler.indexOf('Trabzon'));
    }
    assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    assert.deepEqual(hatalar,[]);
    console.log(canli?'Tarayıcı akışı gerçek Oracle ile doğrulandı.':'Oracle tarayıcı akışı taklit sonuçlarla doğrulandı.');
  }finally{await tarayici.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
