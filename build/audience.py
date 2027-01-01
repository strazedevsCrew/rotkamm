"""Detailed but batched spectators for the track's grandstands."""
from meshlib import *
from collections import defaultdict

def audience():
    # Build small curved strips in memory, then one mesh per fabric swatch.
    # No per-spectator nodes are needed in the game.
    rng=random.Random(74101)
    def rand(a,b):return rng.uniform(a,b)
    clothes=[material('Trikot '+str(i),c,0,.694) for i,c in enumerate(['091a25','435763','bd4840','365777','6a8e95','9b333d','dddace','edcb5f','77931d'])]
    skin=[material('Haut '+str(i),c,0,.78) for i,c in enumerate(['a16a49','d3966e','674536','d8a683'])]
    hair=[material('Haare '+str(i),c,0,.89) for i,c in enumerate(['29201b','673b23','987143'])]
    jeans=material('Jeans','243446',.02,.654)
    shoes=material('Schuhe','191b22',0,.729)
    buckets=defaultdict(lambda:[[],[]])
    def tube(start,end,r0,r1,mat,n=6):
        a,b=Vector(start),Vector(end)
        u,v,w=basis(b-a)
        vs,fs=buckets[mat]
        k=len(vs)
        for anchor,r in [(a,r0),(b,r1)]:
            vs.extend([anchor+r*(u*cos(2*pi*j/n)+v*sin(2*pi*j/n)) for j in range(n)])
        fs.extend([(k+j,k+(j+1)%n,k+n+(j+1)%n,k+n+j) for j in range(n)])
        fs.append(tuple(k+n+j for j in range(n)))
    def rings(seq,mat,n=6):
        vs,fs=buckets[mat]
        for j,(xx,yy,zz,wx,wy) in enumerate(seq):
            k=len(vs)
            vs.extend([(xx+wx*cos(i*2*pi/n),yy+wy*sin(i*2*pi/n),zz) for i in range(n)])
            if j:fs.extend([(k-n+i,k-n+(i+1)%n,k+(i+1)%n,k+i) for i in range(n)])
        fs.append(tuple(k+i for i in range(n)))
    for row in range(10):
        for col in range(19):
            if rng.random()>.831 or col in (3,15):continue
            y=-4.5+.5*col+rand(-.024,.024)
            x=-.77*row-.438+rand(-.058,.033)
            z=.691+.451*row
            h=rand(.862,1.083)
            top=rng.choice([*clothes,*clothes[:5],*clothes[:3]])
            skin_ =rng.choice(skin)
            cap=rng.random()<.329
            head=rng.choice(hair if not cap else clothes)
            lean=rand(-.044,.14)
            stand=rng.random()<.273
            hip=z+(.803 if stand else .228)*h
            neck=hip+.534*h
            def body(a,dx=0.,dy=0.):return (x+a*lean+dx,y+dy,hip+.532*a*h)
            # Pelvis, waist, chest, shoulder and collar rings.
            rings([(*body(.0),.121,.141),(*body(.456),.127,.151),(*body(.821),.109,.195),(*body(.969),.082,.139),(*body(1.),.066,.07)],top,7)
            cx=x+lean+.028
            rings([(cx,y,neck-.045,.057,.058),(cx+.021,y,neck+.046,.067,.067),(cx+.022,y,neck+.124,.099,.085),(cx,y,neck+.197,.095,.089)],skin_,7)
            rings([(cx-.003,y,neck+.146,.105,.094),(cx-.006,y,neck+.212,.095,.091),(cx-.02,y,neck+.241,.052,.054)],head,8)
            if cap:
                rings([(cx+.065,y,neck+.157,.105,.091),(cx+.062,y,neck+.167,.102,.093)],head,6)
            elif rng.random()<.155:tube((cx-.071,y,neck+.11),(cx-.062,y,neck-.077),.084,.109,head,7)
            kind=rng.random()
            for sg in (-1,1):
                knee=(x+(.068 if stand else .377),y+sg*.105,hip-(.375 if stand else .041)*h)
                foot=(knee[0]-.009,y+sg*.12,z+(.057 if stand else -.276)*h)
                tube(body(.066,0.,sg*.093),knee,.103,.071,jeans,5)
                tube(knee,foot,.074,.042,jeans,5)
                tube(foot,(foot[0]+.149,foot[1],foot[2]-.033),.057,.05,shoes,5)
                shoulder=body(.798,0.,sg*.164)
                if kind<.156:
                    elbow=body(1.15,.058,sg*.226)
                    hand=body(1.56,rand(.051,.118),sg*.236)
                elif kind<.34:
                    elbow=body(.504,.171,sg*.176)
                    hand=body(.921,.343,sg*.03)
                elif kind<.48:
                    elbow=body(.796,.241,sg*.195)
                    hand=body(1.17,.179,sg*.074)
                else:
                    elbow=body(.336,.046,sg*.195)
                    hand=body(.157,.233,sg*.101)
                tube(shoulder,elbow,.073,.052,top,5)
                tube(elbow,hand,.055,.034,top if kind<.431 else skin_,5)
                tube(hand,Vector(hand)+(Vector(hand)-Vector(elbow)).normalized()*.087,.041,.035,skin_,5)
    for m,(vs,fs) in buckets.items():geo('Zuschauer',vs,fs,m,True)

