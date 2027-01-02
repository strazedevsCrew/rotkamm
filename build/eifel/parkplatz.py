"""Blender 4.5: --background --factory-startup --python-exit-code 1 -P build/eifel/parkplatz.py
Konstruktion in Metern, y von der Front zum Heck, z oben. Keine externen Modelle.
Ein primitives Netz je Stufe. UV2.x Materialnummer, UV2.y lokale Helligkeit.
"""
import bpy
import numpy as np
from mathutils import Vector as V
from math import sin, cos, pi, tau
from pathlib import Path
import struct, json, random

OUT = Path(__file__).resolve().parents[2]/'game/assets'
(PAINT, WINDOW, RUBBER, ALLOY, HEAD, TAIL, BLACK, CHROME, WHITE, SEAM,
 PLATE, INTAKE, FRONT, BACK, FOGLIGHT, STEEL, WOOD, RED, YELLOW, BLUE,
 GREEN, LEAF, LINK, HAY, ORANGE, DARK, PANEL, GLASS, MARK, FABRIC) = range(30)
X,Y,Z = V((1,0,0)), V((0,1,0)), V((0,0,1))
LR = (-1,1)
RIM, DISTANT_WHEEL = 30,31


def mix(a,b,t):
    return a+(b-a)*t


def span(n):
    return [i/n for i in range(n+1)]


def curve(t,keys):
    for (a,x),(b,y) in zip(keys,keys[1:]):
        if t<=b:
            return mix(x,y,max(0,(t-a)/(b-a)))
    return keys[-1][1]


class Surface:
    def __init__(self,lod):
        self.lod = lod
        self.v, self.n, self.uv, self.part, self.f = [],[],[],[],[]
        self.lookup = {}
        self.smooth = {}

    def face(self,mat,points,normal=None,group=None,uv=None,ao=1):
        p = list(map(V,points))
        if uv is None:
            uv = [(0,0),(1,0),(1,1),(0,1)] if len(p)==4 else [(v.x+v.y,v.z) for v in p]
        for j in range(1,len(p)-1):
            ids = [0,j,j+1]
            n = (p[j]-p[0]).cross(p[j+1]-p[0])
            if n.length<1e-8:
                continue
            if normal is not None and n.dot(V(normal))<0:
                ids.reverse()
                n.negate()
            n.normalize()
            tri = []
            for i in ids:
                pos = tuple(p[i])
                key = (pos,group if group else tuple(n))
                if key not in self.smooth:
                    self.smooth[key] = V()
                self.smooth[key] += n
                light = ao if isinstance(ao,(float,int)) else ao[i]
                k = key,mat,uv[i],light
                if k not in self.lookup:
                    self.lookup[k] = len(self.v)
                    self.v.append(pos)
                    self.n.append(self.smooth[key])
                    self.uv.append(uv[i])
                    self.part.append((mat,light))
                tri.append(self.lookup[k])
            self.f.append(tri)

    def grid(self,mat,fun,us,vs,normal,group=None,tex=None,ao=1):
        for u,U in zip(us,us[1:]):
            for v,W in zip(vs,vs[1:]):
                coords = [(u,v),(U,v),(U,W),(u,W)]
                mid = ((u+U)/2,(v+W)/2)
                self.face(mat(*mid) if callable(mat) else mat,[fun(*c) for c in coords],
                          normal(*mid) if callable(normal) else normal,group,
                          [tex(*c) for c in coords] if tex else coords,
                          [ao(*c) for c in coords] if callable(ao) else ao)

    def box(self,mat,c,size,axes=(X,Y,Z),omit=(),ao=1):
        c = V(c)
        d = [v*l*.5 for v,l in zip(axes,size)]
        for i in range(3):
            a,b = d[(i+1)%3],d[(i+2)%3]
            for s in LR:
                if s*(i+1) in omit:
                    continue
                q = c+s*d[i]
                self.face(mat,[q-a-b,q+a-b,q+a+b,q-a+b],s*axes[i],ao=ao)

    def rod(self,mat,a,b,r,n=6,r2=None,caps=True):
        a,b = V(a),V(b)
        w = (b-a).normalized()
        u = w.orthogonal().normalized()
        v = w.cross(u)
        if r2 is None:
            r2 = r
        ring = [u*cos(i*tau/n)+v*sin(i*tau/n) for i in range(n)]
        grp = object() if n>4 else None
        for i,t in enumerate(ring):
            l = ring[i-1]
            self.face(mat,[a+l*r,a+t*r,b+t*r2,b+l*r2],l+t,grp)
        if caps:
            for c,d,R in [(a,-w,r),(b,w,r2)]:
                self.face(mat,[c+t*R for t in ring],d)

    def beam(self,mat,a,b,width,depth=None,omit=()):
        a,b = V(a),V(b)
        w = (b-a).normalized()
        u = w.cross(Z if abs(w.z)<.999 else Y).normalized()
        self.box(mat,(a+b)*.5,(width,depth or width,(b-a).length),(u,w.cross(u),w),omit)

    def loft(self,mat,rows,n=3,ends=True,ao=1):
        # Horizontal rounded rectangles: height, half width, front, rear, fillet.
        rings = []
        for z,w,a,b,r in rows:
            ring = []
            for i,(x,y) in enumerate(((w-r,b-r),(-w+r,b-r),(-w+r,a+r),(w-r,a+r))):
                for t in span(n):
                    f = (i+t)*pi*.5
                    ring.append(V((x+r*cos(f),y+r*sin(f),z)))
            rings.append(ring)
        grp = object()
        for j,(a,b) in enumerate(zip(rings,rings[1:])):
            for i,p in enumerate(a):
                q = a[i-1]
                self.face(mat[j] if type(mat)==list else mat,[q,p,b[i],b[i-1]],None,grp,ao=ao)
        if ends:
            self.face(mat[0] if type(mat)==list else mat,rings[0],-Z)
            self.face(mat[-1] if type(mat)==list else mat,rings[-1],Z)


def tire(x,y,r,width,side,spokes=7,bike=False):
    # x is the outside surface. Each sidewall, rolled rim and spoke is separate.
    c = V((x*side,y,r))
    n = (24 if bike else 20) if near else (10 if bike else 8)
    def pt(i,d,h):
        a = i*tau/n
        return c-X*(side*d)+V((0,cos(a),sin(a)))*(h*r)
    def band(a,b,mat,grp=None):
        for i in range(n):
            m.face(mat,[pt(i,*a),pt(i+1,*a),pt(i+1,*b),pt(i,*b)],X*side*(a[1]-b[1])+V((0,cos((i+.5)*tau/n),sin((i+.5)*tau/n)))*((a[0]-b[0])/r),grp)
    if not near:
        band((width,1),(0,1),RUBBER,'tire')
        band((0,1),(0,.61),RUBBER)
        coords = [(.5+.5*cos(i*tau/n),.5+.5*sin(i*tau/n)) for i in range(n)]
        m.face(RIM,[pt(i,0,.61) for i in range(n)],X*side,uv=coords)
        if bike:
            m.face(DISTANT_WHEEL,[pt(i,width,1) for i in range(n)],-X,uv=coords)
        return
    for s in range(2 if bike else 1):
        profile = [(width*.5,1),(width*.16,1),(width*.035,.946),(0,.81),(.012,.655)]
        if s:
            c -= width*X
        for a,b in zip(profile,profile[1:]):
            band(a,b,RUBBER,'rubber')
        if bike:
            side *= -1
            if s:
                c += width*X
    if not bike:
        band((width,1),(width*.5,1),RUBBER,'rubber')
        m.face(RUBBER,[pt(i,width,1) for i in range(n)],-X*side)
    for k in range(2 if bike else 1):
        if k:
            c -= side*width*X
            side *= -1
        band((.012,.655),(.006,.598),ALLOY,'lip')
        band((.006,.598),(.05,.574),STEEL)
        m.face(DARK,[pt(i,.05,.574) for i in range(n)],X*side)
        m.face(STEEL,[pt(i,.044,.447) for i in range(n)],X*side,ao=.62)
        for i in range(spokes):
            a = n*i/spokes
            for sign in (LR if spokes==5 else [1]):
                p = [(a-.75,.014,.14),(a-.34+sign*.40,.009,.618),
                     (a+.28+sign*.40,.009,.618),(a+.55,.014,.14)]
                m.face(ALLOY,[pt(*v) for v in p],X*side)
                for j in (0,2):
                    m.face(STEEL,[pt(*v) for v in p[j:j+2]]+[pt(v[0],.042,v[2]) for v in p[j:j+2][::-1]])
        m.rod(ALLOY,c-X*side*.03,c-X*side*.006,r*.193,8,r*.159,caps=False)
        m.face(ALLOY,[pt(i*n/8,.006,.159) for i in range(8)],X*side)
        m.face(BLACK,[pt(i,.005,.091) for i in range(0,n,2)],X*side)


# length, body width, height, axle centres, tire, cowl, roof front/rear,
# rear window foot, belt height front/rear, B pillar and rocker height
cars = {
    'Kompakt': (4.3,1.81,1.46,.865,3.50,.324,1.19,2.01,3.40,4.075,.926,1.038,2.42,.155),
    'Kombi': (4.8,1.855,1.475,.92,3.73,.337,1.39,2.22,4.04,4.61,.94,1.042,2.66,.156),
    'Limousine': (4.8,1.87,1.445,.91,3.76,.344,1.48,2.29,3.33,4.18,.939,1.015,2.70,.148),
    'SUV': (4.6,1.915,1.699,.915,3.68,.37,1.34,2.08,3.74,4.38,1.072,1.175,2.54,.22),
    'Kleinwagen': (3.7,1.699,1.483,.735,3.13,.295,1.06,1.81,2.98,3.52,.887,.989,2.17,.155),
    'Sportwagen': (4.4,1.92,1.253,.94,3.50,.338,1.42,2.32,2.94,3.98,.812,.916,2.95,.112),
}


