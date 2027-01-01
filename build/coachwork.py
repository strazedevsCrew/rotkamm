"""Parametric body-in-white for three original cars. Blender metres, Y forward.
The same section functions locate the lights, aperture returns, glass, door cuts
and fenders, so all their edges continue to meet when the proportions change.
"""
from meshlib import *
from functools import lru_cache

INDEX={'vela':0,'orsa':1,'kiro':2}.get(sys.argv[-1],0)
def pick(a,b,c):return (a,b,c)[INDEX]
ID=pick('vela','orsa','kiro')
NAME=pick('Vela_GT_06','Orsa_8','Kiro_RS')
BADGE=pick('VELA','ORSA','KIRO')
L=pick(2.2865,2.4275,2.154)     # body half length
A=pick(1.383,1.4285,1.312)       # wheelbase / 2
TRACK=pick(.8385,.8305,.7945)
R=pick(.353,.353,.331)
ARCH=R+pick(.036,.039,.043)
FLOOR=pick(.113,.128,.145)
BASEZ=pick(.759,.796,.849)
HF=pick(1.238,1.315,1.462)
YF=pick(1.034,.718,.895)
YB=pick(-1.765,-1.815,-1.984)
FW=pick(.798,.811,.808)
BW=pick(.748,.722,.796)
TF=pick(.099,-.187,.242)
TB=pick(-.727,-.902,-1.555)
RF=pick(.602,.621,.665)
RB=pick(.613,.613,.68)
BOW=pick(.279,.241,.252)
BOW_BACK=pick(.235,.216,.139)
SIDES=[(-1,'L'),(1,'R')]
KEYS={}
ORIGINS={}
def part(name,keys=(),origin=None):
    group(name)
    if keys:KEYS[name]=tuple(dict.fromkeys(keys))
    if origin is not None:ORIGINS[name]=origin
def both(side):return 0 if side==-1 else 1
def lerp(a,b,t):return a+(b-a)*t
def clip(t):return max(0.,min(1.,t))
def ease(a,b,x):
    t=clip((x-a)/(b-a))
    return t*t*(3-2*t)
def gauss(t):return exp(-t*t)
def seq(n):return [i/n for i in range(n+1)]
def bez(a,b,c,d,t):return a*(1-t)**3+3*b*t*(1-t)**2+3*c*t*t*(1-t)+d*t**3
def curve(coords,n=38,loop=False):
    if loop:coords=coords+[coords[0]]
    keys=[[(i,x) for i,x in enumerate(axis)] for axis in zip(*coords)]
    return [tuple(interp(k,t*(len(coords)-1)) for k in keys) for t in seq(n)]
def sample_bezier(coords,n=22):
    return [tuple(bez(*v,t) for v in zip(*coords)) for t in seq(n)]
def vadd(p,x=.0,y=.0,z=.0):return (p[0]+x,p[1]+y,p[2]+z)
def strut(a,b,base,tip,m,n=10):
    beam(a,b,base,m,n,tip)
def glass(name,h,alpha):
    g=material(name,h,.14,.086,coat=.95)
    mat=materials[g]
    mat.diffuse_color=(*lin(h)[:3],alpha)
    bs=mat.node_tree.nodes.get('Principled BSDF')
    bs.inputs['Alpha'].default_value=alpha
    bs.inputs['IOR'].default_value=1.49
    mat.surface_render_method='BLENDED'
    return g

P=material('Lack',pick('e53318','2864ad','efbd23'),.57,.224,coat=1.,norm='paint',ns=.135)
B=material('Kunststoff','171c20',.17,.36)
K=material('Vertiefung','06090d',.02,.64)
FELT=material('Alcantara','232729',0,.805,norm='carbon',ns=.2)
SEAT=material('Polster','393938',.06,.491)
C=material('Carbon','181c22',.31,.328,coat=.65,norm='carbon',texture='carbon_c',ns=.52)
G=glass('Glas','384f5c',.355)
H=glass('Optik','445261',.26)
GL=material('Pianolack','101821',.51,.158,coat=1.)
WR=material('Spiegelchrom','919ca2',.97,.055,coat=1.)
W=material('Alu','c9cdcd',.937,.237,norm='metal',ns=.155)
D=material('Felge',pick('716d66','858e95','b7bcbc'),.859,.208,coat=.65)
E=material('Titan','35373c',.85,.277,coat=.31)
M=material('Bremsscheibe','817e79',.83,.394,norm='metal',ns=.33)
Y=material('Akzent','e7fe5e',.31,.26)
U=material('Weiss','e5e3dd',.09,.333)
CAL=material('Bremse',pick('ef3614','e7b629','cb1514'),.31,.273,coat=.52)
T=material('Gummi','1b1d1e',.01,.71,norm='metal',ns=.523)
T2=material('Flanke','2c2d2e',.05,.59)
LED=material('LED','e1f4ff',.04,.164,2.4)
COOL=material('Projektor','7ea9cc',.72,.123,.23)
RED=material('Ruecklicht','ff2528',.22,.13,2.21)
BRAKE=material('Bremslicht','dc101a',.22,.148,.52)
MR=material('Rubin','5a0711',.33,.115,.045,coat=1.)
AM=material('Orange','ff630f',.36,.18,.51)
GOLD=material('Messing','bc9046',.79,.235)

