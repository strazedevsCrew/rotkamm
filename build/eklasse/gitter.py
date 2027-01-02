"""The radiator grille of the saloon: plate, open mesh, small stars, bars, big star and camera.
Every row of stars is read from the front view of the factory drawing, in metres from the
middle of the car and above the ground. Depths and the shape of the bars follow photographs."""
from meshlib import *
from mathutils.geometry import delaunay_2d_cdt
import numpy as np,kontur as ko,flaeche as fl
S=.17
# distance of the first star from the middle, pitch, number, height in the middle, slope, curvature
ROWS=[(.0280,.0331,12,.6980,-.002,-.014),(.0777,.0334,11,.6740,0.,0.),(.0957,.0335,11,.6563,0.,0.),(.1093,.0336,11,.6308,.002,.014),
      (.1250,.0330,11,.6095,.001,.027),(.1275,.0334,10,.5530,.018,.056),(.1090,.0337,10,.5275,.024,.070),(.0910,.0337,10,.4990,.030,.105),
      (.0740,.0334,10,.4755,.035,.118),(.0180,.0345,10,.4535,.022,.168)]
MID_Z=.5745
# where the mesh is open to the radiator, left half
OPEN=[[(-.0285,.7070),(-.318,.7075),(-.338,.7035),(-.348,.690),(-.351,.660),(-.351,.612),(-.347,.604),(-.338,.6015),(-.096,.5985),(-.090,.620),(-.060,.660),(-.0285,.676)],
      [(-.096,.5650),(-.304,.5735),(-.312,.5705),(-.308,.5620),(-.266,.506),(-.256,.494),(-.240,.4880),(-.072,.4790),(-.080,.510),(-.094,.540)],
      [(-.388,.577),(-.432,.580),(-.410,.560)]]
HUB=.1075
def inside(poly,p):
    a=np.array(poly);b=np.roll(a,-1,0);c=(a[None,:,1]>p[:,None,1])!=(b[None,:,1]>p[:,None,1])
    with np.errstate(divide='ignore',invalid='ignore'):x=(b-a)[None,:,0]*(p[:,None,1]-a[None,:,1])/(b-a)[None,:,1]+a[None,:,0]
    return (c&(p[:,None,0]<x)).sum(1)%2==1
class Front:
    """An even, smooth face fitted to the nose, so that bars and rows run calm."""
    def __init__(s):
        g=[(x,z) for x in np.linspace(0,.47,20) for z in np.linspace(.44,.715,14)];P=ko.straight(g,fl.body);ok=~np.isnan(P[:,0]);P=P[ok];P=P[P[:,1]>P[:,1].max()-.32]
        s.c=np.linalg.lstsq(s.terms(P[:,0],P[:,2]),P[:,1],rcond=None)[0];e=s.terms(P[:,0],P[:,2])@s.c-P[:,1];print('GRILLE face, largest step %.1f mm'%(np.abs(e).max()*1000))
    def terms(s,x,z):
        x=np.abs(np.asarray(x,float));z=np.asarray(z,float)-.58;return np.stack([x**i*z**j for i in (0,2,4,6) for j in (0,1,2)],-1)
    def y(s,x,z):return float(s.terms(x,z)@s.c)
    def at(s,x,z,d=0.):
        """Point d behind the face, seen straight from the front."""
        return Vector((x,s.y(x,z)+S-d,z))
    def n(s,x,z):
        e=.002;return Vector((-(s.y(x+e,z)-s.y(x-e,z))/(2*e),1.,-(s.y(x,z+e)-s.y(x,z-e))/(2*e))).normalized()
def stars():
    out=[]
    for r,(a,p,n,z,k,q) in enumerate(ROWS):
        for i in range(n):x=a+p*i;out.append((r,i,x,z+k*x+q*x*x))
    return out
