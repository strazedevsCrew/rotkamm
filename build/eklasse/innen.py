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
    material('E Leder','1d1e21',0,.52,norm='leder',ns=.55);material('E Leder glatt','191a1d',0,.44,norm='leder',ns=.25);material('E Mikrofaser','1a1a1c',0,.93,norm='mikrofaser',ns=.7)
    material('E Himmel','1b1c1e',0,.95,norm='himmel',ns=.6);material('E Teppich','0d0d0f',0,1.,norm='mikrofaser',ns=1.);material('E Innenkunststoff','121315',0,.66)
    material('E Holz','2a2a2c',0,.44,norm='esche',texture='esche_c',ns=.9);material('E Satin','4d5054',.80,.40,norm='paint',ns=.1)
    material('E Piano','060607',0,.06,coat=1.);material('E Silber','b9bdc2',1.,.28);material('E Naht','8c1420',0,.6);material('E Rotleder','a3101c',0,.48,norm='leder',ns=.4);material('E Gurt','b02a22',0,.72);material('E Konsole','08090a',.1,.42);material('E Lautsprecher','4a4d52',.85,.42)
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
def stitch(path,m='E Naht',r=.00062,gap=.0050,lift=0):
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
# beside the cluster the vent is taller: the trim ends in a wedge below it
ZTL=[(0,.986),(.3,.986),(.42,.981),(.50,.969),(.535,.956),(.565,.936),(.595,.907),(.622,.872),(.640,.846),(.80,.800)];ZBL=[(0,.80),(.2,.805),(.34,.836),(.44,.848),(.5,.850),(.64,.845),(.70,.838),(.80,.800)]
def zt(x):return ip(ZTL if x<-.30 else ZT,abs(x))
def zb(x):return ip(ZBL if x<-.30 else ZB,abs(x))
def dash():
    group('Cockpit');xs=[.79*sin(pi/2*t) for t in np.linspace(-1,1,61)];L=[];V=[];G=[];U=[];C1=[];C2=[];ST=[]
    for x in xs:
        a=abs(x);e,t,b=ip(ZE,a),max(zt(x),zb(x)+.001),zb(x);yg=.745-.20*x*x;d=1.045-e
        L.append([(x,yg+.07,1.040-d*.25),(x,yg-.01,1.066-d*.25),(x,.62-.06*x*x,1.076-d*.5),(x,.53,1.070-d*.85),(x,.480,1.060-d*.97),(x,.458,e+.003),(x,.450,e-.008),(x,.456,e-.017),(x,.472,e-.021)])
        k=max(.0015,e-.021-t);V.append([(x,.472,t+k),(x,.515,t+k*.92),(x,.515,t+k*.30),(x,.462,t+k*.20),(x,.450,t+k*.12)]);C1.append((x,.468,t+k*.60));C2.append((x,.449,t+k*.06))
        G.append([(x,.449,t),(x,.441,t-(t-b)*.10),(x,.434,t-(t-b)*.5),(x,.430,b+(t-b)*.06),(x,.434,b)]);k=fl.step(-.12,-.18,x);e1=b-.13+(max(b-.12,.70)-b+.13)*k;e2=min(b-.14,.60)*(1-k)+.69*k;U.append([(x,.434,b),(x,.427,b-.010),(x,.425,b-.05),(x,.445,e1),(x,.52,e2),(x,.62,.45*(1-k)+.68*k),(x,.74,.30*(1-k)+.66*k)])
        ST.append((x,.4575,e+.0052))
    sm=lambda R,m,f=False:grid('Armaturen',R,m,True,False,flip=f)
    sm(L,'E Leder',True);sm(V,'E Innenkunststoff',True);sm(G,'E Holz',True);sm(U,'E Leder glatt',True);pipe(C1,.0012,'E Silber',5);pipe(C2,.0016,'E Silber',6);stitch(ST);stitch([(x,y-.010,z+.006) for x,y,z in ST])
    # lamellas and knobs of the air vents
    for x0 in (-.63,-.57,-.05,.05,.13,-.13,.36,.5,.6):
        a=abs(x0);e,t=ip(ZE,a),ip(ZT,a)
        if x0 in (-.05,.13,.5,.6,-.57):box((x0,.455,t+(e-.021-t)*.55),(.022,.012,.006),'E Silber',.002)
    for x in np.linspace(-.70,.70,71):
        a=abs(x);e,t=ip(ZE,a),max(ip(ZT,a),ip(ZB,a));h=e-.021-t
        if h>.012:box((x,.497,t+h*.55),(.0012,.030,h*.62),'E Innenkunststoff')
    for s_ in (-1,1):
        for q,a,b in (((.30,.44,.655),(.62,.42,.665)) if s_>0 else ((.14,.50,.640),(.35,.50,.655),(.56,.50,.665),(.78,.50,.668))):
            row=[(s_*x,ip(ZE,x),max(zt(s_*x),zb(s_*x))) for x in np.linspace(a,b,18)];grid('Lamelle',[[(x,.462-.0*x,t+(e-.021-t)*q+.0012),(x,.497,t+(e-.021-t)*q+.0030),(x,.497,t+(e-.021-t)*q-.0010),(x,.462,t+(e-.021-t)*q-.0014)] for x,e,t in row],'E Innenkunststoff',True,True);pipe([(x,.4605,t+(e-.021-t)*q) for x,e,t in row],.0013,'E Silber',5)
    pipe([(x,.4325,zb(x)-.0005) for x in xs if .19<x<.70],.0017,'E Silber',6);pipe([(x,.4325,zb(x)-.0005) for x in xs if -.645<x<-.19],.0017,'E Silber',6)
    # bright tip at the outer end of both vents, with the little wheel that closes them
    for s_,a,b in ((-1,.640,.700),(1,.668,.704)):
        R=[]
        for x in np.linspace(a,b,14):
            e,t=ip(ZE,x)-.019,max(zt(s_*x),zb(s_*x))+.001;k=fl.step(a,a+.012,x);R.append([(s_*x,.4535-.004*sin(pi*q)+.030*(1-k)*(q<.7),t+(e-t)*q) for q in np.linspace(0,1,8)])
        grid('Duesenspitze',R,'E Silber',True,False,flip=s_>0)
        x=a+.010;e,t=ip(ZE,x)-.02,max(zt(s_*x),zb(s_*x));rod((s_*(x-.006),.4500,t+(e-t)*.62),(s_*(x+.012),.4500,t+(e-t)*.20),(.0075,.010),'E Silber',.002)
    # knobs in the lamellas and the slot for the side window
    box((-.585,.456,(ip(ZE,.585)-.021+zt(-.585))/2),(.006,.012,.026),'E Silber',.002,(0,.5,0))
    for s_ in (-1,1):
        for i in range(6):
            x=.545+.011*i;y=.560-.006*i;d=1.045-ip(ZE,x);z=1.076-.006*((y-.53)/.09)-d*(.85-.35*(y-.53)/.09);box((s_*x,y,z+.0006),(.0042,.040-.003*i,.0030),'E Dunkel',.001,(0,s_*.25,s_*.5))
    # fixed speaker in the top cover, sun sensor, defroster gap
    grid('Lautsprecher',[[(x,y-.06*x*x,1.0775+(.004 if abs(x)<.055 and .615<y<.655 else 0)) for y in np.linspace(.60,.67,6)] for x in np.linspace(-.07,.07,13)],'E Innenkunststoff',True,False,flip=False)
    for s in (-1,1):box((s*.30,.70-.02,1.0665),(.34,.008,.004),'E Dunkel',.001,(0,0,-s*.12))
