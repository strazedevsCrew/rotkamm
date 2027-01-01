"""Workshop and pit tools. The crew itself comes from mechaniker.py.
One unit is one metre. +Y faces forwards, the pit lane is at -X.
Props in source/werkstatt are CC0 models from Poly Haven."""
from pathlib import Path
import math,sys
sys.path.insert(0,str(Path(__file__).parent))
from meshlib import *
PROPS=Path(__file__).resolve().parent/'source'/'werkstatt'
material('Kniefeld','101823',.03,.82,norm='metal',ns=.52)
material('Reflex','d9f22c',.03,.36,.12)
material('Kalk','ebeef1',.12,.42)
material('Kunststoff','12181f',.02,.44)
material('Gummi','14171b',.0,.78)
material('Lackiert','d3d9db',.05,.38,.0,.25)
material('Wand','b9c2c7',.12,.47)
material('Sockel','1c2c3d',.18,.43,.0,.2)
material('Email','24364a',.3,.3,.0,.45)
material('DunklerStahl','3a444e',.8,.38)
material('Alu','a9b2b8',.88,.3)
material('Edelstahl','b9bfc3',.95,.24,norm='metal',ns=.25)
material('Chrom','ebeff1',.95,.13)
material('Gold','d09a38',.85,.28)
material('Rot','c8281b',.1,.34,.0,.55)
material('Felge','20252b',.7,.33)
material('Gasflasche','3f4d48',.1,.42,.0,.3)
material('Blaulicht','8ee9ff',.04,.17,3.)
material('Lampe','f1f3fc',.02,.31,3.8)
front=((-1,0,0),(0,0,1),(0,1,0))
back=((1,0,0),(0,0,1),(0,-1,0))
wall=((0,-1,0),(0,0,1),(-1,0,0))

def unwrap(name):
    """Box mapping in metres for everything that has no coordinates yet."""
    bpy.context.view_layer.update()
    for o in groups[name]:
        if o.type!='MESH' or o.data.uv_layers:continue
        uv=o.data.uv_layers.new(name='UVMap');me=o.data
        for f in me.polygons:
            n=o.matrix_world.to_3x3()@f.normal;a,b,c=map(abs,n)
            for i in f.loop_indices:
                x,y,z=o.matrix_world@me.vertices[me.loops[i].vertex_index].co
                uv.data[i].uv=(y*2,z*2) if a>max(b,c) else ((x*2,z*2) if b>c else (x*2,y*2))
def prop(name,at,turn=0.,size=1.,ratio=1.,only=None,rot=None,above=None):
    """Poly Haven model, placed on the floor or wall and thinned out."""
    before=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(PROPS/name/(name+'.gltf')))
    got=[o for o in bpy.data.objects if o not in before];bpy.context.view_layer.update()
    keep=[o for o in got if o.type=='MESH' and o.data.materials and (only is None or o.name.split('.')[0] in only)]
    place=Matrix.Translation(Vector(at))@(rot.to_4x4() if rot else Matrix.Rotation(radians(turn),4,'Z'))@Matrix.Scale(size,4)
    mid=Vector((0,0,0))
    if only:mid=sum((o.matrix_world@Vector(c) for o in keep for c in o.bound_box),Vector())/(8*len(keep))
    for o in keep:
        mw=o.matrix_world.copy();o.parent=None
        if o.data.users>1:o.data=o.data.copy()
        if above:
            # without the stand
            bm=bmesh.new();bm.from_mesh(o.data);bm.transform(mw);bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,0,above),plane_no=(0,0,1),clear_inner=True)
            bm.transform(Matrix.Translation((0,0,-above)));bm.to_mesh(o.data);bm.free();mw=Matrix.Identity(4)
        o.data.transform(place@Matrix.Translation(-mid)@mw);o.matrix_world=Matrix.Identity(4)
        for l in o.data.uv_layers:l.name='UVMap';break
        while len(o.data.uv_layers)>1:o.data.uv_layers.remove(o.data.uv_layers[-1])
        if ratio<1:m=o.modifiers.new('x','DECIMATE');m.ratio=ratio
        groups.setdefault('Requisiten',[]).append(o)
    for o in got:
        if o not in keep:bpy.data.objects.remove(o,do_unlink=True)
