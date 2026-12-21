import bpy,sys,math,json,struct
from pathlib import Path
from mathutils import Vector
from math import sin,cos,pi
root=Path(__file__).resolve().parents[1]
dst=root/'models';dst.mkdir(exist_ok=True)
blends=root/'blends';blends.mkdir(exist_ok=True)
names='REFERENCE TERRAIN TRACK_SURFACE KERBS TRACK_MARKINGS PIT_LANE BARRIERS FENCES BUILDINGS GRANDSTANDS LIGHTING VEGETATION PROPS COLLISION EXPORT'.split()
def mesh(label,group,colour,verts,faces,uv=False):
    if not faces:return
    m=bpy.data.meshes.new(code+'_'+label)
    m.from_pydata(verts,[],faces)
    if m.validate():raise ValueError(label)
    ob=bpy.data.objects.new(m.name,m);groups[group].objects.link(ob)
    mat=bpy.data.materials.get(colour) or bpy.data.materials.new(colour)
    mat.diffuse_color=tuple((int(colour[i:i+2],16)/255)**2.2 for i in (0,2,4))+(1,)
    mat.roughness=.82;m.materials.append(mat)
    layer=m.uv_layers.new()
    for lp in m.loops:
        j=lp.vertex_index
        layer.data[lp.index].uv=(j%2,(j//2)*.5) if uv else m.vertices[j].co.xy*.2
    ob.select_set(True)
    return ob
def point(i,q=0,h=0):
    x,y,z,w,b,k,p,a=rows[i%n];return Vector((x,-y,z+h+b*q))+rights[i%n]*q
def band(label,group,col,edge,enabled=lambda i:True):
    verts=[];faces=[]
    for i in range(n+1):
        l,r,y,z=edge(i%n)
        verts.extend([point(i,l,y),point(i,r,z)])
        if i<n and enabled(i):
            j=2*i;faces.append((j,j+1,j+3,j+2))
    return mesh(label,group,col,verts,faces,True)
def boxes(label,group,col,seq):
    verts=[];faces=[]
    for i,q,h,w,d,z in seq:
        base=point(i,q,h);r=rights[i%n];f=Vector((-r.y,r.x,0))
        j=len(verts)
        for u in (0,z):
            for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]:
                verts.append(base+r*a*w*.5+f*b*d*.5+Vector((0,0,u)))
        for face in [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]:faces.append(tuple(j+x for x in face))
    mesh(label,group,col,verts,faces)
def make(c):
    global rows,n,rights,code,groups
    code=c;bpy.ops.wm.read_factory_settings(use_empty=True)
    s=bpy.context.scene;s.unit_settings.system='METRIC';s.unit_settings.scale_length=1
    s.render.fps=60;bpy.context.preferences.filepaths.save_version=0
    groups=[]
    for i,name in enumerate(names):
        g=bpy.data.collections.new('%02d_%s'%(i,name));s.collection.children.link(g);groups.append(g)
    spec=json.loads((root/'data'/(code+'.json')).read_text());rows=spec['samples'];n=len(rows)
    side=spec['side'];ent=spec['entry'];theme=spec['theme']
    rights=[]
    for i in range(n):
        a=rows[i-1];b=rows[(i+1)%n]
        rights.append(Vector((a[1]-b[1],a[0]-b[0],0)).normalized())
    path=bpy.data.curves.new(code+'_control','CURVE');path.dimensions='3D';path.resolution_u=6
    sp=path.splines.new('BEZIER');ids=list(range(0,n,3));sp.bezier_points.add(len(ids)-1);sp.use_cyclic_u=True
    for bp,i in zip(sp.bezier_points,ids):
        bp.co=point(i);bp.handle_left_type=bp.handle_right_type='AUTO'
    groups[0].objects.link(bpy.data.objects.new(code+'_centre',path))
    W=lambda i:rows[i][3]
    def barrier(i,q):
        return q*min(max(W(i)+2.8, q*rows[i][6]+3.6),.92/max(.0001,abs(rows[i][5])))
    road=band('ROAD',2,'4B5057',lambda i:(-W(i),W(i),0,0))
    for q in [-1,1]:
        def strip(i,a,b,h=0,z=0):return (a,b,h,z) if q>0 else (b,a,z,h)
        band('EDGE'+str(q),4,'FAFAED',lambda i:strip(i,q*(W(i)-.15),q*W(i),.018,.018))
        band('RUNOFF'+str(q),1,'B59870' if 'desert' in theme or theme=='dunes' else '59804B',lambda i:strip(i,q*W(i),barrier(i,q),-.02,-.02))
        for parity,col in enumerate(['EB3833','F1F0D8']):
            band('KERB_%s_%s'%(q,parity),3,col,lambda i:strip(i,q*W(i),q*(W(i)+.84),.02,.09),lambda i:i%2==parity and q*rows[i][5]>.003 and abs(rows[i][6])<1)
        band('WALL'+str(q),6,'A5B4C2',lambda i:strip(i,barrier(i,q),barrier(i,q),1.12,-.12))
        band('RAIL'+str(q),7,'394456',lambda i:strip(i,barrier(i,q),barrier(i,q),2.1,2.01))
    band('PIT',5,'646B75',lambda i:(rows[i][6]-2.8,rows[i][6]+2.8,.031,.031),lambda i:(i-ent)%n<72)
    band('PIT_WALL',6,'D6DCDA',lambda i:(side*(W(i)+1.6),side*(W(i)+1.6),0,1.1),lambda i:17<=(i-ent)%n<55)
    boxes('GARAGES',8,'394955',[(ent+i,side*(W((ent+i)%n)+13),0,8,6.9,4) for i in range(17,56,2)])
    boxes('BOX_GRID',5,'FFCE41',[(ent+i,side*(W((ent+i)%n)+6.6),.045,1.55,4,.025) for i in range(17,56,2)])
    boxes('STANDS',9,'326691',[(ent+i,-side*(W((ent+i)%n)+9+j*2),0,2,7,1+j*.9) for i in range(18,54,2) for j in range(4)])
    boxes('GRID',4,'EFEFE7',[(n-3-i*2,(-1)**i*2.4,.025,2,.19,.012) for i in range(20)])
    boxes('FINISH',4,'FFFFFF',[(0,0,.05,W(0)*2,.45,.02)])
    boxes('POLES',10,'CAD4DF',[(i,(-1)**i*16,0,.24,.24,8) for i in range(0,n,15 if 'night' in theme else 69)])
    urban=theme in ['city','old-town','skyline-night','neon-night','harbour','marina-night']
    # Keep scenery away from all road segments including hairpins.
    from mathutils.kdtree import KDTree
    tree=KDTree(n)
    for i in range(n):tree.insert(point(i),i)
    tree.balance()
    props=[]
    for i in range(0,n,7 if urban else (29 if 'desert' in theme else 5)):
        q=(1 if (i*7)%13<6 else -1)*(36+12*sin(i*.72))
        if tree.find(point(i,q))[2]<22 or (i-ent)%n<75:continue
        h=4+((i+ord(code[0]))*71%17)
        props.append((i,q,-1,10 if urban else 2.5,8 if urban else 2.5,h*2 if urban else h*.5))
    boxes('DISTRICT' if urban else 'GROVE',8 if urban else 11,'536479' if urban else '296043',props)
    if c=='MON':boxes('TUNNEL',12,'606873',[(i,0,5,17,4.6,.55) for i in range(int(n*.4),int(n*.46))])
    for ob in list(bpy.context.selected_objects):
        if ob.name.startswith(tuple(code+'_'+x for x in ['ROAD','KERB','WALL','PIT_WALL','PIT'])) and 'BOX' not in ob.name:
            proxy=ob.copy();proxy.name=code+'_COLLISION_'+ob.name[4:];groups[13].objects.link(proxy);proxy.hide_render=True;proxy.hide_set(True);proxy.select_set(False)
    lod=road.copy();lod.name=code+'_LOD1';groups[14].objects.link(lod);lod.modifiers.new('Simplify','DECIMATE').ratio=.45;lod.hide_render=True;lod.hide_set(True)
    bpy.ops.wm.save_as_mainfile(filepath=str(blends/(code+'.blend')),compress=True)
    out=dst/(code+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(out),export_format='GLB',use_selection=True,export_yup=True,export_cameras=False,export_lights=False)
    b=out.read_bytes();assert struct.unpack_from('<4sII',b)==(b'glTF',2,len(b))
    j=json.loads(b[20:20+struct.unpack_from('<I',b,12)[0]])
    assert any(m['name'].endswith('_ROAD') for m in j['meshes'])
    print('EXPORTED',c,len(b),flush=True)
for code in sys.argv[sys.argv.index('--')+1:] or json.loads((root/'data/controls.json').read_text()):make(code)