def displays():
    group('Cockpit');c=Vector((-.350,.425,1.026));r=math.radians(-11)
    rbox(c,(.342,.016,.130),(.018,.018,.014,.014),'E Piano',(r,0,0));box(c+Vector((0,.035,-.035)),(.16,.06,.05),'E Innenkunststoff',.01);rbox(c+Vector((0,.011,0)),(.338,.008,.126),.016,'E Innenkunststoff',(r,0,0))
    pipe_outline(c,.3435,.1315,(.018,.018,.014,.014),r,.0013,'E Silber')
    screen('Bildschirm',c,.292,.1095,r,.0095);group('Cockpit')
    c=Vector((.008,.418,.902));r=math.radians(-9);rbox(c,(.368,.015,.212),(.016,.016,.052,.052),'E Piano',(r,0,0));pipe_outline(c,.3695,.2135,(.016,.016,.052,.052),r,.0011,'E Silber')
    screen('Mittelschirm',c+Vector((0,0,.008)),.319,.1793,r,.0088)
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
    c=Vector((-.5585,.4345,.9075));ax_=((1,0,0),(0,0,1),(0,-1,0));lathe=[(.0235,.004),(.0232,-.004),(.0215,-.0062),(.0188,-.0064),(.0178,-.0050),(.0172,-.0035)];grid('Lichtschalter',[[c+Vector((r*cos(a),y,r*sin(a))) for a in [2*pi*i/40 for i in range(40)]] for r,y in lathe],'E Silber',True,True,flip=False)
    anbau.disc(c+Vector((0,-.0036,0)),(0,-1,0),.0174,'E Piano',40);box(c+Vector((0,-.0062,-.0006)),(.0330,.0050,.0052),'E Silber',.0018)
    for a in (.50,1.05,1.57,2.09,2.64):q=c+Vector((.0125*cos(a),-.0040,.0125*sin(a)));box(q,(.0026,.0006,.0018),'E Symbol',.0003)
    caption('AUTO',c+Vector((0,-.0041,.0060)),.0034,'E Symbol',ax_,1,3);caption('P',c+Vector((0,-.0041,-.0100)),.0050,'E Symbol',ax_,1,2)
    # keys for the parking brake and the boot, lower left
    box((-.575,.4235,.800),(.060,.010,.018),'E Piano',.004,(-.12,0,0));caption('(P)',(-.588,.4180,.800),.0085,'E Symbol',ax_,1,2);caption('PUSH',(-.563,.4180,.800),.0052,'E Symbol',ax_,1,3)
def console():
    group('Cockpit');prof=[(.45,.724,.130),(.38,.718,.133),(.28,.711,.134),(.16,.703,.130),(.08,.697,.121),(.05,.694,.114),(.03,.692,.106)];rows=[[(x*w,y,z-.004*x**4) for x in np.linspace(-1,1,13)] for y,z,w in prof];grid('Konsolenplatte',rows,'E Holz',True,False,flip=False)
    side=prof+[(-.02,.690,.106),(-.06,.688,.106),(-.52,.66,.106),(-.56,.60,.102)]
    for s in (-1,1):
        R=[[(s*w*1.0,y,z-.004),(s*(w+.008),y,z-.006),(s*(w+.014),y,z-.02),(s*(w+.012),y,z-.12),(s*(w+.005),y,.29)] for y,z,w in side];grid('Konsolenwange',R,'E Leder glatt',True,False,flip=s>0)
        pipe([(s*(w+.002),y,z-.0025) for y,z,w in prof],.0022,'E Silber',6)
    y,z,w=prof[-1];pipe([(x*(w+.002),y-.016*(1-abs(x)**6),z-.002) for x in np.linspace(-1,1,25)],.0026,'E Silber',6)
    grid('Blende',[[(x*.106,y,z) for x in np.linspace(-1,1,5)] for y,z in ((.032,.688),(.0,.689),(-.055,.690))],'E Leder glatt',True)
    box((0,-.012,.6915),(.062,.020,.006),'E Silber',.003);[box((-.026+i*.0026,-.012,.6950),(.0009,.015,.001),'E Innenkunststoff') for i in range(21)]
    # lid handle, button bar, lettering
    rows=[[(x*(.034-.006*t),.100-.022*t,.7010+.0095*sin(pi*min(1,t*1.1))*(1-abs(x)**4*.6)) for x in np.linspace(-1,1,13)] for t in np.linspace(0,1,7)];grid('Griffbuegel',rows,'E Silber',True)
    pipe([(s*.086,y,z) for s,y,z in [(-1,.27,.7105),(-1,.18,.7045),(-.98,.10,.6990),(-.88,.082,.6975),(0,.078,.6975),(.88,.082,.6975),(.98,.10,.6990),(1,.18,.7045),(1,.27,.7105),(0,.276,.7112),(-1,.27,.7105)]],.0006,'E Dunkel',4)
    # the row of keys hangs upright under the screen
    c=Vector((0,.418,.748));r_=math.radians(-12);rbox(c,(.232,.012,.021),.005,'E Piano',(r_,0,0));pipe_outline(c-Vector((0,.006,0)),.2325,.0215,(.005,)*4,r_,.0006,'E Silber');n=Vector((0,-cos(r_),-sin(r_)));n=n if n.y<0 else -n;ax=((1,0,0),tuple(n.cross(Vector((1,0,0)))),tuple(n));c=c+n*.0064
    caption('///AMG',c+Vector((-.092,0,0)),.0082,'E Symbol',ax,1.2,0);U=Vector(ax[1])
    at=lambda x,z:c+Vector((x,0,0))+U*z
    def sign(x,strokes,r=.00042,closed=False):
        for q in strokes:pipe([at(x+a,b) for a,b in q],r,'E Symbol',4,closed)
    sign(-.064,[[(-.0050,.0022),(.0012,.0022),(.0012,-.0022),(-.0050,-.0022),(-.0050,.0022)],[(.0016,.0008),(.0044,.0026),(.0044,-.0026),(.0016,-.0008)]])      # camera
    sign(-.044,[[(-.0030,.0040),(-.0018,-.0010),(-.0010,-.0024),(.0034,-.0018)],[(-.0044,-.0036),(.0030,-.0036)],[(.0016,.0030),(.0036,.0014),(.0016,.0000)]])     # seat
    sign(-.022,[[(-.0062,-.0024),(-.0062,.0004),(-.0040,.0010),(-.0024,.0034),(.0026,.0034),(.0042,.0010),(.0062,.0004),(.0062,-.0024),(-.0062,-.0024)],[(-.0038,.0009),(.0040,.0009)]]);[anbau.ring(at(-.022+q,-.0026),n,.0013,.0004,'E Symbol',12,4) for q in (-.0034,.0036)]      # car
    anbau.ring(at(.042,0),n,.0031,.0004,'E Symbol',20,4);sign(.042,[[(0,.0006),(0,.0042)]])                     # power
    sign(.060,[[(-.0034,.0012),(-.0018,.0012),(.0004,.0032),(.0004,-.0032),(-.0018,-.0012),(-.0034,-.0012),(-.0034,.0012)],[(-.0040,-.0036),(.0036,.0036)]])        # mute
    geo('Zeichen',[at(.078,-.0012),at(.099,-.0012),at(.099,.0030)],[(0,1,2)],'E Symbol',align=False,flip=Vector((1,0,0)).cross(U).dot(n)<0);caption('-',at(.0735,.0002),.0085,'E Symbol',ax,1,2);caption('+',at(.1045,.0002),.0085,'E Symbol',ax,1,2)
    tri=[c+Vector((.0060*cos(a),0,0))+Vector(ax[1])*.0055*(sin(a)-.2) for a in (pi/2,pi/2+2*pi/3,pi/2+4*pi/3)];pipe([Vector(q)*1 for q in tri],.0008,'E Warnrot',5,True)
    c=Vector((0,.335,.7155));n=Vector((0,-.07,.997)).normalized();r_=(1,0,0);u_=tuple(n.cross(Vector(r_)));caption('///AMG',c+n*.0006,.020,'E Symbol',(r_,u_,tuple(n)),1.35,0)
    # split arm rest with double red seam
    for s in (-1,1):
        rows=[]
        for t in np.r_[0,.004,.011,.022,np.linspace(.05,1,13)]:
            y=-.062-.43*t;e=min(1,(t/.022)**.5) if t<.022 else 1;rows.append([(s*(.0018+.099*q),y,.700-.006+.010*e*(1-abs(2*q-1)**7)-.03*(1-e)-(.028 if q in (0,1) else 0)) for q in (0,.015,.05,.15,.35,.6,.85,.95,.985,1)])
        grid('Armlehne',rows,'E Leder',True,False,flip=s>0)
        for o in (0,.006):stitch([(s*.010,-.076-o,.7042)]+[(s*(.060-o),-.076-o,.7042),(s*(.078-o),-.083-o,.7040),(s*(.088-o),-.100,.7036),(s*(.0905-o),-.125,.7034),(s*(.0905-o),-.48,.7034)])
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
    for s in (-1,1):
        for q in ([(.0935,.0015),(.1500,.0002)],[(.1030,.0135),(.1020,-.0170)],[(.1215,.0140),(.1230,-.0172)],[(.0850,.0150),(.1400,.0142)]):pipe([W(s*(x0+(x1-x0)*t),f(z0+(z1-z0)*t)-.0001,z0+(z1-z0)*t) for (x0,z0),(x1,z1) in (q,) for t in (0,.5,1)],.00022,'E Naht hell',4)
    # slim silver paddles, their tips look out above the pads
    for s in (-1,1):
        o=[(.082,.040),(.108,.0505),(.128,.0490),(.1395,.0360),(.1390,.006),(.126,-.012),(.100,-.004),(.082,.012)];o=smooth(o,3,True).tolist();solid('Schaltwippe',[W(s*x,.026+.06*(x-.07),z) for x,z in o],rx@Vector((0,.0035,0)),'E Wippe',.0010,2)
        caption('+' if s>0 else '-',W(s*.1235,.0285,.0430),.010,'E Innenkunststoff',ax,1,2)
