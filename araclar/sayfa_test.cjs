// Playwright kurulu bir ortamda: node araclar/sayfa_test.cjs
const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const { readFile } = require('node:fs/promises');

async function denetle() {
  const browser = await chromium.launch({ channel: process.env.ATLAS_TARAYICI || undefined });
  try {
    const p = await browser.newPage();
    const hatalar = [];
    p.on('pageerror', e => hatalar.push(e.message));
    p.setDefaultTimeout(6000);
    const adres = pathToFileURL(resolve(__dirname, '../index.html')).href;
    await p.goto(adres);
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
      assert.equal(await p.locator('#defter li').count(), 0);
      assert.equal(await p.isVisible('#oracle-arac'), false);
    }
    await p.click('.vt-secim [data-vt=oracle]');
    await p.click('#rehber > summary');
    await p.fill('#rehber input', 'ora-00904');
    assert.equal(await p.locator('.eslesmeler a').count(), 1);
    await p.fill('#rehber input', 'NVL');
    assert.equal(await p.locator('.eslesmeler pre').count(), 1);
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
      assert(await p.evaluate(()=>[...document.querySelectorAll('#oracle-arac a[href],.rota a')].every(a=>a.hash&&document.querySelector(a.hash))));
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
    await editor.fill(sql);
    const indirme = p.waitForEvent('download');
    await p.click('#soru-11-2 .taslak button:last-child');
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
