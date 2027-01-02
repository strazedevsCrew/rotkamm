"""Find the parked vehicles in the 0.2 m survey photo: place, angle, length, width, colour.
Writes geo/cache/fahrzeuge.npy (x, y UTM, angle, length, width, r, g, b linear 0..1).
python fahrzeuge.py [tile ...]   without arguments all tiles, in parallel."""
from streams import *
from flaechen import X0,Y0,W,HH,items,polygon,WIDTH
from rasterio.features import rasterize
from rasterio.transform import Affine
import shapely
import rasterio,sys
from rasterio.windows import Window
from scipy import ndimage as nd
from concurrent.futures import ProcessPoolExecutor
REACH=750.
def rect(pts):
    """Smallest rectangle around the points: centre, angle of the long side, length, width."""
    a=np.radians(np.arange(0,90,3.));u=np.c_[np.cos(a),np.sin(a)];v=np.c_[-np.sin(a),np.cos(a)]
    p=pts@u.T;q=pts@v.T
    lo,hi=np.percentile(p,[1.5,98.5],axis=0),np.percentile(q,[1.5,98.5],axis=0)
    l=lo[1]-lo[0]+.2;w=hi[1]-hi[0]+.2;i=int(np.argmin(l*w))
    c=u[i]*(lo[0,i]+lo[1,i])/2+v[i]*(hi[0,i]+hi[1,i])/2
    return (c,a[i],l[i],w[i]) if l[i]>=w[i] else (c,a[i]+np.pi/2,w[i],l[i])