def far_car(cfg):
    L,W,H,f,b,r,A,C,D,E,h,k,B,g = cfg
    w = W*.5
    rows = [(0,w*.855,g+.051,h*.77),(A,w,g,h),(E,w,g,k),(L,w*.90,g+.059,k*.886)]
    for s in LR:
        for a,d in zip(rows,rows[1:]):
            m.face(PAINT,[(s*x,y,z) for y,x,p,q in [a,d] for z in ([p,q] if y==a[0] else [q,p])],s*X)
        for y in (f,b):
            m.face(DISTANT_WHEEL,[(s*(w+.001),y+r*cos(i*tau/8),r*(1+sin(i*tau/8))) for i in range(8)],s*X,
                   uv=[(.5+.5*cos(i*tau/8),.5+.5*sin(i*tau/8)) for i in range(8)])
        m.face(WINDOW,[(s*w,A,h),(s*w,E,k),(s*w*.755,D,H),(s*w*.755,C,H)],s*X)
    for y,x,p,q in (rows[0],rows[-1]):
        m.face(PAINT,[(-x,y,p),(x,y,p),(x,y,q),(-x,y,q)],Y*(y-L/2))
        sign = -1 if y==0 else 1
        for s in LR:
            panel(HEAD if y==0 else TAIL,(s*x*.716,y+sign*.007,q-.107),s*X*x*.501,Z*.136,sign*Y)
        if y==0:
            panel(INTAKE,(0,-.006,p+.18),X*.962,.259*Z,-Y)
        panel(PLATE,(0,y+sign*.014,p+.21),X*.51,.116*Z,sign*Y)
    m.face(DARK,[(-w*.86,.127,g),(w*.86,.127,g),(w*.86,L-.122,g),(-w*.86,L-.122,g)],-Z)
    seq = [(0,w*.855,h*.77),(A,w,h),(C,w*.755,H),(D,w*.755,H),(E,w,k),(L,w*.90,k*.886)]
    for i,((y,x,z),(t,u,v)) in enumerate(zip(seq,seq[1:])):
        m.face([PAINT,FRONT,PAINT,BACK,PAINT][i],[(-x,y,z),(x,y,z),(u,t,v),(-u,t,v)],Z)


