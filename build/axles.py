"""Separate steering knuckles, forged rims, brake discs and grooved tyres."""
from coachwork import *

def wheels():
    for sg,suffix in SIDES:
        for i,axle in enumerate((A,-A)):
            end='V' if not i else 'H'
            name=end+suffix
            x=sg*TRACK
            y=axle
            z=R
            scale=R/.353
            half=pick(.131 if i==0 else .146,.132 if i==0 else .146,.126 if i==0 else .131)
            idx=i*2+both(sg)
            def local(a,b,c):
                return (x+sg*a*half/.14,y+scale*b,z+scale*c)
            def cyl(a,b,r,mt,n=16,dy=0,dz=0):
                return beam(local(a,dy,dz),local(b,dy,dz),r*scale,mt,n)
            def ring(profile,mt,n=56):
                grid('Drehteil',[[local(d,r*cos(a),r*sin(a)) for a in points(0,2*pi,n+1)[:-1]] for d,r in profile],mt,True,True,flip=sg<0)
            part('Sattel'+name,(),(x,y,z))
            cal=(-1 if i==0 else 1)
            box(local(.059,cal*.172,.023),(.056,.076*scale,.18*scale),CAL,.021,(cal*.145,0.,0.))
            box(local(.084,cal*.175,.024),(.036,.054*scale,.141*scale),CAL,.012,(cal*.145,0.,0.))
            for dz in [-.042,.024,.069]:
                cyl(.082,.104,.013,E,11,cal*.176,dz)
            part('Rad'+name,(22+idx,),(x,y,z))
            # The tyre's outline includes bead seats, sidewall ribs, shoulders and four grooves.
            ring([(-.114,.242),(-.132,.252),(-.139,.28),(-.141,.311),(-.134,.334),(-.116,.349),(-.103,.352),
                  (-.075,.353),(-.072,.346),(-.065,.346),(-.061,.353),(-.029,.353),(-.026,.344),(-.018,.344),(-.015,.353),
                  (.015,.353),(.018,.344),(.026,.344),(.029,.353),(.061,.353),(.065,.346),(.072,.346),(.075,.353),
                  (.102,.352),(.117,.349),(.133,.335),(.14,.31),(.141,.291),(.138,.269),(.134,.26),(.12,.244)],T,64)
            ring([(.14,.29),(.1417,.291),(.1414,.293)],T2)
            ring([(.135,.33),(.1378,.328),(.136,.326)],T2)
            for a in points(0,2*pi,41)[:-1]:
                path=[local(d,r*cos(a+t),r*sin(a+t)) for d,r,t in [(.127,.342,-.018),(.113,.351,.012),(.079,.353,.054)]]
                pipe(path,.0016,T2,4)
            ring([(-.115,.245),(-.07,.248),(.065,.251),(.131,.262),(.141,.256),(.143,.244),(.136,.234),(.116,.233),(.05,.218),(-.115,.228)],E,56)
            ring([(.134,.256),(.145,.254),(.145,.245),(.139,.242)],D)
            ring([(.144,.246),(.146,.246),(.146,.249)],W)
            cyl(.026,.045,.211,M,56)
            ring([(.045,.198),(.046,.201),(.045,.203)],W,48)
            cyl(.047,.069,.10,E,31)
            cyl(.07,.094,.084,D,24)
            for a in points(0,2*pi,21)[:-1]:
                for j in range(3):
                    t=a+j*.063
                    rad=.148+j*.022
                    cyl(.045,.0465,.0044,K,6,rad*cos(t),rad*sin(t))
            n=pick(5,10,6)
            for j in range(n):
                base=j*2*pi/n
                def spoke(items,depth,m,bev=.002):
                    poly=[local(d,r*cos(base+a),r*sin(base+a)) for d,r,a in items]
                    solid('Schmiedesteg',poly,(-sg*depth,0,0),m,bev,1)
                if INDEX==0:
                    # Split Y spokes, concave polished outer edges.
                    spoke([(.104,.045,-.321),(.127,.151,-.047),(.127,.151,.083),(.105,.051,.341)],.029,D)
                    for sign in (-1,1):
                        spoke([(.112,.085,sign*.028),(.137,.243,sign*.294),(.143,.248,sign*.383),(.125,.138,sign*.147),(.109,.079,sign*.168)],.021,D)
                        spoke([(.124,.126,sign*.138),(.144,.241,sign*.305),(.145,.241,sign*.337),(.127,.135,sign*.153)],.006,W,.0008)
                elif INDEX==1:
                    spoke([(.098,.052,-.227),(.107,.138,-.036),(.142,.244,.146),(.142,.249,.267),(.121,.126,.184),(.103,.061,.189)],.027,D,.003)
                    spoke([(.105,.069,-.161),(.127,.154,.043),(.144,.246,.149),(.144,.246,.192),(.122,.144,.069)],.005,W,.001)
                else:
                    spoke([(.114,.042,-.429),(.128,.165,-.106),(.139,.243,-.141),(.144,.248,.096),(.124,.143,.143),(.113,.046,.414)],.03,D,.005)
                    spoke([(.126,.123,-.028),(.145,.233,-.06),(.145,.234,.008),(.132,.131,.035)],.004,E,.001)
            cyl(.078,.115,.065,E,29)
            cyl(.115,.12,.038,W,24)
            cyl(.12,.126,.03,GL,21)
            for j in range(5):
                t=2*pi*j/5
                cyl(.095,.12,.0093,W,8,.047*cos(t),.047*sin(t))
                cyl(.12,.122,.0054,E,6,.047*cos(t),.047*sin(t))
            if INDEX==0:
                cyl(.126,.132,.022,GOLD,8)
                cyl(.132,.134,.012,B,8)
            else:
                caption('R',local(.128,0.,0.),.037,W,((0,sg,0),(0,0,1),(sg,0,0)),.98)
            # Moulded letters, not a floating label.
            for a,word in [(0,'NORD'),(pi,'GT  R')]:
                for j,ch in enumerate(word):
                    if ch==' ':continue
                    an=a+(j-(len(word)-1)*.5)*.084*sg
                    ax=((0,sg*cos(an),-sg*sin(an)),(0,sin(an),cos(an)),(sg,0,0))
                    caption(ch,local(.1417,.309*sin(an),.309*cos(an)),.026,T2,ax,.92,2)

