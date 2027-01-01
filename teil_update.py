"""Build small update packages: only what changed since an older release.
Usage: python teil_update.py OLD_VERSION [OLD_VERSION ...]
Needs release/alt/VERSION/Rotkamm-Windows.zip for each old version and the
finished release/Rotkamm-Windows.zip. Writes release/Rotkamm-Teil-VERSION.zip."""
import hashlib,json,re,sys,zipfile
from pathlib import Path
from pck_teile import parts
root=Path(__file__).resolve().parent;release=root/'release';TOP='Rotkamm/';BLOCK=65536
sha=lambda b:hashlib.sha256(b).hexdigest()
def program(old,new):
    """Runs of [1,offset,length] from the old program and [0,offset,length] from the new data."""
    bo,po=parts(old);bn,pn=parts(new);have={}
    for _,s,z,_ in po:have.setdefault((z,hashlib.sha256(old[s:s+z]).digest()),s)
    runs=[];data=bytearray()
    def copy(at,n):
        if runs and runs[-1][0]==1 and runs[-1][1]+runs[-1][2]==at:runs[-1][2]+=n
        elif n:runs.append([1,at,n])
    def fresh(b):
        if not b:return
        if runs and runs[-1][0]==0:runs[-1][2]+=len(b)
        else:runs.append([0,len(data),len(b)])
        data.extend(b)
    at=0
    while at<bn:
        n=min(BLOCK,bn-at);b=new[at:at+n]
        if at+n<=bo and old[at:at+n]==b:copy(at,n)
        else:fresh(b)
        at+=n
    for _,s,z,_ in sorted(pn,key=lambda p:p[1]):
        if s<at:continue   # the same content stored once for two names
        fresh(new[at:s]);b=new[s:s+z];k=have.get((z,hashlib.sha256(b).digest())) if z>64 else None
        if k is None:fresh(b)
        else:copy(k,z)
        at=s+z
    fresh(new[at:]);return runs,bytes(data)
def build(version):
    target=release/('Rotkamm-Teil-'+version+'.zip')
    with zipfile.ZipFile(release/'alt'/version/'Rotkamm-Windows.zip') as a,zipfile.ZipFile(release/'Rotkamm-Windows.zip') as b:
        guide=b.read(TOP+'Spielanleitung.txt').decode('utf-8-sig').split()[1]
        assert a.read(TOP+'Spielanleitung.txt').decode('utf-8-sig').split()[1]==version
        plan={'from':version,'to':guide,'same':[],'files':[]};data=bytearray();names=set(a.namelist())
        for n in b.namelist():
            new=b.read(n);old=a.read(n) if n in names else None;name=n.removeprefix(TOP)
            if old==new:
                plan['same'].append({'name':name,'sha':sha(new)});continue
            if name=='Rotkamm.exe':runs,extra=program(old,new);source=sha(old)
            else:runs,extra,source=([[0,0,len(new)]] if new else []),new,''
            for r in runs:
                if r[0]==0:r[1]+=len(data)
            data.extend(extra)
            # Put it together once more, the way the game does.
            check=b''.join((old if r[0] else data)[r[1]:r[1]+r[2]] for r in runs)
            assert check==new,name
            plan['files'].append({'name':name,'size':len(new),'sha':sha(new),'old':source,'runs':runs})
    with zipfile.ZipFile(target,'w',zipfile.ZIP_DEFLATED,compresslevel=9) as z:
        z.writestr('teil.json',json.dumps(plan,separators=(',',':')));z.writestr('daten',bytes(data))
    print(target.name,version,'->',guide,target.stat().st_size,'bytes,',len(plan['files']),'changed files,',sum(len(f['runs']) for f in plan['files']),'runs')
    return target
if __name__=='__main__':
    assert sys.argv[1:] and all(re.fullmatch(r'\d+\.\d+\.\d+',v) for v in sys.argv[1:])
    for v in sys.argv[1:]:build(v)
