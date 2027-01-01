"""Paint chips, fine scratches and a radial stone impact for Vela's glass."""
from pathlib import Path
import math,random
import numpy as np
from PIL import Image,ImageDraw
P=Path(__file__).resolve().parents[1]/'game'/'assets'/'surface'
P.mkdir(exist_ok=True,parents=True)
rng=random.Random(63242)
S=4
size=768
im=Image.new('L',(size*S,size*S))
d=ImageDraw.Draw(im)
def fracture(pt,angle,length,width,count,parent=True):
    points=[pt]
    heading=angle
    for i in range(count):
        heading=.82*heading+.18*angle+rng.uniform(-.255,.255)
        l=length/count*rng.uniform(.49,1.51)
        pt=pt[0]+math.cos(heading)*l,pt[1]+math.sin(heading)*l
        w=max(1,int(width*S*(1.-i/count*.73)))
        co=(*points[-1],*pt)
        d.line(tuple(c*S for c in co),rng.randint(164,255),w)
        points.append(pt)
        if parent and rng.random()<.249:
            fracture(pt,heading+rng.choice([-1,1])*rng.uniform(.52,1.31),l*rng.uniform(.65,3.8),width*.656,rng.randint(3,8),False)
    return points
rays=[]
for j in range(23):
    theta=(j+rng.random()*.846)*math.tau/23
    dist=rng.uniform(159,369) if j%3 else rng.uniform(62,221)
    rays.append(fracture((384.+rng.uniform(-4,4),384.+rng.uniform(-4,4)),theta,dist,1.+rng.random()*1.21,max(6,round(dist/12.3))))
for j,pts in enumerate(rays):
    next_pts=rays[(j+1)%len(rays)]
    for radius in [17,38,64,96,132,167]:
        if rng.random()<radius*.0034:continue
        def closest(x):
            return min(x,key=lambda p:abs(math.dist(p,(384,384))-radius))
        a=closest(pts);b=closest(next_pts)
        l=math.dist(a,b)
        if l>radius*.81:continue
        h=math.atan2(b[1]-a[1],b[0]-a[0])
        t=fracture(a,h,l,.96,6,False)[-1]
        d.line(tuple(v*S for v in (*t,*b)),141,2)
for i in range(168):
    a=rng.random()*math.tau
    r=rng.random()**2*64.
    rr=rng.random()**2*4.6+.6
    x=384+r*math.cos(a);y=384+r*math.sin(a)
    d.polygon([((x+rng.uniform(-rr,rr))*S,(y+rng.uniform(-rr,rr))*S) for k in range(3)],rng.randint(103,255))
im.resize((size,size),Image.Resampling.LANCZOS).save(P/'bruch.png')
# Tileable layered gouges, chipped edges and patches of exposed primer
n=1024
random_field=np.random.default_rng(6254)
def perlin(x,y):
    from PIL import Image
    q=random_field.random((y,x)).astype('f')
    a=Image.fromarray(np.tile(q,(3,3))).resize((n*3,n*3),Image.Resampling.BICUBIC)
    return np.array(a)[n:n*2,n:n*2]
bands=perlin(3,100)*.29+perlin(11,410)*.32+perlin(18,30)*.22+perlin(327,732)*.17
damage=perlin(5,9)*.35+perlin(10,23)*.26+perlin(39,81)*.2+perlin(124,198)*.12+perlin(512,512)*.07
lines=Image.new('L',(n,n))
brush=ImageDraw.Draw(lines)
for j in range(126):
    x=rng.randint(0,n);y=rng.randint(0,n)
    for k in range(rng.randint(1,7)):
        h=y+rng.gauss(0,7)
        w=rng.randint(27,332)
        a=x+rng.gauss(0,40)
        slope=rng.uniform(-.09,.09)
        pts=[(a+w*t,h+w*slope*t+math.sin(t*5.8)*rng.uniform(.46,2.1)) for t in (0.,.26,.39,.51,.73,1.)]
        depth=rng.randint(106,255)
        r=rng.choice([1,1,1,2,2,3,4])
        for i in [-1,0,1]:
            for l in [-1,0,1]:brush.line([(p[0]+i*n,p[1]+l*n) for p in pts],depth,r)
maps=np.stack([bands,damage,np.array(lines)/255.],axis=2)
Image.fromarray(np.clip(maps*255,0,255).astype('uint8')).save(P/'schrammen.png')