def door(y):
    """How far the door panels stand in from the sheet metal. Gives the published shoulder room."""
    return .045+.015*fl.step(.25,.80,y)+.010*fl.step(-.35,-1.3,y)
def inside(x,y,p):
    c=False
    for (a,b),(d,e) in zip(p,p[1:]+p[:1]):
        if (b>y)!=(e>y) and x<(d-a)*(y-b)/(e-b)+a:c=not c
    return c
def doors():
    for s in (-1,1):
        group('Cockpit');prof=[(.862,.975),(.850,.997),(.826,1.006),(.802,1.000),(.787,.982),(.781,.962),(.779,.945),(.781,.80),(.778,.775),(.757,.752),(.722,.737),(.712,.719),(.716,.697),(.752,.662),(.783,.625),(.786,.50),(.795,.36),(.82,.31)]
        def sec(y,row):
            x,z=prof[row];k=1 if 9<=row<=13 else 0;f=min(1,max(0,(.435-y)/.085))**.5*fl.step(-1.28,-1.16,y)*(1-.75*np.exp(-((y+.345)/.075)**4))
            if k:x=.781+(x-.781)*f
            shift=-door(y)*(1 if row<14 else .8);zz=z-.045*fl.step(.30,.82,y)*(1 if row<9 else .5)+.018*fl.step(-.2,-1.3,y)*(row<9);return Vector((s*(x+shift*(.3 if row==0 else .65 if row==1 else 1)),y,zz))
        ys=np.linspace(-1.36,.80,73)
        yf=[y for y in ys if y<-.06]+[-.06];yv=[-.06]+[y for y in ys if y>-.06]
        for a,b,m,Y in ((0,6,'E Leder',ys),(6,8,'E Leder glatt',ys),(8,12,'E Leder',yf),(8,12,'E Satin',[y for y in yv if y<.44]),(8,12,'E Leder glatt',[y for y in yv if y>.40]),(12,14,'E Leder',ys),(14,17,'E Innenkunststoff',ys)):grid('Tuerverkleidung',[[sec(y,r) for r in range(a,b+1)] for y in Y],m,True,False,flip=s<0)
        pipe([sec(-.06,r)+Vector((-s*.0006,0,.0004)) for r in (8,9,10,11,12)],.0011,'E Dunkel',5)
        for r,o in ((4,.0015),):stitch([sec(y,r)+Vector((-s*o,0,.001)) for y in np.linspace(-1.25,.72,160)]);stitch([sec(y,r)+Vector((-s*(o-.001),0,.007)) for y in np.linspace(-1.25,.72,160)])
        from kontur import smooth
        # the panel the trim sits on, in the plane between top roll and armrest
        def f(y,z,h=0.,d=0.):y,z=-.58+(y+.58)*1.045+d,1.165-(1.165-z)*1.045;return Vector((s*(.7785-door(y)-h),y,z+.018*fl.step(-.2,-1.3,y)))
        for d,front in ((0.,True),(-.80,False)):
            o=smooth([(.452,.979),(.37,.984),(.25,.986),(.10,.985),(.005,.980),(-.030,.958),(-.032,.915),(-.012,.880),(.04,.868),(.13,.874),(.22,.884),(.31,.900),(.40,.937)],6,True,(0,));c=f(.20,.93,.0016,d)
            geo('Zierteil',[f(y,z,.0016,d) for y,z in o]+[c],[(i,(i+1)%len(o),len(o)) for i in range(len(o))],'E Piano',False,flip=s<0);pipe([f(y,z,.0016,d) for y,z in o],.0021,'E Silber',6,True)
            # opener: a bright pull in front of a dark hollow
            h=smooth([(.172,.950),(.176,.905),(.160,.889),(.04,.882),(.002,.895),(-.004,.940),(.012,.962),(.155,.962)],4,True);geo('Mulde',[f(y,z,.0022,d) for y,z in h],[tuple(range(len(h)))],'E Dunkel',False,flip=s<0)
            rows=[[f(.176-.158*t,.9065-.009*t+zz*(1-.25*t),.004+.018*sin(pi*min(1,.12+t*1.1))**.5+hh,d) for zz,hh in ((-.0100,0),(-.0110,.005),(-.005,.0095),(.005,.0095),(.0100,.005),(.0090,0))] for t in np.linspace(0,1,15)];grid('Oeffner',rows,'E Silber',True,True,flip=s>0)
            if front:
                # the seat switch has the shape of a seat
                def knob(a,b,w,t):rod(f(*a,.0085),f(*b,.0085),(w,t),'E Silber',.004)
                knob((.318,.908),(.272,.9015),.015,.013);knob((.275,.9015),(.238,.9055),.008,.009);knob((.240,.9045),(.210,.9560),.014,.014);knob((.2155,.9500),(.2035,.9600),.018,.015)
                for k in range(4):box(f(.352-.019*k,.935+.0035*k,.0024),(.0015,.0036,.0046),'E Symbol')
                for y in (.338,.300):pipe([f(y+a,.952+b,.0024) for a,b in ((.005,.0045),(.0025,-.0025),(-.005,-.0025))],.0008,'E Symbol',4)
            if front:
                # loudspeaker: a metal shield with fine holes in the corner below the trim
                q=[(y-.042,z+.026) for y,z in smooth([(.480,.792),(.468,.826),(.425,.838),(.370,.826),(.315,.800),(.282,.778),(.285,.768),(.330,.766),(.420,.769),(.470,.776)],5,True)];m=Vector((0,0,0));k=len(q);ring_=lambda e,h:[f(.343+(y-.343)*e,.823+(z-.823)*e,h) for y,z in q]
                v=ring_(1.05,.0005)+ring_(1.0,.0045)+ring_(.94,.0035)+ring_(.5,.0022)+[f(.343,.823,.0016)];geo('Lautsprecher',v,[(r*k+i,r*k+(i+1)%k,(r+1)*k+(i+1)%k,(r+1)*k+i) for r in range(3) for i in range(k)]+[(3*k+i,3*k+(i+1)%k,4*k) for i in range(k)],'E Lautsprecher',True,flip=s<0)
                if not LITE:
                    dots=[];poly=[(.343+(a-.343)*.93,.823+(b-.823)*.90) for a,b in q]
                    for r in np.arange(.006,.11,.0052):
                        n=max(6,int(2*pi*r/.0056))
                        for a in range(n):
                            y,z=.343+r*cos(2*pi*a/n+r*40),.823+r*sin(2*pi*a/n+r*40)
                            if inside(y,z,poly):dots.append((y,z))
                    geo('Loecher',[f(y+.0014*cos(t),z+.0014*sin(t),.0036+.0012*min(1,np.hypot(y-.343,z-.823)/.05)) for y,z in dots for t in [pi/2*i for i in range(4)]],[tuple(range(4*i,4*i+4)) for i in range(len(dots))],'E Dunkel',False,flip=s<0)
        # everything below lies on the lining itself: u runs along the rows of the section
        def on(y,u,h=0.):
            k=min(int(u),15);q=lambda y,u:sec(y,k).lerp(sec(y,k+1),u-k);a=q(y,u);e=(q(y,min(k+.999,u+.05))-q(y,max(k,u-.05)));g=(q(y+.004,u)-q(y-.004,u)).cross(e).normalized();g=g if g.x*-s+g.z*.5>0 else -g
            return a+g*h
        # window switches: a gloss black panel let into the armrest, rockers with a raised front lip
        y0,y1=(.125,.345) if s<0 else (.215,.335)
        if 1:
            o=[(yc+sy*((y1-y0)/2-r)+r*cos(t),9.46+(sw*(.0162-r)+r*sin(t))/.0394) for yc,r in (((y0+y1)/2,.009),) for sy,sw,q in ((1,1,0),(-1,1,1),(-1,-1,2),(1,-1,3)) for t in [pi/2*q+pi/2*i/6 for i in range(7)]];c=(sum(a for a,_ in o)/len(o),9.46);k=len(o);v=[on(a,b,-.004) for a,b in o]+[on(a,b,.0014) for a,b in o]+[on(c[0]+(a-c[0])*.985,c[1]+(b-c[1])*.965,.0022) for a,b in o]+[on(*c,.0022)]
            geo('Schalterfeld',v,[(r*k+i,r*k+(i+1)%k,(r+1)*k+(i+1)%k,(r+1)*k+i) for r in (0,1) for i in range(k)]+[(2*k+i,2*k+(i+1)%k,3*k) for i in range(k)],'E Piano',True,align=True);pipe([on(a,b,.0008) for a,b in o],.0009,'E Silber',5,True)
            def rocker(ya,ub,L=.036,w=.30,sign=True):
                P=[(-.5,.0016),(-.47,.0034),(-.2,.0040),(.12,.0052),(.34,.0078),(.44,.0080),(.49,.0064),(.5,.0016)];rows=[]
                for t,h in P:rows.append([on(ya+t*L,ub+x*w,z) for x,z in ((-.5,.0016),(-.48,h*.88),(-.43,h),(0,h*.97),(.43,h),(.48,h*.88),(.5,.0016))])
                grid('Wippe',rows,'E Silber' if L>.02 else 'E Innenkunststoff',True,False,flip=s>0)
                pipe([on(ya+.462*L,ub+x*w,.0078) for x in np.linspace(-.40,.40,7)],.0006,'E Silber',5)
                if sign:
                    q=[(-.006,-.06),(.000,-.06),(.0025,-.03),(.0025,.06),(-.006,.06)];pipe([on(ya-.004+a,ub+b,.0047) for a,b in q],.00022,'E Dunkel',4,True)
            if s<0:
                for ya in (.212,.258):
                    for ub in (9.27,9.65):rocker(ya,ub)
                # child lock, then the round mirror control
                rocker(.170,9.46,.016,.34,False);a=on(.310,9.46,.0015);b=on(.310,9.46,.0085);beam(a,b,.0105,'E Innenkunststoff',28);g=(b-a).normalized();anbau.ring(b,g,.0098,.0007,'E Silber',32,6);anbau.disc(b+g*.0003,g,.0092,'E Piano',32)
                for ub in (9.24,9.68):rocker(.146,ub,.012,.22,False)
            else:rocker(.275,9.46,.040,.36)
        # bright line on the front edge of the armrest, lying on the leather
        pipe([on(y,10.02,.0008) for y in np.linspace(.405,-.058,36)],.0026,'E Silber',8)
        # rim of the door pocket, rising towards the front
        pipe([on(y,13.05+.95*(1-fl.step(.22,.60,y)),.002) for y in np.linspace(.66,-.22,44)],.0095,'E Leder glatt',10)
        tri=[(.455,.965),(.74,.93),(.74,1.00),(.60,1.045),(.50,1.075),(.465,1.075)];solid('Hochtoener',[(s*(.752 if z<1.0 else .742),y,z) for y,z in tri],(s*.02,0,0),'E Innenkunststoff',.006,3)
        # fine grille of the tweeter on the mirror triangle
        o=smooth([(.505,.992),(.600,.985),(.612,.996),(.598,1.016),(.520,1.056),(.500,1.050),(.494,1.020)],5,True);x=s*.7405;k=len(o);geo('Lautsprecher',[(x,y,z) for y,z in o]+[(x-s*.0022,.545+(y-.545)*.95,1.018+(z-1.018)*.95) for y,z in o],[(i,(i+1)%k,(i+1)%k+k,i+k) for i in range(k)]+[tuple(range(k,2*k))],'E Lautsprecher' if LITE else 'E Innenkunststoff',False,align=True)
        if not LITE:
            q=[(y,z) for y in np.arange(.49,.62,.0042) for z in np.arange(.98,1.06,.0042) if inside(y,z,[(.545+(a-.545)*.90,1.018+(b-1.018)*.88) for a,b in o])];geo('Loecher',[(x-s*.0026,y+.0013*cos(t),z+.0013*sin(t)) for y,z in q for t in (0,pi/2,pi,3*pi/2)],[tuple(range(4*i,4*i+4)) for i in range(len(q))],'E Dunkel',False,flip=s>0)
