// Software perspective renderer. No external assets or GPU context needed.
// Approximate elevation profile shared in shape with the WebGL circuit.
const heights=[[0,48],[240,53],[900,12],[1170,49],[2100,98],[2460,102.2],[3100,66],[3800,37],[4440,28],[5000,0],[5500,9],[6200,35],[6700,46],[7004,48]];
function height(t){
 if(typeof window!=='undefined'&&window.selectedCircuit){
  const m=(t%L+L)%L;
  return window.selectedCircuit.id==='SUZ'?9*Math.cos(Math.min(1,Math.abs(m-4660)/160)*Math.PI/2)**2:0
 }
 if(engineTest)return 0;
 t=(t%L+L)%L;let i=1;while(heights[i][0]<t)i++;
 const [a,b]=heights[i-1],[q,r]=heights[i];return b+(r-b)*(.5-.5*Math.cos(Math.PI*(t-a)/(q-a)))
}
const route=engineTest?[]:Array.from({length:L},(_,i)=>{
 const [X,Y]=pos(i),ang=angle(i);return [X,Y,height(i),-Math.sin(ang),Math.cos(ang)]
});
function at(t,off=0,h=0){
 if(engineTest)return [t,off,h];
 const f=(t%L+L)%L,k=Math.floor(f),p=route[k],q=route[(k+1)%L],u=f-k;
 // Interpolate the lateral direction too. Holding it for a full metre
 // made the car and camera jump independently in tight bends.
 const nx=p[3]+(q[3]-p[3])*u,ny=p[4]+(q[4]-p[4])*u;
 const scale=u&&off?off/Math.sqrt(nx*nx+ny*ny):off;
 return [p[0]+(q[0]-p[0])*u+scale*nx,p[1]+(q[1]-p[1])*u+scale*ny,p[2]+(q[2]-p[2])*u+h]
}
// Check each candidate against all nearby sections, including across the lap seam.
const treeCell=32,treeGrid=new Map();
for(let i=0;i<route.length;i+=4){const p=route[i],key=Math.floor(p[0]/treeCell)+','+Math.floor(p[1]/treeCell);if(!treeGrid.has(key))treeGrid.set(key,[]);treeGrid.get(key).push(p)}
function treeClear(p){const gx=Math.floor(p[0]/treeCell),gy=Math.floor(p[1]/treeCell);for(let x=gx-1;x<=gx+1;x++)for(let y=gy-1;y<=gy+1;y++)for(const q of treeGrid.get(x+','+y)||[])if((p[0]-q[0])**2+(p[1]-q[1])**2<22**2)return false;return true}
const treeOK=engineTest?[]:Array.from({length:Math.ceil(L/4)},(_,i)=>[-1,1].map(q=>treeClear(at(i*4,q*(24+3*Math.sin(i*7))))));
// The CPU view used a flat, screen-space horizon. On steep uphill sections
// the grass was below the trees and barriers, leaving visible strips of sky.
// Project the actual roadside grades as a continuous ground silhouette.
const terrainOffsets=[-128,-52,-12,12,52,128];
const vergeHeight=q=>-Math.min(6.8,Math.max(0,Math.abs(q)-barrier)*.17);
let terrainRows=null;
function roadsideOutline(project,clipTile,base,horizon){
 if(!terrainRows)terrainRows=Array.from({length:L/4},(_,i)=>terrainOffsets.map(q=>at(i*4,q,vergeHeight(q))));
 const spacing=4,last=Math.ceil(W/spacing),ys=new Float32Array(last+1).fill(horizon);
 const edge=(a,b)=>{
  if(a[2]<.22||b[2]<.22){
   const clipped=clipTile([a,b]);if(clipped.length<2)return;
   // A two-point polygon clipped at the near plane has one duplicate.
   [a,b]=[clipped[0],clipped[clipped.length-1]];
   if(a[0]===b[0]&&a[1]===b[1])b=clipped[1]
  }
  if(a[0]>b[0])[a,b]=[b,a];
  if(b[0]<0||a[0]>W)return;
  const from=Math.max(0,Math.floor(a[0]/spacing)),to=Math.min(last,Math.ceil(b[0]/spacing));
  const span=b[0]-a[0];
  for(let j=from;j<=to;j++){
   const f=span>1e-6?Math.max(0,Math.min(1,(Math.min(W,j*spacing)-a[0])/span)):0;
   const y=span>1e-6?a[1]+(b[1]-a[1])*f:Math.min(a[1],b[1]);
   ys[j]=Math.min(ys[j],y)
  }
 };
 let prev=null;
 for(let i=-3;i<=77;i++){
  const k=((base/4+i)%terrainRows.length+terrainRows.length)%terrainRows.length;
  const row=terrainRows[k].map(p=>project(p,true));
  for(let j=0;j<row.length;j++){
   if(j)edge(row[j-1],row[j]);if(prev)edge(prev[j],row[j]);
  }
  prev=row
 }
 return Array.from(ys,(y,i)=>[Math.min(W,i*spacing),Math.max(-H,y)])
}
const scenery=new Map();
for(const [key,tiles] of trackDetails)scenery.set(key,tiles.map(([col,pts])=>[col,pts.map(p=>at(...p))]));
const carFaces=[];
function block(X,Y,Z,w,l,h,top,back,side=back,front=w){
 const pts=[];
 for(let layer of [0,h])for(let [z,b] of [[-l/2,w],[l/2,front]])for(let sign of [-1,1])pts.push([X+sign*b/2,Y+z,Z+layer]);
 for(let [color,ids] of [[top,[4,5,7,6]],[back,[0,1,5,4]],[side,[0,2,6,4]],[side,[1,3,7,5]]])carFaces.push([color,ids.map(i=>pts[i])])
}
const grey='#222732',ink='#0d1016',red='#fe3641',deep='#a60625';
block(0,0,.075,1.55,3.25,.07,grey,ink);
block(0,.34,.14,.68,3.9,.35,red,deep,'#bf1024',.23);
block(0,2.33,.09,1.84,.38,.08,grey,ink);
block(0,2.26,.23,1.74,.15,.04,red,deep);
block(0,-.92,.45,.22,1.15,.36,red,deep,'#ca1431',.46);
block(0,-.88,.81,.09,1.08,.12,red,deep);
block(0,.18,.48,.46,.85,.08,ink,ink);
block(0,.18,.58,.26,.32,.2,'#e7ff41','#b4cb02','#c6e100');
for(let q of [-1,1]){
 block(q*.48,-.33,.17,.25,1.92,.28,red,deep,'#d01329',.59);
 block(q*.59,-.45,.45,.17,1.4,.016,grey,ink);
 block(q*.3,-1.92,.18,.05,.14,.62,grey,ink);
 block(q*.77,-2.02,.54,.047,.42,.47,red,deep);
 block(q*.27,.12,.64,.04,.76,.14,grey,ink);
 block(q*.53,.49,.56,.16,.11,.08,red,grey);
 for(let axle of [-1.7,1.7]){
  block(q*.49,axle,.31,.62,.09,.06,grey,ink);
  const w=axle<0?.36:.29;
  for(let i=0;i<20;i++){
   const coords=[];
   for(let [j,sign] of [[i,1],[i,-1],[i+1,-1],[i+1,1]]){
    const a=j*Math.PI/10;coords.push([q*.76+w/2*sign,axle+Math.cos(a)*.353,.36+Math.sin(a)*.353])
   }
   const n=Math.round(22+Math.max(0,Math.sin((i+.5)*Math.PI/10))*29);
   carFaces.push(['rgb('+n+','+(n+2)+','+(n+5)+')',coords])
  }
  for(let sign of [-1,1])carFaces.push([ink,Array.from({length:20},(_,i)=>[q*.76+sign*w/2,axle+Math.cos(i*Math.PI/10)*.353,.36+Math.sin(i*Math.PI/10)*.353])])
 }
}
block(0,-2.03,.64,1.51,.32,.065,red,deep);
block(0,-2.04,.84,1.55,.34,.105,grey,ink);
block(0,-2.04,.94,1.55,.32,.025,red,deep);
block(0,-1.96,.23,.14,.08,.14,'#ff8450','#ff2711');
// Rear wing end stripes and diffuser use the same projection as the chassis.
for(const sign of [-1,1]){
 for(const x of [.55,.64,.73])carFaces.push(['#cefa41',[
  [sign*(x-.03),-2.215,.84],[sign*(x+.03),-2.215,.84],
  [sign*(x+.03),-2.215,.94],[sign*(x-.03),-2.215,.94]]]);
 for(const x of [.17,.32,.47])block(sign*x,-1.91,.08,.028,.46,.16,grey,ink)
}
// A straight, flat test road with no lap seam. Render a fixed number of
// roadside objects around the camera, regardless of total distance.
function runway(project,face,eye,horizon,focal){
 const start=eye[0],mid=W*.5;
 const stripe=(l,r,tone,lo=0,hi=lo,from=.55,to=1900)=>{
  const a=start+from,b=start+to;
  face(tone,[project([a,l,lo]),project([a,r,hi]),project([b,r,hi]),project([b,l,lo])])
 };
 const roadTone=g.createLinearGradient(0,horizon,0,H);
 roadTone.addColorStop(0,'#787e82');roadTone.addColorStop(.21,'#494f54');roadTone.addColorStop(1,'#35393d');
 stripe(-11,11,'#92a461');
 stripe(-8.5,8.5,'#457f86');
 stripe(-6.7,6.7,'#e1e2d9');
 stripe(-6,6,roadTone);
 for(const s of [-1,1]){
  stripe(s*1.6,s*2.08,'#15152022');
  stripe(s*5.68,s*5.81,'#faf9ef');
  stripe(s*7.95,s*8.04,'#dee4da');
  stripe(s*9.2,s*10.1,'#24352a55')
 }
 // The near end of each marking disappears below the screen.
 const base=Math.floor(start/4)*4;
 for(let k=0;k<69;k++){
  const t=base+k*4,offset=t-start;
  if(offset+4<.55)continue;
  const a=Math.max(.55,offset);
  for(const s of [-1,1]){
   if(t%8===0)stripe(s*6,s*6.7,'#c44c3c',0,0,a,offset+4);
   if(t%12===0)stripe(s*3.3,s*3.42,'#f3f1e9',0,0,a,offset+4)
  }
  if(t%20===0&&offset>1)stripe(-6,6,'#20282c45',0,0,offset,offset+.035)
 }
 // Vary the spacing and silhouettes so the verge gives a speed cue.
 for(let i=55;i>=0;i--){
  const t=base+8*i;
  if(t-start<2)continue;
  for(const s of [-1,1]){
   const phase=t*.741+s*31;
   const [u,y,z]=project([t,s*(21+7*Math.cos(phase)),0]),r=focal/z;
   const h=r*(9+5*Math.sin(phase*.53));
   if(u<-h||u>W+h)continue;
   rect('#504338',u-r*.16,y-h*.43,.32*r,h*.45);
   for(let j=0;j<3;j++){
    const w=h*(.28-j*.055),b=y-h*(.09+.19*j);
    poly(['#1b3d38','#255044','#34624b'][j],u-w,b,u,b-.53*h,u+w,b);
    poly('#152e353b',u-w,b,u,b-.53*h,u+w*.18,b)
   }
  }
 }
 for(const side of [-10,10]){
  stripe(side,side,'#414a53',-.1,1.02);
  for(const level of [.18,.47,.76]){
   stripe(side,side,'#8b969b',level,level+.18);
   stripe(side,side,'#cdd1d1',level+.17,level+.235)
  }
 }
 for(let i=27;i>=0;i--){
  const t=Math.floor(start/16)*16+i*16;
  if(t-start<1)continue;
  for(const side of [-10,10]){
   const [u,y,z]=project([t,side,1.6]),r=focal/z;
   if(u<-r||u>W+r)continue;
   rect('#d9e1df',u-.1*r,y,.2*r,.67*r);
   rect('#f44b30',u-.11*r,y+.09*r,.22*r,.19*r);
   rect('#424c55',u-.07*r,y+.66*r,.14*r,.94*r)
  }
 }
 // A gantry at each 250 m mark, numbered by total distance.
 const gate=(Math.floor(start/250)+1)*250;
 if(gate>0&&gate-start>2){
  const [,y,z]=project([gate,0,6.8]),r=focal/z;
  for(const side of [-9.5,9.5]){
   const [a,b]=project([gate,side,0]),[u]=project([gate,side,6.8]);
   poly('#3d4b55',u-.16*r,y,u+.16*r,y,a+.16*r,b,a-.16*r,b)
  }
  rect('#152234',mid-10*r,y,20*r,1.65*r);
  rect('#bff547',mid-10*r,y+1.48*r,20*r,.14*r);
  if(r>3){
   g.save();g.textAlign='center';g.fillStyle='#f1f3eb';g.font='bold italic '+r+'px Arial';
   g.fillText(gate+' M',mid,y+1.1*r);
   for(const s of [-1,1])for(let i=0;i<3;i++){
    const a=mid+s*(7+i*.55)*r;
    poly('#caff4a',a,y+.36*r,a+.3*r,y+.36*r,a-.05*r,y+1.05*r,a-.35*r,y+1.05*r)
   }
   g.restore()
  }
 }
}
function paint(){
 const view=window.viewMode||0,back=(engineTest?[7.4,1.6,10.4]:[6.75,1.6,9.6])[view],lift=[1.72,1.26,3.68][view];
 const eye=at(d-back,x-(view===1?0:window.camLag||0),lift),target=at(d+9,x*.93+(window.bodyYaw||0)*3,.7);
 const yaw=Math.atan2(target[1]-eye[1],target[0]-eye[0]),sn=Math.sin(yaw),cs=Math.cos(yaw);
 const pitch=Math.atan2(target[2]-eye[2],Math.hypot(target[1]-eye[1],target[0]-eye[0])),cp=Math.cos(pitch),sp=Math.sin(pitch);
 const focal=Math.min(W*.78,H*(view===1?.82:1.06))/(1+v*.0015);
 const near=.22;
 function project([X,Y,Z],retain=false){
  const dx=X-eye[0],dy=Y-eye[1],dz=Z-eye[2],f=dx*cs+dy*sn,depth=f*cp+dz*sp;
  if(depth<near)return retain?[dy*cs-dx*sn,dz*cp-f*sp,depth]:null;
  return [W/2+(dy*cs-dx*sn)*focal/depth,H*.49-(dz*cp-f*sp)*focal/depth,depth]
 }
 // A crossing edge needs interpolation before perspective division.
 // Only tiles straddling the camera plane take this path.
 function clipTile(pts){
  const out=[];
  let prev=pts[pts.length-1];
  for(const p of pts){
   const inside=p[2]>=near;
   if(inside!==(prev[2]>=near)){
    const a=inside?prev:p,b=inside?p:prev;
    const f=(near-a[2])/(b[2]-a[2]);
    const u=(b[0]-W/2)*b[2]/focal,w=(H*.49-b[1])*b[2]/focal;
    out.push([W/2+(a[0]+(u-a[0])*f)*focal/near,H*.49-(a[1]+(w-a[1])*f)*focal/near,near])
   }
   if(inside)out.push(p);
   prev=p
  }
  return out
 }
 function face(col,points){
  if(points.some(pt=>!pt))return;
  g.beginPath();g.moveTo(points[0][0],points[0][1]);for(let j=1;j<points.length;j++)g.lineTo(points[j][0],points[j][1]);g.closePath();g.fillStyle=col;g.fill()
 }
 const sky=g.createLinearGradient(0,0,0,H*.55);sky.addColorStop(0,'#527fa9');sky.addColorStop(.74,'#d3e5e9');sky.addColorStop(1,'#eef1e7');rect(sky,0,0,W,H);
 // Soft, fixed cloud banks add depth without per-pixel noise.
 g.save();g.globalAlpha=.15;g.fillStyle='#fff';
 for(let j=0;j<5;j++){const cx=((j*347-yaw*90)%(W+240)+W+240)%(W+240)-120,cy=H*(.09+j*.025);g.beginPath();g.ellipse(cx,cy,W*.10,H*.014,0,0,Math.PI*2);g.fill()}
 g.restore();
 const horizon=H*.49+focal*sp/cp;
 for(let j=0;j<3;j++){
  g.beginPath();g.moveTo(0,H);
  for(let i=0;i<=W+4;i+=4){let theta=yaw+(i-W/2)/focal;g.lineTo(i,horizon-H*(.13-j*.038+.053*Math.sin(theta*5+j)+.02*Math.cos(theta*14+j)+.008*Math.sin(theta*97)))}
  g.lineTo(W,H);g.fillStyle=['#80989b','#4e7066','#264d41'][j];g.fill()
 }
 rect('#638346',0,horizon,W,H);
 if(engineTest)runway(project,face,eye,horizon,focal);
 else{
 const step=4,base=Math.floor(d/step)*step;
 const outline=roadsideOutline(project,clipTile,base,horizon);
 face('#638346',[[0,H],...outline,[W,H]]);
 // Paint the entire forest behind the drivable surface, including overlapping bends.
 for(let i=76;i>=-3;i--){
  const t=base+i*step,k=t/step,a=q=>project(at(t,q,vergeHeight(q)));
  for(const q of [-1,1]){
    const m=(t+L)%L;
    if(pitZone(m))continue;
    const ki=((k%treeOK.length)+treeOK.length)%treeOK.length;if(!treeOK[ki][q===-1?0:1])continue;
    const p=a(q*(24+3*Math.sin(ki*7)));if(!p||p[2]<2)continue;
    const r=focal/p[2],h=r*(10+5*Math.sin(ki*4.51+q)),u=p[0],y=p[1];if(u<-h||u>W+h)continue;
    rect('#423f30',u-r*.13,y-h*.5,r*.26,h*.5);
    for(let j=0;j<3;j++){let w=h*(.26-.05*j),f=y-h*(.09+.19*j);poly(['#143c2c','#1c4935','#28563a'][j],u-w,f,u,f-h*.54,u+w,f)}
  }
 }
 // Stop at the first reversal in depth or a crest hiding the next section.
 // This keeps the rendered road connected through tight bends and hills.
 let visibleEnd=76,previous=null,crest=Infinity;
 for(let i=0;i<=76;i++){
  const p=project(at(base+i*step));
  if(!p||p[2]<1)continue;
  if(previous&&(p[2]<=previous[2]||p[1]>crest+Math.max(2,H*.004))){visibleEnd=i-2;break}
  crest=Math.min(crest,p[1]);previous=p
 }
 for(let i=visibleEnd;i>=-3;i--){
  const t=base+i*step,k=Math.round(t/step),a=(q,h=0)=>project(at(t,q,h)),b=(q,h=0)=>project(at(t+step,q,h));
  const mid=a(0),next=b(0);if(mid&&next&&next[2]<mid[2])continue;
  const strip=(l,r,col,y=0,z=0)=>{
    const pts=[a(l,y),a(r,z),b(r,z),b(l,y)];
    if(pts.includes(null)){
     const clipped=clipTile([pts[0]||project(at(t,l,y),true),pts[1]||project(at(t,r,z),true),
       pts[2]||project(at(t+step,r,z),true),pts[3]||project(at(t+step,l,y),true)]);
     if(clipped.length>=3)face(col,clipped);
     return
    }
    face(col,pts);
    // Cover subpixel gaps at adjacent asphalt tiles without widening kerbs.
    if(l===-6&&r===6&&pts.every(Boolean)){
     g.strokeStyle=col;g.lineWidth=1.25;g.beginPath();
     g.moveTo(pts[2][0],pts[2][1]);g.lineTo(pts[3][0],pts[3][1]);g.stroke()
    }
  };
  // Extend the outside terrain downwards at the far visible edge.
  if(i===visibleEnd){const l=a(-barrier),r=a(barrier);if(l&&r)face('#638346',[l,r,[r[0],H],[l[0],H]])}
  for(const q of [-barrier,barrier]){
   const p=a(q),r=b(q);
   if(p&&r)face('#638346',[p,r,[r[0],H],[p[0],H]])
  }
  strip(-barrier,barrier,k%2?'#72974b':'#71954c');strip(-8,8,'#8b9689');strip(-7,7,Math.abs(curvatureAt(t+2))>.0015?(k%2?'#efc03b':'#cd4433'):'#929d99');strip(-6.14,6.14,'#ecebe6');strip(-6,6,k%5===0?'#454b4f':'#43484d');
  // Subtle wheel paths provide visual texture without expensive grain shaders.
  strip(-2.25,-1.92,k%2?'#40464a':'#41474b');strip(1.92,2.25,k%2?'#40464a':'#41474b');
  const details=scenery.get((k+L/4)%(L/4));
  if(details)for(const [color,corners] of details){
   const vertices=corners.map(point=>project(point,true));
   const pts=vertices.some(p=>p[2]<near)?clipTile(vertices):vertices;
   if(pts.length>=3)face(color,pts)
  }
  if(window.showLine&&i>=0&&i<39){
   const left=guideOffset(t),right=guideOffset(t+2);
   const p=a(left-.34),r=a(left+.34),s=project(at(t+2,right+.29)),u=project(at(t+2,right-.29));
   if(p&&r&&s&&u)face(guideColors[guideTone(t,v)],[p,r,s,u])
  }
  if(t%L===0)face('#fff',[a(-6),a(6),project(at(.55,6)),project(at(.55,-6))]);
  for(let q of [-1,1]){
   const wall=q*barrier,red=Math.floor(((t+L)%L)/8)%2;
   strip(wall,wall,'#363d42',-.28,.17);
   strip(wall,wall,red?'#c53030':'#e6ad32',.15,1.12);
   strip(wall,wall+q*.55,red?'#fb6550':'#ffdc69',1.12,1.12);

  }
 }
 }
 const origin=at(d,x),ang=angle(d)+(window.bodyYaw||0),ca=Math.cos(ang),sa=Math.sin(ang),slope=(height(d+1)-height(d-1))*.5;
 const transform=([u,z,h])=>project([origin[0]+z*ca-u*sa,origin[1]+z*sa+u*ca,origin[2]+h+z*slope]);
 face('#171a1d99',[[-1,-2.32,0],[1,-2.32,0],[1,2.4,0],[-1,2.4,0]].map(transform));
 const draw=[];
 for(let [col,vertices] of carFaces){
  const pts=vertices.map(transform);if(pts.some(p=>!p))continue;
  draw.push([pts.reduce((n,p)=>n+p[2],0)/pts.length,col,pts])
 }
 draw.sort((a,b)=>b[0]-a[0]);for(let [,color,pts] of draw)face(color,pts)
}
window.softwareSpa=paint;
