"""Turns the labelled skin into car parts: sheet metal with folded edges, shut
lines, lamp bodies, grille and bumper openings. Left half, later mirrored."""
import sys,os,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import flaeche as fl,kontur as ko
from haut import I,GAP
from kontur import Line
PAINT=('karosse','haube','tuer_v','tuer_h','deckel','stoss_v','stoss_h')
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-9)
class Part:
    def __init__(s,V,N,F):s.V,s.N,s.F=V,N,F
    def copy(s):return Part(s.V.copy(),s.N.copy(),s.F.copy())
    def border(s):
        """Directed border edges, without the middle of the car."""
        F=s.F;e=np.concatenate([F[:,[i,(i+1)%3]] for i in range(3)]);n=len(s.V)+1
        k=e[:,0]*n+e[:,1];b=e[~np.isin(k,e[:,1]*n+e[:,0])];mid=np.abs(s.V[:,0])<1e-7
        return b[~(mid[b[:,0]]&mid[b[:,1]])]
    def outward(s,b):
        d=unit(np.cross(s.V[b[:,1]]-s.V[b[:,0]],s.N[b[:,0]]+s.N[b[:,1]]));o=np.zeros_like(s.V)
        np.add.at(o,b[:,0],d);np.add.at(o,b[:,1],d);m=np.abs(s.V[:,0])<1e-7;o[m,0]=0
        o-=(o*s.N).sum(1,keepdims=True)*s.N;return unit(o)
    def smooth_normals(s):
        a,b,c=(s.V[s.F[:,i]] for i in range(3));f=np.cross(b-a,c-a);n=np.zeros_like(s.V)
        for i in range(3):np.add.at(n,s.F[:,i],f)
        m=np.abs(s.V[:,0])<1e-7;n[m,0]=0;s.N=unit(n);return s
    def split(s,mask):return sub(s,mask),sub(s,~mask)
def sub(s,mask):
    F=s.F[mask];u,i=np.unique(F,return_inverse=True);return Part(s.V[u].copy(),s.N[u].copy(),i.reshape(-1,3))
def join(*p):
    V=np.concatenate([q.V for q in p]);N=np.concatenate([q.N for q in p]);o=np.cumsum([0]+[len(q.V) for q in p])
    return Part(V,N,np.concatenate([q.F+k for q,k in zip(p,o)]))
def strip(rows,normals,edges):
    """Quads between rows of points that all share the numbering of the border."""
    n=len(rows[0]);V=np.concatenate(rows);N=np.concatenate(normals);a,b=edges.T;F=[]
    for k in range(len(rows)-1):F+=[np.stack((b+k*n,a+k*n,a+(k+1)*n),1),np.stack((b+k*n,a+(k+1)*n,b+(k+1)*n),1)]
    return Part(V,N,np.concatenate(F))
def flange(p,depth,round_=.0007,into=None,slope=0.):
    """Folded edge: a small radius, then the sheet runs inwards."""
    b=p.border()
    if not len(b):return None
    o=p.outward(b);u,i=np.unique(b,return_inverse=True);e=i.reshape(-1,2);V,N,o=p.V[u],p.N[u],o[u];d=-N if into is None else np.broadcast_to(unit(np.array(into,float)),N.shape)
    r1=V+o*round_+d*round_;r2=V+o*round_+d*depth-o*slope*depth
    return strip([V,r1,r1,r2],[N,unit(N+1.6*o),o,o],e)
def reveal(p,depth,into=None,taper=0.):
    """Wall of an opening. Its normals look into the hole."""
    b=p.border();o=p.outward(b);u,i=np.unique(b,return_inverse=True);e=i.reshape(-1,2);V,N,o=p.V[u],p.N[u],o[u]
    d=-N if into is None else np.broadcast_to(unit(np.array(into,float)),N.shape);q=strip([V,V+d*depth-o*taper],[-o,-o],e);q.F=q.F[:,::-1];return q
