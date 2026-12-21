import {createPicker,readCar} from './garage.js';
import * as T from 'three';
const scene=new T.Scene(),cam=new T.PerspectiveCamera(58,1,.08,850),renderer=new T.WebGLRenderer({antialias:true,alpha:true});
const surface=renderer.domElement;
surface.style.pointerEvents='none';
c.before(surface);
renderer.toneMapping=T.ACESFilmicToneMapping;renderer.toneMappingExposure=1.12;
const maxPixelRatio=Math.min(1.5,window.devicePixelRatio||1),minPixelRatio=Math.min(maxPixelRatio,.75);
let pixelRatio=maxPixelRatio,resolutionPressure=0;
renderer.setPixelRatio(pixelRatio);window.spaPixelRatio=pixelRatio;
// Lower GPU fill-rate after sustained slow frames and recover quality only
// after a longer stable period. Quarter-step changes avoid visible pumping.
function adaptiveResolution(scale,frameSeconds,pressure,low=.75,high=1.5){
 if(frameSeconds>.024)pressure=Math.min(60,pressure+1);
 else if(frameSeconds<.019)pressure=Math.max(-180,pressure-1);
 else pressure*=.98;
 let changed=false;
 if(pressure>=45&&scale>low){scale=Math.max(low,Math.round((scale-.25)*4)/4);pressure=0;changed=true}
 else if(pressure<=-180&&scale<high){scale=Math.min(high,Math.round((scale+.25)*4)/4);pressure=0;changed=true}
 return {scale,pressure,changed}
}
const sky=new T.Mesh(new T.SphereGeometry(650,36,20),new T.ShaderMaterial({side:T.BackSide,depthWrite:false,
vertexShader:'varying vec3 dir;void main(){dir=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
fragmentShader:'varying vec3 dir;void main(){vec3 p=normalize(dir);float sunlight=pow(max(dot(p,normalize(vec3(.4,.42,-.6))),0.),32.);gl_FragColor=vec4(mix(vec3(.85,.9,.93),vec3(.13,.42,.73),smoothstep(0.,.8,p.y))+vec3(.41,.32,.2)*sunlight,1.);}' }));
// A chase camera should retain a little lateral inertia when the rear steps
// out. Cockpit view stays rigidly attached so steering remains predictable.
function cameraLateralOffset(view,lateral,lag){
 return view===1?lateral:lateral-lag
}
scene.add(sky);
scene.background=new T.Color(0x9ecbec);
scene.fog=new T.FogExp2(0xb2cdd9,.0028);
const sun=new T.DirectionalLight(0xfff3dc,2.3);sun.position.set(25,55,-18);
scene.add(sun,new T.HemisphereLight(0xf4faff,0x8c9876,1.65));
const vec=(...a)=>new T.Vector3(...a);
// Height shape is illustrative. Span 102.2 m, high near T7, low near T15.
const profile=[[0,48],[240,53],[900,12],[1170,49],[2100,98],[2460,102.2],[3100,66],[3800,37],[4440,28],[5000,0],[5500,9],[6200,35],[6700,46],[7004,48]];
function elev(t){
 if(typeof window!=='undefined'&&window.selectedCircuit){
  const m=(t%L+L)%L;
  return window.selectedCircuit.id==='SUZ'?9*Math.cos(Math.min(1,Math.abs(m-4660)/160)*Math.PI/2)**2:0
 }
 t=(t%L+L)%L;let i=1;while(profile[i][0]<t)i++;
 const [u,y]=profile[i-1],[w,z]=profile[i],f=(t-u)/(w-u);
 return y+(z-y)*(.5-.5*Math.cos(Math.PI*f))
}
function sample(t,offset=0,height=0){
 const [u,w]=pos(t),heading=angle(t);
 return vec(u-Math.sin(heading)*offset,elev(t)+height,w+Math.cos(heading)*offset)
}
const N=Math.ceil(L/2),step=L/N;
const road=Array.from({length:N},(_,i)=>sample(i*step));
const side=road.map((_,i)=>{const heading=angle(i*step);return vec(-Math.sin(heading),0,Math.cos(heading))});
const colors=new Map();
function mat(color){if(!colors.has(color))colors.set(color,new T.MeshStandardMaterial({color,roughness:.68}));return colors.get(color)}
function box(parent,col,w,h,l,X,Y,Z){
 const o=new T.Mesh(new T.BoxGeometry(w,h,l),mat(col));o.position.set(X,Y,Z);parent.add(o);return o
}
// Keep all triangles, but partition the static world into small meshes.
 // Three.js can reject each off-screen chunk before sending vertices to the GPU.
