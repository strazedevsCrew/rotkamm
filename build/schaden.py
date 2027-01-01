"""Writes the deformation fields of damage.py into the finished car files,
without building the cars again. Positions and normals of every damage channel
are replaced, everything else in the GLB files stays as it is.
python build/schaden.py"""
import json,struct,sys
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).parent))
from damage import NAMES,dent
OUT=Path(__file__).resolve().parents[1]/'game'/'assets'/'models'
FILES={'vela':0,'orsa':1,'kiro':2,'vanta':3,'lcgt3':4,'vela_lod':0,'orsa_lod':1,'kiro_lod':2,'vanta_lod':3,'lcgt3_lod':4,'cockpit':0,'vanta_cockpit':3,'lcgt3_cockpit':4,'eklasse':5,'eklasse_lod':5,'eklasse_cockpit':5}
WIDTH={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
blender=lambda a:np.stack((a[:,0],-a[:,2],a[:,1]),1)
game=lambda a:np.stack((a[:,0],a[:,2],-a[:,1]),1)
def field(v,n,i,car,name):
    d=dent(v,i,car,name).astype('f8')
    if np.abs(d).max()<.0004:return None,None
    # The normal follows the gradient of the field, whatever the mesh density.
    e=.004;J=np.empty((len(v),3,3))
    for k in range(3):
        o=np.zeros(3);o[k]=e
        J[:,:,k]=(dent(v+o,i,car,name).astype('f8')-dent(v-o,i,car,name))/(2*e)
    J+=np.eye(3)
    m=np.einsum('vji,vj->vi',np.linalg.inv(J),n)
    m/=np.maximum(1e-9,np.linalg.norm(m,axis=1))[:,None]
    return d,m-n
def rewrite(file,car):
    b=file.read_bytes();l=struct.unpack('<I',b[12:16])[0];j=json.loads(b[20:20+l]);data=b[28+l:]
    def read(i):
        a=j['accessors'][i];assert a['componentType']==5126 and 'sparse' not in a
        v=j['bufferViews'][a['bufferView']];w=WIDTH[a['type']];assert v.get('byteStride',4*w)==4*w
        return np.frombuffer(data,'<f4',a['count']*w,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,w).astype('f8')
    views=[];acc=[];blob=bytearray();seen={};moved=0
    def view(raw,target=None):
        while len(blob)%4:blob.append(0)
        views.append(dict(buffer=0,byteOffset=len(blob),byteLength=len(raw),**({'target':target} if target else {})))
        blob.extend(raw);return len(views)-1
    old={}
    def keep_view(i):
        if i not in old:
            v=j['bufferViews'][i];o=v.get('byteOffset',0);k=view(data[o:o+v['byteLength']],v.get('target'))
            if 'byteStride' in v:views[k]['byteStride']=v['byteStride']
            old[i]=k
        return old[i]
    def keep(i):
        if i not in seen:
            a=dict(j['accessors'][i])
            if 'bufferView' in a:a['bufferView']=keep_view(a['bufferView'])
            if 'sparse' in a:
                s=json.loads(json.dumps(a['sparse']))
                for q in ('indices','values'):s[q]['bufferView']=keep_view(s[q]['bufferView'])
                a['sparse']=s
            acc.append(a);seen[i]=len(acc)-1
        return seen[i]
    def delta(d,count,box):
        a=dict(componentType=5126,count=count,type='VEC3')
        if box:a.update(min=[0.,0.,0.],max=[0.,0.,0.])
        if d is not None:
            d=d.astype('<f4');hit=np.flatnonzero(np.abs(d).max(1)>(2e-5 if box else 2e-4))
            if len(hit):
                full=np.zeros_like(d);full[hit]=d[hit]
                if box:a.update(min=full.min(0).tolist(),max=full.max(0).tolist())
                if len(hit)>count*.7:a['bufferView']=view(full.tobytes())
                else:a['sparse']=dict(count=len(hit),indices=dict(bufferView=view(hit.astype('<u4').tobytes()),componentType=5125),values=dict(bufferView=view(d[hit].tobytes())))
        acc.append(a);return len(acc)-1
    for node in j['nodes']:
        if 'mesh' not in node:continue
        mesh=j['meshes'][node['mesh']];names=mesh.get('extras',{}).get('targetNames',[])
        for p in mesh['primitives']:
            if p.get('targets') and names[0] not in NAMES:
                # Wiper positions and other shapes that are not damage.
                p['targets']=[{k:keep(i) for k,i in t.items()} for t in p['targets']]
            elif p.get('targets'):
                v=blender(read(p['attributes']['POSITION']));n=blender(read(p['attributes']['NORMAL']));new=[]
                assert len(names)==len(p['targets'])
                for name in names:
                    if name not in NAMES:raise SystemExit(f'{file.name} {node["name"]}: {name}')
                    d,m=field(v,n,NAMES.index(name),car,node['name'])
                    if d is not None:
                        far=float(np.linalg.norm(d,axis=1).max())
                        if far>.6:print('  wide',node['name'],name,round(far,2))
                        moved=max(moved,far)
                    new.append({'POSITION':delta(None if d is None else game(d),len(v),True),'NORMAL':delta(None if m is None else game(m),len(v),False)})
                p['targets']=new
            p['attributes']={k:keep(i) for k,i in p['attributes'].items()}
            if 'indices' in p:p['indices']=keep(p['indices'])
    assert not j.get('skins') and not j.get('animations')
    for im in j.get('images',[]):
        if 'bufferView' in im:im['bufferView']=keep_view(im['bufferView'])
    j['accessors']=acc;j['bufferViews']=views
    while len(blob)%4:blob.append(0)
    j['buffers']=[{'byteLength':len(blob)}]
    t=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();t+=b' '*(-len(t)%4)
    file.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(t)+len(blob))+struct.pack('<I4s',len(t),b'JSON')+t+struct.pack('<I4s',len(blob),b'BIN\0')+blob)
    print(f'{file.name:22} {len(b)>>10:6} -> {file.stat().st_size>>10:6} KB  largest shift {moved*100:.1f} cm',flush=True)
if __name__=='__main__':
    from concurrent.futures import ThreadPoolExecutor
    want=sys.argv[1:] or list(FILES)
    with ThreadPoolExecutor(4) as pool:list(pool.map(lambda f:rewrite(OUT/(f+'.glb'),FILES[f]),want))
