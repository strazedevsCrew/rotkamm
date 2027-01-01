"""The road car interior, laid out from photographs of the real one: dashboard,
free standing screens, sport wheel, doors, console, seats, rear bench, roof lining."""
from meshlib import *
import numpy as np,teile,flaeche as fl,anbau
S=.17
EYE=(0.,-.58,1.165);FOC=1293.;PITCH=math.atan(176/1293)
WHEEL=Vector((-.381,.235,.935));TILT=math.radians(23)
def P(u,v,y):
    """Point on the plane y behind a pixel of the cockpit photograph."""
    c,s=cos(PITCH),sin(PITCH);a=(u-1276)/FOC;b=-(v-566)/FOC;d=(a,c+b*s,-s+b*c);t=(y-EYE[1])/d[1];return Vector((d[0]*t,y,EYE[2]+d[2]*t))
def mats():
    material('E Leder','17181a',0,.52,norm='leder',ns=.55);material('E Leder glatt','141517',0,.44,norm='leder',ns=.25);material('E Mikrofaser','1a1a1c',0,.93,norm='mikrofaser',ns=.7)
    material('E Himmel','1b1c1e',0,.95,norm='himmel',ns=.6);material('E Teppich','0d0d0f',0,1.,norm='mikrofaser',ns=1.);material('E Innenkunststoff','121315',0,.66)
    material('E Piano','060607',0,.06,coat=1.);material('E Silber','b9bdc2',1.,.28);material('E Naht','a80f1b',0,.6);material('E Rotleder','a3101c',0,.48,norm='leder',ns=.4);material('E Gurt','141517',0,.8)
    material('E Symbol','dfe3e8',0,.5,glow=.55);material('E Glut','ff6a14',0,.4,glow=1.6);material('E Anzeige','000000',0,.3);material('E Pedal','c9ccd0',1.,.3);material('E Naht schwarz','060607',0,.7);material('E Naht hell','4a4c50',0,.7);material('E Wippe','5d6166',.85,.45);material('E Warnrot','d4202a',0,.4,glow=.8);material('E Blau','1a63d8',0,.4,glow=.5)
def rbox(c,d,r,m,rot=(0,0,0),name='Rund',seg=6,pw=None):
    """Plate with rounded corners in x/z, thickness along y."""
    w,t,h=d;pts=[];rs=r if isinstance(r,tuple) else (r,)*4
    for k,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        q=rs[k]
        for i in range(seg+1):a=pi/2*k+pi/2*i/seg;pts.append(((sx*(w/2-q)+q*cos(a)),0,(sz*(h/2-q)+q*sin(a))))
    o=solid(name,[(x,t/2,z) for x,_,z in pts],(0,-t,0),m,min(.0022,t*.3),2);o.location=c;o.rotation_euler=rot;return o
def screen(node,c,w,h,rot,inset,mat='E Anzeige',r=.006):
    group(node);M=Matrix.Translation(Vector(c))@Matrix.Rotation(rot,4,'X');v=[M@Vector((a*w/2,-inset,b*h/2)) for a,b in ((-1,-1),(1,-1),(1,1),(-1,1))]
    return geo(node,v,[(0,1,2,3)],mat,uv=[(0,0),(1,0),(1,1),(0,1)])
LITE=False
_caption=caption
def caption(*a,**k):
    if not LITE:return _caption(*a,**k)
def stitch(path,m='E Naht',r=.0009,gap=.0055,lift=0):
    """Single stitches along a line."""
    if LITE:return
    p=[Vector(q) for q in path];L=[0]
    for a,b in zip(p,p[1:]):L.append(L[-1]+(b-a).length)
    at=lambda s:next((p[i]+(p[i+1]-p[i])*((s-L[i])/max(1e-9,L[i+1]-L[i])) for i in range(len(p)-1) if s<=L[i+1]),p[-1]);vs=[];fs=[];s=.001
    while s<L[-1]-.004:
        a,b=at(s),at(s+gap*.68);u,v,w=basis(b-a);o=len(vs)
        for q in (a,b):vs+=[q+u*r,q+v*r,q-u*r,q-v*r]
        for i in range(4):fs.append((o+i,o+(i+1)%4,o+(i+1)%4+4,o+i+4))
        s+=gap
    return geo('Naht',vs,fs,m)
def ip(k,x):return interp(k,x)
ZE=[(0,1.045),(.2,1.043),(.34,1.035),(.5,1.02),(.585,.998),(.64,.955),(.69,.905),(.80,.85)]
ZT=[(0,.986),(.3,.986),(.42,.981),(.54,.958),(.625,.915),(.672,.886),(.80,.84)]
ZB=[(0,.80),(.2,.805),(.34,.836),(.5,.866),(.672,.884),(.80,.838)]
def dash():
    group('Cockpit');xs=[.79*sin(pi/2*t) for t in np.linspace(-1,1,61)];L=[];V=[];G=[];U=[];C1=[];C2=[];ST=[]
    for x in xs:
        a=abs(x);e,t,b=ip(ZE,a),max(ip(ZT,a),ip(ZB,a)+.001),ip(ZB,a);yg=.745-.20*x*x;d=1.045-e
        L.append([(x,yg+.07,1.040-d*.25),(x,yg-.01,1.066-d*.25),(x,.62-.06*x*x,1.076-d*.5),(x,.53,1.070-d*.85),(x,.480,1.060-d*.97),(x,.458,e+.003),(x,.450,e-.008),(x,.456,e-.017),(x,.472,e-.021)])
        k=max(.0015,e-.021-t);V.append([(x,.472,t+k),(x,.515,t+k*.92),(x,.515,t+k*.30),(x,.462,t+k*.20),(x,.450,t+k*.12)]);C1.append((x,.468,t+k*.60));C2.append((x,.449,t+k*.06))
        G.append([(x,.449,t),(x,.441,t-(t-b)*.10),(x,.434,t-(t-b)*.5),(x,.430,b+(t-b)*.06),(x,.434,b)]);k=fl.step(-.12,-.18,x);e1=b-.13+(max(b-.12,.70)-b+.13)*k;e2=min(b-.14,.60)*(1-k)+.69*k;U.append([(x,.434,b),(x,.427,b-.010),(x,.425,b-.05),(x,.445,e1),(x,.52,e2),(x,.62,.45*(1-k)+.68*k),(x,.74,.30*(1-k)+.66*k)])
        ST.append((x,.4575,e+.0052))
    sm=lambda R,m,f=False:grid('Armaturen',R,m,True,False,flip=f)
    sm(L,'E Leder',True);sm(V,'E Innenkunststoff',True);sm(G,'E Piano',True);sm(U,'E Leder glatt',True);pipe(C1,.0012,'E Silber',5);pipe(C2,.0016,'E Silber',6);stitch(ST);stitch([(x,y-.010,z+.006) for x,y,z in ST])
    # lamellas and knobs of the air vents
    for x0 in (-.63,-.57,-.05,.05,.13,-.13,.36,.5,.6):
        a=abs(x0);e,t=ip(ZE,a),ip(ZT,a)
        if x0 in (-.05,.13,.5,.6,-.57):box((x0,.455,t+(e-.021-t)*.55),(.022,.012,.006),'E Silber',.002)
    for x in np.linspace(-.70,.70,71):
        a=abs(x);e,t=ip(ZE,a),max(ip(ZT,a),ip(ZB,a));h=e-.021-t
        if h>.012:box((x,.497,t+h*.55),(.0012,.030,h*.62),'E Innenkunststoff')
    # fixed speaker in the top cover, sun sensor, defroster gap
    grid('Lautsprecher',[[(x,y-.06*x*x,1.0775+(.004 if abs(x)<.055 and .615<y<.655 else 0)) for y in np.linspace(.60,.67,6)] for x in np.linspace(-.07,.07,13)],'E Innenkunststoff',True,False,flip=False)
    for s in (-1,1):box((s*.30,.70-.02,1.0665),(.34,.008,.004),'E Dunkel',.001,(0,0,-s*.12))