const sectionLength=160,trackChunks=new Map();
function trackChunk(t){
 const key=Math.floor(((t%L+L)%L)/sectionLength);
 if(!trackChunks.has(key))trackChunks.set(key,{xyz:[],rgb:[]});
 return trackChunks.get(key)
}
const plainVerge=new T.Color(0x929d99);
function band(l,r,h1,h2,color,alt=color,period=3){
 const a=new T.Color(color),b=new T.Color(alt);
 for(let i=0;i<N;i++){
 const {xyz,rgb}=trackChunk(i*step);
 const j=(i+1)%N,shade=color===0xe53720&&Math.abs(curvatureAt(i*step+1))<=.0015?plainVerge:Math.floor(i/period)%2?a:b;
 for(let [k,q,h] of [[i,l,h1],[j,l,h1],[i,r,h2],[i,r,h2],[j,l,h1],[j,r,h2]]){
 const p=road[k],s=side[k];xyz.push(p.x+s.x*q,p.y+h,p.z+s.z*q);rgb.push(shade.r,shade.g,shade.b)
 }
 }
}
// Build a continuous terrain bed beneath the full road corridor, not just
// its centreline. A shallow global slope limit left elevated sections more
// than 20 m above the valley, making the hillside look like a viaduct.
function valley(points,normals){
 const size=12,nx=261,nz=321,x0=-1320,z0=typeof window!=='undefined'&&window.selectedCircuit?-1872:-1104,rise=5,diagonal=rise*Math.SQRT2;
 const y=new Float32Array(nx*nz).fill(112),broad=y.slice();
 for(let j=0;j<points.length;j++){
  const p=points[j],n=normals[j];
  const centre=Math.floor((p.z-z0)/size)*nx+Math.floor((p.x-x0)/size);
  for(const i of [centre,centre+1,centre+nx,centre+nx+1])broad[i]=Math.min(broad[i],p.y-6);
  // Reserve clearance under the asphalt, kerbs, runoff and barrier.
  for(const q of [-14,-7,0,7,14]){
   const k=Math.floor((p.z+n.z*q-z0)/size)*nx+Math.floor((p.x+n.x*q-x0)/size);
   for(const i of [k,k+1,k+nx,k+nx+1])y[i]=Math.min(y[i],p.y-2.2)
  }
 }
 const corridorCap=y.slice(),dist=Float32Array.from(y,h=>h<112?0:Infinity);
 // Propagate the height ceiling in eight directions. The diagonal cost
 // reduces axis-aligned ridges while letting terrain follow steeper grades.
 for(let i=0;i<y.length;i++){
  if(i%nx){y[i]=Math.min(y[i],y[i-1]+rise);broad[i]=Math.min(broad[i],broad[i-1]+2);dist[i]=Math.min(dist[i],dist[i-1]+1)}
  if(i>=nx){
   y[i]=Math.min(y[i],y[i-nx]+rise);broad[i]=Math.min(broad[i],broad[i-nx]+2);dist[i]=Math.min(dist[i],dist[i-nx]+1);
   if(i%nx){y[i]=Math.min(y[i],y[i-nx-1]+diagonal);dist[i]=Math.min(dist[i],dist[i-nx-1]+Math.SQRT2)}
   if(i%nx<nx-1){y[i]=Math.min(y[i],y[i-nx+1]+diagonal);dist[i]=Math.min(dist[i],dist[i-nx+1]+Math.SQRT2)}
  }
 }
 for(let i=y.length-1;i>=0;i--){
  if(i%nx<nx-1){y[i]=Math.min(y[i],y[i+1]+rise);broad[i]=Math.min(broad[i],broad[i+1]+2);dist[i]=Math.min(dist[i],dist[i+1]+1)}
  if(i<y.length-nx){
   y[i]=Math.min(y[i],y[i+nx]+rise);broad[i]=Math.min(broad[i],broad[i+nx]+2);dist[i]=Math.min(dist[i],dist[i+nx]+1);
   if(i%nx){y[i]=Math.min(y[i],y[i+nx-1]+diagonal);dist[i]=Math.min(dist[i],dist[i+nx-1]+Math.SQRT2)}
   if(i%nx<nx-1){y[i]=Math.min(y[i],y[i+nx+1]+diagonal);dist[i]=Math.min(dist[i],dist[i+nx+1]+Math.SQRT2)}
  }
 }
 // Keep the original gentle hills away from the racing corridor. Fade the
 // rebuilt roadbed into them over 72 m, instead of raising the whole valley.
 for(let i=0;i<y.length;i++){
  const t=Math.max(0,Math.min(1,(dist[i]-1.5)/6)),f=t*t*(3-2*t);
  y[i]=y[i]+(broad[i]-y[i])*f
 }
 // Soften corners without allowing smoothing to raise the road corridor.
 const smooth=y.slice();
 for(let z=1;z<nz-1;z++)for(let x=1;x<nx-1;x++){
  const i=z*nx+x;smooth[i]=Math.min(corridorCap[i],(y[i]*4+y[i-1]+y[i+1]+y[i-nx]+y[i+nx])/8)
 }
 y.set(smooth);
 function ground(X,Z){
  const u=(X-x0)/size,w=(Z-z0)/size,i=Math.floor(u),j=Math.floor(w),k=j*nx+i;
  const a=u-i,b=w-j;
  return a+b<=1?y[k]*(1-a-b)+y[k+1]*a+y[k+nx]*b:
    y[k+nx+1]*(a+b-1)+y[k+1]*(1-b)+y[k+nx]*(1-a)
 }
 return {nx,nz,x0,z0,size,y,ground}
}
const floorData=valley(road,side);
function* terrainTiles(nx,nz,points,normals,size){
 for(let z=0;z<nz-1;z+=size)for(let x=0;x<nx-1;x+=size){
  const w=Math.min(size,nx-1-x)+1,h=Math.min(size,nz-1-z)+1;
  const xyz=[],ns=[],indices=[];
  for(let j=0;j<h;j++)for(let i=0;i<w;i++){
   const k=((z+j)*nx+x+i)*3;
   xyz.push(points[k],points[k+1],points[k+2]);
   ns.push(normals[k],normals[k+1],normals[k+2])
  }
  for(let j=0;j<h-1;j++)for(let i=0;i<w-1;i++){
   const a=j*w+i,b=a+w,c=b+1,d=a+1;
   indices.push(a,b,d,b,c,d)
  }
  yield {xyz,normals:ns,indices}
 }
}
{
 const {nx,nz,x0,z0,size,y}=floorData;
 const geo=new T.PlaneGeometry((nx-1)*size,(nz-1)*size,nx-1,nz-1);
 geo.rotateX(-Math.PI/2);
 geo.translate(x0+(nx-1)*size/2,0,z0+(nz-1)*size/2);
 for(let i=0;i<y.length;i++)geo.attributes.position.setY(i,y[i]);
 geo.computeVertexNormals();
 // Copy the original shared heights and normals into overlapping tiles.
 // The border vertices retain identical coordinates/normals across tiles.
 const material=new T.MeshLambertMaterial({color:window.selectedCircuit?.theme.includes("desert")?0xc8ab7b:0x587e40});
 const points=geo.attributes.position.array,normals=geo.attributes.normal.array;
 for(const tile of terrainTiles(nx,nz,points,normals,32)){
  const mesh=new T.BufferGeometry();
  mesh.setAttribute('position',new T.Float32BufferAttribute(tile.xyz,3));
  mesh.setAttribute('normal',new T.Float32BufferAttribute(tile.normals,3));
  mesh.setIndex(tile.indices);
  mesh.computeBoundingSphere();
  scene.add(new T.Mesh(mesh,material))
 }
 geo.dispose()
}
// Index the same triangles used by the grass banks. A vertical probe returns
// the uppermost ground surface even where a bank overlaps the valley floor.
function makeBankSurface(ground){
 const size=32,cells=new Map(),key=(x,z)=>`${x},${z}`;
 function add(a,b,c){
  const left=Math.floor(Math.min(a[0],b[0],c[0])/size),right=Math.floor(Math.max(a[0],b[0],c[0])/size);
  const near=Math.floor(Math.min(a[2],b[2],c[2])/size),far=Math.floor(Math.max(a[2],b[2],c[2])/size);
  const triangle=[a,b,c];
  for(let x=left;x<=right;x++)for(let z=near;z<=far;z++){
   const k=key(x,z);if(!cells.has(k))cells.set(k,[]);cells.get(k).push(triangle)
  }
 }
 function height(X,Z){
  let y=ground(X,Z);
  for(const [a,b,c] of cells.get(key(Math.floor(X/size),Math.floor(Z/size)))||[]){
   const bx=b[0]-a[0],bz=b[2]-a[2],cx=c[0]-a[0],cz=c[2]-a[2],det=bx*cz-bz*cx;
   if(Math.abs(det)<1e-8)continue;
   const dx=X-a[0],dz=Z-a[2],u=(dx*cz-dz*cx)/det,v=(bx*dz-bz*dx)/det;
   if(u>=-1e-6&&v>=-1e-6&&u+v<=1+1e-6)y=Math.max(y,a[1]+u*(b[1]-a[1])+v*(c[1]-a[1]))
  }
  return y
 }
 return {add,height,clear:()=>cells.clear()}
}
const bankSurface=makeBankSurface(floorData.ground);
// Join both verges to the floor with a sloped grassy bank.
function bank(q){
 const tone=new T.Color(0x628a44);
 for(let i=0;i<N;i++){
  const {xyz,rgb}=trackChunk(i*step);
  const j=(i+1)%N;
  const corners=[[i,0],[j,0],[i,1],[i,1],[j,0],[j,1]].map(([k,outer])=>{
   const p=road[k],s=side[k],offset=q*(barrier+outer*(28-barrier));
   const X=p.x+s.x*offset,Z=p.z+s.z*offset;
   return [X,outer?floorData.ground(X,Z)-2.5:p.y,Z]
  });
  bankSurface.add(corners[0],corners[1],corners[2]);bankSurface.add(corners[3],corners[4],corners[5]);
  for(const point of corners){xyz.push(...point);rgb.push(tone.r,tone.g,tone.b)}
 }
}
band(-6,6,0,0,0x45484b,0x484b4d,8);
for(let q of [-1,1]){
 band(6*q,6.16*q,0,0,0xffffff);band(6.16*q,7*q,0,.065,0xe53720,0xf1ce39,2);
 band(7*q,9*q,.065,-.04,0x718376);band(9*q,barrier*q,-.04,0,0x739952,0x759b54,8);
 const w=barrier*q;
 band(w,w,-.28,.15,0x363d42);
 band(w,w,.15,1.12,0xe6ad32,0xc53030,4);
 band(w,w+.55*q,1.12,1.12,0xffdc69,0xfb6550,4);
 band(w+.55*q,w+.55*q,1.12,-1.5,0x5f6365);
 bank(q);
}
// Batch all stands, pit buildings, grid paint and markers with track geometry.
for(const tiles of trackDetails.values())for(const [color,vertices] of tiles){
 const {xyz,rgb}=trackChunk(vertices[0][0]);
 const shade=new T.Color(color),quad=vertices.map(p=>sample(...p));
 for(const i of [0,1,2,0,2,3]){
  const p=quad[i];xyz.push(p.x,p.y,p.z);rgb.push(shade.r,shade.g,shade.b)
 }
}
const asphalt=new T.MeshBasicMaterial({vertexColors:true,side:T.DoubleSide});
asphalt.onBeforeCompile=shader=>{
 shader.vertexShader='varying vec3 world;\n'+shader.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nworld=position;');
 shader.fragmentShader='varying vec3 world;\n'+shader.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>
 float detail=1.-smoothstep(6.,48.,distance(world,cameraPosition));
 vec2 grid=floor(world.xz*48.);
 float grit=fract(sin(dot(grid,vec2(12.9898,78.233)))*43758.5453);
 diffuseColor.rgb*=1.+(grit-.5)*.43*detail;`);
};
for(const {xyz,rgb} of trackChunks.values()){
 const mesh=new T.BufferGeometry();
 mesh.setAttribute('position',new T.Float32BufferAttribute(xyz,3));
 mesh.setAttribute('color',new T.Float32BufferAttribute(rgb,3));
 mesh.computeBoundingSphere();
 scene.add(new T.Mesh(mesh,asphalt))
}
trackChunks.clear();
// One reusable draw for the next 156 metres. Each dash spans one road cell.
const dashCount=39, guideMesh=new T.BufferGeometry();
const dashPositions=new T.BufferAttribute(new Float32Array(dashCount*18),3).setUsage(T.DynamicDrawUsage);
const dashColors=new T.BufferAttribute(new Float32Array(dashCount*18),3).setUsage(T.DynamicDrawUsage);
guideMesh.setAttribute('position',dashPositions);
guideMesh.setAttribute('color',dashColors);
const palette=guideColors.map(c=>new T.Color(c));
const ribbon=new T.Mesh(guideMesh,new T.MeshBasicMaterial({vertexColors:true,side:T.DoubleSide,
 toneMapped:false,polygonOffset:true,polygonOffsetFactor:-2,polygonOffsetUnits:-2}));
ribbon.frustumCulled=false;
scene.add(ribbon);
let lastCell=-1;
const ends=[0,1,0,0,1,1],widths=[-.34,-.29,.34,.34,-.29,.29];
function updateRibbon(){
 ribbon.visible=!!window.showLine;
 if(!ribbon.visible)return;
 const cell=Math.floor(d/4);
 let changed=false;
 for(let j=0;j<dashCount;j++){
  const t=(cell+j)*4,color=palette[guideTone(t,v)];
  if(cell!==lastCell){
   for(let n=0;n<6;n++){
    const k=(t/2+ends[n])%N,p=road[k],s=side[k],q=guideOffset(k*step)+widths[n];
    dashPositions.setXYZ(j*6+n,p.x+s.x*q,p.y+.018,p.z+s.z*q)
   }
  }
  if(Math.abs(dashColors.getX(j*6)-color.r)>.0001||Math.abs(dashColors.getY(j*6)-color.g)>.0001){
   for(let n=0;n<6;n++)dashColors.setXYZ(j*6+n,color.r,color.g,color.b);
   changed=true
  }
 }
 if(cell!==lastCell)dashPositions.needsUpdate=true;
 if(changed)dashColors.needsUpdate=true;
 lastCell=cell
}
let seed=43;function rand(){seed=(1664525*seed+1013904223)>>>0;return seed/4294967296}
// Exclude trees near every part of the circuit, including adjacent hairpins.
// The grid makes this a small, one-time startup cost rather than a per-frame test.
const cellSize=32,roadGrid=new Map();
const gridKey=(x,z)=>`${x},${z}`;
for(const p of road){
 const key=gridKey(Math.floor(p.x/cellSize),Math.floor(p.z/cellSize));
 if(!roadGrid.has(key))roadGrid.set(key,[]);
 roadGrid.get(key).push(p)
}
function clearOfRoad(p,clearance){
 const gx=Math.floor(p.x/cellSize),gz=Math.floor(p.z/cellSize),range=Math.ceil(clearance/cellSize);
 for(let x=gx-range;x<=gx+range;x++)for(let z=gz-range;z<=gz+range;z++){
  const bucket=roadGrid.get(gridKey(x,z))||[];
  for(const r of bucket)if((p.x-r.x)**2+(p.z-r.z)**2<clearance**2)return false
 }
 return true
}
// The whole-circuit instances used to keep every crown and trunk in the
// render list as soon as any part of the forest was visible. Use spatial
// tiles so Three.js can frustum-cull distant groups without losing trees.
const forestTileSize=320;
function forestTileKey(X,Z){return `${Math.floor(X/forestTileSize)},${Math.floor(Z/forestTileSize)}`}
const treeTiles=new Map();
const biome=typeof window!=='undefined'?window.selectedCircuit?.theme:'';
const treeCount=biome?.includes('desert')?0:['city','old-town','skyline-night','neon-night','harbour'].includes(biome)?120:2600,temp=new T.Object3D();
const crownGeometry=new T.ConeGeometry(1,1,7),trunkGeometry=new T.CylinderGeometry(.12,.18,1,5);
const treeColors=[0x214d30,0x315d35,0x416840,0x254c35].map(c=>new T.Color(c));
let planted=0,attempts=0;
while(planted<treeCount&&attempts++<treeCount*20){
 const t=rand()*L,h=7+rand()*14,q=rand()<.5?-1:1;
 const offset=21+rand()*38;
 // Leave the pit-building strip clear on the positive side of the start.
 if(pitZone(t)&&offset<39)continue;
 const base=sample(t,q*offset);
 // A visible trunk and uneven crowns make the forest less like a wall of cones.
 const crown=h*(.70+rand()*.12),trunk=h-crown;
 const spin=rand()*Math.PI*2,lean=(rand()-.5)*.035;
 const radiusX=h*(.19+rand()*.055),radiusZ=h*(.19+rand()*.055);
 // Keep the entire crown outside the barrier, with room for the road grid spacing.
 const crownReach=Math.max(radiusX,radiusZ)+crown*.5*Math.abs(Math.sin(lean));
 if(!clearOfRoad(base,14+crownReach+step))continue;
 const soil=bankSurface.height(base.x,base.z);
 // Anchor to the visible terrain instead of extending trunks all the way
 // up to the adjacent road. Embed the root by one metre to cover slopes.
 base.y=soil;
 temp.position.copy(base);temp.position.y+=trunk+crown*.5;
 temp.rotation.set(0,spin,lean);
 temp.scale.set(radiusX,crown,radiusZ);temp.updateMatrix();
 const crownMatrix=temp.matrix.clone(),color=treeColors[Math.floor(rand()*treeColors.length)];
 temp.position.copy(base);temp.position.y+=(trunk-1)*.5;temp.rotation.set(0,0,0);temp.scale.set(h*.13,trunk+1,h*.13);temp.updateMatrix();
 const key=forestTileKey(base.x,base.z);
 if(!treeTiles.has(key))treeTiles.set(key,[]);
 treeTiles.get(key).push({crownMatrix,trunkMatrix:temp.matrix.clone(),color});planted++
}
for(const [key,trees] of treeTiles){
 const forest=new T.InstancedMesh(crownGeometry,mat(0xffffff),trees.length);
 const trunks=new T.InstancedMesh(trunkGeometry,mat(0x554638),trees.length);
 forest.name=`crowns ${key}`;trunks.name=`trunks ${key}`;
 trees.forEach(({crownMatrix,trunkMatrix,color},i)=>{
  forest.setMatrixAt(i,crownMatrix);forest.setColorAt(i,color);trunks.setMatrixAt(i,trunkMatrix)
 });
 forest.instanceMatrix.needsUpdate=true;forest.instanceColor.needsUpdate=true;trunks.instanceMatrix.needsUpdate=true;
 forest.computeBoundingSphere();trunks.computeBoundingSphere();
 scene.add(forest,trunks)
}
treeTiles.clear();
bankSurface.clear();
function aligned(t,offset){
 const o=new T.Group();o.position.copy(sample(t,offset));o.lookAt(sample(t+3,offset));scene.add(o);return o
}
const gantry=aligned(0,0);box(gantry,0x172031,26,1.2,.7,0,6,0);
for(let q of [-1,1])box(gantry,0x777777,.4,6,.4,(barrier+.25)*q,3,0);
for(let i=0;i<24;i++)for(let j=0;j<2;j++)box(gantry,(i+j)%2?0x151515:0xffffff,.5,.025,.5,i*.5-5.75,.016,j*.5);
const car=new T.Group(),lite=new T.Group();car.add(lite);scene.add(car);
const red=0xef2535,black=0x11151b;
function part(col,w,h,l,y,z,X=0){return box(lite,col,w,h,l,X,y,z)}
part(black,1.48,.07,3.4,.12,0);part(red,.58,.44,3.48,.34,-.1);part(red,.24,.2,1.2,.27,-1.95);
part(black,1.87,.07,.4,.11,-2.33);part(red,1.76,.052,.23,.2,-2.29);
part(black,1.64,.135,.35,.85,2.11);part(red,1.6,.085,.26,.69,2.12);
part(black,.46,.12,.8,.58,-.24);part(red,.32,.32,1.15,.65,.79);
const helmet=new T.Mesh(new T.SphereGeometry(.17,14,10),mat(0xd4f82a));helmet.position.set(0,.69,-.2);lite.add(helmet);
// Share a rounded tread and gold sidewall ring on each axle.
function slickGeometry(half){
const profile=[[.215,-half],[.276,-half],[.285,-half],[.294,-half],[.31,-half],[.344,.02-half],
   [.355,.049-half],[.355,half-.049],[.344,half-.02],[.31,half],[.294,half],[.285,half],[.276,half],[.215,half]];
 const slick=new T.LatheGeometry(profile.map(([r,y])=>new T.Vector2(r,y)),28);
 const tint=[];
 for(let i=0;i<slick.attributes.position.count;i++){
  const row=i%profile.length;
  tint.push(...(row===2||row===11?[1,.65,.08]:[.012,.013,.016]));
 }
 slick.setAttribute('color',new T.Float32BufferAttribute(tint,3));
 return slick
}
const slicks=[slickGeometry(.145),slickGeometry(.18)];
const rubber=new T.MeshStandardMaterial({vertexColors:true,roughness:.84});
let front=[];
for(let q of [-1,1]){
 part(red,.47,.32,1.62,.34,.27,q*.51);part(black,.04,.41,.48,.76,2.11,q*.8);
 part(black,.06,.7,.12,.45,2.04,q*.23);part(black,.06,.25,.48,.2,-2.33,q*.9);
 for(let z of [-1.7,1.7]){
 const pivot=new T.Group();pivot.position.set(q*.765,.355,z);lite.add(pivot);if(z<0)front.push(pivot);
 const tyre=new T.Mesh(slicks[z<0?0:1],rubber);
 const rim=new T.Mesh(new T.CylinderGeometry(.22,.22,z<0?.3:.37,28),mat(0x434750));
 tyre.rotation.z=rim.rotation.z=Math.PI/2;pivot.add(tyre,rim);
 part(black,1.54,.06,.1,.31,z)
 }}
const shadow=new T.Mesh(new T.PlaneGeometry(1.9,4.8),new T.MeshBasicMaterial({color:0x000000,transparent:true,opacity:.38}));shadow.rotation.x=-Math.PI/2;shadow.position.y=.035;car.add(shadow);
let detailed=null;
const hd=document.getElementById('hd');
const carbon=mat(black);carbon.metalness=.26;carbon.roughness=.4;
mat(red).metalness=.32;mat(red).roughness=.26;
const halo=new T.Mesh(new T.TorusGeometry(.34,.031,7,28),carbon);halo.rotation.x=Math.PI/2;halo.scale.y=1.53;halo.position.set(0,.825,-.23);lite.add(halo);
part(black,.048,.32,.046,.676,-.738);
// A small original wing decal and a single batch of diffuser fins and rain LEDs.
const banner=document.createElement('canvas');banner.width=512;banner.height=48;
const ink=banner.getContext('2d');
ink.fillStyle='#111622';ink.fillRect(0,0,512,48);
ink.fillStyle='#e92840';ink.fillRect(0,0,512,5);
ink.fillStyle='#d0ff44';
for(const edge of [0,422])for(let i=0;i<3;i++)ink.fillRect(edge+i*31,6,21,42);
ink.fillStyle='#fff';ink.textAlign='center';ink.font='italic bold 39px sans-serif';
ink.fillText('FORMULA GT',256,40,296);
const decal=new T.CanvasTexture(banner);decal.colorSpace=T.SRGBColorSpace;
const wingFace=new T.Mesh(new T.PlaneGeometry(1.55,.134),new T.MeshBasicMaterial({map:decal,toneMapped:false}));
wingFace.position.set(0,.85,2.289);lite.add(wingFace);
const trim=[];
for(const side of [-1,1]){
 trim.push([side*.795,.78,2.355,.046,.37,.035,0xeb233b]);
 for(const offset of [.15,.29,.43])trim.push([side*offset,.155,1.97,.025,.18,.43,0x0e1219]);
}
trim.push([0,.31,2.08,.19,.235,.15,0x161821]);
for(let i=-1;i<=1;i++)for(let j=-2;j<=2;j++)
 trim.push([i*.049,.31+j*.039,2.161,.04,.031,.018,0xff2812]);
const accents=new T.InstancedMesh(new T.BoxGeometry(),new T.MeshBasicMaterial({toneMapped:false}),trim.length);
trim.forEach(([x,y,z,w,h,l,color],i)=>{
 accents.setMatrixAt(i,new T.Matrix4().makeScale(w,h,l).setPosition(x,y,z));
 accents.setColorAt(i,new T.Color(color));
});
lite.add(accents);
for(let q of [-1,1]){part(red,.17,.084,.095,.7,-.67,q*.51);part(black,.29,.045,.045,.63,-.67,q*.4);part(black,.05,.33,.05,.68,.14,q*.235)}
const wheel=part(black,.31,.13,.055,.63,-.57);
const contact=document.createElement('canvas');contact.width=contact.height=128;
const brush=contact.getContext('2d'),haloShade=brush.createRadialGradient(64,64,5,64,64,64);
haloShade.addColorStop(0,'#000');haloShade.addColorStop(.64,'#000b');haloShade.addColorStop(1,'#0000');
brush.fillStyle=haloShade;brush.fillRect(0,0,128,128);shadow.material.map=new T.CanvasTexture(contact);shadow.material.opacity=.86;shadow.scale.set(1.55,1.45,1);

const picker=document.getElementById('carChoice'),status=document.getElementById('carStatus');
const poster=document.getElementById('carPoster'),art=document.getElementById('showcar');
const startButton=document.getElementById('go');
function disposeCar(root){
 const resources=new Set();
 root.traverse(o=>{
  if(!o.isMesh)return;
  resources.add(o.geometry);
  for(const m of [o.material].flat()){
   resources.add(m);
   for(const value of Object.values(m))if(value?.isTexture)resources.add(value);
  }
 });
 for(const r of resources){r.dispose();r.image?.close?.()}
}
async function loadCar(id,signal){
 const {GLTFLoader}=await import('three/addons/loaders/GLTFLoader.js');
 const data=await readCar(id,signal,Boolean(import.meta.env?.PROD && !import.meta.env?.VITE_SPLIT_MODEL),fetch,(done,total)=>{
  if(!signal.aborted)status.textContent=done===total?'กำลังเตรียมโมเดล 3D':'ดาวน์โหลด '+Math.floor(done*100/total)+'% · เลือกรถเบาเพื่อยกเลิก';
 });
 if(signal.aborted)throw Error('Cancelled');
 const model=(await new GLTFLoader().parseAsync(data,'')).scene;
 try{
  // W11 front axle is on +Z, the track renderer looks toward -Z.
  model.rotation.y=id==='w11'?Math.PI:-Math.PI/2;
  const bounds=new T.Box3().setFromObject(model),size=bounds.getSize(vec()),center=bounds.getCenter(vec());
  const scale=5.25/size.z;
  if(!Number.isFinite(scale)||scale<=0||size.y<=0||size.x<=0)throw Error('Invalid car dimensions');
  model.scale.setScalar(scale);
  model.position.set(-center.x*scale,-bounds.min.y*scale,-center.z*scale);
  return {model,dispose:()=>disposeCar(model)};
 }catch(e){disposeCar(model);throw e}
}
// Photograph the actual model once per change, sharing the race WebGL context.
function portrait(model){
 const studio=new T.Scene(),camera=new T.OrthographicCamera(-1.48,1.48,3.145,-3.145,.1,20);
 camera.position.set(0,8,2);camera.lookAt(0,.4,0);
 const key=new T.DirectionalLight(0xffffff,3);key.position.set(-4,6,-3);
 studio.add(model,key,new T.HemisphereLight(0xffffff,0x8899aa,2));
 const old=renderer.getSize(new T.Vector2()),ratio=renderer.getPixelRatio();
 try{
  renderer.setPixelRatio(1);renderer.setSize(poster.width,poster.height,false);
  renderer.render(studio,camera);
  const ctx=poster.getContext('2d');ctx.clearRect(0,0,poster.width,poster.height);
  ctx.drawImage(surface,0,0);
 }finally{
  studio.remove(model);
  renderer.setPixelRatio(ratio);renderer.setSize(old.x,old.y,false);
 }
}
function applyCar(next){
 if(next)portrait(next.model);
 if(detailed){car.remove(detailed.model);detailed.dispose()}
 detailed=next;
 if(next)car.add(next.model);
 lite.visible=!next;
 art.classList.toggle('custom',!!next);
}
const choose=createPicker(loadCar,applyCar,(current,id,state,error)=>{
 const busy=state==='loading';
 startButton.disabled=busy;
 picker.value=busy?id:current;
 status.textContent=busy?'กำลังโหลด · เลือกรถเบาเพื่อยกเลิก':error?.name==='TimeoutError'?'โหลดช้าเกินไป · ใช้คันเดิม':error?'โหลดไม่สำเร็จ · ใช้คันเดิม':'';
 if(error)console.warn(error);
 if(state==='ready')try{localStorage.setItem('spa26.carChoice',JSON.stringify(current))}catch{}
});
picker.onchange=()=>choose(picker.value);
hd.hidden=false;
if(['w11','concept'].includes(picker.value)&&document.getElementById('graphics').value==='auto')choose(picker.value);
else picker.value='lite';
let lastView=-1,oldW=0,oldH=0,lastFrame=null;
const lastCar=vec(),travel=vec(),cameraTarget=vec(),carTarget=vec();
window.renderSpa=()=>{
 updateRibbon();
 if(W!==oldW||H!==oldH){oldW=W;oldH=H;renderer.setSize(W,H,false);cam.aspect=W/H;cam.updateProjectionMatrix()}
 const now=performance.now(),dt=lastFrame===null?0:Math.min(.1,(now-lastFrame)/1000);
 if(run&&dt>0){
  const quality=adaptiveResolution(pixelRatio,dt,resolutionPressure,minPixelRatio,maxPixelRatio);
  pixelRatio=quality.scale;resolutionPressure=quality.pressure;
  if(quality.changed){renderer.setPixelRatio(pixelRatio);renderer.setSize(W,H,false);window.spaPixelRatio=pixelRatio}
 }
 const heading=angle(d)+(window.bodyYaw||0);
 car.position.copy(sample(d,x,.018));
 const grade=(elev(d+2)-elev(d-2))/4;
 carTarget.copy(car.position);
 carTarget.x-=Math.cos(heading);carTarget.z-=Math.sin(heading);carTarget.y-=grade;
 car.lookAt(carTarget);
 for(const pivot of front)pivot.rotation.y=-turn*.32;
 const view=window.viewMode||0;
 const cameraX=cameraLateralOffset(view,x,window.camLag||0);
 const desiredPosition=sample(d-[6.65,1.32,9][view],cameraX,[1.77,1.25,3.45][view]);
 const desiredTarget=sample(d+[8,14,12][view],x*.84,[.6,.43,.72][view]);
 travel.copy(car.position).sub(lastCar);
 const snap=lastFrame===null||lastView!==view||travel.lengthSq()>100;
 // Smooth relative to the car to avoid falling metres behind it at high speed.
 cam.position.add(travel);cameraTarget.add(travel);
 lastView=view;lastCar.copy(car.position);
 const blend=snap?1:1-Math.exp(-dt*(view===1?55:24));
 cam.position.lerp(desiredPosition,blend);
 cameraTarget.lerp(desiredTarget,blend);
 cam.lookAt(cameraTarget);
 lastFrame=now;
 sky.position.copy(cam.position);
 const fov=(view===1?68:54)+v*.085;
 cam.fov+=(fov-cam.fov)*(snap?1:1-Math.exp(-dt*8));
 cam.updateProjectionMatrix();renderer.render(scene,cam)
};
