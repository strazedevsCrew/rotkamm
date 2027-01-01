"""Curved windows, roof skin, inner cockpit, mirrors and the driver's equipment."""
from coachwork import *

def roof(q,t):
    y=lerp(TF-.114*q*q,TB+.099*q*q,t)
    w=lerp(RF,RB,t)+.022*math.sin(pi*t)
    z=HF-.039*abs(q)**2.83-.024*q*q-.043*(2*t-1)**2+.006*math.sin(pi*t)
    return (w*q,y,z)
def window(s,q,t):
    x,y=foot(s,q)
    z=topxy(x,y)[2]
    bx,by,bz=roof(q,0. if s>0 else 1.)
    bend=math.sin(t*pi)
    bulge=pick(.036,.039,.037) if s>0 else pick(.016,.017,.024)
    return (lerp(x,bx,t)+.015*q*bend,lerp(y,by,t)+s*bulge*bend,
            lerp(z,bz,t)+bend*(.025 if s>0 else .015)+t*t*(1-t)*.042)
def sideglass(sg,u,t,dx=0):
    f=window(1,sg,t)
    b=window(-1,sg,t)
    ax=[lerp(a,bb,u) for a,bb in zip(f,b)]
    a0=window(1,sg,0)
    b0=window(-1,sg,0)
    y=lerp(a0[1],b0[1],u)
    goal=panel_top(y,sg*outer(y))
    top=roof(sg,u)
    vv=[(k-lerp(l,r,u)) for k,l,r in zip(top,roof(sg,0),roof(sg,1))]
    for j in range(3):
        ax[j]+=(goal[j]-lerp(a0[j],b0[j],u))*(1.-t)+t*vv[j]
    ax[0]+=sg*(dx+.012*math.sin(u*pi)*math.sin(t*pi))
    return tuple(ax)
