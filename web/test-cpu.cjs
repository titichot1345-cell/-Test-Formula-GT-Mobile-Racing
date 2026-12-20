// Check actual software renderer projections without a browser or GPU.
const fs=require('node:fs'),vm=require('node:vm'),assert=require('node:assert/strict');
const file=name=>fs.readFileSync(require('path').join(__dirname,name),'utf8');
const source=file('index.html').split('<script>')[1].split('</script>')[0];
let paths=0;
function check(...coords){assert(coords.every(Number.isFinite));paths++}
const ctx={stroke(){},save(){},restore(){},ellipse:check,arc:check,moveTo:check,lineTo:check,fillRect:check,beginPath(){},closePath(){},fill(){},createLinearGradient(){return {addColorStop(){}}}};
const world=vm.createContext({window:{},g:ctx,W:852,H:393,d:0,x:0,v:40,turn:.1});
vm.runInContext(source.slice(source.indexOf('const points='),source.indexOf('const g=c.'))+';const L=7004,D=[0];'+source.slice(source.indexOf('const barrier='),source.indexOf('const el='))+';function rect(col,...p){g.fillStyle=col;g.fillRect(...p)}function poly(col,...p){g.lineTo(...p)}',world);
vm.runInContext(file('cpu3d.js'),world);
vm.runInContext('buildGuide(1)',world);
const guide=vm.runInContext(`Array.from({length:L},(_,i)=>[
 guideOffset(i),guideOffset(i+L),guideTone(i,0),guideTone(i,65),
 guideV2[guideIndex(i)]-guideV2[guideIndex(i+4)]
])`,world);
assert(guide.every(([x,wrap,slow,,drop])=>Math.abs(x)<3.66&&x===wrap&&slow===0&&drop<=192.01));
assert.deepEqual([...new Set(guide.map(row=>row[3]))].sort(),[0,1,2]);
assert(guide.some(([x])=>x>2)&&guide.some(([x])=>x< -2));
assert(vm.runInContext('guideOffset(-1)===guideOffset(L-1)',world));
assert(vm.runInContext('const normal=guideV2.slice();buildGuide(.5);guideV2.every((v,i)=>v<=normal[i])&&guideV2.some((v,i)=>v<normal[i])',world));
vm.runInContext('buildGuide(1)',world);
world.window.showLine=true;
console.log('PASS Spa guide bounds, seam, brake calibration and three speed cues');
for(let view=0;view<3;view++)for(let dist of [0,5,219,917,1100,2250,3980,4980,6800,7003.9]){
 world.window.viewMode=view;world.d=dist;world.x=dist%3-1;paths=0;world.window.softwareSpa();assert(paths>1200)
}
console.log('PASS 30 software 3D views across the circuit with finite projected coordinates');

// Validate all generated tree positions against every metre of track.
const trees=vm.runInContext('treeOK.flatMap((row,i)=>row.flatMap((ok,j)=>ok?[at(i*4,(j*2-1)*(24+3*Math.sin(i*7)))]:[]))',world);
const roadPoints=vm.runInContext('route',world);
function verify(list,name){
 let min=Infinity;
 for(const [u,w,r=0] of list){
  let sq=Infinity;
  for(let i=0;i<roadPoints.length;i++){
   const p=roadPoints[i],du=p[0]-u,dw=p[1]-w;
   sq=Math.min(sq,du*du+dw*dw)
  }
  min=Math.min(min,Math.sqrt(sq)-r)
 }
 assert(list.length>1000&&min>14);
 console.log('PASS',name,list.length,'trees, min clearance',min.toFixed(2),'m')
}
verify(trees.map(p=>[p[0],p[1],3.9]),'CPU');
const gl=file('spa3d.js');
const candidates=vm.runInContext('(()=>{const vec=(x,y,z)=>({x,y,z}),result=[];'+gl.slice(gl.indexOf('const profile='),gl.indexOf('const side='))+gl.slice(gl.indexOf('let seed='),gl.indexOf('const treeCount='))+'const treeCount=2600;'+gl.slice(gl.indexOf('let planted='),gl.indexOf(' const soil='))+'result.push([base.x,base.z,crownReach]);rand();planted++}return result})()',world);
verify(candidates,'WebGL');
const terrain=vm.runInContext('('+gl.slice(gl.indexOf('function valley('),gl.indexOf('const floorData='))+')',world);
const samples=roadPoints.filter((_,i)=>i%2===0);
const valleyFloor=terrain(samples.map(([x,z,y])=>({x,y,z})),samples.map(([, , ,x,z])=>({x,z})));
assert(valleyFloor.y.every(Number.isFinite));
let gap=Infinity,maxGap=-Infinity;const gaps=[];
for(const [u,w,h,s,t] of roadPoints){
 for(let q=-14;q<=14;q+=2){
  const clearance=h-valleyFloor.ground(u+s*q,w+t*q);gaps.push(clearance);
  gap=Math.min(gap,clearance);maxGap=Math.max(maxGap,clearance)
 }
}
assert(gap>1.7,'terrain crosses or nearly touches track');
assert(maxGap<6.5,'terrain is too far below the road');
gaps.sort((a,b)=>a-b);const p95=gaps[Math.floor(gaps.length*.95)];assert(p95<4);
console.log('PASS road corridor terrain clearance at',gaps.length,'points: min',gap.toFixed(2),'max',maxGap.toFixed(2),'p95',p95.toFixed(2),'m');

