"""GT racing interior. Dimensions in millimetres measured from the steering hub.
+X right, +Z up, +depth towards the driver in the tangent frame of each panel.
The two body shells use distinct mount points and share the switch hardware.
"""
import math
from math import sin,cos,pi,sqrt
import bpy
from mathutils import Vector, Matrix
import meshlib as m
from meshlib import group, grid, solid, beam, geo, rod, pipe, bulb, box, caption, interp, points, material

WHEEL_PARTS=('Lenkrad','Schaltleuchten','Raddisplay','Emblem0','Emblem1','Emblem2','Emblem3')
STATION=('Instrumente','Bildschirm','Spiegelglas','Schaltpult','Schaltringe','Gurte')
MM=.001
U=Vector((1,0,0));V=Vector((0,0,1));N=Vector((0,-1,0))

def finishes():
    global T,EDGE,K,AL,STEEL,GRIP,SCREEN,PANEL,RED,BLUE,TEAL,IVORY,ORANGE,YELLOW,GLASS,LED,OK,LOOM,SUEDE,STRAP,WEB,LINE
    T=material('Twill 2x2','30343c',.38,.36,coat=.31,norm='carbon',texture='carbon_c',ns=.46)
    EDGE=material('Entformkante','0c1118',.22,.216,coat=.56)
    K=material('Maske','06080b',.05,.635)
    AL=material('CNC silber','c1c6cb',.89,.23,norm='metal',ns=.12)
    STEEL=material('Titan matt','505561',.76,.335,norm='metal',ns=.25)
    GRIP=material('Nappaleder','161a20',.02,.468,coat=.14,norm='metal',ns=.56)
    SUEDE=material('Flock','262932',.02,.882,norm='metal',ns=.54)
    SCREEN=material('Datenschirm','061228',.07,.26)
    PANEL=material('Instrumentenglas','040610',.26,.152,coat=.73)
    RED=material('Vermilion','ea1910',.29,.243,.173,.51)
    BLUE=material('Kobalt','057ee0',.53,.252,.14,.56)
    TEAL=material('Eisblau','54dae7',.23,.281,.37,.45)
    IVORY=material('Transferdruck','eaf1f3',.079,.36,.33)
    ORANGE=material('Papaya','ff6813',.22,.248,.42,.55)
    YELLOW=material('Gelbtaste','ffc20e',.24,.24,.35,.46)
    GLASS=material('Startsignal','04da9b',.24,.269,.34,.51)
    LED=material('Kontrollleuchte Amber','ff8124',.07,.244,3.)
    OK=material('Kontrollleuchte Gruen','33ff8a',.09,.24,2.4)
    LOOM=material('Spirale','191c1f',.09,.431,norm='metal',ns=.4)
    STRAP=material('Schlaufe','d31923',.0,.571,norm='metal',ns=.76)
    WEB=material('Fangnetz','144677',.04,.591,norm='metal',ns=.8)
    LINE=material('Garn','91a8ba',.16,.52)

class Plane:
    def __init__(self,p,yaw=0.,tilt=0.):
        self.p=Vector(p)
        self.u=Vector((cos(yaw),sin(yaw),0))
        self.v=Vector((-sin(yaw)*sin(tilt),cos(yaw)*sin(tilt),cos(tilt)))
        self.n=self.u.cross(self.v)
        self.axes=(self.u,self.v,self.n)
        self.rot=Matrix(self.axes).transposed().to_euler()
    def __call__(self,x,z,d=0.):
        return self.p+MM*(self.u*x+self.v*z+self.n*d)
    def block(self,x,z,d,w,h,b,ma,r=0.,steps=2):
        return box(self(x,z,d),(w*MM,h*MM,b*MM),ma,r*MM,self.rot,steps=steps)
    def face(self,coords,d,th,ma,bev=0,steps=2):
        return solid('Verbundplatte',[self(x,z,d) for x,z in coords],-self.n*th*MM,ma,bev*MM,steps)
    def cyl(self,x,z,a,b,r,ma,n=24,r2=None):
        return beam(self(x,z,a),self(x,z,b),MM*r,ma,n,None if r2 is None else MM*r2)
    def rim(self,x,z,d,r,t,ma,n=32,sides=6):
        return pipe([self(x+r*cos(a),z+r*sin(a),d) for a in points(0,2*pi,n+1)[:-1]],t*MM,ma,sides,True)
    def line(self,pts,r,ma,closed=False,n=7):
        return pipe([self(*p) for p in pts],MM*r,ma,n,closed)
    def print(self,text,x,z,d,size,ma,idx=2,scale=1.,extrude=0.):
        label=caption(text,self(x,z,d),size*MM,ma,self.axes,scale,idx)
        label.data.extrude=extrude*MM
        label.data.resolution_u=2
        return label
    def bolt(self,x,z,d,r=2.3):
        self.cyl(x,z,d-.47,d+.69,r*1.14,STEEL,14)
        self.cyl(x,z,d+.69,d+1.06,r,AL,12,r*.82)
        self.cyl(x,z,d+1.06,d+1.15,r*.53,K,6)
    def quad(self,name,x,z,d,w,h):
        group(name)
        geo(name,[self(x+i*w*.5,z+j*h*.5,d) for i,j in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(0,1,2,3)],SCREEN,uv=[(0,0),(1,0),(1,1),(0,1)])