def cushion(rows,m,flip=False,close=True,name='Polster'):return grid(name,rows,m,True,close,flip=flip)
def sq(t,e):return abs(t)**e*(1 if t>0 else -1)
def sheet(f,ts,lo,hi,m,lift=.005,n=13,flip=False,name='Bezug'):
    """A sewn panel on a surface f(x,t,height). Its edges dip into the seam."""
    R=[];k=len(ts)
    for i,t in enumerate(ts):
        end=min(1,.15+min(i,k-1-i)/2.);R.append([f(lo(t)+(hi(t)-lo(t))*(.5-.5*cos(pi*j/(n-1))),t,.0012+lift*end*min(1,sin(pi*j/(n-1))*2.2)**.6) for j in range(n)])
    return grid(name,R,m,True,False,flip=flip)
# A backrest as in the photograph of the rear seats, in metres from its middle and parts of its height:
# a panel with a pointed arch, a leather band around it that ends in a tip on both sides, red wedges below.
INNER=[(.155,.452),(.139,.540),(.126,.605),(.109,.675),(.092,.726),(.074,.751),(0,.752)]
OUTER=[(.158,.450),(.173,.530),(.185,.610),(.172,.668),(.139,.778),(.119,.822),(.095,.838),(0,.839)]
WING=[(0,.150),(.10,.158),(.42,.164),(.55,.185),(.68,.207),(.78,.206),(.90,.186),(.955,.163),(1,.150)]
def arch(pts,n=61,r=.030):
    """Right half of an outline -> the whole one, evenly spaced, corners rounded."""
    p=np.array(pts+[(-x,t) for x,t in pts[-2::-1]])*(1,.58);d=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))];u=np.linspace(0,d[-1],601);q=np.stack([np.interp(u,d,p[:,k]) for k in (0,1)],1)
    w=max(1,int(r/(d[-1]/600)/2));pad=np.concatenate((2*q[:1]-q[w:0:-1],q,2*q[-1:]-q[-2:-w-2:-1]));c=np.hanning(2*w+3)[1:-1];q=np.stack([np.convolve(pad[:,k],c/c.sum(),'valid') for k in (0,1)],1)
    return np.stack([np.interp(np.linspace(0,600,n),np.arange(601),q[:,k]) for k in (0,1)],1)/(1,.58)
