"""Download the CC0 photo scans for the ground, road and rock. Each goes into its own folder.
Usage: python -I build/scans_holen.py TARGET"""
import json,sys,urllib.request,zipfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
POLY=['asphalt_track','asphalt_02','leaves_forest_ground','mossy_rock','rock_face_03','gravel_floor_02','farm_soil','concrete_floor_worn_001']
AMBI=['Grass004','Ground037']
MAPS={'Diffuse':'c','nor_gl':'n','Rough':'r','AO':'a','Displacement':'h'}
def get(url,to):
    if to.exists() and to.stat().st_size>1000:return
    q=urllib.request.Request(url,headers={'User-Agent':'Mozilla/5.0'})
    with urllib.request.urlopen(q,timeout=180) as r:data=r.read()
    to.write_bytes(data)
def poly(name):
    d=root/name;d.mkdir(exist_ok=True);q=urllib.request.Request('https://api.polyhaven.com/files/'+name,headers={'User-Agent':'Mozilla/5.0'})
    files=json.load(urllib.request.urlopen(q,timeout=60));out=[]
    for key,short in MAPS.items():
        k=next((k for k in files if k.lower()==key.lower()),None)
        if not k:out.append('ohne '+key);continue
        kind='jpg' if short!='h' else ('png' if 'png' in files[k]['4k'] else 'jpg');get(files[k]['4k'][kind]['url'],d/(short+'.'+kind))
    return name,out
def ambi(name):
    d=root/name;d.mkdir(exist_ok=True);z=d/'a.zip';get(f'https://ambientcg.com/get?file={name}_4K-JPG.zip',z)
    with zipfile.ZipFile(z) as a:
        for n in a.namelist():
            for key,short in (('_Color.','c'),('_NormalGL.','n'),('_Roughness.','r'),('_AmbientOcclusion.','a'),('_Displacement.','h')):
                if key in n:(d/(short+'.jpg')).write_bytes(a.read(n))
    z.unlink();return name,[]
root=Path(sys.argv[1]);root.mkdir(exist_ok=True)
with ThreadPoolExecutor(5) as pool:
    for job in [pool.submit(poly,n) for n in POLY]+[pool.submit(ambi,n) for n in AMBI]:
        try:print(*job.result(),flush=True)
        except Exception as e:print('FEHLER',e,flush=True)
