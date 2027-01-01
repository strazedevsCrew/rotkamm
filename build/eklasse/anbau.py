"""Everything that is bolted on: grille stars, emblems, mirrors, wipers, wheel houses."""
from meshlib import *
import numpy as np,kontur as ko,flaeche as fl
from haut import I
S=.17
def at(view,u,v):
    """Point and normal on the skin behind a photo pixel, in car coordinates."""
    p=ko.hit(view,[(u,v)],fl.body);n=fl.grad(fl.body,p)[0];return Vector(p[0])+Vector((0,S,0)),Vector(n).normalized()
def frame(n,up=(0,0,1)):
    n=Vector(n).normalized();r=Vector(up).cross(n).normalized();return r,n.cross(r),n
def star(c,n,R,m,h=.18,slim=.17,up=(0,0,1)):
    """Three pointed star with ridges."""
    r,u,n=frame(n,up);P=lambda a,q,z=0:Vector(c)+(r*sin(a)+u*cos(a))*q+n*z;v=[P(0,0,h*R)];f=[]
    for k in range(3):
        a=2*pi*k/3;v+=[P(a,R),P(a+pi/3,R*slim)]
    for k in range(3):
        t=1+2*k;f+=[(0,t+1,t),(0,t,1+(2*k-1)%6)]
    return geo('Stern',v,f,m,align=False)
def ring(c,n,R,w,m,seg=48,sec=8,up=(0,0,1)):
    r,u,n=frame(n,up);rows=[[Vector(c)+(r*cos(a)+u*sin(a))*(R+w*cos(b))+n*w*sin(b) for b in [2*pi*j/sec for j in range(sec)]] for a in [2*pi*i/seg for i in range(seg+1)]]
    return grid('Ring',rows,m,True,True)
def disc(c,n,R,m,seg=40,up=(0,0,1)):
    r,u,n=frame(n,up);return geo('Scheibe',[Vector(c)+(r*cos(a)+u*sin(a))*R for a in [2*pi*i/seg for i in range(seg)]],[tuple(range(seg))],m)
