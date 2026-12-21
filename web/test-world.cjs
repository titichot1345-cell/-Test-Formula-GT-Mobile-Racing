const assert=require('node:assert/strict'), vm=require('node:vm'), fs=require('node:fs');
const html=fs.readFileSync(__dirname+'/index.html','utf8');
const rows=JSON.parse(html.match(/const trackList=(.*?)\/\/ GENERATED/)[1].trim().slice(0,-1));
const s=html.split('<script>')[1].split('</script>')[0];
const core=s.slice(s.indexOf('const points='),s.indexOf('const el='));
assert.equal(new Set(rows.map(r=>r.id)).size,24);
for(const row of rows){
 const world={window:{selectedCircuit:row.id==='SPA'?null:row},c:{getContext:()=>({})},assert};
 vm.runInNewContext(core+`
 buildGuide(1);
 assert.deepEqual(pos(0),pos(L));
 assert.equal(L,${row.m});
 for(let t=0;t<L;t++)assert.ok(Number.isFinite(guideOffset(t)+curvatureAt(t)+angle(t)+guideV2[guideIndex(t)]));
 assert.ok(0<S1&&S1<S2&&S2<L);
 `,world);
 console.log('PASS',row.id,row.m);
}