def screen(name,at,w,h):
    """Lit monitor picture facing the pit lane."""
    m=bpy.data.materials.new(name);m.use_nodes=True;nd=m.node_tree.nodes;bs=nd.get('Principled BSDF')
    t=nd.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(PROPS/(name+'.png')));t.image.pack()
    bs.inputs['Base Color'].default_value=(.01,.012,.015,1);bs.inputs['Roughness'].default_value=.5;bs.inputs['Specular IOR Level'].default_value=.2
    m.node_tree.links.new(t.outputs[0],bs.inputs['Emission Color']);bs.inputs['Emission Strength'].default_value=1.15
    materials[name]=m;x,y,z=at
    # Seen from the lane the picture runs from +Y to -Y.
    geo(name,[(x,y+w/2,z-h/2),(x,y-w/2,z-h/2),(x,y-w/2,z+h/2),(x,y+w/2,z+h/2)],[(3,2,1,0)],name,uv=[(0,0),(1,0),(1,1),(0,1)])
def lathe(rows,mt,at,axis='z',n=40):
    def put(r,h,a):
        p=(r*cos(a),r*sin(a),h) if axis=='z' else (h,r*cos(a),r*sin(a))
        return tuple(at[i]+p[i] for i in range(3))
    grid('Drehteil',[[put(r,h,a) for a in points(0,2*pi,n+1)[:-1]] for r,h in rows],mt,True,True)

def tooling():
    # Nose at the origin, body towards -Y, pistol grip below the rear half.
    group('Schrauber')
    def turn(rows,mt,n=28):grid('Gehäuse',[[(r*cos(a),-y,r*sin(a)) for a in points(0,2*pi,n+1)[:-1]] for y,r in rows],mt,True,True)
    turn([(.0,.018),(.0,.040),(.004,.044),(.034,.044),(.038,.041),(.040,.030),(.052,.027)],'Chrom')
    turn([(.0005,.0),(.0005,.030),(.016,.027)],'Kunststoff')
    turn([(.050,.027),(.052,.034),(.060,.036),(.066,.036),(.070,.030)],'Gold')
    turn([(.066,.030),(.070,.045),(.088,.056),(.108,.059),(.112,.059)],'Alu')
    turn([(.110,.0585),(.113,.0635),(.196,.0635),(.199,.0585)],'Gummi')
    for k in range(7):turn([(.119+k*.0112,.063),(.121+k*.0112,.0658),(.1245+k*.0112,.0658),(.1265+k*.0112,.063)],'Gummi',24)
    turn([(.197,.0585),(.200,.066),(.212,.0695),(.300,.0695),(.322,.066),(.336,.055),(.341,.040),(.342,.0)],'Rot')
    turn([(.226,.0697),(.228,.0712),(.246,.0712),(.248,.0697)],'Reflex')
    turn([(.3415,.0),(.3415,.026),(.350,.026),(.352,.022),(.352,.0)],'DunklerStahl',20)
    for a in points(0,2*pi,7)[:-1]:beam((.052*cos(a),-.204,.052*sin(a)),(.052*cos(a),-.1975,.052*sin(a)),.0055,'Chrom',8)
    # grip with finger grooves, trigger and guard
    rows=[]
    for q in points(0,1,15):
        y=-.272-.030*q;z=-.045-.172*q;w=.0195+.0025*sin(q*pi);d=.027+.0022*cos(q*25)*(q>.1)*(q<.85)+.003*q
        rows.append([(w*cos(a),y+d*sin(a),z) for a in points(0,2*pi,21)[:-1]])
    grid('Griff',rows,'Gummi',True,True)
    box((0,-.302,-.222),(.052,.070,.016),'Kunststoff',.005)
    box((0,-.243,-.088),(.015,.014,.034),'Gold',.004,rot=(.17,0,0))
    pipe([(0,-.255,-.062),(0,-.216,-.072),(0,-.208,-.100),(0,-.226,-.128),(0,-.262,-.132)],.0042,'DunklerStahl',8)
    beam((0,-.301,-.226),(0,-.301,-.258),.0135,'Gold',6);beam((0,-.301,-.240),(0,-.301,-.266),.0105,'Chrom',16)
    box((0,-.262,.071),(.030,.052,.010),'Kunststoff',.003);box((0,-.262,.0765),(.018,.034,.002),'Blaulicht')
    caption('ROTKAMM',(.0702,-.262,.0),.021,'Kalk',((0,1,0),(0,0,1),(1,0,0)),1.,1)
    caption('ROTKAMM',(-.0702,-.262,.0),.021,'Kalk',((0,-1,0),(0,0,1),(-1,0,0)),1.,1)
    # Built-in air jack: foot, rod, cylinder
    group('Luftheber')
    lathe([(0,0),(.055,0),(.058,.004),(.058,.010),(.030,.014),(.024,.020),(0,.020)],'DunklerStahl',(0,0,0),n=28)
    lathe([(.058,.0),(.0605,.003),(.0605,.006),(.058,.009)],'Gummi',(0,0,0),n=28)
    lathe([(.021,.018),(.021,.135)],'Chrom',(0,0,0),n=24)
    lathe([(.021,.132),(.033,.134),(.034,.140),(.034,.23),(.0,.23)],'Alu',(0,0,0),n=28)
    lathe([(.034,.15),(.0362,.152),(.0362,.158),(.034,.16)],'Rot',(0,0,0),n=28)