def tile(name):
    X,Y=map(int,name.split('_'));F=np.load(CACHE/'flaechen.npy',mmap_mode='r');C=np.load(CACHE/'canopy.npy',mmap_mode='r');near=np.load(CACHE/'nah.npy',mmap_mode='r')
    found=[]
    with rasterio.open(ROOT/'geo'/'dop20'/f'{name}.jp2') as src:
        for bx in range(0,2000,200):
            for by in range(0,2000,200):
                x0=X*1000+bx-12;y0=Y*1000+by-12;i=x0-X0;j=y0-Y0;n=224
                if i<0 or j<0 or i+n>W or j+n>HH:continue
                ground=(np.maximum(F[j:j+n,i:i+n,0],F[j:j+n,i:i+n,1])>110)&(F[j:j+n,i:i+n,3]<60)&(near[j:j+n,i:i+n]==1)
                if ground.sum()<60:continue
                m=src.read(window=Window(bx*5-60,(2000-by-200)*5-60,n*5,n*5),boundless=True,fill_value=0).transpose(1,2,0)[::-1].astype('f')
                free=(C[j:j+n,i:i+n]<4*4)
                up=lambda g:np.kron(g,np.ones((5,5),'u1')).astype(bool)
                # Trees and their shadow (sun in the south-east) are no place to look.
                tree=nd.binary_dilation(C[j:j+n,i:i+n]>=4*4,iterations=1)
                ok=up(ground&~tree&free)
                small=m[2::5,2::5];g=ground&~tree;w=nd.uniform_filter(g.astype('f'),15)
                # Background: local median of hard ground.
                back=np.stack([nd.median_filter(np.where(g,small[...,k],np.median(small[...,k][g]) if g.any() else 90),size=25) for k in range(3)],axis=2)
                back=np.stack([nd.zoom(back[...,k],5,order=1,grid_mode=True,mode='nearest') for k in range(3)],axis=2)
                d=m-back;lum=d.mean(axis=2);sat=(d-lum[...,None]);chroma=np.abs(sat).max(axis=2)
                body=(lum>26)|((chroma>13)&(lum>-45));dark=(lum<-33)&~body
                body=nd.binary_closing(nd.binary_opening(body&ok,iterations=1),iterations=2)
                both=nd.binary_closing(nd.binary_opening((body|dark)&ok,iterations=2),iterations=1)
                first=len(found)
                for mask,kind in((body,0),(both,1)):
                    lab,cnt=nd.label(mask)
                    for q,sl in enumerate(nd.find_objects(lab),1):
                        h=(sl[0].stop-sl[0].start)*.2;b=(sl[1].stop-sl[1].start)*.2
                        if max(h,b)<2.6 or max(h,b)>19:continue
                        part=lab[sl]==q;area=part.sum()*.04
                        if area<4. or area>60:continue
                        yy,xx=np.nonzero(part);c,a,l,wd=rect(np.c_[xx,yy]*.2+.1)
                        fill=area/(l*wd)
                        if kind:
                            # Dark car with its shadow: the shadow lies to the north-west.
                            shade=dark[sl]&part
                            if shade.sum()<.6*part.sum():continue
                            wd-=.9;c=c+np.array([.3,-.3])
                        if fill<(.66 if kind else .6) or not 1.35<wd<3.3 or not 3.<l<13.5 or l/wd<1.5:continue
                        if kind and (l>5.6 or l<3.6):continue
                        # A real vehicle throws a shadow to the north-west, markings and bare soil do not.
                        ctr=c+np.array([sl[1].start,sl[0].start])*.2;u=np.array([np.cos(a),np.sin(a)]);v=np.array([-u[1],u[0]])
                        gu,gv=np.meshgrid(np.linspace(-l/2,l/2,13),np.linspace(-wd/2,wd/2,7));spot=ctr+gu.ravel()[:,None]*u+gv.ravel()[:,None]*v+np.array([-.75,1.25])
                        rel=spot-ctr;out=(np.abs(rel@u)>l/2+.15)|(np.abs(rel@v)>wd/2+.15);px=np.clip((spot[out]*5).astype(int),0,n*5-1)
                        shadow=(lum[px[:,1],px[:,0]]<-24).mean() if out.sum()>5 else 0.
                        sure=kind==1 or shadow>=.38
                        if kind:
                            # Dark cars stand free on hard ground: bright all round, trees and hedges away.
                            fu,fv=np.meshgrid(np.linspace(-l/2-1,l/2+1,15),np.linspace(-wd/2-1.5,wd/2+1.5,13));rel=np.c_[fu.ravel(),fv.ravel()]
                            out=(np.abs(rel[:,0])>l/2+.6)|(np.abs(rel[:,1])>wd/2+1.1);px=np.clip(((ctr+rel[out,:1]*u+rel[out,1:]*v)*5).astype(int),0,n*5-1)
                            if (np.abs(lum[px[:,1],px[:,0]])<20).mean()<.72:sure=False
                            cx,cy=(ctr/1).astype(int).clip(3,n-4)
                            if tree[cy-3:cy+4,cx-3:cx+4].any() or (F[j+cy-1:j+cy+2,i+cx-1:i+cx+2,:2].max(axis=2)<150).any():sure=False
                        x=x0+sl[1].start*.2+c[0];y=y0+sl[0].start*.2+c[1]
                        if not(12<=x-x0<212 and 12<=y-y0<212):continue
                        rgb=np.median(m[sl][part&~dark[sl]] if (part&~dark[sl]).sum()>20 else m[sl][part],axis=0)*1.35
                        found.append([x,y,a,l,wd,*(np.clip(rgb/255,0,1)**2.2),fill*(.8 if kind else 1),kind,sure])
                # Walk along each row: is there another car right beside the one just found?
                odd=(np.abs(lum)>20)|(chroma>12);queue=[f for f in found[first:] if f[10] and 3.4<f[3]<5.8 and f[4]<2.4]
                known=[f[:2] for f in found[first:] if f[10]];gu,gv=np.meshgrid(np.linspace(-.5,.5,15),np.linspace(-.5,.5,7));gu=gu.ravel();gv=gv.ravel()
                eu=np.r_[np.linspace(.62,.75,3),-np.linspace(.62,.75,3)].repeat(5);ev=np.tile(np.linspace(-.35,.35,5),6)
                while queue and len(known)<300:
                    f=queue.pop();u=np.array([np.cos(f[2]),np.sin(f[2])]);v=np.array([-u[1],u[0]]);best=None
                    for side in(-1,1):
                        best=None
                        for off in np.arange(2.2,3.5,.15):
                            for lon in(-.6,0.,.6):
                                c=np.array(f[:2])-[x0,y0]+side*off*v+lon*u
                                if (c<3).any() or (c>n-3).any() or not ground[int(c[1]),int(c[0])] or tree[int(c[1]),int(c[0])]:continue
                                p=((c+gu[:,None]*4.4*u+gv[:,None]*1.7*v)*5).astype(int);e=((c+eu[:,None]*4.4*u+ev[:,None]*1.7*v)*5).astype(int)
                                inside=odd[p[:,1],p[:,0]].mean();end=odd[e[:,1],e[:,0]].mean();value=inside-.5*end
                                if inside>.62 and end<.5 and (best is None or value>best[0]):best=(value,c,p)
                        if best is None:continue
                        x,y=best[1]+[x0,y0]
                        # A shadow is evenly dark, a dark car has glass, edges and highlights.
                        q=lum[best[2][:,1],best[2][:,0]]
                        if q.std()<17 and q.mean()<-20:continue
                        if min(np.hypot(x-a,y-b) for a,b in known)<1.9:continue
                        px=m[best[2][:,1],best[2][:,0]];px=px[px.mean(axis=1)>=np.percentile(px.mean(axis=1),45)]
                        new=[x,y,f[2],4.4,1.8,*(np.clip(np.median(px,axis=0)*1.25/255,0,1)**2.2),.5,3,True]
                        known.append([x,y]);queue.append(new)
                        if 12<=x-x0<212 and 12<=y-y0<212:found.append(new)
    return found
