"""Sculpted front and rear clips with open inlets, radiator matrices and projector optics."""
from coachwork import *

def face(s,q,t,out=0):
    # Every ledge and lamp follows the compound wrap at the end of the body.
    a=abs(q)
    x,y,z=panel_top(L*s,q)
    z=lerp(FLOOR,z,t)
    x-=q*.044*(1.-t)**2
    roll=.5+.5*math.cos(pi*min(1,a))
    extension=(1.-a**6)
    bend=pick(.074,.056,.054) if s>0 else .058
    setback=(1.-t)*(.026+bend*(1.-t))-.016*math.sin(1.35*pi*t)
    setback+=.021*gauss((t-.155)/.12)-.011*gauss((t-.83)/.18)
    y+=s*(-extension*setback+out)
    return (x,y,z)

def limits(s,h):
    if s>0:
        q1=pick(.595-.138*h,.491+.083*h,.644-.103*h)
        q2=pick(.682-.049*h,.657+.045*h,.731-.047*h)
        q3=pick(.914+.008*h,.921-.005*h,.922-.022*h)
    else:
        q1=pick(.525+.071*h,.419+.157*h,.493+.071*h)
        q2=pick(.612+.063*h,.508+.154*h,.595+.069*h)
        q3=pick(.932-.015*h,.949-.029*h,.93-.019*h)
    corner=.028*(max(0.,1.-h*8.)**2+max(0.,(h-.91)*11.)**2)
    return (0.,q1-corner,q2+corner,q3-corner,1.)
def vent_z(s,q,h):
    a=abs(q)
    if s>0:
        low=pick(.127,.151,.172)+.064*a**3
        high=pick(.686,.792,.599)-pick(.128,.229,.091)*a+pick(.118,.042,.034)*ease(.52,.675,a)
        low+=.032*ease(.08,.57,a)-.056*ease(.658,.833,a)
    else:
        low=pick(.255,.169,.187)-.045*ease(.47,.728,a)
        high=pick(.576,.564,.546)-.055*ease(.22,.67,a)+.071*ease(.672,.929,a)
    return lerp(low,high,h)
def radiator(s,sg,j):
    central=j==0
    def at(u,h,d=0):
        lim=limits(s,h)
        round_in=ease(.0,.084,d)
        v=u*(1.-.106*round_in) if central else .047*round_in+u*(1.-.094*round_in)
        q=sg*lerp(lim[j],lim[j+1],v)
        t=vent_z(s,q,h+(0.5-h)*.056*round_in)
        return face(s,q,t,-d)
    # Thick inlet return and a recessed, metallic diamond grille against a black radiator.
    for depth0,depth1,mat in [(0,.012,P if s>0 else C),(.012,.094,B)]:
        for a in [0,1]:
            grid('Einlass',[[at(q,a,d) for q in seq(17)] for d in [depth0,depth1]],mat,flip=(s*sg>0)==(a==1))
            if a or not central:
                grid('Einlass',[[at(a,h,d) for d in [depth0,depth1]] for h in seq(12)],mat,flip=(s*sg<0)==(a==1))
    grid('Kühler',[[at(q,t,.093) for q in seq(17)] for t in seq(6)],K,flip=s*sg>0)
    if s<0 and not central:return
    vs=[];fs=[]
    nx=17 if central else (6 if s>0 else 8)
    ny=pick(6,8,7) if s>0 else 6
    for i in range(-1,nx*2+2):
        for k in (-1,1):
            # Diagonal pairs, clipped in grille parametrisation. No coplanar faces.
            u0=i/nx if k>0 else (i-ny)/nx
            u1=u0+k*ny/nx
            d=.075 if k>0 else .0765
            for z in range(ny):
                a=z/ny;b=(z+1)/ny
                x0=lerp(u0,u1,a);x1=lerp(u0,u1,b)
                if min(x0,x1)<-.0001 or max(x0,x1)>1.0001:continue
                rad=.044/nx;st=len(vs)
                vs.extend([at(clip(x0-rad),a,d),at(clip(x0+rad),a,d),at(clip(x1+rad),b,d),at(clip(x1-rad),b,d)])
                fs.append((st,st+1,st+2,st+3))
    geo('Streckmetall',vs,fs,E if s>0 else B,flip=sg*s>0)
    if s>0 and not central:
        for h in [ .232,.475,.743 ]:
            grid('Leitblech',[[vadd(at(u,h,d),z=z) for u in seq(9)] for d,z in [(.008,-.006),(.005,.001),(.014,.007),(.067,.041)]],C,flip=sg<0)
    if s>0 and central:
        if INDEX==1:
            for t in points(.08,.977,9):
                pipe([at(t,h,.032) for h in seq(9)],.0046,W,5)
            for h in [0.,1.]:pipe([at(u,h,.002) for u in seq(27)],.0082,W,7)
            pipe([at(1.,t,.003) for t in seq(18)],.008,W,7)
        else:
            for t in [.348,.682]:
                pipe([at(t,h,.032) for h in seq(8)],.0078,E,5)
            for h in [.269,.591]:
                pipe([at(u,h,.046) for u in seq(19)],.007,B,5)
