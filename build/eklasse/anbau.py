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
    group('SchuerzeV');inn=ko.Line('E',ko.GRILLE_IN);pts=[];row=0;v=282.5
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
    c,n=at('F',329,322.5);c.x=0;n.x=0;n.normalize();c=c-Vector((0,.006,0));ring(c,n,.0880,.0066,'E Chrom',64,10);star(c,n,.0880,'E Stern',.20,.19);disc(c-n*.004,n,.084,'E Schwarzglanz',48)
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
def sq(t,e):return abs(t)**e*(1 if t>0 else -1)
def headlamps():
    """Two lit lenses in round housings and a small unlit one between them, all behind the clear cover."""
    for sx in (-1,1):
        group('LichtV'+('L' if sx<0 else 'R'));inn=Vector((-sx*.20,-1,-.05)).normalized()
        def on(u,v,deep):
            p,_=at('F',u,v);return Vector((abs(p.x)*sx,p.y,p.z))+inn*deep
        for u,v,w,h,deep,lit in ((560.6,272.6,.0285,.0255,.050,True),(516.5,287.6,.0250,.0205,.046,True),(537.5,281.5,.0105,.0105,.046,False)):
            c=on(u,v,deep);n=Vector((sx*.10,1,0)).normalized();r=Vector((0,0,1)).cross(n).normalized();t=n.cross(r);N=36
            loop=lambda k,z,e=.52:[c+r*(w*k*sq(cos(a),e))+t*(h*k*sq(sin(a),e))+n*z for a in [2*pi*j/N for j in range(N)]]
            grid('Gehaeuse',[loop(1.36,-.050),loop(1.36,.002),loop(1.31,.006),loop(1.24,.003),loop(1.20,-.006)],'E Schwarzglanz',True,True)
            grid('Linsenring',[loop(1.20,-.006),loop(1.16,.001),loop(1.10,.001),loop(1.05,-.006)],'E Chrom',True,True)
            dome=[loop(1.05,-.006),loop(.96,.000),loop(.80,.005),loop(.5,.009),loop(.2,.0105),loop(.01,.0108)]
            if lit:grid('Linsenrand',dome[:2],'E Linse',True,True);grid('Linse',dome[1:],'LED',True,True)
            else:grid('Linse',dome,'E Schwarzglanz',True,True)
        # fine ribs above the two light bows and at the inner wall
        for (u0,v0),(u1,v1),m in (((506,302.5),(541,293.8),12),((551,284.2),(579,282.2),9)):
            for i in range(m):
                f=(i+.5)/m;u=u0+(u1-u0)*f;v=v0+(v1-v0)*f;rod(on(u,v-3.2,.040),on(u+.5,v+1.2,.034),(.0009,.004),'E Stern')
        for i in range(6):
            u=499.5+i*1.7;rod(on(u,283.5+i*.1,.040),on(u+2.6,298+i*.9,.040),(.0008,.005),'E Stern')
def plates():
    """Number plates of an invented district, 52 by 11 centimetres."""
    def plate(view,u0,u1,v,w,h,out,gr):
        group(gr);p=[at(view,u,v)[0] for u in (u0,(u0+u1)/2,u1)];n=at(view,(u0+u1)/2,v)[1];n.x=0;n.z*=.6;n.normalize();c=Vector((0,(max if n.y>0 else min)(q.y for q in p),p[1].z))+n*out;deep=.010 if n.y>0 else .034
        r,t,n=frame(n);at_=lambda x,z,o:c+r*x+t*z+n*o;quad=lambda x0,x1,z:[at_(x0,-z,0),at_(x1,-z,0),at_(x1,z,0),at_(x0,z,0)]
        solid('Halter',[q-n*.008 for q in quad(-w/2-.008,w/2+.008,h/2+.008)],n*.010,'E Kunststoff',.003,2) if deep<.02 else solid('Halter',[q-n*deep for q in quad(-w/2-.004,w/2+.004,h/2+.004)],n*(deep+.002),'E Kunststoff',.002,2);solid('Rand',quad(-w/2,w/2,h/2),n*.0036,'E Schrift',.002,2)
        solid('Kennzeichen',quad(-w/2+.003,w/2-.003,h/2-.003),n*.0042,'E Kennzeichen',.0008,1);solid('Band',quad(-w/2+.003,-w/2+.043,h/2-.003),n*.0045,'E Europa',.0006,1)
        ax=(r,t,n);caption('D',at_(-w/2+.023,-.030,.0048),.034,'E Kennzeichen',ax,1.,2)
        for j in range(12):
            a=2*pi*j/12;disc(at_(-w/2+.023+.0125*sin(a),.018+.0125*cos(a),.0049),n,.0019,'E Sterne',6)
        caption('RK  E 450',at_(.022,-.001,.0045),.108,'E Schrift',ax,1.12,3)
    plate('F',246,411,393,.52,.11,.001,'SchuerzeV');plate('R',272,436,277,.52,.11,.000,'Heckklappe')
    # lights above the number plate, and the sensors in the rear bumper
    for u in (311,397):c,n=at('R',u,246.5);beam(c+Vector((-.024,.004,0)),c+Vector((.024,.004,0)),.0032,'E Kennzeichen',8)
    group('SchuerzeH')
    for u in (148,275,433,560):c,n=at('R',u,361.5);ring(c+n*.0002,n,.0100,.0009,'E Dunkel',28,6);disc(c+n*.0008,n,.0092,'Lack',28)
