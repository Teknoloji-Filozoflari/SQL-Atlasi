// Sayfayı ürettikten sonra Playwright ile: node araclar/ilerleme_test.cjs
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');

async function denetle(){
  const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const p=await browser.newPage({viewport:{width:360,height:800}});
    const hatalar=[];
    p.on('pageerror',e=>hatalar.push(e.message));
    await p.clock.install({time:new Date(2026,2,8,23,58)});
    await p.addInitScript(()=>{
      if(!localStorage.getItem('sql-atlasi'))localStorage.setItem('sql-atlasi',JSON.stringify({cozulen:{'2.1':1}}));
      if(!localStorage.getItem('sql-atlasi-mulakat-v1-oracle'))localStorage.setItem('sql-atlasi-mulakat-v1-oracle',JSON.stringify({tekrar:[],dogru:[1,2],deneme:null}));
    });
    const adres=process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href;
    await p.goto(adres);
    const panel=p.locator('#kisisel-ilerleme');
    const alan=s=>panel.locator('.ip-'+s);
    const sayi=async (s,m)=>assert.match(await alan(s).textContent(),m);
    const sec=vt=>p.click('.vt-secim [data-vt='+vt+']');
    const isaretle=async id=>{
      await p.goto(adres+'#soru-'+id);
      const kutu=p.locator('#soru-'+id+' .cozdum input');
      await kutu.check();
      await kutu.uncheck();
      await kutu.check();
      await p.goto(adres+'#kisisel-ilerleme');
    };
    await sayi('xp',/^20 XP/);
    await sayi('seri',/^0 gün/);
    assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    await isaretle('2-2');
    await sayi('xp',/^30 XP/);
    await sayi('seri',/^1 gün/);
    assert.match(await alan('gorevler').locator('li').first().innerText(),/1\/3/);
    await sec('mysql');
    await sayi('xp',/^0 XP/);
    await sayi('seri',/^0 gün/);
    await sec('oracle');
    await p.clock.fastForward(180000);
    await sayi('seri',/^1 gün/);
    assert.match(await alan('gorevler').locator('li').first().innerText(),/0\/3/);
    await isaretle('2-3');
    await sayi('seri',/^2 gün/);
    await alan('tekrar').click();
    const mulakat=p.locator('#mulakat');
    assert(await mulakat.evaluate(e=>e.open));
    await mulakat.locator('.m-basla').click();
    await mulakat.locator('.m-yanitlar button').first().click();
    await mulakat.locator('.m-bitir').click();
    await mulakat.locator('.m-evet').click();
    assert.match(await alan('gorevler').locator('li').last().innerText(),/1\/1/);
    await p.reload();
    await sayi('seri',/^2 gün/);
    await p.clock.fastForward(2*86400000);
    await sayi('seri',/^0 gün/);
    assert.deepEqual(hatalar,[]);
    console.log('Kişisel ilerleme testleri geçti.');
  }finally{await browser.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