def displays():
    group('Cockpit');c=Vector((-.350,.425,1.026));r=math.radians(-11)
    rbox(c,(.342,.016,.130),(.018,.018,.014,.014),'E Piano',(r,0,0));box(c+Vector((0,.035,-.035)),(.16,.06,.05),'E Innenkunststoff',.01);rbox(c+Vector((0,.011,0)),(.338,.008,.126),.016,'E Innenkunststoff',(r,0,0))
    screen('Bildschirm',c,.300,.112,r,.0095);group('Cockpit')
    c=Vector((.008,.418,.902));r=math.radians(-9);rbox(c,(.368,.015,.212),(.016,.016,.052,.052),'E Piano',(r,0,0));pipe_outline(c,.3695,.2135,(.016,.016,.052,.052),r,.0011,'E Silber')
    screen('Mittelschirm',c+Vector((0,0,.008)),.322,.178,r,.0088)
def pipe_outline(c,w,h,rs,rot,r,m):
    pts=[];M=Matrix.Translation(c)@Matrix.Rotation(rot,4,'X')
    for k,(sx,sz) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
        q=rs[k]
        for i in range(7):a=pi/2*k+pi/2*i/6;pts.append(M@Vector((sx*(w/2-q)+q*cos(a),0,sz*(h/2-q)+q*sin(a))))
    return pipe(pts,r,m,6,True)
def column():
    group('Cockpit');ax=Vector((0,cos(TILT),-sin(TILT)));w=WHEEL
    rows=[]
    for d,a,b in ((.045,.040,.036),(.06,.052,.044),(.14,.060,.052),(.24,.062,.056)):
        o=w+ax*d-Vector((0,0,.012));rows.append([o+Vector((a*cos(t),0,0))+Vector((0,sin(TILT),cos(TILT)))*b*sin(t) for t in [2*pi*i/24 for i in range(24)]])
    grid('Lenksaeule',rows,'E Innenkunststoff',True,True)
    for s,m in ((-1,'E Innenkunststoff'),(1,'E Innenkunststoff')):
        a=w+ax*.085+Vector((s*.05,0,.02));b=a+Vector((s*.105,-.012,.022));beam(a,b,.0085,m,12,.0065);beam(b,b+(b-a).normalized()*.018,.0085,'E Silber',12)
    # light switch and start button on the dash
    c=P(1002,700,.437);beam(c,c-Vector((0,.014,0)),.019,'E Silber',28);beam(c,c-Vector((0,.0165,0)),.0155,'E Piano',28);anbau.ring(c-Vector((0,.0155,0)),(0,-1,0),.0125,.0006,'E Symbol',28,4);caption('START',c-Vector((0,.017,-.002)),.0052,'E Symbol',((1,0,0),(0,0,1),(0,-1,0)),1,2);caption('STOP',c-Vector((0,.017,.005)),.0052,'E Symbol',((1,0,0),(0,0,1),(0,-1,0)),1,2)
    box((-.640,.447,.935),(.105,.012,.028),'E Piano',.005,(0,0,.10))
    for i in range(5):box((-.680+i*.02,.4395-.002*i,.936),(.007,.002,.006),'E Symbol',.001)
def console():
    group('Cockpit');prof=[(.43,.800,.118),(.38,.786,.125),(.28,.752,.136),(.16,.715,.144),(.05,.694,.148),(.03,.692,.148)];rows=[[(x*w,y,z-.004*x**4) for x in np.linspace(-1,1,13)] for y,z,w in prof];grid('Konsolenplatte',rows,'E Piano',True,False,flip=False)
    side=prof+[(-.02,.690,.149),(-.06,.688,.150),(-.52,.66,.150),(-.56,.60,.145)]
    for s in (-1,1):
        R=[[(s*w*1.0,y,z-.004),(s*(w+.008),y,z-.006),(s*(w+.014),y,z-.02),(s*(w+.012),y,z-.12),(s*(w+.005),y,.29)] for y,z,w in side];grid('Konsolenwange',R,'E Leder glatt',True,False,flip=s>0)
        pipe([(s*(w+.002),y,z-.0025) for y,z,w in prof],.0022,'E Silber',6)
    y,z,w=prof[-1];pipe([(x*(w+.002),y-.016*(1-abs(x)**6),z-.002) for x in np.linspace(-1,1,25)],.0026,'E Silber',6)
    grid('Blende',[[(x*.148,y,z) for x in np.linspace(-1,1,5)] for y,z in ((.032,.688),(.0,.689),(-.055,.690))],'E Leder glatt',True)
    box((0,-.012,.6915),(.062,.020,.006),'E Silber',.003);[box((-.026+i*.0026,-.012,.6950),(.0009,.015,.001),'E Innenkunststoff') for i in range(21)]
    # lid handle, button bar, lettering
    rows=[[(x*(.034-.006*t),.105-.022*t,.7075+.0095*sin(pi*min(1,t*1.1))*(1-abs(x)**4*.6)) for x in np.linspace(-1,1,13)] for t in np.linspace(0,1,7)];grid('Griffbuegel',rows,'E Silber',True)
    pipe([(s*.102,y,z) for s,y,z in [(-1,.25,.7445),(-1,.10,.7055),(-.92,.082,.701),(0,.078,.700),(.92,.082,.701),(1,.10,.7055),(1,.25,.7445)]],.0006,'E Dunkel',4)
    box((0,.368,.7838),(.215,.022,.006),'E Piano',.003,(math.radians(17),0,0));n=Vector((0,-sin(math.radians(17)),cos(math.radians(17))));ax=((1,0,0),(0,cos(math.radians(17)),sin(math.radians(17))),tuple(n))
    c=Vector((0,.368,.7838))+n*.0034
    for x,t in ((-.085,'AMG'),(-.045,'S+'),(-.018,'P'),(.045,'I'),(.066,'-'),(.088,'+')):caption(t,c+Vector((x,0,0)),.0085,'E Symbol',ax,1,2)
    tri=[c+Vector((.011*cos(a),0,0))+Vector(ax[1])*.0065*sin(a) for a in (pi/2,pi/2+2*pi/3,pi/2+4*pi/3)];pipe([Vector(q)*1 for q in tri],.0008,'E Warnrot',5,True)
    c=Vector((0,.292,.7575));n=Vector((0,-.33,.94)).normalized();r_=(1,0,0);u_=tuple(n.cross(Vector(r_)));caption('///AMG',c+n*.0006,.020,'E Silber',(r_,u_,tuple(n)),1.35,0)
    # split arm rest with double red seam
    for s in (-1,1):
        rows=[]
        for t in np.linspace(0,1,15):
            y=-.062-.43*t;e=min(1,(t/.07)**.5) if t<.07 else 1;rows.append([(s*(.0018+.142*q),y,.700-.006+.010*e*(1-abs(2*q-1)**7)-.03*(1-e)-(.028 if q in (0,1) else 0)) for q in (0,.015,.05,.15,.35,.6,.85,.95,.985,1)])
        grid('Armlehne',rows,'E Leder',True,False,flip=s>0)
        for o in (0,.006):stitch([(s*(.020),-.078-o,.7042)]+[(s*(.10-o),-.078-o,.7040),(s*(.124-o),-.088-o,.7035),(s*(.131-o),-.110,.7030),(s*(.131-o),-.48,.7030)])