def curve(path,n):
    keys=[[(j,p[i]) for j,p in enumerate(path)] for i in range(len(path[0]))]
    return [tuple(interp(k,t) for k in keys) for t in points(0,len(path)-1,n)]

def button(f,x,z,c,label,side,quiet=False):
    f.cyl(x,z,10.6,13.4,12.7,EDGE,32,12.55)
    f.cyl(x,z,13.45,14.4,12.17,STEEL if quiet else c,32,11.91)
    f.rim(x,z,14.2,10.47,1.3,STEEL if quiet else c)
    f.cyl(x,z,14.46,15,8.52,K,32)
    f.cyl(x,z,14.88,17.35,6.45,c,28,5.97)
    f.cyl(x,z,17.35,17.63,5.97,c,28,5.05)
    if label:
        w=3.12*len(label)+4.
        px=x-side*(9.6+w*.5)
        dz=6.9 if label in ('DRINK','START') else -6.93
        f.block(px,z+dz,11.59,w,5.84,.39,c if not quiet else K,.15,1)
        f.print(label,px,z+dz,11.9,5.44,K if not quiet else IVORY,2,.93)

def knob(f,x,z,c,angle,title,scale=1.):
    start=tuple(bpy.context.scene.objects) if scale!=1. else ()
    f.cyl(x,z,10.1,13.,21.2,K,36)
    f.cyl(x,z,13.,14.1,18.3,STEEL,32)
    f.cyl(x,z,14.1,14.6,17.57,EDGE,32)
    for j in range(-5,6):
        t=j*.438
        a=f(x+18.74*sin(t),z+18.74*cos(t),13.56)
        b=f(x+20.51*sin(t),z+20.51*cos(t),13.56)
        rod(a,b,(.00071,.00082),IVORY if j else YELLOW)
    f.cyl(x,z,14.7,20.11,14.98,c,36,15.95)
    f.cyl(x,z,20.11,24.45,15.98,c,36,15.76)
    f.cyl(x,z,24.45,25.72,15.76,c,36,14.)
    for j in range(24):
        t=j*pi/12
        f.cyl(x+15.42*sin(t),z+15.42*cos(t),19.6,24.,.764,c,5)
    u=Vector((cos(angle),-sin(angle)))
    v=Vector((sin(angle),cos(angle)))
    def uv(a,b):
        pos=u*a+v*b
        return (x+pos.x,z+pos.y)
    f.face([uv(a,b) for a,b in [(-5,-14),(-6,-8),(-4.3,9),(0,16),(4.3,9),(6,-8),(5,-14)]],31.2,7.3,c,1.64)
    f.face([uv(a,b) for a,b in [(-.78,4.),(-.78,11.),(0,13.),(.78,11.),(.78,4.)]],31.38,.58,IVORY if c!=AL else K,.14)
    if title:f.print(title,x,z-20.34,13.55,5.8,IVORY,2)
    if start:
        centre=f(x,z,11.3)
        prior=set(start)
        for obj in bpy.context.scene.objects:
            if obj not in prior:
                obj.location=centre+(obj.location-centre)*scale
                obj.scale*=scale