def band(f,a,b,m,lift=.004,n=8):
    """Sewn strip between two outlines with the same number of points."""
    R=[];k=len(a)
    for i in range(k):
        end=min(1,.1+min(i,k-1-i)/2.);R.append([f(*(a[i]+(b[i]-a[i])*(.5-.5*cos(pi*j/(n-1)))),.0012+lift*end*min(1,sin(pi*j/(n-1))*2.2)**.6) for j in range(n)])
    return grid('Bezug',R,m,True,False,flip=False)
def backrest(f,top=.965):
    """Covers one backrest. f(x,t,height) is its surface."""
    w=lambda t:ip(WING,t);T=lambda a,b,n:list(np.linspace(a,b,n));I,O=arch(INNER),arch(OUTER);half=I[:31];c=lambda t:.127 if t<.60 else ip([(q[1],q[0]) for q in half if q[1]>.58 and q[0]<.1275]+[(.7521,half[-4][0])],t)
    sheet(f,T(.03,.748,30),lambda t:-c(t)+.001,lambda t:c(t)-.001,'E Mikrofaser',.006)
    band(f,I+(O-I)*.02,O-(O-I)*.03,'E Leder glatt')
    for s in (-1,1):
        tip=ip([(.03,.151),(.20,.156),(.40,.158),(.45,.156),(.54,.1385),(.60,.1285)],.03);g=lambda t:ip([(.03,.147),(.20,.153),(.40,.1565),(.455,.1525),(.54,.1385),(.60,.1285)],t)
        a=lambda t:s*.1285;b=lambda t:s*max(.1287,g(t)-.001);sheet(f,T(.03,.598,18),*((a,b) if s>0 else (b,a)),'E Rotleder',.004,7)
        pipe([f(s*w(t),t,.0030) for t in T(.02,top,40)],.0024,'E Naht schwarz',6)
    # the cover outside the band, up to the piping at the edge
    edge=np.array([(w(t),t) for t in T(.452,.955,40)]+[(0,.962)]);E_=arch([tuple(q) for q in edge],61,.020);band(f,O+(E_-O)*.03,E_-(E_-O)*.02,'E Mikrofaser',.004,9)
    stitch([f(x*.985,t-.004,.0060) for x,t in arch(INNER,161)[14:-14]]);stitch([f(x*.985,t-.004,.0060) for x,t in arch(OUTER,181)[8:-8]])
    for t,q in ((.10,.066),(.335,.060),(.565,.054)):slot(f,0,t,q,.0085/.6)
def slot(f,x,t,w,d):
    """Sewn groove: a narrow lens with red stitches around it."""
    loop=[f(x+a*w,t+b*d,.0078) for a,b in [(q,1) for q in np.linspace(-.96,.96,9)]+[(1,.5),(1,-.5)]+[(q,-1) for q in np.linspace(.96,-.96,9)]+[(-1,-.5),(-1,.5)]];stitch(loop+[loop[0]]);pipe([f(x+a*w,t,.0070) for a in np.linspace(-.95,.95,9)],.0016,'E Naht schwarz',5)