def car(name,cfg):
    if far:
        return far_car(cfg)
    L,W,H,f,b,r,A,C,D,E,h,k,B,g = cfg
    w = W/2
    kind = list(cars).index(name)
    wagon,sedan,suv,small,sport = [kind==i for i in range(1,6)]
    hatch = not (sedan or sport)
    reach = .26 if not small else .21
    end = L-(.145 if hatch else reach)
    hw = w-(.076 if sport else .054)
    rw = hw-(.175 if sport else .142 if sedan else .108)
    crown = .068
    def belt(y):
        if y<A:
            return h*(1-(.216 if sport else .15)*((A-y)/(A-reach))**1.67)
        if y>E:
            return k*(1-(.019 if hatch else .098)*((y-E)/(end-E))**1.7)
        return mix(h,k,(y-A)/(E-A))
    def waist(y):
        return w-.025*sin(pi*max(0,min(1,(y-f)/(b-f))))**2+(.024 if sport else .007)*max(0,1-((y-b)/.58)**2)
    def flank(s,y,z):
        u = (z-g)/(belt(y)-g)
        dx = curve(u,[(0,-.063),(.075,-.029),(.19,-.023),(.62,-.008),(.81,.001),(.89,0),(.96,-.021),(1,-.054)])
        return V((s*(waist(y)+dx),y,z))
    arch = r+(.065 if suv else .041)
    def side_pt(s,y,base,i):
        high = belt(y)
        if near:
            a = min(.915,max(.76,(base+.040-g)/(high-g)))
            zs = [base,base+.029,mix(base+.029,mix(g,high,a),.19),mix(base+.029,mix(g,high,a),.64),
                  mix(g,high,a),mix(g,high,max(a+.027,.892)),mix(g,high,.963),high]
        else:
            zs = [base,mix(base,high,.66),high]
        z = zs[i]
        p = flank(s,y,z)
        if base>g+.005 or min(abs(y-f),abs(y-b))<arch+.015:
            if i<(3 if near else 1):
                offset = [.009,.014,.006][i] if near else .009
                p.x = s*(waist(y)+offset-.047*max(0,(r-z)/(r-g)))
        return p
    bands = list(range(8 if near else 3))
    sections = [(reach,g)]
    for ax in [f,b]:
        sections += [(ax-arch-.092,g),(ax-arch-.014,g)]
        sections += [(ax-arch*cos(t*pi),r+arch*sin(t*pi)) for t in span(12 if near else 6)]
        sections += [(ax+arch+.014,g),(ax+arch+.092,g)]
    sections += [(end,g)]
    sections = [(y,z) for y,z in sections if reach<=y<=end]
    for y in [A,E]+([.54,B,(A+B)*.5,(B+b)*.5] if near else []):
        if reach<y<end and all(abs(y-i)>.002 for i,z in sections):
            sections.append((y,curve(y,sorted(sections))))
    sections.sort(key=lambda p:p[0])
    for s in LR:
        for (y,z),(t,u) in zip(sections,sections[1:]):
            for j in bands[:-1]:
                a,c = [side_pt(s,y,z,o) for o in (j,j+1)]
                d,e = [side_pt(s,t,u,o) for o in (j,j+1)]
                mat = BLACK if j==0 and (suv or max(z,u)<=g) and near else PAINT
                m.face(mat,[a,d,e,c],s*X,('side',s),ao=[.66,.86,.92,.89,.98,1,1][j] if near else .94)
            if near or max(z,u)>g:
                a,d = side_pt(s,y,z,0),side_pt(s,t,u,0)
                c,e = V((s*(w-.255),y,z)),V((s*(w-.255),t,u))
                m.face(DARK,[a,d,e,c],V((0,u-z,y-t)))
                if max(z,u)>g:
                    m.face(DARK,[c,e,(e.x,t,g),(c.x,y,g)],s*X)
        for ax in (f,b):
            tire(w+.004,ax,r,.24 if sport else .214,s,[7,9,10,5,6,5][kind])
    m.box(DARK,(0,L/2,g+.025),(2*w-.493,L-.46,.08),omit=(3,))
    # Wrap the bumper continuously around each corner. Decals use the same
    # piecewise parameterisation as the skin to keep the lamps flush.
    us = [0,.48,.70,.855,.929,.977,1] if near else [0,.61,.90,1]
    qs = [-u for u in us[:0:-1]]+us
    for rear in (False,True):
        sign = 1 if rear else -1
        y = end if rear else reach
        ys = L if rear else 0
        def face(q,v):
            x = abs(q)
            p = side_pt(1,y,g,int(v))
            depth = curve(x,[(0,0),(.48,.017),(.68,.056),(.81,.136),(.91,.303),(.97,.57),(1,1)])
            inset = ([.098,.054,.019,0,.022,.037,.053,.069] if near else [.056,0,.075])[int(v)]
            return V((p.x*q,ys-sign*mix(inset,abs(y-ys),depth),p.z+(1-x*x)*.036*v/bands[-1]))
        normal = lambda q,v: V((q**5,sign*(1-abs(q)**6),.2*v/bands[-1]))
        m.grid(lambda q,v: BLACK if v<1 and near else PAINT,face,qs,bands,normal,'nose'+str(rear))
        def wrap(q,v,dist):
            idx = max(0,min(len(qs)-2,sum(a<q for a in qs)-1))
            a,d = qs[idx:idx+2]
            j = min(int(v),bands[-1]-1)
            p,t = [mix(face(a,l),face(d,l),(q-a)/(d-a)) for l in (j,j+1)]
            return mix(p,t,v-j)+normal(q,v).normalized()*dist
        def decal(mat,left,right,bot,top,dist=.008,div=1):
            # bot/top each give the row at the inside and at the outside.
            uu = sorted(set([0.,1.]+[(q-left)/(right-left) for q in qs if 0<(q-left)/(right-left)<1]))
            def gridpt(a,b):
                q = mix(left,right,a)
                if mat==INTAKE:
                    q *= (1.-(.063 if suv else .148)*b) if not small else .886+.186*sin(b*pi)
                elif mat in (HEAD,TAIL):
                    q += s*(.019-.036*b)*(1-a)
                    if small and not rear:
                        q += s*(.5-a)*.16*(1-sin(pi*b))
                elif mat==BLACK and left*right>0:
                    q += s*.027*b*(1-a)
                return wrap(q,mix(mix(*bot,a),mix(*top,a),b),dist)
            m.grid(mat,gridpt,uu,span(div),lambda u,v: normal(mix(left,right,u),3),object())
        if near:
            if rear:
                decal(BLACK,-.79,.79,(.27,.27),(1.72,1.72),.012,2)
                if sport or sedan or wagon:
                    for s in LR:
                        m.rod(CHROME,(s*.59,L-.096,g+.091),(s*.59,L,g+.091),.047,8)
                        m.face(DARK,[(s*.59+.036*cos(i*tau/8),L+.001,g+.091+.036*sin(i*tau/8)) for i in range(8)],Y)
                for s in LR:
                    decal(TAIL,s*.64,s*.888,(1.70,1.95),(2.09,2.38),.017)
                    decal(SEAM,s*.602,s*.611,(2.86,2.86),(6.96,6.96),.009,5)
                decal(SEAM,-.60,.60,(2.82,2.82),(2.865,2.865),.008)
                decal(CHROME,-.157,.157,(4.36,4.36),(4.49,4.49),.009)
                if suv or sport:
                    decal(BLACK,-.62,.62,(4.56,4.56),(5.07,5.07),.01,2)
                    decal(TAIL,-.56,.56,(4.68,4.68),(4.93,4.93),.014)
                if small:
                    for s in LR:
                        decal(TAIL,s*.754,s*.954,(3.59,3.54),(5.94,6.21),.015,2)
            else:
                wide = [.56,.596,.67,.697,.48,.49][kind]
                decal(INTAKE,-wide,wide,(1.08,1.08),(3.40,3.40),.012,3)
                if not sport and not small:
                    decal(INTAKE,-.53,.53,((3.47 if suv else 4.01),)*2,(5.64 if suv else 4.82,)*2,.009,3)
                    if sedan or suv:
                        for col in range(-5,6):
                            u = col*.074
                            decal(STEEL,u-.004,u+.004,(3.64 if suv else 4.03,)*2,(5.55 if suv else 4.76,)*2,.012,2)
                    decal(CHROME,-.55,.55,(4.68,4.68),(4.81,4.81),.017)
                for s in LR:
                    decal(BLACK,s*(wide+.044),s*.924,(1.25,1.60),(3.12,3.58),.017,4)
                    if not sport:
                        decal(FOGLIGHT,s*(wide+.098),s*.867,(2.43,2.543),(2.538,2.68),.024)
                    else:
                        for v in [1.71,2.24,2.73]:
                            decal(STEEL,s*.584,s*.881,(v,v+.21),(v+.106,v+.305),.026)
                    decal(SEAM,s*.857,s*.865,(5.11,5.11),(7,7),.007,2)
            v = (3.256 if not suv else 3.12) if rear else 2.685
            top = (3.96 if not suv else 3.74) if rear else (3.27 if not sport else 3.49)
            decal(BLACK,-.303,.303,(v-.042,)*2,(top+.062,)*2,.019,2)
            decal(PLATE,-.289,.289,(v,)*2,(top,)*2,.026,2)
        else:
            if not rear:
                decal(INTAKE,-.596,.596,(.18,.18),(.916,.916),.018,2)
                decal(INTAKE,-.532,.532,(.991,.991),(1.4,1.4),.012,2)
                for s in LR:
                    decal(BLACK,s*.664,s*.89,(.218,.239),(.769,.825),.019)
            else:
                decal(BLACK,-.837,.837,(0,0),(.252,.252),.013)
            v = .81 if rear else .673
            decal(PLATE,-.28,.28,(v-.13,)*2,(v+.13,)*2,.024)
        for s in LR:
            if near:
                a = [.49,.47,.44,.49,.535,.566][kind] if not rear else [.432,.38,.31,.405,.48,.25][kind]
                bot = (4.12 if rear else 3.95,4.59 if rear else 4.45)
                top = (5.0 if rear else 4.83,6.29 if rear else 6.62)
                if small or suv:
                    top = (5.53,6.82)
                if small and not rear:
                    bot = (3.69,4.14)
                    top = (6.16,6.91)
                if sport and not rear:
                    bot,top = (4.39,4.55),(5.12,6.82)
                if not small or rear:
                    decal(BLACK,s*(a-.023),s*.988,(bot[0]-.10,bot[1]-.12),(top[0]+.12,top[1]+.09),.006,3)
                decal(TAIL if rear else HEAD,s*a,s*.98,bot,top,.012,5 if small else 3)
            else:
                decal(TAIL if rear else HEAD,s*.46,s*.96,(1,1.16),(1.52,1.76),.018)
        # Crown of hood / boot. Windscreen edges follow the cowl in plan.
        foot = E if rear else A
        def lid(q,t):
            z = belt(t)+(.036+.011*sin(pi*(t-y)/(foot-y)))*(1-q*q)
            p = V(((waist(t)-.054)*q,t+sign*.076*(1-q*q),z))
            if t==y:
                return face(q,bands[-1])
            return p
        cuts = [y]+sorted([t for t,z in sections if min(y,foot)<t<max(y,foot)],reverse=rear)+[foot]
        if not near:
            cuts = [y,foot] if rear else [y,.59,foot]
        m.grid(PAINT,lid,qs,cuts,Z,object())
        if near and not rear:
            for s in LR:
                m.grid(SEAM,lambda q,t: lid(q,t)+.003*Z,[s*.833,s*.841],cuts,Z)
    # Continuous glazing, with a round transition into the roof.
    def edge(rear,v):
        base,top = (E,D) if rear else (A,C)
        q = curve(v,[(0,0),(.58,.50),(.83,.73),(.937,.859),(1,1)])
        return V((mix(waist(base)-.054,rw,v)+.021*sin(pi*v),
                  mix(base,top,q),mix(belt(base),H-crown-.036,v)))
    vv = [0,.09,.38,.65,.83,.937,1] if near else [0,.80,1]
    for rear in (False,True):
        sign = 1 if rear else -1
        def wind(u,v):
            x,y,z = edge(rear,v)
            return V((u*x,y+sign*(1-u*u)*(.076+.055*sin(pi*v)),z+.036*(1-u*u)))
        glass = BACK if rear else FRONT
        def wm(u,v):
            if near and (abs(u)>.93 or v>.937):
                return PAINT
            if abs(u)>.855 or v<.09:
                return BLACK
            return glass
        m.grid(wm,wind,qs,vv,V((0,sign,1)),object(),lambda u,v: (.5+.58*u,v))
        if near and rear and hatch:
            m.grid(BLACK,lambda u,v:wind(u,v)+Y*.011,[-.5,-.28,0,.056],[.169,.198],Y)
            m.beam(BLACK,wind(.056,.179)+Y*.013,wind(.043,.061)+Y*.012,.029)
            m.rod(BLACK,wind(.042,.071),wind(.042,.071)+Y*.03,.027,6)
    def roof(u,t):
        x,y,z = mix(edge(False,1),edge(True,1),t)
        return V((x*u,y+.076*(2*t-1)*(1-u*u),z+.036*(1-u*u)+crown*sin(pi*t)**.63))
    ts = [0,.096,.31,.57,.92,1] if near else [0,.5,1]
    m.grid(PAINT,roof,qs,ts,Z,object())
    for s in LR:
        def sidewin(y,v):
            a,d = edge(False,v),edge(True,v)
            t = (y-a.y)/(d.y-a.y)
            p = mix(a,d,t)
            p.x += (waist(y)-mix(waist(A),waist(E),(y-A)/(E-A)))*(1-v)
            p.z += crown*sin(pi*min(1,max(0,t)))**.63*v
            p.x *= s
            return p
        # The B-pillar stays nearly upright. A- and C-pillars follow the glass.
        def pane(t,v):
            a,d = edge(False,v).y,edge(True,v).y
            center = min(d-.18,B-.066*v)
            y = mix(a,center,t) if t<=1 else mix(center,d,t-1)
            return sidewin(y,v)
        tail = 1.88 if wagon or suv else 1.76 if hatch else 1.74
        rearline = min(b+.112,mix(B,E,tail-1))
        columns = [0,.072,.118,.41,.69,.932,1.062,1.36,1.58,1.60,tail,tail+.041,2] if near else [0,.12,.94,1.06,tail,tail+.042,2]
        rows = [0,.049,.078,.38,.65,.83,.937,1] if near else [0,.8,1]
        def pane_mat(t,v):
            if t<.072 or t>tail+.041 or v>.937:
                return PAINT
            if v<.049:
                return CHROME if not (sport or small) else BLACK
            if (1.58<t<1.60 and (wagon or suv)) or t<.118 or t>tail or v<.078 or .932<t<1.062:
                return BLACK
            return WINDOW
        m.grid(pane_mat,pane,columns,rows,s*X,object(),lambda t,v: ((t-.118)/.814 if t<1 else (t-1.062)/(tail-1.062),v))
        if not near:
            m.box(PAINT,(s*(w+.056),A+.326,h+.072),(.223,.138,.119))
            continue
        def door(y0,y1,axle=False):
            def point(u,v):
                y = mix(y0,y1,v)+u
                if axle:
                    y = curve(v,[(0,y0),(.38,y0-.012),(.58,y0+.061),(.76,y0+.21),(.89,y1-.048),(1,y1)])+u
                z = mix(g+.036,belt(y),v)
                p = flank(s,y,z)
                p.x += s*(.024 if (axle and v<.68) or (y<f+arch+.11 and v<.5) else .009)
                return p
            m.grid(SEAM,point,[-.004,.004],[0,.075,.19,.38,.58,.68,.76,.81,.89,.96,1],s*X)
        door(max(f+arch+.058,A+.097),A+.088)
        door(B-.096,B)
        if not sport:
            door(b-arch-.109,rearline,True)
        for y in ([B-.205] if sport else [B-.196,rearline-.236]):
            p = flank(s,y,belt(y)-.119)
            m.rod(SEAM,p+s*X*.009-.088*Y,p+s*X*.009+.079*Y,.024,6,.019,caps=False)
            m.rod(PAINT,p+s*X*.024-.081*Y,p+s*X*.024+.078*Y,.016,7,.013)
        p = V((s*(w+.052),A+.326,h+.072))
        m.beam(BLACK,p-.146*s*X-.052*Z,p,.045)
        def mirror(u,v):
            a = tau*u
            return p+V((s*cos(a)*.106*sin(pi*v),sin(a)*.059*sin(pi*v),-.069*cos(pi*v)))
        m.grid(lambda u,v: BLACK if v<.39 else PAINT,mirror,span(10),[0,.25,.415,.65,.83,1],lambda u,v: mirror(u,v)-p,object())
        m.face(CHROME,[p+V((s*.082*cos(t*tau),.057,.042*sin(t*tau))) for t in span(10)[:-1]],Y)
        if wagon or suv:
            for a,d in zip(ts[1:-2],ts[2:-1]):
                m.beam(STEEL,roof(s*.87,a)+Z*.011,roof(s*.87,d)+Z*.011,.043,.059,omit=(-3,3))
            for u in [.096,.92]:
                m.box(BLACK,roof(s*.87,u)-Z*.021,(.049,.101,.063))
        if near and suv:
            m.beam(STEEL,(s*(w-.016),f+arch+.083,g+.043),(s*(w-.016),b-arch-.083,g+.043),.047,.062)
    if near and hatch:
        m.loft(PAINT,[(H-.127,rw-.024,D-.05,D+.144,.066),(H-.091,rw,D-.083,D+.16,.088),
                      (H-.068,rw-.043,D-.087,D+.148,.082)],3)
        m.box(TAIL,(0,D+.159,H-.093),(.42,.012,.017))


