"""Cuts the body surface of the saloon into its parts (left half)."""
import sys,os,time,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import flaeche as fl,kontur as ko
from kontur import Line
T=['karosse','haube','tuer_v','tuer_h','deckel','stoss_v','stoss_h','spalt','weg','boden','chrom','saeule','glas_v','glas_h','glas_q','scheibe','scheibenrand','heckscheibe','heckrand','wasserkasten','lampe','ruecklicht','panel','rahmen','grill','einlass','lippe','gitter','luft','fang','leiste','blende_h','schuerze','rohr','stab','schlitz','reflex','schweller','tankdeckel','zierleiste']
I={n:i for i,n in enumerate(T)}
GAP=.0023;WIDE=dict(deckel=.0029,haube=.0026)
def build(h=.021,log=print):
    t0=time.time();s=fl.base(h)
    def nm():
        n=s.N[s.F].mean(1);return n/np.linalg.norm(n,axis=1,keepdims=True)
    def has(*names):return np.isin(s.tag,[I[n] for n in names])
    def area(view,*names,extra=None):
        def a(k):
            c,n=k.mid(),nm()
            r=dict(S=lambda:(c[:,0]<-.45)&(n[:,0]<-.12),E=lambda:(c[:,1]>1.2)&(n[:,1]>.06),H=lambda:(c[:,1]<-1.95)&(n[:,1]<-.04),F=lambda:(c[:,1]>1.2)&(n[:,1]>.06),G=lambda:(c[:,1]<1.1)&(c[:,1]>-.3)&(n[:,1]>.06),R=lambda:(c[:,1]<-1.95)&(n[:,1]<-.04),
                   T=lambda:n[:,2]>.15,D=lambda:(c[:,1]<-1.95)&(-n[:,0]-n[:,1]>.1)&(n[:,2]<.8),X=lambda:np.ones(len(c),bool))[view]()
            if names:r&=np.isin(k.tag,[I[q] for q in names])
            return r&extra(c,n) if extra else r
        return a
    lines=[]
    def region(name,view,pts,size=.02,hard=(),grow=0.,frm=(),extra=None,gap=False,through=(),clip=None):
        if view in ko.AXIS:pts,hard=ko.mirror(view,pts,hard)
        g=Line(view,pts,hard,grow)
        if clip:g=lambda q,g=g:np.maximum(g(q),clip(q))
        ar=area(view,*frm,extra=extra);m=s.cut(g,ar,size);s.tag[m]=I[name]
        if gap:lines.append((g,view,extra,(name,)+tuple(frm)+tuple(through),WIDE.get(name,GAP)))
        return g
    # openings that are not part of the skin
    m=s.cut(lambda q:q[:,2]-fl.BELLY(q[:,1])-.016-.012*fl.step(1.88,2.12,q[:,1]),area('X'),None);s.tag[m]=I['boden']
    wide=lambda c,n:(c[:,0]<-.55)
    for p in (ko.ARCH_F,ko.ARCH_R):region('weg','X',p,hard=(0,len(p)-1),extra=wide) if 0 else arch(s,p,I,wide)
    # glasshouse
    region('tuer_h','S',ko.DOOR_R,frm=('karosse',),hard=(0,9,11),gap=True)
    region('tuer_v','S',ko.DOOR_F,frm=('karosse',),hard=(7,9,18,30),gap=True)
    upper=lambda c,n:c[:,2]>.93
    side=('karosse','tuer_v','tuer_h')
    region('chrom','S',ko.WIN_OUT,frm=side,hard=(0,27),extra=upper,size=.008)
    # the bright strip has the same width everywhere, measured on the metal and not in the picture
    out=Line('S',*[ko.WIN_OUT,(0,27)])
    def strip_(q):
        d=out(q);e=5e-4;G=np.stack([(out(q+np.eye(3)[k]*e)-d)/e if k else 0*d for k in range(3)],1);n=fl.grad(fl.body,q);n/=np.linalg.norm(n,axis=1,keepdims=True)
        t=G-(G*n).sum(1,keepdims=True)*n;return d/np.clip(np.linalg.norm(t,axis=1),.2,1.3)+.0125
    m=s.cut(strip_,area('S','chrom',extra=upper),.007);s.tag[m]=I['saeule']
    for n,p,hd in (('glas_v',ko.GLASS_F,(0,1,9)),('glas_h',ko.GLASS_R,(0,9,10)),('glas_q',ko.GLASS_Q,(0,1,7))):region(n,'S',p,frm=('saeule',),hard=hd,extra=upper,size=.013)
    fw=lambda c,n:(c[:,1]<1.1)&(c[:,1]>-.2)&(c[:,2]>.96)&(n[:,1]>.03)
    def view_cut(name,view,pts,frm,ex,**k):
        pts,hd=ko.mirror(view,pts,k.get('hard',()));g=Line(view,pts,hd,k.get('grow',0));ar=area('X',*frm,extra=ex);m=s.cut(g,ar,.016);s.tag[m]=I[name];return g
    body=('karosse','tuer_v')
    # The windscreen with the edges of the factory drawing. It ends where the glass meets the cowl
    # and never runs on over the bonnet.
    top_=lambda q:(q[:,2]-1.3735+.0775*q[:,0]**2+.03*q[:,0]**4)/.46
    beside=lambda q:np.abs(q[:,0])-fl.PILLAR(q[:,1]);foot=lambda q:.780-.045*q[:,0]**2-q[:,1]
    m=s.cut(lambda q:fl.smax(top_(q),beside(q),.02),area('X',*body,extra=fw),.016);s.tag[m]=I['scheibenrand']
    m=s.cut(foot,area('X','scheibenrand'),.016);s.tag[m]=I['karosse']
    g=lambda q:fl.smax(fl.smax(top_(q)+.052,beside(q)+.011,.12),.024-foot(q),.07)
    m=s.cut(g,area('X','scheibenrand'),.016);s.tag[m]=I['scheibe']
    # black strip between the glass and the painted pillar, wider towards the bonnet
    m=s.cut(lambda q:np.maximum(np.maximum(beside(q)-.007-.013*fl.step(.30,.74,q[:,1]),top_(q)),.012-foot(q)),area('X',*body,extra=lambda c,n:(c[:,1]<.775)&(c[:,1]>.10)&(c[:,2]>.96)&(np.abs(c[:,0])>.5)),.010);s.tag[m]=I['zierleiste']
    m=s.cut(lambda q:fl.smax(np.abs(q[:,0])-.129+.45*(1.344-q[:,2]),1.290-q[:,2],.045),area('G','scheibe'),.012);s.tag[m]=I['scheibenrand']   # cover of cameras and sensors, just below the mirror
    bk=lambda c,n:(c[:,1]<-1.2)&(c[:,2]>1.02)&(n[:,2]>.2)
    b=view_cut('heckrand','H',ko.BACK,('karosse',),bk,hard=(0,8,11));m=s.cut(lambda q:b(q)+.024,area('X','heckrand'),.016);s.tag[m]=I['heckscheibe']
    # bonnet, cowl
    line=ko.hood(fl.body);region('haube','T',line,frm=('karosse',),hard=(0,len(line)-1),extra=lambda c,n:(c[:,1]>.7)&(c[:,2]>.7),gap=True)
    cow=lambda c,n:(c[:,1]>.6)&(c[:,1]<1.02)&(n[:,2]>.5)&(c[:,2]>.93)
    region('wasserkasten','T',[(.1,1.30),(-.735,1.30),(-.735,.90),(-.725,.85),(-.700,.80),(-.680,.74),(-.3,.77),(.1,.79)],frm=('karosse',),hard=(0,1,2,3,4,5,7),extra=lambda c,n:(c[:,1]>.5)&(c[:,1]<1.3)&(c[:,2]>.9))
    # black up to the lower corners of the windscreen
    # edges of the mesh along the folds keep them crisp
    for fold in (fl.FOLD_I,fl.FOLD_O):
        for d in (0,.007,-.007,.017,-.017):s.cut(lambda q,d=d:q[:,0]+fold(q[:,1])+d,area('X','haube',extra=lambda c,n:c[:,1]<2.14),.016)
    # lamps
    region('lampe','E',ko.LAMP,frm=('karosse',),hard=(0,3),size=.013,gap=True,extra=lambda c,n:c[:,1]>1.72)
    region('ruecklicht','D',ko.TAIL_D,frm=('karosse',),hard=(0,len(ko.TAIL_D)-1),size=.013,gap=True)
    low_r=lambda c,n:c[:,1]<-2.15
    region('leiste','H',ko.BAR,frm=('karosse','ruecklicht'),hard=(0,1,2,3,4),size=.009,clip=lambda q:q[:,1]+2.33)
    tip=lambda q:-(q[:,0]+.235+1.3*(q[:,2]-.89));s.cut(tip,area('X','ruecklicht'),.008);m=s.inside(tip,area('X','ruecklicht'));s.tag[m]=I['blende_h']
    region('deckel','R',ko.TRUNK,frm=('karosse',),hard=(0,3,17),extra=lambda c,n:c[:,2]>.55,gap=True,through=('ruecklicht','leiste'))
    # front end
    region('panel','E',ko.PANEL,frm=('karosse',),hard=(0,1,2,len(ko.PANEL)-1),size=.013)
    region('rahmen','E',ko.GRILLE_OUT,frm=('panel',),hard=(0,len(ko.GRILLE_OUT)-1),size=.010)
    region('grill','E',ko.GRILLE_IN,frm=('rahmen',),hard=(0,len(ko.GRILLE_IN)-1),size=.010)
    region('einlass','F',ko.INTAKE,frm=('karosse',),hard=(0,5,10),size=.013)
    region('lippe','F',ko.LIP,frm=('karosse','einlass'),hard=(0,5,9),size=.009)
    region('boden','F',ko.UNDER,frm=('karosse',),hard=(0,6,7,8),size=.010,extra=lambda c,n:c[:,2]<.34)
    region('luft','F',ko.SCOOP,frm=('karosse',),hard=(0,),size=.007)
    region('fang','F',ko.FANG,frm=('luft',),hard=(0,),size=.008)
    region('gitter','F',ko.VENT,frm=('luft','fang'),size=.010)
    # bumpers
    region('stoss_v','S',ko.BUMPER_F,frm=('karosse',),hard=(0,1,2,3,4,5,6),extra=lambda c,n:c[:,1]>1.45,gap=True)
    m=area('X','karosse',extra=lambda c,n:(c[:,1]>1.9)&((c[:,2]<.74)|(c[:,0]>-.62)))(s);s.tag[m]=I['stoss_v']
    region('stoss_h','S',ko.BUMPER_R,frm=('karosse',),hard=(0,7,8,9,10),extra=lambda c,n:(c[:,1]<-1.5)&(c[:,2]<.90),gap=True)
    m=area('X','karosse',extra=lambda c,n:(c[:,1]<-2.3)&(c[:,2]<.90))(s);s.tag[m]=I['stoss_h']
    edge=lambda q:q[:,2]-np.interp(-q[:,1],[1.85,1.9,2.02,2.2,2.43,2.52,2.7],[.295,.312,.343,.387,.425,.441,.446])
    m=s.cut(edge,area('X','stoss_h'),.014);s.tag[m]=I['schuerze']
    rear=lambda c,n:(c[:,2]<.50)&(c[:,1]<-2.2)
    region('schlitz','R',ko.SLOT,frm=('schuerze','stoss_h'),extra=rear,hard=(0,1,2,3,4),size=.010)
    region('rohr','R',ko.PIPE,frm=('schuerze','schlitz','stoss_h'),extra=rear,hard=(5,18,19),size=.006)
    region('stab','R',ko.BLADE,frm=('schlitz','rohr','schuerze'),extra=rear,hard=(0,1,2,3,4),size=.009)
    region('reflex','R',ko.REFLEX,frm=('stoss_h',),hard=(3,),size=.010)
    region('schweller','S',ko.STRIP,frm=('karosse',),hard=(0,6),size=.013)
    # the mesh follows the edge of the rear bumper and the fold in the doors, so both stay crisp
    for d in (0,.006,-.006,.014,-.014):
        s.cut(lambda q,d=d:q[:,2]-fl.CREST(q[:,1])+d,area('X','stoss_h',extra=lambda c,n:c[:,1]<-1.84),.016)
    # the joint between roof panel and side frame, from corner to corner of the two screens
    ja,jb=.205,-1.52
    seam=fl.Curve([(.20,-.590),(.16,-.582),(.04,-.562),(-.12,-.546),(-.4,-.532),(-.6,-.528),(-1.,-.527),(-1.3,-.530),(-1.46,-.533),(-1.52,-.536)],1e-5);lines.append((lambda q:q[:,0]-seam(q[:,1]),'X',lambda c,n:(c[:,1]<ja)&(c[:,1]>jb)&(c[:,2]>1.2)&(np.abs(c[:,0]-seam(c[:,1]))<.05),('karosse','tuer_v','tuer_h'),.0026))
    for d in (0,.005,-.005,.012,-.012):
        s.cut(lambda q,d=d:q[:,2]-fl.UPPER(q[:,1])+d,area('X','karosse','tuer_v','tuer_h',extra=lambda c,n:(c[:,0]<-.7)&(c[:,1]<1.9)&(c[:,1]>-2.1)),.016)
    # joint between pillar and wing at the foot of the windscreen
    foot_=lambda q:(.690-np.abs(q[:,0]))*.156-(q[:,1]-.690)*.819+(q[:,2]-1.045)*.552
    lines.append((foot_,'X',lambda c,n:(c[:,0]<-.66)&(c[:,1]>.45)&(c[:,1]<.90)&(c[:,2]>.965)&(np.abs(foot_(c))<.05),('karosse',),.0016))
    # the ledge under the windows
    for d in (-.014,-.007,0,.007,.014,.021,.028,.036):
        s.cut(lambda q,d=d:q[:,2]-fl.BELT(q[:,1])+d,area('X','karosse','tuer_v','tuer_h','saeule','chrom',extra=lambda c,n:(c[:,0]<-.7)&(c[:,1]<1.02)&(c[:,1]>-1.75)),.014)
    # shut lines, cut last so that they run through everything
    for g,view,ex,names,gap in lines:
        ar=area(view,*names,extra=ex)
        for d in (gap,-gap):s.cut(lambda q,d=d:g(q)+d,ar)
        m=s.inside(lambda q:np.abs(g(q))-gap,ar);s.tag[m]=I['spalt']
    log('skin %.1f s, %d triangles'%(time.time()-t0,len(s.F)));return s
def arch(s,p,I,wide):
    g=Line('S',p,(0,len(p)-1));ar=lambda k:(k.mid()[:,0]<-.55);m=s.cut(g,ar,.016);s.tag[m]=I['weg']
if __name__=='__main__':
    s=build();np.savez(sys.argv[1],V=s.V,N=s.N,F=s.F,tag=s.tag)
    for i,n in enumerate(T):print(n,(s.tag==i).sum(),end='  ')
