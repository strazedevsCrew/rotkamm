"""Shared racing equipment. Metres, +Y forward. The sleeves are aimed at the
wrist every frame; the fitted gloves are driven by the wheel spindle."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).parent))
from meshlib import *

def suit_materials():
    material('Nomex','202933',.01,.724,norm='metal',ns=.761)
    material('Fingerleder','121820',.06,.571,norm='metal',ns=.431)
    material('Protektor','39434e',.13,.485,norm='metal',ns=.273)
    material('Gummierung','070b0e',.031,.446)
    material('Keder','ff5e19',.05,.48)
    material('Saum','afb5bb',.03,.658)
    material('Stickerei','e9edf0',.01,.613)
    material('Visier','143649',.945,.08,.0,.984)
    material('Helm','f7f6ec',.29,.168,.0,.98)

def loft(rows,key,n=24,power=.91):
    # Oval ring loft with softened joins and flatter dorsal surfaces.
    def oval(t):return math.copysign(abs(t)**power,t)
    shape=[[(x+rx*oval(cos(a)),y,z+rz*oval(sin(a))) for a in points(0,2*pi,n+1)[:-1]] for x,y,z,rx,rz in rows]
    return grid('Passform',shape,key,True,True,True)
def taper(path,radii,mt,n=12):
    rows=[]
    for j,p in enumerate(path):
        w=(Vector(path[min(j+1,len(path)-1)])-Vector(path[max(0,j-1)])).normalized()
        if j==0:u,v,w=basis(w)
        else:
            v=w.cross(u).normalized()
            u=v.cross(w).normalized()
        rows.append([Vector(p)+radii[j]*(u*cos(t)+v*sin(t)) for t in points(0,2*pi,n+1)[:-1]])
    grid('Schnitt',rows,mt,True,True)
def glove(s):
    # Local grip centre is the origin. Fingers curl behind the grip and
    # the thumb hooks over its inboard edge just below the top button.
    def at(x,y,z):return (s*x,y,z)
    group('Hand'+('L' if s<0 else 'R'))
    rows=[(.031,-.108,-.023,.033,.036),(.031,-.084,-.016,.031,.033),
          (.028,-.071,-.011,.03,.034),(.021,-.054,-.006,.032,.038),
          (.018,-.042,-.003,.036,.042),(.019,-.029,.001,.038,.045),
          (.019,-.016,.003,.035,.045),(.025,-.004,.003,.027,.044),
          (.029,.009,.003,.020,.041),(.025,.023,.003,.014,.033),
          (.021,.027,.003,.002,.013)]
    loft([(x*s,y,z,rx,rz) for x,y,z,rx,rz in rows],'Nomex',32,.84)
    bulb(at(.033,-.027,.007),(.023,.026,.037),'Protektor',12,20)
    # Padded knuckles, stitching and individual finger joints.
    for i in range(4):
        z=.036-.0214*i
        points0=[at(.023,-.026,z),at(.038,-.014,z),at(.039,.004,z),at(.033,.019,z-.001),at(.017,.03,z-.002),at(-.004,.029,z-.003),at(-.015,.016,z-.006),at(-.019,.011,z-.008)]
        r=1.-.048*i
        taper(points0,[k*r for k in (.006,.012,.0129,.0124,.0112,.011,.0102,.0023)],'Fingerleder')
        pipe([at(.048,-.011,z+.002),at(.05,.003,z+.001),at(.0435,.017,z)],.00102,'Keder' if i==0 else 'Gummierung',6)
        bulb(at(.045,-.012,z-.001),(.0095,.013,.0085),'Protektor',7,11)
    thumb=[at(.019,-.065,.001),at(.006,-.047,.013),at(-.012,-.036,.022),at(-.025,-.029,.032),at(-.032,-.017,.041),at(-.032,-.005,.046),at(-.03,.003,.046)]
    taper(thumb,[.012,.022,.021,.0177,.0156,.0142,.0038],'Fingerleder',18)
    bulb(at(-.032,-.003,.046),(.0138,.011,.0135),'Gummierung',7,14)
    pipe([at(.019,-.06,.027),at(.006,-.043,.035),at(-.01,-.032,.042),at(-.024,-.024,.048),at(-.033,-.014,.055)],.00114,'Saum',6)
    # A cinched cuff and forearm gauntlet.
    for a,b,w,h,k in [(-.153,-.088,.043,.039,'Fingerleder'),(-.15,-.144,.044,.043,'Keder'),
                      (-.106,-.09,.041,.039,'Gummierung'),(-.092,-.088,.04,.038,'Keder'),
                      (-.086,-.073,.036,.036,'Protektor')]:
        loft([(s*.038,a,-.031,w,h),(s*.032,b,-.02,w*.906,h*.938)],k,28)
    # The turned-in lining closes the gap to the moving forearm at full lock.
    loft([(s*.038,-.153,-.031,.043,.041),(s*.038,-.157,-.031,.038,.038),
          (s*.038,-.154,-.031,.029,.028),(s*.038,-.146,-.031,.005,.006)],'Gummierung',32)
    for i in range(4):
        pipe([at(.036+q,-.12+i*.004,.0078-13.*q*q) for q in points(-.021,.021,11)],.00106,'Protektor',6)
    pipe([at(.031,-.085,.014),at(.03,-.065,.023),at(.026,-.047,.037),at(.021,-.024,.048),at(.025,-.006,.048)],.00132,'Keder',6)
    for i in (-1,0,1):
        a,b=.027+.006*i,-.041+.005*i
        rod(at(a,b,.0428),at(a-.014,b+.012,.0448),(.0023,.0036),'Stickerei',.0006)
    pipe([at(.066,-.137,-.013),at(.059,-.103,-.002),at(.048,-.076,.002),at(.055,-.044,.012)],.0012,'Keder',6)
    # Segmented cuff seam around the dorsal side.
    for i in range(11):
        a=.31+i*.243
        beam(at(.036+.041*cos(a),-.13,-.028+.041*sin(a)),at(.036+.041*cos(a+.131),-.13,-.028+.041*sin(a+.131)),.00076,'Saum',5)

def sleeve(s):
    group('Arm'+('L' if s<0 else 'R'))
    rows=[]
    for i in range(36):
        t=i/35
        r=.065-.024*t+.0023*sin(47*t)+.0022*sin(82*t)+.004*exp(-((t-.37)/.111)**2)
        rows.append((s*.005*sin(pi*t),.275*t,.003*sin(5*t),r*.901,r))
    loft(rows,'Nomex',22)
    for k,color in [(0,'Keder'),(.0037,'Saum')]:
        pipe([(x+s*(rx-.0019),y,z+k+.012) for x,y,z,rx,rz in rows],.00116,color,5)
    loft([(x,y,z,rx+.001,rz+.001) for x,y,z,rx,rz in rows[20:23]],'Protektor',24)
    loft([(x,y,z,rx+.0014,rz+.0014) for x,y,z,rx,rz in rows[23:25]],'Keder',24)
    bulb((0,.003,0),(.059,.051,.056),'Nomex',10,16)

def driver():
    suit_materials()
    group('Fahrer')
    x=-.125
    bulb((x,-.124,.512),(.167,.137,.233),'Nomex',13,24)
    bulb((x,-.182,.68),(.183,.113,.083),'Nomex',11,18)
    for s in [-1,1]:
        a=(x+s*.151,-.144,.655);b=(x+s*.195,-.074,.379);c=(x+.149*s,.201,.501)
        beam(a,b,.067,'Nomex',14,.056);beam(b,c,.053,'Nomex',16,.038)
        bulb(b,(.054,.057,.063),'Nomex',8,12);bulb(c,(.043,.043,.053),'Fingerleder',8,14)
        rod((x+s*.066,-.009,.411),(x+s*.091,-.057,.687),(.04,.023),'Keder',.006)
        pipe([(x+s*.167,-.114,.67),(x+s*.214,-.047,.408),(x+s*.175,.122,.475)],.004,'Saum',6)
        beam((x+s*.112,.012,.308),(x+s*.114,.408,.373),.061,'Nomex',14,.062)
    y=-.177
    z=.824
    bulb((x,y,z),(.124,.149,.143),'Helm',17,32)
    bulb((x,y+.064,z-.058),(.108,.106,.067),'Protektor',11,27)
    for level,rad,col in [(.037,.006,'Keder'),(.052,.004,'Gummierung'),(-.037,.005,'Keder')]:
        pipe([(x+.12*cos(a),y+.147*sin(a),z+level) for a in points(.0,2*pi,37)[:-1]],rad,col,7,True)
    rows=[]
    for zz,rx,ry in [(-.039,.119,.149),(-.029,.124,.153),(.011,.126,.159),(.036,.122,.154),(.042,.119,.15)]:
        rows.append([(x+rx*sin(a),y+ry*cos(a),z+zz+.016*abs(sin(a))) for a in points(-1.61,1.61,32)])
    grid('Visier',rows,'Visier',True)
    for s in [-1,1]:
        beam((x+s*.121,y,z),(x+s*.129,y,z),.023,'Gummierung',20)
        beam((x+s*.129,y,z),(x+s*.131,y,z),.009,'Saum',10)
    return merge('Fahrer')

if __name__=='__main__':
    suit_materials()
    for s in [-1,1]:
        glove(s);sleeve(s)
    for g in groups:merge(g)
    save('Rennanzug')
    export('suit')

