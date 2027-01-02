"""ROTKAMM | Blender 4.5, run from repository root with --background --disable-autoexec --factory-startup -P build/eifel/baeume.py
Build order: python build/eifel/baeume_bild.py quellbilder -> Blender -> ...bild.py zweige
-> Godot test/wald.gd -- backen -> ...bild.py fern -> texture reimport -> Godot test/wald.gd.
CC0 1.0 sources, local geo/wald:
  ambientcg.com : LeafSet019, LeafSet024, LeafSet014, LeafSet016, Bark006, Bark012.
  polyhaven.com : fir_tree_01, pine_sapling_medium (twig & bark texture sets).
No external .blend scripts or linked libraries are needed.
"""
import bpy
import random
import json
import struct
import sys
import numpy as np
from pathlib import Path
from mathutils import Vector as V
from math import sin, cos, pi, tau

ROOT = Path(__file__).resolve().parents[2]
TMP = ROOT/'geo/wald/bau'
OUT = ROOT/'game/assets'
R = random.Random()
u = R.uniform
Z = V((0,0,1))
O = V((0,0,0))


def render_spray(k, scans):
    """Orthographic cutout renderer inside Blender. Project scans and curved twigs
    into a common depth buffer. MRT layout = sRGB, coverage, normal XY, transmission."""
    N = 2048
    R.seed(794+k)
    fir = k < 4 or k == 10
    dense = k >= 10
    patches = []
    def twig(start,end,width):
        patches.append((start,end,width,None,0))
    def leaf(start, angle, length):
        if fir:
            kind = 'pine' if k==3 else ('fir' if R.random()<.30 else '19')
            key = kind+'_'+str(R.randrange(3 if kind=='19' else 2))
        else:
            kind = '16' if k==7 else ('14' if k in (6,9) else '24')
            key = kind+'_'+str(R.randrange(9 if kind=='24' else 6))
        scan = scans[key]
        width = length*scan.shape[1]/scan.shape[0]*u(.52,1.14)
        end = start+V((sin(angle)*length,cos(angle)*length,u(-.04,.04)))
        patches.append((start,end,width,scan,angle))
    count = (12 if fir else 10) if not dense else 18
    axis = u(-.12,.12)
    root = V((.5,.008,0))
    for j in range(count):
        q = (j+1)/count
        tip = V((.5+axis*q+.025*sin(8*q),.01+.84*q,.02*sin(10*q)))
        twig(root,tip,.004+.015*(1-q))
        root = tip
        side = 1 if j%2==0 else -1
        length = (.17+.26*sin(q*pi)**.75)*u(.78,1.12)
        ang = side*u(.75,1.42)
        point = tip
        forks = (3 if fir else 5) if not dense else 7
        for t in range(forks):
            f = (t+1)/forks
            nxt = point+V((sin(ang)*length/forks,cos(ang)*length/forks,u(-.03,.03)))
            twig(point,nxt,.003+.006*(1-f))
            point = nxt
            for sign in (-1,1):
                if fir:
                    leaf(point,ang+sign*u(.3,.98),u(.12,.23)*(.68 if dense else 1))
                else:
                    a = ang+sign*u(.52,1.36)
                    p = point
                    for v in range(3 if not dense else 4):
                        step = p+V((sin(a)*.045,cos(a)*.045,u(-.021,.021)))
                        twig(p,step,.0028)
                        p = step
                        leaf(p,a+(-1)**v*u(.35,1.25),u(.062,.12)*(.65 if dense else 1.))
            ang *= .93
        leaf(point,ang,.16 if fir else .09)
    leaf(root,0,.18)
    # Fit the whole spray with guard pixels, keeping the petiole at bottom centre.
    sx = max(abs(p.x-.5)+w*.5 for a,b,w,*_ in patches for p in (a,b))
    sy = max(p.y+w*.5 for a,b,w,*_ in patches for p in (a,b))
    scale = V((.485/sx,.975/sy,1))
    canvas = np.zeros((N,N,7),'u1')
    depth = np.full((N,N),-5.,'f')
    for a,b,w,tex,angle in patches:
        d = b-a
        cross = V((d.y,-d.x,0)).normalized()*w
        center = V((.5,0,0))
        start = ((a-.5*cross-center)*scale+center)*N
        dx,dy = cross*scale*N,d*scale*N
        pts = [start,start+dx,start+dy,start+dx+dy]
        x0,y0 = [max(0,int(min(p[i] for p in pts))) for i in range(2)]
        x1,y1 = [min(N,1+int(max(p[i] for p in pts))) for i in range(2)]
        if x1<=x0 or y1<=y0: continue
        yy,xx = np.ogrid[y0:y1,x0:x1]
        xx,yy = xx-start.x+.5,yy-start.y+.5
        den = dx.x*dy.y-dx.y*dy.x
        s,t = (xx*dy.y-yy*dy.x)/den,(yy*dx.x-xx*dx.y)/den
        z = a.z+d.z*t
        dep = depth[y0:y1,x0:x1]
        mask = (s>=0)&(s<1)&(t>=0)&(t<1)&(z>dep)
        out = canvas[y0:y1,x0:x1]
        if tex is None:
            out[mask] = (87,72,48,255,124,142,12)
        else:
            idx = np.nonzero(mask)
            pix = tex[(255.999*(1-t[idx])).astype(int),(tex.shape[1]*s[idx]).astype(int)].astype('f')
            mask[idx] = pix[:,3]>95
            tilt = u(-.71,.71)
            pix[:,:3] *= u(.69,1.27)*(.79+.32*b.y)
            nx,ny = (pix[:,4]-128)*.64+tilt*128,(pix[:,5]-128)*.64+u(-60,60)
            pix[:,4] = 128+nx*cos(angle)+ny*sin(angle)
            pix[:,5] = 128+ny*cos(angle)-nx*sin(angle)
            pix[:,6] = u(60,125) if fir else u(130,236)
            pix[:,3] = np.where(pix[:,3]>95,255,0)
            out[mask] = np.clip(pix[pix[:,3]>0],0,255)
        dep[mask] = z[mask]
    print('Karte',k,round((canvas[:,:,3]>0).mean(),3),flush=True)
    return canvas[::-1]


