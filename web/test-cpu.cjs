// Check actual software renderer projections without a browser or GPU.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const file=name=>fs.readFileSync(require('path').join(__dirname,name),'utf8');
const source=file('index.html').split('<script>')[1].split('</script>')[0];
let paths=0;
function check(...coords){assert(coords.every(Number.isFinite));paths++}
const ctx={save(){},restore(){},ellipse:check,arc:check,moveTo:check,lineTo:check,fillRect:check,beginPath(){},closePath(){},fill(){},createLinearGradient(){return {addColorStop(){}}}};
const world=vm.createContext({window:{},g:ctx,W:852,H:393,d:0,x:0,v:40,turn:.1});
vm.runInContext(source.slice(source.indexOf('const points='),source.indexOf('const g=c.'))+';const L=7004,D=[0];'+source.slice(source.indexOf('points.slice(1)'),source.indexOf('const el='))+';function rect(col,...p){g.fillRect(...p)}function poly(col,...p){g.lineTo(...p)}',world);
vm.runInContext(file('cpu3d.js'),world);
for(let view=0;view<3;view++)for(let dist of [0,5,219,917,1100,2250,3980,4980,6800,7003.9]){
 world.window.viewMode=view;world.d=dist;world.x=dist%3-1;paths=0;world.window.softwareSpa();assert(paths>1200)
}
console.log('PASS 30 software 3D views across the circuit with finite projected coordinates');