PLATE=.0140
def build():
    import anbau
    group('SchuerzeV');F=Front();inn=ko.Line('E',ko.GRILLE_IN)
    edge=np.array([p for p in inn.p if p[0]>1e-6]);edge=edge[np.argsort(-np.arctan2(edge[:,1]-.58,edge[:,0]))]
    rim=[(0.,ko.GRILLE_IN[0][1])]+[tuple(p) for p in edge[::3]]+[(0.,ko.GRILLE_IN[-1][1])];c=np.array([0,.58]);rim=[((u)*1.006,(w-.58)*1.014+.58) for u,w in rim];rim=rim+[(-u,w) for u,w in rim[-2:0:-1]]
    holes=[]
    for h in OPEN:holes+=[h,[(-u,w) for u,w in h[::-1]]]
    def dense(poly,d):
        o=[]
        for (a,b),(u,w) in zip(poly,poly[1:]+poly[:1]):
            m=max(1,int(np.hypot(u-a,w-b)/d));o+=[(a+(u-a)*t/m,b+(w-b)*t/m) for t in range(m)]
        return o
    loops=[dense(rim,.012)]+[dense(h,.012) for h in holes];V=[];E=[]
    for l in loops:
        o=len(V);V+=l;E+=[(o+i,o+(i+1)%len(l)) for i in range(len(l))]
    g=np.array([(x,z) for x in np.arange(-.47,.471,.014) for z in np.arange(.45,.712,.014)]);g=g[inside(rim,g)];V+=[tuple(p) for p in g]
    v,_,f,_,_,_=delaunay_2d_cdt([Vector(p) for p in V],E,[],0,1e-5);v=np.array([tuple(p) for p in v]);f=np.array([t for t in f if len(t)==3]);m=v[f].mean(1);ok=inside(rim,m);op=np.zeros(len(m),bool)
    for h in holes:op|=inside(h,m)
    def sheet(name,f,d,mat):
        ids,k=np.unique(f,return_inverse=True);k=k.reshape(-1,3);P=[F.at(x,z,d) for x,z in v[ids]];a,b,c=[np.array(P[i]) for i in k[0]]
        if np.cross(b-a,c-a)[1]<0:k=k[:,::-1]
        geo(name,P,[tuple(map(int,t)) for t in k],mat,True)
    sheet('Gitterplatte',f[ok&~op],PLATE,'E Gitterplatte');sheet('Gittertiefe',f[ok&op],PLATE+.030,'E Dunkel')
    # walls of the openings
    for h in holes:
        h=dense(h,.012);rows=[[F.at(x,z,d) for x,z in h+h[:1]] for d in (PLATE,PLATE+.030)];a=np.array(h);flip=np.sum(a[:,0]*np.roll(a[:,1],-1)-np.roll(a[:,0],-1)*a[:,1])<0;grid('Gitterwand',rows,'E Dunkel',True,False,flip)
    st=stars();pos={(r,i,s):(s*x,z) for r,i,x,z in st for s in (-1,1)};free=lambda x,z,g=0.:np.hypot(x,z-MID_Z)>HUB+g
    # thin ribs from star to star where the mesh is open
    vs=[];fs=[];H=.0008;D=.010
    hole=lambda p:any(inside(h,np.array([p]))[0] for h in holes)
    keys=list(pos)
    for r in range(len(ROWS)-1):
        if r==4:continue
        for s in (-1,1):
            up=[pos[k] for k in keys if k[0]==r and k[2]==s];lo=[pos[k] for k in keys if k[0]==r+1 and k[2]==s]
            # the mesh runs on a little under the collar of the big star
            p=ROWS[r][1];q=ROWS[r+1][1];up+=[(up[0][0]-s*p,up[0][1])];lo+=[(lo[0][0]-s*q,lo[0][1])]
            for a in up:
                for b in lo:
                    if abs(a[0]-b[0])>.0225:continue
                    mid=((a[0]+b[0])/2,(a[1]+b[1])/2)
                    if not (hole(mid) or hole((a[0]*.75+b[0]*.25,a[1]*.75+b[1]*.25)) or hole((a[0]*.25+b[0]*.75,a[1]*.25+b[1]*.75))) or not free(*mid,-.01):continue
                    # the openings are round at their sides: ribs bow towards the stars
                    w=np.array((b[1]-a[1],-(b[0]-a[0])));w=w/np.linalg.norm(w);side=1 if (a[0]-b[0])*1>0 else -1;rows=[]
                    for t in np.linspace(0,1,5):
                        c0=np.array(a)*(1-t)+np.array(b)*t;hh=H*(1.+1.1*abs(2*t-1)**3)
                        rows.append([F.at(*(c0+w*hh*e),PLATE-.0015+d) for e,d in ((-1,D),(-1,.0008),(-.45,0.),(.45,0.),(1,.0008),(1,D))])
                    o=len(vs);vs+=[p_ for row in rows for p_ in row]
                    for i in range(4):
                        for j in range(5):
                            q_=(o+i*6+j,o+i*6+j+1,o+i*6+j+7,o+i*6+j+6);fs.append(q_)
    a=[np.array(vs[i]) for i in fs[2][:3]]
    if np.cross(a[1]-a[0],a[2]-a[0])[1]<0:fs=[q[::-1] for q in fs]
    # left and right bars have opposite winding, sort them one by one
    out=[]
    for i in range(0,len(fs),20):
        b=fs[i:i+20];a=[np.array(vs[j]) for j in b[2][:3]];out+=b if np.cross(a[1]-a[0],a[2]-a[0])[1]>0 else [q[::-1] for q in b]
    geo('Gitterstege',vs,out,'E Gitterplatte')
    # the stars: three arms with a ridge, standing on the crossings
    vs=[];fs=[];R=.0088
    for (r,i,s),(x,z) in pos.items():
        if not free(x,z,.004):continue
        c=F.at(x,z,PLATE-.0012);n=F.n(x,z);n=(n+Vector((0,1.2,0))).normalized();rr,u,n=anbau.frame(n);o=len(vs);q=lambda a,l,h=0:c+(rr*sin(a)+u*cos(a))*l+n*h
        vs.append(q(0,0,.0046))
        for k in range(3):vs+=[q(2*pi*k/3,R,.0016),q(2*pi*k/3+pi/3,R*.30,.0010)]
        for k in range(3):vs+=[q(2*pi*k/3,R*1.02,-.004),q(2*pi*k/3+pi/3,R*.32,-.004)]
        for k in range(3):
            a,b,e=o+1+2*k,o+2+2*k,o+1+(2*k-1)%6;fs+=[(o,b,a),(o,a,e),(a,b,b+6),(a,b+6,a+6),(e,a,a+6),(e,a+6,e+6)]
    geo('Sterngitter',vs,fs,'E Stern')
    # bars beside the big star in a black bed: straight, slimmer towards the outside
    line=lambda x:.5800+(x-.108)*.0265
    for s in (-1,1):
        bed=[];bar=[]
        for x,h in ((.088,.030),(.100,.024),(.108,.0175),(.118,.0130),(.132,.0108),(.20,.0100),(.30,.0092),(.40,.0084),(.452,.0070),(.4585,.0030)):
            z=line(x);bed.append([F.at(s*x,z+h*e,PLATE-d) for e,d in ((-1,-.004),(-1,.0030),(-.72,.0050),(.72,.0050),(1,.0030),(1,-.004))])
        grid('Spangenbett',bed,'E Gitterplatte',False,False,s<0)
        for t in np.linspace(0,1,26):
            x=.1175+.3340*t;h=(.0054-.0026*t)*min(1.,.45+t*22,.25+(1-t)*26);z=line(x);bar.append([F.at(s*x,z+h*sin(a),PLATE-.0045-.0052*max(0.,cos(a))+.0015*max(0.,-cos(a))) for a in [2*pi*j/14 for j in range(14)]])
        grid('Spange',bar,'E Chrom',True,True,s<0);geo('Spangenende',bar[0],[tuple(range(14))],'E Chrom',align=True)
    # black collar and the big star
    n=F.n(0,MID_Z);c=F.at(0,MID_Z,.0035);r,u,n=anbau.frame(n);deep=PLATE+.002
    def lathe(prof,mat,smooth=True,seg=72):
        rows=[[c+(r*cos(a)+u*sin(a))*q+n*h for a in [2*pi*i/seg for i in range(seg+1)]] for q,h in prof];return grid('Kragen',rows,mat,smooth,False,True)
    lathe([(.1085,-deep),(.1078,-.0125),(.1055,-.0092),(.1000,-.0070),(.0955,-.0062),(.0935,-.0062)],'E Schwarzglanz');lathe([(.0875,-.0060),(.0870,-.0095),(.0600,-.0125),(.0005,-.0140)],'E Schwarzglanz')
    anbau.ring(c-n*.0020,n,.0905,.0045,'E Chrom',80,12);o=c-n*.0095;R=.0885;q=lambda a,l,h=0:o+(r*sin(a)+u*cos(a))*l+n*h;v=[q(0,0,.0190)];f=[]
    for k in range(3):v+=[q(2*pi*k/3,R,.0070),q(2*pi*k/3+pi/3,R*.205,.0015)]
    for k in range(3):v+=[q(2*pi*k/3,R,-.002),q(2*pi*k/3+pi/3,R*.205,-.004)]
    for k in range(3):a,b,e=1+2*k,2+2*k,1+(2*k-1)%6;f+=[(0,b,a),(0,a,e),(a,b,b+6),(a,b+6,a+6),(e,a,a+6),(e,a+6,e+6)]
    geo('Stern',v,f,'E Stern')
    # camera between frame and star
    def pod(w0,w1,z0,z1,d,mat,k=.0055):
        P=[]
        for sx,zz,w in ((1,z0,w0),(1,z1,w1),(-1,z1,w1),(-1,z0,w0)):
            a0={(1,z0):-pi/2,(1,z1):0,(-1,z1):pi/2,(-1,z0):pi}[(sx,zz)];cx=sx*(w-k);cz=zz+(k if zz==z0 else -k);P+=[(cx+k*cos(a0+pi/2*i/4),cz+k*sin(a0+pi/2*i/4)) for i in range(5)]
        solid('Kamerahaus',[F.at(x,z,d) for x,z in P],(0,-.020,0),mat,.0012,2)
    pod(.0150,.0195,.6810,.7160,.0055,'E Kunststoff');e=F.at(0,.6985,.0050);anbau.ring(e,(0,1,-.12),.0078,.0012,'E Schwarzglanz',28,6);anbau.disc(e-Vector((0,.0006,0)),(0,1,-.12),.0075,'E Dunkel',28);beam(e-Vector((0,.002,0)),e+Vector((0,.0008,0)),.0042,'Optik',16)