def seat(cx,y0,z0,front=True,tip=.02):
    """Front seat: slim backrest with side bolsters, separate head restraint, long cushion. y0: hip line, z0: top of cushion."""
    group('Cockpit');H=.64;lean=.38;w=lambda t:ip([(0,.212),(.12,.232),(.45,.238),(.70,.224),(.86,.186),(.95,.150),(1,.120)],t);b=lambda t:ip([(0,.040),(.18,.078),(.45,.074),(.70,.034),(.88,.006),(1,0)],t)
    def face(x,t,o=0.):
        f=min(1,abs(x)/w(t));y=b(t)*fl.step(.56,.86,f)-.060*max(0,(f-.88)/.12)**2+.016*sin(pi*min(1,t*1.5))-.045*max(0,(t-.93)/.07)**2;return Vector((cx+x,y0-.005-t*H*lean+y+o*.94,z0-.02+t*H+o*.34))
    fs=np.r_[np.linspace(-1,-.86,6),np.linspace(-.82,.82,23),np.linspace(.86,1,6)]
    def ring_(t):
        W=w(t);a=[face(f*W,t) for f in fs];y=y0-.095-t*H*lean;return a+[Vector((cx+q*W,y+d,z0-.02+t*H-.01)) for q,d in ((1,.012),(.97,-.012),(.86,-.026),(.45,-.034),(0,-.036),(-.45,-.034),(-.86,-.026),(-.97,-.012),(-1,.012))]
    T=np.r_[np.linspace(0,.9,24),np.linspace(.92,1,6)];R=[ring_(t) for t in T];cushion(R,'E Leder',False)
    for r,f in ((R[0],True),(R[-1],False)):geo('Kappe',r,[tuple(range(len(r)))],'E Leder',True,flip=f)
    fit=lambda t:min(1,w(t)*.84/ip(WING,t));backrest(lambda x,t,o=0.:face(x*fit(t),t,o),.945)
    for s in (-1,1):stitch([face(s*w(t)*.885,t,.0012) for t in np.linspace(.05,.90,120)])
    # cushion: the middle runs over the front edge, the bolsters stand beside it
    L=.60;W=lambda t:ip([(0,.222),(.5,.246),(.86,.244),(1,.225)],t)
    def base(x,t,o=0.):
        f=min(1,abs(x)/W(t));e=max(0,(t-.90)/.10);z=.052*fl.step(.62,.88,f)*ip([(0,.5),(.35,1),(.85,.75),(1,.3)],t)-.050*max(0,(f-.90)/.10)**2;return Vector((cx+x,y0-.12+t*(L+.06)+o*.2*e,z0+.004+(.018+tip)*t**2.2-.055*e**2.2+z+o))
    gs=np.r_[np.linspace(-1,-.88,6),np.linspace(-.84,.84,21),np.linspace(.88,1,6)]
    def slab(t):q=W(t);a=[base(f*q,t) for f in gs];y=a[16].y-.004;z=z0-.115+.02*t;return a+[Vector((cx+k*q,y,z+d)) for k,d in ((1,.01),(.93,-.012),(0,-.016),(-.93,-.012),(-1,.01))]
    R=[slab(t) for t in np.r_[np.linspace(0,.9,20),np.linspace(.92,1,6)]];cushion(R,'E Leder',True)
    for r,f in ((R[0],False),(R[-1],True)):geo('Kappe',r,[tuple(range(len(r)))],'E Leder',True,flip=f)
    k=lambda t:W(t)*.655;sheet(base,list(np.linspace(.10,.985,26)),lambda t:-k(t),k,'E Mikrofaser',.005,15,True)
    for t in (.30,.50,.70,.88):slot(base,0,t,.125,.014)
    for s in (-1,1):pipe([base(s*(k(t)+.002),t,.001) for t in np.linspace(.10,.985,30)],.0020,'E Naht schwarz',6);stitch([base(s*W(t)*.90,t,.0015) for t in np.linspace(.10,.95,110)])
    q,u_=face(0,.795,.007),(face(0,.83)-face(0,.76)).normalized();r_=Vector((1,0,0));n=u_.cross(r_);n=n if n.y>0 else -n;r_=Vector((-1,0,0));M=Matrix((r_,-n,u_)).transposed().to_4x4();M.translation=q;o=rbox((0,0,0),(.050,.0032,.0165),.005,'E Silber');o.matrix_world=M;caption('AMG',q+n*.0022,.0115,'E Dunkel',(tuple(r_),tuple(u_),tuple(n)),1.3,0)
    headrest(cx,y0-.055-H*lean+.020,z0+H+.048,lean,.122,.092)
    box((cx,y0+.14,z0-.165),(.40,.44,.09),'E Innenkunststoff',.02)
    for s in (-1,1):box((cx+s*.235,y0+.12,z0-.105),(.022,.40,.075),'E Innenkunststoff',.008);rod((cx+s*.2475,y0+.20,z0-.095),(cx+s*.2475,y0+.08,z0-.095),(.005,.014),'E Silber',.002)
def headrest(cx,y,z,lean=.3,w=.135,h=.098,posts=True,taper=.10,soft=4.2):
    """Soft block that is wider at the bottom, with a seam around its front."""
    n=36;rows=[]
    for t in np.linspace(-1,1,17):
        k=max(.02,1-abs(t)**(soft if t>0 else 4.2))**.5;wide=w*(1-taper*(t+1)/2);a_=.80 if posts or t<0 or soft>4 else .60;rows.append([Vector((cx+wide*(a_+(1-a_)*k)*sq(cos(a),.5),y-lean*.35*t*h+.052*k*sq(sin(a),.62)+(.010*(1-cos(a)**2)*k if sin(a)>0 else 0),z+h*t)) for a in [2*pi*i/n for i in range(n)]])
    grid('Kopfstuetze',rows,'E Leder glatt',True,True,flip=True)
    for r,f in ((rows[0],True),(rows[-1],False)):geo('Kappe',r,[tuple(range(n))],'E Leder glatt',True,flip=f)
    pipe([rows[i][j] for i,j in [(i,3) for i in range(1,16)]+[(15,j) for j in range(4,16)]+[(i,15) for i in range(15,0,-1)]+[(1,j) for j in range(14,2,-1)]],.0013,'E Naht schwarz',5)
    if posts:
        for s in (-1,1):beam((cx+s*.06,y+.01,z-h-.07),(cx+s*.06,y+.004,z-h*.8),.0065,'E Chrom',10)
