"""Furnish the real surroundings: parked vehicles from the photo (fahrzeuge.py), masts, wires, fences, hedges,
gates, road posts, lamps and spectator places from OpenStreetMap. Models: parkplatz.glb by Codex.
Writes game/assets/eifel/umgebung.dat: blocks (0, model, chunk x, chunk z, 16 floats per object) and (1, 0, 0, 0, wire points)."""
from streams import *
from flaechen import items,polygon,X0,Y0,W,HH
import shapely
META=json.loads((OUT/'parkplatz.json').read_text('utf8'));NAMES=list(META)
CHUNK=64.
rng=np.random.default_rng(40726)
t=Track();cover=np.load(CACHE/'flaechen.npy',mmap_mode='r');canopy=np.load(CACHE/'canopy.npy',mmap_mode='r');fence=np.load(CACHE/'zaun.npy')
put=[]
def place(name,utm,angle,scale=(1,1,1),color=(1,1,1),gap=1.8,sink=.03,reach=900.,hard=False):
    """utm n x 2; angle = direction of the model's X axis, counted from east to north."""
    utm=np.atleast_2d(np.asarray(utm,float));n=len(utm)
    if not n:return 0
    angle=np.broadcast_to(angle,n).astype(float);scale=np.broadcast_to(np.asarray(scale,float),(n,3));color=np.broadcast_to(np.asarray(color,float),(n,3))
    xy=(utm-[E,N])*t.scale;dist,k,_,_,rail=t.proximity(xy);ok=(dist>rail+gap)&(dist<reach)
    i=np.clip((utm-[X0,Y0]).astype(int),0,[W-1,HH-1]);ok&=cover[i[:,1],i[:,0],3]<128
    if hard:ok&=cover[i[:,1],i[:,0],:2].max(axis=1)<110
    ok&=~((np.minimum(t.s[k],TARGET-t.s[k])<185)&(dist<27))
    xy,angle,scale,color=xy[ok],angle[ok],scale[ok],color[ok]
    if not len(xy):return 0
    u=np.c_[np.cos(angle),np.sin(angle)];v=np.c_[-u[:,1],u[:,0]];half=META[name]['laenge']*.35
    # Follow the slope along X, and for vehicles also across.
    a=t.land(xy+u*half);b=t.land(xy-u*half);c=t.land(xy+v*half);d=t.land(xy-v*half);z=(a+b)/2-sink
    along=np.c_[u,(a-b)/(2*half)];along/=np.linalg.norm(along,axis=1)[:,None]
    tilt=name in VEHICLES;across=np.c_[v,((c-d)/(2*half) if tilt else 0*a)];up=np.cross(along,across) if tilt else np.tile([0.,0.,1.],(len(xy),1));up/=np.linalg.norm(up,axis=1)[:,None]
    back=np.cross(along,up) if tilt else np.c_[u[:,1],-u[:,0],0*a]
    g=lambda p:np.c_[p[:,0],p[:,2],-p[:,1]]
    X,Y,Z=g(along)*scale[:,:1],g(up)*scale[:,1:2],g(back)*scale[:,2:]
    put.append((NAMES.index(name),np.c_[X[:,0],Y[:,0],Z[:,0],xy[:,0],X[:,1],Y[:,1],Z[:,1],z,X[:,2],Y[:,2],Z[:,2],-xy[:,1],color,np.ones(len(xy))]))
    return len(xy)
VEHICLES={'Kompakt','Kombi','Limousine','SUV','Kleinwagen','Sportwagen','Transporter','Wohnmobil','Wohnwagen','Anhaenger','Lastwagen','Motorrad'}
def walk(points,step,start=None):
    line=shapely.LineString(points);L=line.length;n=max(1,int(round(L/step)));d=(np.arange(n)+.5)*L/n if start is None else np.arange(start,L,step)
    if not len(d):return np.zeros((0,2)),np.zeros(0),1.
    p=np.array([line.interpolate(a).coords[0] for a in d]);a=np.array([line.interpolate(max(0,x-.6)).coords[0] for x in d]);b=np.array([line.interpolate(min(L,x+.6)).coords[0] for x in d]);q=b-a
    return p,np.arctan2(q[:,1],q[:,0]),L/n/step if start is None else 1.
