"""Blender module collection, instanced in the Godot world."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from meshlib import *
random.seed(1684)
rnd=random.uniform
P=material('Tanne','29523e',0,.87)
L=material('Lärche','cf8027',0,.88)
K=material('Rinde','503b2e',0,.97)
A=material('Gras','8b9241',0,1)
ST=material('Fels','7b7869',0,.91,norm='granite',texture='granite_c')
B=material('Basalt','19212a',.19,.41)
J=material('Stahl','54606a',.69,.39)
W=material('Beton','ccc8b9',.04,.84,norm='metal',ns=.66)
G=material('Fensterglas','233c4d',.54,.23)
Y=material('Neon','dfff37',0,.34,.12)
R=material('Kupfer','fb5122',.24,.32)
U=material('Lackweiss','efede6',.18,.39)
GL=material('Warmweiss','ffddaa',.05,.34,2.1)
DR=material('Fassade','994c2d',.15,.66)
PE=material('Kontur','0b121a',.23,.54)
def tree(name,h,w,mat,sparse,low):
    group(name)
    beam((0,0,-.65),(0,0,h*.95),.225 if not sparse else .17,K,6,.026)
    rows=8 if low else (14 if sparse else 17)
    m=7 if low else 12
    verts=[];f=[]
    for j in range(rows):
        t=j/(rows-1)
        radius=w*(1-.956*t)**(.68 if sparse else .91)*rnd(.79,1.06)
        base=h*(.12+t*.86)
        rot=rnd(0,6.28)
        start=len(verts)
        verts.append((.03,0,base+min(h*.204,(h-base)*.99)))
        verts.append((0,0,base+.1))
        for i in range(m):
            a=rot+i*pi*2/m
            r=radius*rnd(.72,1.16)
            y=base+rnd(-.3,.4)*r
            verts.append((cos(a)*r,sin(a)*r,y))
            k=a+pi/m
            verts.append((cos(k)*r*.58,sin(k)*r*.58,base+.22*r))
        for i in range(m*2):
            a=start+2+i;b=start+2+(i+1)%(m*2)
            f.extend([(start,a,b),(start+1,b,a)])
        if low:continue
        for i in range(m):
            a=rot+i*pi*2/m
            dr=Vector((cos(a),sin(a),0));cr=Vector((-sin(a),cos(a),0))
            b=Vector(verts[start+2+i])
            top=Vector(verts[start])
            for side in (-1,1):
                k=len(verts)
                p=b.lerp(top,rnd(.18,.37))
                verts.extend([p,p+dr*radius*.35+cr*radius*.25*side-Vector((0,0,.24*radius)),p+cr*radius*.27*side+Vector((0,0,radius*.14))])
                f.append((k,k+1,k+2) if side==1 else (k,k+2,k+1))
    geo(name,verts,f,mat,False)
tree('Fichte',13.6,2.99,P,False,False)
tree('Larch',12.,2.46,L,True,False)
tree('FichteFern',13.6,2.97,P,False,True)
tree('LarchFern',12.,2.46,L,True,True)
def high_tree(name,h,w,base,tex,sparse=False):
    group(name)
    m=material(name+'Nadeln','ffffff',.0,.925,texture=tex)
    mtl=materials[m];nd=mtl.node_tree.nodes
    mtl.node_tree.links.new(next(n for n in nd if n.type=='TEX_IMAGE').outputs['Alpha'],nd.get('Principled BSDF').inputs['Alpha'])
    mtl.use_backface_culling=False
    beam((0,0,-.8),(0,0,h*.975),.168 if sparse else .213,K,8,.029)
    vs=[];fs=[];uv=[]
    layers=22 if not sparse else 19
    for i in range(layers):
        t=i/(layers-1.)
        z=h*(.166+.819*t)
        length=w*(1-.956*t)**(.65 if sparse else .85)*rnd(.79,1.031)
        theta=rnd(0,2*pi)
        n=9 if sparse else 11
        # A dense interior prevents see-through holes from above.
        if i%2==0:
            beam((0,0,z-.2*length),(0,0,min(h,z+length*.86)),length*.524,base,8,.04,sm=True)
        for j in range(n):
            a=theta+j*2*pi/n
            f=Vector((cos(a),sin(a),0))
            right=Vector((-sin(a),cos(a),0))
            up=Vector((0,0,1))
            start=Vector((0,0,z))+up*rnd(-.19,.24)
            l=length*rnd(.79,1.237)
            tip=start+(f-up*rnd(.06,.59))*l
            mid=start.lerp(tip,.64)-up*(l*.066)
            lo=rnd(-.13,.14)
            for idx,vector in enumerate([right+up*lo,up*.54+right*.18]):
                size=l*(.533 if idx==0 else .464)
                k=len(vs)
                vs.extend([start-vector*size*.8,start+vector*size*.8,mid-vector*size,mid+vector*size,tip-vector*size*.76,tip+vector*size*.76])
                uv.extend([(0,0),(1,0),(0,.64),(1,.64),(0,1),(1,1)])
                fs.extend([(k,k+2,k+3,k+1),(k+2,k+4,k+5,k+3)])
    geo('Benadelung',vs,fs,m,True,uv=uv)
spare_state=random.getstate()
high_tree('FichteDetail',13.6,2.88,P,'fir')
high_tree('LarchDetail',12.,2.3,L,'amber',True)
random.setstate(spare_state)
for name in ['SteinA','SteinB']:
    group(name)
    bm=bmesh.new();bmesh.ops.create_icosphere(bm,subdivisions=2,radius=1)
    bm.verts.ensure_lookup_table();bm.verts.index_update()
    v=[];f=[]
    for v0 in bm.verts:
        x,y,z=v0.co
        w=rnd(.82,1.16)
        v.append(((x+.17*z)*w*1.98,y*w*1.53,(z+.21)*w*(2.32 if name=='SteinA' else 1.07)))
    for face in bm.faces:
        f.append([j.index for j in face.verts])
    bm.free()
    geo(name,v,f,ST)
group('Bueschel')
vs=[];fs=[]
for i in range(24):
    a=rnd(0,2*pi);r=rnd(.02,.53);h=rnd(.178,.549)
    x=cos(a)*r;y=sin(a)*r;q=rnd(.017,.046)
    k=len(vs);vs.extend([(x-q*cos(a),y-q*sin(a),-.13),(x+q*cos(a),y+q*sin(a),-.13),(1.54*x,1.58*y,h)])
    fs.append((k,k+1,k+2))
geo('Halme',vs,fs,A)
# pit garages. Track lies to local -X.
group('Boxen')
box((4.15,0,2.01),(8.3,9.97,4.2),W,.048)
box((4.4,0,5.613),(8.81,10.02,3.21),B,.039)
box((-.025,0,5.638),(.12,9.95,2.45),G,.017)
for y in points(-4.99,4.99,11):
    box((-.08,y,5.645),(.154,.085,2.64),J)
for i in [-1,1]:
    y=i*2.35
    box((-.061,y,1.709),(.15,4.37,3.43),PE,.016)
    box((-.147,y,1.59),(.086,3.94,3.08),B)
    for h in points(.2,3.05,13):box((-.193,y,h),(.022,3.91,.042),J)
    box((-.22,y,2.237),(.061,3.76,.51),G)
    box((-.229,y,3.432),(.043,3.968,.061),GL)
    box((-.152,4.85*i,2.),(.32,.33,4.),DR)
box((2.1,0,3.918),(10.65,10,.34),B,.059)
box((-3.25,0,3.94),(.105,10,.203),Y)
box((2.76,0,7.37),(12.48,10.04,.333),U,.035)
box((-3.52,0,7.44),(.11,10,.173),B)
for y in [-4.86,0,4.86]:
    rod((-.22,y,4.2),(-2.87,y,7.21),(.161,.16),J)
    rod((-.22,y,6.89),(-2.87,y,7.24),(.161,.16),J)
    box((-2.636,y,4.593),(.068,.091,1.34),J)
for z in [4.63,5.134]:box((-2.636,0,z),(.095,9.97,.055),J)
# grandstands and crowds
group('Tribune')
for j in range(10):
    x=-.77*j-.47;z=.63+.451*j
    box((x,0,z/2-.14),(.793,9.98,z+.28),B)
    box((x,0,z),(.802,9.98,.077),W)
    for seat in [-3.02,3.012]:
        box((x,seat,z+.037),(.763,.438,.019),J)
        box((x+.297,seat,z+.019),(.092,.418,.016),Y)
from audience import audience
audience()
for yy in [-4.93,-3.04,3.04,4.93]:
    beam((-.116,yy,.028),(-.116,yy,1.53),.036,J,8)
    beam((-.116,yy,1.53),(-7.431,yy,5.791),.034,J,8)
    for j in [2,5,8]:
        beam((-.116-j*.77,yy,.653+j*.445),(-.116-j*.77,yy,1.518+j*.45),.026,J,7)
for z in [1.01,1.456]:
    beam((-.099,4.972,z),(-.099,-4.972,z),.032,J,8)
for y in (-4.976,4.976):
    box((-7.813,y,4.1),(.21,.21,8.6),J)
    rod((-7.79,y,6.94),(.323,y,8.23),(.123,.112),J)
    rod((-7.731,y,4.665),(-5.249,y,7.45),(.16,.18),J)
box((-3.79,0,7.839),(8.83,10.015,.207),W,.027,(0,-.095,0))
box((.613,0,8.223),(.141,10,.44),B)
box((.695,0,8.146),(.041,10,.156),Y)
# sponsor flags (upright, wind-shaped and slightly arched)
F=material('Fahne','ffffff',.08,.61,texture='flag')
group('Fahne')
beam((0,0,-.17),(0,0,7.61),.051,J,8,.029)
vs=[];uv=[];fs=[]
for i in range(17):
    t=i/16
    for j in range(6):
        u=j/5
        vs.append((.033+u*.863+.24*t**4,.09*sin(t*9+u*2)*u,1.322+t*6.342-.388*u*u*t**6))
        uv.append((t,1-u))
        if i and j:
            k=i*6+j;fs.append((k-7,k-6,k,k-1))
geo('Stoff',vs,fs,F,True,uv=uv)
# lamps, posts, safety barriers
group('Lampe')
beam((0,0,-.28),(0,0,8.01),.132,J,8,.084)
rod((0,0,7.91),(-1.312,0,8.68),(.134,.113),J)
box((-1.863,0,8.735),(1.447,.548,.178),B,.05)
box((-1.927,0,8.625),(1.263,.491,.072),GL,.016)
box((0,0,1.03),(.306,.304,2.23),B,.047)
box((0,0,1.925),(.312,.312,.264),Y)
group('Pfosten')
box((0,0,.38),(.136,.102,1.184),J,.012)
box((0,0,.893),(.16,.135,.129),U)
box((0,0,.902),(.167,.146,.069),R)
group('Leitpfahl')
box((0,0,.468),(.15,.125,1.187),W,.015)
box((0,0,.795),(.154,.134,.243),B)
box((0,0,.807),(.089,.145,.136),Y)
group('Kegel')
box((0,0,.04),(.46,.46,.08),B,.021)
beam((0,0,.081),(0,0,.64),.172,R,12,.052)
beam((0,0,.291),(0,0,.43),.133,U,12,.102)
# covered straight (gallery) support
group('Pfeiler')
box((0,0,3.388),(.646,.916,7.198),W,.058)
box((0,0,1.037),(.761,1.09,2.215),B,.047)
box((0,0,1.704),(.773,1.105,.271),Y)
rod((0,0,5.068),(-2.1,0,6.62),(.431,.661),W,.046)

# overhead steel gantry
group('Bruecke')
for sig in (-1,1):
    for y in (-.613,.613):
        for x in (-.275,.275):
            box((sig*8.766+x,y,3.555),(.159,.153,7.83),J)
        for i in range(7):
            rod((sig*8.48,y,i+.32),(sig*9.047,y,i+1.32),(.102,.103),J)
        for z in [5.67,7.72]:box((0,y,z),(18.211,.167,.176),J)
    box((sig*8.76,0,1.187),(1.371,2.4,2.876),B,.112)
    box((sig*8.76,0,1.945),(1.392,2.412,.296),Y)
    box((sig*8.76,0,3.998),(.72,1.377,3.28),B,.067)
    box((sig*8.76,-.702,4.028),(.281,.019,2.76),Y)
for y in [-.646,.646]:
    for j in range(13):
        rod((-9.+j*1.38,y,5.75),(-7.62+j*1.38,y,7.59),(.079,.081),J)
box((0,0,6.682),(17.16,1.352,2.076),B,.034)
box((0,-.694,5.717),(16.971,.083,.061),GL)
group('Ampel')
box((0,0,0),(3.916,.431,.783),PE,.062)
for i in [-2,-1,0,1,2]:
    beam((i*.734,-.211,0),(i*.734,-.395,0),.309,J,16)
    beam((i*.734,-.395,0),(i*.734,-.411,0),.266,K,16)
for v in [-1,1]:box((v*1.423,0,.512),(.117,.243,.443),J)
group('Chalet')
box((0,0,2.8),(9,7,6.3),W,.064)
for i in [-1,1]:
    box((2.61*i,0,6.997),(5.926,9.24,.3),PE,.058,(0,.416*i,0))
    solid('Giebel',[(-4.52,i*3.58,5.867),(4.52,i*3.58,5.867),(0,i*3.58,8.098)],(0,-i*.172,0),K)
    for x in [-3.1,-1.03,1.03,3.1]:
        for z in (1.506,4.177):
            box((x,3.558*i,z),(1.26,.162,1.538),K)
            box((x,3.639*i,z),(1.041,.071,1.337),G)
            box((x,3.683*i,z),(.068,.041,1.34),U)
    box((0,4.25*i,3.11),(9.312,1.532,.231),K)
    box((0,4.91*i,3.759),(9.33,.16,.126),DR)
    for x in points(-4.548,4.548,29):
        box((x,4.911*i,3.404),(.193,.107,.752),K)
box((2.11,-2.87,7.631),(.81,.8,2.69),DR)
group('Seilbahn')
box((0,0,1.021),(2.93,2.38,2.122),R,.287,steps=4)
box((0,0,1.237),(2.97,2.411,1.12),G,.183)
for x in [-1.169,0,1.169]: box((x,0,1.244),(.076,2.46,1.169),B)
box((0,0,2.107),(2.822,2.222,.139),J,.05)
rod((0,0,2.109),(.812,0,3.4),(.126,.217),B)
rod((.812,0,3.4),(0,0,5.07),(.124,.213),B)
box((0,0,5.081),(1.079,.311,.245),J,.053)
group('Mast')
for a in [-1,1]:
    for b in [-1,1]:
        rod((a*2.35,b*2.35,-3),(a*.65,b*.65,32),(.39,.39),J)
        for j in range(7):
            r=2.35-.243*j
            z=j*5-3
            rod((a*r,b*r,z),(-a*(r-.243),b*(r-.243),z+5),(.17,.17),J)
            rod((a*r,b*r,z),(a*(r-.243),-b*(r-.243),z+5),(.17,.17),J)
box((0,0,32),(2.7,11,.778),J)
for i in [-1,1]:box((0,4.78*i,32.53),(4.75,.728,.594),B)
group('Ballon')
layers=[(3.1,1.58),(4.68,2.178),(7,3.87),(10,6.08),(13,7.561),(15.9,8.01),(18.16,7.652),(20.69,6.56),(22.58,4.47),(23.73,2.05),(23.86,0)]
for j in range(24):
    grid('Hülle',[[(cos(a)*(r+.105*sin((a*24)%.000001)),sin(a)*r,z) for a in points(j*pi/12,(j+1)*pi/12,4)] for z,r in layers],[R,R,U,U,B,B][j%6],True)
    if j%6==0:
        ang=j*pi/12
        beam((1.58*cos(ang),1.58*sin(ang),3.12),(.75*cos(ang),.75*sin(ang),.842),.058,B)
box((0,0,.513),(1.792,1.792,1.287),K,.172)
beam((0,0,1.837),(0,0,3.697),.214,GL,8,.691)
for i,n in enumerate(list(groups)):
    ob=merge(n)
    ob.location=((i%5)*24,(i//5)*23,0)
bpy.ops.object.select_all(action='DESELECT')
save('Silbersee_Module')
export('module')