def rear():
    """Rear bench after the photograph: two contoured seats, the folding armrest between them, red belts."""
    group('Cockpit');y0,z0=-1.13,.60;C=.355;xs=np.unique(np.r_[-.80,-.765,-.73,np.linspace(-.70,.70,71),.73,.765,.80,[s*q for s in (-1,1) for q in (.140,.146,.152,.158,.552,.558,.566,.574)]]);H=.56
    wing=lambda t:ip(WING,t)+.004
    def lob(x,t):
        a=abs(x);f=(a-C)/wing(t);return .034*np.exp(-(f/.80)**4)-.022*np.exp(-((f)/.55)**2)*.6-.014*np.exp(-((abs(f)-1.02)/.05)**2)+.048*fl.step(.57,.70,a)+.010*(a<.145)
    def bk(x,t,o=0.):
        q=np.clip(t,0,1);return Vector((x,y0-.10-.245*t+lob(x,q)*sin(pi*min(1,.20+q*.9))**.4-.030*max(0,(t-.94)/.06)**2+o*.92,z0+.02+H*t-.012*max(0,(t-.94)/.06)+o*.38))
    grid('Lehne',[[bk(x,t) for x in xs] for t in np.r_[np.linspace(-.12,.92,30),np.linspace(.94,1,5)]],'E Leder',True,False,flip=False)
    zt=z0+.02+H-.012;grid('Ablage',[[(x,y,z) for x in np.linspace(-.66,.66,9)] for y,z in ((y0-.372,zt),(y0-.40,zt+.002),(y0-.46,1.118),(y0-.62,1.095),(y0-.86,1.075))],'E Himmel',True,False,flip=False)
    def st(x,t,o=0.):
        a=abs(x);z=.046*(1-t**7)-.012*np.exp(-((a-.150)/.012)**2)+.016*np.exp(-((a-C-.01)/.17)**4)*0+.020*fl.step(.55,.66,a);return Vector((x,y0-.13+.665*t,z0-.085+z+.078*t-.12*max(0,(t-.9)/.1)**2+o))
    grid('Sitzbank',[[st(x,t) for x in xs] for t in np.r_[np.linspace(0,.9,16),np.linspace(.92,1,6)]],'E Leder',True,False,flip=True);box((0,y0+.225,.42),(1.34,.52,.24),'E Teppich',.02)
    for s in (-1,1):
        c=s*C;backrest(lambda x,t,o=0.:bk(c+x,t,o))
        k=lambda t:.172-.018*t;sheet(lambda x,t,o=0.:st(c+x,t,o),list(np.linspace(.17,.93,20)),lambda t:-k(t),k,'E Mikrofaser',.005,13,True)
        for t in (.30,.50,.70):slot(lambda x,t,o=0.:st(c+x,t,o),0,t,.118,.013)
        # covers of the child seat anchors
        for d in (-.128,.128):p=Vector((c+d,y0-.072,z0+.030));box(p,(.040,.018,.052),'E Innenkunststoff',.004,(.41,0,0));box(p+Vector((0,.0105,.004)),(.013,.0015,.013),'E Symbol',.002,(.41,0,0));box(p+Vector((0,.0116,.005)),(.0095,.0015,.0095),'E Innenkunststoff',.001,(.41,0,0))
        headrest(c,y0-.345,z0+.02+H+.066,.25,.116,.082,False,.20,2.4)
        box((s*.585,y0-.335,zt+.008),(.090,.060,.022),'E Innenkunststoff',.008)
    headrest(0,y0-.318,z0+.02+H+.018,.25,.104,.056,False)
    stitch([(x,y0-.318+.0515+.25*.35*.056*.72,z0+.02+H+.018-.0405) for x in np.linspace(-.080,.080,30)])
    # armrest in the middle: flat panels with joints
    for t in (.115,.565,.600,.815):pipe([bk(x,t,.0012) for x in np.linspace(-.142,.142,9)],.0019,'E Naht schwarz',5)
    for s in (-1,1):pipe([bk(s*.146,t,.0010) for t in np.linspace(.0,.97,24)],.0024,'E Naht schwarz',6);stitch([bk(s*.5615,t,.010) for t in np.linspace(.05,.55,60)])
    for x0,x1 in ((-.560,-.568),(-.178,-.120),(.560,.568)):
        side=abs(x0)>.3;f=lambda t,d:bk(x0+(x1-x0)*(1-t)+d,t)+Vector((0,.016+.010*(not side),.006));rows=[[f(t,d) for d in (-.0245,-.012,0,.012,.0245)] for t in np.linspace(.0,1,18)];grid('Gurt',rows,'E Gurt',True,False,flip=False)
        q=f(.30,0);dn=(f(.20,0)-f(.40,0)).normalized();nr=Vector((1,0,0)).cross(dn).normalized();nr=nr if nr.y>0 else -nr;L=math.atan2(-(-dn).y,(-dn).z);at=lambda a,b,h:q+Vector((a,0,0))+dn*b+nr*h
        box(at(0,0,.006),(.080,.014,.020),'E Innenkunststoff',.006,(L,0,0));box(at(0,.014,.006),(.034,.012,.018),'E Innenkunststoff',.004,(L,0,0))
        for a in (-.0100,.0100):box(at(a,.040,.006),(.0055,.003,.036),'E Chrom',.001,(L,0,0))
        for h in (.026,.0555):box(at(0,h,.006),(.0255,.003,.0065),'E Chrom',.001,(L,0,0))
    for x in (-.165,.135):box((x,y0+.01,z0+.012),(.022,.034,.050),'E Innenkunststoff',.007);box((x,y0+.012,z0+.036),(.016,.026,.010),'E Gurt',.003)
def cell():
    """Floor, bulkhead, pedals."""
    group('Cockpit');grid('Teppich',[[(x*w,y,z) for x in np.linspace(-1,1,9)] for y,z,w in ((-1.1,.30,.8),(-.5,.285,.8),(.1,.28,.8),(.50,.275,.79),(.70,.33,.74),(.86,.47,.68),(.90,.70,.66),(.90,.90,.64))],'E Teppich',True,False,flip=True)
    for s in (-1,1):grid('Seitenwand',[[(s*w,y,z) for z in (.27,.34,.60,h)] for y,w,h in ((-1.4,.78,.9),(-.3,.80,.95),(.5,.79,.95),(.74,.72,.92),(.91,.65,.90))],'E Teppich',True,False,flip=s>0);box((s*.765,-.3,.325),(.07,1.9,.05),'E Innenkunststoff',.012);box((s*.705,.10,.353),(.05,.42,.004),'E Silber',.0015);caption('Mercedes-Benz',(s*.705,.10,.3556),.026,'E Innenkunststoff',((0,-s,0),(s,0,0),(0,0,1)),1.2,3)
    def pedal(c,w,h,lean,nx,nz):
        M=Matrix.Translation(Vector(c))@Matrix.Rotation(lean,4,'X');o=rbox((0,0,0),(w,.010,h),.010,'E Pedal');o.matrix_world=M
        for i in range(nx):
            for j in range(nz):
                q=M@Vector(((i-(nx-1)/2)*w/(nx+.3)+(0.25*w/nx if j%2 else 0)*.6,-.0052,(j-(nz-1)/2)*h/(nz+.4)));n=(M.to_3x3()@Vector((0,-1,0)));beam(q-n*.001,q+n*.0011,.0038,'E Gummi',10)
        beam(M@Vector((0,.01,h*.3)),M@Vector((0,.16,h*.3+.20)),.011,'E Innenkunststoff',8)
    pedal((-.347,.760,.541),.105,.062,math.radians(-34),7,4);pedal((-.232,.750,.501),.052,.165,math.radians(-36),3,9);box((-.565,.70,.43),(.09,.015,.24),'E Innenkunststoff',.004,(math.radians(-38),0,0))
    for s in (-1,1):
        box((s*.125,-.22,.55),(.018,.03,.10),'E Innenkunststoff',.005,(.25,0,0));box((s*.125,-.205,.605),(.020,.028,.030),'E Gurt',.005,(.25,0,0))
        rows=[[(s*(.690+.012*min(1,t*2.4)),-.345-.012*t+d,1.215-.62*t) for d in (-.024,0,.024)] for t in np.linspace(0,1,8)];grid('Gurt vorn',rows,'E Gurt',True,False,flip=s>0);box((s*.698,-.345,1.220),(.025,.070,.045),'E Innenkunststoff',.008,(0,-s*.5,0));box((s*.700,-.350,.98),(.014,.062,.018),'E Innenkunststoff',.004);box((s*.698,-.350,.95),(.005,.022,.035),'E Chrom',.002)