# Longitudinal stations. Each row gives the plan radius, central height,
# muscle peak and outside waist. The wheel crowns are real apertures.
stations=pick([
 (-L,.899,.815,.817,.701),(-2.082,.961,.829,.872,.758),(-1.716,.992,.803,.904,.804),
 (-A,.991,.791,.893,.813),(-1.01,.968,.759,.845,.757),(-.705,.937,.748,.815,.712),
 (-.18,.907,.745,.787,.684),(.44,.919,.728,.783,.676),(.944,.964,.704,.805,.715),
 (1.176,.976,.673,.839,.756),(A,.978,.616,.858,.774),(1.618,.974,.585,.833,.751),
 (1.841,.962,.539,.766,.671),(2.036,.949,.493,.675,.566),(2.217,.921,.484,.576,.485),(L,.892,.477,.541,.45)],
 [(-L,.904,.824,.851,.729),(-2.25,.945,.86,.873,.764),(-1.82,.965,.846,.903,.782),
 (-A,.982,.841,.91,.814),(-.976,.959,.818,.867,.78),(-.516,.925,.782,.825,.745),
 (.105,.914,.78,.811,.734),(.688,.928,.789,.809,.722),(1.04,.953,.796,.841,.75),
 (A,.977,.779,.884,.779),(1.823,.972,.729,.842,.733),(2.131,.955,.663,.766,.677),
 (2.351,.928,.611,.689,.582),(L,.887,.568,.639,.526)],
 [(-L,.855,.843,.856,.743),(-2.017,.908,.883,.912,.802),(-1.731,.933,.891,.921,.822),
 (-A,.9485,.875,.929,.826),(-.973,.925,.864,.892,.803),(-.62,.893,.851,.857,.777),
 (.322,.88,.824,.846,.758),(.812,.909,.817,.844,.757),(1.179,.939,.804,.861,.762),
 (A,.948,.787,.869,.771),(1.568,.941,.769,.84,.738),(1.941,.905,.718,.795,.696),
 (2.079,.887,.685,.754,.636),(L,.849,.628,.696,.576)])
K_TABLE=[[(v[0],v[j]) for v in stations] for j in range(1,5)]
@lru_cache(maxsize=40000)
def dims(y):return [interp(k,y) for k in K_TABLE]
def plan(y,q):
    # Both bumpers turn in toward the wheel openings in plan view.
    end=1 if y>=0 else -1
    d=(pick(.213,.228,.201) if end>0 else pick(.116,.139,.108))
    factor=ease(A+ARCH-.027,L,abs(y))
    return y-end*d*factor*(.54*q*q+.226*q**4+.234*q**12)
def rear_slope(y,q):
    if INDEX==2:return 0.
    return gauss((abs(q)-.515)/.152)*ease(-.89,-1.698,y)*(1-ease(-1.733,-L,y))*.017
def panel_top(y,q):
    w,c,h,e=dims(y)
    u=abs(q)
    peak=pick(.833,.807,.82)
    # Highlight lines run from the nose to the outermost points of the arches.
    if u<peak:
        t=u/peak
        z=c+(h-c)*interp([(0,0),(.28,.019),(.51,.105),(.736,.553),(.927,.946),(1,1)],t)
        z+=pick(.015,.032,.011)*ease(YF-.12,YF+.31,y)*(1.-ease(L-.43,L-.127,y))*(1.-ease(.341,.414,u))
        z+=rear_slope(y,u)
    else:
        z=e+(h-e)*sqrt(max(0,1-((u-peak)/(1-peak))**2))
    return (w*q,plan(y,u),z)
def topxy(x,y,z=.0):
    return vadd(panel_top(y,x/dims(y)[0]),z=z)
def arch_z(y):
    d=abs(abs(y)-A)
    if d>ARCH:return FLOOR
    return R+sqrt(max(0,ARCH*ARCH-d*d))
