"""Head lamps and tail lamps. Every part is traced in the pixels of a close photograph. The
camera of that photograph is known, so a pixel is a ray: it meets the glass, and a part that
lies deeper sits further along the same ray."""
from meshlib import *
import numpy as np,kontur as ko,flaeche as fl
S=.17
VP=np.array([[161.0, 328.0, 164.3, 327.5], [186.2, 375.2, 187.5, 375.7], [211.5, 422.5, 212.3, 423.1], [236.8, 469.8, 236.5, 470.9], [262.0, 517.0, 259.4, 519.3], [314.8, 512.4, 312.4, 520.4], [366.1, 499.5, 363.4, 506.0], [415.4, 479.9, 410.8, 482.2], [466.4, 466.4, 460.5, 463.6], [519.3, 461.8, 512.6, 454.4], [572.2, 457.8, 565.7, 452.0], [624.7, 450.5, 618.8, 453.0], [675.3, 435.4, 671.1, 444.9], [721.9, 410.5, 720.3, 425.4], [765.7, 380.5, 760.0, 390.5], [805.8, 346.0, 790.5, 347.3], [830.0, 300.0, 803.4, 296.1], [783.8, 270.7, 768.9, 258.1], [727.5, 261.6, 713.7, 253.5], [670.5, 261.4, 658.3, 255.8], [613.6, 265.6, 603.2, 261.9], [556.8, 271.8, 548.0, 267.6], [500.0, 278.0, 492.9, 274.1], [443.5, 286.5, 437.8, 281.1], [387.0, 295.1, 382.9, 288.7], [330.6, 304.1, 328.0, 297.2], [274.2, 313.1, 273.4, 306.7], [217.8, 322.2, 218.8, 316.8]])
HP=np.array([[1185.0, 632.0, 1194.6, 632.7], [1111.0, 632.8, 1119.6, 632.1], [1037.0, 633.6, 1044.5, 632.1], [963.1, 636.7, 969.5, 631.7], [889.4, 642.1, 894.4, 632.7], [815.7, 649.3, 819.5, 635.8], [742.3, 658.6, 745.8, 648.1], [672.9, 678.7, 678.9, 681.1], [635.0, 740.0, 641.6, 743.2], [677.0, 787.0, 672.6, 797.3], [726.1, 827.1, 723.4, 834.7], [781.3, 857.5, 781.3, 859.8], [842.2, 875.5, 842.4, 875.7], [905.2, 881.5, 905.3, 879.8], [968.7, 879.0, 968.3, 874.8], [1031.5, 870.1, 1030.9, 866.9], [1093.6, 856.4, 1093.4, 857.2], [1155.7, 842.8, 1155.6, 846.3], [1217.8, 829.2, 1217.5, 833.7], [1280.0, 816.0, 1279.8, 823.5], [1353.9, 819.0, 1346.7, 822.4], [1427.9, 822.1, 1413.6, 820.3], [1501.7, 819.7, 1480.2, 814.8], [1573.7, 803.2, 1545.7, 801.4], [1643.5, 778.5, 1609.5, 781.4], [1711.4, 749.3, 1670.4, 753.8], [1778.4, 718.0, 1733.5, 731.7]])
class Photo:
    """Solved camera q (place, two angles, roll, focal length) and a soft correction a -> b."""
    def __init__(s,q,c,pairs,back):
        s.q,s.c,s.back=q,c,back;a=pairs[:,:2]/300;n=len(a);r=((a[:,None]-a[None])**2).sum(2);M=np.zeros((n+3,n+3));M[:n,:n]=r*np.log(np.maximum(r,1e-12))*.5+4e-3*np.eye(n);T=np.c_[np.ones(n),a];M[:n,n:]=T;M[n:,:n]=T.T;s.a=a;s.w=np.linalg.solve(M,np.r_[pairs[:,2:]-pairs[:,:2],np.zeros((3,2))])
        h,v,t=q[3:6];f=np.array([np.sin(h)*np.cos(v),np.cos(h)*np.cos(v),np.sin(v)]);r_=np.cross(f,[0,0,1.]);r_/=np.linalg.norm(r_);u=np.cross(r_,f);s.f,s.r,s.u=f,r_*np.cos(t)+u*np.sin(t),u*np.cos(t)-r_*np.sin(t);s.o=np.array(q[:3])
    def rays(s,p):
        p=np.atleast_2d(np.asarray(p,float));x=p/300;r=((x[:,None]-s.a[None])**2).sum(2);p=p+(r*np.log(np.maximum(r,1e-12))*.5)@s.w[:-3]+np.c_[np.ones(len(x)),x]@s.w[-3:]
        d=s.f+((p[:,0]-s.c[0])/s.q[6])[:,None]*s.r-((p[:,1]-s.c[1])/s.q[6])[:,None]*s.u;return d/np.linalg.norm(d,axis=1,keepdims=True)
    def glass(s,p):
        """First point of the skin behind each pixel, body coordinates, and the ray."""
        d=s.rays(p);near=np.linalg.norm(s.o-np.array(s.back));ts=np.linspace(near-.55,near+.75,66);v=np.stack([fl.body(s.o+d*t) for t in ts],1);neg=v<0;k=np.where(neg.any(1),neg.argmax(1),len(ts)-1);k=np.maximum(k,1);i=np.arange(len(d));a,b=ts[k-1],ts[k];va,vb=v[i,k-1],v[i,k]
        for _ in range(4):
            m=a+(b-a)*np.clip(va/np.where(np.abs(va-vb)<1e-12,1,va-vb),.05,.95);vm=fl.body(s.o+d*m[:,None]);c=vm<0;b=np.where(c,m,b);vb=np.where(c,vm,vb);a=np.where(c,a,m);va=np.where(c,va,vm)
        return s.o+d*(a+(b-a)*np.clip(va/np.where(np.abs(va-vb)<1e-12,1,va-vb),0,1))[:,None],d
    def put(s,p,deep):
        """Pixels moved deep metres behind the glass, in car coordinates."""
        g,d=s.glass(p);return g+d*np.broadcast_to(np.asarray(deep,float),(len(g),))[:,None]+[0,S,0]