def wheel(node='Lenkrad'):
    """Round comfort wheel of the real car. Local frame: x right, z up, -y to the driver.
    All outlines are taken from the cockpit photograph, put upright."""
    from kontur import smooth
    group(node);R=.172;N=120;c=WHEEL;rx=Matrix.Rotation(TILT*-1,3,'X')
    def W(x,y,z):return c+rx@Vector((x,y,z))
    X=rx@Vector((1,0,0));up=rx@Vector((0,0,1));n=rx@Vector((0,-1,0));ax=(tuple(X),tuple(up),tuple(n))
    near=lambda a,m,w:exp(-(((a-m+pi)%(2*pi)-pi)/w)**2)
    def section(a,extra=0):
        """Slice of the rim at angle a from the top. It swells on the inside where the pads reach it."""
        o=Vector((sin(a),0,cos(a)));g=max(near(a,radians(97),.13),near(a,radians(263),.13));row=[]
        for b in [2*pi*j/20 for j in range(20)]:
            k=.0162+extra+(.0085*g*max(0,-cos(b))**1.5);row.append(W(*(o*R+o*k*cos(b)+Vector((0,1,0))*(.0174+extra)*sin(b))))
        return row
    seams=(52,121,239,308)
    grid('Kranz',[section(2*pi*i/N) for i in range(N)]+[section(0)],'E Leder glatt',True,True)
    for d in seams:pipe(section(radians(d),-.0002),.00085,'E Dunkel',5,True)
    for a,b in ((-76,76),(112,152),(208,248)):
        for k in (-.0011,.0011):stitch([W(sin(t)*(R-.0158),-.0035+k,cos(t)*(R-.0158)) for t in np.linspace(radians(a),radians(b),90)],'E Naht hell',.0005,.0052)
    # airbag: a full round cushion with a fine groove around the star
    prof=[(.040,.0560),(.020,.0625),(.002,.0655),(-.010,.0660),(-.019,.0645),(-.0255,.0600),(-.0295,.0535),(-.0315,.0470),(-.0311,.0462),(-.0318,.0454),(-.0332,.0410),(-.0338,.0372),(-.0318,.0364),(-.0315,.0)]
    grid('Prallplatte',[[W(r*cos(t),d,r*sin(t)) for t in [2*pi*i/72 for i in range(72)]] for d,r in prof],'E Leder glatt',True,True,flip=True)
    o=W(0,-.0335,0);anbau.ring(o,n,.0352,.0017,'E Chrom',64,8,up);anbau.disc(o-n*.0014,n,.0345,'E Innenkunststoff',48,up);anbau.star(o-n*.0012,n,.0348,'E Chrom',.19,.15,up)
    # one gloss black piece: pads left and right, broad V down to the rim
    f=lambda z:-.0125+.030*max(0,-.03-z)                       # the plate leans back towards the rim
    half=[(.128,.0285),(.1375,.0245),(.1445,.0135),(.1575,-.0120),(.1585,-.0165),(.1545,-.0200),(.100,-.0208),(.0865,-.0262),(.0755,-.0400),(.0285,-.1510),(.0235,-.1580)]
    line=smooth(half,5,False,(0,10)).tolist();right=[(.030,.0345)]+line;out=right+[(-x,z) for x,z in right[::-1]]
    def plate(pts,y0,y1,m,b=0):
        pts=[tuple(p) for p in pts];v=[W(x,f(z)+y0,z) for x,z in pts]+[W(x,f(z)+y1,z) for x,z in pts];k=len(pts);o=geo('Speiche',v,[list(range(k-1,-1,-1)),list(range(k,2*k))]+[(j,(j+1)%k,(j+1)%k+k,j+k) for j in range(k)],m,align=True);return bevel(o,b,2)
    plate(out,0,.011,'E Piano',.0008)
    plate([(x*.94,z*.94) for x,z in out],.010,.024,'E Innenkunststoff',.003)
    def trim(pts,w,m='E Silber',closed=False,h=.0013):
        """Flat bright moulding along an outline. Its width runs to the left of the path."""
        p=np.array(pts,float);k=len(p);rows=[]
        for i in range(k):
            a=p[(i-1)%k] if i or closed else p[0];b=p[(i+1)%k] if i<k-1 or closed else p[-1];t=(b-a)/max(1e-9,np.hypot(*(b-a)));q=np.array((-t[1],t[0]))
            rows.append([W(*(lambda u:(u[0],f(u[1])+y,u[1]))(p[i]+q*s*w)) for s,y in ((-.12,.004),(-.12,-h*.35),(.10,-h),(.90,-h),(1.1,-h*.3),(1.1,.002))])
        if closed:rows.append(rows[0])
        return grid('Spange',rows,m,True,False)
    low=line[18:];whole=low+[(-x,z) for x,z in low[::-1]]
    trim(whole[::-1],.0040);trim([(-x,z) for x,z in whole],.0040) if 0 else None
    for s in (1,-1):pipe([W(s*x,f(z)-.0002,z) for x,z in [(.060,.0325)]+line[:19]],.0007,'E Silber',5)
    slot=[(-.0080,-.070),(.0080,-.070),(.0055,-.1330),(.0047,-.1355),(.0028,-.1370),(-.0028,-.1370),(-.0047,-.1355),(-.0055,-.1330)];trim(slot,.0021,'E Silber',True);plate([(x*.68,-.105+(z+.105)*.95) for x,z in slot],-.0002,.002,'E Dunkel')
    # symbols on the pads, in the places of the photograph
    def sym(pts,x,z,k=1.,m='E Symbol'):
        q=[(x+a*k,z+b*k) for a,b in pts];geo('Zeichen',[W(a,f(b)-.0004,b) for a,b in q],[tuple(range(len(q)))],m,align=False)
    def text(t,x,z,h=.0046,w=1.):caption(t,W(x,f(z)-.0002,z),h,'E Symbol',ax,w,2)
    H=.0024;home=[(-H*.75,-H),(H*.75,-H),(H*.75,0),(H*1.15,0),(0,H*1.1),(-H*1.15,0),(-H*.75,0)]
    tri=lambda a:[(.0052*cos(a)+.0011*cos(a+t),.0044*sin(a)+.0011*sin(a+t)) for t in (0,2.1,4.2)];back=[(-.0026,0),(0,.0020),(0,.0008),(.0024,.0008),(.0024,-.0008),(0,-.0008),(0,-.0020)]
    star5=[((.0026 if i%2==0 else .0011)*sin(pi*i/5),(.0026 if i%2==0 else .0011)*cos(pi*i/5)) for i in range(10)];talk=[(-.0024,.0016),(.0024,.0016),(.0024,-.0008),(-.0002,-.0008),(-.0016,-.0024),(-.0014,-.0008),(-.0024,-.0008)]
    loud=[(-.0026,.0009),(-.0012,.0009),(.0006,.0024),(.0006,-.0024),(-.0012,-.0009),(-.0026,-.0009)];phone=[(-.0026,.0012),(-.0014,.0024),(-.0004,.0010),(-.0010,.0003),(.0003,-.0010),(.0010,-.0004),(.0024,-.0014),(.0012,-.0026),(-.0012,-.0012)]
    for x,a,b in ((-.1065,-.1190,-.0925),(.1065,.1190,.0925)):
        z=.0215;text('OK',x,z,.0038)
        for k in range(4):sym(tri(pi/2*k),x,z)
        sym(back,a,z) if x<0 else sym(back,a,z,1);sym(home,b,z)
    text('RES',-.1265,.0080);text('SET+',-.1100,.0080);text('SET-',-.1120,-.0085);text('CANCEL',-.1330,-.0085,.0042,.95);text('LIM',-.0950,-.0085);anbau.ring(W(-.0945,f(.008)-.0003,.008),n,.0024,.00028,'E Symbol',20,4,up);sym([(-.0003,-.0006),(.0014,.0013),(.0003,.0003)],-.0945,.008)
    sym([(-.0008,-.0006),(.0008,-.0006),(0,.0012)],-.111,.0016);sym([(-.0008,.0006),(0,-.0012),(.0008,.0006)],-.111,-.0022)
    sym(talk,.0950,.0075);sym(loud,.1105,.0070);text('+',.1152,.0100,.0036);text('-',.1152,.0042,.0036);sym(phone,.1275,.0080);sym(star5,.1010,-.0085);sym([(-.0026,.0011),(.0008,.0011),(.0008,.0022),(.0026,0),(.0008,-.0022),(.0008,-.0011),(-.0026,-.0011)],.1180,-.0085);sym(phone,.1340,-.0080,1.,'E Warnrot')
    # slim silver paddles, their tips look out above the pads
    for s in (-1,1):
        o=[(.082,.040),(.108,.0505),(.128,.0490),(.1395,.0360),(.1390,.006),(.126,-.012),(.100,-.004),(.082,.012)];o=smooth(o,3,True).tolist();solid('Schaltwippe',[W(s*x,.026+.06*(x-.07),z) for x,z in o],rx@Vector((0,.0035,0)),'E Wippe',.0010,2)
        caption('+' if s>0 else '-',W(s*.1235,.0285,.0430),.010,'E Innenkunststoff',ax,1,2)
