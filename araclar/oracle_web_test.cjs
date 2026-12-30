const { chromium } = require('playwright');
const assert = require('node:assert/strict');

async function denetle(){
  const tarayici=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const sayfa=await tarayici.newPage({viewport:{width:375,height:810}});
    const hatalar=[];
    sayfa.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL;
    await sayfa.goto(adres+'#canli-oracle');
    const panel=sayfa.locator('#canli-oracle'),alan=s=>panel.locator(s);
    assert(await panel.evaluate(d=>d.open));
    assert.equal(await alan('.canli-kurulum a').getAttribute('href'),'#bolum-0');
    await alan('[type=submit]').click();
    await alan('tbody tr').waitFor();
    assert.deepEqual(await alan('tbody td').allTextContents(),['60','NULL']);
    await alan('textarea').fill('SELECT olmayan_sutun FROM gonderi;');
    assert(!(await alan('.canli-sonuc').isVisible()));
    await alan('[type=submit]').click();
    await sayfa.waitForFunction(()=>document.querySelector('.canli-durum').textContent.includes('ORA-00904'));
    await sayfa.goto(adres+'#soru-2-1');
    const editor=sayfa.locator('#soru-2-1 .taslak');
    await editor.locator('summary').click();
    await editor.locator('textarea').fill('SELECT * FROM gonderi;');
    await editor.getByRole('button',{name:'Oracle’a aktar'}).click();
    await alan('textarea').waitFor();
    assert.equal(await alan('textarea').inputValue(),'SELECT * FROM gonderi;');
    assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    assert.deepEqual(hatalar,[]);
    console.log('Canlı Oracle tarayıcı akışı taklit sonuçlarla test edildi.');
  }finally{await tarayici.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