def yoke(hub,proto):
    f=Plane(hub)
    group('Lenkrad')
    # Machined support under a laminated faceplate. The two sides have actual
    # finger clearances between the centre plate, paddles, grips and spokes.
    half=curve([(0,56),(21,53),(41,54),(62,62),(83,80),(96,87),(111,86),(122,79),(122,66),(111,55),(99,49),(95,34),(92,5),(94,-19),(99,-50),(106,-72),(101,-81),(83,-78),(54,-76),(21,-76),(0,-76)],48)
    poly=half+[(-x,y) for x,y in half[-2:0:-1]]
    f.face(poly,6,26,EDGE,3.8,3)
    f.face(poly,9.,5.3,AL,1.52,3)
    f.face([(x*.978,z*.971)for x,z in poly],11.34,3,T,1.06,2)
    f.cyl(0,0,-18,-47,51,STEEL,40,47)
    f.cyl(0,0,-46,-60,46,AL,36,43)
    f.cyl(0,0,-61,-74,42,K,32)
    for s in (-1,1):
        p=[(s*x,z) for x,z in [(82,32),(111,28),(132,30),(148,43),(162,37),(160,-18),(130,-5),(113,2),(88,0)]]
        f.face(p,3.,22.,GRIP,4.,3)
        f.face([(s*x,z)for x,z in [(88,75),(119,78),(145,56),(137,-36),(109,-69),(94,-55),(105,-27),(106,37)]],-28.,6.5,T,2.4)
        f.print('+' if s>0 else '−',s*122,49,-27,20.,IVORY,2)
        for k in range(3):f.bolt(s*116,(-21+12*k),-27.,2.34)
        f.line([(s*x,z,-6) for x,z in [(82,65),(112,75),(131,67),(152,34),(155,-42),(132,-70),(93,-72)]],10.75,EDGE,False,12)
        # Compound curves with variable thickness and two thumb pockets.
        prof=curve([(97,73,-4,10),(118,73,-3,13),(136,62,0,15),(148,45,2,17.4),(153,25,4,18),(151,11,5,21),(151,-4,6,22),(155,-25,4,19.5),(151,-46,3,18.3),(141,-64,2,17.4),(125,-75,0,14.4),(102,-72,-2,10.5),(91,-70,-3,8.8)],46)
        rings=[]
        for i,(x,z,d,r) in enumerate(prof):
            a=prof[max(0,i-1)];b=prof[min(len(prof)-1,i+1)]
            tangent=(f(s*b[0],b[1],b[2])-f(s*a[0],a[1],a[2])).normalized()
            across=tangent.cross(f.n).normalized()
            rings.append([f(s*x,z,d)+MM*r*(across*cos(t)*.95+f.n*sin(t)*1.098) for t in points(0,2*pi,21)[:-1]])
        grid('Lederbezug',rings,GRIP,True,True)
        stitch=[f(s*(x-6),z,d+r*1.03) for x,z,d,r in prof[4:-4]]
        for k,(a,b) in enumerate(zip(stitch,stitch[1:])):
            beam(a,b.lerp(a,.32),.00059,STEEL if k%2 else LINE,5)
        for x,z in [(101,46),(106,-67),(61,48),(60,-43)]:f.bolt(s*x,z,11.38,1.86)
        side=[(112,71,TEAL,'',False),(92,56,RED,'PIT',False),(79,31,GLASS,'START',False),(79,5,IVORY,'WIP',False),(82,-21,TEAL,'WASH',False),(90,-47,EDGE,'REV',True)] if s==1 else [(112,71,YELLOW,'',False),(92,56,IVORY,'HIGH',False),(79,31,ORANGE,'DRINK',False),(79,5,IVORY,'PACE',False),(82,-21,TEAL,'CLEAR',False),(90,-47,EDGE,'BRIGHT',True)]
        for x,z,col,label,quiet in side:button(f,s*x,z,col,label,s,quiet)
    knob(f,-41.,18.,BLUE,-1.23,'BIAS')
    knob(f,41.,18.,RED,2.16,'MAP')
    knob(f,0.,29.,AL,1.178,'',.895)
    knob(f,0.,-10.6 if proto else -13.,EDGE,.48,'',.735 if proto else .861)
    for s in (-1,1):
        f.bolt(s*22,5,11.62,2.)
        f.print('–' if s<0 else '+',s*25,-14,11.95,9,IVORY)
    for i,(left,right,c) in enumerate([('VELA','GT',YELLOW),('ORSA','8',ORANGE),('KIRO','RS',TEAL),('VANTA','63',ORANGE)]):
        if (i==3)!=proto:continue
        group('Emblem'+str(i))
        f.print(left,-13.,-56.2,11.85,17.86,IVORY,0,1.41,.11)
        f.print(right,35.6,-56.2,11.85,18.49,c,0,1.51,.11)
        for j in range(3):
            x=-55-j*5
            f.face([(x,-61),(x+3.1,-61),(x+7.7,-51),(x+4.6,-51)],11.92,.74,c if j==0 else IVORY)
    if proto:
        # Keep the prototype's second timer. Narrow inset, clear of the dials.
        group('Lenkrad')
        f.block(0,-40.4,11.73,87,14.7,2.8,PANEL,1.3)
        f.quad('Raddisplay',0,-40.4,13.21,83,12.1)
    group('Schaltleuchten')
    for j in range(13):
        x=(j-6)*9.92857
        f.cyl(x,-69.1,11.6,12.55,2.17,GLASS if j<8 else (ORANGE if j<11 else RED),12,2.)
    group('Instrumente')
    f.cyl(0,0,-55,-188,37,LOOM,28,54)
    for j in range(7):
        f.cyl(0,0,-80-j*10,-83-j*10,44+j*1.8,GRIP,28)
    f.cyl(0,0,-64,-72,44,STEEL,28)