def round_over(p,rim):
    """Shades narrow trim as one even curve from edge to edge."""
    b=p.border();o=p.outward(b);u=np.unique(b);P,O=p.V[u],o[u];n=p.N.copy();half=np.empty(len(u))
    for i in range(0,len(u),400):
        d=np.linalg.norm(P[i:i+400,None]-P[None],axis=2);d[(O[i:i+400,None]*O[None]).sum(-1)>-.35]=9;half[i:i+400]=np.minimum(d.min(1),.06)*.5
    for i in range(0,len(p.V),400):
        d=np.linalg.norm(p.V[i:i+400,None]-P[None],axis=2);k=d.argmin(1);t=np.clip(1-d[np.arange(len(k)),k]/half[k],0,1);n[i:i+400]=unit(p.N[i:i+400]+rim*t[:,None]*O[k])
    return n
def lift(p,h,rim=.9,depth=.004):
    """Applied trim: stands proud of the surface, edges shaded as if rounded."""
    n=round_over(p,rim);p=p.copy();p.V+=p.N*h;f=flange(p,h+depth,.0004);p.N=n;return join(p,f)
def thin(p,ratio):
    """Fewer triangles where the surface is calm. Shading stays that of the exact surface."""
    if THIN is None or ratio>=1:return p
    V,F=THIN(p.V,p.F,ratio);V[np.abs(V[:,0])<2e-5,0]=0;q,N=fl.settle(fl.body,V,0);return Part(V,N,F)
THIN=None
def sink(p,d,dir=None):
    q=p.copy();q.V+= -q.N*d if dir is None else unit(np.array(dir,float))*d;return q
class Skins:
    def __init__(s,file):
        d=np.load(file);s.all=Part(d['V'],d['N'],d['F']);s.tag=d['tag']
    def get(s,*names,where=None):
        m=np.isin(s.tag,[I[n] for n in names])
        if where is not None:m&=where(s.all.V[s.all.F].mean(1))
        return sub(s.all,m)
def fine(p,lines,size):
    """Cuts a part along outlines and returns its pieces, the rest comes last."""
    k=fl.Skin(fl.body,p.V,p.N,p.F);k.tag[:]=0;every=lambda q:np.ones(len(q.F),bool)
    for i,g in enumerate(lines):m=k.cut(g,(lambda q:q.tag==0),size);k.tag[m]=i+1
    a=Part(k.V,k.N,k.F);return [sub(a,k.tag==i+1) for i in range(len(lines))]+[sub(a,k.tag==0)]
