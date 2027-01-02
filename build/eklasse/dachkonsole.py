"""Overhead control panel, sun visors and roof lining details of the saloon, laid out after a
photograph of the real roof. Coordinates on the panel: u across (-1..1), v from the rear edge (0)
to the windscreen (1)."""
from meshlib import *
import numpy as np,flaeche as fl
def roof(x,y):
    """Height of the sheet metal above a point."""
    z=np.linspace(1.15,1.50,351);f=fl.body(np.stack([np.full(351,float(x)),np.full(351,float(y)),z],1));i=np.flatnonzero(f<0);return float(z[i[-1]]) if len(i) else 1.38
Y0,Y1=-.090,.108;HALF=.118
def build(caption,rbox):
    group('Cockpit');za,zb=roof(0,Y0)-.030,roof(0,Y1)-.019;o=Vector((0,Y0,za));t=Vector((0,Y1-Y0,zb-za));L=t.length;t.normalize();r=Vector((1,0,0));n=r.cross(t).normalized();n=n if n.z<0 else -n
    wide=lambda v:HALF*(1-.27*max(0.,(v-.34)/.66)**1.35)
    P=lambda u,v,h=0.:o+r*(u*wide(v))+t*(v*L)+n*h
    def outline(k=1.,g=0.,m=9):
        """Shield shape: broad round corners at the rear, sides closing in towards the glass."""
        c=[];R=.20
        for i in range(m):a=pi/2*i/(m-1);c.append((1-.20*(1-sin(a)) if 0 else 1-.20+.20*sin(pi/2-a),.0+R-R*sin(a)))
        side=[(1.,v) for v in np.linspace(.94,R,9)];half=[(.86,1.),(.95,.985)]+side+c[1:];full=half+[(-u,v) for u,v in half[::-1]]
        return [(u*k+(g if u>0 else -g),.5+(v-.5)*(1+(k-1)*1.)) for u,v in full]
    def slab(pts,h0,h1,mat,b=.0008):
        a=[P(u,v,h0) for u,v in pts];e=[P(u,v,h1) for u,v in pts];k=len(a);q=geo('Dachkonsole',a+e,[tuple(range(k-1,-1,-1)),tuple(range(k,2*k))]+[(j,(j+1)%k,(j+1)%k+k,j+k) for j in range(k)],mat,align=True);return bevel(q,b,2)
    def key(u0,u1,v0,v1,h0,h1,mat,c=.03,b=.0006):
        p=[];cu=c*L/HALF
        for a0,x,y in ((-pi/2,u1-cu,v0+c),(0,u1-cu,v1-c),(pi/2,u0+cu,v1-c),(pi,u0+cu,v0+c)):p+=[(x+cu*cos(a0+pi/2*i/4),y+c*sin(a0+pi/2*i/4)) for i in range(5)]
        return slab(p,h0,h1,mat,b)
    # raised cloth around the panel, falling away to the lining
    rows=[]
    for k,h in ((1.44,-.030),(1.36,-.014),(1.26,-.004),(1.16,.0015),(1.07,.0020),(1.02,-.0010)):rows.append([P(u,v,h) for u,v in outline(k)]);rows[-1].append(rows[-1][0])
    a,b,c=[np.array(q) for q in (rows[2][4],rows[2][5],rows[3][4])];grid('Himmelwulst',rows,'E Himmel',True,False,flip=float(np.dot(np.cross(b-a,c-a),np.array(n)))>0)
    slab(outline(1.),-.012,.0040,'E Piano',.0012);slab([(u*.985,min(v,.43)) for u,v in outline(1.) if v<.60],.0035,.0052,'E Konsole',.0006)
    rim=[P(u,v,.0042) for u,v in outline(1.005)];pipe(rim[1:-1],.0013,'E Chrom',8)
    # strip with four functions, emergency call below it
    key(-.78,.78,.135,.290,.0045,.0060,'E Piano');key(-.30,.30,.345,.480,.0045,.0066,'E Piano')
    ax=(tuple(-r),tuple(-t),tuple(n));ax=ax if Vector(ax[0]).cross(Vector(ax[1])).dot(n)>0 else (tuple(r),tuple(-t),tuple(n))
    R_,U_=Vector(ax[0]),Vector(ax[1])
    def sign(u,v,strokes,k=1.35,h=.0062,w=.00030):
        c=P(u,v,h)
        for q in strokes:pipe([c+R_*(a*k*.001)+U_*(b*k*.001) for a,b in q],w,'E Symbol',4)
    arc=lambda x,y,q,a0,a1,m=10:[(x+q*cos(radians(a0+(a1-a0)*i/m)),y+q*sin(radians(a0+(a1-a0)*i/m))) for i in range(m+1)]
    s=-1 if R_.x<0 else 1
    phone=[(-1.9,2.1),(-2.5,1.2),(-1.6,-1.2),(.6,-2.4),(1.5,-1.9),(.7,-1.0),(-.1,-1.2),(-1.0,.0),(-.9,1.1),(-1.9,2.1)]
    sign(-.64,.21,[[(-3.6,1.7),(3.6,1.7)],arc(0,1.7,1.7,180,360),[(0,-.8),(0,-2.2)],[(1.9,.0),(3.2,-1.3)],[(-1.9,.0),(-3.2,-1.3)]])
    sign(-.34,.21,[[(-3.8,-1.2),(-3.6,.2),(-1.6,.7),(.2,2.2),(3.2,2.2)],[(3.4,-1.2),(1.2,-1.2)],arc(-.2,-1.3,1.2,0,360),[(-3.8,-1.2),(-1.5,-1.2)],[(1.4,.7),(2.0,.1)],[(2.7,.7),(3.3,.1)]])
    sign(-.015,.21,[[(a-2.2,b) for a,b in phone],arc(1.8,0,2.4,150,-20),arc(1.8,0,2.4,-40,-200)]);caption('me',P(-.015,.21,.0062)+R_*.0024,.0052,'E Symbol',ax,1,2)
    sign(.60,.21,[[(-3.2,1.4),(1.2,1.4),(1.2,-1.8),(-3.2,-1.8),(-3.2,1.4)],[(2.0,1.4),(2.0,-1.8)],[(-4.1,.7),(-4.1,-1.1)]]);caption('OFF',P(.60,.21,.0062)+R_*.0046+U_*.0034,.0034,'E Symbol',ax,1,2)
    sign(0,.41,[[(a-4.,b-.4) for a,b in phone]],1.35,.0068);caption('SOS',P(0,.41,.0068)+R_*.0016+U_*.0006,.0066,'E Symbol',ax,1,2)
    for e in (-1,1):
        key(e*.68-.05,e*.68+.05,.368,.386,.0050,.0054,'E Dunkel',.008,.0001);key(e*.595-.165,e*.595+.165,.492,.546,.0036,.0046,'E Innenkunststoff',.012,.0002);key(e*.60-.20,e*.60+.20,.690,.790,.0036,.0050,'E Lautsprecher',.030,.0004)
        # fine holes of the microphones beside the airbag light
        for i in range(9):
            for j in range(4):
                u,v=e*(.50+.048*i+.024*(j%2)),.885+.024*j
                if abs(u)<.93:q=P(u,v,.0042);beam(q,q+n*.0003,.0008,'E Naht hell',6)
    key(-.41,.41,.525,.985,.0035,.0058,'E Innenkunststoff',.05);key(-.15,.15,.53,.545,.0055,.0062,'E Konsole',.006,.0002);caption('PASSENGER',P(.02,.930,.0060),.0046,'E Symbol',ax,1,2);caption('AIR BAG',P(.02,.965,.0060),.0046,'E Symbol',ax,1,2);caption('ON  OFF',P(.34,.944,.0060),.0022,'E Symbol',ax,1,2)
    # sun visors: inner edge runs beside the panel, a clip holds them near the middle
    for e in (-1,1):
        a=[(.196,-.060),(.222,-.075),(.300,-.082),(.480,-.080),(.545,-.066),(.560,-.030),(.556,.050),(.540,.068),(.480,.083),(.300,.103),(.205,.112),(.176,.108),(.166,.088)];top=[];low=[]
        for x,y in a:z=roof(x,y)-.034-.004*(y>.05);top.append(Vector((e*x,y,z)));low.append(Vector((e*x,y,z-.013)))
        bevel(geo('Sonnenblende',top+low,[tuple(range(13)),tuple(range(25,12,-1))]+[(j,(j+1)%13,(j+1)%13+13,j+13) for j in range(13)],'E Himmel',align=True),.005,3)
        loop=[low[i]*(1-.06)+(sum(low,Vector())/13)*.06-Vector((0,0,.0004)) for i in range(13)];pipe(loop,.0006,'E Naht schwarz',4,True)
        q=Vector((e*.205,.103,roof(.205,.103)-.044));box(q,(.030,.011,.011),'E Innenkunststoff',.004);box(q+Vector((0,-.001,-.0052)),(.018,.006,.002),'E Konsole',.0008)
        # lamp for the mirror in the visor, further back a round cover
        z=roof(.47,-.155)-.0265;beam((e*.47,-.155,z+.004),(e*.47,-.155,z-.0016),.0115,'E Himmel',28);anbau_ring(Vector((e*.47,-.155,z-.0016)),.0115);beam((e*.47,-.155,z),(e*.47,-.155,z-.0022),.0030,'E Innenkunststoff',8)
def anbau_ring(c,q):
    import anbau;anbau.ring(c,(0,0,-1),q,.0008,'E Naht schwarz',28,5,(0,1,0))