def skin(y,z,sg,out=.0):
    w,h,top,edge=dims(y)
    q=clip((edge-z)/(edge-FLOOR))
    rr=math.hypot(abs(y)-A,max(0.,z-R))-ARCH
    arch=ease(.135,.021,rr)
    # Subtle concave doors, upper shoulder, and an integrated rolled wheel lip.
    waist=ease(-A-.19,-A+.56,y)*(1.-ease(A-.56,A+.19,y))
    line=gauss((q-(.233+.049*y))/.067)
    cut=gauss((q-.654+.097*y)/.227)
    border=1-ease(.0,.051,rr)
    away=1.-arch
    inset=(.058+.016*waist)*q*q*(1.-.39*arch)
    inset+=waist*away*(pick(.061,.039,.031)*cut+.008*line)*ease(.0,.27,q)
    inset+=.011*ease(.08,.57,q)*away
    inset-=.012*border
    inset-=.0028*gauss((rr-.038)/.014)
    k=1.-ease(A+ARCH+.028,L,abs(y))
    inset=lerp(.044*q*q,inset,k)
    return ((w-inset+out)*sg,plan(y,1),z)
def hoodedge(y):
    return pick(.592,.63,.663)-.131*ease(YF,L,y)+.036*gauss((y-A)/.456)
def fender_stations(a,b):
    v=[(t,None) for t in points(a,b,max(4,round((b-a)*16))) if abs(abs(t)-A)>ARCH+.009]
    for axle in [-A,A]:
        if not (a<=axle<=b):continue
        v.extend([(axle-ARCH-.007,FLOOR),(axle-ARCH-.003,(FLOOR+R)/2)])
        for theta in points(0,pi,39):
            v.append((axle-ARCH*cos(theta),R+ARCH*sin(theta)))
        v.extend([(axle+ARCH+.003,(FLOOR+R)/2),(axle+ARCH+.007,FLOOR)])
    return sorted(v,key=lambda e:e[0])
def body_sides():
    for sg,suffix in SIDES:
        side=both(sg)
        for axle,a,b,name,keys in [(-A,-L,-A+ARCH+.046,'FlankeH',(4+side,7,9,12+side,26+side)),(0,-A+ARCH+.046,A-ARCH-.045,'Tuer',(2+side,10+side,12+side,26+side)),(A,A-ARCH-.045,L,'FlankeV',(side,6,8,10+side,26+side))]:
            part(name+suffix,keys)
            along=fender_stations(a,b)
            rows=[]
            for y,low in along:
                e=dims(y)[3]
                if low is None:low=FLOOR
                rows.append([skin(y,lerp(e,low,t),sg) for t in [0,.061,.142,.19,.23,.265,.321,.431,.55,.69,.79,.909,.967,1.]])
            grid('Seitenhaut',rows,P,flip=sg<0)
            if not axle:continue
            # A lip turns into the wheelhouse. Inner well remains dark at lock.
            arc=[(axle-ARCH-.006,z) for z in [FLOOR,.28,R-.02]]+[(axle-ARCH*cos(t),R+ARCH*sin(t)) for t in points(0.,pi,41)]+[(axle+ARCH+.006,z) for z in [R-.02,.28,FLOOR]]
            lip=[]
            for y,z in arc:
                d=Vector((0,y-axle,max(0,z-R))).normalized()
                start=Vector(skin(y,z,sg))
                lip.append([start+Vector((sg*x,0,0))+d*f for x,f in [(-.03,.001),(-.006,-.003),(.0015,.0),(.001,.009),(-.001,.018)]])
            grid('Falz',lip,P,flip=sg>0)
            part('Radhaus'+('V' if axle>0 else 'H')+suffix,keys)
            grid('Radhaus',[[(sg*x,y,z-.004) for x in [.599,TRACK+.043,abs(skin(y,z,sg)[0])-.035]] for y,z in arc],K,flip=sg>0)
            solid('Innenwand',[(sg*.587,y,z) for y,z in arc],(sg*.013,0,0),B)
            for x in [-.12,.12]:
                beam((sg*.49,axle+x,.199),(sg*.78,axle,.292),.016,E,7)
        part('Schweller'+suffix,(2+side,26+side))
        d=A-ARCH
        def sill(y,t):
            f=(y+d)/(2*d)
            x=abs(skin(y,FLOOR,sg)[0])
            return (sg*(x+t[0]+.052*gauss((f-.07)/.174)),y,FLOOR+t[1]+.014*gauss((f-.12)/.12))
        grid('Schweller',[[sill(y,t) for t in [(-.086,.096),(.017,.077),(.062,.019),(.071,.014),(.084,-.014),(.058,-.025),(-.1,-.03)]] for y in points(-d+.005,d-.005,27)],C,flip=sg<0)
        pipe([sill(y,(.077,.005)) for y in points(-d+.041,d-.054,34)],.006,P,6)
    part('Boden')
    # Structural black undertray and inner sills stay visible behind displaced panels.
    box((0.,0.,FLOOR+.014),(1.25,2*L-.984,.059),K,.027)
    box((0,0,FLOOR+.193),(1.105,2*(A-ARCH)-.052,.377),K,.069)
    for axle in [-A,A]:
        box((0,axle,.326),(1.203,.603,.365),B,.061)
    for sg in (-1,1):
        box((sg*.489,-.12,BASEZ-.197),(.116,1.651,.324),B,.037)