def build(file):
    """List of (node, material, part). Nodes ending in _ get L or R."""
    s=Skins(file);out=[]
    def add(node,mat,*p):
        for q in p:
            if q is not None and len(q.F):out.append((node,mat,q))
    # ------------------------------------------------ sheet metal
    def node_of(c):
        r=np.full(len(c),'Karosserie',object);low=c[:,2]<np.where(c[:,1]>.5,1.02,1.03)
        r[(c[:,1]>.62)&low]='FlankeV_';r[(c[:,1]<-1.05)&low]='FlankeH_';r[(np.abs(c[:,1])<1.2)&(c[:,2]<.30)]='Schweller_'
        r[(c[:,2]>1.0)&(r=='Karosserie')]='Dach';return r
    k=thin(s.get('karosse','schweller'),.34);n=node_of(k.V[k.F].mean(1));seal=flange(k,.011);sn=node_of(seal.V[seal.F].mean(1))
    for q in np.unique(n):add(q,'Lack',sub(k,n==q))
    for q in np.unique(sn):add(q,'Lack',sub(seal,sn==q))
    p=thin(s.get('haube'),.8);add('Haube','Lack',p,flange(p,.011))
    # The boot lid lies deeper than the bumper around it and has a sharp fold below the number plate.
    p=s.get('deckel','blende_h');hole,p=fine(p,[Line('R',ko.GRASP,(0,))],.008);add('Heckklappe','E Dunkel',sink(hole,.028,(0,1,.25)),reveal(hole,.030,(0,1,.25)))
    seal=flange(p,.016);low,p=fine(thin(p,.6),[lambda q:q[:,2]-FOLD],.010)
    for q,e in ((p,1e-4),(low,-1e-4),(seal,None)):add('Heckklappe','Lack',inset(q,e))
    for t,o in (('tuer_v',ko.GRIP_F),('tuer_h',ko.GRIP_R)):
        g,p=fine(s.get(t),[Line('S',o,(3,))],.009);p=thin(p,.34);add('Tuer_','Lack',p,flange(p,.011))
        # the handle: a painted blade over a dark recess, bright strip at its lower edge
        add('Tuer_','E Dunkel',sink(g,.016),reveal(g,.017));c=(g.V.min(0)+g.V.max(0))/2
        low=Line('S',[(u,w-(3.1 if w>(262 if t=='tuer_v' else 258.5)+3.4 else 0)) for u,w in o],(3,),grow=-.5);h,_=fine(g,[low],.008);add('Tuer_','Lack',lift(h,.010,1.0,.006))
        q=Part(h.V-[0,0,.0095],h.N,h.F);m=q.V[q.F].mean(1)[:,2]<np.interp(q.V[q.F].mean(1)[:,1],*low_edge(q));add('Tuer_','E Chrom',lift(sub(q,m),.004,.9,.004))
    p=thin(s.get('stoss_v'),.8);add('SchuerzeV','Lack',p,flange(p,.011))
    p=thin(s.get('stoss_h'),.6);add('SchuerzeH','Lack',p,flange(p,.045))
    # shut lines: a dark strip underneath
    g=thin(s.get('spalt'),.4);c=g.V[g.F].mean(1);m=(c[:,1]<-2.2)&(c[:,2]<.86)&(c[:,2]>.60);m[m]&=np.abs(Line('R',ko.TRUNK,(0,3,17))(c[m]))<.008
    add('Karosserie','E Dunkel',sink(sub(g,~m),.0085),inset(sink(sub(g,m),.0085)))
    # ------------------------------------------------ front
    corner=scoop();add('SchuerzeV','Lack',corner['luft'],corner['fang']);g=corner['gitter'];add('SchuerzeV','E Gitter',g);add('SchuerzeV','E Dunkel',flange(g,.006))
    p=thin(s.get('panel'),0.6);add('SchuerzeV','E Schwarzglanz',p,flange(p,.008))
    p=thin(s.get('rahmen'),0.8);add('SchuerzeV','E Chrom',lift(p,.005,1.1,.03))
    p=thin(s.get('grill'),0.5);add('SchuerzeV','E Gitter',sink(p,.024,(0,-1,0)));add('SchuerzeV','E Dunkel',reveal(p,.026,(0,-1,0)))
    p=thin(s.get('einlass'),0.5);add('SchuerzeV','E Dunkel',sink(p,.075,(0,-1,0)),reveal(p,.076,(0,-1,0)))
    p=thin(s.get('lippe'),0.8);add('Splitter','E Chrom',lift(p,.003,1.2))
    p=thin(s.get('wasserkasten'),0.4);add('Haubenrand','E Kunststoff',sink(p,.016,(0,0,-1)),reveal(p,.03,(0,0,-1)))
    # ------------------------------------------------ headlamp
    p=thin(s.get('lampe'),0.6);add('LichtV_','Optik',p);add('LichtV_','E Dunkel',flange(p,.02));inn=(.20,-1,-.05)
    drl,rest=fine(p,[Line('F',ko.DRL,ko.DRL_HARD)],.0032);bow_a,bow_b,rest=fine(rest,[Line('F',ko.BOW_A,(0,3,4,7)),Line('F',ko.BOW_B,(0,3,4,7))],.006)
    for q,deep in ((drl,.012),(bow_a,.026),(bow_b,.026)):
        q=sink(q,deep,inn);add('LichtV_','LED',q);add('LichtV_','E Lampengrund',flange(q,.022,into=inn))
    q=sink(rest,.095,inn);add('LichtV_','E Lampengrund',q);add('LichtV_','E Dunkel',reveal(p,.097,inn))
    # ------------------------------------------------ glass and its frames
    p=thin(s.get('scheibe'),0.3);add('Scheibe','E Glas',p);p=thin(s.get('scheibenrand'),0.6);add('Scheibenrahmen','E Schwarzglanz',p,flange(p,.006))
    p=thin(s.get('heckscheibe'),0.35);add('Heckglas','E Glas',p);p=thin(s.get('heckrand'),0.5);add('Karosserie','E Schwarzglanz',p,flange(p,.006))
    for t in ('glas_v','glas_h','glas_q'):p=thin(s.get(t),.3);add('Fenster_','E Glas',sink(p,.0022));add('Tuer_','E Dunkel',reveal(p,.006))
    p=thin(s.get('saeule'),0.4);add('Tuer_','E Schwarzglanz',p);p=thin(s.get('chrom'),0.6);add('Tuer_','E Chrom',lift(p,.0026,1.1))
    # ------------------------------------------------ sill
    p=thin(s.get('boden',where=lambda c:c[:,1]<1.8),.08);add('Boden','E Kunststoff',p)
    p=thin(s.get('boden',where=lambda c:c[:,1]>=1.8),.5);add('SchuerzeV','E Kunststoff',p)   # black lower edge in front
    # ------------------------------------------------ tail
    p=thin(s.get('ruecklicht'),.5);c=p.V[p.F].mean(1);wing=lambda c:c[:,0]<np.interp(c[:,2],[.78,.83,.93],[-.536,-.556,-.594])
    for node,m in (('LichtH_',wing(c)),('Heckklappe',~wing(c))):
        q=sub(p,m);deep=(.9,.75,0) if node=='LichtH_' else (0,1,0)
        # clear glass above, red glass below, behind it a deep bright housing
        red,clear=fine(q,[Line('R',ko.LAMP_RED)],.008);add(node,'E Rubin',red);add(node,'E Klarglas',clear);add(node,'E Dunkel',flange(q,.012))
        low,up=fine(q,[Line('R',ko.LAMP_RED)],.008);add(node,'E Rubingrund',sink(low,.040,deep));add(node,'E Reflektor',sink(up,.046,deep));add(node,'E Reflektor',reveal(q,.046,deep))
    p=s.get('leiste');add('Heckklappe','E Chrom',lift(p,.0035,1.1))
    p=thin(s.get('schuerze'),0.45);add('Diffusor','E Diffusor',p,flange(p,.01));p=thin(s.get('schlitz'),0.35);add('Diffusor','E Dunkel',sink(p,.022,(0,1,0)),reveal(p,.024,(0,1,0)))
    p=thin(s.get('rohr'),1);add('Blende','E Chrom',lift(p,.006,1.2,.01));p=s.get('stab');add('Blende','E Chrom',lift(p,.002,1.2,.01))
    p=thin(s.get('reflex'),0.8);add('SchuerzeH','E Rubin',lift(p,.0012,.5));add('SchuerzeH','E Dunkel',ring(p,.0018,.0008))
    return out
