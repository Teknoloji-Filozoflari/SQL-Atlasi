const { chromium } = require('playwright');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { pathToFileURL } = require('node:url');
const { resolve } = require('node:path');
const vm = require('node:vm');

const kaynak=readFileSync(resolve(__dirname,'sayfa/sorgu-analizi.js'),'utf8');
const incele=vm.runInNewContext(kaynak+'\nsorguyuIncele');
function konular(vt,sql){
  return Array.from(incele(sql,vt).bulgular,b=>b.ad);
}
assert.deepEqual(konular('oracle',"SELECT q'[WHERE ; ORDER BY]' FROM dual"),[]);
assert.deepEqual(konular('postgresql',"WITH t AS (SELECT * FROM a WHERE id=1 ORDER BY id) SELECT id FROM t LIMIT 1"),
  ['Satır sınırı var, ORDER BY yok']);
assert.deepEqual(konular('postgresql',"SELECT $$ ORDER BY; * -- $$ FROM t LIMIT 1"),
  ['Satır sınırı var, ORDER BY yok']);
assert.deepEqual(konular('postgresql','SELECT COUNT(*) FROM t /* dış /* iç */ yorum */'),[]);
assert.deepEqual(konular('mysql','SELECT `where` FROM t # ORDER BY x\nLIMIT 1'),['Satır sınırı var, ORDER BY yok']);
assert.deepEqual(konular('sqlserver','SELECT DISTINCT TOP (2) * FROM [ORDER BY];'),
  ['Tüm sütunlar seçiliyor','Satır sınırı var, ORDER BY yok']);
assert.deepEqual(konular('sqlserver','SELECT TOP (2) a*b,c FROM t ORDER BY c;'),[]);
assert.deepEqual(konular('sqlserver',';WITH t AS (SELECT 1 AS n) SELECT n FROM t;'),[]);
assert.deepEqual(konular('postgresql','UPDATE a SET b=(SELECT c FROM d WHERE id=1);'),['Dış deyimde WHERE bulunamadı']);
assert.deepEqual(konular('postgresql','DELETE FROM a WHERE id IN (SELECT id FROM b);'),[]);
assert.deepEqual(konular('oracle',"SELECT id FROM a WHERE ad LIKE '%x' ESCAPE '%';"),[]);
assert.deepEqual(konular('oracle','SELECT id FROM a UNION SELECT id FROM b;'),['UNION yinelenen satırları eler']);
assert.deepEqual(konular('mysql','SELECT id FROM a UNION ALL SELECT id FROM b;'),[]);
assert.throws(()=>incele('SELECT 1; SELECT 2;','oracle'),/tek bir SQL deyimi/);
assert.throws(()=>incele('SELECT 1\nGO\nSELECT 2','sqlserver'),/GO ile/);
assert.throws(()=>incele('SELECT 1 /* yorum','mysql'),/Kapanmamış/);
assert.throws(()=>incele('WITH t AS (SELECT 1 AS id) INSERT INTO a SELECT id FROM t','postgresql'),/SELECT, UPDATE ve DELETE/);
assert.throws(()=>incele('CREATE TABLE x (id INT)','oracle'),/SELECT, UPDATE ve DELETE/);
assert.throws(()=>incele('SELECT id FROM x /*! LIMIT 1 */','mysql'),/çalıştırılabilir yorum/);

async function tarayiciTesti(){
  const tarayici=await chromium.launch({executablePath:process.env.ATLAS_CHROMIUM,channel:process.env.ATLAS_TARAYICI});
  try{
    const sayfa=await tarayici.newPage({viewport:{width:375,height:810}});
    const hatalar=[];
    sayfa.on('pageerror',e=>hatalar.push(e.message));
    const adres=process.env.ATLAS_TEST_URL||pathToFileURL(resolve(__dirname,'../index.html')).href;
    await sayfa.goto(adres+'#sorgu-analizi');
    const panel=sayfa.locator('#sorgu-analizi'),alan=s=>panel.locator(s);
    const metin=alan('textarea'),bulgular=alan('.analiz-bulgular li');
    assert(await panel.evaluate(p=>p.open));
    for(const vt of ['oracle','postgresql','sqlserver','mysql']){
      await sayfa.click('.vt-secim [data-vt='+vt+']');
      assert.equal(await alan('select').inputValue(),vt);
      await metin.fill('');
      await alan('.analiz-ornek').click();
      assert.equal(await bulgular.count(),3);
      const href='#'+(vt==='oracle'?'':vt+'-')+'bolum-2';
      assert.equal(await bulgular.first().locator('a').getAttribute('href'),href);
      await metin.fill("UPDATE musteri\nSET ad='WHERE';");
      assert.equal(await bulgular.count(),0);
      await alan('[type=submit]').click();
      assert.equal(await bulgular.count(),1);
      assert.match(await bulgular.first().innerText(),/Satır 1/);
      assert(await panel.evaluate(p=>p.scrollWidth<=p.clientWidth+1));
    }
    assert.deepEqual(hatalar,[]);
    console.log('SQL sorgu analizi testleri geçti.');
  }finally{await tarayici.close()}
}
tarayiciTesti().catch(e=>{console.error(e);process.exitCode=1});