def foot(s,q):
    if s>0:return (FW*q,YF-BOW*q*q)
    return (BW*q,YB+BOW_BACK*q*q)
def outer(y):
    f=clip((y-(YB+BOW_BACK))/((YF-BOW)-(YB+BOW_BACK)))
    return lerp(BW/dims(YB+BOW_BACK)[0],FW/dims(YF-BOW)[0],f)
def deck():
    # The cabin really is cut out of the upper skin. This is visible through the glass.
    for sign,part_id,k in [(1,'Haube',(0,1,6,8,10,11)),(-1,'Heckklappe',(4,5,7,9,12,13))]:
        part(part_id,k)
        edge=outer(sign*L)
        rows=[]
        for t in seq(33 if sign>0 else 21):
            row=[]
            for q in points(-1.,1.,45):
                xx,yy=foot(sign,q)
                y=lerp(yy,L*sign,t)
                x=lerp(xx,q*dims(y)[0]*edge,ease(0,.5,t))
                row.append(topxy(x,y))
            rows.append(row)
        grid('Abdeckung',rows,P,flip=sign<0)
    for sg,suffix in SIDES:
        side=both(sg)
        for start,end,section,keys in [(-L,YB+BOW_BACK,'H',(4+side,7,9,12+side)),(YB+BOW_BACK,YF-BOW,'M',(side,4+side,2+side,10+side,12+side)),(YF-BOW,L,'V',(side,6,8,10+side))]:
            if section=='M':part('Brust'+suffix,keys)
            else:part('Flanke'+section+suffix,keys)
            rows=[]
            for y in points(start,end,max(9,round((end-start)*34))):
                q=outer(y)
                rows.append([panel_top(y,sg*lerp(q,1.,1.-(1.-u)**1.85)) for u in seq(12)])
            grid('Kotflügel',rows,P,flip=sg<0)
        # Rear and front lids are scribed into the same local surface.
        part('Haube',(0,1,6,8,10,11))
        head=L-pick(.129,.138,.14)
        seam=sample_bezier([(sg*FW*.915,YF-BOW*.915**2),(sg*.534,YF+.096),(sg*.594,A),(sg*dims(head-.185)[0]*hoodedge(head-.185),head-.185)])
        seam+=sample_bezier([seam[-1],(sg*.437,head-.027),(sg*.392,head),(0.,head+.034)])[1:]
        pipe([topxy(x,y,.00076) for x,y in seam],.00355,K,6)
        part('Heckklappe',(4,5,7,9,12,13))
        seam=sample_bezier([(sg*BW*.887,YB+BOW_BACK*.887**2),(sg*.605,YB-.086),(sg*.702,-L+.073),(sg*.561,-L+.036)])
        pipe([topxy(x,y,.0008) for x,y in seam],.00355,K,6)
    part('Karosserie')
    box((0.,-.133,BASEZ-.332),(1.386,1.552,.093),K,.027)
    box((0.,YF-.208,BASEZ-.081),(1.43,.369,.113),B,.04)
    box((0.,YB+.306,BASEZ-.07),(1.429,.543,.124),B,.042)
    for sg,suffix in SIDES:
        part('Innenhaut'+suffix,(2+both(sg),26+both(sg)))
        rows=[]
        for y in points(-A+ARCH+.053,A-ARCH-.057,30):
            rows.append([skin(y,h,sg,-.087) for h in points(.175,dims(y)[3]-.03,11)])
        grid('Türverkleidung',rows,FELT,flip=sg<0)
        box((sg*.68,-.103,BASEZ-.128),(.09,1.198,.099),FELT,.028)
    part('Karosserie')
    # Inner ledges below the sill of each window close the gap into the wheel wells.
    for sg,suffix in SIDES:
        grid('Innenleiste',[[vadd(panel_top(y,sg*outer(y)),x=-sg*a,z=-b) for a,b in [(0,.001),(.055,.016),(.173,.186)]] for y in points(YB+BOW_BACK,YF-BOW,43)],B,flip=sg>0)