def grille():
    group('SchuerzeV');inn=ko.Line('F',ko.GRILLE_IN);pts=[];row=0;v=282.5
    while v<370:
        for k in range(-16,17):pts.append((328.5+k*10.7+(5.35 if row%2 else 0),v))
        row+=1;v+=6.2
    P=ko.hit('F',pts,fl.body);ok=~np.isnan(P[:,0]);g=np.full(len(P),9.);g[ok]=inn(np.stack((-np.abs(P[ok][:,0]),P[ok][:,1],P[ok][:,2]),1));vs=[];fs=[]
    for (u,v),p,d in zip(pts,P,g):
        if d>-.008 or (u-329)**2+(v-322.5)**2<30.5**2 or abs(v-321.5)<3.2 and abs(u-328.5)>27 or (u-329)**2+(v-284)**2<8**2:continue
        n=Vector(fl.grad(fl.body,p[None])[0]).normalized();c=Vector(p)+Vector((0,S-.0235,0));r,w,n=frame(n);o=len(vs);R=.0075
        q=lambda a,l,z=0:c+(r*sin(a)+w*cos(a))*l+n*z
        vs.append(q(0,0,.0026))
        for k in range(3):vs+=[q(2*pi*k/3,R),q(2*pi*k/3+pi/3,R*.26)]
        for k in range(3):fs+=[(o,o+2+2*k,o+1+2*k),(o,o+1+2*k,o+1+(2*k-1)%6)]
    geo('Sterngitter',vs,fs,'E Stern')
    c,n=at('F',329,322.5);c.x=0;n.x=0;n.normalize();c=c-Vector((0,.006,0));ring(c,n,.0735,.0058,'E Chrom',64,10);star(c,n,.0735,'E Stern',.20,.19);disc(c-n*.004,n,.070,'E Schwarzglanz',48)
    for sx in (-1,1):
        rows=[]
        for t in np.linspace(0,1,15):
            p,n=at('F',328.5+(28.5+t*112.5),322.8-t*5.2);p.x*=-sx if sx>0 else 1;p=p-Vector((0,.014,0));h=.0062*(1-.45*t);rows.append([p+Vector((0,.006*cos(a),h*sin(a))) for a in [2*pi*j/10 for j in range(10)]])
        grid('Spange',rows,'E Chrom',True,True,flip=sx<0)
    c,n=at('F',329,284);c.x=0;beam(c-Vector((0,.02,0)),c+Vector((0,.001,0)),.014,'E Schwarzglanz',20);ring(c+Vector((0,.001,0)),(0,1,0),.0125,.0018,'E Kunststoff',24,6);beam(c,c+Vector((0,.0025,0)),.007,'Optik',16)
    # lamellas of the lower intake
    for v in (409,418):
        rows=[]
        for u in np.linspace(195,462,19):
            p,_=at('F',u,v);p.y-=.035;rows.append([p+Vector((0,.012*cos(a),.0035*sin(a))) for a in [2*pi*j/8 for j in range(8)]])
        grid('Lamelle',rows,'E Kunststoff',True,True)
    for u in (238,283,328.5,374,419):
        a,_=at('F',u,400);b,_=at('F',u,427);a.y-=.045;b.y-=.045;rod(a,b,(.004,.03),'E Kunststoff')
    # the small pattern of the corner openings
    import teile;vent=ko.Line('F',ko.VENT);pts=[(x+(3 if j%2 else 0),y) for j,y in enumerate(np.arange(352,410,5.2)) for x in np.arange(530,596,6.)]
    P=ko.hit('F',pts,fl.body);H=teile.DEPTH(pts);vs=[];fs=[]
    for p,h in zip(P,H):
        if np.isnan(p[0]) or vent(p[None])[0]>-.007:continue
        for sx in (1,-1):
            c=Vector(((p[0]+h*.12)*sx,p[1]-h+.0032+S,p[2]));n=Vector((-.55*sx,1,0)).normalized();r,w,n=frame(n);o=len(vs);q=lambda t,l,z=0:c+(r*sin(t)+w*cos(t))*l+n*z
            vs.append(q(0,0,.0022))
            for k in range(3):vs+=[q(2*pi*k/3,.0052),q(2*pi*k/3+pi/3,.0015)]
            for k in range(3):fs+=[(o,o+2+2*k,o+1+2*k),(o,o+1+2*k,o+1+(2*k-1)%6)]
    geo('Eckgitter',vs,fs,'E Kunststoff')
def louvres():
    for sx in (-1,1):
        group('LichtV'+('L' if sx<0 else 'R'))
        for k,u in enumerate([554.6,558.3,562,565.7,569.4,528,531.6,535.2,538.8,542.4,546,510.5,513.5,516.5,519.5]):
            v0,v1=(265.5,287-.2*abs(u-562)) if u>550 else (270.5,np.interp(u,[524,533,541,549],[299,296,289,287])) if u>522 else (282,np.interp(u,[510,520],[309,306]))
            P=ko.hit('F',[(u,v0+.8),(u,v1-.8)],fl.body);q=[]
            for p in P:n=fl.grad(fl.body,p[None])[0];p=p+np.array([.20,-1,-.05])/1.021*(.020 if u>522 else .030);q.append(Vector((abs(p[0])*sx,p[1]+S,p[2])))
            rod(q[0],q[1],(.0006,.0015),'E Stern' if u>522 else 'E Gitter')
def emblems():
    group('Haube');c,n=at('F',328.5,236.5);c.x=0;n.x=0;n.normalize();up=(0,0,1);disc(c+n*.0008,n,.0235,'E Schwarzglanz',40,up);ring(c+n*.001,n,.0235,.0019,'E Chrom',40,6,up);star(c+n*.001,n,.0225,'E Chrom',.12,.16,up)
    group('Heckklappe');c,n=at('R',354,216.5);c.x=0;n.x=0;n.normalize();ring(c+n*.002,n,.0365,.0029,'E Chrom',48,8);star(c+n*.002,n,.0365,'E Chrom',.15,.155)
    for t,u,w in (('E 450',206,1.35),('4MATIC',503,1.12)):
        c,n=at('R',u,221.5);r,v,n=frame(n);caption(t,c+n*.0012,.036 if t[0]=='E' else .030,'E Chrom',(r,v,n),w,2)
