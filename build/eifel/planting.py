"""Derive mixed forest stands from local DOM minus DGM and survey reflectance.
Trees use instanced meshes at different distances. No baked vehicle shadows.
"""
from streams import *

rng=np.random.default_rng(81593)
t=Track()
blocked=np.zeros((7000,8000),np.uint8)
for x0,y0,x1,y1,_,__ in np.load(CACHE/'building_bounds.npy'):
    blocked[max(0,int(y0)+3497):int(y1)+3504,max(0,int(x0)+3997):int(x1)+4004]=1
batches=[]
def register(k,p,height,width,shade,level):
    turn=rng.uniform(-np.pi,np.pi,len(p))
    entry=np.c_[k,godot(p),height,width,turn,shade,level].astype('f')
    print("Instances",len(entry),dict(zip(*np.unique(entry[:,0],return_counts=True))))
    batches.append(entry)
def trees():
    canopy=grid("canopy")
    spacing=5
    # Select a crown within each cell. Suppress standing water, poles, walls
    # and building footprints. Depth bands use thinner sampling in the distance.
    field=canopy.reshape(1400,5,1600,5).transpose(0,2,1,3).reshape(1400,1600,25)
    top=np.argmax(field,axis=2)
    high=np.max(field,axis=2)
    yy,xx=np.nonzero((high>17)&(field.mean(axis=2)>10.))
    index=top[yy,xx]
    col=xx*spacing+index%spacing
    row=yy*spacing+index//spacing
    x=(col-3999.5+rng.uniform(-1.3,1.3,len(row)))*t.scale
    y=(row-3499.5+rng.uniform(-1.3,1.3,len(row)))*t.scale
    xy=np.c_[x,y]
    dist,j=t.tree.query(xy,workers=4)
    h=np.minimum(canopy[row,col]*.25,28.)
    threshold=np.interp(dist,[0,75,195,350,700,1100,1830],[.96,.79,.49,.31,.16,.09,.04])
    keep=(rng.random(len(xy))<threshold)&(blocked[row,col]==0)&(dist<1710.)
    keep&=(dist>t.ex[j,1:3].max(axis=1)+.46+.097*h)
    keep&=~((np.minimum(t.s[j],TARGET-t.s[j])<145)&(dist<37))
    xy,h,dist=xy[keep],h[keep],dist[keep]
    rgb=sample_rgb(*(xy/t.scale).T).astype('f')
    light=rgb.mean(axis=1)
    conifer=.32+np.sin(xy[:,0]*.013+1.17)*np.cos(xy[:,1]*.031)*.29+.17*np.sin(.018*xy[:,1])
    conifer+=.22*(light<49.)-.29*(light>94.)
    kind=np.where(rng.random(len(h))<np.maximum(.05,conifer),0,1)
    zz=t.land(xy)
    level=np.where(dist<220.,0,np.where(dist<447.,1,2))
    height=np.clip((h+.4)*rng.uniform(.86,1.08,len(h)),4.4,28.)
    scale=height/np.where(kind==0,13.6,14.)
    horiz=np.clip(scale,.59,1.44)*rng.uniform(.77,1.19,len(h))
    horiz*=np.where(level>=2,1.64,np.where(level==1,1.21,1.))
    shade=rng.uniform(.72,1.18,len(h))*np.clip(.85+light*.0025,.87,1.15)
    pts=np.c_[xy,zz-.095]
    register(kind,pts,scale,horiz,shade,level)
def margins():
    # Clumps on the verge and pockets of low spruce and hazel beyond the fence.
    for sign in (-1,1):
        ids=np.arange(0,t.n,1)
        rail=t.ex[ids,1 if sign<0 else 2]
        width=t.ex[ids,0]+.43+.58*t.ex[ids,3 if sign<0 else 4]
        edge=width+rng.random(len(ids))*np.maximum(.01,rail-width-.35)
        keep=(edge>width)&(edge<rail-.39)&(np.minimum(t.s,TARGET-t.s)>131)&(rng.random(len(ids))<.72)
        p=t.at(ids[keep],sign*edge[keep],-.067)
        size=rng.uniform(.29,.64,len(p))
        register(np.full(len(p),2),p,size,size*1.63,rng.uniform(.68,1.18,len(p)),np.zeros(len(p)))
        ids=ids[::2];side=rail[::2]+rng.uniform(1.34,6.6,len(ids))
        xy=t.at(ids,sign*side,0.)[:,:2]
        cov=ground_at(*(xy/t.scale).T,'canopy')
        keep=(cov>1.3)&(rng.random(len(xy))<.63)&(np.minimum(t.s[ids],TARGET-t.s[ids])>175.)
        xy=xy[keep]
        q=np.c_[xy,t.land(xy)-.18]
        h=rng.uniform(.086,.257,len(q))
        register(np.full(len(q),3),q,h,h*1.49,rng.uniform(.6,.971,len(q)),np.zeros(len(q)))
trees()
margins()
entries=np.vstack(batches)
entries=entries[np.lexsort((np.floor(entries[:,1]/157.),np.floor(entries[:,3]/157.),entries[:,0]))]
entries.astype('<f4').tofile(CACHE/'forest.f32')
print("Total",entries.shape,'levels',np.unique(entries[:,-1],return_counts=True))

