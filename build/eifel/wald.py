"""Place every surveyed tree. Writes game/assets/eifel/wald.dat with two kinds of blocks:
0 = far chunk of 256 m, all species mixed, 20 floats per tree (transform, tint, atlas data);
1 = near cell of 32 m and one variant, 16 floats per tree, only close to the track."""
from streams import *
from flaechen import X0,Y0,items,polygon
from scipy.ndimage import uniform_filter
import shapely
NAMES=['Fichte0','Fichte1','Fichte2','Kiefer0','Buche0','Buche1','Buche2','Eiche0','Strauch0','Strauch1']
META=json.loads((OUT/'wald.json').read_text('utf8'))
NEAR=300.
rng=np.random.default_rng(20832)
def main():
    t=Track();T=np.load(CACHE/'baeume.npy');fence=np.load(CACHE/'zaun.npy')
    cover=np.load(CACHE/'flaechen.npy',mmap_mode='r');canopy=np.load(CACHE/'canopy.npy').astype('f')*.25
    dense=uniform_filter((canopy>4).astype('f'),21)
    i=np.clip((T[:,0]-X0).astype(int),0,7999);j=np.clip((T[:,1]-Y0).astype(int),0,6999);h=T[:,2]
    xy=(T[:,:2]-[E,N])*t.scale;dist,k,deck,road,rail=t.proximity(xy)
    rel=xy-t.path[k,:2];side=((rel*t.path[k,6:8]).sum(axis=1)>=0).astype(int);delta=dist-rail
    keep=(dist<1750)&(delta>.9)
    # Rails, fences, cars and campers rise out of the surface model as well. They are not trees.
    line=fence[k,side];keep&=~((h<7)&(line[:,1]>0)&(np.abs(delta-line[:,0])<1.5))&~((h<2.3)&(delta<2.))
    keep&=~((np.max(cover[j,i,:2],axis=1)>110)&(h<4.8))&~((np.max(cover[j,i,:2],axis=1)>170)&(h<9)&(dense[j,i]<.25))
    gates=[p.buffer(4) for o in items() if o['t'].get('man_made')=='bridge' for p in [polygon(o)] if p is not None]
    for p in gates:keep&=~shapely.contains_xy(p,T[:,0],T[:,1])
    keep&=~((np.hypot(T[:,0]-354394,T[:,1]-5579198)<33)&(T[:,1]<5579232))
    pit=(np.minimum(t.s[k],TARGET-t.s[k])<185)&(side==1)&(dist<27);keep&=~pit
    chance=np.interp(dist,[0,260,520,1000,1750],[1,1,.6,.4,.26]);keep&=rng.random(len(h))<chance
    # Bushes under the edge of the wood, which the survey from above cannot see.
    edge=np.flatnonzero(keep&(h>9)&(dist<48)&(delta>2.2));extra=rng.choice(edge,int(len(edge)*.55),replace=False)
    bx=xy[extra]+rng.normal(0,2.3,(len(extra),2));bd,bk,_,_,br=t.proximity(bx);ok=bd-br>1.5;bx=bx[ok];bn=len(bx)
    sel=np.flatnonzero(keep);print('Baeume',len(sel),'Unterwuchs',bn,'entfernt nahe der Strecke',int((~keep&(dist<60)).sum()))
    xy,h,rad,share,light,blue,dist,open_=[a[sel] for a in(xy,h,T[:,3],T[:,4],T[:,5],T[:,6],dist,dense[j,i])];grow=chance[sel]**-.33
    patch=np.sin(xy[:,0]*.0127+1.3)*np.cos(xy[:,1]*.0093)+.6*np.sin(xy[:,0]*.031-xy[:,1]*.027);u=rng.random(len(h))
    needle=share>.5;single=open_<.72
    kind=np.where(needle,np.where(h<13.5,2,np.where(single,1,0)),np.where(h<13,6,np.where(single,5,4)))
    kind=np.where(needle&(h>12)&(u<np.where(patch>.9,.5,.04)),3,kind)
    kind=np.where(~needle&(h>12)&(u<np.where(patch<-.2,.55,.12)),7,kind)
    kind=np.where((h<5.2)&(~needle|(u<.35)),np.where(u<.55,8,9),kind)
    height=np.array([META[n]['hoehe'] for n in NAMES])[kind];wide=np.array([META[n]['radius'] for n in NAMES])[kind]
    sy=np.clip(h/height,.28,1.75);sx=np.clip(rad*1.22/wide,sy*.72,sy*1.3)*grow
    tone=np.clip(light/62,.55,1.6)**.3*rng.uniform(.9,1.1,len(h))
    warm=rng.normal(0,.045,len(h))+np.where(needle,0,.05*np.clip(patch,-1,1))
    tint=np.c_[tone*(1+warm),tone,tone*(1-warm),np.ones(len(h))]
    # Undergrowth
    bk=rng.integers(8,10,bn);bs=rng.uniform(.45,1.05,bn);tone=rng.uniform(.75,1.05,bn)
    xy=np.vstack([xy,bx]);kind=np.r_[kind,bk];sy=np.r_[sy,bs];sx=np.r_[sx,bs*rng.uniform(.9,1.35,bn)];tint=np.vstack([tint,np.c_[tone,tone,tone*.95,np.ones(bn)]])
    dist=np.r_[dist,bd[ok]];z=t.land(xy)-.12;a=rng.uniform(-np.pi,np.pi,len(z));zero=np.zeros(len(z))
    c,s=np.cos(a)*sx,np.sin(a)*sx
    M=np.c_[c,zero,s,xy[:,0],zero,sy,zero,z,-s,zero,c,-xy[:,1],tint].round(3)
    size=np.array([META[n]['karte'] for n in NAMES])
    far=np.c_[M,kind,np.array([META[n]['hoehe'] for n in NAMES])[kind],size[kind],np.ones(len(z))]
    print({n:int((kind==q).sum()) for q,n in enumerate(NAMES)},'nah',int((dist<NEAR).sum()))
    out=Writer('wald');gx,gz=M[:,3],M[:,11]
    def emit(code,variant,data,cell,width):
        key=np.floor(np.c_[data[:,3],data[:,11]]/cell).astype(int);flat=(key[:,0]+4096)*8192+key[:,1]+4096;order=np.argsort(flat,kind='stable')
        for ids in np.split(order,np.flatnonzero(np.diff(flat[order]))+1):
            out.f.write(struct.pack('<IIii',code,variant,*key[ids[0]]));out.block(data[ids]);out.wrote+=1;out.faces+=len(ids)
    emit(0,0,far,256.,20)
    for q in range(len(NAMES)):
        m=(kind==q)&(dist<NEAR)
        if m.any():emit(1,q,M[m],32.,16)
    out.finish()
if __name__=='__main__':main()
