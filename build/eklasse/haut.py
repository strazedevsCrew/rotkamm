"""Cuts the body surface of the saloon into its parts (left half)."""
import sys,os,time,numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import flaeche as fl,kontur as ko
from kontur import Line
T=['karosse','haube','tuer_v','tuer_h','deckel','stoss_v','stoss_h','spalt','weg','boden','chrom','saeule','glas_v','glas_h','glas_q','scheibe','scheibenrand','heckscheibe','heckrand','wasserkasten','lampe','ruecklicht','panel','rahmen','grill','einlass','lippe','gitter','luft','fang','leiste','blende_h','schuerze','rohr','stab','schlitz','reflex','schweller','tankdeckel']
I={n:i for i,n in enumerate(T)}
GAP=.0017
def build(h=.021,log=print):
    t0=time.time();s=fl.base(h)
    def nm():
        n=s.N[s.F].mean(1);return n/np.linalg.norm(n,axis=1,keepdims=True)
    def has(*names):return np.isin(s.tag,[I[n] for n in names])
    def area(view,*names,extra=None):
        def a(k):
            c,n=k.mid(),nm()
            r=dict(S=lambda:(c[:,0]<-.45)&(n[:,0]<-.12),F=lambda:(c[:,1]>1.2)&(n[:,1]>.06),R=lambda:(c[:,1]<-1.95)&(n[:,1]<-.04),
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
        if gap:lines.append((g,view,extra,(name,)+tuple(frm)+tuple(through)))
        return g
    # openings that are not part of the skin
    m=s.cut(lambda q:q[:,2]-fl.BELLY(q[:,1])-.016,area('X'),None);s.tag[m]=I['boden']
    wide=lambda c,n:(c[:,0]<-.55)
    for p in (ko.ARCH_F,ko.ARCH_R):region('weg','X',p,hard=(0,len(p)-1),extra=wide) if 0 else arch(s,p,I,wide)
    # glasshouse
    region('tuer_h','S',ko.DOOR_R,frm=('karosse',),hard=(0,9,11),gap=True)
    region('tuer_v','S',ko.DOOR_F,frm=('karosse',),hard=(7,9,18,30),gap=True)
    upper=lambda c,n:c[:,2]>.93
    side=('karosse','tuer_v','tuer_h')
    region('chrom','S',ko.WIN_OUT,frm=side,hard=(0,27),extra=upper,size=.013)
    # the bright strip has the same width everywhere, measured on the metal and not in the picture
    out=Line('S',*[ko.WIN_OUT,(0,27)])
    def strip_(q):
        d=out(q);e=5e-4;G=np.stack([(out(q+np.eye(3)[k]*e)-d)/e if k else 0*d for k in range(3)],1);n=fl.grad(fl.body,q);n/=np.linalg.norm(n,axis=1,keepdims=True)
        t=G-(G*n).sum(1,keepdims=True)*n;return d/np.clip(np.linalg.norm(t,axis=1),.2,1.3)+.0125
    m=s.cut(strip_,area('S','chrom',extra=upper),.010);s.tag[m]=I['saeule']
    for n,p,hd in (('glas_v',ko.GLASS_F,(0,1,9)),('glas_h',ko.GLASS_R,(0,9,10)),('glas_q',ko.GLASS_Q,(0,1,7))):region(n,'S',p,frm=('saeule',),hard=hd,extra=upper,size=.013)
    fw=lambda c,n:(c[:,1]<1.1)&(c[:,1]>-.2)&(c[:,2]>.96)&(n[:,1]>.03)
    def view_cut(name,view,pts,frm,ex,**k):
        pts,hd=ko.mirror(view,pts,k.get('hard',()));g=Line(view,pts,hd,k.get('grow',0));ar=area('X',*frm,extra=ex);m=s.cut(g,ar,.016);s.tag[m]=I[name];return g
    body=('karosse','tuer_v')
    # the windscreen ends at the cowl, a curve across the car
    scr=view_cut('scheibenrand','F',ko.SCREEN[:-2]+[(512,190),(300,190)],body,fw,hard=(0,9,10))
    foot=lambda q:.835-.20*q[:,0]**2-q[:,1]
    m=s.cut(foot,area('X','scheibenrand'),.016);s.tag[m]=I['karosse']
    g=lambda q:np.maximum(scr(q),-foot(q)-.034)+.020+.02*fl.step(.20,.10,q[:,1])*fl.step(.2,.1,np.abs(q[:,0]))
    m=s.cut(g,area('X','scheibenrand'),.016);s.tag[m]=I['scheibe']
    bk=lambda c,n:(c[:,1]<-1.2)&(c[:,2]>1.02)&(n[:,2]>.2)
    b=view_cut('heckrand','R',ko.BACK,('karosse',),bk,hard=(0,6,9));m=s.cut(lambda q:b(q)+.024,area('X','heckrand'),.016);s.tag[m]=I['heckscheibe']
    # bonnet, cowl
    line=ko.hood(fl.body);region('haube','T',line,frm=('karosse',),hard=(0,len(line)-1),extra=lambda c,n:(c[:,1]>.7)&(c[:,2]>.7),gap=True)
    cow=lambda c,n:(c[:,1]>.6)&(c[:,1]<1.02)&(n[:,2]>.5)&(c[:,2]>.93)
    region('wasserkasten','T',[(.1,1.30),(-.735,1.30),(-.735,.90),(-.725,.85),(-.700,.80),(-.680,.74),(-.3,.77),(.1,.79)],frm=('karosse',),hard=(0,1,2,3,4,5,7),extra=lambda c,n:(c[:,1]>.5)&(c[:,1]<1.3)&(c[:,2]>.9))
    # lamps
    region('lampe','F',ko.LAMP,frm=('karosse',),hard=(0,3),size=.013,gap=True,extra=lambda c,n:c[:,1]>1.72)
    region('ruecklicht','D',ko.TAIL_D,frm=('karosse',),hard=(0,len(ko.TAIL_D)-1),size=.013,gap=True)
    low_r=lambda c,n:c[:,1]<-2.15
    region('leiste','R',ko.BAR,frm=('karosse','ruecklicht'),hard=(0,1,2,3,4),size=.009,clip=lambda q:q[:,1]+2.33)
    s.cut(lambda q:-(q[:,0]+.205),area('X','ruecklicht'),.008);m=s.inside(lambda q:-(q[:,0]+.205),area('X','ruecklicht'));s.tag[m]=I['blende_h']
    region('deckel','R',ko.TRUNK,frm=('karosse',),hard=(0,3,16),extra=lambda c,n:c[:,2]>.55,gap=True,through=('ruecklicht','leiste'))
    # front end
    region('panel','F',ko.PANEL,frm=('karosse',),hard=(0,1,2,10),size=.013)
    region('rahmen','F',ko.GRILLE_OUT,frm=('panel',),hard=(0,17),size=.010)
    region('grill','F',ko.GRILLE_IN,frm=('rahmen',),hard=(0,15),size=.010)
    region('einlass','F',ko.INTAKE,frm=('karosse',),hard=(0,5,10),size=.013)
    region('lippe','F',ko.LIP,frm=('karosse','einlass'),hard=(0,5,9),size=.009)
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
    # shut lines, cut last so that they run through everything
    for g,view,ex,names in lines:
        ar=area(view,*names,extra=ex)
        for d in (GAP,-GAP):s.cut(lambda q,d=d:g(q)+d,ar)
        m=s.inside(lambda q:np.abs(g(q))-GAP,ar);s.tag[m]=I['spalt']
    log('skin %.1f s, %d triangles'%(time.time()-t0,len(s.F)));return s
def arch(s,p,I,wide):
    g=Line('S',p,(0,len(p)-1));ar=lambda k:(k.mid()[:,0]<-.55);m=s.cut(g,ar,.016);s.tag[m]=I['weg']
if __name__=='__main__':
    s=build();np.savez(sys.argv[1],V=s.V,N=s.N,F=s.F,tag=s.tag)
    for i,n in enumerate(T):print(n,(s.tag==i).sum(),end='  ')
