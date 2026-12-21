# Offline route derivation for the supplied Spa 2022 GLB only. Requires NumPy and SciPy.
import numpy as np,json,struct
from pathlib import Path
import sys
if len(sys.argv)!=3: raise SystemExit('Usage: python tools/generate_spa_route.py INPUT.glb OUTPUT.json')
p=Path(sys.argv[1])
with p.open('rb') as f:
 f.read(12); n,t=struct.unpack('<I4s',f.read(8)); d=json.loads(f.read(n)); f.read(8); buf=f.read()
def acc(i):
 a=d['accessors'][i]; b=d['bufferViews'][a['bufferView']]; dtype=np.dtype({5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]); cols={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; return np.ndarray((a['count'],cols),dtype,buf,b.get('byteOffset',0)+a.get('byteOffset',0),strides=(b.get('byteStride',cols*dtype.itemsize),dtype.itemsize)).copy()
def mesh(i):
 p=d['meshes'][i]['primitives'][0]; return acc(p['attributes']['POSITION']),acc(p['indices']).reshape(-1,3)
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components,dijkstra
v,t=mesh(9); _,ind,inv=np.unique(np.round(v,2),axis=0,return_index=True,return_inverse=True); w=v[ind]; t=inv[t]; e=np.unique(np.sort(np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]),axis=1),axis=0); g=coo_matrix((np.linalg.norm(w[e[:,0]]-w[e[:,1]],axis=1),(e[:,0],e[:,1])),shape=(len(w),len(w))).tocsr(); g=g+g.T
n,l=connected_components(g,directed=False); outer=np.where(l==0)[0]; print(len(outer))
# Start on main straight, around La Source, Eau Rouge, etc.
anchors=[(-280,-675),(-430,-915),(-450,-974),(-300,-910),(-160,-810),(20,-630),(175,-475),(200,-375),(360,-140),(480,240),(605,590),(620,650),(590,720),(590,810),(575,865),(335,1065),(265,1020),(390,890),(350,750),(290,500),(250,400),(150,350),(40,375),(-35,470),(-115,710),(-170,795),(-240,790),(-310,755),(-345,790),(-435,955),(-480,980),(-625,875),(-645,800),(-590,660),(-450,515),(-285,420),(-160,310),(-75,100),(-75,30),(-170,-180),(-200,-300),(-215,-445),(-155,-455),(-140,-475),(-180,-545),(-280,-675)]
ids=outer[cKDTree(w[outer,:2]).query(anchors)[1]]
seq=[]
for a,b in zip(ids[:-1],ids[1:]):
 dist,prev=dijkstra(g,indices=a,return_predecessors=True)
 if dist[b]>3*np.linalg.norm(w[a]-w[b])+100:
  print("bridge",w[a],w[b],dist[b]); seq.append(a); continue
 path=[b]
 while path[-1]!=a:
  path.append(prev[path[-1]])
  if path[-1]<0: raise Exception()
 seq.extend(path[::-1][:-1])
p=w[seq]; p=np.vstack([p,p[0]])
ds=np.linalg.norm(np.diff(p[:,:2],axis=0),axis=1); s=np.r_[0,np.cumsum(ds)]
print('outer len',s[-1])
# regular 2m samples, smooth tiny edge strip zigzag
from scipy.ndimage import gaussian_filter1d
count=round(s[-1]/2); ss=np.arange(count)*s[-1]/count
p=np.column_stack([np.interp(ss,s,p[:,i]) for i in range(3)])
p=gaussian_filter1d(p,1.5,axis=0,mode='wrap')
tangent=np.roll(p,-2,axis=0)-np.roll(p,2,axis=0); tangent=tangent[:,:2]/np.linalg.norm(tangent[:,:2],axis=1)[:,None]
# outer ring counterclockwise -> inside to left
area=np.sum(p[:,0]*np.roll(p[:,1],-1)-p[:,1]*np.roll(p[:,0],-1))/2
print('area',area)
normal=np.column_stack([-tangent[:,1],tangent[:,0]])*np.sign(area)
# other line nearest to nominal 11m inside, then use width where reasonable
inner=w[np.isin(l,[1,3,4,18,379])]
target=p[:,:2]+normal*11
dist,ix=cKDTree(inner[:,:2]).query(target); diff=inner[ix,:2]-p[:,:2]; widths=np.sum(diff*normal,axis=1)
widths=np.where((dist<5)&(widths>6)&(widths<17),widths,11)
widths=gaussian_filter1d(widths,3,mode='wrap')
mid=p.copy(); mid[:,:2]+=normal*widths[:,None]*.5
mid[:,2]=np.where(dist<5,(p[:,2]+inner[ix,2])*.5,p[:,2])-.025
mid=gaussian_filter1d(mid,1,axis=0,mode='wrap')
# convert Blender z-up to Godot y-up. Resample as uniform arc length.
mid=mid[:,[0,2,1]]*np.array([1,1,-1])
m=np.vstack([mid,mid[0]]); s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(m,axis=0),axis=1))]
print('center length',s[-1], 'start',mid[0], 'width',widths.min(),widths.max())
count=round(s[-1]/4); ss=np.arange(count)*s[-1]/count
res=np.column_stack([np.interp(ss,s,m[:,i]) for i in range(3)])
half=np.interp(ss,s,np.r_[widths,widths[0]])*.5
out={'length':round(float(s[-1]),2),'points':np.round(np.c_[res,half],3).tolist()}
Path(sys.argv[2]).write_text(json.dumps(out,separators=(',',':'))+'\n')