def windows():
    part('Dach')
    grid('Dach',[[roof(q,t) for q in points(-1,1,29)] for t in seq(17)],P if INDEX!=1 else C,flip=True)
    for s in (1,-1):
        keys=(14,15) if s>0 else (21,)
        part('Scheibe' if s>0 else 'Heckglas',keys)
        grid('Verbundglas',[[window(s,x,t) for x in points(-1,1,33)] for t in seq(24)],G,flip=s>0)
        part('Rahmen')
        for t0,t1 in [(0,.072),(.918 if s<0 or INDEX else .895,1)]:
            grid('Siebdruck',[[vadd(window(s,q,t),y=.0014*s,z=.0015) for q in points(-1.,1.,41)] for t in points(t0,t1,4)],GL,flip=s>0)
        for t in [0,1]:
            pipe([window(s,q,t) for q in points(-1,1,39)],.0105,B,8)
        for sg,suffix in SIDES:
            grid('Rand',[[vadd(window(s,sg*u,t),y=.0011*s,z=.0013) for u in [.945,.979,1]] for t in seq(21)],GL,flip=sg*s>0)
            pipe([window(s,sg,t) for t in seq(25)],.022 if s>0 else .025,P,10)
            pipe([window(s,sg*.944,t) for t in seq(23)],.0045,B,6)
    for sg,suffix in SIDES:
        side=both(sg)
        part('Fenster'+suffix,(16+side,))
        grid('Seitenscheibe',[[sideglass(sg,u,t) for u in seq(26)] for t in seq(14)],G,flip=sg>0)
        part('Rahmen')
        # A pillars follow the curved windscreen. The C pillar is broad and tapered.
        for a,b,mt in [(lambda t:0.,lambda t:.032,P),(lambda t:.032,lambda t:.043,B),
                       (lambda t:.674-.034*t,lambda t:.699-.034*t,GL),
                       (lambda t:pick(.806,.797,.872)-pick(.146,.093,.028)*t,lambda t:1.,P)]:
            grid('Säule',[[sideglass(sg,lerp(a(t),b(t),u),t,.0065) for u in seq(9)] for t in seq(21)],mt,flip=sg>0)
        for k,r,mt in [(0.,.012,B),(1.,.017,P)]:
            pipe([sideglass(sg,u,k,.002) for u in seq(34)],r,mt,9)
            pipe([sideglass(sg,u,.025 if k==0 else .947,.003) for u in seq(34)],.0059,W if INDEX==1 else B,7)
        for u in [.04,.672]:
            pipe([sideglass(sg,u-.027*t if u>.6 else u,t,.003) for t in seq(18)],.009,GL)
        pipe([sideglass(sg,pick(.806,.797,.872)-pick(.146,.093,.028)*t,t,.004) for t in seq(19)],.0097,B)
        if INDEX==0:
            # Flying buttress blending into the rear shoulder.
            rows=[]
            for t in seq(21):
                inner=Vector(sideglass(sg,.919+.078*t,t,.008))
                outer_p=Vector(topxy(sg*(.834-.07*t),lerp(-1.837,-1.499,t),.003))
                rows.append([inner.lerp(outer_p,u)+Vector((sg*.035,0,.027))*sin(pi*u) for u in seq(8)])
            grid('Finne',rows,P,flip=sg<0)
        elif INDEX==2:
            pipe([vadd(roof(sg*.887,t),z=.002) for t in seq(27)],.01,B)
    # Wiper arms and rubber blades follow the compound curvature.
    part('Wischer')
    for center,root in [(-.447,-.057),(.428,.852)]:
        path=[vadd(window(1,center+t*.348,.078+.046*(1.-t*t)+.028*t),y=.007,z=.014) for t in points(-1,1,17)]
        pipe(path,.0068,B,7)
        strut(vadd(window(1,root,.044),0,.005,.014),path[8],.011,.008,GL,7)
    if INDEX==2:
        path=[vadd(window(-1,t,.132+.048*t),y=-.02) for t in points(-.533,.23,15)]
        pipe(path,.008,B)
        beam(vadd(window(-1,.091,.11),y=-.026),path[4],.011,B)
    # A shark fin aerial and window demister traces.
    part('Dach')
    solid('Antenne',[(0,TB+.18,HF-.024),(0,TB+.026,HF-.022),(0,TB+.022,HF+.054),(0,TB+.041,HF+.052)],(.017,0,0),GL,.006)
    part('Rahmen')
    for t in points(.175,.854,8):
        pipe([vadd(window(-1,q,t),z=-.002) for q in points(-.916,.916,14)],.00075,E,4)

def mirrors():
    for sg,suffix in SIDES:
        j=both(sg)
        part('Spiegel'+suffix,(18+j,2+j))
        x=pick(1.015,1.039,1.011)
        y=YF-BOW-pick(.157,.129,.15)
        z=pick(.896,.928,.988)
        start=sideglass(sg,.082,.054,.003)
        bulb(start,(.046,.102,.032),B,7,14)
        strut(start,(sg*(x-.059),y-.014,z-.033),.022,.028,E,9)
        strut(vadd(start,y=.064),(sg*(x-.032),y+.031,z-.025),.014,.016,GL,9)
        shell=[]
        for t in points(-.31,pi/2,13):
            shell.append([(sg*(x+.116*cos(a)*cos(t)),y+.084*sin(t)+.018*cos(a),z+.056*sin(a)*cos(t)+.01*cos(a)) for a in points(0,2*pi,29)[:-1]])
        grid('Spiegelschale',shell,P if INDEX!=1 else C,True,True,flip=sg>0)
        pipe(shell[0],.0066,GL,7,True)
        disk=[(sg*x,y-.031,z)]
        disk.extend([vadd(p,y=-.001) for p in shell[0]])
        geo('Glas',disk,[(0,j+1,(j+1)%28+1) for j in range(28)],WR,flip=sg<0)
        pipe([vadd(p,y=.003,z=-.011) for p in shell[8][0:1]+[shell[k][0] for k in range(7,0,-1)]],.0042,H)
        pipe([(sg*(x+.109*cos(t)),y+.089*sin(t)+.025*cos(t),z-.009) for t in points(.0,1.45,17)],.0035,W)