def build():
    global m, near, far
    bpy.ops.wm.read_factory_settings(use_empty=True)
    data = dict(asset=dict(version='2.0',generator='Blender Parkplatz'),scene=0,
                scenes=[dict(nodes=[])],nodes=[],meshes=[],accessors=[],bufferViews=[],
                materials=[dict(name='parkauto',doubleSided=True)])
    raw = bytearray()
    meta = {}
    errors = []

    def store(values,kind):
        idx = len(data['accessors'])
        index = kind=='SCALAR'
        arr = np.array(values,dtype='<u2' if index else '<f4')
        acc = dict(bufferView=idx,componentType=5123 if index else 5126,count=len(arr),type=kind)
        if kind=='VEC3':
            acc.update(min=arr.min(0).tolist(),max=arr.max(0).tolist())
        data['accessors'].append(acc)
        data['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=arr.nbytes))
        raw.extend(arr.tobytes())
        raw.extend(bytes(-len(raw)%4))
        return idx

    for name,length in models.items():
        counts = {}
        vehicle = length is not None
        for lod in (['nah','mittel','fern'] if vehicle else ['nah','fern']):
            near, far = lod=='nah', lod=='fern'
            m = Surface(lod)
            if name in cars:
                car(name,cars[name])
            elif vehicle:
                commercial(name,length)
            else:
                prop(name)
            vs = np.array(m.v)
            lo,hi = vs.min(0),vs.max(0)
            vs -= [(hi[0]+lo[0])/2,(hi[1]+lo[1])/2,lo[2]]
            if near:
                size = hi-lo
                if name=='Hecke':
                    size[0],size[2] = 3.,1.6
                if name=='Holzzaun':
                    size[0] = 2.5
                if name in ('Gittermast','Holzmast'):
                    size[2] = 26 if name=='Gittermast' else 9
                if vehicle:
                    size[1] = length
                meta[name] = dict(laenge=round(float(size[1 if vehicle else 0]),4),
                                  breite=round(float(size[0 if vehicle else 1]),4),
                                  hoehe=round(float(size[2]),4),dreiecke=counts)
            scale = size/(hi-lo)
            # Do not widen LODs that omit mirrors.
            if vehicle:
                scale[0] = 1
            vs *= scale
            normals = np.array(m.n)/scale
            norms = np.linalg.norm(normals,axis=1)
            assert min(norms)>1.e-6, (name,lod,'normals')
            normals /= norms[:,None]
            key = name+'_'+lod
            geo = bpy.data.meshes.new(key)
            geo.from_pydata([(-x,-y,z) for x,y,z in vs],[],m.f)
            geo.update()
            assert not geo.validate() and len(vs)<65536,key
            geo.normals_split_custom_set_from_vertices([(-x,-y,z) for x,y,z in normals])
            bpy.context.collection.objects.link(bpy.data.objects.new(key,geo))
            for attr,values in [('Detail',m.uv),('Teil',m.part)]:
                layer = geo.uv_layers.new(name=attr)
                layer.data.foreach_set('uv',np.asarray([(values[l.vertex_index][0],1-values[l.vertex_index][1]) for l in geo.loops],'f').ravel())
            attrs = dict(POSITION=store([(v.co.x,v.co.z,-v.co.y) for v in geo.vertices],'VEC3'),
                         NORMAL=store([(-x,z,y) for x,y,z in normals],'VEC3'),
                         TEXCOORD_0=store(m.uv,'VEC2'),TEXCOORD_1=store(m.part,'VEC2'))
            prim = dict(attributes=attrs,indices=store(np.array(m.f).ravel(),'SCALAR'),material=0)
            i = len(data['meshes'])
            data['meshes'].append(dict(name=key,primitives=[prim]))
            data['nodes'].append(dict(name=key,mesh=i))
            data['scenes'][0]['nodes'].append(i)
            counts[lod] = len(m.f)
            limit = (dict(Motorrad=3500,Lastwagen=5000,Wohnmobil=5000).get(name,6000) if near else 90 if far else 900) if vehicle else (1200 if near else 60)
            if len(m.f)>limit:
                errors.append((key,len(m.f),limit))
        print(name,counts,flush=True)
    assert not errors,errors
    data['buffers'] = [dict(byteLength=len(raw))]
    block = json.dumps(data,separators=(',',':')).encode()
    block += b' '*(-len(block)%4)
    with (OUT/'models/parkplatz.glb').open('wb') as file:
        file.write(struct.pack('<4sIII4s',b'glTF',2,28+len(block)+len(raw),len(block),b'JSON'))
        file.write(block)
        file.write(struct.pack('<I4s',len(raw),b'BIN\0'))
        file.write(raw)
    (OUT/'eifel/parkplatz.json').write_text(json.dumps(meta,indent=2)+'\n',encoding='utf8')


models = {key:v[0] for key,v in cars.items()}

models.update(Transporter=5.5,Wohnmobil=7.,Wohnwagen=6.,Anhaenger=5.5,Lastwagen=12.,Motorrad=2.1)


def panel(mat,c,a,b,normal,cut=0,light=1):
    p = V(c)
    if cut:
        coords = [(cut,0),(1-cut,0),(1,cut),(1,1-cut),(1-cut,1),(cut,1),(0,1-cut),(0,cut)]
    else:
        coords = [(0,0),(1,0),(1,1),(0,1)]
    m.face(mat,[p+a*(x-.5)+b*(y-.5) for x,y in coords],normal,uv=coords,ao=light)


def wheel_set(w,axles,r,spokes=6):
    for y in axles:
        for s in LR:
            if far:
                m.face(DISTANT_WHEEL,[(s*(w+.014),y+r*cos(i*tau/6),r*(1+sin(i*tau/6))) for i in range(6)],s*X,
                       uv=[(.5+.5*cos(i*tau/6),.5+.5*sin(i*tau/6)) for i in range(6)])
                continue
            if near:
                m.face(DARK,[(s*(w+.008),y+(r+.046)*cos(t*pi),r+(r+.046)*sin(t*pi)) for t in span(14)]
                       +[(s*(w+.008),y-r-.046,r*.65),(s*(w+.008),y+r+.046,r*.65)],s*X)
                for i in range(12):
                    def arch_pt(j,d):
                        a = pi*j/12
                        return V((s*(w+d),y+(r+.059)*cos(a),r+(r+.059)*sin(a)))
                    m.face(BLACK,[arch_pt(i,-.079),arch_pt(i,.066),arch_pt(i+1,.066),arch_pt(i+1,-.079)],Z,('guard',s,y))
                    m.beam(BLACK,arch_pt(i,.066),arch_pt(i+1,.066),.025,.037,omit=(-3,3))
            if near and len(axles)>2:
                # Deep stamped steel truck wheels with recessed hubs.
                p = V((s*w,y,r))
                m.rod(RUBBER,p-s*.266*X,p+s*.043*X,r,16)
                m.rod(ALLOY,p+.044*s*X,p+.056*s*X,r*.64,16)
                m.rod(STEEL,p+.057*s*X,p+.088*s*X,r*.36,12)
                for t in span(8)[:-1]:
                    c = p+s*X*.057+r*.489*(Y*sin(t*tau)+Z*cos(t*tau))
                    panel(DARK,c,Y*.063,Z*.063,s*X,.3)
            else:
                tire(w+.042,y,r,.197,s,spokes)


def hitch(w):
    for s in LR:
        m.beam(STEEL,(s*w,1.43,.394),(0,.14,.394),.089,.091,omit=(-3,3))
    if near:
        m.rod(STEEL,(0,0,.394),(0,.418,.394),.063,10)
        m.rod(STEEL,(.119,.431,.135),(.119,.431,.669),.026,8)
        m.rod(RUBBER,(.09,.431,.083),(.156,.431,.083),.083,12)
        m.beam(BLACK,(0,.059,.426),(0,.263,.53),.046)


def tailboard(w,y,z):
    panel(PLATE,(0,y+.021,z),X*.51,Z*.119,Y)
    for s in LR:
        panel(TAIL,(s*w*.796,y+.022,z),s*X*.308,.14*Z,Y,.08 if near else 0)
        if near:
            panel(ORANGE,(s*w*.796+s*.112,y+.024,z),s*X*.061,.121*Z,Y)


def transporter(L):
    w = 1.03
    wheel_set(w,[3.153,3.892],.289)
    hitch(.738)
    if far:
        m.beam(STEEL,(0,.747,.392),(0,1.103,.981),.124,omit=(-3,3))
    for s in LR:
        m.box(STEEL,(s*.705,3.239,.527),(.56,4.466,.143))
        if far: continue
        m.box(BLACK,(s*.705,3.24,.606),(.453,4.39,.015))
        for x in [.437,.973]:
            m.box(ALLOY,(s*x,3.24,.644),(.039,4.405,.093))
        if near:
            for i in range(24):
                for x in [.54,.87]:
                    panel(STEEL,(s*x,1.18+i*.181,.617),.067*X,.116*Y,Z,.22)
            m.beam(STEEL,(s*.793,1.05,.588),(s*.793,.82,.894),.049)
            m.beam(STEEL,(s*.793,.82,.894),(s*.793,1.25,1.031),.055)
            for y in (1.109,2.878,4.5,5.346):
                panel(ORANGE,(s*.997,y,.517),Y*.119,Z*.052,s*X)
    for y in ([1.04,5.398] if far else [1.054,2.064,3.153,3.892,4.704,5.398]):
        m.box(STEEL,(0,y,.438),(2.004,.145,.145))
    if not far:
        tailboard(1,5.481,.449)
        m.rod(BLACK,(-.24,1.08,.842),(.24,1.08,.842),.076,8)
        m.beam(STEEL,(0,.794,.391),(0,1.08,.842),.086)


def camper(start,L,w,H,towed):
    if far:
        m.box(WHITE,(0,(start+L)/2,(H+.39)/2),(2*w,L-start,H-.39))
    else:
        rows = [(.37,w-.078,start+.07,L-.072,.09),(.539,w,start,L,.111),
                (H-.455,w,start+.029,L-.015,.126),(H-.163,w-.029,start+.235,L-.082,.14),
                (H,w-.111,start+.498,L-.194,.134)]
        if not towed:
            rows = [(.37,w-.069,start+.147,L-.081,.1),(.538,w,start,L,.1),
                    (2.046,w,start,L,.106),(2.167,w,.866,L,.129),
                    (H-.463,w,.81,L-.01,.131),(H-.19,w-.019,1.09,L-.054,.116),
                    (H,w-.109,1.638,L-.13,.124)]
        m.loft([BLACK]+[WHITE]*(len(rows)-2),rows,3 if near else 1)
    for s in LR:
        for frac,width in ([(.50,1.43),(.812,1.09)] if towed and s==-1 else [(.21,1.27),(.812,1.09)]):
            center = V((s*(w+.009),mix(start,L,frac),1.743))
            panel(BLACK,center,Y*width,Z*.634,s*X,.118 if near else 0)
            if near:
                panel(GLASS,center+s*X*.012,Y*(width-.074),Z*.561,s*X,.107)
                m.box(STEEL,center+s*X*.019+Z*.329,(.051,width,.047))
        if far: continue
        for z,ht,mat in [(1.224,.139,PANEL),(1.322,.039,STEEL),(.94,.047,PAINT)]:
            panel(mat,(s*(w+.005),mix(start,L,.5),z),Y*(L-start-.34)+Z*.214,Z*ht,s*X)
        if near:
            x = s*(w+.016)
            if s==-1:
                c = V((x,mix(start,L,.211 if towed else .493),1.424))
                panel(SEAM,c,Y*.657,Z*1.871,s*X,.041)
                panel(WHITE,c+s*X*.006,Y*.626,Z*1.837,s*X,.04)
                panel(GLASS,c+s*X*.011+Z*.383,Y*.374,Z*.542,s*X,.166)
                m.box(BLACK,c-Y*.221+X*s*.025,(.044,.078,.152))
                m.box(STEEL,(x,c.y,.332),(.315,.679,.069))
                m.box(WHITE,(x,mix(start,L,.52),H-.176 if towed else H-.344),(.121,L-start-.686,.11))
            else:
                for z in [1.506,1.926]:
                    panel(INTAKE,(x,mix(start,L,.52),z),Y*.535,Z*.218,s*X,.052)
            panel(BLACK,(x,L-.877,.798),Y*.963,Z*.398,s*X,.054)
            panel(WHITE,(x+s*.004,L-.877,.798),Y*.937,Z*.378,s*X,.041)
            for y in (start+.24,L-.28):
                panel(ORANGE,(x,y,.588),.12*Y,.066*Z,s*X)
    if far: return
    if towed:
        panel(GLASS,(0,start+.003,1.77),X*1.684,Z*.709+Y*.016,-Y,.091)
    else:
        panel(GLASS,(0,.804,2.374),X*1.564,Z*.264-Y*.05,-Y,.129)
    panel(GLASS,(0,L+.006,1.773),X*1.417,Z*.728,Y,.062)
    m.box(WHITE,(0,L-.046,.54),(2*w-.059,.114,.238))
    tailboard(w,L+.011,.564)
    if near:
        for y in (L-1.08,L-2.79):
            m.loft(WHITE,[(H-.048,.316,y-.294,y+.294,.066),(H+.09,.271,y-.269,y+.269,.071)],2)
        for s in LR:
            panel(TAIL,(s*(w-.164),L-.023,H-.347),X*.127,Z*.054,Y)


def cab(L,w,h,depth,truck,van):
    sill = 1.694 if truck else 1.197
    top = 2.757 if truck else 1.988
    nose = .16 if truck else .483
    roof = .326 if truck else 1.067
    start = .375 if truck else .279
    if far:
        rings = [[(-a,b,z),(a,b,z),(a,depth,z),(-a,depth,z)] for z,a,b in
                 [(start,w,0),(sill,w,nose),(top,w-.046,roof),(h,w-.084,roof+.1)]]
        for j,(p,q) in enumerate(zip(rings,rings[1:])):
            for i in range(4):
                if j==1 and i!=1:
                    def side(v):
                        return mix(V(p[i-1]),V(p[i]),v),mix(V(q[i-1]),V(q[i]),v)
                    a,b = side(0 if i==2 else .65 if i==0 else 0)
                    d,e = side(.35 if i==2 else 1)
                    if i==0:
                        m.face(PAINT,[p[i-1],a,b,q[i-1]])
                    elif i==2:
                        m.face(PAINT,[d,p[i],q[i],e])
                    m.face(WINDOW if i!=3 or van else PAINT,[a,d,e,b])
                else:
                    m.face(FRONT if j==1 else PAINT,[p[i-1],p[i],q[i],q[i-1]])
        m.face(PAINT,rings[-1],Z)
        panel(INTAKE,(0,nose*.5-.035,mix(start,sill,.5)),X*1.194,(Z*(sill-start)+Y*nose)*.57,-Y)
        for s in LR:
            panel(HEAD,(s*.765,nose*.392-.031,mix(start,sill,.392)),s*.34*X,(Z*(sill-start)+Y*nose)*.176,-Y)
        return
    rows = [(start,w-.085,.066,depth-.048,.128),(start+.115,w,0,depth,.187),
            (start+.409,w,.035,depth,.191),(sill,w,nose,depth,.183),
            (top,w-.041,roof,depth-.053,.184),(h-.156,w-.086,roof+.062,depth-.119,.14),
            (h,w-.17,roof+.226,depth-.184,.131)]
    if not truck and not van:
        rows = rows[:-2]+[(h,w-.095,roof+.12,depth-.064,.11)]
    if not truck:
        rows.insert(3,(.978,w,.145,depth,.181))
    m.loft([BLACK,BLACK]+[PAINT]*(len(rows)-3),rows,5 if near else 1)
    def screen(u,v):
        return V(((w-.139-.041*v)*u,mix(nose,roof,v)-.012-.044*(1-u*u),mix(sill,top,v)))
    m.grid(FRONT,screen,[-1,-.89,-.53,0,.53,.89,1] if near else [-1,0,1],[0,.49,1],-Y,object(),lambda u,v:(.5+.5*u,v))
    def front_y(z):
        return curve(z,[(start+.115,0),(start+.409,.035)]+([] if truck else [(.978,.145)])+[(sill,nose)])
    def grille(u,v):
        z = mix(start+.343,sill-.127 if truck else .944,v)
        return V((u*(.59+.084*v),front_y(z)-.012-.024*(1-u*u),z))
    m.grid(INTAKE,grille,[-1,-.79,0,.79,1],[0,.163,.5,1],-Y,object())
    m.box(BLACK,(0,.079,start+.163),(1.28,.182,.194))
    panel(PLATE,(0,-.015,start+.166),X*.52,Z*.119,-Y)
    for s in LR:
        x = w*s
        y = 2.07 if truck else 2.022
        def win(u,v):
            return V((s*(w+.009-v*.041),mix(mix(nose+.209,roof+.102,v),y,u),mix(sill,top,v)))
        m.grid(WINDOW,win,[0,.5,1],[0,.5,1],s*X,object())
        def lamp(u,v):
            z = start+.378+.064*u+v*(.194 if truck else .204)
            return V((s*mix(.671,w-.04,u),front_y(z)-.024+.067*u**4,z))
        m.grid(HEAD,lamp,[0,.36,.78,1],[0,.16,.52,1],-Y,object())
        if near:
            a = -.836 if s<0 else -.035
            m.grid(BLACK,lambda u,v: screen(u,v)-Y*.011,[a,a+.331,a+.646],[.069,.093],-Y)
            if not truck:
                m.beam(SEAM,(s*.765,.141,.981),(s*.844,nose-.006,sill),.009)
                m.beam(SEAM,(0,.14,.978),(s*.768,.14,.978),.008)
                m.beam(BLACK,(s*.911,nose-.028,sill),(s*.89,roof-.031,top-.041),.026)
            else:
                m.box(BLACK,(s*.945,.351,2.973),(.158,.066,.079))
                m.box(WHITE,(s*.945,.315,2.973),(.138,.013,.046))
        if near:
            p = win(.14,.362)+s*.137*X
            m.beam(BLACK,p-.212*s*X-.145*Z,p,.052)
            m.box(BLACK,p,(.19,.126,.416 if truck else .316))
            m.rod(BLACK,p-.148*Z,p+.13*Z,.103,12,.096)
            m.box(FOGLIGHT,p-Y*.099+Z*.049,(.123,.013,.028))
            panel(CHROME,p+.104*Y,.162*X,Z*(.359 if truck else .26),Y,.12)
            m.box(BLACK,(x,y-.109,sill-.077),(.073,.148,.06))
            m.beam(SEAM,(x,y+.063,.537),(x,y+.063,sill),.012)
            m.beam(SEAM,(x,y+.063,sill),(x-.041*s,y+.063,top),.012)
            m.beam(SEAM,(x-.041*s,y+.063,top),(x-.041*s,roof+.085,top),.012)
            m.box(BLACK,(x*.95,y-.118,start+.069),(.18,.391,.052))
            if van:
                m.box(BLACK,(x,3.791,.669),(.026,2.912,.154))
                m.box(STEEL,(x,3.754,1.548),(.039,2.946,.042))
                m.beam(SEAM,(x,3.508,.526),(x,3.508,sill),.011)
                m.beam(SEAM,(x,3.508,sill),(x-.041*s,3.508,top),.011)
                m.beam(SEAM,(x-.041*s,3.508,top),(x-.057*s,3.508,2.136),.011)
                m.beam(SEAM,(x-.057*s,3.508,2.136),(x-.057*s,2.085,2.136),.011)
                m.beam(SEAM,(x-.057*s,2.085,2.136),(x-.041*s,2.085,top),.011)
                m.beam(STEEL,(x-.029*s,2.193,1.814),(x-.029*s,5.209,1.814),.016)
                m.box(BLACK,(x,2.348,1.096),(.05,.178,.072))
            panel(FOGLIGHT,(s*.802,.002,start+.212),X*.167,Z*.079,-Y,.18)
    if near:
        for i in range(5 if truck else 3):
            v = .116+i*(.19 if truck else .371)
            m.grid(STEEL,lambda a,b: grille(a,b)-.009*Y,[-1,-.79,0,.79,1],[v,v+.043],-Y,object())
    if van:
        for s in LR:
            panel(GLASS,(s*.439,L-.012,1.604),X*.775,Z*.739-Y*.048,Y,.076)
            panel(TAIL,(s*.894,L+.001,1.126),X*.126,Z*.714-Y*.021,Y)
        m.box(BLACK,(0,L-.042,.402),(1.936,.143,.184))
        panel(PLATE,(0,L+.034,.41),X*.52,Z*.119,Y)
        if near:
            m.beam(SEAM,(0,L+.008,.51),(0,L+.008,sill),.012)
            m.beam(SEAM,(0,L+.008,sill),(0,L-.051,2.16),.012)
            m.box(BLACK,(.164,L-.003,1.109),(.225,.053,.066))


def commercial(name,L):
    if name=='Motorrad':
        return bike()
    if name=='Anhaenger':
        return transporter(L)
    if name=='Wohnwagen':
        hitch(.834)
        camper(1.098,L,1.154,2.618,True)
        wheel_set(1.154,[3.57],.329)
    elif name=='Lastwagen':
        cab(L,1.218,3.549,2.476,True,False)
        m.box(WHITE,(0,7.367,2.542),(2.524,9.266,2.827))
        if far:
            m.box(BLACK,(0,6.273,.829),(1.89,10.617,.512),omit=(3,-3))
        else:
            m.box(BLACK,(0,6.278,.828),(1.853,10.58,.569))
            for s in LR:
                for z in [1.178,3.902]:
                    m.box(STEEL,(s*1.258,7.367,z),(.042,9.27,.086))
                m.box(STEEL,(s*1.076,6.748,.726),(.26,3.984,.477))
                if near:
                    for y in [2.763,L-.041]:
                        m.box(ALLOY,(s*1.259,y,2.526),(.048,.086,2.809))
                    for y in range(3,12):
                        panel(ORANGE,(s*1.286,y,1.174),Y*.101,Z*.053,s*X)
                    for x in [.224,.987]:
                        m.rod(STEEL,(s*x,L+.024,1.223),(s*x,L+.024,3.878),.028,6)
                        m.box(STEEL,(s*x,L+.067,1.667),(.073,.04,.274))
            m.box(BLACK,(0,L-.123,.88),(2.457,.248,.291))
            m.box(STEEL,(0,L-.057,.498),(2.324,.114,.128))
            tailboard(1.21,L,.88)
            m.box(SEAM,(0,L,2.55),(.019,.019,2.777))
        wheel_set(1.217,[1.331,4.01,9.637,10.831],.514)
    else:
        van = name=='Transporter'
        cab(L,1.021,2.616 if van else 2.166,L if van else 2.286,False,van)
        if not van:
            camper(2.237,L,1.154,3.046,False)
        wheel_set(1.021,[.996],.362)
        wheel_set(1.021 if van else 1.154,[4.403 if van else 5.362],.362)


def bike():
    if far:
        for y in (.321,1.779):
            m.rod(RUBBER,(-.08,y,.321),(.08,y,.321),.321,7,caps=False)
            for s in LR:
                pts = [(cos(i*tau/7),sin(i*tau/7)) for i in range(7)]
                m.face(DISTANT_WHEEL,[(s*.08,y+.321*u,.321*(1+v)) for u,v in pts],s*X,
                       uv=[(.5+u*.5,.5+v*.5) for u,v in pts])
        m.box(BLACK,(0,1.053,.528),(.459,.699,.535))
        m.beam(PAINT,(0,.418,.961),(0,1.946,.834),.366,.197)
        m.beam(STEEL,(0,.321,.321),(0,.643,1.157),.093)
        return
    for y,width in [(.321,.131),(1.779,.194)]:
        tire(width*.5,y,.321,width,1,6,True)
    m.loft(PAINT,[(.641,.165,.61,1.279,.117),(.886,.296,.546,1.284,.239),
                  (1.073,.203,.626,1.11,.16),(1.103,.104,.729,.96,.092)],4 if near else 1)
    m.loft(BLACK,[(.703,.133,1.057,1.719,.129),(.803,.209,1.114,1.894,.128),
                  (.866,.159,1.443,1.889,.12)],3 if near else 1)
    m.loft(PAINT,[(.712,.111,.242,.556,.085),(.953,.222,.26,.647,.141),
                  (1.022,.181,.345,.651,.121)],2 if near else 1)
    m.loft(DARK,[(.19,.122,.818,1.214,.111),(.317,.226,.766,1.315,.138),
                 (.591,.233,.76,1.298,.156),(.762,.174,.863,1.243,.104)],2 if near else 1)
    if near:
        m.loft(PAINT,[(.663,.126,1.422,1.763,.099),(.758,.188,1.392,1.924,.122),
                      (.81,.171,1.518,1.946,.14)],3)
        m.rod(CHROME,(0,.86,1.081),(0,.86,1.115),.067,10)
        m.rod(BLACK,(0,.86,1.116),(0,.86,1.12),.043,8)
        m.beam(BLACK,(0,1.819,.834),(0,1.971,.683),.052)
        m.grid(BLACK,lambda u,v:(u,1.779+.37*cos(v),.321+.37*sin(v)),[-.117,0,.117],
               [1.451+i*.219 for i in range(7)],Z,object())
    panel(HEAD,(0,.229,.889),.301*X,.153*Z,-Y,.206)
    panel(TAIL,(0,1.948,.793),X*.219,Z*.084,Y)
    panel(PLATE,(0,1.962,.688),.194*X,.154*Z-.081*Y,Y)
    m.beam(BLACK,(-.397,.681,1.049),(.397,.681,1.049),.039)
    for s in LR:
        m.rod(CHROME,(s*.117,.321,.309),(s*.117,.579,1.038),.032,8 if near else 5)
        m.beam(STEEL,(s*.128,1.041,.411),(s*.128,1.779,.321),.071,.096)
        m.beam(PAINT,(s*.183,.73,.752),(s*.183,1.818,.813),.078,.096)
        m.beam(BLACK,(s*.238,.681,1.049),(s*.346,.596,1.228),.018)
        if near:
            mirror = V((s*.346,.596,1.228))
            m.rod(BLACK,mirror-X*.061,mirror+X*.061,.042,8,.035)
            panel(CHROME,mirror+.041*Y,X*.112,Z*.067,Y,.211)
            m.rod(STEEL,(s*.168,1.18,.419),(s*.168,1.468,.794),.032,7)
            m.rod(BLACK,(s*.168,1.409,.424),(s*.168,1.532,.731),.044,6)
            m.rod(FOGLIGHT,(s*.188,1.176,.302),(s*.341,1.176,.302),.026,6)
        else:
            m.box(BLACK,(s*.346,.596,1.228),(.137,.046,.078))
        if not near: continue
        m.rod(BLACK,(s*.276,.681,1.049),(s*.424,.681,1.049),.029,8)
        m.rod(STEEL,(s*.108,.321,.309),(s*.108,.437,.625),.052,9)
        m.rod(STEEL,(s*.203,1.085,.468),(s*.279,1.085,.468),.147,12)
        m.rod(BLACK,(s*.28,1.085,.468),(s*.29,1.085,.468),.099,10)
        m.beam(PAINT,(s*.221,.701,.916),(s*.221,1.256,.437),.065)
        m.beam(STEEL,(s*.203,1.206,.446),(s*.161,1.608,.824),.046)
        for i in range(6):
            m.box(STEEL,(s*.204,.883,.521+i*.046),(.091,.236,.016))
        m.beam(STEEL,(s*.1,.748,.546),(s*.105,.679,.231),.044)
        m.rod(CHROME,(s*.105,.679,.232),(s*.199,1.53,.309),.023,8)
        m.rod(ALLOY,(s*.199,1.462,.298),(s*.217,1.913,.511),.069,10,.093)
        m.rod(BLACK,(s*.217,1.913,.511),(s*.217,1.946,.526),.059,8)
        m.box(ORANGE,(s*.224,.35,.933),(.061,.061,.041))
    if near:
        m.grid(PAINT,lambda u,v:(u,.321+.36*cos(v),.321+.36*sin(v)),[-.086,0,.086],
               [.49+i*.183 for i in range(13)],Z,object())
        m.beam(BLACK,(.104,1.069,.319),(.362,1.216,0),.026)
        panel(GLASS,(0,.399,1.085),.306*X,.18*Z+.094*Y,-Y,.169)




models.update(dict.fromkeys('Strassenlampe Holzmast Gittermast Bank Picknicktisch Muelleimer Mobilklo Schranke Infotafel Pavillonzelt Campingzelt Holzzaun Maschendraht Leitplanke_Strasse Leitpfosten Ortsschild Streckenposten Hecke Heuballen'.split()))


def mast(name):
    if name=='Strassenlampe':
        m.rod(STEEL,(0,0,0),(0,0,7.44),.093,10 if near else 5,.052,False)
        if near:
            m.rod(STEEL,(0,0,0),(0,0,.68),.139,12)
            for i in range(6):
                def bend(j):
                    return (0,.49*(cos(j*pi/12)-1),7.44+.49*sin(j*pi/12))
                m.rod(STEEL,bend(i),bend(i+1),.052,8,caps=False)
            m.rod(STEEL,(0,-.49,7.93),(0,-1.62,7.93),.052,8)
            m.loft(STEEL,[(7.76,.153,-2.262,-1.501,.13),(7.941,.213,-2.362,-1.456,.19),
                          (8.048,.154,-2.291,-1.546,.123)])
            m.loft(FOGLIGHT,[(7.701,.12,-2.229,-1.715,.103),(7.769,.143,-2.25,-1.681,.122)])
        else:
            m.beam(STEEL,(0,0,7.421),(0,-1.66,7.943),.117)
            m.box(STEEL,(0,-1.902,7.946),(.398,.888,.275))
            panel(WHITE,(0,-1.902,7.804),X*.37,Y*.77,-Z)
    elif name=='Holzmast':
        m.rod(WOOD,(0,0,0),(0,0,9),.164,10 if near else 5,.102)
        m.box(STEEL,(0,0,8.489),(2.3,.118,.128))
        if near:
            for x in [-1,-.38,.38,1]:
                m.rod(STEEL,(x,0,8.55),(x,0,8.913),.035)
                for z in [8.674,8.762,8.85]:
                    m.rod(DARK,(x,0,z),(x,0,z+.059),.09,8,.048)
            for s in LR:
                m.beam(STEEL,(0,0,7.839),(s*.88,0,8.5),.055)
            for z in [1.209,1.405,8.293,8.653]:
                m.rod(STEEL,(0,0,z),(0,0,z+.049),.17 if z<2 else .122,10)
    else:
        def leg(i,j,k):
            t = k/8
            return V((i*mix(2,.278,t),j*mix(2,.278,t),26*t))
        for i in LR:
            for j in LR:
                if near:
                    m.beam(STEEL,leg(i,j,0),leg(i,j,8),.166)
                    for k in range(8):
                        for a,b in [(-i,j),(i,-j)]:
                            m.beam(STEEL,leg(i,j,k),leg(a,b,k+1),.084,omit=(-3,3))
                        m.beam(STEEL,leg(i,j,k+1),leg(-i,j,k+1) if i==j else leg(i,-j,k+1),.097,omit=(-3,3))
                else:
                    a,b = leg(i,j,0),leg(i,j,8)
                    panel(STEEL,(a+b)*.5,V((i*.19,-j*.19,0)),b-a,(i,j,0))
                    for k in range(4):
                        p,q = leg(i,j,2*k),leg(-i,j,2*k+2)
                        panel(STEEL,(p+q)*.5,.124*X,q-p,j*Y)
        for z,w in [(18.2,6.1),(22.91,4.509)]:
            if near:
                m.beam(STEEL,(-w,0,z),(w,0,z),.246)
                for i in LR:
                    m.beam(STEEL,(0,0,z+2.044),(i*w,0,z),.137)
                    m.rod(DARK,(i*w,0,z-.965),(i*w,0,z),.099,7)
                    for k in range(5):
                        m.rod(STEEL,(i*w,0,z-.891+.147*k),(i*w,0,z-.829+.147*k),.167,5,.118,False)
            else:
                m.box(STEEL,(0,0,z),(w*2,.211,.251),omit=(-1,1))


def furniture(name):
    if name=='Bank':
        for s in LR:
            m.box(STEEL,(s*.688,0,.206),(.099,.429,.412))
            if near:
                m.beam(STEEL,(s*.688,.146,.271),(s*.688,.298,.909),.063)
                m.box(STEEL,(s*.688,0,.037),(.145,.548,.074))
        for j in range(4 if near else 1):
            m.box(WOOD,(0,(j-1.5)*.123 if near else 0,.453),(1.857,.112 if near else .486,.082))
        for j in range(3 if near else 1):
            c = V((0,.199,.608))+V((0,.031,.134))*(j if near else 1)
            m.box(WOOD,c,(1.857,.055,.116 if near else .371),(X,Y*.977-Z*.214,Z*.977+Y*.214))
    elif name=='Picknicktisch':
        for s in LR:
            for t in LR:
                a,b = (s*.67,t*.685,0),(s*.67,t*.218,.767)
                if near:
                    m.beam(WOOD,a,b,.111,.096)
                else:
                    panel(WOOD,(V(a)+V(b))*.5,Y*.129,V(b)-V(a),s*X)
            if near:
                m.box(WOOD,(s*.67,0,.396),(.092,1.748,.101))
                m.beam(WOOD,(0,0,.761),(s*.664,0,.409),.074)
            for i in range(2 if near else 1):
                m.box(WOOD,(0,s*(.743+.143*i if near else .804),.481),(1.922,.132 if near else .283,.07))
        for j in range(6 if near else 1):
            m.box(WOOD,(0,(j-2.5)*.14 if near else 0,.798),(1.974,.131 if near else .82,.068))
    elif name=='Muelleimer':
        n = 16 if near else 6
        m.rod(PANEL,(0,0,.049),(0,0,.837),.207,n,.267)
        m.rod(BLACK,(0,0,.838),(0,0,.873),.288,n)
        if near:
            for a in range(18):
                p = (X*cos(a*tau/18)+Y*sin(a*tau/18))
                m.beam(WOOD,p*.213+Z*.069,p*.268+Z*.796,.049,.036)
            for z,r in [(.156,.244),(.726,.29)]:
                m.rod(STEEL,(0,0,z),(0,0,z+.039),r,n)
            for s in LR:
                m.rod(STEEL,(s*.243,0,.861),(s*.243,0,1.056),.022)
            m.rod(PANEL,(0,0,1.038),(0,0,1.115),.307,n,.212)
    elif name=='Mobilklo':
        if far:
            m.box(BLUE,(0,0,1.05),(1.145,1.24,2.1))
            m.box(WHITE,(0,0,2.191),(1.198,1.289,.182))
            panel(PANEL,(0,-.624,1.102),.924*X,1.79*Z,-Y)
            return
        m.loft([BLACK,BLUE,BLUE,WHITE,WHITE],[(0,.549,-.57,.57,.07),(.131,.58,-.619,.619,.079),
               (2.062,.58,-.619,.619,.079),(2.128,.598,-.636,.636,.09),(2.247,.58,-.62,.62,.083),
               (2.328,.491,-.537,.537,.092)])
        panel(SEAM,(0,-.626,1.113),X*.922,Z*1.891,-Y,.052)
        panel(BLUE,(0,-.637,1.113),X*.884,Z*1.852,-Y,.052)
        m.box(BLACK,(.309,-.667,1.087),(.096,.065,.201))
        m.box(RED,(.309,-.703,1.149),(.076,.015,.04))
        for s in LR:
            for j in range(6):
                m.box(BLUE,(s*.587,-.458+j*.183,1.),(.048,.097,1.554))
            panel(INTAKE,(s*.584,0,1.943),.85*Y,.159*Z,s*X)
        for z in [.501,1.182,1.791]:
            m.box(BLACK,(-.432,-.646,z),(.066,.029,.127))
    elif name=='Infotafel':
        for s in LR:
            m.box(WOOD,(s*.89,0,1.117),(.117,.14,2.234))
            if near:
                m.box(WOOD,(0,0,1.491+s*.532),(1.823,.112,.084))
                m.box(PANEL,(0,s*.15,2.298),(2.192,.373,.063),(X,Y*.887-Z*s*.461,Z*.887+Y*s*.461))
        m.box(WHITE,(0,0,1.492),(1.68,.083,1.004))
        panel(PANEL,(0,-.046,1.841),1.586*X,.193*Z,-Y)
        if near:
            panel(FABRIC,(-.276,-.045,1.371),X*.986,Z*.599,-Y)
            for j in range(6):
                panel(STEEL,(.514,-.046,1.129+.087*j),.468*X,.027*Z,-Y)


def tent(name):
    if name=='Pavillonzelt':
        for s in LR:
            for t in LR:
                p = V((1.397*s,1.397*t,0))
                m.box(STEEL,p+Z*1.082,(.054,.054,2.164),omit=(-3,3))
                a,b = V((1.5*s,1.5*t,2.183)),V((-1.5*t,1.5*s,2.183))
                m.face(WHITE,[a,b,(0,0,3.126)],Z)
                m.face(BLUE,[a,b,b-Z*.214,a-Z*.214])
                if near:
                    for q in (X*s,Y*t):
                        m.beam(STEEL,p+Z*1.671,p-q*.612+Z*2.091,.033)
                    m.beam(STEEL,p+Z*2.12,(0,0,3.087),.047)
                    m.box(BLACK,p+Z*.025,(.169,.169,.05))
    elif name=='Campingzelt':
        def dome(t,u):
            a = (t-.5)*pi
            b = (u-.5)*pi
            return V((1.128*sin(a)*(.756+.244*cos(b)),1.314*sin(b)*(.846+.154*cos(a)),.067+1.317*cos(a)*cos(b)))
        n = 12 if near else 4
        m.grid(lambda t,u: PANEL if u<.26 and .25<t<.75 else FABRIC,dome,span(n),span(n),Z,object())
        if near:
            for i in range(n):
                for f in [lambda t:t,lambda t:1-t]:
                    a,b = i/n,(i+1)/n
                    m.rod(ORANGE,dome(a,f(a)),dome(b,f(b)),.015,5,caps=False)
            for t in [.25,.75]:
                for j in range(3):
                    m.rod(BLACK,dome(t,j/n),dome(t,(j+1)/n),.013,5)
            m.box(BLACK,(0,0,.053),(1.901,2.289,.106))
    else:
        m.box(WOOD,(0,0,.376),(2.362,1.746,.164))
        m.box(PANEL,(0,0,2.713),(2.658,2.078,.104),(X,Y*.996+Z*.086,Z*.996-Y*.086))
        for s in LR:
            for t in LR:
                p = V((s*1.089,t*.779,0))
                m.box(STEEL,p+Z*1.334,(.093,.093,2.668),omit=(-3,3))
                if near:
                    m.beam(STEEL,p+Z*2.198,p-X*s*.415+Z*2.599,.054)
            if near:
                m.box(WOOD,(s*1.09,0,.915),(.087,1.59,.929))
                for i in range(3):
                    a = V((s*(.65+i*.171),-.886,1.179))
                    m.rod(STEEL,a,a+V((s*.092,-.157,.35)),.036,7)
                    m.rod(BLACK,a+V((s*.092,-.157,.35)),a+V((s*.093,-.159,.354)),.028,7)
        panel(WOOD,(0,-.793,.916),2.235*X,.943*Z,-Y)
        if near:
            for z in [.449,.758,1.076,1.416]:
                m.box(STEEL,(0,-.809,z),(2.297,.067,.048))
            m.box(WOOD,(0,-.939,1.42),(2.345,.353,.054))
            for i in range(2):
                m.box(STEEL,(0,1.187-.237*i,.078+.152*i),(.989,.248,.156+.152*i))


def road(name):
    if name=='Schranke':
        m.box(RED,(-2.024,0,.543),(.387,.411,1.086))
        m.box(WHITE,(-2.024,0,1.143),(.421,.447,.114))
        m.box(MARK,(0,-.262,.998),(4.603,.078,.147))
        m.box(STEEL,(2.149,-.263,.478),(.093,.094,.956))
        if near:
            m.rod(BLACK,(-2.024,-.365,.988),(-2.024,-.176,.988),.111,12)
            m.box(WHITE,(-2.021,-.207,.413),(.306,.031,.661))
            m.box(STEEL,(-2.024,0,.058),(.437,.476,.116))
            for s in LR:
                m.beam(STEEL,(2.149,-.263,.856),(2.149,-.263+s*.139,1.139),.047)
    elif name in ['Holzzaun','Maschendraht']:
        chain = name=='Maschendraht'
        for s in LR:
            if chain:
                m.rod(STEEL,(1.217*s,0,0),(1.217*s,0,1.8),.033,8 if near else 5)
            else:
                m.box(WOOD,(s*1.168,0,.568),(.139,.134,1.136))
                if near:
                    m.rod(WOOD,(s*1.168,0,1.136),(s*1.168,0,1.221),.082,4,.02)
        if chain:
            panel(LINK,(0,0,.9),X*2.5,Z*1.776,-Y)
            if near:
                for z in [.063,.883,1.73]:
                    m.rod(STEEL,(-1.22,0,z),(1.22,0,z),.009,5)
                for i in range(24):
                    x = (i-11.5)*.103
                    m.rod(STEEL,(x,0,1.723),(x+.043,0,1.79),.006,4,caps=False)
                    m.rod(STEEL,(x,0,1.723),(x-.043,0,1.79),.006,4,caps=False)
        else:
            for z in [.398,.915]:
                m.box(WOOD,(0,-.089,z),(2.5,.067,.175))
                if near:
                    for s in LR:
                        m.rod(STEEL,(s*1.161,-.132,z),(s*1.161,-.099,z),.022,7)
            if near:
                m.beam(WOOD,(-1.131,.064,.369),(1.131,.064,.932),.084,.092)
    elif name=='Leitplanke_Strasse':
        for s in LR:
            m.box(STEEL,(s,0,.36),(.114,.077,.72))
            if near:
                m.box(STEEL,(s,-.097,.598),(.171,.121,.133))
                m.box(STEEL,(s,.046,.362),(.161,.029,.724))
                m.rod(ALLOY,(s,-.237,.607),(s,-.122,.607),.026,9)
        profile = [(0,.45),(-.066,.475),(-.093,.509),(-.092,.543),(-.038,.602),
                   (-.091,.661),(-.092,.707),(-.066,.733),(0,.759)]
        for (u,z),(v,h) in zip(profile,profile[1:]):
            m.face(STEEL,[(-2,u-.143,z),(2,u-.143,z),(2,v-.143,h),(-2,v-.143,h)],-Y)
    elif name=='Leitpfosten':
        m.loft([WHITE,BLACK,WHITE],[(0,.063,-.043,.043,.017),(.62,.063,-.043,.043,.017),
               (.88,.063,-.043,.043,.017),(1,.061,-.042,.042,.016)],3 if near else 1,ends=near)
        panel(WHITE,(0,-.045,.75),.041*X,.168*Z,-Y)
        if near:
            for z in [.689,.798]:
                m.rod(WHITE,(0,.043,z),(0,.046,z),.026,9)
    else:
        m.rod(STEEL,(0,0,0),(0,0,2.426),.044,10 if near else 5)
        m.box(STEEL,(0,-.078,2.034),(1.258,.048,.848))
        for i,(mat,w,h) in enumerate([(YELLOW,1.25,.84),(DARK,1.207,.796),(YELLOW,1.164,.754)]):
            panel(mat,(0,-.107-i*.003,2.034),w*X,h*Z,-Y,.044)
        if near:
            for z in [1.761,2.302]:
                m.box(STEEL,(0,-.021,z),(.371,.074,.039))


def hedge():
    rng = random.Random(812)
    u = rng.uniform
    m.loft(GREEN,[(0,1.414,-.314,.314,.161),(1.313,1.446,-.379,.379,.144),
                  (1.535,1.375,-.296,.296,.183)],1)
    if far: return
    for i in range(542):
        s = rng.choice(LR)
        tile = rng.choice([4,5,6,7,10,11])
        if i<377:
            n = Y*s
            p = V((u(-1.405,1.405),s*u(.302,.436),u(.107,1.443)))
            a,b = X,Z
        elif i<484:
            n = Z
            p = V((u(-1.401,1.401),u(-.299,.299),u(1.456,1.55)))
            a,b = X,Y
        else:
            n = s*X
            p = V((s*u(1.379,1.47),u(-.317,.317),u(.128,1.404)))
            a,b = Y,Z
        angle = u(-.94,.94)
        h = u(.126,.241)
        d = (a*cos(angle)+b*sin(angle)+n*u(-.691,.691))*h
        e = (b*cos(angle)-a*sin(angle)+n*u(-.39,.908))*h
        uv = [((tile%4+x)/4,(tile//4+y)/4) for x,y in [(0,1),(1,1),(1,0),(0,0)]]
        m.face(LEAF,[p-d-e,p+d-e,p+d+e,p-d+e],n,uv=uv,ao=u(.76,1.24))


def prop(name):
    if name in ['Strassenlampe','Holzmast','Gittermast']:
        mast(name)
    elif name in ['Bank','Picknicktisch','Muelleimer','Mobilklo','Infotafel']:
        furniture(name)
    elif name in ['Pavillonzelt','Campingzelt','Streckenposten']:
        tent(name)
    elif name=='Hecke':
        hedge()
    elif name=='Heuballen':
        m.rod(HAY,(-.637,0,.68),(.637,0,.68),.68,24 if near else 12)
        if near:
            for s in LR:
                for j in range(6):
                    r = .69-.093*j
                    for i in range(24):
                        def straw(n,d):
                            a = tau*n/24
                            return (s*.64,(r-d)*cos(a),.68+(r-d)*sin(a))
                        m.face(HAY,[straw(i,.014),straw(i+1,.014),straw(i+1,.027),straw(i,.027)],X*s,ao=.735)
            for x in [-.47,.47]:
                m.rod(HAY,(x,0,.68),(x+.013,0,.68),.684,24,caps=False)
    else:
        road(name)


build()