FOLD=.692
def lid(x,z):
    """How far the boot lid lies inside the outer skin."""
    return .030*fl.step(.875,.70,z)-.24*fl.step(.50,.22,np.abs(x))*np.maximum(FOLD-z,0)
def inset(p,side=None):
    """Moves a part inwards with the lid. The shading is worked out, not averaged, so nothing looks dented."""
    q=p.copy();x,z=q.V[:,0],q.V[:,2];e=5e-5
    if side:z=np.maximum(z,FOLD+1e-4) if side>0 else np.minimum(z,FOLD-1e-4)
    q.V[:,1]+=lid(x,q.V[:,2])
    q.N=unit(np.stack((q.N[:,0]-q.N[:,1]*(lid(x+e,z)-lid(x-e,z))/(2*e),q.N[:,1],q.N[:,2]-q.N[:,1]*(lid(x,z+e)-lid(x,z-e))/(2*e)),1));return q
def along(P,n):
    """n points spread evenly over a polyline."""
    d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))];t=np.linspace(0,d[-1],n);return np.stack([np.interp(t,d,P[:,k]) for k in (0,1)],1)
def scoop():
    """The corner intake as two even surfaces that meet in a fold: an overhang above that looks
    down, and the lower wing that comes forward out of the fold. Worked out on the front photograph."""
    n,m=97,25;o=ko.smooth(ko.SCOOP,7,True,(0,));e=int(np.argmin(np.hypot(*(o-[592,405]).T)));top=along(o[:e+1],n);low=along(np.r_[o[e:],o[:1]][::-1],n)
    fold=along(ko.smooth([tuple(o[0]),(485,384.6),(505,384.2),(530,385.2),(545,391),(562,400),(580,406.5),tuple(o[e])],7,False),n);s=np.linspace(0,1,n)[:,None]
    deep=.072*fl.step(-.05,.60,s)*fl.step(1.03,.50,s);out={};uv=[];dep=[]
    for name,edge,shape in (('luft',top,lambda t:1-t**2.6),('fang',low,lambda t:1-t)):
        t=np.linspace(0,1,m)[None];Q=(fold[:,None]*(1-t[...,None])+edge[:,None]*t[...,None]).reshape(-1,2);h=(deep*shape(t)).reshape(-1);V=ko.hit('F',Q,fl.body,3.,5.5,160);V[:,1]-=h;V[:,0]+=h*.12
        a=(np.arange(n-1)[:,None]*m+np.arange(m-1)[None]).reshape(-1);F=np.concatenate((np.stack((a,a+1,a+m+1),1),np.stack((a,a+m+1,a+m),1)));A=np.linalg.norm(np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]),axis=1);F=F[A>1e-9];q=Part(V,np.zeros_like(V),F).smooth_normals()
        if q.N[np.unique(F)][:,1].mean()<0:q.F=q.F[:,::-1];q.smooth_normals()
        out[name]=q;uv.append(Q);dep.append(h)
    uv=np.concatenate(uv[:1]);dep=dep[0]
    def depth(q):
        """Depth of the overhang at picture points."""
        d=((np.asarray(q,float)[:,None]-uv[None])**2).sum(2);w=np.exp(-(d-d.min(1,keepdims=True))/(2*1.3**2));return (w*dep).sum(1)/w.sum(1)
    global DEPTH;DEPTH=depth
    v=ko.smooth([(a+(563-a)*.03,b+(378-b)*.03) for a,b in ko.VENT],5);c=v.mean(0);k=len(v);R=np.linspace(1,0,13)[:-1];Q=np.concatenate([c+(v-c)*r for r in R]+[c[None]]);V=ko.hit('F',Q,fl.body,3.,5.5,160);h=depth(Q)-.0022;V[:,1]-=h;V[:,0]+=h*.12
    F=[(r*k+i,r*k+(i+1)%k,(r+1)*k+(i+1)%k) for r in range(11) for i in range(k)]+[(r*k+i,(r+1)*k+(i+1)%k,(r+1)*k+i) for r in range(11) for i in range(k)]+[(11*k+i,11*k+(i+1)%k,12*k) for i in range(k)];q=Part(V,np.zeros_like(V),np.array(F)).smooth_normals()
    if q.N[:,1].mean()<0:q.F=q.F[:,::-1];q.smooth_normals()
    out['gitter']=q;return out
DEPTH=None
def low_edge(p):
    """Height of the lower third over the length of a part."""
    y=np.linspace(p.V[:,1].min(),p.V[:,1].max(),14);z=[]
    for a in y:k=np.abs(p.V[:,1]-a)<.012;z.append(p.V[k,2].min()+.007 if k.any() else 0)
    return y,np.array(z)
def drl_shift(p,d,dir):return sink(p,d,dir)
def ring(p,w,h):
    """Thin raised frame around a part."""
    b=p.border();o=p.outward(b);u,i=np.unique(b,return_inverse=True);e=i.reshape(-1,2);V,N,o=p.V[u],p.N[u],o[u]
    return strip([V,V+N*h+o*w*.3,V+N*h+o*w*.7,V+o*w],[unit(N-o),unit(N-.5*o),unit(N+.5*o),o],e)