def inside():
    part('Innenraum')
    sy=pick(-.266,-.468,-.206)
    seat_z=BASEZ-.366
    for sg,suffix in SIDES:
        x=.325*sg
        box((x,sy,seat_z),(.424,.457,.138),FELT,.066)
        box((x,sy-.188,BASEZ-.044),(.426,.125,.642),C,.058,rot=(.244,0,0))
        box((x,sy-.123,BASEZ-.021),(.349,.103,.524),SEAT,.048,rot=(.232,0,0))
        for d in (-1,1):
            box((x+d*.137,sy-.142,BASEZ+.073),(.103,.201,.322),FELT,.043,(.194,0,.112*d))
            box((x+d*.077,sy-.174,BASEZ+.142),(.055,.016,.258),CAL,.007,(.22,0,-d*.044))
            beam((x+d*.062,sy-.254,BASEZ+.198),(x+d*.062,sy-.253,BASEZ+.334),.011,W)
            box((x+d*.101,sy-.077,BASEZ+.074),(.066,.03,.044),K,.013)
        box((x,sy-.262,HF-.184),(.261,.136,.227),FELT,.053)
        caption('R K',(x,sy-.192,HF-.151),.045,U,((-1,0,0),(0,0,1),(0,1,0)),1.,2)
        beam((sg*.644,sy-.477,.296),(sg*.568,sy-.51,HF-.112),.028,B,12)
        beam((sg*.57,sy-.483,HF-.124),(-sg*.614,sy-.625,.369),.021,E,10)
        beam((sg*.725,YF-.29,.645),(sg*.569,TF-.133,HF-.139),.021,B,10)
        box((sg*.604,sy+.067,BASEZ-.069),(.069,.831,.061),B,.017)
    beam((-.577,sy-.51,HF-.104),(.577,sy-.51,HF-.104),.022,B,11)
    box((0.,sy+.21,.496),(.173,.732,.144),C,.036)
    box((0.,YF-.384,BASEZ-.101),(1.389,.41,.186),FELT,.052)
    bulb((-.339,sy+.56,BASEZ-.041),(.281,.179,.119),B,10,26)
    pipe([(-.354+.162*cos(a),sy+.416-.057*sin(a),BASEZ-.108+.151*sin(a)) for a in points(0.,2*pi,37)[:-1]],.0177,B,9,True)
    box((0.,TF+.154,HF-.174),(.251,.038,.066),B,.017)
    beam((0.,TF+.109,HF-.066),(0.,TF+.147,HF-.164),.01,E)
    # Closed racing helmet and harness, only shown from the exterior.
    part('Fahrer')
    hz=HF-.233
    bulb((-.35,sy-.017,BASEZ-.02),(.198,.132,.276),B,9,17)
    for d in [-1,1]:
        a=(-.35+d*.142,sy+.028,hz-.177); b=(-.35+d*.235,sy+.164,hz-.361); c=(-.35+d*.154,sy+.402,hz-.2)
        strut(a,b,.068,.052,B,13);strut(b,c,.053,.041,FELT,14)
        bulb(c,(.047,.063,.052),CAL,8,12)
        rod((-.35+d*.094,sy+.102,hz-.395),(-.35+d*.108,sy+.055,hz-.128),(.05,.022),CAL,.007)
    bulb((-.35,sy-.026,hz),(.126,.149,.153),U,18,24)
    bulb((-.35,sy+.055,hz+.001),(.122,.091,.068),GL,14,24)
    bulb((-.35,sy+.088,hz-.073),(.107,.067,.053),B,11,18)
    pipe([(-.35+.123*cos(a),sy-.026+.144*sin(a),hz+.033) for a in points(0,2*pi,29)[:-1]],.0054,CAL,6,True)
