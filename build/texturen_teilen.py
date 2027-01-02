"""Let the models share the surfaces in game/assets/surface instead of carrying copies.
python texturen_teilen.py [model.glb ...]   (run again after every Blender export)
An embedded picture with a shared name becomes a reference, its bytes leave the file."""
import sys,json,struct,pathlib
ROOT=pathlib.Path(__file__).resolve().parents[1]/'game/assets'
SHARED=['leder_n','mikrofaser_n','paint_n','metal_n','carbon_n','carbon_c','esche_n','esche_c','himmel_n','lochleder_n','lochleder_c','granite_c','granite_n']
def share(path):
    b=path.read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);at=20+n
    size=struct.unpack_from('<I',b,at)[0];data=b[at+8:at+8+size]
    gone=set()
    for im in j.get('images',[]):
        if im.get('name') in SHARED and 'bufferView' in im:
            gone.add(im.pop('bufferView'));im.pop('mimeType',None);im['uri']='../surface/'+im['name']+'.png'
    if not gone:return print(path.name,'nothing to share')
    out=bytearray();new={};views=[]
    for i,v in enumerate(j['bufferViews']):
        if i in gone:continue
        o=v.get('byteOffset',0);out+=bytes(-len(out)%8);new[i]=len(views)
        views.append({**v,'byteOffset':len(out)});out+=data[o:o+v['byteLength']]
    def walk(x):
        if isinstance(x,dict):
            if 'bufferView' in x:x['bufferView']=new[x['bufferView']]
            for v in x.values():walk(v)
        elif isinstance(x,list):
            for v in x:walk(v)
    j['bufferViews']=[];walk(j);j['bufferViews']=views;out+=bytes(-len(out)%4);j['buffers'][0]['byteLength']=len(out)
    head=json.dumps(j,separators=(',',':'),ensure_ascii=False).encode();head+=b' '*(-len(head)%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(head)+len(out))+struct.pack('<I4s',len(head),b'JSON')+head+struct.pack('<I4s',len(out),b'BIN\0')+out)
    print(path.name,len(gone),'shared',len(b)//1024,'->',path.stat().st_size//1024,'KB')
for p in [pathlib.Path(a) for a in sys.argv[1:]] or sorted((ROOT/'models').glob('*.glb')):share(p)