if 'modelle' not in sys.argv:
    scans = dict(np.load(TMP/'scans.npz'))
    np.save(TMP/'karten.npy',np.stack([render_spray(i,scans) for i in range(12)]))

# Coordinates inside Blender are right handed with Z up. The glTF writer below
# preserves a single surface, smooth stem normals and deliberately bent leaf normals.
def axis(a):
    return V((cos(a),sin(a),0))


class Surface:
    def __init__(self):
        self.v, self.n, self.tex, self.info, self.f = [],[],[],[],[]

    def point(self,p,n,uv,data):
        self.v.append(tuple(p))
        self.n.append(tuple(n.normalized()))
        self.tex.append(uv)
        self.info.append(data)

    def quad(self):
        j = len(self.v)-4
        self.f.extend([(j,j+1,j+2),(j,j+2,j+3)])

    def limb(self, path, sides, bark, height):
        # Continuous circumference around slightly fluted stems. UV.y >= 1
        # carries unwrapped length to avoid stretching bark on long branches.
        radius = path[0][1]
        width = max(.55,tau*radius)
        accum = 0
        tangent = None
        for i,(p,r) in enumerate(path):
            d = (path[min(len(path)-1,i+1)][0]-path[max(i-1,0)][0]).normalized()
            if tangent is None:
                tangent = d.orthogonal().normalized()
            tangent = (tangent-tangent.dot(d)*d).normalized()
            bitangent = d.cross(tangent)
            if i:
                accum += (p-path[i-1][0]).length
            ao = (.47+.32*min(max(p.z,0)/1.6,1))*(1-.28*max(0,p.z/height))
            for j in range(sides+1):
                a = tau*j/sides
                n = tangent*cos(a)+bitangent*sin(a)
                q = p+n*r*(1+(.09 if p.z<.6 else .032)*sin(3*a+1.6*p.z))
                self.point(q,n,((bark+.018+.964*j/sides)/4,1+accum/width),
                           (ao,.38*max(0,p.z/height)**2))
                if i and j:
                    t = len(self.v)-1
                    self.f.extend([(t-sides-2,t-sides-1,t),(t-sides-2,t,t-1)])

    def spray(self,p,d,w,tile,ao,phase,h,rad,base):
        # Bend normals around both the crown and each spray. The envelope
        # contribution is shared by the two sides, including the underside.
        radial = V((p.x/rad,p.y/rad,(p.z-base)/(h-base)*1.45-.34))
        for x,t in ((0,0),(1,0),(1,1),(0,1)):
            q = p+w*(x-.5)+d*t
            normal = radial+Z*.46+((x-.5)*w+(t-.42)*d).normalized()*.56
            wind = .38*(max(0,q.z)/h)**2 + .34*t
            self.point(q,normal,((tile%4+.003+.994*x)/4,(tile//4+.997-.994*t)/4),
                       (min(1.38,ao*(.76+.35*t)),phase+min(.9,wind)))
        self.quad()


def tree(index,name,h,rad,trunk,base):
    R.seed(4620+index)
    spruce = index < 3
    pine = index == 3
    scrub = index >= 8
    oak = index == 7
    bark = 0 if spruce else 3 if pine else 2 if oak or scrub else 1
    near,mid = Surface(),Surface()
    def wood(path,sides=3,low=0):
        near.limb(path,sides,bark,h)
        if low:
            mid.limb(path if not scrub else [path[0],path[-1]],low,bark,h)

    offset = axis(u(0,tau))*h*u(.014,.047)
    def stem(z):
        f = max(0,z)/h
        return Z*z+offset*f+V((sin(13*f),sin(10*f),0))*f*h*(.009 if spruce else .021)

    def spread(p,d,width,tile,light,level,bank=None):
        sideways = d.cross(Z).normalized()
        if sideways.length<.1: sideways = axis(u(0,tau))
        a = u(-1.5,1.5) if bank is None else bank
        w = (sideways*cos(a)+sideways.cross(d.normalized())*sin(a))*width
        if R.random() < .5: w = -w
        level.spray(p,d,w,tile,light*u(.81,1.12),R.randrange(12),h,rad,base)

    height = h*(.99 if spruce else .20 if scrub else .84)
    stem_path = [(stem(-1),trunk*1.35),(O,trunk*1.34),(stem(trunk*3),trunk)]
    for j in range(1,12):
        z = height*j/11
        if z>trunk*3:
            stem_path.append((stem(z),trunk*(1.025-.98*j/11)**.81))
    near.limb(stem_path,5 if scrub else 11 if spruce else 9,bark,h)
    mid.limb([stem_path[i] for i in ([0,2,5,-1] if scrub else [0,2,5,8,11,-1])],3 if scrub else 5,bark,h)
    if not scrub:
        for i in range(7):
            v = axis(i*2.39)
            wood([(stem(2.5*trunk)+v*trunk*.64,.47*trunk),
                  (v*trunk*1.14,.55*trunk),(v*trunk*2.8-Z*.19,.12*trunk)],4)
        # Dead branch collars surviving below the light crown.
        for j in range(30 if spruce or pine else 5):
            z = u(1.5,max(1.6,base+.5))
            v = axis(2.4*j)
            r = trunk*u(.052,.15)
            wood([(stem(z),r),(stem(z)+v*(trunk+u(.03,.46 if spruce or pine else .14))+Z*u(-.25,.25),.22*r)])

    if spruce:
        # Successive whorls, drooping secondaries and an upturned leader.
        for j in range(90):
            t = (j+u(-.25,.25))/90
            z = base+t*(h-base-.28)
            a = j*2.39996+u(-.32,.32)
            forward = axis(a)
            side = axis(a+pi/2)
            length = rad*(1-t)**.74*u(.68,1.12)*(.93+.12*sin(j*.92))
            root = stem(z)
            sag = u(-.43,.04)+.33*t
            knee = root+length*(.55*forward+Z*(.71*sag-.055))
            tip = root+length*(forward+Z*sag+side*u(-.13,.13))
            thick = trunk*.176*(1.16-t)**.75
            wood([(root,thick),(knee,thick*.60),(tip,thick*.065)])
            span = min(1.27,rad*.375)*(.12+.97*(1-t)**.51)
            # Many small sprays near the eye: the outline breaks up into single shoots.
            for s in range(38):
                along = .07+.91*s/38
                p = root.lerp(knee,along/.55) if along<.55 else knee.lerp(tip,(along-.55)/.45)
                sign = (-1)**s
                direction = (forward*(along+u(.04,.54))+side*(sign*u(.3,.96))+
                             Z*(u(-1.14,.36)+t*.59)).normalized()
                size = span*u(.40,.86)
                light = (.48+.39*along+.26*t)
                spread(p,direction*size,size*u(.7,1.15),R.choice([0,1,2,10]),light,near)
            for sign in (-1,1,0):
                size = span*(1.71 if index==0 else 1.65)
                vec = (forward+side*(sign*.76)+Z*(sag+u(-.45,.27))).normalized()
                p = tip-vec*size*.63 if not sign else knee.lerp(root,.36)
                spread(p,vec*size,size*1.07,10,.64+t*.28,mid,sign*.91+u(-.4,.4))
            if j%2==0:
                spread(root,knee-root+Z*.26,span*1.09,10,.5+t*.3,mid,.77*(-1)**(j//2))
        for i in range(18):
            p = stem(h-.9+i*.035)
            size = u(.29,.64)
            spread(p,(axis(i*2.4)*(.57-.022*i)+Z*.89)*size,size*.52,0,.98,near)
    else:
        # Three orders of forks. All shoots start on the same scaffold in both LODs.
        leaders = 6 if scrub else 14
        for i in range(leaders):
            t = i/(leaders-1)
            a = i*2.40+u(-.38,.38)
            v,side = axis(a),axis(a+pi/2)
            root = stem(base+t*(height-base)*.92)
            reach = rad*u(.66,1.04)*(1-.68*t**3)
            rise = (h-base)*(.16+.27*(1-t))*u(.64,1.12)
            if scrub:
                rise = h*(.23+.46*t)*u(.89,1.16)
                reach *= 1.12
            if index in (5,7) and i<4: rise *= .47
            if index==4 and i==0: rise *= 1.38
            if pine:
                rise *= .46
                reach *= 1.03+.26*sin(i*1.93)
                root = stem(base+t*(height-base)*.92+sin(i*2.57)*1.12)
            knee = root+v*reach*u(.18,.50)+Z*rise*u(.18,.63)+side*u(-.154,.154)*reach
            tip = root+v*reach*.81+Z*rise+side*u(-.22,.22)*reach
            radius = trunk*(.64-.32*t)
            if scrub:
                wood([(root,radius),(knee,radius*.61),(tip,radius*.21)],3,3)
            else:
                fork = root.lerp(knee,.52)+side*u(-.17,.17)+Z*u(-.23,.20)
                elbow = knee.lerp(tip,.52)+side*u(-.21,.21)+Z*u(-.26,.17)
                near.limb([(root,radius),(fork,radius*.79),(knee,radius*.61),
                           (elbow,radius*.4),(tip,radius*.17)],4,bark,h)
                mid.limb([(root,radius),(knee,radius*.61),(tip,radius*.17)],3,bark,h)
            for j in range(3 if scrub else 5):
                f = (j+.1)/(3 if scrub else 5)
                p = knee.lerp(tip,f) if scrub else (knee.lerp(elbow,2*f) if f<.5 else elbow.lerp(tip,2*f-1))
                s = (-1)**j
                q = p+rad*(side*s*u(.15,.43)+v*u(.03,.31)+Z*u(.06,.32))
                wood([(p,radius*.36),(q,radius*.115)])
                for l in range(3 if scrub else 4):
                    along = (l+1)/(3 if scrub else 4)
                    b = p.lerp(q,along)
                    direction = (axis(a+s*u(-1.21,1.75))+Z*u(-.59,1.35)).normalized()
                    span = (.64 if scrub else 1.32 if pine else min(1.65,rad*.39))*u(.82,1.24)
                    branch = direction*span*.68
                    bud = b+branch
                    # A tapering twig ribbon joins the last fork to the spray.
                    w = direction.cross(Z).normalized()*.017*(.35 if scrub else 1.)
                    for x,y in ((0,0),(1,0),(1,1),(0,1)):
                        near.point(b+branch*y+w*(2*x-1)*(1-.8*y),Z,((bark+.4+.1*x)/4,1+y),(.53,.13))
                    near.quad()
                    light = .43+.27*along+.23*t+u(-.13,.16)
                    for m in range(9 if scrub or (pine and l<2) or l==0 else 15):
                        d = (axis(a+m*2.39+u(-.9,.9))+Z*u(-1.32,1.44)+direction*.64).normalized()
                        size = span*u(.36,.74)
                        tile = 3 if pine else 7 if oak else index if scrub else R.choice([4,5,6])
                        spread(bud.lerp(b,u(-.25,.62))+d*size*u(0,.55),d*size,size*u(.82,1.17),tile,light,near)
                    if not scrub and l==0: continue
                    size = span*(1.73 if pine else 1.36 if index==9 else 1.61)
                    spread(b-direction*size*.18,direction*size,size*1.31,3 if pine else 11,light*.96,mid)
    # Match the actual outer envelope and preserve the one-metre underground extension.
    def bounds(m):
        v = np.array(m.v)
        return float(v[:,2].max()),float(np.linalg.norm(v[:,:2],axis=1).max())
    high,radius = bounds(near)
    for m in (near,mid):
        m.v = [(x,y,max(-1,z*h/high) if z>0 else z) for x,y,z in m.v]
    length = max(h*1.10+1,2.16*radius)
    far,shadow = Surface(),Surface()
    for m,views in ((far,[0]),(shadow,[0,1,2,3,8])):
        for view in views:
            a = view*pi/4
            angle = .96 if view==8 else 0
            right = axis(a)
            up = Z*cos(angle)+axis(a+pi/2)*sin(angle)
            for x,y in ((0,0),(1,0),(1,1),(0,1)):
                pos = Z*(h*.5)+length*((x-.5)*right+(y-.5)*up)
                uv = (x,1-y) if m is far else ((8+408*index+400*x)/4096,(8+408*view+400*(1-y))/4096)
                m.point(pos,right.cross(up),uv,(index,h))
            m.quad()
    data = dict(hoehe=h,radius=round(radius,3),stamm=trunk,dreiecke={},atlas=index,karte=round(length,4))
    for lod,m,limit in zip(('nah','mittel','fern','schatten'),(near,mid,far,shadow),
                           (2600 if scrub else 14500,200 if scrub else 700,2,60)):
        print(name,lod,len(m.f),flush=True)
        assert len(m.f)<=limit
        data['dreiecke'][lod] = len(m.f)
        export(name+'_'+lod,m)
    return data


gltf = {'asset':{'version':'2.0','generator':'ROTKAMM Blender Wald'},
        'scenes':[{'nodes':[]}],'scene':0,'nodes':[],'meshes':[],'accessors':[],'bufferViews':[]}
binary = bytearray()


def buffer(data,kind):
    idx = len(gltf['accessors'])
    values = np.asarray(data,'<u2' if kind=='SCALAR' else '<f4')
    desc = dict(bufferView=idx,componentType=5123 if kind=='SCALAR' else 5126,count=len(values),type=kind)
    if kind=='VEC3':
        desc.update(min=values.min(0).tolist(),max=values.max(0).tolist())
    gltf['accessors'].append(desc)
    gltf['bufferViews'].append(dict(buffer=0,byteOffset=len(binary),byteLength=values.nbytes))
    binary.extend(values.tobytes())
    binary.extend(bytes(-len(binary)%4))
    return idx


def export(name,m):
    geo = bpy.data.meshes.new(name)
    geo.from_pydata(m.v,[],m.f)
    geo.update()
    assert not geo.validate() and len(geo.vertices)<65536
    geo.normals_split_custom_set_from_vertices(m.n)
    ob = bpy.data.objects.new(name,geo)
    bpy.context.collection.objects.link(ob)
    for label,values in (('Zweig',m.tex),('Wind',m.info)):
        layer = geo.uv_layers.new(name=label)
        layer.data.foreach_set('uv',np.asarray([(values[l.vertex_index][0],1-values[l.vertex_index][1])
                                               for l in geo.loops],'f').ravel())
    def yup(vectors):
        return [(x,z,-y) for x,y,z in vectors]
    attrs = dict(POSITION=buffer(yup([v.co for v in geo.vertices]),'VEC3'),
                 NORMAL=buffer(yup(m.n),'VEC3'),TEXCOORD_0=buffer(m.tex,'VEC2'),TEXCOORD_1=buffer(m.info,'VEC2'))
    prim = dict(attributes=attrs,indices=buffer(np.array(m.f).ravel(),'SCALAR'))
    index = len(gltf['meshes'])
    gltf['meshes'].append(dict(name=name,primitives=[prim]))
    gltf['nodes'].append(dict(name=name,mesh=index))
    gltf['scenes'][0]['nodes'].append(index)


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    specs = [('Fichte0',25.,3.55,.335,8.3),('Fichte1',21.,3.95,.31,1.83),('Fichte2',14.,2.04,.159,1.73),
             ('Kiefer0',23.,4.39,.32,11.8),('Buche0',23.,4.9,.38,6.1),('Buche1',19.,5.96,.414,2.15),
             ('Buche2',13.,2.38,.158,2.25),('Eiche0',21.,5.85,.493,3.8),
             ('Strauch0',3.65,1.55,.069,.12),('Strauch1',2.52,1.22,.056,.09)]
    meta = {s[0]:tree(i,*s) for i,s in enumerate(specs)}
    (OUT/'eifel/wald.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf8')
    gltf['buffers'] = [dict(byteLength=len(binary))]
    string = json.dumps(gltf,separators=(',',':')).encode('utf8')
    string += b' '*(-len(string)%4)
    with (OUT/'models/wald.glb').open('wb') as f:
        f.write(struct.pack('<4sIII4s',b'glTF',2,28+len(string)+len(binary),len(string),b'JSON'))
        f.write(string)
        f.write(struct.pack('<I4s',len(binary),b'BIN\0'))
        f.write(binary)


if 'karten' not in sys.argv:
    build()
