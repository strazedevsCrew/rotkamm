"""Cut the two pit gates and grade the strip beside T13, after the survey build.
Works only on generated ROTKAMM stream files, never on source geodata.
"""
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
import struct,zstandard as zstd,sys
OUT=Path(__file__).resolve().parents[2]/'game'/'assets'/'eifel'
apply='--apply' in sys.argv
with (OUT/'course.dat').open('rb') as f:
    count,length=struct.unpack('<If',f.read(8))
    data=np.fromfile(f,'<f4',count*10).reshape(-1,10)
tree=cKDTree(data[:,[0,2]])
def projection(p):
    dist,j=tree.query(p[:,[0,2]],workers=1)
    o=data[j,:3]
    f=data[j,3:6]
    r=data[j,6:9]
    d=p-o
    x=(d[:,0]*r[:,0]+d[:,2]*r[:,2])/np.maximum(.7,1.-r[:,1]**2)
    a=d[:,0]*f[:,0]+d[:,2]*f[:,2]
    s=((j*length/count+length/2)%length)-length/2+a
    deck=o[:,1]+x*r[:,1]+a*f[:,1]
    return s,x,p[:,1]-deck
def gate(s,x):
    return (x>4.5)&(((s>-178)&(s<-126))|((s>-47)&(s<-9)))
def bay(s,x):
    return (s>-183)&(s<-2)&(x>5.3)&(x<25.5)
def scan(kind):
    path=OUT/(kind+'.dat')
    src=path.read_bytes()
    target=bytearray(src[:8])
    n,version=struct.unpack('<II',src[:8])
    assert version==1
    pos=8
    dec=zstd.ZstdDecompressor()
    enc=zstd.ZstdCompressor(level=7)
    count=0
    removed=0
    for _ in range(n):
        start=pos
        code,flags=struct.unpack_from('<II',src,pos)
        pos+=8
        parts=[]
        for i in range(1 if kind=='stands' else 3+flags.bit_count()):
            raw,packed=struct.unpack_from('<II',src,pos)
            parts.append(src[pos:pos+8+packed])
            pos+=8+packed
        replace=-1
        if kind!='surface' or code in (2,3):
            f=np.frombuffer(dec.decompress(parts[0][8:]),'<f4')
            if kind=='stands':
                data=f.reshape(-1,16 if code<4 else 12)
                p=data[:,[3,7,11]]
            else:p=f.reshape(-1,3)
            if np.any((p[:,0]>-855)&(p[:,0]<-626)&(p[:,2]>2210)&(p[:,2]<2340)):
                s,x,h=projection(p)
                if kind=='stands':
                    skip=gate(s,x) if code>=4 else bay(s,x)
                    if skip.any():
                        raw=data[~skip].tobytes()
                        replace=0
                        removed+=skip.sum()
                elif kind=='surface':
                    tri=np.frombuffer(dec.decompress(parts[2][8:]),'<i4').reshape(-1,3)
                    skip=gate(s[tri].mean(axis=1),x[tri].mean(axis=1))
                    if skip.any():
                        raw=tri[~skip].tobytes()
                        replace=2
                        removed+=skip.sum()
                elif kind=='terrain':
                    adjust=(h>-.185)&bay(s,x)
                    if adjust.any():
                        p=p.copy()
                        p[adjust,1]-=h[adjust]+.19
                        raw=p.tobytes()
                        replace=0
                        removed+=adjust.sum()
                elif kind=='buildings':
                    close=bay(s,x)&(h>-2.)
                    if close.any():
                        print('Adjacent structures',close.sum(),s[close].min(),s[close].max(),x[close].min(),x[close].max(),h[close].max())
        if replace>=0:
            if not raw:continue
            packed=enc.compress(raw)
            parts[replace]=struct.pack('<II',len(raw),len(packed))+packed
            target+=src[start:start+8]+b''.join(parts)
        else:target+=src[start:pos]
        count+=1
    assert pos==len(src)
    struct.pack_into('<I',target,0,count)
    print(kind,'changes',removed,'parts',n,'to',count)
    if apply and removed:
        dst=path.with_suffix('.dat.tmp')
        dst.write_bytes(target)
        dst.replace(path)
    return int(removed)
if __name__=='__main__':
    total=sum(scan(k) for k in ('surface','terrain','buildings','stands'))
    if total and not apply:sys.exit(1)