def vehicles():
    for x,y,a,l,w,r,g,b,*_ in np.load(CACHE/'fahrzeuge.npy'):
        c=np.array([r,g,b]);white=c.min()>.3 and c.max()-c.min()<.16;u=rng.random()
        if l<3.95:name='Kleinwagen'
        elif l<4.55:name='Kompakt' if u<.5 else('SUV' if u<.78 else('Kombi' if u<.9 else 'Sportwagen'))
        elif l<5.15:name='Kombi' if u<.45 else('Limousine' if u<.75 else 'SUV')
        elif l<6.2:name=('Wohnwagen' if u<.5 else 'Transporter') if white else('Transporter' if w>1.9 else 'Kombi')
        elif l<8.9:name='Wohnmobil'
        else:name='Lastwagen'
        if white and 4.55<=l<5.6 and w>2.05:name='Wohnwagen' if u<.5 else 'Transporter'
        f=float(np.clip(l/META[name]['laenge'],.93,1.07))
        # Paint in the photo is bleached by the sun. Colours of real cars, never pure white or black.
        c=np.clip(c,.012,.74);m=c.mean();c=np.clip(m+(c-m)*1.35,.01,.76)
        place(name,[x,y],a-np.pi/2+np.pi*(rng.random()<.5),(1,1,f),c,gap=2.4,reach=820.)
def roads():
    count=dict(post=0,lamp=0)
    for o in items():
        k=o['t'].get('highway');p=o.get('p',[])
        if len(p)<2 or k not in('primary','secondary','tertiary','unclassified','residential') or o['t'].get('bridge') or o['t'].get('tunnel'):continue
        half={'primary':3.8,'secondary':3.3,'tertiary':2.9}.get(k,2.5)
        town=k=='residential' or o['t'].get('maxspeed') in('30','50') or o['t'].get('lit')=='yes'
        if town:
            q,a,_=walk(p,34.,8.);side=np.where(np.arange(len(q))%2,1,-1)
            if len(q):count['lamp']+=place('Strassenlampe',q+np.c_[-np.sin(a),np.cos(a)]*(side*(half+.9))[:,None],a+np.where(side>0,np.pi,0.),hard=False)
        elif k in('primary','secondary','tertiary'):
            q,a,_=walk(p,50.,9.)
            for side in(-1,1):
                if len(q):count['post']+=place('Leitpfosten',q+np.c_[-np.sin(a),np.cos(a)]*side*(half+.75),a,hard=False)
    print(count)