// The lower centre of the road must reach the bottom of the frame even
// when the near plane cuts a tile. Check actual asphalt paths before the car.
let bottom=0,vertices=[];
ctx.beginPath=()=>{vertices=[]};
ctx.moveTo=ctx.lineTo=(u,w)=>{check(u,w);vertices.push([u,w])};
ctx.fill=()=>{
 if(!['#454b4f','#43484d'].includes(ctx.fillStyle))return;
 for(let i=0;i<vertices.length;i++){
  const [u,w]=vertices[i],[U,W]=vertices[(i+1)%vertices.length],centre=world.W/2;
  if((u<=centre)!==(U<=centre))bottom=Math.max(bottom,w+(W-w)*(centre-u)/(U-u))
 }
};
let misses=0,frames=0;
for(const view of [0,1,2])for(const base of [40,220,920,1100,3980,7000])for(let phase=0;phase<4;phase+=.25){
 Object.assign(world,{d:base+phase,x:0});world.window.viewMode=view;
 bottom=0;world.window.softwareSpa();frames++;
 if(bottom<world.H-1)misses++
}
console.log('Road gaps at bottom of viewport:',misses,'/',frames);
assert.equal(misses,0);

// On an uphill camera, every visible tree root must be on the projected
// grass, not suspended against the sky. Inspect actual Canvas paths.
let outline=null,roots=0,unsupported=0;
const asphaltFill=ctx.fill;
ctx.fill=()=>{
 if(ctx.fillStyle==='#638346'&&vertices.length===Math.ceil(world.W/4)+3)outline=vertices.slice(1,-1);
 asphaltFill()
};
ctx.fillRect=(u,y,w,h)=>{
 check(u,y,w,h);
 if(ctx.fillStyle!=='#423f30')return;
 const x=u+w*.5,baseY=y+h;
 if(x<0||x>world.W||baseY<0||baseY>world.H)return;
 assert(outline&&outline.length===Math.ceil(world.W/4)+1);
 const i=Math.min(outline.length-2,Math.floor(x/4)),a=outline[i],b=outline[i+1];
 const turf=a[1]+(b[1]-a[1])*(x-a[0])/(b[0]-a[0]);
 roots++;
 if(baseY<turf-1)unsupported++
};
for(const view of [0,1,2])for(const d of [0,240,710,900,1015,1100,1800,2460,3100,3980,4980,6700,7003])for(const x of [-7,0,7]){
 Object.assign(world,{d,x});world.window.viewMode=view;outline=null;
 world.window.softwareSpa();assert(outline&&outline.every(p=>p.every(Number.isFinite)))
}
console.log('Visible CPU tree roots above the terrain:',unsupported,'/',roots);
assert(roots>1000);assert.equal(unsupported,0);
ctx.fill=asphaltFill;ctx.fillRect=check;