V=Photo((-3.96709,8.70749,.91136,2.67795,-.02479,9e-05,9600.38244),(436.5,340.5),VP,(-.68,1.95,.68))
H=Photo((-1.17591,-4.11874,.91052,.28795,-.00281,.01378,3216.53009),(1012.,674.5),HP,(-.50,-2.42,.86))
# ---------- parts, built for the left lamp and mirrored ----------
NODE=['LichtV'];CAM=[V]
def emit(v,f,m,smooth=True,name='Licht',uv=None,node=None):
    v=np.asarray(v,float)
    for sx,e in ((1,'L'),(-1,'R')):
        n=node or NODE[0];group(n if n in ('Heckklappe','Karosserie') else n+e);geo(name,[tuple(q) for q in v*[sx,1,1]],[tuple(q) if sx>0 else tuple(q)[::-1] for q in f],m,smooth,uv=uv)
def facing(v,f,d=None):
    """Faces turned so that they look towards the camera (or along d)."""
    v=np.asarray(v,float);d=CAM[0].o+[0,S,0]-v.mean(0) if d is None else np.asarray(d,float);t=0.
    for q in f:
        a=v[list(q)];n=sum(np.cross(a[i]-a[0],a[i+1]-a[0]) for i in range(1,len(q)-1));t+=n@d
    return f if t>0 else [tuple(q)[::-1] for q in f]
def net(R,m,closed=False,smooth=True,d=None,name='Licht'):
    R=np.asarray(R,float);a,b=R.shape[:2];v=R.reshape(-1,3);f=[(i*b+j,i*b+(j+1)%b,(i+1)*b+(j+1)%b,(i+1)*b+j) for i in range(a-1) for j in range(b if closed else b-1)];emit(v,facing(v,f,d),m,smooth,name)
def even(p,n,hard=None,curve=True):
    """Line through points, smoothed, n evenly spaced ones."""
    p=np.array(p,float);p=ko.smooth(p,8,False) if curve and len(p)>2 else p;d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))];u=np.linspace(0,d[-1],n) if hard is None else d[-1]*np.asarray(hard);return np.stack([np.interp(u,d,p[:,k]) for k in (0,1)],1)
def band(up,lo,deep,m,n=40,k=5,bulge=.0015,side=.010,rib=0.,wall='E Schwarzglanz',curve=True):
    """Body between two lines, its front slightly domed, with walls that go back into the dark."""
    a,b=even(up,n,curve=curve),even(lo,n,curve=curve);t=np.linspace(0,1,k);P=(a[:,None]*(1-t[None,:,None])+b[:,None]*t[None,:,None]).reshape(-1,2);z=(deep-bulge*np.sin(pi*t))[None]+(rib*(np.arange(n)%2))[:,None];R=CAM[0].put(P,(z*np.ones((n,k))).ravel()).reshape(n,k,3);net(R,m)
    if side:
        o=np.concatenate((a,b[::-1]));q=CAM[0].put(np.concatenate((o,o)),np.r_[np.full(2*n,deep),np.full(2*n,deep+side)]).reshape(2,2*n,3);net(q,wall,True,False)