def mirror_inside():
    group('Cockpit');c=Vector((0,.135,1.322));r=math.radians(6);rbox(c,(.252,.020,.070),.016,'E Piano',(r,0,0));R=[]
    for y,w,lo,hi in ((.150,.030,1.318,1.340),(.158,.060,1.306,1.352),(.185,.094,1.302,1.368),(.235,.104,1.300,1.366),(.290,.102,1.299,1.338),(.340,.092,1.296,1.312),(.352,.070,1.297,1.305)):
        R.append([(w*(1 if t>0 else -1)*abs(t)**.35,y,(lo+hi)/2+(hi-lo)/2*(1 if q>0 else -1)*abs(q)**.45) for t,q in [(cos(2*pi*i/24),sin(2*pi*i/24)) for i in range(24)]])
    grid('Sensorgehaeuse',R,'E Innenkunststoff',True,True,flip=True);geo('Kappe',R[0],[tuple(range(24))],'E Innenkunststoff',True)
    for s in (-1,1):
        for i in range(7):rod((s*(.101-.002*abs(i-3)),.196+i*.011,1.318),(s*(.103-.002*abs(i-3)),.200+i*.011,1.340),(.003,.004),'E Dunkel',.001)
    o=bulb((0,.16,1.285),(.055,.035,.018),'E Innenkunststoff',8,20)
    screen('Spiegelglas',c,.241,.060,r,.0108,'E Spiegel');group('Cockpit')
    # roof console with lights, sun visors, grab handles
    r_=math.radians(-17);box((0,.030,1.392),(.20,.11,.018),'E Innenkunststoff',.007,(r_,0,0));[(box((s*.060,.034,1.3805),(.034,.024,.004),'E Lautsprecher',.0018,(r_,0,0)),box((s*.060,.006,1.3890),(.030,.010,.004),'E Piano',.0015,(r_,0,0))) for s in (-1,1)];box((0,.036,1.3800),(.026,.014,.005),'E Warnrot',.002,(r_,0,0));box((0,.010,1.3880),(.052,.016,.004),'E Piano',.002,(r_,0,0))
    M=Matrix.Translation(Vector((0,.030,1.3825)))@Matrix.Rotation(r_,4,'X');pipe([M@Vector((.098*(1 if c_>0 else -1)*abs(c_)**.3,.053*(1 if s_>0 else -1)*abs(s_)**.3,0)) for c_,s_ in [(cos(2*pi*i/48),sin(2*pi*i/48)) for i in range(48)]],.0016,'E Silber',5,True)
    for s in (-1,1):box((s*.36,.060,1.380),(.36,.140,.012),'E Himmel',.006,(math.radians(-19),math.radians(s*4),0))
    for s in (-1,1):
        for y in (-.02,-.95):pipe([(s*(.60-.020*sin(pi*t)),y-.19*t,1.325-.014*sin(pi*t)) for t in np.linspace(0,1,12)],.008,'E Innenkunststoff',8)
def lining(skins):
    """Pillars and headliner: the glasshouse itself, moved inwards, with the window openings."""
    import bau
    q=skins.all;c=q.V[q.F].mean(1);glass=np.isin(skins.tag,[teile.I[n] for n in ('glas_v','glas_h','glas_q','scheibe','heckscheibe')]);m=(c[:,2]>.985)&(c[:,1]<.86)&(c[:,1]>-2.02)&~glass
    bonnet=(c[:,1]>.55)&(c[:,2]<1.02+.0*c[:,0]);p=teile.sub(q,m&~bonnet);p=teile.thin(p,.22);d=np.where(p.V[:,2]>1.30,np.interp(p.V[:,1],[-.1,.1],[.024,.013]),.030);p.V=p.V-p.N*d[:,None]
    bau.emit_raw('Cockpit','E Himmel',p.V,-p.N,p.F[:,::-1])
    for t,dep in (('glas_v',.034),('glas_h',.034),('glas_q',.034),('scheibe',.024),('heckscheibe',.026)):
        g=teile.thin(skins.get(t),.3);r=teile.reveal(g,dep,taper=-.010);bau.emit_raw('Cockpit','E Himmel' if t!='scheibe' else 'E Innenkunststoff',r.V,r.N,r.F)
# ---------- windscreen and the two wipers ----------
# Pane coordinates: x across, s along the slope of the glass. Same numbers in windscreen.gdshader.
BASE=Vector((0.,.86,1.035));UP=(Vector((0.,.17,1.405))-BASE).normalized()
PIVOT=((-.545,-.030,.115,.715),(.045,-.045,.10,.660));PARK,SWEEP=math.radians(86),math.radians(96);STATES=14
GRID=[]
def pane(x,s,up):
    """A point on the glass, from a fine net that is laid on the surface once."""
    if not GRID:
        xs,ss=np.linspace(-1.02,1.02,137),np.linspace(-.10,.86,65);X,S=np.meshgrid(xs,ss,indexing='ij');p=np.stack((X,BASE.y+UP.y*S,BASE.z+UP.z*S),-1).reshape(-1,3);p,n=fl.settle(fl.body,p,7);GRID.append((xs,ss,np.concatenate((p,n),1).reshape(137,65,6)))
    xs,ss,G=GRID[0];u=min(max((x-xs[0])/(xs[1]-xs[0]),0),135.999);v=min(max((s-ss[0])/(ss[1]-ss[0]),0),63.999);i,j=int(u),int(v);a,b=u-i,v-j
    q=(G[i,j]*(1-a)+G[i+1,j]*a)*(1-b)+(G[i,j+1]*(1-a)+G[i+1,j+1]*a)*b;return Vector(q[:3])+Vector(q[3:]).normalized()*up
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
    seat(-.381,-.225,.495,tip=.012);seat(.381,-.245,.500,tip=.030)
    rear();keep_inside();lining(skins)