def fascia(s):
    v=s>0
    nm='V' if v else 'H'
    keys=(0,1,6,8,10,11) if v else (4,5,7,9,12,13)
    # The upper fascia and the lower cover are independent parts.
    for sg,suffix in SIDES:
        for top in [0,1]:
            part('Bruecke'+nm if top else 'Schuerze'+nm,keys)
            def row(t):
                return [face(s,q,lerp(vent_z(s,q,top),float(top),t)) for q in [sg*math.sin(pi*u/2) for u in seq(39)]]
            grid('Querblende',[row(t) for t in [0.,.047,.17,.35,.51,.73,.886,.972,1.]],P,flip=(sg*s>0)==bool(top))
        for j in [1,3]:
            def section(h):
                a=limits(s,h)
                return [face(s,sg*q,vent_z(s,q,h)) for q in points(a[j],a[j+1],8)]
            grid('Bogen',[section(h) for h in seq(17)],P,flip=s*sg>0)
        part('Schuerze'+nm,keys)
        for j in [0,2]:radiator(s,sg,j)
        # Bevelled splitter lip with a recessed lower tray.
        part('Splitter' if s>0 else 'Diffusor',keys)
        rows=[]
        for q in seq(43):
            loc=face(s,sg*q,0)
            x=sg*(.042*q+.046*q**5)
            y=s*(pick(.128,.079,.094) if v else .075)*(.42+.58*q**2)
            z=.024*q**5+.015*gauss((q-.795)/.109)
            rows.append([vadd(loc,x=x*a,y=y*b,z=c+z) for a,b,c in [(0.,-3.,.001),(.67,.41,.026),(.97,.87,.024),(1.,1,.013),(.986,.99,-.007),(.946,.91,-.017),(.03,-3.3,-.03)]])
        grid('Spoilerlippe',rows,C,flip=s*sg>0)
        pipe([r[2] for r in rows],.0042,E if INDEX==0 else P,6)
        for t in ([.644,.865] if v else [.145,.324,.516,.74]):
            x=sg*t*dims(s*L)[0]
            rear_y=face(s,t,.0)[1]
            solid('Leitfinne',[(x,rear_y-s*.4,FLOOR+.022),(x,rear_y+s*.05,FLOOR-.029),(x,rear_y+s*.056,FLOOR+(.108 if not v else .016)),(x,rear_y-s*.15,FLOOR+.052)],(sg*.013,0,0),C,.004)
    part('Traeger'+nm,(0,1,6) if v else (4,5,7))
    dy=s*(L-.253)
    box((0.,dy,.304),(1.618,.087,.104),E,.025)
    box((0.,dy-s*.068,.331),(1.295,.069,.24),B,.016)
    box((0.,dy-s*.094,FLOOR+.016),(1.268,.461,.042),C,.018)
    for x in [-.469,-.179,.179,.469]:
        beam((x,dy-s*.051,FLOOR+.014),(x*.927,dy-s*.071,.451),.014,E,8)
    for x in [-.54,.54]:
        box((x,dy-s*.125,.305),(.104,.307,.106),E,.023)
    for z in points(.185,.442,12):
        box((0,dy+s*.034,z),(1.443,.019,.008),M,.002,steps=1)
    if not v:
        part('BrueckeH',keys)
        # Dark full-width recess between the jewel tail lamps.
        grid('Rückwand',[[face(s,q,t+.016*q*q,.004) for q in points(-.942,.942,45)] for t in points(.631,.879,7)],GL)
        for sg,suffix in SIDES:
            pipe([face(s,sg*q,.635+.014*q*q,.007) for q in seq(31)],.0075,B,7)
            for j in range(pick(1,2,1)):
                x=(pick(.686,.588,.646)+.127*j)*sg
                z=pick(.36,.349,.364)
                y=face(s,x/.892,.318)[1]
                r=pick(.08,.053,.069)
                a=Vector((x,y+.12,z));b=Vector((x,y-.024,z))
                part('Auspuff',keys)
                grid('Endrohr',[[(x+r*rr*cos(u),y+depth,z+r*rr*sin(u)) for u in points(0,2*pi,37)[:-1]] for rr,depth in [(1.,.112),(1.,-.029),(.976,-.036),(.924,-.037),(.837,-.034),(.816,-.022)]],W,True,True)
                grid('Rohrinnenwand',[[(x+r*rr*cos(u),y+depth,z+r*rr*sin(u)) for u in points(0,2*pi,37)[:-1]] for rr,depth in [(.816,-.022),(.783,.026),(.775,.082)]],E,True,True)
                beam((x,y+.093,z),(x,y+.079,z),r*.864,K,28)
        part('Blende',keys)
        # Inset maker's badge and plate, deliberately smaller than the grille.
        sy=face(-1,0.,.43,.006)[1]
        box((0,sy,.421),(.507,.032,.119),B,.011)
        box((0,sy-.021,.421),(.478,.014,.097),GL,.006)
        caption('R O T K A M M',(0,sy-.03,.421),.061,U,((1,0,0),(0,0,1),(0,-1,0)),.966)
        caption('  '.join(BADGE),(0,face(-1,0.,.75,.012)[1],face(-1,0,.75)[2]),.053,W,((1,0,0),(0,0,1),(0,-1,0)),1.,2)
    else:
        part('BrueckeV',keys)
        # Small metal crest lying on the sloped leading edge.
        y=L-.077
        z=topxy(0,y)[2]
        solid('Wappen',[(-.045,y-.023,z+.005),(.045,y-.023,z+.005),(0,y+.045,z+.002)],(0,0,.006),GL,.002)
        for sg,suffix in SIDES:
            beam((.034*sg,y-.014,z+.013),(0.,y+.031,z+.011),.0042,W,7)