def emblems():
    group('Haube');c,n=at('F',328.5,236.5);c.x=0;n.x=0;n.normalize();up=(0,0,1);disc(c+n*.0008,n,.0235,'E Schwarzglanz',40,up);ring(c+n*.001,n,.0235,.0019,'E Chrom',40,6,up);star(c+n*.001,n,.0225,'E Chrom',.12,.16,up)
    group('Heckklappe');c,n=at('R',354,216.5);c.x=0;n.x=0;n.normalize();ring(c+n*.002,n,.0365,.0029,'E Chrom',48,8);star(c+n*.002,n,.0365,'E Chrom',.15,.155)
    for t,u,w in (('E 450',206,1.35),('4MATIC',503,1.12)):
        c,n=at('R',u,221.5);r,v,n=frame(n);caption(t,c+n*.0012,.036 if t[0]=='E' else .030,'E Chrom',(r,v,n),w,2)
def mirror(sx,housing,glass,lower='E Schwarzglanz'):
    """Door mirror. sx -1 left. Names of groups for the shell and the glass."""
    group(housing);rows=[];n=28;y0,z0=.475+S,1.034
    for s in np.linspace(0,1,17):
        k=max(.02,(1-s**3.0))**.5*(.90+.10*min(1,s/.2));x=.852+.180*s;row=[];hi=.090*max(.0,1-s**1.9)**.62+.004;lo=.050*max(0,1-s**3.2)**.5+.003
        for j in range(n):
            a=2*pi*j/n;c,t=cos(a),sin(a);f=lambda q,e:abs(q)**e*(1 if q>0 else -1);y=.092*k*f(c,.9) if c>0 else .066*min(1,k*1.25)*f(c,.45)
            row.append((sx*x,y0+y-.012*s*s,z0-.008*s+(hi if t>0 else lo)*f(t,.85)))
        rows.append(row)
    upper=[j for j in range(n) if 0<=j<=n//2];
    def part(a,b,m):grid('Spiegelschale',[[r[j%n] for j in range(a,b+1)] for r in rows],m,True,False,flip=sx>0)
    part(-2,n//2+2,'Lack');part(n//2+2,n-2,lower)
    for row,fl_ in ((rows[0],sx>0),(rows[-1],sx<0)):geo('Kappe',row,[tuple(range(n))],'E Kunststoff',True,fl_)
    # turn signal strip around the front edge
    strip_=[[Vector(r[j%n])+Vector((0,.0012,0)) for j in (-3,-2)] for r in rows[3:-2]];grid('Blinkleiste',strip_,'Optik',True,False,flip=sx>0)
    # the arm grows out of the ledge below the window and carries the housing
    arm=[]
    for t in np.linspace(0,1,13):
        x=.752+.150*t;e=fl.step(0,.75,t);wide=.098-.050*e;high=.027-.011*sin(pi*min(1,t*1.1))-.002*t;c=(.590-.095*e,.951+.041*t**1.3)
        arm.append([(sx*x,c[0]+S+wide*cos(a)+.018*(1-e)*sin(a),c[1]+high*sin(a)*(1+.25*cos(a))) for a in np.linspace(0,2*pi,24,endpoint=False)])
    grid('Spiegelarm',arm,lower,True,True,flip=sx>0)
    group(glass);g=[]
    for r in rows[1:-1]:
        x=r[0][0];zs=[p[2] for p in r];a,b=min(zs),max(zs);m=(a+b)/2;h=(b-a)/2*.90;g.append([(x,y0-.0675-.012*((abs(x)-.862)/.172)**2,m-h+2*h*q/6) for q in range(7)])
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
            group(g+('L' if sx<0 else 'R'));arc=[(y+S+.391*cos(a),.345+.382*sin(a)) for a in np.linspace(-.12,pi+.12,29)];arc=[(y+S+.391,.212)]+arc+[(y+S-.391,.212)];inner=.50 if y>0 else .56
            out=[outer(a-S,b)-.004 for a,b in arc]
            grid('Radlauf',[[(sx*(o-.012),a,b) for (a,b),o in zip(arc,out)],[(sx*.75,a,b+.012) for a,b in arc],[(sx*inner,a,b+.01) for a,b in arc]],'E Radhaus',True,False,flip=sx<0)
            geo('Radlaufwand',[(sx*inner,a,b+.01) for a,b in arc],[tuple(range(len(arc)))],'E Radhaus',False,sx<0)
def wipers(name='Wischer'):
    """Parked wipers: both blades lie flat along the lower edge of the glass, the arms stay in the cowl."""
    group(name)
    def on(x,y,up):
        p=np.array([[x,y,1.05]]);p,n=fl.settle(fl.body,p,6);return Vector(p[0])+Vector((0,S,0))+Vector(n[0])*up
    low=lambda x:.780-.045*x*x-.011
    for a,b,piv in ((-.655,-.045,-.11),(.015,.560,.49)):
        pipe([on(x,low(x),.0055) for x in np.linspace(a,b,16)],.0042,'E Dunkel',6)
        m=(a+b)/2;o=on(piv,.806,-.010);beam(o-Vector((0,0,.006)),o+Vector((0,0,.006)),.011,'E Dunkel',14)
        pipe([o]+[on(piv+(m-piv)*t,.806+(low(m)+.006-.806)*t,-.004+.012*t) for t in (.3,.65,1.)],.0045,'E Dunkel',6)
def tank_flap():
    group('FlankeHR');o=[]
    for i in range(40):
        a=2*pi*i/40;q=lambda c:abs(c)**.35*(1 if c>0 else -1);p=np.array([[-.93,-1.80+.088*q(cos(a)),.865+.066*q(sin(a))]]);p,n=fl.settle(fl.body,p,8);o.append(Vector((-p[0][0],p[0][1]+S,p[0][2]))+Vector((-n[0][0],n[0][1],n[0][2]))*.0009)
    pipe(o,.0011,'E Dunkel',4,True)
def tail_lights():
    """Star shaped light bodies behind the red glass, brake light bands, third brake light."""
    for sx in (-1,1):
        suffix='L' if sx<0 else 'R'
        def spot(u,v,deep):
            c,n=at('R',u,v);c=c-n*deep;return Vector((c.x*-sx,c.y,c.z)),Vector((n.x*-sx,n.y,n.z))
        def shell(pts,deep):
            """Picture points laid on the lamp glass and moved into the housing."""
            P=ko.hit('R',pts,fl.body);N=fl.grad(fl.body,P);N/=np.linalg.norm(N,axis=1,keepdims=True);N=N*.45+np.array([0,-.55,0]);P=P-N*np.reshape(deep,(-1,1));return [(p[0]*-sx,p[1]+S,p[2]) for p in P]
        o=np.array(ko.LIGHT);form=np.concatenate([[p+(q-p)*t for t in (0,.5)] for a_,p_,q_ in zip(np.roll(o,1,0),o,np.roll(o,-1,0)) for p,q in ((p_+(a_-p_)*.16,p_+(q_-p_)*.16),)]);n=len(form)
        for u,v,node,wide in ((147,249.5,'LichtH'+suffix,1.),(207,249.5,'Heckklappe',1.)):
            group(node);c=np.array([u,v]);rows=[shell(c+form*[wide*k,k],np.full(n,d)) for k,d in ((1.05,.040),(1.05,.021),(1.,.018),(.74,.0135),(.40,.0125))]
            grid('Lichtwand',[r+r[:1] for r in rows[:3]],'E Reflektor',True,False,flip=sx<0)
            grid('Lichtrand',[r+r[:1] for r in rows[2:4]],'Bremslicht',True,False,flip=sx<0)
            m=shell(c[None],[.012]);v_=rows[3]+rows[4]+m;f=[(k,(k+1)%n,n+(k+1)%n,n+k) for k in range(n)]+[(n+k,n+(k+1)%n,2*n) for k in range(n)];geo('Lichtkern',v_,[q[::-1] for q in f] if sx<0 else f,'Ruecklicht')
            # soft light on the housing around the body
            a=[[(u+x,v+y) for y in np.linspace(-17,20,7)] for x in np.linspace(-33,33,11)];P=shell([q for r in a for q in r],np.full(77,.031));f=[(k*7+j,k*7+j+1,k*7+j+8,k*7+j+7) for k in range(10) for j in range(6)]
            geo('Lichthof',P,[q[::-1] for q in f] if sx>0 else f,'Lichthof',True,uv=[(k/10,j/6) for k in range(11) for j in range(7)])
        for node,pts in (('LichtH'+suffix,[(116,263),(122,269.5),(135,271),(150,267.5),(161,264.5)]),('Heckklappe',[(181,262),(200,262.8),(218,261),(236,256),(256,250)])):
            group(node);rows=[]
            for k,(u,v) in enumerate(pts):
                c,n=spot(u,v,.010);h=.0065*(1-.55*abs(k/2-1));rows.append([c+Vector((0,0,h)),c+n*.003,c-Vector((0,0,h))])
            grid('Bremsband',rows,'Bremslicht',True,False,flip=sx<0)
    group('Karosserie');rows=[]
    for u in np.linspace(300,408,15):
        c,n=at('Q',u,110.5);c=c-Vector((0,-.004,.010));rows.append([c,c-Vector((0,.004,.011))])
    grid('Dritte Bremsleuchte',rows,'Bremslicht',True,False,flip=False)
def build():
    import licht
    licht.build();grille();plates();emblems();mirror(-1,'SpiegelL','SpiegelL');mirror(1,'SpiegelR','SpiegelR');wheel_houses();sill();wipers();tank_flap()