def raster(up,lo,deep,cell=4.2,m='LED',fill=.80,n=60):
    """Diamond pattern of little prisms between two lines."""
    a,b=even(up,n),even(lo,n);L=np.hypot(*np.diff((a+b)/2,axis=0).T).sum();c=int(L/cell*2);v=[];P=[];u=np.linspace(0,1,n);at=lambda l,s:np.stack([np.interp(s,u,l[:,k]) for k in (0,1)],-1)
    rows=max(2,int(round(np.hypot(*(a-b).T).max()/cell*2)))
    for i in range(1,c):
        s=i/c;p,q=at(a,s),at(b,s);h=np.hypot(*(q-p))
        for j in range(1,rows):
            if (i+j)%2:continue
            w=j/rows;e=cell*fill/2;o=p+(q-p)*w
            if min(w,1-w)*h<e*.55:continue
            P+=[o+(-e,0),o+(0,e),o+(e,0),o+(0,-e),o]
    if not P:return
    g=CAM[0].put(P,np.tile([deep,deep,deep,deep,deep-.0007],len(P)//5));f=[(5*i+j,5*i+(j+1)%4,5*i+4) for i in range(len(P)//5) for j in range(4)];emit(g,facing(g,f),m,False)
def slab(pts,deep,thick,m,wall=None,curve=False,n=None):
    """Plate with the outline pts; deep is one depth or one for every point."""
    p=even(list(pts)+[pts[0]],n or 48)[:-1] if curve else np.array(pts,float);k=len(p);z=np.broadcast_to(np.asarray(deep,float),(len(pts),)) if not curve else np.full(k,deep)
    a=CAM[0].put(p,z);emit(a,facing(a,[tuple(range(k))]),m,False);q=np.stack((a,CAM[0].put(p,z+thick)));c=a.mean(0);f=[(j,(j+1)%k,k+(j+1)%k,k+j) for j in range(k)];v=q.reshape(-1,3)
    t=sum(np.cross(v[x[1]]-v[x[0]],v[x[3]]-v[x[0]])@(v[x[0]]-c) for x in f);emit(v,f if t>0 else [x[::-1] for x in f],wall or m,False)
def line(pts,deep,r,m,n=40,closed=False,sec=5,curve=True):
    p=even(list(pts)+([pts[0]] if closed else []),n,curve=curve);g=CAM[0].put(p,deep)
    for sx,e in ((1,'L'),(-1,'R')):nn=NODE[0];group(nn if nn=='Heckklappe' else nn+e);pipe([tuple(q*[sx,1,1]) for q in g],r,m,sec,closed and False)
def sq(t,e):return np.abs(t)**e*np.sign(t)
def lathe(c,n,prof,m,w=1.,h=1.,e=1.,seg=40,up=(0,0,1)):
    """Ring shaped part around the axis n at c. prof: (size, height along n). e<1 makes it a rounded square."""
    n=np.asarray(n,float);n/=np.linalg.norm(n);r=np.cross(up,n);r/=np.linalg.norm(r);t=np.cross(n,r);a=2*pi*np.arange(seg)/seg
    R=np.stack([c+np.outer(k*w*sq(np.cos(a),e),r)+np.outer(k*h*sq(np.sin(a),e),t)+n*z for k,z in prof]);net(R,m,True,True,n)
def words(t,p,deep,size,m,scale=1.,idx=3,toward=None,slope=None):
    """Lettering, readable on both sides of the car."""
    a=CAM[0].put([p,(p[0]+20,p[1]+(slope or 0)*20)],deep);x=a[1]-a[0];x/=np.linalg.norm(x);n=-CAM[0].rays([p])[0];z=np.cross(n,x);z/=np.linalg.norm(z);n=np.cross(x,z)
    for sx,e in ((1,'L'),(-1,'R')):
        group(NODE[0]+e);k=np.array([sx,1,1]);X=x*k*sx;Z=z*k;N=np.cross(X,Z);caption(t,tuple(a[0]*k),size,m,(tuple(X),tuple(Z),tuple(N)),scale,idx)
def onto(ring,g,rim=0.):
    """Points outside the outline (or nearer than rim) move onto it."""
    g=np.array(g,float);d=ko.signed(ring,g);k=np.flatnonzero(d>-rim)
    if len(k):
        a,b=ring,np.roll(ring,-1,0);e=b-a;w=g[k][:,None]-a[None];t=np.clip((w*e).sum(-1)/np.maximum((e*e).sum(-1),1e-9),0,1);z=a[None]+t[...,None]*e;i=((z-g[k][:,None])**2).sum(-1).argmin(1);z=z[np.arange(len(k)),i]
        c=ring.mean(0);n=c-z;g[k]=z+n/np.linalg.norm(n,axis=1,keepdims=True)*rim
    return g
def relief(u,v,depth,m,keep,ring):
    """Height field behind the glass on a grid of pixels."""
    U,W=np.meshgrid(u,v,indexing='ij');P=np.stack((U,W),-1).reshape(-1,2);ok=keep(P);P=np.where(ok[:,None],onto(ring,P),P);z=depth(P);idx=np.full(len(P),-1);idx[ok]=np.arange(ok.sum());g=CAM[0].put(P[ok],z[ok]);b=len(v);f=[]
    for i in range(len(u)-1):
        for j in range(b-1):
            q=[idx[i*b+j],idx[i*b+j+1],idx[(i+1)*b+j+1],idx[(i+1)*b+j]]
            if min(q)>=0:f.append(tuple(q))
    emit(g,facing(g,f),m)
st=lambda a,b,x:fl.step(a,b,x)
# ---------------------------------------------------------------- front
def front():
    NODE[0]='LichtV';CAM[0]=V;edge=VP[:,:2];ring=ko.smooth(edge,4,True,(0,4));inside=lambda P:ko.signed(ring,P)
    M1,M2,MC=(399.,405.),(631.5,365.5),(524.,372.);oval=lambda P,c,a,b:np.sqrt(((P[:,0]-c[0])/a)**2+((P[:,1]-c[1])/b)**2)
    hook=lambda x:np.interp(x,[190,250,280,350,450,550,610,700,750],[349,376,377,364,345,325,312,294,280])
    win=np.array([(271,396),(348,383),(347,430),(290,436)],float)
    def depth(P):
        x,y=P[:,0],P[:,1];z=np.full(len(P),.074);panel=(1-st(350,362,x+(y-400)*.12))*st(0,6,y-hook(x));z=z+(.040-z)*panel
        for c,a,b,d in ((M1,46,46,.108),(M2,62,50,.116),(MC,50,56,.098)):z=z+(d-z)*(1-st(.80,1.02,oval(P,c,a,b)))*(1-panel)
        z=z+(.032-z)*(1-st(-5,9,y-hook(x)))                                           # box of the daytime light
        low=np.interp(x,[262,300,340,380,425,455,483,500,540,580,615,645,680,715,760],[470,466,474,472,456,447,443,425,416,418,425,425,412,402,380]);z=z+(.036-z)*st(-1,7,y-low)
        z=np.where(ko.signed(win,P)<0,.070,z);d=-inside(P);return .012+(z-.012)*st(0,11,d)
    relief(np.arange(160,834,4.),np.arange(252,524,4.),depth,'E L Gehaeuse',lambda P:inside(P)<4.2,ring)
    # the daytime light: bright blade, two fine lines and the wide hook below
    top=[(193,344),(213,339.5),(236,335.5),(300,326),(400,310.5),(500,297),(600,284),(700,274.5),(735,275),(749,278.5)]
    hole=[(279,399.5),(310,394),(341,388.5),(341,409),(331,423),(304,429),(292,423.5),(285,411)]
    line(top,.014,.0008,'LED',70);line([(222,343),(260,336),(320,327),(400,315),(500,301),(600,288),(690,277)],.018,.0005,'E Stern',50)
    band([(252,342),(300,334),(360,324.5),(431,313.5),(500,304),(548,297),(610,288),(665,281),(713,277.5)],[(253,342.6),(262,348),(280,350.5),(314,348.5),(431,329),(548,309),(620,295),(665,286),(713,278.6)],.017,'LED',150,5,.0022,.012,.0005)
    line([(218,344),(226,351),(238,357),(260,362),(283,361),(350,350.5),(450,333.5),(550,314.5),(606,305)],.017,.0008,'LED',60);line([(667,296),(700,290),(725,283),(748,278)],.017,.0006,'LED',16)
    band([(193,343.6),(214,345),(225,354),(240,361),(262,366),(285,365.5),(350,355),(450,338),(550,319),(608,308.5),(660,299),(702,291)],[(193,344.4),(205,357.5),(225,367),(250,372),(276,371.5),(300,369),(356,359),(467,338),(550,322.5),(608,311),(660,300.5),(702,291.6)],.015,'LED',90,4,.0016,.012,0)
    words('MERCEDES-BENZ',(636,301.5),.0155,.0074,'E Linse',1.10,2,slope=-.155)
    # a black cheek closes the housing above the blade
    band([(330,310),(400,299),(500,284),(600,272),(700,263),(760,269)],[(330,313),(400,303),(500,289),(600,277),(700,268),(760,272)],.010,'E Schwarzglanz',30,3,.0006,.006)
    # stepped panel beside the grille, with the small window in it
    for i,(y0,y1,x0,x1) in enumerate(((381,372,228,350),(387,378,231,351),(393,384,234,352),(444,436,262,300),(451,443,266,303),(458,449,270,360),(464,455,274,366),(470,461,279,372))):
        band([(x0,y0),((x0+x1)/2,(y0+y1)/2-.6),(x1,y1)],[(x0+1.5,y0+2.6),((x0+x1)/2,(y0+y1)/2+2),(x1,y1+2.6)],.0350,'E L Blende',14,3,.0008,.006)
    frame_=[(238,399),(300,390),(348,383),(351,407),(347,430),(300,436),(254,441),(245,420)]
    a=V.put(frame_,.0345);b=V.put(hole,.0345);c=V.put(hole,.060);v=np.concatenate((a,b,c));emit(v,facing(v,[(j,(j+1)%8,8+(j+1)%8,8+j) for j in range(8)]),'E L Blende',False);f=[(8+j,8+(j+1)%8,16+(j+1)%8,16+j) for j in range(8)];emit(v,facing(v,f,-np.cross(b[2]-b[0],b[5]-b[0])*0+V.o-b.mean(0)),'E Schwarzglanz',False);line(hole,.0340,.0006,'E Stern',41,True,5,False)
    # cut glass in the window
    for pts,z,m in (([(281,400),(299,397),(304,427),(293,423)],(.050,.044,.056,.060),'E L Spiegel'),([(299,397),(313,394.5),(310,411),(303,420)],(.044,.058,.048,.056),'E Stern'),([(313,394.5),(325,392),(327,420),(310,411)],(.058,.046,.055,.048),'E L Spiegel'),([(303,420),(310,411),(327,420),(318,426),(305,428)],(.056,.048,.055,.058,.058),'E Stern'),([(325,392),(340,389.5),(340,408),(327,420)],(.046,.058,.056,.055),'E L Spiegel')):g=V.put(pts,z);emit(g,facing(g,[tuple(range(len(pts)))]),m,False)
    slab([(306,441),(349,434.5),(349,442.5),(309,449)],.0325,.004,'E Schwarzglanz');slab([(330,438),(348.4,435.2),(348.4,441.8),(330,444.9)],.0322,.0004,'E Stern');words('DIGITAL',(319,443),.0322,.0052,'E Stern',1.,3,slope=-.15);words('LIGHT',(339,440),.0318,.0052,'E Dunkel',1.,3,slope=-.15)
    # two projectors: glossy barrel, bright bezel, dark funnel, square lens
    ax=np.array([-.10,1,-.01])
    for (u,v),w,h,deep,L in ((M1,.0180,.0170,.060,.075),(M2,.0225,.0245,.064,.085)):
        c=V.put([(u,v)],deep)[0]
        lathe(c,ax,[(1.62,-L),(1.66,-L*.45),(1.64,-.012),(1.58,-.001),(1.50,.003),(1.43,.001)],'E Schwarzglanz',w,h,.62,48)
        lathe(c,ax,[(1.43,.001),(1.40,.0025),(1.34,.0020),(1.31,-.001)],'E L Spiegel',w,h,.60,48);lathe(c,ax,[(1.31,-.001),(1.24,-.006),(1.16,-.009),(1.12,-.004),(1.07,-.002),(1.03,-.004)],'E Schwarzglanz',w,h,.58,48)
        lathe(c,ax,[(1.03,-.004),(.995,.0005),(.95,.0030)],'E Linse',w,h,.56,48);lathe(c,ax,[(.95,.0030),(.86,.0062),(.66,.0102),(.4,.0128),(.15,.0138),(.004,.0140)],'LED',w,h,.58,48)
        # cooling fins around the back of the barrel
        for i in range(9):lathe(c,ax,[(1.66,-L*.42-i*.0042),(1.80,-L*.42-i*.0042),(1.80,-L*.42-.0014-i*.0042),(1.66,-L*.42-.0014-i*.0042)],'E L Gehaeuse',w,h,.62,28)
    # arms with a small bright rod on the outer side of both
    for pts in ([(424,393),(437,386),(460,383),(487,377),(489,392),(484,399),(440,410),(428,411)],[(676,350),(690,343),(713,338),(741,332),(744,345),(738,352),(697,364),(681,366)]):
        slab(pts,.050,.030,'E L Blende');q=np.array(pts);c=q.mean(0);i=lambda k,s:c+(q[k]-c)*s;slab([c+(q[0]-c)*.35+(0,4),c+(q[4]-c)*.80+(0,-1),c+(q[4]-c)*.80+(-1,4),c+(q[0]-c)*.35+(1,9)],.0485,.004,'E Stern');line([q[1],q[2],q[3]],.0490,.0008,'E L Spiegel',10);line([q[6]+(2,-3),q[5]+(0,-3)],.0488,.0007,'E Stern',6)
    for x0,y0 in ((470,408),(722,368)):
        for i in range(6):slab([(x0-26+i*1.2,y0+i*4.2),(x0+12-i*2,y0-6+i*4.2),(x0+12-i*2,y0-4.2+i*4.2),(x0-26+i*1.2,y0+1.8+i*4.2)],.066,.02,'E L Gehaeuse')
    # round reflector between them: wide bright ring, deep bowl, cut facets
    c=V.put([MC],.052)[0];n=np.array([-.16,1,.02]);R=.0395
    lathe(c,n,[(1.07,-.05),(1.07,-.004),(1.03,.001)],'E Schwarzglanz',R,R,1.,56);lathe(c,n,[(1.03,.001),(1.00,.0025),(.88,.0005),(.86,-.003)],'E L Spiegel',R,R,1.,56);lathe(c,n,[(.86,-.003),(.83,-.016),(.70,-.030),(.42,-.040),(.02,-.043)],'E Schwarzglanz',R,R,1.,56)
    lathe(c,n,[(.80,-.010),(.785,-.0092),(.77,-.010)],'E Stern',R,R,1.,56)
    for pts,z in (([(498,345),(513,342),(516,356),(510,372)],(.055,.060,.068,.058)),([(510,372),(516,356),(520,372),(512,384)],(.058,.068,.062,.056)),([(512,384),(553,378),(549,385),(514,390)],(.054,.060,.064,.058)),([(512,386),(520,398),(523,416),(508,418)],(.056,.064,.060,.054)),([(516,388),(545,392),(536,410),(524,404)],(.060,.066,.070,.064)),([(518,350),(538,344),(548,372),(520,374)],(.070,.076,.070,.066))):g=V.put(pts,z);emit(g,facing(g,[tuple(range(4))]),'E L Spiegel' if z[0]<.060 else 'E Schwarzglanz',False)
    # waves of light along the lower edge, made of small prisms
    for up,lo,wedge in (([(264,477),(285,473.5),(303,473.5),(338,478),(374,475),(423,460),(458,451),(483,448)],[(264,477.6),(285,486.5),(320,493),(356,491.5),(401,480.5),(445,462),(465,456),(483,449.5)],([(306,471.5),(325,467.5),(350,468),(383,472)],[(306,472.4),(338,476.6),(366,475),(383,472.6)])),
        ([(498,431),(516,427.8),(534,427),(569,431.5),(605,431.5),(640,421.5),(676,411.5),(713,407.5)],[(498,431.6),(516,437.5),(543,442.5),(578,445),(613,441.6),(645,433.5),(680,420.7),(713,408.6)],([(540,425),(556,420),(585,421),(618,425)],[(540,425.8),(569,430),(600,430),(618,425.8)]))):
        band(up,lo,.0205,'E L Raster',46,4,.0012,.012);raster(up,lo,.0186);line(up,.0190,.00045,'LED',50);line(lo,.0190,.00045,'LED',50);band(*wedge,.026,'E L Raster',16,3,.0006,.008);raster(*wedge,.0248)
    slab([(536,423),(560,414),(591,408),(604,414),(618,423),(590,420),(560,419)],.030,.006,'E L Spiegel');slab([(306,469),(330,463),(352,465),(386,470),(350,466.5),(325,466)],.030,.004,'E L Gehaeuse')
    band([(285,497),(340,501),(400,486),(450,465),(500,455)],[(285,500),(340,504),(400,489),(450,468),(500,458)],.019,'E Schwarzglanz',30,3,.0008,.008);band([(520,452),(580,453),(640,444),(700,420),(740,392)],[(520,454.5),(580,455.5),(640,446.5),(700,422.5),(740,394.5)],.019,'E Schwarzglanz',30,3,.0008,.008)
# ---------------------------------------------------------------- rear
W_OUT=[(941,651),(1036,650),(1046,662),(1056,680),(1066,692),(1080,703),(1110,722),(1135,738),(1146,748),(1148,757),(1143,768),(1137,778),(1128,782),(1100,780),(1050,774.5),(1015,773),(980,775),(940,779.5),(905,782),(890,780),(878,774),(866,763),(862,752),(866,742),(880,731),(900,717),(920,704),(930,692),(937,672)]
W_STAR=[(1001,663),(1004,672),(1012,693),(1020,712),(1035,725),(1060,736),(1096,753.5),(1060,746),(1020,737),(1005,735),(985,737),(960,745),(934,754),(955,742),(980,728),(993,718),(998,705),(998.5,690)]
L_OUT=[(1383,654),(1455,655),(1467,665),(1477,680),(1487,692),(1510,705),(1535,722),(1548,731),(1556,742),(1555,752),(1550,763),(1543,768),(1530,768),(1500,763),(1455,757),(1430,756),(1400,759),(1360,766),(1345,767),(1336,761),(1322,747),(1317,737),(1322,727),(1340,713),(1360,699),(1370,688),(1377,670)]
L_STAR=[(1418,664),(1421,675),(1428,690),(1434,703),(1447,713),(1470,725),(1492,737.5),(1460,730),(1440,724),(1428,723),(1410,726),(1390,732),(1369,737.5),(1390,724),(1410,713),(1417,702),(1418,688)]
def polar(p,c,a,hard=()):
    """Radius of a closed outline around c at the angles a."""
    q=ko.smooth(p,8,True,hard)-np.array(c);t=np.arctan2(q[:,1],q[:,0]);o=np.argsort(t);t,r=t[o],np.hypot(*q[o].T);return np.interp(a,np.r_[t-2*pi,t,t+2*pi],np.r_[r,r,r])
def body(out,star_,c,deep,node):
    """Light body: wall, rounded rim, raised face, and the dark star let into it."""
    NODE[0]=node;tips=[np.arctan2(star_[i][1]-c[1],star_[i][0]-c[0]) for i in (0,6,12)];a=np.unique(np.r_[np.linspace(-pi,pi,133)[:-1],[t+d for t in tips for d in (-.05,-.02,0,.02,.05)]]);e=np.stack((np.cos(a),np.sin(a)),1);o=polar(out,c,a,(0,1));s=polar(star_,c,a,(0,6,12));inner=np.maximum(s+3.,o-22*np.clip((o-s)/40,.15,1));mid=np.maximum(s+2.4,o-27*np.clip((o-s)/40,.15,1));P=lambda r,z:H.put(np.array(c)+e*np.asarray(r)[:,None],np.asarray(z))
    net([P(o+2.2,deep+.026),P(o+1.2,deep+.006)],'E L Rot',True);net([P(o+1.2,deep+.006),P(o,deep+.0025),P(o-1.6,deep+.0010),P(o-3.2,deep+.0003)],'E L Rand',True);net([P(o-3.2,deep+.0003),P(o-6,deep),P(inner,deep-.0004),P(mid,deep+.0012)],'Ruecklicht',True);net([P(mid,deep+.0012),P((mid+s+1.2)/2,deep+.0016),P(s+2.2,deep+.0020)],'Ruecklicht',True);net([P(s+2.2,deep+.0020),P(s+.6,deep+.0026)],'E L Rand',True);net([P(inner+.4,deep-.0009),P(inner-.4,deep-.0009)],'E L Rand',True)
    net([P(s+.6,deep+.0026),P(s,deep+.006)],'E L Rot',True,False);q=P(s,deep+.006);m=H.put([c],deep+.0045);v=np.concatenate((q,m));k=len(a);emit(v,facing(v,[(j,(j+1)%k,k) for j in range(k)]),'E L Rot',False)
    # dotted field on the star
    D=[];x0,x1=min(p[0] for p in star_),max(p[0] for p in star_);y0,y1=min(p[1] for p in star_),max(p[1] for p in star_);X,Y=np.meshgrid(np.arange(x0,x1,4.),np.arange(y0,y1,4.));g=np.stack((X.ravel(),Y.ravel()),1);g=g[ko.signed(np.array(star_,float),g)<-1.6];dots(g,deep+.0040,1.1,'E L Hellrot')
    # shine on the housing around it
    u=np.linspace(-1,1,9);lid=node=='Heckklappe';ring=ko.smooth([(1196,644),(1830,645),(1760,722),(1690,752),(1560,805),(1450,818),(1292,812),(1262,752)] if lid else [(690,668),(850,648),(1000,644),(1172,645),(1210,690),(1240,750),(1268,812),(1000,870),(860,870),(700,800),(645,745)],6,True,(0,1,7) if lid else (3,6));R=H.put(onto(ring,[(c[0]+x*(x1-x0)*1.15,c[1]+y*(y1-y0)*1.0) for x in u for y in u],3.),deep+.014);f=[(i*9+j,i*9+j+1,i*9+j+10,i*9+j+9) for i in range(8) for j in range(8)];emit(R,facing(R,f),'Lichthof',True,'Lichthof',[((x+1)/2,(y+1)/2) for x in u for y in u])
def dots(g,deep,r,m):
    if not len(g):return
    o=np.array([(-1,0),(0,1),(1,0),(0,-1)])*r;P=(g[:,None]+o[None]).reshape(-1,2);v=H.put(P,deep);f=[tuple(range(4*i,4*i+4)) for i in range(len(g))];emit(v,facing(v,f),m,False)
def field(poly,deep,step,r,m,skew=0.):
    p=np.array(poly,float);X,Y=np.meshgrid(np.arange(p[:,0].min(),p[:,0].max(),step),np.arange(p[:,1].min(),p[:,1].max(),step*.8));X=X+(np.arange(len(X))%2)[:,None]*step/2;g=np.stack((X.ravel(),Y.ravel()),1);dots(g[ko.signed(p,g)<-r*1.3],deep,r,m)
def rear():
    CAM[0]=H;NODE[0]='LichtH'
    body(W_OUT,W_STAR,(1004.,724.),.026,'LichtH');body(L_OUT,L_STAR,(1428.,713.),.026,'Heckklappe')
    NODE[0]='LichtH'
    # shelf of light under the star and the lit cheek beside the gap
    band([(858,784),(950,784.5),(1050,785),(1156,786)],[(864,788.5),(950,789),(1050,789),(1150,789.2)],.022,'Ruecklicht',24,3,.0008,.006,0,'E L Rot')
    band([(1178,660),(1192,690),(1206,722),(1228,772)],[(1188,664),(1206,692),(1224,722),(1239,770)],.022,'Bremslicht',20,4,.0015,.008,0,'E L Rot');band([(1172,658),(1186,690),(1200,724),(1216,774)],[(1177,660),(1191,690),(1205,722),(1227,772)],.024,'E L Hellrot',20,3,.0006,.006,0,'E L Rot')
    right=[(1060,656),(1136,656),(1148,668),(1184,778),(1160,781),(1157,752),(1142,736),(1086,699),(1068,682)];slab(right,.033,.010,'E L Rot');field(right,.0322,5.2,1.7,'E L Hellrot');line([(1062,655),(1136,655),(1149,667),(1186,779),(1160,783)],.030,.0005,'E L Hellrot',30,False,4,False)
    # round chamber on the left of the star, framed by an arc
    a=np.linspace(0,2*pi,41)[:-1];c=np.array((806.,728.));ov=lambda k:c+np.stack((np.cos(a)*k*49*(1-.10*np.sin(a)),np.sin(a)*k*56),1)
    net([H.put(ov(k),z) for k,z in ((1.,.024),(.97,.027),(.86,.033),(.6,.038),(.3,.040),(.01,.041))],'E L Rot',True)
    for k in range(9):
        y=690+k*9.5;h=(1-((y-728)/54)**2)**.5*54;h*=.86;band([(806-h,y),(806+h,y)],[(806-h,y+3),(806+h,y+3)],.0315,'E L Rot',10,3,.0015,0,0)
    line([(856,792),(858,755),(866,725),(880,698),(904,664)],.023,.0006,'E L Hellrot',24)
    # fine fields towards the flank, and the small mark
    for q in ([(697,670),(735,664),(772,661),(764,672),(742,682),(720,690),(704,692),(690,703),(676,715),(668,726),(662,718),(676,694)],[(672,732),(690,735),(703,745),(712,768),(716,784),(704,786),(684,768),(664,748),(655,738)]):field(q,.0165,3.6,1.1,'E L Hellrot');line(q,.0165,.00035,'E L Hellrot',50,True,4)
    slab([(700,710),(738,707),(729,717),(692,718)],.018,.003,'E L Hellrot')
    # reflector: a row of small blocks over upright ribs
    blocks=[];n=62
    for i in range(n):
        x=745+i*(1190-745)/n;y=799+np.interp(x,[745,900,1050,1190],[-2,0,2,4]);w=2.3+1.5*((i*7)%3)/2;blocks.append([(x,y),(x+w,y),(x+w,y+9.5),(x,y+9.5)])
    P=np.array(blocks).reshape(-1,2);v=H.put(P,np.tile([.0200,.0215,.0215,.0200],n));emit(v,facing(v,[tuple(range(4*i,4*i+4)) for i in range(n)]),'E L Spiegelrot',False)
    lo=even([(742,829),(775,846),(815,857),(860,864),(920,865),(1000,858),(1090,838),(1180,820),(1250,806)],150);hi=even([(742,812),(900,813),(1050,814),(1150,812),(1250,801)],150);z=.021+.0016*(np.arange(150)%2);R=np.stack([H.put(hi+(lo-hi)*t,z) for t in (0,.5,1)],1);net(R,'E L Spiegelrot',smooth=False)
    band([(742,792),(900,793),(1050,794),(1240,793)],[(742,796),(900,797),(1050,798),(1240,797)],.018,'E L Dunkelrot',30,3,.001,.010);line(lo+(0,3),.016,.0008,'E L Hellrot',60,False,5,False)
    # lid part: stacked black blades left and right of the star, a red one, a small cut reflector
    NODE[0]='Heckklappe'
    for i in range(15):
        y=657+i*6.2;half=ko.signed(np.array(L_OUT,float),np.array([[x,y+1] for x in range(1230,1640,2)]));xs=np.arange(1230,1640,2);ins=xs[half<4];l,r=(ins[0]-3,ins[-1]+3) if len(ins) else (1420,1420);left=1212+(y-640)*.47+14;rt=1535+max(0,y-657)*.62
        if y>748:l=min(l,1322)
        if l-left>6:slab([(left,y),(l,y),(l,y+2.6),(left,y+2.6)],(.030,.024,.024,.030),.010,'E Schwarzglanz');line([(l-22,y),(l,y)],.0238,.00045,'E L Hellrot',5,False,4,False)
        if rt-r>6 and y<735:slab([(r,y),(rt,y),(rt,y+2.6),(r,y+2.6)],(.024,.030,.030,.024),.010,'E Schwarzglanz');line([(r,y),(r+22,y)],.0238,.00045,'E L Hellrot',5,False,4,False)
    for i in range(3):0 and line([(1320-i*14,640+i*4),(1428,639.5+i*4),(1530-i*12,640.5+i*4)],.020,.0006,'E L Hellrot',12,False,4)
    slab([(1534,661),(1590,661),(1622,686),(1648,714),(1646,736),(1612,740),(1604,728),(1584,700),(1560,678)],.026,.012,'E L Dunkelrot');line([(1534,661),(1560,678),(1584,700),(1604,728)],.0235,.0008,'E L Hellrot',16)
    rng=np.random.default_rng(4)
    for i in range(9):
        for j in range(5):
            x=1680+i*6.4+j*.8;y=668+j*5.6
            if y<694-27*np.sin(pi*(i+.7)/9.5):continue
            g=H.put([(x,y),(x+5.8,y),(x+5.8,y+5),(x,y+5)],.026+rng.uniform(-.002,.002,4));emit(g,facing(g,[(0,1,2,3)]),'E L Spiegelrot',False)
    band([(1298,786),(1380,791),(1450,792),(1510,786),(1570,771)],[(1300,789),(1380,794),(1450,795),(1510,789),(1570,772)],.016,'Bremslicht',36,3,.0006,.006,0,'E L Rot');line([(1302,800),(1400,806),(1470,805),(1530,796),(1600,774),(1690,742)],.014,.0007,'E L Hellrot',40)
    # third brake light behind the rear window
    import anbau;group('Karosserie');rows=[]
    for u in np.linspace(300,408,15):
        c,n=anbau.at('Q',u,110.5);c=c-Vector((0,-.004,.010));rows.append([c,c-Vector((0,.004,.011))])
    grid('Dritte Bremsleuchte',rows,'Bremslicht',True,False,flip=False)
def mats():
    material('E L Gehaeuse','0b0c0e',.25,.34);material('E L Spiegel','b4bac0',1.,.16);material('E L Raster','8f979f',.7,.30);material('E L Blende','24272b',.6,.32);material('E L Rand','ff2414',0,.3,glow=1.3);material('E L Rot','2a0406',.45,.32);material('E L Hellrot','c41a22',.35,.35,glow=.10);material('E L Dunkelrot','1e0305',.5,.22);material('E L Spiegelrot','a8323e',.85,.24)
def build():front();rear()
