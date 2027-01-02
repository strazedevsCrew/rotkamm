"""Sports steering wheel L5C of the saloon: flat at the bottom, perforated where the hands lie, two slim
spokes on each side and a double blade below.
Published by the maker: 370 mm across, rim 29 mm wide and 42 to 44 mm deep. All other sizes come from a joint
adjustment of three views with these values held fixed (centre of the hub 8.7 mm below the centre of the upper arc).
Local frame: x right, z up, f towards the driver, origin on the axis of the hub, all in metres."""
from meshlib import *
import numpy as np,anbau,flaeche as fl
A,B=.0145,.0215                                            # half width and half depth of the rim
LOW=.0087
ARC=((0,170.),(30,170.5),(60,171.),(88,170.5),(104,168.5),(118,166.5),(131,164.8),(141,161.),(150,154.6),(160,147.8),(170,144.2),(180,143.))
SEAM=(38.7,131.7)
def spline():
    """Periodic cubic through the centre line of the rim, angle from the top in radians, seen from the centre of the arc."""
    a=np.radians([p[0] for p in ARC]);r=np.array([p[1] for p in ARC])/1000;a=np.r_[a,2*pi-a[-2::-1]];r=np.r_[r,r[-2::-1]];n=len(a)-1;h=np.diff(a);M=np.zeros((n,n));d=np.zeros(n)
    for i in range(n):
        j=(i-1)%n;k=(i+1)%n;M[i,j]+=h[j];M[i,i]+=2*(h[j]+h[i]);M[i,k]+=h[i];d[i]=6*((r[i+1]-r[i])/h[i]-(r[i]-r[j] if i else r[0]-r[n-1])/h[j])
    m=np.linalg.solve(M,d);m=np.r_[m,m[0]]
    def f(t):
        t=t%(2*pi);i=min(n-1,int(np.searchsorted(a,t,'right'))-1);u,v=a[i+1]-t,t-a[i];H=h[i];return (m[i]*u**3+m[i+1]*v**3)/(6*H)+(r[i]/H-m[i]*H/6)*u+(r[i+1]/H-m[i+1]*H/6)*v
    return f