def line_objects():
    wires=[];total={}
    def add(name,*a,**k):total[name]=total.get(name,0)+place(name,*a,**k)
    ways=[shapely.LineString(o['p']) for o in items() if o['t'].get('highway') and len(o.get('p',[]))>1];tree=shapely.STRtree(ways)
    for o in items():
        k=o['t'];p=o.get('p',[]);b=k.get('barrier')
        if len(p)>1 and o.get('zu') and p[0]!=p[-1]:p=p+[p[0]]
        if len(p)>1 and b in('fence','guard_rail','hedge'):
            name='Hecke' if b=='hedge' else('Leitplanke_Strasse' if b=='guard_rail' else('Holzzaun' if k.get('fence_type') in('wood','split_rail','pole') else 'Maschendraht'))
            q,a,f=walk(p,META[name]['laenge']-(.06 if name!='Hecke' else .25));tall=1.
            if name=='Hecke':
                i=np.clip((q-[X0,Y0]).astype(int),0,[W-1,HH-1]);tall=np.clip(np.max([canopy[np.clip(i[:,1]+j,0,HH-1),np.clip(i[:,0]+e,0,W-1)] for j in(-1,0,1) for e in(-1,0,1)],axis=0)/4./1.6,.75,1.5)
                add(name,q,a+np.pi*(rng.random(len(q))<.5),np.c_[np.full(len(q),f),tall,rng.uniform(.8,1.1,len(q))],gap=3.)
            else:add(name,q,a,(f,1,1),gap=5. if name=='Leitplanke_Strasse' else 4.2)
        elif b in('lift_gate','swing_gate','gate') and len(p)==1:
            pt=shapely.Point(p[0]);w=ways[tree.nearest(pt)]
            if w.distance(pt)>3:continue
            d=w.project(pt);e=np.array(w.interpolate(d+1).coords[0])-np.array(w.interpolate(max(0,d-1)).coords[0]);a=np.arctan2(e[1],e[0])+np.pi/2
            add('Schranke',p[0],a,gap=3.)
        elif k.get('power') in('minor_line','line') and len(p)>1:
            P=np.array(p);d=np.gradient(P,axis=0) if len(P)>1 else P;a=np.arctan2(d[:,1],d[:,0])+np.pi/2;name='Gittermast' if k['power']=='line' else 'Holzmast';add(name,P,a,gap=3.,reach=1500.)
            xy=(P-[E,N])*t.scale;z=t.land(xy)+(8.95 if name=='Holzmast' else 23.)
            for off in((-1.,-.35,.35,1.) if name=='Holzmast' else(-5.5,-3.,3.,5.5)):
                e=xy+np.c_[np.cos(a),np.sin(a)]*off
                for i in range(len(P)-1):
                    if np.ptp(t.proximity(e[i:i+2])[0])>1e9 or t.proximity(e[i:i+2])[0].max()>(850 if name=='Holzmast' else 1450):continue
                    L=np.linalg.norm(e[i+1]-e[i]);f=np.linspace(0,1,13)[:,None];c=np.c_[e[i]+(e[i+1]-e[i])*f,z[i]+(z[i+1]-z[i])*f-4*min(.022*L,5)*f*(1-f)]
                    c=np.c_[c[:,0],c[:,2],-c[:,1]];wires.append(np.stack([c[:-1],c[1:]],axis=1).reshape(-1,3))
        elif k.get('tourism') in('viewpoint','picnic_site','information') and len(p)==1:
            c=np.array(p[0]);_,i,_,_,_=t.proximity(((c-[E,N])*t.scale)[None]);e=t.path[i[0],:2]/t.scale+[E,N]-c;a=np.arctan2(e[1],e[0])-np.pi/2;u=np.array([np.cos(a),np.sin(a)]);v=np.array([-u[1],u[0]])
            add('Infotafel',[c-v*1.5],a,hard=False)
            if k['tourism']!='information':add('Bank',[c+u*3.4,c-u*3.4],a);add('Muelleimer',[c+u*5.],a);add('Picknicktisch',[c-v*4.+u*3.],a)
        elif k.get('amenity')=='bench' and len(p)==1:add('Bank',p[0],0.)
    # Tents beside the campers, seen in the photo at Brünnchen.
    add('Pavillonzelt',[[358200.6,5581699.4],[358228.2,5581642.4],[358237.8,5581643.],[358245.3,5581665.2],[358247.9,5581665.4],[358245.3,5581662.3]],.1,hard=False)
    add('Campingzelt',[[358234.4,5581664.3],[358243.2,5581658.5]],.4)
    add('Mobilklo',[[358247.,5581733.]],-.3)
    print(total);return wires
def main():
    vehicles();print('Fahrzeuge',sum(len(d) for _,d in put));roads();wires=line_objects()
    out=Writer('umgebung')
    for m in range(len(NAMES)):
        D=[d for k,d in put if k==m]
        if not D:continue
        D=np.vstack(D).round(4);key=np.floor(D[:,[3,11]]/CHUNK).astype(int);flat=(key[:,0]+4096)*8192+key[:,1]+4096;order=np.argsort(flat,kind='stable')
        for ids in np.split(order,np.flatnonzero(np.diff(flat[order]))+1):
            out.f.write(struct.pack('<IIii',0,m,*key[ids[0]]));out.block(D[ids]);out.wrote+=1;out.faces+=len(ids)
    if wires:out.f.write(struct.pack('<IIii',1,0,0,0));out.block(np.vstack(wires));out.wrote+=1
    out.finish()
if __name__=='__main__':main()
