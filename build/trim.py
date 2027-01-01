"""Panel shut lines, functional aero, cooling scoops, badges and tail assemblies."""
from coachwork import *
from glazing import sideglass

def side_trim():
    for sg,suffix in SIDES:
        j=both(sg)
        part("Tuer"+suffix)
        # Outer panel cuts emerge close to the window seals.
        d=A-ARCH
        fy=pick(.748,.565,.716)
        by=pick(-.57,-.85,-.705)
        path=[(fy,dims(fy)[3]),(fy+.026,.609),(fy-.074,.365),(fy-.156,.236),(.078,.209),(by+.283,.225),(by+.152,.286),(by+.093,.52),(by,.678),(by,dims(by)[3])]
        if INDEX==2:path=[(fy,dims(fy)[3]),(fy+.022,.62),(fy-.024,.333),(fy-.118,.246),(.057,.227),(by+.092,.236),(by,.388),(by,.6),(by,dims(by)[3])]
        pipe([skin(y,min(dims(y)[3],z),sg,.0018) for y,z in curve(path,80)],.00344,K,6)
        for y in [fy,by]:
            pipe([vadd(panel_top(y,sg*q),z=.0008) for q in points(outer(y),1.,22)],.0035,K,6)
        handle=by+.139
        zhandle=dims(handle)[3]-.053
        def handle_strip(t):
            y=handle+.083*t
            return skin(y,zhandle-.013*t,sg,.006)
        pipe([handle_strip(t) for t in points(-1.,1.,15)],.013,GL,7)
        pipe([vadd(handle_strip(t),sg*.005,z=.005) for t in points(-.942,.902,13)],.0078,W if INDEX==1 else E,7)
        bulb(handle_strip(-.838),(.013,.011,.01),E,6,9)
        # On the rear hips the Vela gets a full-height intake with internal vanes.
        # The front-engined Orsa exhausts its front arches through slim side blades.
        if INDEX==0:
            anchor=[(-.861,.674),(-.599,.609),(-.428,.542),(-.551,.483),(-.76,.267),(-.851,.247),(-.898,.433),(-.919,.621)]
            center=Vector((-.749,.466))
            path=curve(anchor,49,True)[:-1]
            def scoop(a,r,x):
                y,z=center.lerp(Vector(a),r)
                return skin(y,z,sg,x)
            for x1,r1,x2,r2,m in [(.005,.022,.015,.841,K),(.014,.838,.039,.946,C),(.039,.946,.044,1.,P),(.044,1.,.026,1.091,P),(.026,1.091,0,1.249,P)]:
                grid('Einlass',[[scoop(a,lerp(r1,r2,t),lerp(x1,x2,t)) for a in path] for t in seq(4)],m,True,True,flip=sg<0)
            for z in [.377,.437,.497,.557]:
                pipe([skin(y,z+.072*(y+.791),sg,.02) for y in points(-.854,-.76+(z-.356)*.638,12)],.0066,E,6)
            # Intake leading edge continues into the door skin as a gently tapering rib.
            guide=[(-.877,.646),(-.66,.643),(-.374,.596),(.062,.577),(.625,.596)]
            grid('Sicke',[[skin(y,z+dz*t,sg,off*t) for dz,off in [(-.073,-.005),(-.019,.022),(.0,.026),(.024,.01),(.046,-.002)]] for i,(y,z) in enumerate(curve(guide,45)) for t in [1-(i/45.)**.71]],P,flip=sg>0)
        elif INDEX==1:
            for j in range(3):
                path=[skin(lerp(.956,.612+j*.044,t),.585+.05*j-.054*t,sg,.002) for t in seq(19)]
                pipe(path,.0145,GL,8)
                pipe([vadd(v,sg*.014,z=-.008) for v in path],.0042,W,7)
        else:
            for axle in [A,-A]:
                part(('FlankeV' if axle>0 else 'FlankeH')+suffix)
                grid('Radlauf',[[skin(axle+(ARCH+t)*cos(a),R+(ARCH+t)*sin(a),sg,.012*ease(.057,0.,t)+.002) for t in [.0,.014,.032,.05,.058]] for a in points(0,pi,42)],B,flip=sg<0)
            part('Tuer'+suffix)
            for k in range(3):
                grid('Startkeil',[[skin(-.814+i*.239+.116*k+t*.077,.265+i*.243,sg,.006) for t in [0.,1.]] for i in seq(7)],B if k==0 else C,flip=sg<0)
        # Embossed rocker badge is deliberately small, the rest of the paint is unlettered.
        part("Emblem"+suffix,(2+both(sg),26+both(sg)))
        y=.485
        loc=skin(y,.296,sg,.011)
        caption(pick('GT','8','RS'),loc,.058,W,((0,sg,0),(0,0,1),(sg,0,0)),.99,0)