def build(W,normal,right,up,caption,stitch,lite):
    """W(x,f,z) gives the place in the car."""
    R=spline();P=lambda a:np.array((R(a)*sin(a),R(a)*cos(a)+LOW));S=20 if lite else 32
    near=lambda a,m,w:exp(-(((a-m+pi)%(2*pi)-pi)/w)**2);ax=(tuple(right),tuple(up),tuple(normal))
    def frame(a):
        t=P(a+.004)-P(a-.004);t/=np.hypot(*t);return P(a),np.array((-t[1],t[0]))   # outward
    def section(a,extra=0.):
        """Slice of the rim. Leather reaches inwards to the ends of the spokes, a rest for the thumb swells above them."""
        c,q=frame(a);s=min(a,2*pi-a);pad=exp(-((s-radians(88.5))/.245)**4);rest=near(s,radians(60),.17);row=[]
        for j in range(S):
            b=2*pi*j/S;u,v=cos(b),sin(b);k=(A+extra)*u-(.0078*pad+.0032*rest)*max(0,-u)**1.3;w=(B+extra)*v*(1-.16*pad*max(0,-u)**2);p=c+q*k;row.append(W(p[0],w,p[1]))
        return row
    def rim(a0,a1,m,n,name):
        rows=[section(a0+(a1-a0)*i/n) for i in range(n+1)];vs=[p for r in rows for p in r+[r[0]]];k=S+1;L=[0]
        for i in range(n):L.append(L[-1]+(Vector(rows[i+1][0])-Vector(rows[i][0])).length)
        girth=sum((Vector(rows[n//2][j])-Vector(rows[n//2][(j+1)%S])).length for j in range(S));turns=round(girth/HOLE[1]*14)/14
        uv=[(L[i]/HOLE[0]/GRAIN,turns*j/S/GRAIN) for i in range(n+1) for j in range(k)]
        return geo(name,vs,[(i*k+j,i*k+j+1,(i+1)*k+j+1,(i+1)*k+j) for i in range(n) for j in range(S)],m,True,False,False,uv if m=='E Lochleder' else None)
    a,b=map(radians,SEAM);f_=1 if not lite else .5
    rim(-a,a,'E Nappa',int(46*f_),'Kranz');rim(a,b,'E Lochleder',int(64*f_),'Kranz');rim(-b,-a,'E Lochleder',int(64*f_),'Kranz');rim(b,2*pi-b,'E Nappa',int(64*f_),'Kranz')
    for s in (a,b,-a,-b):pipe(section(s,-.0002),.0007,'E Dunkel',5,True)
    # cross stitches along the inside of the rim, interrupted at the spokes
    for lo,hi in ((-69,69),(110,166),(194,250)):
        for k in (-.0016,.0016):
            path=[]
            for t in np.linspace(radians(lo),radians(hi),110):
                c,q=frame(t);s=min(t%(2*pi),2*pi-t%(2*pi));p=c-q*(A+.0032*near(s,radians(60),.17)+.0002);path.append(W(p[0],.0045+k,p[1]))
            stitch(path,'E Naht',.00050,.0048)
    # airbag: a dome, its flat middle with the star lies in a shallow bowl
    prof=[(-.042,.0530),(-.030,.0662),(-.021,.0702),(-.0145,.0711),(-.0080,.0700),(-.0015,.0664),(.0035,.0606),(.0066,.0545),(.0078,.0514),(.0070,.0509),(.0079,.0504),(.0100,.0468),(.0114,.0440),(.0117,.0425),(.0108,.0405),(.0099,.0390),(.0097,.0376),(.0097,0.)]
    K=40 if lite else 96;grid('Prallplatte',[[W(r*cos(t),f,r*sin(t)) for t in [2*pi*i/K for i in range(K)]] for f,r in prof],'E Nappa',True,True,flip=True)
    o=W(0,.0106,0);anbau.ring(o,normal,.0356,.0017,'E Chrom',72,10,up);anbau.disc(W(0,.0104,0),normal,.0347,'E Innenkunststoff',56,up);anbau.star(W(0,.0106,0),normal,.0350,'E Chrom',.19,.15,up)
    caption('SRS AIRBAG',W(0,.0092,-.0475),.0030,'E Dunkel',ax,1.2,2)
    # body behind the airbag, carries the spokes
    grid('Nabe',[[W(r*cos(t),f,r*sin(t)) for t in [2*pi*i/32 for i in range(32)]] for f,r in ((-.020,.060),(-.040,.058),(-.062,.046),(-.062,0.))],'E Innenkunststoff',True,True,flip=False)
    def slab(s,pts,top,thick,m,bev,name='Speiche'):
        p=[(s*x,z) for x,z in pts];k=len(p);v=[W(x,top(abs(x),z),z) for x,z in p]+[W(x,top(abs(x),z)-thick,z) for x,z in p]
        return bevel(geo(name,v,[tuple(range(k)),tuple(range(2*k-1,k-1,-1))]+[(j,(j+1)%k,(j+1)%k+k,j+k) for j in range(k)],m,align=True),bev,3)
    face=lambda x,z:-.0035+.0115*(x-.060)/.090                     # the spokes rise towards the rim
    upper=[(.050,.0345),(.128,.0325),(.1362,.0302),(.1430,.0255),(.1485,.0180),(.1512,.0107),(.050,.0100)]
    lower=[(.050,-.0015),(.1290,-.0025),(.1373,-.0041),(.1445,-.0085),(.1490,-.0155),(.1512,-.0236),(.050,-.0245)]
    from kontur import smooth
    for s in (-1,1):
        for shape,z0,z1 in ((upper,.0107,.0325),(lower,-.0236,-.0025)):
            edge=smooth(shape[1:6],6,False).tolist();full=[shape[0]]+edge+[shape[6]];slab(s,full,face,.0085,'E Piano',.0010)
            # end cap in matt silver, wide at the tip and thin along the top
            rows=[];n=len(edge)
            for i,(x,z) in enumerate(edge):
                q=i/(n-1);w=.0016+.0072*fl.step(.10,.95,q);inner=(x-w*(.45+.55*q),z-w*(.75*(1-q)));g=face(x,z);h=face(inner[0],0);rows.append([W(s*(x+.0005),g-.0055,z+.0003*(1-q)),W(s*(x+.0006),g-.0004,z+.0004*(1-q)),W(s*(x-.0006),g+.0007,z-.0003*(1-q)),W(s*(inner[0]+.0005),h+.0008,inner[1]),W(s*inner[0],h-.0002,inner[1])])
            grid('Spange',rows,'E Chrommatt',True,False,flip=s>0)
            pipe([W(s*x,face(x,0)-.0012,z0-.0003) for x in np.linspace(.062,.1505,16)],.00085,'E Chrommatt',6)
        # recess between both spokes
        slab(s,[(.050,.0300),(.1480,.0270),(.1500,-.0200),(.050,-.0210)],lambda x,z:face(x,z)-.0100,.010,'E Innenkunststoff',.002,'Speichengrund')
    # two polished blades below, they end on the leather of the rim
    for s in (-1,1):
        rows=[];N=14
        surf=lambda z:B*sqrt(max(0.,1-min(1.,abs((z+.1343)/A))**2))             # front of the rim near the flat part
        for i in range(N+1):
            t=i/N;row=[]
            for j in range(9):
                u=j/8;x=.0055+(.0225+.0006*t)*u-.0003*t;z=-.056+t*((-.1290+.0095*u**1.25)+.056);low_=-.0080-.0075*u**1.7;f=low_+(.0222-.0062*u**1.7-low_)*fl.step(.02,.98,t);f=max(f,surf(z)+.0012 if z<-.1205 else -1)
                row.append((x,f,z))
            row=[(row[0][0]-.0002,row[0][1]-.0075,row[0][2]),(row[0][0],row[0][1]-.0007,row[0][2])]+[(x,f,z) for x,f,z in row[1:-1]]+[(row[-1][0],row[-1][1]-.0005,row[-1][2]),(row[-1][0]+.0002,row[-1][1]-.0075,row[-1][2])]
            rows.append([W(s*x,f,z) for x,f,z in row])
        e=rows[-1];rows.append([Vector(p)-Vector(normal)*.006 for p in e]);grid('Speichenblatt',rows,'E Chromglanz',True,False,flip=s<0)
    grid('Speichengrund',[[W(x,-.0185+.0300*fl.step(.02,1.,t),-.056-.069*t) for x in (-.027,-.0135,0.,.0135,.027)] for t in np.linspace(0,1,10)],'E Dunkel',True,False,flip=True)
    grid('Speichengrund',[[W(x,f,-.056-.069*t) for x,f in ((-.027,-.0185+.0065*t),(-.022,-.036),(.022,-.036),(.027,-.0185+.0065*t))] for t in np.linspace(0,1,6)],'E Innenkunststoff',True,False,flip=False)
    # keys: groups of the original, mirrored order on the right
    up_=lambda x:face(abs(x),0)+.0003
    def sym(pts,x,z,k=1.,m='E Symbol'):geo('Zeichen',[W(x+a*k,up_(x+a*k),z+b*k) for a,b in pts],[tuple(range(len(pts)))],m,align=False)
    def text(t,x,z,h=.0032,w=1.,m='E Symbol'):caption(t,W(x,up_(x),z),h,m,ax,w,2)
    def line(pts,m='E Symbol',r=.00022):pipe([W(x,up_(x),z) for x,z in pts],r,m,4)
    H=.0021;home=[(-H*.75,-H),(H*.75,-H),(H*.75,0),(H*1.15,0),(0,H*1.1),(-H*1.15,0),(-H*.75,0)]
    arc=lambda x,z,q,a0,a1,n=9:[(x+q*cos(radians(a0+(a1-a0)*i/n)),z+q*sin(radians(a0+(a1-a0)*i/n))) for i in range(n+1)]
    phone=[(-.0024,.0011),(-.0013,.0022),(-.0004,.0009),(-.0009,.0003),(.0003,-.0009),(.0009,-.0004),(.0022,-.0013),(.0011,-.0024),(-.0011,-.0011)]
    star5=[((.0024 if i%2==0 else .0010)*sin(pi*i/5),(.0024 if i%2==0 else .0010)*cos(pi*i/5)) for i in range(10)]
    def field(x0,x1,z0,z1,c=.0022):
        """Fine groove around a key."""
        q=arc(x1-c,z1-c,c,0,90,4)+arc(x0+c,z1-c,c,90,180,4)+arc(x0+c,z0+c,c,180,270,4)+arc(x1-c,z0+c,c,270,360,4);line(q+[q[0]],'E Naht hell',.00026)
    for s in (-1,1):
        line(arc(s*.1188+.0006,.0240,.0013,-90,90,6)[::-1]+[] if s>0 else arc(-.1182,.0240,.0013,-90,90,6));sym([(-.0022,.0013),(-.0004,.0026),(-.0004,0)],s*.1188,.0240);line([(s*.1188-.0006,.0253),(s*.1188+.0006,.0253)]);line([(s*.1188-.0016,.0227),(s*.1188+.0006,.0227)])
        sym(home,s*.0918,.0244);text('OK',s*.1050,.0228,.0030);field(s*.1050-.0078,s*.1050+.0078,.0150,.0312)
        for a in range(4):sym([(.0054*cos(pi/2*a)+.0010*cos(pi/2*a+t),.0054*sin(pi/2*a)+.0010*sin(pi/2*a+t)) for t in (0,2.1,4.2)],s*.1050,.0232)
        field(s*.1018-.0087,s*.1018+.0087,-.0200,-.0044)
        for x0,x1 in ((.0740,.0900),(.1140,.1330)):line([(s*x0,-.0118),(s*x1,-.0118)],'E Naht hell',.00040)
    text('RES/+',-.1205,-.0092,.0031);text('CANCEL',-.1245,-.0172,.0030);text('SET+',-.1000,-.0080,.0025);text('SET-',-.1036,-.0180,.0025);line([(-.1032,-.0148),(-.1004,-.0100)]);text('LIM',-.0805,-.0178,.0026);line(arc(-.0865,-.0166,.0018,-40,220));line([(-.0865,-.0166),(-.0855,-.0154)])
    line([(-.0852,-.0078),(-.0842,-.0062),(-.0812,-.0062),(-.0802,-.0078),(-.0852,-.0078)]);line([(-.0790,-.0060),(-.0770,-.0060)]);line([(-.0790,-.0076),(-.0770,-.0076)])
    line(arc(.0800,-.0070,.0010,0,360));line([(.0782,-.0092),(.0818,-.0092)]);line(arc(.0814,-.0070,.0022,-45,45));sym(star5,.0812,-.0172);text('+',.1040,-.0078,.0032);text('-',.1000,-.0172,.0032);line([(.1004,-.0150),(.1034,-.0100)]);sym(phone,.1235,-.0074);line(arc(.1235,-.0186,.0021,20,160));line([(.1213,-.0180),(.1213,-.0172)]);line([(.1257,-.0180),(.1257,-.0172)])
    # electroplated paddles, their upper edge looks out above the spokes
    for s in (-1,1):
        o=smooth([(.080,.0215),(.098,.0345),(.118,.0385),(.1335,.0355),(.1395,.0240),(.1390,.0040),(.1270,-.0095),(.1000,-.0060),(.0810,.0070)],4,True).tolist();solid('Schaltwippe',[W(s*x,-.0285-.06*(x-.08),z) for x,z in o],Vector(normal)*-.0035,'E Chrommatt',.0010,2)
        caption('+' if s>0 else '-',W(s*.1180,-.0305,.0362),.0045,'E Innenkunststoff',ax,1,2)
GRAIN=4.5                                                  # bau.py repeats the cabin surfaces this often
HOLE=(.0312,.0315)                                         # size of the tile with 12 by 14 holes
