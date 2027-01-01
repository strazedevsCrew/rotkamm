"""Fetch only the 134 official LVermGeoRP survey files used by the build.
Optional offline development tool. Never run by the game. With --verify it
checks the local collection and never accesses the network.
"""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
from urllib.request import urlopen
import json,hashlib,time,sys
here=Path(__file__).resolve().parent
destination=here.parents[1]/'geo'
tiles=json.loads((here/'tiles.json').read_text('utf8'))
def valid(path,tile):
    if not path.is_file() or path.stat().st_size!=tile['bytes']:return False
    h=hashlib.sha256()
    with path.open('rb') as f:
        for buf in iter(lambda:f.read(1024*1024),b''):h.update(buf)
    return h.hexdigest()==tile['sha256']
def get(item):
    key,record=item
    url=record['url']
    path=destination/key
    if not path.resolve().is_relative_to(destination.resolve()):raise ValueError(key)
    if not url.startswith('https://geobasis-rlp.de/data/'):raise ValueError(url)
    if valid(path,record):return
    if '--verify' in sys.argv:raise RuntimeError('Missing or changed survey tile: '+key)
    if path.exists():raise RuntimeError('Local data differ. Please check '+key+' before fetching this version.')
    path.parent.mkdir(parents=True,exist_ok=True)
    partial=path.with_suffix(path.suffix+'.part')
    for attempt in range(3):
        try:
            with urlopen(url,timeout=120) as response,partial.open('wb') as target:
                for buf in iter(lambda:response.read(1024*1024),b''):target.write(buf)
            if not valid(partial,record):raise RuntimeError('The provider may have released a newer survey. Check '+key)
            partial.replace(path)
            print("Downloaded",key,flush=True)
            return
        except OSError:
            if attempt==2:raise
            time.sleep(2+attempt)
if __name__=='__main__':
    with ThreadPoolExecutor(3) as pool:list(pool.map(get,tiles.items()))
    print("Verified",len(tiles),"LVermGeoRP files",sum(v['bytes'] for v in tiles.values()),"bytes.")

