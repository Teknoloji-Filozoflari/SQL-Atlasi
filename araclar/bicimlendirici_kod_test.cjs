// Tarayıcı ve ek paket istemez: node araclar/bicimlendirici_kod_test.cjs
const assert=require('node:assert/strict');
const vm=require('node:vm');
const {readFileSync,readdirSync}=require('node:fs');
const {resolve}=require('node:path');

const oku=yol=>readFileSync(resolve(__dirname,yol),'utf8');
const sqlFormatter=require('./sayfa/ucuncu-taraf/sql-formatter-15.10.1.min.cjs');
const {sqlBicimle,sqlAyniMi}=vm.runInNewContext(oku('sayfa/bicimlendirici.js')+'\n;({sqlBicimle,sqlAyniMi})',{window:{sqlFormatter}});
const secenek={keywordCase:'upper',tabWidth:2};
const bicimle=(sql,vt)=>sqlBicimle(sql,vt,secenek);
const icerir=(vt,sql,...parcalar)=>{
  const sonuc=bicimle(sql,vt);
  for(const p of parcalar)assert(sonuc.includes(p),vt+': '+p+' yok\n'+sonuc);
};

for(const vt of ['oracle','postgresql','sqlserver','mysql'])
  icerir(vt,'select asıl, t.inşaat, varış from orış t;','asıl','t.inşaat','varış','orış');
icerir('sqlserver','select @değer from #orış;\nGO\nselect 1;','@değer','#orış','\nGO\n');
icerir('oracle','begin for i in 1..10 loop null; end loop; end;\n/\ncreate view v as select 1 from dual;','1 .. 10','\n/\n');
icerir('oracle',"select q'[a\n  'b' ]' from dual","q'[a\n  'b' ]'");
icerir('oracle','select v <=> :a, v <-> :b from t','v <=> :a','v <-> :b');
icerir('oracle','create tablespace t datafile \'a\' size 12M','12M');
icerir('oracle','set serveroutput on\nselect 1 from dual;','set serveroutput on\n');
icerir('mysql',"delimiter //\ncreate procedure p() begin select '//'; end//\ndelimiter ;\ncall p();",'DELIMITER //\n',"'//'",'\n//\n','DELIMITER ;\n');

// Fark yakalanmalı, desteklenmeyen yazımda hatanın yeri kaynağa göre verilmeli.
assert(sqlAyniMi('select a from t','SELECT\n  a\nFROM\n  t','oracle'));
for(const [a,b] of [['1..10','1. .10'],['asıl','AS ıl'],["q'[a]'","q '[a]'"],['a <=> b','a <= > b'],['1;\n/\nselect','1; / select']])
  assert(!sqlAyniMi(a,b,'oracle'),a);
assert.throws(()=>bicimle('select asıl,\n  gelir[4] from dual','oracle'),e=>e.satir===2&&e.sutun===8);

// Derslerdeki her SQL ya anlamı değişmeden biçimlenmeli ya da desteklenmediği söylenmeli.
for(const [vt,dizin,enFazla] of [['oracle','../icerik',26],['postgresql','../postgresql/icerik',0],['sqlserver','../sqlserver/icerik',0],['mysql','../mysql/icerik',0]]){
  let toplam=0,desteklenmeyen=0;
  for(const ad of readdirSync(resolve(__dirname,dizin)).filter(x=>x.endsWith('.md')))
    for(const [,sql] of oku(dizin+'/'+ad).matchAll(/^```sql[^\n]*\n([^]*?)^```/gm)){
      toplam++;
      try{bicimle(sql,vt)}catch(e){
        assert.equal(e.message,'desteklenmiyor',vt+' '+ad+'\n'+sql);
        desteklenmeyen++;
      }
    }
  assert(toplam>100&&desteklenmeyen<=enFazla,vt+': '+desteklenmeyen+' / '+toplam);
  console.log(vt+': '+toplam+' SQL parçası, '+desteklenmeyen+' desteklenmeyen');
}
console.log('Biçimlendirici kod testleri geçti.');