def vent(f,x,z,d,r):
    for dz,rel,ma in [(-14,1.22,EDGE),(-6,1.11,AL),(-3,1.037,STEEL),(0,1.,EDGE),(1,.962,K)]:
        f.cyl(x,z,d-25,d+dz,r*rel,ma,36)
    f.rim(x,z,d+1.5,r*.95,1.65,STEEL,40)
    for j in [-1,0,1]:
        f.block(x,z+j*r*.379,d+3,r*(1.71 if j else 1.86),r*.095,6,GRIP,1.)
    f.block(x,z,d+6.6,r*.73,r*.125,2.3,AL,.91)

def cluster(hub,proto):
    # The driver's pod and the camera repeater are separate, non-coplanar
    # screens. The brow is a swept carbon shell with a flocked dash top.
    o=Plane(hub)
    f=Plane(o(0,128 if proto else 121,-148),0,.124)
    group('Instrumente')
    f.block(0,-28,-57,308,178,107,T,22,4)
    f.block(0,0,-12,278,139,27,EDGE,10,3)
    f.block(0,0,2,238,129,8,PANEL,3.8,3)
    f.block(0,0,5.9,221,115,2.4,K,1.)
    for s in (-1,1):
        for j in [-1,1]:f.bolt(s*124,51*j,2.45,3.3)
        f.block(s*128,0,2,30,73,3,T,1.3)
        for i,k in enumerate(['PIT','PWR','OIL'] if s<0 else ['DIM','ACK','LOG']):
            y=23-i*23
            f.cyl(s*134,y,3.4,4.,2.46,RED if (i,s)==(0,-1) else STEEL,14)
            f.print(k,s*122,y,4.2,6.83,IVORY,3)
    f.print('R O T K A M M',0,62,7.,8.55,IVORY,2)
    f.print('M S   /   1 2',0,-62,7.,7.,LINE,2)
    f.quad('Bildschirm',0,0,7.36,213,109)
    group('Instrumente')
    # Elliptical brim, rounded lip and shadowed underside.
    arch=curve([(-165,-61),(-164,13),(-147,57),(-114,77),(-64,86),(0,89),(64,86),(114,77),(147,57),(164,13),(165,-61)],64)
    def brim(x,z,k,d):
        q=max(0,z*.0114)
        return f(x*k,z*k,d+q*28)
    rows=[]
    for k,d in [(.908,-83),(.931,1),(.947,16),(.96,19),(.99,18),(1.,13),(1.016,0),(1.024,-72),(1.04,-136)]:
        rows.append([brim(x,z,k,d) for x,z in arch])
    grid('Schattenseite',rows[:4],T,True,False,False)
    grid('Blendschutz',rows[3:],SUEDE,True,False,False)
    f.face([(x*.989,z*.989) for x,z in arch],-10,52,T,3.8,2)
    pipe([brim(x,z,.964,19) for x,z in arch],.0022,EDGE,8)
    pipe([brim(x,z,1.004,10) for x,z in arch],.00092,STEEL,6)
    rear=Plane(o(261 if proto else 275,121 if proto else 114,-146),-.352,.136)
    r=rear
    r.block(0,0,-18,221,148,34,T,10.5,4)
    r.block(0,0,-1,214,139,10,EDGE,4.3)
    r.block(0,0,4,202,124,3,PANEL,1.41)
    r.block(0,0,5.5,190,115,1.3,K,.51)
    for s in [-1,1]:
        for y in [-62,62]:r.bolt(s*101,y,4.43)
        for i in range(5):r.block(99*s,(2-i)*20.,5.73,5.,9.,1.4,STEEL,.6)
        rod(r(s*67,-53,-20),o(252+s*55,0,-238),(.016,.017),STEEL,.003)
        r.face([(101*s,38),(108*s,39),(108*s,72),(101*s,72)],31.,45.,EDGE,2.)
    r.block(0,73,9,224,5,72,T,2.)
    r.block(0,70.6,12,212,1.8,66,EDGE,.7)
    r.print('R E A R    V I E W',0,-64,5.96,9.,IVORY,2)
    for j in range(3):r.cyl(-82+j*6,-64,5.8,6.37,1.65,GLASS if j==2 else STEEL,12)
    r.quad('Spiegelglas',0,0,6.4,187,111)
    group('Instrumente')
    # Lay the panel into a sculpted closed front fascia instead of floating.
    fascia=Plane(o(12,1,-208))
    extent=388 if proto else 771
    for start,end in [(-295,77),(71,extent)]:
        def curve_at(x):
            z=54-26*pow(max(0,(x-280)/550.),2)
            d=31-68*pow((x-80)/710.,2)
            return [fascia(x,z+dz,d+dd) for dz,dd in [(-201,-28),(-115,5),(-47,12),(-22,12),(-16,9),(-14,1)]]
        grid('Laminiert',[curve_at(x) for x in points(start,end,33)],T,True,False,True)
        rows=[[fascia(x,54+dz,31-68*pow((x-80)/710.,2)+dd) for dz,dd in [(-18,10),(-13,13),(-3,12),(1,5),(5,-28),(1,-160)]] for x in points(start,end,33)]
        grid('Armaturentafel',rows,SUEDE,True,False,True)
        pipe([r[2] for r in rows],.00145,EDGE,7)
    vent(Plane(o(-217,33,-150),.209,.151),0,0,0,34.)
    vent(Plane(o(168,24,-151),-.182,.161),0,0,0,30.)
    if not proto:
        p=Plane(o(544,-7,-172),-.109,.095)
        p.block(0,0,-10,235,80,29,T,10)
        p.print('ROTKAMM',0,7,5.3,36,IVORY,0,1.14,.21)
        p.print('M O T O R S P O R T',-6,-15,5.4,14,LINE,2,1.32)
        for s in (-1,1):p.bolt(108*s,0,5.,3.1)
    # Braided cable looms at the rear of the bracket.
    for j in range(4):
        pipe([r(63+j*6,-51,-20),r(76+j*4,-83,-11),r(94+j*4,-104,-5),r(89+j*4,-149,-21)],.00256,STRAP if j==1 else GRIP,8)

