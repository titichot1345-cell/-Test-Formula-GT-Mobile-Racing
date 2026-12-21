"""Generate editable prototype circuits. Distances in m. Run with Python, NumPy, SciPy, Shapely 2."""
import json,math
from pathlib import Path
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d
from shapely.geometry import LineString
from scipy.spatial import cKDTree
ROOT=Path(__file__).resolve().parents[1]
data=ROOT/'data'
tracks=json.loads((data/'dossiers.json').read_text())['tracks']
controls=json.loads((data/'controls.json').read_text())
def length(p):return np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
def curve(row):
    key=row['id']; L=row['m']
    ll=np.array(controls[key])
    p=(ll-ll[0])*[111320*np.cos(np.radians(ll[0,1])),-111132]
    assert np.allclose(p[0],p[-1])
    t=length(p);keep=np.r_[True,np.diff(t)>.01];p=p[keep];t=t[keep]
    # Periodic cubic, sampled by arc length. Limit overshoot via a dense linear prior.
    q=np.linspace(0,t[-1],L,endpoint=False)
    a=np.stack([np.interp(q,t,z) for z in p.T],axis=1)
    a=gaussian_filter1d(a,5,mode='wrap',axis=0)
    t=length(np.vstack([a,a[0]]))
    spline=CubicSpline(t,np.vstack([a,a[0]]),bc_type='periodic')
    n=math.ceil(L/4);u=np.arange(n)/n
    x=spline(t[-1]*u);x-=x[0].copy()
    x*=L/length(np.vstack([x,x[0]]))[-1]
    tang=np.roll(x,-1,0)-np.roll(x,1,0);tang/=np.linalg.norm(tang,axis=1)[:,None]
    normals=np.column_stack([-tang[:,1],tang[:,0]])
    k=np.sum((np.roll(tang,-1,0)-np.roll(tang,1,0))*normals,axis=1)/(2*L/n)
    # No measured elevation model. Separate only true figure-eight crossing.
    h=np.zeros(n)
    if key=='SUZ':
        pairs=cKDTree(x).query_pairs(6)
        candidates=[(np.linalg.norm(x[i]-x[j]),i,j) for i,j in pairs if min(j-i,n-j+i)>50]
        _,i,j=min(candidates)
        h=9*np.cos(np.minimum(abs(u-u[j])*L/160,1)*np.pi/2)**2
    w=(row['width_ref_m'] or 12)/2
    widths=np.minimum(w+.30*np.sin(4*np.pi*u)**2, .73/np.maximum(.001,np.abs(k)))
    bank=np.clip(k*0.7,-.035,.035)
    # Select a straight, near the source seam if feasible. Keep the parallel corridor clear.
    tree=cKDTree(x);best=None
    for start in range(-90,91,3):
        I=np.arange(start-36,start+37)%n
        ramp=np.clip((36-np.abs(np.arange(-36,37)))/16,0,1)
        ramp=ramp*ramp*(3-2*ramp)
        for sign in [-1,1]:
            off=sign*(widths[I]+5)*ramp
            q=x[I]+normals[I]*off[:,None]
            if not LineString(q).is_simple:continue
            risk=np.max(np.abs(k[I])*np.abs(off))
            clearance=tree.query(q)[0]
            loss=np.max(abs(off)-clearance)
            score=loss*10+risk+abs(start)*.002
            if best is None or score<best[0]:best=(score,I,off,sign)
    _,I,off,sign=best
    pit=np.zeros(n);pit[I]=off
    ai=np.clip(-k*52,-1,1)*(widths-1.7)
    # Width, banking, curbs, route, boundary clearance and AI lateral target are estimates.
    a=np.column_stack([x,h,widths,bank,k,pit,ai])
    a=a.round(4)
    return a,int(I[0]),sign
if __name__=='__main__':
    report={}
    for r in tracks:
        c=r['id'];a,entry,side=curve(r)
        for j in [0,1,2,3,6,7]:a[:,j]=np.round(a[:,j],2)
        p=a[:,[0,1,2]];d=length(np.vstack([p,p[0]]))
        assert np.isfinite(a).all() and max(np.diff(d))<4.25 and min(np.diff(d))>3
        assert abs(d[-1]-r['m'])<2
        crossings=not LineString(np.vstack([p[:,:2],p[0,:2]])).is_simple
        assert crossings==(c=='SUZ'),c
        assert (abs(a[:,7])+1<a[:,3]).all()
        payload=dict(id=c,m=r['m'],entry=entry,side=side,theme=r['theme'],samples=a.tolist())
        (data/(c+'.json')).write_text(json.dumps(payload,separators=(',',':')))
        (ROOT/'scenes'/(c+'.tscn')).write_text(f'''[gd_scene load_steps=2 format=3]\n\n[ext_resource path="res://track.gd" type="Script" id="1"]\n\n[node name="{c}" type="Node3D"]\nscript = ExtResource("1")\ncode = "{c}"\n''')
        report[c]=dict(length_3d=round(d[-1],2),samples=len(p),min_half_width=float(min(a[:,3])),peak_grade=round(float(max(abs(np.diff(p[:,2])))/4),4),crossing=crossings,pit_entry_sample=entry)
    (data/'validation.json').write_text(json.dumps(report,indent=1))
    print(len(report),'circuits',sum(i['samples'] for i in report.values()),'samples')