// Both renderers consume these shared circuit coordinates.
const {brakeMarkers,trackDetails}=vm.runInContext('({brakeMarkers,trackDetails})',world);
assert.equal(new Set(brakeMarkers.map(m=>m.entry)).size,6);
for(const entry of new Set(brakeMarkers.map(m=>m.entry))){
 assert.deepEqual(Array.from(brakeMarkers.filter(m=>m.entry===entry),m=>entry-m.t),[150,100,50])
}
let grid=0;
for(const [key,tiles] of trackDetails){
 assert(key>=0 && key<7004/4);
 for(const [color,points] of tiles){
  assert.equal(points.length,4);
  assert(points.every(p=>p.length===3 && p.every(Number.isFinite)));
  if(color==='#fcfcf5')grid++;
 }
}
assert.equal(grid,20*3);
console.log('PASS Spa circuit geometry, 20 grid slots and six sets of distance boards');

// The eye, look target and car must cross metre boundaries smoothly off-centre.
const worst=vm.runInContext(`(()=>{
 let jump=0,where=0;
 for(let i=0;i<L;i++)for(const lateral of [-6,6]){
  const a=at(i-.0001,lateral),b=at(i+.0001,lateral);
  const delta=Math.hypot(a[0]-b[0],a[1]-b[1]);
  if(delta>jump){jump=delta;where=i}
 }
 return {jump,where}
})()`,world);
console.log('Max offset displacement over 0.2 mm of travel (m)',worst);
assert(worst.jump<.001,'offset camera jumped at a metre boundary');

// The separate sound-test road must retain the same projection on
// either side of a gantry, the Spa finish distance and long runs.
const straight=vm.createContext({window:{location:{search:'?mode=engine&v=1'}},g:ctx,W:852,H:393,d:0,x:0,v:90,turn:0});
ctx.fillText=(text,...coords)=>check(...coords);
vm.runInContext(source.slice(source.indexOf('const points='),source.indexOf('const g=c.'))+';const L=7004,D=[0];'+source.slice(source.indexOf('const barrier='),source.indexOf('const el='))+';function rect(col,...p){g.fillRect(...p)}function poly(col,...p){g.lineTo(...p)}',straight);
vm.runInContext(file('cpu3d.js'),straight);
for(const view of [0,1,2])for(const distance of [0,238,245,250,258,7003.99,7004.01,15000,100000.5]){
 straight.window.viewMode=view;straight.d=distance;paths=0;
 straight.window.softwareSpa();
 assert(paths>1000);
 assert.equal(vm.runInContext('at(d,0)[0]',straight),distance);
 assert.equal(vm.runInContext('height(d)+Math.abs(curvatureAt(d))',straight),0);
}
console.log('PASS straight-road projections for all three cameras to 100 km');

// Culling must only change batching, never terrain topology or edge normals.
const terrainTiles=vm.runInContext('('+gl.slice(gl.indexOf('function* terrainTiles('),gl.indexOf('\n{\n const {nx,nz'))+')',world);
{
 const nx=70,nz=67,points=[],normals=[];
 for(let z=0;z<nz;z++)for(let x=0;x<nx;x++){
  points.push(x,Math.sin(x*.1)*Math.cos(z*.1),z);
  normals.push(x*.01,1,z*.01)
 }
 const seen=new Set();
 for(const tile of terrainTiles(nx,nz,points,normals,32)){
  assert(tile.xyz.length<=33*33*3&&tile.xyz.length===tile.normals.length);
  for(let i=0;i<tile.xyz.length;i+=3){
   const k=(tile.xyz[i+2]*nx+tile.xyz[i])*3;
   assert.deepEqual(Array.from(tile.xyz.slice(i,i+3)),points.slice(k,k+3));
   assert.deepEqual(Array.from(tile.normals.slice(i,i+3)),normals.slice(k,k+3))
  }
  for(let i=0;i<tile.indices.length;i+=6){
   const ids=Array.from(tile.indices.slice(i,i+6),v=>v*3);
   const x=tile.xyz[ids[0]],z=tile.xyz[ids[0]+2],key=z*nx+x;
   assert(!seen.has(key));seen.add(key);
   assert.deepEqual(ids.map(k=>[tile.xyz[k],tile.xyz[k+2]]),
    [[x,z],[x,z+1],[x+1,z],[x,z+1],[x+1,z+1],[x+1,z]])
  }
 }
 assert.equal(seen.size,(nx-1)*(nz-1))
}
console.log('PASS terrain tiles preserve every cell, diagonal and shared normal');