def panel(hub,proto):
    o=Plane(hub)
    f=Plane(o(268 if proto else 289,-98,-72),-.37,.517)
    group('Schaltpult')
    f.block(0,0,-26,166,256,50,T,13,4)
    f.block(0,1,-3,159,248,14,T,5.5,3)
    f.block(0,1,4,151,240,1.3,EDGE,.48)
    f.block(0,1,4.7,148,237,1.2,T,.5)
    for s in (-1,1):
        for y in (-110.,110.):f.bolt(s*67,y,5.4,3.)
        rod(f(s*60,92,-30),o(278+s*42,0,-231),(.014,.02),STEEL,.002)
    f.print('R K   /   P O W E R',0,108,5.69,10.2,IVORY,2)
    for row,(left,right) in enumerate([('PIT','IGN'),('LIGHT','DIM'),('RAIN','WIPER'),('TC','ABS'),('FAN','PUMP'),('MAIN','ECU')]):
        for j,label in enumerate((left,right)):
            s=2*j-1
            x=s*20.
            z=84.-row*33.8
            f.cyl(x,z,5.2,6.3,15.2,K,28)
            f.cyl(x,z,6.3,9.3,14.4,STEEL,28,13.55)
            f.cyl(x,z,9.3,10.3,13.36,EDGE,26,12.76)
            f.cyl(x,z,10.3,11.56,9.35,K,27,8.52)
            group('Schaltringe')
            f.rim(x,z,10.76,10.79,1.62,LED if row<5 else OK,32,8)
            group('Schaltpult')
            f.print(str(row*2+j+1),x,z,11.91,8.92,IVORY,2)
            f.print(label,52*s,z,5.62,8.65,YELLOW,3,1.08)
    # Breaker, red power lever and marked emergency-isolator collar.
    f.block(0,-149,-17,147,72,30,T,8.)
    f.cyl(-8,-145,-3.,2,18,STEEL)
    f.cyl(-8,-145,2,4,12,RED)
    f.block(-8,-145,9,9,31,9,RED,2.8)
    f.face([(-59,-157),(-45,-133),(-31,-157)],1.,1.,IVORY)
    f.face([(-57,-156),(-45,-136),(-33,-156)],1.2,.3,BLUE)
    f.print('E',-45,-149,1.53,15.,IVORY)
    f.print('MAINS',38,-144,1,11.2,YELLOW)
    for x in (-30,33):f.bolt(x,-169,1.,2.95)
    return f