def main():
    t=Track();yy,xx=np.mgrid[0:HH:8,0:W:8];p=(np.c_[xx.ravel()+X0+4.,yy.ravel()+Y0+4.]-[E,N])*t.scale
    dist,_,_,_,rail=t.proximity(p);far=np.kron(((dist<REACH)&(dist>rail+6)).reshape(xx.shape),np.ones((8,8),'u1'))
    # Look on car parks, yards and side roads, not on race tracks and on the lanes of main roads.
    yes=[];no=[]
    for o in items():
        k=o['t'];kind=k.get('highway')
        if k.get('amenity')=='parking' or k.get('tourism') in('camp_site','caravan_site'):
            q=polygon(o)
            if q is not None:yes.append(q.buffer(5))
        if kind in('service','residential','living_street') and len(o.get('p',[]))>1:yes.append(shapely.LineString(o['p']).buffer(14))
        if kind=='raceway' and len(o.get('p',[]))>1:no.append(shapely.LineString(o['p']).buffer(15))
        if kind in('primary','secondary','tertiary','unclassified','primary_link') and len(o.get('p',[]))>1:no.append(shapely.LineString(o['p']).buffer(WIDTH[kind]/2+.4))
    draw=lambda g:rasterize(g,(HH,W),transform=Affine(1,0,X0,0,1,Y0),dtype='u1')
    far&=draw(yes)&(1-draw(no));np.save(CACHE/'nah.npy',far.astype('u1'))
    names=sys.argv[1:] or sorted(f.stem for f in (ROOT/'geo'/'dop20').glob('*.jp2'))
    with ProcessPoolExecutor(8) as pool:R=[r for part in pool.map(tile,names) for r in part]
    from scipy.spatial import cKDTree
    R=np.array(R);sure=R[:,10]>0
    # Cars in a row touch each other's shadow. Accept them next to a sure one at the same angle.
    for _ in range(4):
        tree=cKDTree(R[sure,:2]);A=R[sure,2]
        for i in np.flatnonzero(~sure):
            q=tree.query_ball_point(R[i,:2],7.5)
            sure[i]=sum(abs(np.sin(A[j]-R[i,2]))<.2 for j in q)>=1
    R=R[sure];R=R[np.argsort(-R[:,8])];keep=[]
    tree=cKDTree(R[:,:2]);gone=np.zeros(len(R),bool)
    for i in range(len(R)):
        if gone[i]:continue
        keep.append(i)
        for j in tree.query_ball_point(R[i,:2],1.9+.25*(R[i,3]-4)):
            if j!=i:gone[j]=True
    R=R[keep]
    # Seen in the photo but hidden for the search between tents and trees: x, y, degrees, length, width, colour.
    hand=json.loads((SRC/'fahrzeuge_hand.json').read_text('utf8'))
    H=np.array([[x,y,np.radians(a),l,w,*c,1,2,1] for x,y,a,l,w,c in hand]);d=np.min(np.linalg.norm(R[:,None,:2]-H[None,:,:2],axis=2),axis=1);R=np.vstack([R[d>2.2],H])
    np.save(CACHE/'fahrzeuge.npy',R);print('Fahrzeuge',len(R),'dunkel',int(R[:,9].sum()),'Laengen',np.percentile(R[:,3],[5,25,50,75,95]).round(1))
if __name__=='__main__':main()