def wheel(x,y,z,tint,lying=True,turn=0.):
    """Spare wheel. Lying flat on a trolley or standing in the rack."""
    ax='z' if lying else 'x'
    tyre=[(.222,-.118),(.232,-.136),(.262,-.146),(.315,-.143),(.338,-.130),(.349,-.108),(.3515,-.06),(.3515,.06),(.349,.108),(.338,.130),(.315,.143),(.262,.146),(.232,.136),(.222,.118)]
    lathe(tyre,'Gummi',(x,y,z),ax,44)
    for h in (-.1435,.1435):lathe([(.286,h),(.2865,h*1.012),(.293,h*1.012),(.2935,h)],tint,(x,y,z),ax,44)
    lathe([(.222,-.120),(.216,-.122),(.205,-.10),(.197,.02),(.204,.108),(.216,.121),(.222,.119)],'Felge',(x,y,z),ax,44)
    lathe([(0,.062),(.052,.062),(.058,.055),(.058,.0),(0,.0)],'Felge',(x,y,z),ax,24)
    lathe([(0,.070),(.022,.070),(.026,.064),(.026,.058)],'Gold',(x,y,z),ax,6)
    for k in range(10):
        a=turn+k*pi/5
        for da in (-.10,.10):
            def p(r,h,t):
                q=(r*cos(t),r*sin(t),h) if lying else (h,r*cos(t),r*sin(t))
                return Vector((x+q[0],y+q[1],z+q[2]))
            A,B2=p(.05,.045,a+da*.4),p(.206,.082,a+da)
            rod(A,B2,(.011,.020),'Felge')
def spanner(y,z,length):
    x=4.683
    rod((x,y,z),(x,y,z-length),(.006,.011),'Chrom',.002)
    for q,r in ((z,.014),(z-length,.011)):
        beam((x-.004,y,q),(x+.004,y,q),r,'Chrom',14)
        beam((x-.0052,y,q),(x+.0052,y,q),r*.58,'Kunststoff',6)
def drawers(x,y,z,d,w,h,rows,body,face,handle='Alu'):
    """Steel cabinet with separate fronts; x is the front face."""
    box((x+d/2,y,z+h/2),(d,w,h),body,.008)
    top=z+h-.02
    total=sum(rows)
    for r in rows:
        k=(h-.04)*r/total
        box((x-.006,y,top-k/2),(.018,w-.036,k-.009),face,.004)
        box((x-.022,y,top-.024),(.018,w-.10,.011),handle,.003)
        box((x-.0165,y,top-.030),(.008,w-.10,.018),'Kunststoff')
        top-=k