def cooling():
    part("Haube")
    for sg,suffix in SIDES:
        # Louvred heat extractors, inset under a rolled edge.
        def hood(u,t,z):
            x=pick(.249,.317,.348)+u*pick(.178,.113,.156)
            y=pick(1.11,1.05,1.262)+pick(.426,.622,.369)*t+.038*u
            return topxy(sg*(x+.038*t),y,z)
        rows=[[hood(u,t,.0043) for u in seq(11)] for t in seq(17)]
        grid('Abzug',rows,GL,flip=sg<0)
        for n in range(pick(5,6,4)):
            t=(n+.58)/pick(5,6,4)
            grid('Lamelle',[[hood(u,t+v,z) for u in points(.046,.965,13)] for v,z in [(-.072,.0046),(-.057,.022),(-.028,.024),(.06,.006)]],C,flip=sg<0)
        for i in [0,1]:
            pipe([hood(i,t,.004) for t in seq(18)],.0046,B)
        if INDEX==0:
            part("FlankeV"+suffix)
            for n in range(3):
                y=1.006+n*.085
                grid('Radentlüftung',[[vadd(panel_top(y+t,sg*q),z=z) for q in points(.779,.917,17)] for t,z in [(-.031,.003),(-.006,.013),(.027,.004)]],C,flip=sg<0)
            part('Haube')
        elif INDEX==1:
            for offset in [-.043,.031]:
                pipe([topxy(sg*(.502+t*.084+offset),A+.236+t*.385,.001) for t in seq(18)],.0029,E,6)
    if INDEX==2:
        # Functional central scoop on the hatch.
        def scoop(t,u):return topxy(u*.265*(1.-t*.21),1.171+.47*t,.047*t+.011*t**2-.036*t*u*u+.004)
        grid('Ansauger',[[scoop(t,u) for u in points(-1,1,29)] for t in seq(18)],P)
        grid('Einlass',[[scoop(1,u),topxy(.20935*u,1.641,.001)] for u in points(-1,1,27)],K)
        for sg in (-1,1):
            grid('Flanke',[[scoop(t,sg),topxy(sg*.266*(1-t*.21),1.171+.47*t,.001)] for t in seq(13)],P,flip=sg<0)
    if INDEX==0:
        part("Heckklappe")
        for j in range(5):
            y=-1.829-.069*j
            grid('Motorlüftung',[[topxy(x,y+t-.042*x*x,z) for x in points(-.511,.511,27)] for t,z in [(-.027,.001),(-.019,.018),(.016,.017),(.03,.003)]],C)

def tail():
    part('Fluegel',(4,5,7,9,20))
    if INDEX==1:
        # Integrated ducktail on the long-nose GT.
        def p(q,y,z):
            x,dy,h=panel_top(-L+y,q)
            return (x,dy,h+z*(1.-q**4))
        grid('Abrisskante',[[p(q,y,z) for q in points(-.971,.971,45)] for y,z in [(.002,.001),(-.026,.028),(-.023,.074),(.002,.079),(.075,.054),(.155,.011),(.211,.001)]],P)
        pipe([p(q,.004,.079) for q in points(-.951,.951,34)],.007,C,8)
        pipe([p(q,-.031,.043) for q in points(-.304,.304,15)],.0062,BRAKE)
        return
    y0=pick(-2.123,0,-1.827)
    z0=pick(1.039,0,1.442)
    span=pick(.946,0,.737)
    for sg,suffix in SIDES:
        if INDEX==0:
            x=sg*.511
            z=topxy(x,-1.995)[2]
            solid('Träger',[(x,-1.894,z-.027),(x,-1.957,z-.031),(x,-2.16,z0-.009),(x,-2.066,z0+.005)],(sg*.035,0,0),E,.009)
            box((x,-1.949,z+.007),(.072,.144,.027),B,.012)
            for y in [-1.903,-1.986]:
                beam((x-sg*.011,y,z+.016),(x-sg*.011,y,z+.024),.0075,W,8)
            xx=span*sg
            endplate=[(xx,y0-.164,z0+.091),(xx,y0-.143,z0-.069),(xx,y0+.154,z0-.026),(xx,y0+.155,z0+.029),(xx,y0+.022,z0+.067)]
            solid('Endscheibe',endplate,(sg*.013,0,0),C,.005)
            pipe([(xx+sg*.014,y0-.135,z0+.047),(xx+sg*.015,y0+.066,z0+.023)],.0065,P,6)
        else:
            x=.582*sg
            solid('Konsole',[(x,y0-.144,z0-.042),(x,y0+.148,z0-.173),(x,y0+.356,z0-.113),(x,y0+.146,z0+.012)],(sg*.102,0,0),B,.014)
    profile=[(-.148,.037),(-.099,.021),(.015,-.007),(.105,-.011),(.143,.001),(.145,.013),(.127,.028),(.074,.029),(-.037,.028),(-.137,.052),(-.148,.051)]
    grid('Flügel',[[ (span*t,y0+y+.046*t*t,z0+z+.028*t*t) for y,z in profile] for t in points(-1.,1.,37)],P if INDEX==2 else C,True,True)
    pipe([(span*t,y0-.146+.046*t*t,z0+.051+.028*t*t) for t in points(-1.,1.,35)],.0052,E)
    pipe([(span*t,y0-.15+.046*t*t,z0+.039+.028*t*t) for t in points(-.261,.261,13)],.0064,BRAKE)
