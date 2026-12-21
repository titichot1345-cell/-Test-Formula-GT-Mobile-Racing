"""Regenerate compact, in-page layout controls for the optional Three.js preview."""
from pathlib import Path
import json,math,re
root=Path(__file__).resolve().parents[1]
data=root/'data'
controls=json.loads((data/'controls.json').read_text())
out=[]
for r in json.loads((data/'dossiers.json').read_text())['tracks']:
    id=r['id']
    a=controls[id]
    x0,y0=a[0]
    xy=[((x-x0)*111320*math.cos(math.radians(y0)),(y0-y)*111132) for x,y in a]
    tx,ty=[(max(v)+min(v))/2 for v in zip(*xy)]
    points=[[round(x-tx,1),round(y-ty,1)] for x,y in xy]
    item={k:r[k] for k in ('id','city','country','m','theme')}
    if id!='SPA':item['points']=points
    out.append(item)
path=root.parent/'web/index.html'
s=path.read_text()
path.write_text(re.sub(r'const trackList=.*?; // GENERATED', 'const trackList='+json.dumps(out,ensure_ascii=False,separators=(',',':'))+'; // GENERATED',s))