// Verify all track sections contain finite positions and matching colors.
// Every band, bank and detail contributes its original two triangles.
const chunks=vm.runInContext(`(()=>{
 const T={Color:class {constructor(){this.r=this.g=this.b=1}}},vec=(x,y,z)=>({x,y,z});
 ${gl.slice(gl.indexOf('const profile='),gl.indexOf('const colors='))}
 ${gl.slice(gl.indexOf('const sectionLength='),gl.indexOf('function valley('))}
 ${gl.slice(gl.indexOf('function valley('),gl.indexOf('function* terrainTiles('))}
 ${gl.slice(gl.indexOf('function makeBankSurface('),gl.indexOf('const asphalt='))}
 return {N,details:[...trackDetails.values()].reduce((n,a)=>n+a.length,0),
   chunks:[...trackChunks].map(([i,c])=>({i,n:c.xyz.length/9,valid:c.xyz.length===c.rgb.length&&c.xyz.every(Number.isFinite)&&c.rgb.every(Number.isFinite)}))}
})()`,world);
assert(chunks.chunks.every(c=>c.valid&&c.n>0&&Number.isInteger(c.n)));
assert.equal(chunks.chunks.length,Math.ceil(7004/160));
assert.equal(chunks.chunks.reduce((sum,c)=>sum+c.n,0),38*chunks.N+2*chunks.details);
console.log('PASS track sections retain all original geometry');

// The probe must select the top of overlapping bank/floor triangles and
// include their shared edges, including negative coordinates and tile seams.
const makeBankSurface=vm.runInContext('('+gl.slice(gl.indexOf('function makeBankSurface('),gl.indexOf('const bankSurface='))+')',world);
{
 const s=makeBankSurface(()=>2);
 s.add([-32,5,0],[32,9,0],[-32,5,32]);
 s.add([32,9,0],[32,9,32],[-32,5,32]);
 s.add([-16,11,0],[16,11,0],[0,11,32]);
 assert.equal(s.height(-32,8),5);assert.equal(s.height(32,32),9);
 assert.equal(s.height(0,16),11);assert.equal(s.height(24,16),8.5);
 assert.equal(s.height(34,16),2);s.clear();assert.equal(s.height(0,16),2)
}
console.log('PASS uppermost bank height across triangle seams and overlaps');