def mirror(sx,housing,glass,lower='E Schwarzglanz'):
    """Door mirror. sx -1 left. Names of groups for the shell and the glass."""
    group(housing);rows=[];n=28;y0,z0=.475+S,1.034
    for s in np.linspace(0,1,17):
        k=max(.02,(1-s**3.0))**.5*(.90+.10*min(1,s/.2));x=.852+.180*s;row=[];hi=.080*max(.0,1-s**1.9)**.62+.004;lo=.044*max(0,1-s**3.2)**.5+.003
        for j in range(n):
            a=2*pi*j/n;c,t=cos(a),sin(a);f=lambda q,e:abs(q)**e*(1 if q>0 else -1);y=.082*k*f(c,.9) if c>0 else .062*min(1,k*1.25)*f(c,.45)
            row.append((sx*x,y0+y-.012*s*s,z0-.008*s+(hi if t>0 else lo)*f(t,.85)))
        rows.append(row)
    upper=[j for j in range(n) if 0<=j<=n//2];
    def part(a,b,m):grid('Spiegelschale',[[r[j%n] for j in range(a,b+1)] for r in rows],m,True,False,flip=sx>0)
    part(-2,n//2+2,'Lack');part(n//2+2,n-2,lower)
    for row,fl_ in ((rows[0],sx>0),(rows[-1],sx<0)):geo('Kappe',row,[tuple(range(n))],'E Kunststoff',True,fl_)
    # turn signal strip around the front edge
    strip_=[[Vector(r[j%n])+Vector((0,.0012,0)) for j in (-3,-2)] for r in rows[3:-2]];grid('Blinkleiste',strip_,'Optik',True,False,flip=sx>0)
    rod((sx*.80,.50+S,.975),(sx*.905,.487+S,1.003),(.085,.020),lower,.008);box((sx*.835,.515+S,.962),(.06,.15,.022),lower,.009)
    group(glass);g=[]
    for r in rows[1:-1]:
        x=r[0][0];zs=[p[2] for p in r];a,b=min(zs),max(zs);m=(a+b)/2;h=(b-a)/2*.90;g.append([(x,y0-.0635-.012*((abs(x)-.862)/.172)**2,m-h+2*h*q/6) for q in range(7)])
    g=g if sx>0 else g[::-1];m=len(g)-1;geo('Glas',[p for r in g for p in r],[(i*7+j,(i+1)*7+j,(i+1)*7+j+1,i*7+j+1) for i in range(m) for j in range(6)],'E Spiegel',True,uv=[(i/m,j/6) for i in range(m+1) for j in range(7)])
def outer(y,z):
    """Half width of the finished body at this place."""
    x=np.linspace(.60,1.0,401);v=fl.body(np.stack((x,0*x+y,0*x+max(z,float(fl.BELLY(y))+.03)),1));k=np.flatnonzero(v<0);return float(x[k[-1]]) if len(k) else .78
def sill():
    """Bright moulding on the sill, swept along the outline of the side photograph."""
    u=np.r_[np.linspace(414,440,8),np.linspace(455,880,46),np.linspace(887,909,7)];hi=np.interp(u,[412,420,440,700,880,900,911],[425,421.2,419.5,416.5,413.5,414.6,419]);lo=np.interp(u,[412,420,440,700,880,900,911],[426,428.4,428.6,424.8,421.7,421.0,420])
    Q=[ko.hit('S',np.stack((u,hi+(lo-hi)*t),1),fl.body) for t in np.linspace(0,1,9)]
    for sx in (-1,1):
        group('Schweller'+('L' if sx<0 else 'R'));rows=[]
        for i in range(len(u)):
            row=[]
            for j,t in enumerate(np.linspace(0,1,9)):
                p=Q[j][i];n=Vector(fl.grad(fl.body,p[None])[0]).normalized();p=Vector(p)+n*(.0052*max(0,1-abs(2*t-1)**2.6)**.5-.0008);row.append((abs(p.x)*sx,p.y+S,p.z))
            rows.append(row)
        grid('Zierleiste',rows,'E Chrom',True,False,flip=sx<0)
def wheel_houses():
    for sx in (-1,1):
        for y,g in ((fl.A,'RadhausV'),(-fl.A,'RadhausH')):
            group(g+('L' if sx<0 else 'R'));arc=[(y+S+.404*cos(a),.345+.395*sin(a)) for a in np.linspace(-.12,pi+.12,29)];arc=[(y+S+.404,.212)]+arc+[(y+S-.404,.212)];inner=.50 if y>0 else .56
            out=[outer(a-S,b)-.004 for a,b in arc]
            grid('Radlauf',[[(sx*(o-.012),a,b) for (a,b),o in zip(arc,out)],[(sx*.75,a,b+.012) for a,b in arc],[(sx*inner,a,b+.01) for a,b in arc]],'E Radhaus',True,False,flip=sx<0)
            geo('Radlaufwand',[(sx*inner,a,b+.01) for a,b in arc],[tuple(range(len(arc)))],'E Radhaus',False,sx<0)
def wipers(name='Wischer'):
    group(name)
    for a,b,c in (((-.43,.825),(-.06,.862),(-.58,.782)),((.22,.865),(.53,.795),(.02,.865))):
        def on(x,y,up):
            p=np.array([[x,y,1.10]]);p,n=fl.settle(fl.body,p,6);return Vector(p[0])+Vector((0,S,0))+Vector(n[0])*up
        piv=on(a[0],a[1]+.035,-.004);tip=on(b[0],b[1]-.06,.022);beam(piv,piv+Vector((0,0,.02)),.013,'E Kunststoff',14);rod(piv+Vector((0,0,.016)),tip,(.011,.006),'E Kunststoff',.002)
        ends=[on(c[0]+(b[0]+ (b[0]-c[0])*.35-c[0])*t,np.interp(t,[0,1],[c[1],b[1]])-.055,.010) for t in np.linspace(0,1,12)];pipe(ends,.0055,'E Kunststoff',6);pipe([p-Vector((0,0,.006)) for p in ends],.0028,'E Gummi',5)
def tank_flap():
    group('FlankeHR');o=[]
    for i in range(40):
        a=2*pi*i/40;q=lambda c:abs(c)**.35*(1 if c>0 else -1);p=np.array([[-.93,-1.80+.088*q(cos(a)),.865+.066*q(sin(a))]]);p,n=fl.settle(fl.body,p,8);o.append(Vector((-p[0][0],p[0][1]+S,p[0][2]))+Vector((-n[0][0],n[0][1],n[0][2]))*.0004)
    pipe(o,.0011,'E Dunkel',4,True)
def tail_lights():
    """Star shaped light bodies behind the red glass, brake light bands, third brake light."""
    for sx in (-1,1):
        suffix='L' if sx<0 else 'R'
        def spot(u,v,deep):
            c,n=at('R',u,v);c=c-n*deep;return Vector((c.x*-sx,c.y,c.z)),Vector((n.x*-sx,n.y,n.z))
        for u,v,node,R in ((147,250,'LichtH'+suffix,.041),(206,250.5,'Heckklappe',.041)):
            group(node);c,n=spot(u,v,.016);n=(n+Vector((0,-.6,0))).normalized();star(c,n,R,'Ruecklicht',.10,.36);star(c+n*.0035,n,R*.62,'E Rubingrund',.05,.30)
            ring(c-n*.008,n,R*1.0,.0018,'E Chrom',40,6)
        for node,pts in (('LichtH'+suffix,[(116,263),(122,269.5),(135,271),(150,267.5),(161,264.5)]),('Heckklappe',[(181,262),(200,262.8),(218,261),(236,256),(256,250)])):
            group(node);rows=[]
            for k,(u,v) in enumerate(pts):
                c,n=spot(u,v,.010);h=.0065*(1-.55*abs(k/2-1));rows.append([c+Vector((0,0,h)),c+n*.003,c-Vector((0,0,h))])
            grid('Bremsband',rows,'Bremslicht',True,False,flip=sx<0)
    group('Karosserie');rows=[]
    for u in np.linspace(300,408,15):
        c,n=at('R',u,110.5);c=c-Vector((0,-.004,.010));rows.append([c,c-Vector((0,.004,.011))])
    grid('Dritte Bremsleuchte',rows,'Bremslicht',True,False,flip=False)
def build():tail_lights();grille();louvres();emblems();mirror(-1,'SpiegelL','SpiegelL');mirror(1,'SpiegelR','SpiegelR');wheel_houses();sill();wipers();tank_flap()