def doors():
    for s in (-1,1):
        group('Cockpit');prof=[(.862,.975),(.850,.997),(.826,1.006),(.802,1.000),(.787,.982),(.781,.962),(.779,.945),(.781,.80),(.778,.775),(.735,.742),(.700,.724),(.690,.706),(.694,.684),(.742,.655),(.783,.625),(.786,.50),(.795,.36),(.82,.31)]
        def sec(y,row):
            x,z=prof[row];k=1 if 9<=row<=13 else 0;f=fl.step(.60,.44,y)*fl.step(-1.28,-1.16,y)*(1-.75*np.exp(-((y+.345)/.075)**4))
            if k:x=.781+(x-.781)*f
            shift=-.060*fl.step(.25,.80,y)*(1 if row<7 else .6)-.012*fl.step(-.35,-1.3,y);zz=z-.045*fl.step(.30,.82,y)*(1 if row<9 else .5)+.018*fl.step(-.2,-1.3,y)*(row<9);return Vector((s*(x+shift*(.3 if row==0 else 1)),y,zz))
        ys=np.linspace(-1.36,.80,73)
        for a,b,m in ((0,6,'E Leder'),(6,8,'E Leder glatt'),(8,14,'E Leder'),(14,17,'E Innenkunststoff')):grid('Tuerverkleidung',[[sec(y,r) for r in range(a,b+1)] for y in ys],m,True,False,flip=s<0)
        for r,o in ((4,.0015),):stitch([sec(y,r)+Vector((-s*o,0,.001)) for y in np.linspace(-1.25,.72,160)]);stitch([sec(y,r)+Vector((-s*(o-.001),0,.007)) for y in np.linspace(-1.25,.72,160)])
        for front,top,low in ((True,[(.60,.930),(.45,.944),(.20,.946),(-.05,.940),(-.22,.930)],[(-.235,.86),(-.16,.815),(.05,.806),(.25,.828),(.42,.872)]),(False,[(-.47,.945),(-.60,.956),(-.85,.960),(-1.05,.958),(-1.16,.95)],[(-1.165,.90),(-1.05,.835),(-.85,.815),(-.62,.822),(-.50,.87)])):
            from kontur import smooth
            o=smooth(top+low,6,True,(0,));f=lambda y,z:Vector((s*(.7775-.060*fl.step(.25,.80,y)*.9-.012*fl.step(-.35,-1.3,y)),y,z-.045*fl.step(.30,.82,y)*.9+.018*fl.step(-.2,-1.3,y)))
            v=[f(*q) for q in o];c=f(o[:,0].mean(),o[:,1].mean());g=geo('Zierteil',v+[c],[(i,(i+1)%len(v),len(v)) for i in range(len(v))],'E Piano',False,flip=s<0);pipe(v,.0021,'E Silber',6,True)
            y0=.10 if front else -.72
            # opener and memory buttons
            p=f(y0,.875)+Vector((-s*.004,0,0));rod(p+Vector((0,.055,0)),p-Vector((0,.055,.004)),(.012,.018),'E Silber',.004);box(p+Vector((s*.004,0,0)),(.006,.13,.034),'E Dunkel',.003)
            if front:
                q=f(.33,.890)+Vector((-s*.003,0,0));rod(q+Vector((0,.030,.004)),q+Vector((0,.006,.018)),(.010,.011),'E Silber',.004);rod(q+Vector((0,-.006,-.012)),q+Vector((0,.034,-.010)),(.010,.010),'E Silber',.004);rod(q+Vector((0,-.018,.016)),q+Vector((0,-.010,-.014)),(.010,.011),'E Silber',.004)
                for i in range(4):box(f(.24-.018*i,.925)+Vector((-s*.001,0,0)),(.0015,.005,.006),'E Symbol')
        # everything below lies on the lining itself: u runs along the rows of the section
        def on(y,u,h=0.):
            k=min(int(u),15);q=lambda y,u:sec(y,k).lerp(sec(y,k+1),u-k);a=q(y,u);e=(q(y,min(k+.999,u+.05))-q(y,max(k,u-.05)));g=(q(y+.004,u)-q(y-.004,u)).cross(e).normalized();g=g if g.x*-s+g.z*.5>0 else -g
            return a+g*h
        # window switches: a gloss black panel let into the armrest, rockers with a raised front lip
        y0,y1=(.125,.345) if s<0 else (.185,.300)
        if 1:
            o=[(yc+sy*((y1-y0)/2-r)+r*cos(t),9.46+(sw*(.0162-r)+r*sin(t))/.0394) for yc,r in (((y0+y1)/2,.009),) for sy,sw,q in ((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for t in [pi/2*q+pi/2*i/6 for i in range(7)]];c=(sum(a for a,_ in o)/len(o),9.46);k=len(o);v=[on(a,b,-.004) for a,b in o]+[on(a,b,.0014) for a,b in o]+[on(c[0]+(a-c[0])*.985,c[1]+(b-c[1])*.965,.0022) for a,b in o]+[on(*c,.0022)]
            geo('Schalterfeld',v,[(r*k+i,r*k+(i+1)%k,(r+1)*k+(i+1)%k,(r+1)*k+i) for r in (0,1) for i in range(k)]+[(2*k+i,2*k+(i+1)%k,3*k) for i in range(k)],'E Piano',True,align=True);pipe([on(a,b,.0008) for a,b in o],.0009,'E Silber',5,True)
            def rocker(ya,ub,L=.036,w=.30,sign=True):
                P=[(-.5,.0016),(-.47,.0034),(-.2,.0040),(.12,.0052),(.34,.0078),(.44,.0080),(.49,.0064),(.5,.0016)];rows=[]
                for t,h in P:rows.append([on(ya+t*L,ub+x*w,z) for x,z in ((-.5,.0016),(-.48,h*.88),(-.43,h),(0,h*.97),(.43,h),(.48,h*.88),(.5,.0016))])
                grid('Wippe',rows,'E Innenkunststoff',True,False,flip=s>0)
                pipe([on(ya+.462*L,ub+x*w,.0078) for x in np.linspace(-.40,.40,7)],.0006,'E Silber',5)
                if sign:
                    q=[(-.006,-.06),(.000,-.06),(.0025,-.03),(.0025,.06),(-.006,.06)];pipe([on(ya-.004+a,ub+b,.0047) for a,b in q],.00022,'E Symbol',4,True)
            if s<0:
                for ya in (.212,.258):
                    for ub in (9.27,9.65):rocker(ya,ub)
                # child lock, then the round mirror control
                rocker(.170,9.46,.016,.34,False);a=on(.310,9.46,.0015);b=on(.310,9.46,.0085);beam(a,b,.0105,'E Innenkunststoff',28);g=(b-a).normalized();anbau.ring(b,g,.0098,.0007,'E Silber',32,6);anbau.disc(b+g*.0003,g,.0092,'E Piano',32)
                for ub in (9.24,9.68):rocker(.146,ub,.012,.22,False)
            else:rocker(.245,9.46,.040,.36)
        # bright line on the front edge of the armrest, lying on the leather
        pipe([on(y,10.02,.0008) for y in np.linspace(.36,-.18,28)],.0026,'E Silber',8)
        y,u=.47,14.55;a=on(y,u);g=(on(y,u,.01)-a).normalized();r=.072;rows=[[on(y+q*r*cos(t),u+q*r*sin(t)/.126,.0022-.0012*q) for t in [2*pi*i/40 for i in range(40)]] for q in (1,.66,.33,.01)];grid('Lautsprecher',rows,'E Innenkunststoff',True,True,flip=s<0);pipe(rows[0],.0018,'E Silber',6,True)
        tri=[(.455,.965),(.74,.93),(.74,1.00),(.60,1.045),(.50,1.075),(.465,1.075)];solid('Hochtoener',[(s*.800,y,z) for y,z in tri],(s*.02,0,0),'E Innenkunststoff',.006,3)
def cushion(rows,m,flip=False,close=True,name='Polster'):return grid(name,rows,m,True,close,flip=flip)
def sq(t,e):return abs(t)**e*(1 if t>0 else -1)
def seat(cx,y0,z0,front=True):
    """Seat with integral bolsters, microfibre centre, red accents. y0: hip line, z0: top of cushion."""
    group('Cockpit');n=40
    w=lambda t:interp([(0,.215),(.15,.245),(.45,.262),(.70,.250),(.88,.205),(1,.150)],t);H=.66;lean=.38
    def back(t,a):
        W=w(t);c,s=cos(a),sin(a);x=W*sq(c,.62);f=abs(x)/W;e=min(1,t/.06)**.5*min(1,(1-t)/.05)**.5;bol=.060*fl.step(.58,.90,f)*interp([(0,.4),(.25,1),(.6,.9),(.85,.25),(1,0)],t);y=(.052*sq(s,.5)*e+bol*s) if s>0 else .075*sq(s,.45)*e;h=t*H;lum=.018*sin(pi*min(1,t*1.6));return Vector((cx+x,y0-.055-h*lean+.10*t*t*0+y+lum*(s>0),z0-.02+h))
    T=np.linspace(0,1,23);cushion([[back(t,2*pi*i/n) for i in range(n)] for t in T],'E Leder',True)
    for e_,t in ((0,0.),(1,1.)):geo('Kappe',[back(t,2*pi*i/n) for i in range(n)],[tuple(range(n))],'E Leder',True,flip=e_==0)
    fr=lambda t,f,o=.0035:(lambda x:Vector((cx+x,0,0))+Vector((0,y0-.055-t*H*lean+.018*sin(pi*min(1,t*1.6))+.052+.060*fl.step(.58,.90,abs(f))*interp([(0,.4),(.25,1),(.6,.9),(.85,.25),(1,0)],t)*.8+o*.3-.004*abs(f)**3,z0-.02+t*H+o*.4)))(w(t)*f)
    ins=lambda t:interp([(.08,.56),(.55,.56),(.68,.44),(.74,.34)],t)
    R=[[fr(t,f*ins(t),.006) for f in np.linspace(-1,1,13)] for t in np.linspace(.09,.74,18)];grid('Einsatz',R,'E Mikrofaser',True,False,flip=False)
    edge=[R[i][0] for i in range(18)]+R[-1][1:-1]+[R[i][-1] for i in range(17,-1,-1)];stitch([p+Vector((0,.002,.0008)) for p in edge])
    for s in (-1,1):
        Q=[[fr(t,s*(ins(t)+k*.15*sin(pi*min(1,max(0,(t-.09)/.5)))**.6),.0065) for k in (0,.33,.66,1)] for t in np.linspace(.095,.58,12)];grid('Rotkeil',Q,'E Rotleder',True,False,flip=s<0);stitch([fr(t,s*.80,.004)+Vector((0,.003,0)) for t in np.linspace(.08,.86,40)])
    for t in (.22,.40,.57):
        k=.30;loop=[fr(t+d,f,.0075) for f,d in [(x,.009) for x in np.linspace(-k,k,9)]+[(x,-.009) for x in np.linspace(k,-k,9)]];stitch(loop+[loop[0]])
    # cushion
    L=.46
    def base(t,a):
        W=interp([(0,.225),(.5,.262),(.85,.255),(1,.225)],t);c,s=cos(a),sin(a);x=W*sq(c,.6);f=abs(x)/W;e=min(1,t/.05)**.5*min(1,(1-t)/.07)**.5;z=(.055*sq(s,.5)*e+.040*fl.step(.60,.90,f)*s*interp([(0,.6),(.5,1),(1,.5)],t)) if s>0 else .085*sq(s,.4)*e;return Vector((cx+x,y0-.12+t*(L+.06),z0-.055+.035*t*t+z))
    cushion([[base(t,2*pi*i/n) for i in range(n)] for t in np.linspace(0,1,19)],'E Leder',False)
    for e_,t in ((0,0.),(1,1.)):geo('Kappe',[base(t,2*pi*i/n) for i in range(n)],[tuple(range(n))],'E Leder',True,flip=e_==1)
    bs=lambda t,f,o=.006:Vector((cx+.255*f,y0-.12+t*(L+.06),z0-.055+.035*t*t+.055+o*.6));R=[[bs(t,f*.56) for f in np.linspace(-1,1,9)] for t in np.linspace(.18,.90,14)];grid('Einsatz',R,'E Mikrofaser',True,False,flip=True)
    stitch([p+Vector((0,0,.0008)) for p in [R[i][0] for i in range(14)]+R[-1][1:-1]+[R[i][-1] for i in range(13,-1,-1)]])
    for t in (.42,.58,.74):loop=[bs(t+d,f,.0072) for f,d in [(x,.010) for x in np.linspace(-.36,.36,9)]+[(x,-.010) for x in np.linspace(.36,-.36,9)]];stitch(loop+[loop[0]])
    headrest(cx,y0-.055-H*lean-.020,z0+H+.085,lean)
    box((cx,y0+.14,z0-.145),(.40,.44,.10),'E Innenkunststoff',.02)
def headrest(cx,y,z,lean=.3,w=.135,h=.098,posts=True):
    n=28;rows=[]
    for t in np.linspace(-1,1,13):
        k=max(.03,1-abs(t)**3.2)**.5;rows.append([Vector((cx+w*(.93+.07*(1-t)*.5)*k**.45*sq(cos(a),.55),y-lean*.35*t*h+.050*k*sq(sin(a),.7)+(.012*(1-(cos(a))**2) if sin(a)>0 else 0),z+h*t)) for a in [2*pi*i/n for i in range(n)]])
    grid('Kopfstuetze',rows,'E Leder',True,True,flip=True)
    for r,f in ((rows[0],True),(rows[-1],False)):geo('Kappe',r,[tuple(range(n))],'E Leder',True,flip=f)
    stitch([rows[i][j]+Vector((0,.0015,0)) for i,j in [(i,4) for i in range(1,12)]]+[rows[11][j]+Vector((0,.001,.001)) for j in range(5,10)]+[rows[i][10]+Vector((0,.0015,0)) for i in range(11,0,-1)])
    if posts:
        for s in (-1,1):beam((cx+s*.06,y+.01,z-h-.07),(cx+s*.06,y+.004,z-h*.8),.0065,'E Chrom',10)
def rear():
    group('Cockpit');y0,z0=-1.13,.60;xs=np.linspace(-.70,.70,57)
    def lob(x):
        a=abs(x);return .030*np.exp(-((a-.37)/.20)**4)-.012*np.exp(-((a-.155)/.018)**2)-.012*np.exp(-((a-.60)/.02)**2)+.05*fl.step(.58,.72,a)
    def bk(x,t):return Vector((x,y0-.10-.235*t+lob(x)*sin(pi*min(1,.15+t))**.5+(.0 if t<.95 else -.03*(t-.95)/.05),z0+.02+.53*t-.02*(t>.97)))
    grid('Lehne',[[bk(x,t) for x in xs] for t in np.linspace(-.10,1,24)],'E Leder',True,False,flip=False);grid('Ablage',[[(x,y,z) for x in np.linspace(-.66,.66,9)] for y,z in ((y0-.335-.0,1.122),(y0-.42,1.108),(y0-.62,1.085),(y0-.86,1.07))],'E Himmel',True,False,flip=False)
    def st(x,t):
        z=.045*(1-t**6)-.010*np.exp(-((abs(x)-.155)/.02)**2);return Vector((x,y0-.12+.50*t,z0-.045+z+.035*t-(.12*max(0,(t-.9)/.1)**2)))
    grid('Sitzbank',[[st(x,t) for x in xs] for t in np.linspace(0,1,18)],'E Leder',True,False,flip=True);box((0,y0+.17,.43),(1.34,.42,.25),'E Teppich',.02)
    for c in (-.37,.37):
        f=lambda q,t,o=.004:bk(c+q*.17,t)+Vector((0,o,o*.4));k=lambda t:interp([(.10,.72),(.62,.72),(.74,.52),(.78,.44)],t)
        R=[[f(q*k(t),t,.005) for q in np.linspace(-1,1,11)] for t in np.linspace(.10,.78,16)];grid('Einsatz',R,'E Mikrofaser',True,False,flip=False);stitch([p+Vector((0,.0015,.0006)) for p in [R[i][0] for i in range(16)]+R[-1][1:-1]+[R[i][-1] for i in range(15,-1,-1)]])
        arch=[f(s_*q,t,.005) for s_,q,t in [(-1,1.12,.60),(-1,1.0,.72),(-1,.72,.885)]]+[f(q,.89,.005) for q in np.linspace(-.66,.66,7)]+[f(s_*q,t,.005) for s_,q,t in [(1,.72,.885),(1,1.0,.72),(1,1.12,.60)]];stitch(arch)
        for s in (-1,1):grid('Rotkeil',[[f(s*(k(t)+j*.30*sin(pi*min(1,max(0,(t-.10)/.52)))**.6),t,.0052) for j in (0,.5,1)] for t in np.linspace(.105,.60,12)],'E Rotleder',True,False,flip=s<0)
        for t in (.22,.40,.56):loop=[f(q,t+d,.007) for q,d in [(x,.010) for x in np.linspace(-.38,.38,9)]+[(x,-.010) for x in np.linspace(.38,-.38,9)]];stitch(loop+[loop[0]])
        for t in (.45,.62,.80):loop=[st(c+q*.17,t+d)+Vector((0,0,.0015)) for q,d in [(x,.014) for x in np.linspace(-.7,.7,9)]+[(x,-.014) for x in np.linspace(.7,-.7,9)]];stitch(loop+[loop[0]])
        headrest(c,y0-.365,z0+.635,.25,.13,.083,False)
    headrest(0,y0-.352,z0+.585,.25,.125,.055,False)
    for x0,x1 in ((-.560,-.60),(.150,.115),(.560,.60)):
        rows=[[bk(x0+(x1-x0)*(1-t)+d,t)+Vector((0,.012,.004)) for d in (-.024,0,.024)] for t in np.linspace(.02,1,14)];grid('Gurt',rows,'E Gurt',True,False,flip=False);p=(rows[4][1]+rows[5][1])/2+Vector((0,.004,0));box(p,(.062,.010,.014),'E Innenkunststoff',.004);box(p-Vector((0,0,.030)),(.022,.004,.040),'E Chrom',.002)
    for x in (-.17,.17):box((x,y0+.00,z0+.005),(.020,.03,.045),'E Gurt',.006)
def cell():
    """Floor, bulkhead, pedals."""
    group('Cockpit');grid('Teppich',[[(x*w,y,z) for x in np.linspace(-1,1,9)] for y,z,w in ((-1.1,.30,.8),(-.5,.285,.8),(.1,.28,.8),(.50,.275,.79),(.70,.33,.74),(.86,.47,.68),(.90,.70,.66),(.90,.90,.64))],'E Teppich',True,False,flip=True)
    for s in (-1,1):grid('Seitenwand',[[(s*w,y,z) for z in (.27,.34,.60,h)] for y,w,h in ((-1.4,.78,.9),(-.3,.80,.95),(.5,.79,.95),(.74,.72,.92),(.91,.65,.90))],'E Teppich',True,False,flip=s>0);box((s*.765,-.3,.325),(.07,1.9,.05),'E Innenkunststoff',.012);box((s*.747,.10,.353),(.05,.42,.004),'E Silber',.0015);caption('Mercedes-Benz',(s*.747,.10,.3556),.026,'E Innenkunststoff',((0,-s,0),(s,0,0),(0,0,1)),1.2,3)
    def pedal(c,w,h,lean,nx,nz):
        M=Matrix.Translation(Vector(c))@Matrix.Rotation(lean,4,'X');o=rbox((0,0,0),(w,.010,h),.010,'E Pedal');o.matrix_world=M
        for i in range(nx):
            for j in range(nz):
                q=M@Vector(((i-(nx-1)/2)*w/(nx+.3)+(0.25*w/nx if j%2 else 0)*.6,-.0052,(j-(nz-1)/2)*h/(nz+.4)));n=(M.to_3x3()@Vector((0,-1,0)));beam(q-n*.001,q+n*.0011,.0038,'E Gummi',10)
        beam(M@Vector((0,.01,h*.3)),M@Vector((0,.16,h*.3+.20)),.011,'E Innenkunststoff',8)
    pedal((-.335,.665,.475),.105,.062,math.radians(-34),7,4);pedal((-.190,.66,.425),.052,.165,math.radians(-36),3,9);box((-.565,.70,.43),(.09,.015,.24),'E Pedal',.004,(math.radians(-38),0,0))
    for s in (-1,1):
        box((s*.155,-.22,.53),(.018,.03,.10),'E Innenkunststoff',.005,(.25,0,0));box((s*.155,-.205,.585),(.020,.028,.030),'E Gurt',.005,(.25,0,0))
        rows=[[(s*(.700+.045*min(1,t*2.4)-.015*t),-.345-.012*t+d,1.215-.60*t) for d in (-.024,0,.024)] for t in np.linspace(0,1,8)];grid('Gurt vorn',rows,'E Gurt',True,False,flip=s>0);box((s*.705,-.345,1.220),(.025,.070,.045),'E Innenkunststoff',.008,(0,-s*.5,0));box((s*.733,-.350,.98),(.014,.062,.018),'E Innenkunststoff',.004);box((s*.731,-.350,.95),(.005,.022,.035),'E Chrom',.002)
def mirror_inside():
    group('Cockpit');c=Vector((0,.135,1.322));r=math.radians(6);rbox(c,(.252,.020,.070),.016,'E Piano',(r,0,0));box((0,.165,1.335),(.05,.06,.035),'E Innenkunststoff',.010);box((0,.185,1.338),(.20,.10,.030),'E Innenkunststoff',.010,(math.radians(-27),0,0))
    o=bulb((0,.16,1.285),(.055,.035,.018),'E Innenkunststoff',8,20)
    screen('Spiegelglas',c,.241,.060,r,.0108,'E Spiegel');group('Cockpit')
    # roof console with lights, sun visors, grab handles
    r_=math.radians(-17);box((0,.030,1.378),(.20,.11,.018),'E Innenkunststoff',.007,(r_,0,0));[box((s*.055,.027,1.3685),(.045,.030,.004),'E Symbol',.002,(r_,0,0)) for s in (-1,1)];box((0,.027,1.3685),(.030,.022,.006),'E Warnrot',.003,(r_,0,0))
    for s in (-1,1):box((s*.36,.075,1.352),(.38,.145,.014),'E Himmel',.006,(math.radians(-19),math.radians(s*4),0))
    for s in (-1,1):
        for y in (-.02,-.95):pipe([(s*(.60-.020*sin(pi*t)),y-.19*t,1.325-.014*sin(pi*t)) for t in np.linspace(0,1,12)],.008,'E Innenkunststoff',8)
def lining(skins):
    """Pillars and headliner: the glasshouse itself, moved inwards, with the window openings."""
    import bau
    q=skins.all;c=q.V[q.F].mean(1);glass=np.isin(skins.tag,[teile.I[n] for n in ('glas_v','glas_h','glas_q','scheibe','heckscheibe')]);m=(c[:,2]>.985)&(c[:,1]<.86)&(c[:,1]>-2.02)&~glass
    bonnet=(c[:,1]>.55)&(c[:,2]<1.02+.0*c[:,0]);p=teile.sub(q,m&~bonnet);p=teile.thin(p,.22);d=np.where(p.V[:,2]>1.30,.024,.032);p.V=p.V-p.N*d[:,None]
    bau.emit_raw('Cockpit','E Himmel',p.V,-p.N,p.F[:,::-1])
    for t,dep in (('glas_v',.034),('glas_h',.034),('glas_q',.034),('scheibe',.024),('heckscheibe',.026)):
        g=teile.thin(skins.get(t),.3);r=teile.reveal(g,dep,taper=-.010);bau.emit_raw('Cockpit','E Himmel' if t!='scheibe' else 'E Innenkunststoff',r.V,r.N,r.F)
# ---------- windscreen and the two wipers ----------
# Pane coordinates: x across, s along the slope of the glass. Same numbers in windscreen.gdshader.
BASE=Vector((0.,.86,1.035));UP=(Vector((0.,.17,1.405))-BASE).normalized()
PIVOT=((-.545,-.030,.115,.715),(.045,-.045,.10,.660));PARK,SWEEP=math.radians(86),math.radians(96);STATES=14
def pane(x,s,up):
    g=BASE+UP*s;p=np.array([[x,g.y,g.z]]);p,n=fl.settle(fl.body,p,7);return Vector(p[0])+Vector(n[0])*up
def wiper():
    """Blades for every step of the sweep as shape keys. Parked is the basic shape."""
    group('Einarmwischer');shapes=[]
    for k in range(STATES+1):
        a=PARK-SWEEP*(.5-.5*cos(pi*k/STATES));vs=[];fs=[];mt=[]
        def tube(path,rad,n,up):
            o=len(vs)
            for i,q in enumerate(path):
                t=(path[min(i+1,len(path)-1)]-path[max(0,i-1)]).normalized();u=(up-t*up.dot(t)).normalized();v=t.cross(u)
                for j in range(n):b=2*pi*j/n;vs.append(q+u*rad[1]*sin(b)+v*rad[0]*cos(b))
            for i in range(len(path)-1):
                for j in range(n):fs.append((o+i*n+j,o+i*n+(j+1)%n,o+(i+1)*n+(j+1)%n,o+(i+1)*n+j))
            fs.append(tuple(range(o+n-1,o-1,-1)));e=o+(len(path)-1)*n;fs.append(tuple(range(e,e+n)))
        for x0,s0,r0,r1 in PIVOT:
            nrm=Vector((0,-UP.z,UP.y));nrm=nrm if nrm.z>0 else -nrm;f=lambda r,o,up:pane(x0+r*sin(a)+o*cos(a),s0+r*cos(a)-o*sin(a),up)
            base=f(0,0,.0)+nrm*.012;tube([base,f(.5*(r0+r1)*.45,0,.030),f(.5*(r0+r1)*.8,.004,.026),f(.5*(r0+r1),.010,.019)],(.0075,.005),8,nrm)
            tube([f(r0+(r1-r0)*t,.012,.0125) for t in np.linspace(0,1,17)],(.0075,.0045),6,nrm);tube([f(r0+(r1-r0)*t,.012,.0055) for t in np.linspace(0,1,17)],(.0018,.005),4,nrm)
        shapes.append((vs,fs))
    o=geo('Einarmwischer',shapes[0][0],shapes[0][1],'E Kunststoff',True);return [np.array(v) for v,_ in shapes]
def rain_pane(skins):
    import bau
    g=teile.thin(skins.get('scheibe'),.5);bau.emit_raw('Frontglas','E Glas',g.V-g.N*.006,g.N,g.F)
def keep_inside(names=('Cockpit',),gap=.014):
    """No part of the interior may reach through the doors: whatever lies further out follows the sheet metal."""
    ys=np.linspace(-1.6,1.0,66);zs=np.linspace(.32,1.44,57);xs=np.linspace(.40,1.0,241);T=np.empty((66,57))
    for i,y in enumerate(ys):
        g=np.stack(np.meshgrid(xs,zs,indexing='ij'),-1);v=fl.body(np.concatenate((g[...,:1],0*g[...,:1]+y,g[...,1:]),-1).reshape(-1,3)).reshape(len(xs),-1)<0;T[i]=np.where(v.any(0),xs[len(xs)-1-np.argmax(v[::-1],0)],9.)
    for n in names:
        for o in groups.get(n,[]):
            if o.type!='MESH' or not len(o.data.vertices):continue
            M=np.array(o.matrix_basis);V=np.empty(len(o.data.vertices)*3);o.data.vertices.foreach_get('co',V);V=V.reshape(-1,3);W=V@M[:3,:3].T+M[:3,3]
            u=(W[:,1]-ys[0])/(ys[1]-ys[0]);w=(W[:,2]-zs[0])/(zs[1]-zs[0]);ok=(u>=0)&(u<65)&(w>=0)&(w<56);i=np.clip(u.astype(int),0,64);j=np.clip(w.astype(int),0,55);a=u-i;b=w-j
            lim=(T[i,j]*(1-a)*(1-b)+T[i+1,j]*a*(1-b)+T[i,j+1]*(1-a)*b+T[i+1,j+1]*a*b)-gap;far=ok&(np.abs(W[:,0])>lim)&(lim>.45)
            if far.any():W[far,0]=np.sign(W[far,0])*lim[far];V=(W-M[:3,3])@np.linalg.inv(M[:3,:3]).T;o.data.vertices.foreach_set('co',V.reshape(-1));o.data.update()
def straighten(o):
    """The wheel file holds the wheel upright, the game tilts it."""
    o.data.transform(Matrix.Rotation(TILT,4,'X'))
def build(skins,lite=False):
    global LITE
    LITE=lite;mats();material('E Leder gelocht','121315',0,.5,norm='leder',ns=.8)
    dash();displays();column();console();wheel('Cockpit' if lite else 'Lenkrad');doors();cell();mirror_inside()
    for x in (-.381,.381):seat(x,-.19,.495)
    rear();keep_inside();lining(skins)
