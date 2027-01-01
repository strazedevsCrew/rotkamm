"""Vela GT interior • built at metres in the same frame as the race car.
Local pivots for steering and single-arm windscreen wiper are retained in the GLB."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).parent))
from meshlib import *
from damage import install
from gt_station import station,weave,WHEEL_PARTS
X=-.34
Z=.735
PIVOT=(X,.176,Z)
WIPER=(.047,.968,.782)
INC=.494
UP=Vector((0,-cos(INC),sin(INC)))
RIGHT=Vector((1,0,0))
NORMAL=RIGHT.cross(UP)
origins={'Lenkrad':PIVOT,'Einarmwischer':WIPER}
U=material('Wildleder','252832',.05,.81,norm='metal',ns=.35)
K=material('Schaum','080c12',.0,.62)
B=material('Bedienelemente','161c24',.17,.42)
M=material('Metall','747f89',.85,.29,norm='metal',ns=.15)
A=material('Aluminium','bdc6ce',.84,.319,norm='metal',ns=.21)
D=material('Gitter','303945',.63,.32)
L=material('Naht','d2ef46',.16,.33)
W=material('Schrift','edf0ee',.15,.42,.18)
R=material('Rennrot','ec3b22',.18,.27,.12,coat=.45)
G=material('Fahrlicht','7ffcb2',.2,.26,.41)
O=material('Safran','ff9c21',.19,.25,.13)
T=material('Azur','2885ef',.25,.25,.21)
C=material('Gewebe','242a30',.38,.34,coat=.21,norm='carbon',texture='carbon_c',ns=.54)
GLOSS=material('Klavierlack','090d13',.14,.185,coat=1)
COAT=material('Zelle','505664',.46,.27,coat=.7)
Y=material('Kontrast','c1dd29',.16,.4,.19)
PAD=material('Griff','161b23',0.,.77,norm='metal',ns=.51)
blackglass=material('Kombiglas','05080e',.02,.34)
monitor=material('Kombiinstrument','101822',.05,.502)
mirror=material('Rueckspiegel','455469',.72,.109)
face=((1,0,0),(0,0,1),(0,-1,0))
def bolt(x,y,z,r=.004):
    beam((x,y+.003,z),(x,y,z),r,M,12)
    beam((x,y,z),(x,y-.00045,z),r*.555,K,6)
group('Cockpit')
# Dashboard upper deck and two contrasting curved seams
def deck(x):
    return .379+.24*x*x, .785-.05*abs(x)**2.4+.015*exp(-((x+.34)*5.8)**2)
def deck_loop(x):
    y,z=deck(x)
    return [(x,y+.012,z-.223),(x,y-.015,z-.084),(x,y-.012,z-.035),(x,y-.006,z-.019),
            (x,y+.005,z-.005),(x,y+.023,z+.001),(x,y+.052,z+.004),(x,y+.22,z-.011),
            (x,.936-.06*x*x,.741),(x,1.04-.054*x*x,.661),(x,1.04,.461)]
grid('Instrumententräger',[deck_loop(x) for x in points(-.848,.848,56)],U,flip=True)
for dz,d in [(0,.0013),(-.005,.00091)]:
    pipe([(x,deck(x)[0]+.001,deck(x)[1]-.006+dz) for x in points(-.78,.78,96)],d,D if not dz else K,7)
grid('Gewebeblende',[[(x,deck(x)[0]-.018,deck(x)[1]-.06),(x,deck(x)[0]-.026,deck(x)[1]-.132),(x,deck(x)[0]+.001,deck(x)[1]-.239)] for x in points(-.8,.8,44)],C,flip=True)
pipe([(x,deck(x)[0]-.021,deck(x)[1]-.051) for x in points(-.815,.815,50)],.006,M,8)
pipe([(x,deck(x)[0]-.027,deck(x)[1]-.06) for x in points(-.815,.815,50)],.0024,D,6)
for s in [-1,1]:
    # Defroster grilles, roll cage, sill and exposed door webbing
    grid('Defroster',[[(s*x,y,.777-.061*x*x-.085*(y-.626)) for y in (.619,.705)] for x in points(.04,.55,30)],B,flip=s<0)
    for j in range(5):
        y=.632+j*.0152
        pipe([(s*x,y,.781-.061*x*x-.085*(y-.626)) for x in points(.065,.532,17)],.0037,K,6)
    pillar=[(s*x,y,z) for x,y,z in [(.627,-.443,1.262),(.622,-.011,1.257),(.633,.095,1.216),(.664,.302,1.091),(.704,.561,.957),(.756,.824,.797),(.788,.963,.685),(.799,.99,.41)]]
    pipe(pillar,.046,U,16)
    pipe([(s*(abs(x)+.016),y,z+.038) for x,y,z in pillar],.0185,K,10)
    pipe([(s*(abs(x)+.022),y,z+.054) for x,y,z in pillar],.013,COAT,10)
    pipe([(s*x,y,z) for x,y,z in [(.586,-.458,1.218),(.584,.032,1.211),(.603,.131,1.164),(.636,.316,1.03),(.673,.497,.908),(.727,.679,.785),(.739,.716,.724),(.74,.731,.448)]],.023,GLOSS,16)
    for i in range(4):
        t=i*.052
        beam((s*(.627+.21*t),.31+t,1.033-.653*t),(s*(.631+.21*t),.324+t,1.025-.653*t),.0246,K,16)
    box((s*.793,.062,.5),(.104,1.397,.45),C,.046)
    pipe([(s*x,y,z) for x,y,z in [(.806,-.64,.736),(.804,.014,.714),(.808,.612,.733),(.774,.788,.754)]],.031,K,14)
    pipe([(s*.822,y,.746+.024*abs(y+.14)) for y in points(-.53,.772,24)],.013,COAT,10)
    pipe([(s*x,y,z) for x,y,z in [(.742,-.452,.49),(.683,-.362,.551),(.71,.133,.562),(.744,.287,.614)]],.025,B,12)
    for j in range(2):
        rod((s*.755,-.033+.118*j,.604),(s*.7,.026+.116*j,.535),(.007,.032),R,.002)
    box((s*.736,.339,.646),(.01,.136,.045),D,.014)
    box((s*.715,.34,.65),(.024,.068,.015),A,.005)
    for yy in [.34,.7]:
        bolt(s*.693,yy,.738)

# Windscreen top rail, roof liner and sun strip
box((0,-.358,1.296),(1.303,.723,.062),K,.027)
pipe([(x,.018-.044*x*x,1.266-.066*x*x) for x in points(-.633,.633,45)],.041,C,12)
pipe([(x,.006-.051*x*x,1.222-.046*x*x) for x in points(-.63,.63,35)],.012,K,12)
pipe([(x,.946-.078*x*x,.761+.031*x*x) for x in points(-.784,.784,38)],.012,K,12)
box((0,.728,.362),(1.7,.397,.554),K,.06)
box((0,.041,.203),(1.595,1.427,.118),K,.03)
# Common GT switchgear. Keep body-specific glass, mirrors and the wiper pivot.
station(PIVOT)
for name in WHEEL_PARTS:origins[name]=PIVOT
# Angled side mirror housings with their own UVs for the rear-view feed.
for s in [-1,1]:
    def mpoint(u,v,fwd):
        return Vector((s*1.081,.443,.879))+Vector((.876,-s*.482,0))*u+Vector((s*.482,.876,0))*fwd+Vector((0,0,v))
    def oval(t):
        return (.115*cos(t),.042*sin(t)*(1.-s*.15*cos(t))+.006*s*cos(t))
    def layer(t,r,z):
        x,y=oval(t)
        return mpoint(x*r,y*r,z)
    ts=points(0,2*pi,41)[:-1]
    suffix='' if s<0 else 'R'
    group('Spiegelrahmen'+suffix)
    beam((s*.773,.57,.729),(s*1.012,.454,.844),.019,B,10,.021)
    beam((s*.791,.504,.731),(s*.987,.458,.838),.012,C,9,.017)
    bulb((s*.79,.519,.737),(.047,.096,.027),B,7,12)
    grid('Kappe',[[layer(t,r,y) for t in ts] for r,y in [(1.077,-.036),(1.161,-.031),(1.201,-.012),(1.094,.019),(.787,.045),(.454,.061),(.03,.065)]],COAT,True,True,True)
    grid('Einfassung',[[layer(t,r,y) for t in ts] for r,y in [(1.17,-.021),(1.158,-.038),(1.097,-.045),(1.,-.045),(.984,-.036),(.946,-.026)]],B,True,True)
    group('Spiegelflaeche'+suffix)
    rad=[layer(t,.995,-.039) for t in ts]
    uv=[(.5+cos(t)*.5,.5+sin(t)*.5) for t in ts]
    u0=.0 if s==-1 else .641
    coords=[(u0+u*.359,.159+v*.682) for u,v in uv]
    geo('Seitenglas',rad,[list(range(len(rad)))],mirror,uv=coords)
# The wiper rotates around the actual normal of the inclined glass.
group('Einarmwischer')
def wp(x,z,h=.0):
    return Vector(WIPER)+RIGHT*x+UP*z-NORMAL*h
beam(wp(0,0,-.006),wp(0,0,.021),.014,K,18)
beam(wp(0,0,.021),wp(0,0,.024),.009,D,8)
for start,end,r in [((0,0,.013),(.158,.024,.016),.0053),((.158,.024,.016),(.427,.021,.015),.0044),((.427,.021,.015),(.462,.0,.014),.0043)]:
    rod(wp(*start),wp(*end),(r*2.15,r*1.73),B,.002)
beam(wp(.462,0,.009),wp(.462,0,.023),.008,B,10)
for edge in (.163,.753):
    beam(wp(.462,0,.014),wp(edge,0,.002),.0043,D,7,.0025)
rod(wp(.131,0,.004),wp(.809,0,.004),(.0071,.011),K,.0018)
pipe([wp(x,.0044,.007) for x in points(.133,.805,15)],.00112,D,6)
for name in list(groups):
    weave(merge(name,origins.get(name,(0,0,0))))
# Use the actual bonnet and exterior mirror housings, with compatible shape keys.
with bpy.data.libraries.load(str(BLEND/'Vela_GT_06.blend'),link=False) as (source,dest):
    dest.objects=['Haube','FlankeVL','FlankeVR','LichtVL','LichtVR','BrueckeV']
bpy.ops.object.select_all(action='DESELECT')
for part in dest.objects:
    scn.collection.objects.link(part)
    part.shape_key_clear()
    part.select_set(True)
hood=dest.objects[0];bpy.context.view_layer.objects.active=hood
bpy.ops.object.join()
hood.name='Motorhaube';hood.data.name='Haube und Kotflügel'
bpy.ops.object.material_slot_remove_unused()
prepare_morphs()
install(hood,(0,1,2,3,6,8,10,11,28,29))
for ob in ('Spiegelrahmen','Spiegelflaeche','SpiegelrahmenR','SpiegelflaecheR'):install(bpy.data.objects[ob],(19,) if ob.endswith('R') else (18,))
bpy.ops.object.select_all(action='DESELECT')
save('Vela_Cockpit')
export('cockpit')