def station():
    group('Werkstatt')
    # ---- back wall: insulated panels on a dark base, light line between them
    box((4.94,0,1.94),(.20,9.79,4.14),'Sockel',.01)
    n=8;w=9.60/n
    for i in range(n):
        y=-4.8+w*(i+.5)
        box((4.828,y,2.62),(.030,w-.014,2.44),'Wand',.006)
        box((4.828,y,.66),(.030,w-.014,1.24),'Sockel',.006)
        for z in (1.46,3.78):
            for dy in (-w/2+.05,w/2-.05):beam((4.815,y+dy,z),(4.809,y+dy,z),.008,'DunklerStahl',8)
    box((4.806,0,1.335),(.018,9.6,.050),'Reflex',.003)
    box((4.800,0,.05),(.05,9.6,.10),'Kunststoff',.006)
    for i in (-1,1):
        box((4.735,i*4.72,1.94),(.215,.17,4.16),'DunklerStahl',.012)
        box((4.62,i*4.72,.62),(.045,.20,1.24),'Reflex',.012)
        for j in range(6):box((4.594,i*4.72,.12+j*.2),(.008,.19,.075),'Kunststoff',rot=(.55,0,0))
        box((4.775,i*2.39,3.86),(.07,4.3,.05),'Lampe',.012)
    caption('ROTKAMM',(4.806,0,3.43),.50,'Sockel',wall,1.08,0)
    # ---- monitors on wall arms
    for y,name in ((1.62,'monitor_zeiten'),(-1.62,'monitor_reifen')):
        box((4.70,y,2.42),(.05,1.72,.99),'Kunststoff',.012)
        box((4.673,y,2.42),(.006,1.66,.932),'Kunststoff')
        screen(name,(4.668,y,2.425),1.62,.911)
        box((4.76,y,2.42),(.09,.34,.26),'DunklerStahl',.01)
        box((4.672,y-.77,1.945),(.004,.02,.006),'Blaulicht')
    # ---- tool board between the monitors
    box((4.80,0,2.22),(.03,1.30,1.24),'DunklerStahl',.006)
    box((4.782,0,2.22),(.010,1.24,1.18),'Email',.003)
    for k in range(9):spanner(-.54+k*.072,2.74,.150+.022*k)
    for k in range(6):
        y=.20+k*.075
        rod((4.683,y,2.75),(4.683,y,2.62-.01*k),(.022,.022),'Rot' if k%2 else 'Reflex',.006);beam((4.683,y,2.62-.01*k),(4.683,y,2.47-.02*k),.0042,'Chrom',8)
    for k in range(8):beam((4.77,-.52+k*.066,2.18),(4.66,-.52+k*.066,2.18),.014+.0017*k,'Chrom',14)
    box((4.72,-.285,2.145),(.115,.56,.012),'DunklerStahl',.003)
    for y,l in ((.20,.34),(.32,.40),(.44,.30)):
        rod((4.683,y,2.27),(4.683,y,2.27-l),(.019,.019),'Chrom',.004);box((4.683,y,2.27),(.028,.040,.055),'DunklerStahl',.008);rod((4.683,y,2.27-l),(4.683,y,2.27-l-.11),(.027,.027),'Gummi',.008)
    box((4.74,.33,2.36),(.07,.42,.012),'DunklerStahl',.003)
    # a torque wrench, two hammers
    for y in (-.50,-.36):
        rod((4.683,y,2.03),(4.683,y,1.74),(.018,.024),'Rot',.006);box((4.683,y,2.04),(.034,.105,.034),'DunklerStahl',.007)
    # ---- bench with drawers
    box((4.40,0,.935),(.84,4.30,.045),'Edelstahl',.006)
    box((4.786,0,1.02),(.02,4.30,.14),'Edelstahl',.003)
    for k,y in enumerate((-1.74,-.87,0.,.87,1.74)):
        drawers(4.02,y,.10,.74,.835,.81,(1,1,1.5,2.) if k%2 else (1,1,1,1,1.4),'Email','Lackiert' if k!=2 else 'Reflex')
    box((4.42,0,.05),(.70,4.22,.10),'Kunststoff')
    # ---- tall lockers
    for i in (-1,1):
        for q in (0,1):
            y=i*(2.62+q*.62)
            box((4.45,y,1.02),(.60,.605,1.94),'Email',.010)
            box((4.142,y,1.04),(.020,.575,1.86),'Lackiert',.006)
            for j in range(5):
                for z in (.30,1.72):box((4.131,y,z+j*.026),(.006,.30,.010),'Kunststoff')
            box((4.120,y-.22*i,1.06),(.026,.024,.17),'DunklerStahl',.006)
            caption('0%d'%(1+q+(0 if i>0 else 2)),(4.131,y+.0,1.52),.13,'Sockel',wall,1.,1)
    # ---- tyre trolleys with a full set of wheels each
    for i in (-1,1):
        for q in range(2):
            x,y=3.20,i*(2.78+q*.82)
            box((x,y,.155),(.66,.70,.035),'DunklerStahl',.006)
            for dx in (-.27,.27):
                for dy in (-.28,.28):
                    beam((x+dx,y+dy-.016,.062),(x+dx,y+dy+.016,.062),.058,'Gummi',18);box((x+dx,y+dy,.115),(.05,.05,.05),'Alu',.004)
            for k in range(3):wheel(x,y,.325+k*.299,'Reflex' if i>0 else 'Kalk',True,k*.21+q)
            pipe([(x+.30,y-.30,.17),(x+.37,y-.30,1.18),(x+.37,y+.30,1.18),(x+.30,y+.30,.17)],.014,'Reflex',10)
    # ---- wheel rack above the lockers
    for i in (-1,1):
        for dx in (4.28,4.66):box((dx,i*3.12,2.055),(.03,1.62,.03),'DunklerStahl',.004)
        for k in (-1,0):
            wheel(4.47,i*3.235+(k+.5)*.71,2.425,'Kalk' if i>0 else 'Reflex',False,k*.3)
    # ---- nitrogen bottles on a cart
    for j in (0,1):
        x,y=3.86,-1.62-j*.27
        lathe([(0,.03),(.100,.03),(.114,.045),(.114,1.22),(.104,1.30),(.074,1.37),(.040,1.41),(.036,1.45),(0,1.45)],'Gasflasche',(x,y,.06),n=30)
        lathe([(.1145,1.06),(.1155,1.062),(.1155,1.15),(.1145,1.152)],'Kalk',(x,y,.06),n=30)
        beam((x,y,1.50),(x,y,1.60),.020,'Gold',14);beam((x-.05,y,1.585),(x+.055,y,1.585),.015,'Gold',12)
        beam((x+.055,y,1.585),(x+.062,y,1.585),.032,'Rot',14)
        for dy,z in ((-.045,1.63),(.045,1.63)):
            beam((x-.05,y+dy,z),(x-.082,y+dy,z),.034,'Gold',20);beam((x-.082,y+dy,z),(x-.084,y+dy,z),.030,'Kalk',20);rod((x-.085,y+dy,z),(x-.085,y+dy+.018,z+.012),(.002,.004),'Rot')
    pipe([(3.81,-1.62,1.56),(3.70,-1.60,1.30),(3.72,-1.45,.60),(3.66,-1.30,.07),(3.35,-1.0,.018),(2.9,-1.15,.015),(2.35,-1.9,.015),(2.1,-2.9,.015)],.011,'Gummi',8)
    for z in (.38,1.0):pipe([(3.74,-1.50,z),(3.72,-1.755,z),(3.74,-2.01,z),(3.98,-2.02,z),(3.99,-1.49,z)],.008,'DunklerStahl',8,True)
    box((3.88,-1.755,.04),(.32,.62,.045),'DunklerStahl',.006)
    # ---- gantry with reels for the air guns. crew.gd hangs the hoses here.
    for i in (-1,1):
        for z in (3.65,3.838):beam((4.7,i*3.26,z),(-1.93,i*3.26,z),.028,'Alu',12)
        for k in range(13):
            a=4.62-k*.5;z=3.838 if k%2 else 3.65
            beam((a,i*3.26,z),(a-.5,i*3.26,7.488-z),.011,'Alu',8)
        box((.012,i*3.26,3.585),(3.86,.20,.075),'DunklerStahl',.010)
        box((.012,i*3.26,3.543),(3.74,.14,.018),'Lampe',.005)
        for j in (-1,1):
            x=1.85*j;y=i*3.26
            box((x,y,3.47),(.10,.17,.25),'DunklerStahl',.008)
            for dy in (-.075,.075):beam((x,y+dy-.007,3.40),(x,y+dy+.007,3.40),.155,'Reflex',30)
            beam((x,y-.07,3.40),(x,y+.07,3.40),.118,'Gummi',28);beam((x,y-.095,3.40),(x,y+.095,3.40),.030,'Alu',16)
            beam((x,y,3.30),(x,y,3.24),.020,'Gold',12)
        for dx in (-1.5,1.5):beam((dx,i*3.26,3.838),(dx,i*3.26,4.2),.014,'DunklerStahl',8)
    # drain in front of the bench
    box((2.36,0,.006),(.16,9.4,.010),'DunklerStahl',.002)
    for k in range(94):box((2.36,-4.65+k*.1,.0125),(.12,.022,.004),'Kunststoff')
    # ---- Poly Haven props
    prop('tool_cart',(3.05,1.55,0),97,.92,.34)
    prop('metal_tool_chest',(4.44,-1.30,.958),-90,.92,.5)
    prop('bench_vice_01',(4.20,1.86,.958),-90,1.,.6)
    prop('korean_fire_extinguisher_01',(4.52,4.28,0),-90,1.15,.5,above=.175)
    prop('korean_fire_extinguisher_01',(4.52,-4.28,0),-90,1.15,.5,above=.175)
    prop('metal_stool_01',(3.62,.52,0),20,.80,.5)
    prop('plastic_crate_02',(4.44,.98,.958),84,.92,.5)
    prop('lubricant_spray',(4.22,.44,.958),40,1.5,.5);prop('lubricant_spray',(4.28,.33,.958),150,1.5,.5)
    prop('ratchet_wrench',(4.16,-.34,.975),0,1.1,.3,rot=Matrix.Rotation(radians(90),3,'X')@Matrix.Rotation(radians(25),3,'Y'))
    prop('plastic_jerrycan',(3.02,.94,.0),10,1.1,.4)
    prop('power_box_01',(4.79,3.97,1.70),-90,1.5,.25)
    prop('security_camera_01',(4.60,-4.35,3.35),-60,1.,.3)
    prop('wall_clock',(4.80,0.,3.02),-90,1.25,.6)
    for k in range(4):prop('modular_airduct_rectangular_01',(4.30,-3.6+k*2.4,3.86),0,1.0,.16,['modular_airduct_rectangular_01_double_01' ],rot=Matrix.Diagonal((.80,2.05,.62)))
    for y in (-2.3,1.2):prop('modular_airduct_rectangular_01',(4.016,y,3.86),0,.9,1.,['modular_airduct_rectangular_01_vent_01'],rot=Matrix.Rotation(radians(-90),3,'Z'))
    unwrap('Werkstatt')
    groups.pop('Shell',None)