// Execute the real planting and batching code with lightweight mesh stubs.
// This checks that every deterministic tree has exactly one crown/trunk,
// remains in its original position, and is assigned to a spatial tile.
const forestBatches=vm.runInContext(`(()=>{
 class V {constructor(x=0,y=0,z=0){this.set(x,y,z)}set(x,y,z){Object.assign(this,{x,y,z});return this}copy(v){return this.set(v.x,v.y,v.z)}}
 class Transform {constructor(){this.position=new V();this.rotation=new V();this.scale=new V()}updateMatrix(){const pos={...this.position},scale={...this.scale};this.matrix={clone:()=>({pos,scale})}}}
 class Mesh {constructor(geo,mat,count){this.count=count;this.matrices=[];this.colors=[];this.instanceMatrix={};this.instanceColor={}}setMatrixAt(i,m){this.matrices[i]=m}setColorAt(i,c){this.colors[i]=c}computeBoundingSphere(){this.bounded=true}}
 const T={Color:class{constructor(value){this.value=value}},Object3D:Transform,InstancedMesh:Mesh,ConeGeometry:class{},CylinderGeometry:class{}};
 const vec=(x,y,z)=>new V(x,y,z),mat=x=>x,batches=[],scene={add(...meshes){batches.push(meshes)}};
 ${gl.slice(gl.indexOf('const profile='),gl.indexOf('const colors='))}
 ${gl.slice(gl.indexOf('const sectionLength='),gl.indexOf('function valley('))}
 ${gl.slice(gl.indexOf('function valley('),gl.indexOf('function* terrainTiles('))}
 ${gl.slice(gl.indexOf('function makeBankSurface('),gl.indexOf('const asphalt='))}
 ${gl.slice(gl.indexOf('let seed='),gl.indexOf('bankSurface.clear();'))}
 return batches.map(([c,t])=>({key:c.name.split(' ')[1],cc:c.count,tc:t.count,bounded:c.bounded&&t.bounded,
  trees:c.matrices.map((m,i)=>({c:m.pos,crown:m.scale,t:t.matrices[i].pos,scale:t.matrices[i].scale,color:c.colors[i].value,soil:bankSurface.height(m.pos.x,m.pos.z),floor:floorData.ground(m.pos.x,m.pos.z),key:forestTileKey(m.pos.x,m.pos.z)}))}))
})()`,world);
assert(forestBatches.length>=10 && forestBatches.length<100);
assert.equal(new Set(forestBatches.map(b=>b.key)).size,forestBatches.length);
assert(forestBatches.every(b=>b.bounded&&b.cc===b.tc&&b.cc===b.trees.length&&b.cc<400));
const batchedTrees=forestBatches.flatMap(b=>{
 assert(b.trees.every(t=>t.key===b.key&&t.c.x===t.t.x&&t.c.z===t.t.z&&Math.abs(t.t.y-t.scale.y*.5-t.soil+1)<1e-6&&Math.abs(t.t.y+t.scale.y*.5-t.c.y+t.crown.y*.5)<1e-6&&Math.abs(t.scale.y-(t.scale.x/.13-t.crown.y+1))<1e-6&&Number.isFinite(t.color)));
 return b.trees.map(t=>[t.c.x,t.c.z].join(','))
});
assert.deepEqual(Array.from(batchedTrees).sort(),Array.from(candidates,t=>[t[0],t[1]].join(',')).sort());
const raised=forestBatches.flatMap(b=>b.trees).filter(t=>t.soil>t.floor+.01);
assert(raised.length>0,'no trees on bank surface exercised');
console.log('PASS all '+batchedTrees.length+' trees retain positions and ground contact in '+forestBatches.length+' bounded tiles');
console.log('PASS',raised.length,'trees grounded on raised banks with unstretched trunks');

// Mobile WebGL resolution should react only to sustained frame pressure,
// stay inside device limits and recover more slowly than it degrades.
const adaptiveResolution=vm.runInContext('('+gl.slice(gl.indexOf('function adaptiveResolution('),gl.indexOf('\nconst sky='))+')',world);
{
 let state={scale:1.5,pressure:0,changed:false},changes=0;
 for(let i=0;i<44;i++){state=adaptiveResolution(state.scale,.034,state.pressure,.75,1.5);changes+=state.changed}
 assert.equal(state.scale,1.5);assert.equal(changes,0);
 state=adaptiveResolution(state.scale,.034,state.pressure,.75,1.5);assert.equal(state.scale,1.25);assert(state.changed);
 for(let i=0;i<135;i++)state=adaptiveResolution(state.scale,.034,state.pressure,.75,1.5);
 assert.equal(state.scale,.75);
 for(let i=0;i<224;i++)state=adaptiveResolution(state.scale,.016,state.pressure,.75,1.5);
 assert.equal(state.scale,.75);
 state=adaptiveResolution(state.scale,.016,state.pressure,.75,1.5);assert.equal(state.scale,1);assert(state.changed);
 for(let i=0;i<400;i++)state=adaptiveResolution(state.scale,.016,state.pressure,.75,1.3);
 assert.equal(state.scale,1.3);
}
console.log('PASS adaptive WebGL resolution degrades and recovers within device bounds');

// Chase views should lag sideways movement while cockpit view remains locked
// to the car. This keeps slides readable without making first-person steering
// feel disconnected.
const cameraMatch=gl.match(/function cameraLateralOffset\([^}]+\}/);
assert(cameraMatch,'camera lateral offset helper missing');
const cameraLateralOffset=vm.runInContext('('+cameraMatch[0]+')',world);
assert.equal(cameraLateralOffset(1,2.4,.35),2.4);
assert.equal(cameraLateralOffset(0,2.4,.35),2.05);
assert.equal(cameraLateralOffset(2,-1.8,-.25),-1.55);
assert(gl.includes('cameraLateralOffset(view,x,window.camLag||0)'),'camera lag is not connected to the WebGL camera');
console.log('PASS chase cameras retain lateral inertia while cockpit stays attached');
