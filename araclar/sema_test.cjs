// Sayfayı ürettikten sonra Playwright ile: node araclar/sema_test.cjs
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');

async function denetle(){
  const browser=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const p=await browser.newPage({viewport:{width:375,height:820}});
    const hatalar=[];
    p.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href;
    await p.goto(adres+'#tablo-haritasi');
    const panel=p.locator('#tablo-haritasi'),alan=s=>panel.locator(s);
    assert(await panel.evaluate(d=>d.open));
    const arama=alan('.sema-ara'),sorgu=alan('.sema-join pre');
    for(const vt of ['oracle','postgresql','sqlserver','mysql']){
      await p.click('.vt-secim [data-vt='+vt+']');
      assert.match(await alan('.sema-sayac').innerText(),/^8 \/ 8 tablo · 11 ilişki$/);
      assert.match(await alan('.sema-kart tbody').innerText(),/gonderi_id[\s\S]*PK/);
      await alan('.sema-baglar li>button').filter({hasText:'gonderi.kurye_id'}).click();
      assert.match(await sorgu.textContent(),/INNER JOIN calisan b\n  ON a.kurye_id = b.calisan_id;/);
      await alan('.sema-join select').selectOption('LEFT JOIN');
      await alan('.sema-yon').click();
      assert.match(await sorgu.textContent(),/FROM calisan a\nLEFT JOIN gonderi b\n  ON a.calisan_id = b.kurye_id;/);
      assert.match(await alan('.sema-join-aciklama').innerText(),/NULL olabilir.*calisan/);
      assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
      await arama.fill('bilinmeyen_sutun');
      assert.equal(await alan('.sema-tablolar button').count(),0);
      assert(!(await alan('.sema-join').isVisible()));
      await arama.fill('desi_alt');
      assert.equal(await alan('.sema-kart h3').innerText(),'tarife');
      assert.equal(await alan('.sema-kart tr').filter({hasText:'PK'}).count(),2);
    }
    await p.click('.vt-secim [data-vt=oracle]');
    await alan('.sema-kume').selectOption('personel');
    assert.match(await alan('.sema-sayac').innerText(),/^23 \/ 23 tablo · 27 ilişki$/);
    assert.equal(await alan('.sema-ders').getAttribute('href'),'#bolum-71');
    await arama.fill('ust_birim_id');
    const self=alan('.sema-baglar button').filter({hasText:'ik_birim.ust_birim_id'});
    assert.equal(await self.count(),1);
    await self.click();
    assert.match(await sorgu.textContent(),/FROM ik_birim a\nINNER JOIN ik_birim b\n  ON a.ust_birim_id = b.birim_id;/);
    await alan('.sema-baglar').getByText('ik_atama tablosunu aç',{exact:true}).click();
    assert.equal(await alan('.sema-kart h3').innerText(),'ik_atama');
    await p.click('.vt-secim [data-vt=mysql]');
    assert.equal(await alan('.sema-kume option').count(),1);
    await p.click('.vt-secim [data-vt=oracle]');
    assert.equal(await alan('.sema-kume').inputValue(),'personel');
    assert.deepEqual(hatalar,[]);
    console.log('Tablo ilişki haritası testleri geçti.');
  }finally{await browser.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
