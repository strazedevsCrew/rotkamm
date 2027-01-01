"""18 inch wheels with five pairs of spokes, 225/55 tyres, brakes."""
from meshlib import *
import numpy as np
S=.17;TRACK=dict(V=.796,H=.812);NARROW=.94;R=.352
AX=dict(VL=(-1,1.4805),VR=(1,1.4805),HL=(-1,-1.4805),HR=(1,-1.4805))
ORIGIN={k+n:(sx*TRACK[n[0]],y+S,R) for n,(sx,y) in AX.items() for k in ('Rad','Sattel')}
def build(only=None,far=False):
    import anbau
    for n,(sx,ya) in AX.items():
        c=Vector(ORIGIN['Rad'+n])
        def loc(d,r,a):return c+Vector((sx*d,r*cos(a),r*sin(a)))
        def turn(prof,m,seg=60,smooth=True):
            g=grid('Drehteil',[[loc(d,r,a) for a in [2*pi*i/seg for i in range(seg)]] for d,r in prof],m,smooth,True,flip=sx<0);return g
        group('Rad'+n)
        k=R/.352
        tread=[(-.1015,.3455),(-.096,.3492),(-.083,.3512),(-.060,.352),(-.0575,.3455),(-.0495,.3455),(-.047,.352),(-.016,.352),(-.0135,.345),(-.0045,.345),(-.002,.352),(.002+.012,.352),(.0165,.345),(.0255,.345),(.028,.352),(.058,.352),(.0605,.3455),(.0675,.3455),(.070,.3517),(.083,.351),(.096,.3492),(.1015,.3455)]
        tyre=lambda q:[(d*NARROW,r) for d,r in q]
        turn(tyre([(-.095,.236),(-.104,.240),(-.110,.256),(-.1135,.285),(-.1125,.312),(-.108,.333),(-.1015,.3455)]),'E Flanke',64);turn(tyre(tread),'E Gummi',64)
        turn(tyre([(.1015,.3455),(.1075,.3335),(.1122,.318),(.1128,.3165),(.1140,.315),(.1142,.300),(.1137,.298),(.1135,.283),(.1128,.266),(.1118,.264),(.1105,.256),(.106,.243),(.097,.2365)]),'E Flanke',64)
        for w,a0 in (('225/55 R18',pi/2),('ROTKAMM',-pi/2)):
            for j,ch in enumerate(w):
                if ch==' ':continue
                a=a0-sx*(-1)*(j-(len(w)-1)/2)*.075*(1 if sx<0 else 1)*-1 if False else a0+(j-(len(w)-1)/2)*.072*(-1 if sx>0 else 1)*1
                e=Vector((0,cos(a),sin(a)));t=Vector((sx,0,0)).cross(e)*-1;caption(ch,loc(.1142*NARROW,.2905,a),.019,'E Gummi',(t,e,Vector((sx,0,0))),1.05,2)
        # barrel, bright lip, dark well behind the spokes
        turn([(-.098,.2355),(-.096,.226),(-.06,.216),(.02,.206),(.082,.219),(.094,.2275)],'E Felge dunkel',60)
        turn([(.094,.2275),(.1015,.2305),(.1050,.2345),(.1052,.2385),(.101,.2402),(.096,.2385)],'E Felge',72)
        # Ten spokes, two and two. Each pair closes around an opening like the petals of a flower:
        # slim in the middle, broad where it meets hub and rim.
        face=[(.040,.0150,.0775),(.058,.0125,.0785),(.078,.0112,.0795),(.100,.0115,.0815),(.122,.0130,.084),(.144,.0155,.0868),(.165,.0190,.0895),(.184,.0228,.092),(.202,.0262,.0943),(.218,.0288,.0962),(.2315,.0305,.0985)]
        x=Vector((sx,0,0))
        def offset(r):return .250+.062*(1-min(1,max(0,(r-.05)/.15)))
        for p in range(5):
            for q in (-1,1):
                mid=pi/2+2*pi*p/5;rows=[]
                for r,w,d in face:
                    a=mid+q*offset(r);e=Vector((0,cos(a),sin(a)));t=Vector((0,-sin(a),cos(a)));m=c+e*r;L,Rr=m-t*w,m+t*w
                    rows.append((L+x*(d-.005),L+x*(d-.0012)+t*.0012,L+x*d+t*.0034,m+x*(d+.0012),Rr+x*d-t*.0034,Rr+x*(d-.0012)-t*.0012,Rr+x*(d-.005),Rr-t*w*.30+x*(d-.040),L+t*w*.30+x*(d-.040)))
                grid('Speiche',[[v[i] for i in range(7)] for v in rows],'E Felge',True,False,flip=sx>0)
                for i,k_ in ((6,7),(8,0),(7,8)):grid('Flanke',[[v[i],v[k_]] for v in rows],'E Felge dunkel',True,False,flip=sx>0)
            # dark inserts between the spokes, at the rim
            for mid,half,inner in ((pi/2+2*pi*p/5+pi/5,pi/5-.250,.166),(pi/2+2*pi*p/5,.250,.196)):
                an=[mid+half*(2*i/10-1) for i in range(11)];rr=[inner+.004,inner,inner+.0035,.205 if inner<.19 else .212,.2265];dd=[.050,.0795,.0835,.0865,.0885]
                grid('Einsatz',[[loc(d,r+(.010*((a-mid)/half)**2 if k_<3 else 0),a) for a in an] for k_,(r,d) in enumerate(zip(rr,dd))],'E Felge dunkel',True,False,flip=sx>0)
        turn([(.02,.071),(.055,.071),(.0715,.067),(.0772,.060),(.0785,.050),(.0785,.039),(.0765,.0365),(.0735,.0345)],'E Felge',48)
        for j in range(5):
            a=pi/2+2*pi*j/5+pi/5;beam(loc(.060,.054,a),loc(.0752,.054,a),.0105,'E Dunkel',12);beam(loc(.060,.054,a),loc(.0785,.054,a),.0078,'E Chrom',6)
        turn([(.0725,.0335),(.0775,.0335),(.0785,.0315),(.0785,.0295)],'E Chrom',36);x=Vector((sx,0,0));anbau.disc(c+x*.0778,x,.0305,'E Schwarzglanz',32);anbau.star(c+x*.078,x,.0295,'E Chrom',.12,.16)
        # brake disc turns with the wheel
        turn([(-.005,.085),(-.005,.172),(.006,.172),(.006,.085)],'Bremsscheibe',60,False);turn([(.006,.088),(.034,.084),(.040,.070),(.040,.02)],'E Felge dunkel',40)
        for j in range(48):
            a=2*pi*j/48;r=.100+.056*((j*5)%8)/7;beam(loc(.0055,r,a),loc(.0066,r,a),.0032,'E Dunkel',6)
        # cuts of the tread run out over the shoulder
        group('Rad'+n)
        for side in (-1,1):
            for j in range(64):
                a=2*pi*j/64+(.02 if side<0 else 0);da=.0042;P=[(.058,.3523),(.083,.3515),(.096,.3496),(.1022,.3452),(.1062,.3375)]
                grid('Rille',[[loc(side*d*NARROW,r+.0002,a-da),loc(side*d*NARROW,r+.0002,a+da)] for d,r in P],'E Dunkel',False,False,flip=(sx<0)!=(side<0))
        group('Sattel'+n);b=-1 if ya>0 else 1;pts=[]
        for d,r0,r1 in ((-.034,.100,.190),(.036,.100,.190)):
            pass
        ang=[pi/2+b*(pi/2-.42+.84*i/8) for i in range(9)];out=[]
        for a in ang:out.append([loc(d,r,a) for d,r in ((-.036,.112),(-.036,.182),(-.026,.193),(.026,.193),(.038,.182),(.038,.112),(.012,.112),(.012,.178),(-.012,.178),(-.012,.112))])
        grid('Sattel',out,'E Sattel',False,True,flip=sx>0);geo('Ende',out[0],[tuple(range(10))],'E Sattel',False,sx<0);geo('Ende',out[-1],[tuple(range(10))],'E Sattel',False,sx>0)