def hardware(hub,proto,switches):
    group('Gurte')
    f=Plane(hub)
    # Ribbed bellows vent underneath the column. Solid ridges with metal bands.
    route=curve([(143,9,-143),(133,-28,-141),(124,-85,-115),(133,-130,-48),(141,-152,9),(144,-169,56),(156,-194,110),(178,-228,143),(192,-285,140)],45)
    spine=[f(*p) for p in route]
    pipe(spine,.025,LOOM,14)
    for i,p in enumerate(spine):
        t=(spine[min(44,i+1)]-spine[max(0,i-1)]).normalized()
        beam(p-t*.002,p+t*.002,.0271,STEEL if i in (0,1,42,43)else GRIP,16,.028,False)
    # Driver's door release, cage rail and attached webbing.
    lx=-271 if proto else -329
    a=Plane(f(lx,41,-37),.42,.09)
    rail=[(-24,-359,-13),(-24,-231,17),(-15,-79,14),(-6,22,6),(-1,103,7),(8,173,29),(12,241,65),(22,294,118)]
    rail+=([(47,351,159),(85,411,190),(142,455,209),(226,485,232)] if proto else [(44,378,161),(77,462,201),(77,538,251)])
    a.line(rail,16.3,EDGE,False,20)
    a.line([(-23,-255,16),(-42,-273,-36),(-72,-272,-122)],17,STEEL,False,12)
    beam(a(-1,99,7),a(0,126,13),.017,GRIP,22)
    a.block(0,39,11,45,79,31,STEEL,8.)
    a.cyl(0,40,22,48,20,AL,32,17.)
    a.cyl(0,40,48,48.66,11,K,28)
    a.rim(0,40,48.72,12,1.98,AL,24)
    a.cyl(-26,46,22,30,11,RED,22)
    a.cyl(16,7,23,27,6,GLASS,16)
    a.block(3,-96,11,21,23,22,K,4.)
    a.print('↓',3,-96,22.4,18,YELLOW)
    def strap(track,w,mat):
        pts=[Vector(p) for p in track]
        u=(pts[-1]-pts[0]).normalized()
        v=u.cross(Vector((.0,.91,.29))).normalized()
        b=v.cross(u).normalized()
        for i in [0,1]:
            rows=[[p+v*k+b*(i-.5)*.0024 for k in (-w*.5,w*.5)] for p in pts]
            grid('Gurtband',rows,mat,True,False,i==0)
        for k in [-1,1]:
            pipe([p+v*k*w*.485 for p in pts],.0017,mat,6)
            for face in (-1,1):pipe([p+v*k*w*.358+b*(face*.001285) for p in pts],.00042,STEEL if mat==GRIP else LINE,5)
    strap([a(x,y,d) for x,y,d in curve([(18,45,22),(28,26,34),(30,-9,45),(27,-45,53),(19,-61,47),(13,-50,37),(6,-23,14)],24)],.016,STRAP)
    a.cyl(6,-23,12,23,10.,STRAP,20)
    a.bolt(6,-23,23,3.5)
    g=switches
    # Pull pin and two blue door net straps run clear of the screen and console.
    g.block(49,135,-6,57,51,32,T,8.)
    g.cyl(49,135,8,14,21,RED,32)
    g.cyl(49,135,14,17,17.4,AL,32)
    g.cyl(49,135,17,22,10.6,BLUE,10)
    g.rim(49,135,24,17,2.4,STRAP,28)
    g.bolt(49,135,23,4.)
    for j in (0,1):
        a=g(49+j*8,135,26.)
        b=f(339+j*(46 if proto else 159),-166+j*75,293)
        strand=[a.lerp(b,k)+Vector((.008,0,-.013))*sin(k*pi) for k in points(0,1,12)]
        strap(strand,.025,WEB)
    # The front seat roll is light-absorbing cloth, even under direct light.
    PAD=material('Sitzwange','13161b',0.,.935,norm='metal',ns=.68)
    BUCKLE=material('Gurtschloss','800e0d',.13,.53)
    if not proto:
        f.block(0,-355,10,428,118,341,T,39,4)
        f.block(0,-266,22,366,77,323,GRIP,22,3)
        f.block(300,-349,93,175,179,446,T,21,4)
        f.block(-380,-129,26,62,307,513,T,22,3)
        for s in (-1,1):
            f.line([(s*155,-250,-108),(s*161,-209,-39),(s*164,-201,108),(s*166,-184,238)],28.,GRIP,False,12)
        # Recessed plinth and shaped seat squab. The harness sits above the cushion.
        f.block(0,-249,-63,260,86,147,PAD,18,4)
        for i in range(4):f.bolt(99*(-1 if i%2 else 1),-253-i//2*32,13.,4.2)
        for i in range(3):f.block(0,-217+(.5-i)*3,168-i*51,239,33,54,SUEDE,13,3)
        f.line([(-117,-197,168),(-113,-198,98),(-113,-211,41),(-77,-211,23),(84,-211,23),(113,-211,41),(113,-198,98),(117,-197,168)],2.4,STEEL)
        a=Plane(f(0,-203,131),0,1.08)
        a.cyl(0,0,-2,7,32,STEEL,32)
        a.cyl(0,0,7,11,26,K,28)
        a.cyl(0,0,11,14,20,BUCKLE,26)
        a.block(0,2,16,30,8,7,K,2.1,3)
        a.print('PRESS',0,-7,14.4,8,IVORY)
        for j in [-1,1]:
            strap([a(j*x,z,d)for x,z,d in [(20,0,0),(55,-4,0),(96,16,6),(137,14,13),(156,1,43)]],.044,GRIP)
    else:
        f.block(0,-239,-74,265,87,149,PAD,18,4)
        f.block(0,-218,114,249,61,125,GRIP,24)
        f.block(0,-202,163,227,29,60,SUEDE,13)

def station(hub,proto=False):
    finishes()
    yoke(hub,proto)
    cluster(hub,proto)
    hardware(hub,proto,panel(hub,proto))

def weave(obj):
    # A 4.3 mm tow stays consistent over the wheel, curved brow, dash and pod.
    me=obj.data
    ids=[i for i,ma in enumerate(me.materials) if ma.name.startswith('Twill')]
    if not ids:return
    layer=me.uv_layers.active or me.uv_layers.new(name='UVMap')
    for face in me.polygons:
        if face.material_index not in ids:continue
        a,b,c=map(abs,face.normal)
        for i in face.loop_indices:
            x,y,z=me.vertices[me.loops[i].vertex_index].co
            u,v=(y,z) if a>max(b,c) else ((x,z) if b>c else (x,y))
            layer.data[i].uv=(u*5.81,v*5.81)