def lights():
    for sg,suffix in SIDES:
        side=both(sg)
        k=(side,6,8,10+side,28+side)
        part("LichtV"+suffix,k)
        # Low smoked optical pod follows the fender's curvature. The guide,
        # projector lenses and bezel sit underneath a thin clear outer cover.
        def lamp(u,h=0.5,d=.0):
            w=math.sin(pi*u)**.56
            stem=pick(.533,.562,.486)+pick(.369,.358,.438)*u
            zeta=pick(.081,.048,.03)+pick(.186,.127,.066)*u**1.68
            width=pick(.237,.242,.173)*(.335+.664*w)
            c=stem+pick(.063,.043,.027)*(h-.5)*(.62+.38*w)
            y=L-zeta-(h-.24)*width
            x,y,z=panel_top(y,sg*c)
            return (x+sg*.0014,y+.0062+d*.162,z+.005+d)
        def pod(a,b,c,d,mt,offset,n):
            grid('Projektor',[[lamp(u,h,offset) for u in points(a,b,n)] for h in points(c,d,6)],mt,flip=sg>0)
        pod(0.,1.,0.,1.,GL,.0012,29)
        pod(.024,.976,.056,.941,E,.0038,27)
        pod(.047,.954,.093,.892,K,.0056,26)
        per=[lamp(u,.0,.004) for u in seq(28)]+[lamp(1.,t,.004) for t in seq(6)[1:]]+[lamp(1-u,1.,.004) for u in seq(28)[1:]]+[lamp(0.,1.-t,.004) for t in seq(6)[1:-1]]
        pipe(per,.0049,B,7,True)
        count=pick(3,2,3)
        for i in range(count):
            u=(.218+i*.249) if INDEX!=1 else (.282+i*.338)
            du=pick(.069,.106,.066)
            def optic(r,a,d):
                return lamp(u+du*r*cos(a),.585+.256*r*sin(a),d)
            for radius,material_,h in [(1.26,E,.0072),(1.107,W,.008),(1.,GL,.009),(.856,COOL,.011)]:
                grid('Linse',[[optic(radius*r,a,h+(1.-r)*.002) for a in points(0,2*pi,19)[:-1]] for r in [.033,.43,1.]],material_,True,True,flip=sg<0)
            pipe([optic(.742,t,.013) for t in points(1.92,4.18,13)],.0037,LED,6)
            pipe([optic(.767,t,.0134) for t in points(4.21,6.17,8)],.0025,W,5)
        if INDEX==0:
            pipe([lamp(t,.174+.346*ease(.731,.943,t),.015) for t in points(.044,.951,37)],.0081,LED,8)
            pipe([lamp(t,.781,.0132) for t in points(.764,.938,11)],.0057,AM,7)
        elif INDEX==1:
            for a,b in [(.066,.453),(.495,.935)]:
                pipe([lamp(t,.198+.133*ease(b-.069,b,t),.0155) for t in points(a,b,24)],.0064,LED,8)
            pipe([lamp(.958,t,.012) for t in points(.26,.873,7)],.0039,AM)
        else:
            pipe([lamp(t,.815,.0137) for t in points(.069,.945,27)]+[lamp(.944,t,.0137) for t in points(.746,.137,8)],.0069,LED)
            pipe([lamp(t,.177,.012) for t in points(.742,.941,8)],.0046,AM)
        pod(.004,.997,.012,.975,H,.0241,28)
        part("LichtH"+suffix,(4+side,7,9,12+side,30+side))
        def red(u,v,d=0):
            q=pick(.225,.318,.341)+pick(.717,.603,.611)*u
            h=.748+pick(.02,.005,.033)*u+pick(.184,.213,.228)*(v-.5)*(.72+.28*sin(pi*u))
            return face(-1,sg*q,h,.009+d)
        grid('Glas',[[red(t,v,.002) for t in seq(27)] for v in seq(5)],MR,flip=sg<0)
        grid('Schatten',[[red(t,v,.004) for t in points(.028,.972,25)] for v in points(.154,.912,7)],GL,flip=sg<0)
        if INDEX==0:
            for i,(a,b) in enumerate([(.027,.583),(.604,.803),(.823,.97)]):
                pipe([red(u,.786-.102*u,.015) for u in points(a,b,13)],.009,RED,8)
            for j in range(10):
                u=.33+.063*j
                pipe([red(u+.047*t,.251+.307*t,.011) for t in seq(5)],.0053,BRAKE,6)
            pipe([red(t,.243,.012) for t in points(.052,.274,11)],.0041,W,7)
        elif INDEX==1:
            for center,rad in [(.245,.128),(.674,.152)]:
                for r,mat,width in [(1.,RED,.0093),(.72,BRAKE,.0062)]:
                    pipe([red(center+r*rad*cos(a),.538+r*.393*sin(a),.016) for a in points(.0,2*pi,29)[:-1]],width,mat,7,True)
                pipe([red(u,.511,.014) for u in points(center-.042,center+.042,5)],.0047,W,6)
        else:
            for j in range(2):
                start=.192+j*.108
                pts=[red(u,.731-j*.368,.016) for u in points(start,.949,16)]
                pts.append(red(.948,.524,.014))
                pipe(pts,.0114,RED if not j else BRAKE,8)
            pipe([red(u,.432,.012) for u in points(.05,.218,9)],.006,W)
        grid('Deckglas',[[red(t,v,.027) for t in seq(25)] for v in seq(4)],H,flip=sg<0)
        # Flank reflectors on the returns.
        for s in (-1,1):
            part('Flanke'+('V' if s>0 else 'H')+suffix)
            def side_lamp(t):
                y=s*lerp(A+ARCH+.123,L-.042,t)
                return skin(y,dims(y)[3]-.062+t*.017,sg,.0036)
            pipe([side_lamp(t) for t in seq(14)],.0065,AM if s>0 else MR,7)
