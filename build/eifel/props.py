"""Hand-built track equipment, spectator shelters and layered Fagus crowns."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from meshlib import *
random.seed(87241)
rnd=random.uniform
P=material('Buchenlaub','47712f',0,.91)
D=material('Buchenlaub innen','354e28',0,.95)
K=material('Buchenrinde','696451',.0,.96)
B=material('Träger','272e32',.42,.49)
V=material('Verzinktes Profil','969d9e',.67,.43)
W=material('Beton hell','bcb6a6',.01,.92,norm='metal',ns=.46)
E=material('Betonkante','807d74',.045,.92)
R=material('Rotlack','b73027',.09,.39)
U=material('Lack weiss','e7e8df',.12,.41)
F=material('Rückstrahler','fc8136',.06,.33,.31)
G=material('Isolierglas','314950',.48,.21)
A=material('Warmlicht','fcd492',.16,.33,1.8)
T=material('Fahrbahndecke','494949',.045,.95)
LEAF=material('BucheNadeln','ffffff',.0,.83,texture='ring_buche')
m=materials[LEAF]
m.node_tree.links.new(next(n for n in m.node_tree.nodes if n.type=='TEX_IMAGE').outputs['Alpha'],m.node_tree.nodes.get('Principled BSDF').inputs['Alpha'])
m.use_backface_culling=False
def hull(origin,radius,mat,detail):
    bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=detail,radius=1)
    bm.verts.ensure_lookup_table();bm.verts.index_update()
    v=[];f=[]
    for p in bm.verts:
        x,y,z=p.co
        w=rnd(.82,1.16)
        v.append(Vector(origin)+Vector(((x+.17*z)*w*radius[0],y*w*radius[1],z*w*radius[2])))
    for face in bm.faces:f.append([u.index for u in face.verts])
    bm.free()
    geo('Krone',v,f,mat,True)
def beech(name,level):
    group(name)
    random.seed(4207)
    beam((0,0,-1.14),(.12,.07,5.1),.259,K,9-level*2,.183)
    if level==2:
        hull((.06,.02,8.48),(4.36,4.14,6.12),P,1)
        return
    beam((.12,.07,4.86),(-.17,.37,11.67),.188,K,7,.034)
    vs=[];fs=[];uv=[]
    for i in range(10):
        theta=i*2.39
        z=3.14+i*.564
        length=rnd(2.16,3.54)*(1.-max(0.,i-5.)*.122)
        axis=Vector((cos(theta),sin(theta),0))
        up=Vector((0,0,1))
        origin=Vector((.12,.07,z))
        hinge=origin+axis*.41*length+up*rnd(.72,1.62)
        tip=hinge+axis*.46*length+up*2.04
        if not level:
            beam(origin,hinge,.139-i*.006,K,6,.086)
            beam(hinge,tip,.087,K,5,.029)
        rng_state=random.getstate()
        if level:hull(tip,(1.69+.024*i,1.95,2.51),P,1)
        if not level:
            for j in range(27):
                a=j*2.39+rnd(-.3,.3)
                f=Vector((cos(a),sin(a),0))
                right=Vector((-sin(a),cos(a),0))
                q=tip+up*rnd(-1.55,1.207)+f*.381
                dr=(f*rnd(1.64,2.65)+up*rnd(-.7,1.22))
                end=q+dr
                mid=q.lerp(end,.66)+up*.156
                lateral=right+up*rnd(-.71,.71)
                for k,shift in enumerate([lateral,up*.86+right*.29]):
                    w=shift*rnd(.678,1.12)
                    l=len(vs)
                    vs.extend([q-w*.68,q+w*.68,mid-w,mid+w,end-w*.88,end+w*.88])
                    fs.extend([(l,l+2,l+3,l+1),(l+2,l+4,l+5,l+3)])
                    uv.extend([(0,0),(1,0),(0,.66),(1,.66),(0,1),(1,1)])
        random.setstate(rng_state)
    if not level:geo('Laub',vs,fs,LEAF,True,uv=uv)
beech('BucheDetail',0)
beech('Buche',1)
beech('BucheFern',2)
group('Profil')
box((0,0,.37),(.102,.12,1.12),V)
box((0,.042,.37),(.157,.036,1.13),B)
box((0,0,.859),(.145,.147,.152),U)
box((0,-.076,.862),(.104,.011,.085),F)
group('Draht')
beam((0,0,-.28),(0,0,3.54),.047,V,5)
beam((0,0,3.54),(-.57,0,4.24),.038,V,5)
box((0,0,.16),(.124,.118,.63),V)
group('Signal')
box((0,0,.871),(.096,.096,2.25),V)
box((0,-.04,1.82),(2.81,.11,.73),B,.016)
for x in [-.94,.94]:
    box((x,0,.81),(.067,.082,2.41),V)
    box((x,-.096,1.82),(.056,.013,.59),V)
group('Bock')
box((0,0,.687),(.071,.077,1.951),V)
box((0,-.058,1.335),(1.306,.092,.359),V,.018)
group('Rettung')
for x in (-1.24,1.24):
    for y in (-.77,.77):box((x,y,1.52),(.104,.095,3.58),V)
    box((x,0,.74),(.097,1.55,1.48),U)
    box((x,0,1.104),(.11,1.56,.283),R)
    box((x,0,2.),(.068,1.55,1.06),G)
for y in (-.77,.77):
    box((0,y,.695),(2.51,.132,1.44),U)
    box((0,y,1.112),(2.5,.153,.275),R)
    box((0,y,2.),(2.45,.086,1.06),G)
    box((0,y,2.11),(.071,.098,1.145),V)
box((0,0,2.731),(2.91,2.16,.266),R,.038)
box((0,0,2.563),(2.756,1.91,.132),E,.009)
box((0,0,-.319),(2.81,1.954,.686),E,.028)
for x in (-1.61,1.67):
    beam((x,-.61,0),(x,-.61,.71),.135,R,12)
    beam((x,-.61,.7),(x,-.61,.82),.068,B,8)
    beam((x,-.61,.82),(x,-.61,.863),.042,V,8)
group('Talbruecke')
box((0,0,5.824),(37.4,8.728,.687),W,.046)
box((0,0,6.181),(37.3,8.371,.188),T)
for y in [-4.26,4.26]:
    box((0,y,6.211),(37.48,.477,.645),E,.053)
    box((0,y,6.418),(37.52,.514,.235),U,.017)
    for x in range(-18,19,2):box((x,y,6.918),(.049,.065,.979),V)
    for z in [6.8,7.11,7.399]:box((0,y,z),(37.,.058,.061),V)
for s in [-1,1]:
    box((s*11.52,0,2.134),(1.364,8.145,7.25),W,.122)
    box((s*11.52,0,5.138),(2.415,8.173,.695),E,.07)
    for y in [-1,1]:
        box((s*15.51,y*4.68,2.16),(8.766,.737,7.561),W,.053,(0,0,y*s*.231))
    for k in range(4):box((s*10.808,-3.25+k*2.013,1.607),(.14,.462,2.827),V)
for y in [-3.6,-2.14,-.718,.718,2.14,3.6]:
    box((0,y,5.347),(22.91,.368,.659),E,.036)
    box((0,y,5.034),(22.92,.767,.171),W,.018)
group('RingTor')
for s in [-1,1]:
    for x in [-.278,.278]:
        for y in (-.62,.62):
            box((9.91*s+x,y,3.08),(.153,.146,8.62),V)
        for k in range(5):rod((9.91*s+x,-.6,1.+k),(9.91*s+x,.6,2.+k),(.063,.087),V)
    box((9.91*s,0,1.78),(1.014,1.616,5.846),W,.076)
    for z in (.47,1.26,2.05,2.84,3.63,4.42):box((9.91*s,0,z),(1.042,1.647,.399),R,.018)
    box((9.91*s,0,5.409),(1.03,1.593,1.28),B,.051)
    for k in range(12):beam((s*9.503,-.77,1.35+k*.359),(s*10.346,-.77,1.35+k*.359),.027,V,6)
for y in [-.572,.572]:
    for z in [5.817,7.644]:box((0,y,z),(20.55,.243,.212),V,.03)
    for i in range(15):rod((-10.+i*1.333,y,5.812),(-8.667+i*1.333,y,7.575),(.065,.067),B)
box((0,0,6.742),(20.671,1.419,2.068),B,.047)
for y in [-.69,.69]:
    box((0,y,5.73),(19.78,.086,.091),A)
for i,name in enumerate(list(groups)):
    ob=merge(name);ob.location=(i%4*32,i//4*21,0)
save('Eifel_Module')
export('eifel')