def stub():
    # +X points towards the outside of the car. Mirror on the left.
    group('Nabe')
    def axis(a,b,r,mt,n=32,y=0,z=0):
        beam((a,y,z),(b,y,z),r,mt,n)
    axis(-.299,.006,.034,'DunklerStahl')
    axis(-.093,-.059,.066,'Kunststoff')
    for j in range(7):
        x=-.085+.012*j
        axis(x,x+.006,.055+.004*j,'Gummi')
    axis(-.024,.018,.118,'DunklerStahl',48)
    axis(.012,.036,.105,'Alu',48)
    axis(.028,.073,.078,'Email',40)
    axis(.073,.092,.067,'Chrom',32)
    axis(.089,.107,.04,'Gold',12)
    axis(.107,.127,.027,'DunklerStahl',24)
    axis(.126,.131,.021,'Kunststoff',24)
    for i in range(7):axis(.106+i*.003,.108+i*.003,.028,'Alu',24)
    for i in range(5):
        a=i*2*pi/5.
        y,z=.051*cos(a),.051*sin(a)
        axis(.092,.096,.0089,'DunklerStahl',16,y,z)
        axis(.096,.116,.0052,'Alu',12,y,z)
        axis(.116,.118,.0041,'DunklerStahl',8,y,z)

if __name__=='__main__':
    tooling()
    station()
    stub()
    for name in list(groups):
        if name not in ('Werkstatt','Requisiten') and groups[name]:unwrap(name)
    parts={name:merge(name) for name in list(groups) if groups[name]}
    parts={n:o for n,o in parts.items() if o}
    for o in list(scn.objects):
        if o not in parts.values():print('LEFT',o.name);bpy.data.objects.remove(o)
    export('boxenteam')
    print('GLB',(OUT/'boxenteam.glb').stat().st_size)
    parts['Schrauber'].location=(-1.6,0,1.);parts['Nabe'].location=(-.85,1.38,.512);parts['Luftheber'].location=(-.58,1.,0)
    save('Boxenteam')
