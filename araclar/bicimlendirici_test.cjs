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
    const uzak=[];
    await p.route('**/*',r=>{
      if(r.request().url()===adres)return r.continue();
      uzak.push(r.request().url());
      return r.abort();
    });
    await p.goto(adres+'#sql-bicimlendirici');
    const panel=p.locator('#sql-bicimlendirici'),alan=s=>panel.locator(s);
    const kaynak=alan('[name=kaynak]'),sonuc=alan('[name=sonuc]'),kopya=alan('.kopya');
    assert(await panel.evaluate(d=>d.open));
    for(const [vt,ifade,parametre] of [
      ['oracle',"q'[select; -- örnek]'",':harf'],
      ['postgresql',"$$select;  -- aynen$$",'$1'],
      ['sqlserver',"N'select;  örnek'",'@id'],
      ['mysql',"'select  as'",'?']
    ]){
      await p.click('.vt-secim [data-vt='+vt+']');
      assert.equal(await alan('[name=lehce]').inputValue(),vt);
      const ad={sqlserver:'[order]',mysql:'`order`'}[vt]||'dual';
      const sql='select '+ifade+' as metin from '+ad+' where id='+parametre+';';
      await kaynak.fill(sql);
      await kaynak.press('Control+Enter');
      const cikti=await sonuc.inputValue();
      assert(cikti.startsWith('SELECT\n  '));
      for(const m of [ifade,ad,parametre])assert(cikti.includes(m));
      assert.equal(await kaynak.inputValue(),sql);
      assert.equal(await kopya.getAttribute('data-metin'),cikti);
    }
    await alan('[name=lehce]').selectOption('oracle');
    await kaynak.fill('begin for i in 1..10 loop null; end loop; end;');
    await alan('[type=submit]').click();
    assert.match(await sonuc.inputValue(),/1 \.\. 10/);
    await kaynak.fill('select gelir[4] from dual');
    await alan('[type=submit]').click();
    assert.equal(await sonuc.inputValue(),'');
    assert.match(await alan('.bicim-durum').innerText(),/sorgun doğru olabilir/);
    await alan('[name=lehce]').selectOption('postgresql');
    await alan('[name=girinti]').selectOption('tab');
    await alan('[name=yazim]').selectOption('lower');
    await kaynak.fill('SELECT id FROM gonderi;');
    await alan('[type=submit]').click();
    assert.match(await sonuc.inputValue(),/^select\n\tid/);
    await kaynak.fill("SELECT 'kapanmayan");
    assert(await kopya.isDisabled());
    await alan('[type=submit]').click();
    assert.match(await alan('.bicim-durum').innerText(),/biçimlendirilemedi/);
    assert.equal(await sonuc.inputValue(),'');
    await alan('.bicim-ornek').click();
    assert.equal(await kaynak.inputValue(),"SELECT 'kapanmayan");
    await kaynak.fill('');
    await alan('.bicim-ornek').click();
    assert.match(await sonuc.inputValue(),/limit/);
    assert(await panel.evaluate(d=>d.scrollWidth<=d.clientWidth+1));
    assert.deepEqual(uzak,[]);
    assert.deepEqual(hatalar,[]);
    console.log('SQL biçimlendirici testleri geçti.');
  }finally{await browser.close()}
}
denetle().catch(e=>{console.error(e);process.exitCode=1});
