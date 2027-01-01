"""Paints the crew atlas from positions on the figure in rest pose. Runs inside
Blender (numpy) without Pillow, lettering comes from pre-rendered masks."""
import numpy as np
from pathlib import Path
def lin(h):return np.array([int(h[i:i+2],16)/255. for i in (0,2,4)],np.float32)
NAVY,NIGHT,LIME,WHITE,GREY=map(lin,('1a2842','10151c','d9f22c','eef1ee','59656f'))
def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
def paint(src,folder):
    import bpy
    A=np.load(src);P,N,O,part=A['pos'],A['nor'],A['occ'],A['part'];ID={k[3:]:int(A[k]) for k in A.files if k.startswith('id_')}
    S=part.shape[0];mm=S/2048.
    N=N/np.maximum(1e-6,np.linalg.norm(N,axis=2))[...,None]
    x,y,z=P[...,0],P[...,1],P[...,2];ax=np.abs(x);sx=np.sign(x)
    col=np.zeros(P.shape,np.float32)+NAVY;rough=np.full(x.shape,.78,np.float32);metal=np.zeros_like(rough);H=np.zeros_like(rough)
    rng=np.random.default_rng(2)
    J={k:np.array(v) for k,v in dict(hip=(.093,.004,.905),knee=(.138,-.012,.48),ankle=(.184,-.045,.09),shoulder=(.182,-.024,1.398),elbow=(.289,-.009,1.173),wrist=(.394,.07,.922)).items()}
    Q=np.stack([ax,y,z],-1)
    def al(a,b):d=J[b]-J[a];return ((Q-J[a])@d)/(d@d)
    E=.0011   # soft edge of a colour field in metres
    def mix(m,c):
        nonlocal col
        m=np.clip(m,0,1)[...,None];col=col*(1-m)+c*m
    def band(v,a,b,e=E):return step(a-e,a+e,v)*step(b+e,b-e,v)
    def seam(d,m=1.,w=.0022,depth=.0011):
        """Groove with a double row of stitching, d = signed distance."""
        nonlocal H
        H-=depth*np.exp(-(d/w)**2)*m
    def letters(name,m,u,v,cu,cv,width,c,raise_=.0005):
        """Project a mask: u to the right of the reader, v upwards."""
        nonlocal H
        im=bpy.data.images.load(str(folder/(name+'.png')),check_existing=True);w,h=im.size
        T=np.empty(w*h*4,np.float32);im.pixels.foreach_get(T);T=T.reshape(h,w,4)[...,0]
        height=width*h/w
        tu=((u-cu)/width+.5)*w-.5;tv=((v-cv)/height+.5)*h-.5
        ok=m&(tu>0)&(tu<w-2)&(tv>0)&(tv<h-2);i=np.zeros(x.shape,int);j=i.copy()
        i[ok]=tu[ok].astype(int);j[ok]=tv[ok].astype(int);fu=np.where(ok,tu-i,0);fv=np.where(ok,tv-j,0)
        t=(T[j,i]*(1-fu)*(1-fv)+T[j,i+1]*fu*(1-fv)+T[j+1,i]*(1-fu)*fv+T[j+1,i+1]*fu*fv)*ok
        mix(t,c);H+=raise_*t;return t
    # ---- suit ----
    s=part==ID['suit'];upper=al('shoulder','elbow');lower=al('elbow','wrist')
    arm=s&(z>.86)&(ax>.165+.02*step(1.36,1.25,z))&(ax-.182>(1.40-z)*.30-.045)
    torso=s&~arm&(z>1.045);legs=s&(z<=1.045)&~arm
    # side panels of stretch fabric with ribs
    centre=.5*(y+.01)
    side_t=torso*step(.52,.66,np.abs(N[...,0]))*step(1.30,1.285,z)
    mix(side_t,NIGHT);H+=.0005*np.sin(z*2*np.pi/.0065)*side_t
    # yoke over shoulders and upper sleeve
    edge=1.345-.16*ax+.03*(y<0)
    yoke=torso*step(-E,E,z-edge);sleeve=arm*step(E*3,-E*3,upper-.36)
    mix(yoke,LIME);mix(sleeve,LIME)
    pipe_=torso*band(z-edge,-.0065,.0)+arm*band(upper,.36,.385,.004);mix(pipe_,WHITE);H+=.0014*pipe_
    collar=s*step(1.478,1.483,z);mix(collar,NIGHT);H+=.0005*np.sin(z*2*np.pi/.005)*collar
    # sleeves
    mix(arm*band(lower,.34,.56,.004),LIME);mix(arm*(band(lower,.315,.34,.004)+band(lower,.56,.585,.004)),WHITE)
    cuff=arm*step(.86,.87,lower);mix(cuff,NIGHT);H+=.0006*np.sin(lower*.28*2*np.pi/.005)*cuff
    elbow=arm*band(upper,.86,1.3,.01)*step(.12,.0,N[...,1]+.25)*step(.34,.30,lower);mix(elbow,NIGHT)
    # waist
    belt=s*band(z,1.028,1.064);mix(belt*(ax<.24),NIGHT);H+=.0022*belt
    # trousers: stripe along the outside, stretch inside, reinforced knees
    thigh=al('hip','knee');shin=al('knee','ankle')
    cx=np.where(z>.48,.093+(.905-z)*.106,.138+(.48-z)*.118);cy=np.where(z>.48,0.,-.012-(.48-z)*.085)
    ang=np.arctan2(y-cy,ax-cx)
    rad=np.hypot(y-cy,ax-cx)
    arc=ang*rad
    lane=.021+.016*step(.45,.95,z)
    stripe=legs*band(arc+.012,-lane,lane);mix(stripe,LIME)
    mix(legs*(band(arc+.012,-lane-.008,-lane)+band(arc+.012,lane,lane+.008)),WHITE)
    knee=legs*band(z,.385,.575,.0015)*step(.15,.22,N[...,1])*(1-np.clip(stripe*3,0,1));mix(knee,NIGHT);H+=.0011*np.sin(z*2*np.pi/.0125)*knee
    hem=legs*step(.165,.16,z);mix(hem,NIGHT)
    inner=legs*step(-.25,-.45,np.cos(ang))*step(.62,.64,z);mix(inner*.55,NIGHT)
    # construction seams and the zip
    front=torso&(N[...,1]>.2);zip_=s&(N[...,1]>.1)&(z>.93)
    mix(zip_*band(x,-.009,.009),NIGHT);mix(zip_*band(x,-.0022,.0022,.0006)*(.6+.4*np.sign(np.sin(z*2*np.pi/.004))),GREY);H+=.0017*zip_*band(x,-.0095,.0095)
    seam(x,s*(N[...,1]<-.1));seam(ax-.098-.05*(1.25-z),torso*(N[...,1]>.2)*(z<1.33))
    seam((upper+.04)*.25,arm*1.);seam(z-.985,legs*(ax<.2)*(N[...,1]<0))
    for d in (.0045,-.0045):
        dash=(np.sin((z+y)*2*np.pi/.0052)>-.2)
        mix(.35*s*band(x-d,-.0005,.0005,.0004)*(N[...,1]<-.1)*dash,GREY)
        mix(.45*torso*band(z-edge-d*1.9-.004,-.0005,.0005,.0004)*(np.sin(x*2*np.pi/.0052)>-.2),NIGHT)
    # pockets
    for c in (-1,1):
        u,v=arc-.062,z-.74
        box_=np.maximum(np.abs(u)-.052,np.abs(v)-.066);seam(box_,legs*(rad>.05)*1.,.0018,.0012)
    # lettering
    fr,bk=s&(N[...,1]>.15),s&(N[...,1]<-.15)
    letters('wort',fr&torso,-x,z,0.,1.262,.262,WHITE)
    letters('boxteam',fr&torso,-x,z,0.,1.205,.15,LIME)
    letters('wort',bk&torso,x,z,0.,1.272,.325,WHITE)
    letters('boxteam',bk&torso,x,z,0.,1.198,.225,LIME)
    letters('zeichen',s&arm,(y+.02)*sx,z,0.,1.345,.062,NAVY)
    letters('wort',legs&(N[...,1]>.2)&(x<0),-x,z,.112,.70,.118,WHITE)
    # ---- neck ----
    k=part==ID['neck'];mix(k*1.,NIGHT*1.25);H+=.0007*np.sin(x*2*np.pi/.0042)*k
    # ---- glove ----
    g=part==ID['glove'];lw=al('elbow','wrist')
    fore=np.array((.394,.321,-.861));palm=np.array((-.917,.065,-.395));across=np.cross(palm,fore)
    R=Q-J['wrist'];u=R@fore;w=R@across;back_=-(N*np.stack([sx,np.ones_like(x),np.ones_like(x)],-1)@palm)
    mix(g*1.,lin('1b2027'));rough=np.where(g,.62,rough)
    gaunt=g*step(1.03,1.0,lw);mix(gaunt,NAVY);mix(g*band(lw,.872,.915,.004),LIME);mix(g*band(lw,1.0,1.03,.004),WHITE);H+=.001*g*band(lw,1.0,1.03,.004)
    plate=g*step(.2,.45,back_)*band(u,.035,.092,.002);mix(plate,LIME);H+=.0024*plate
    letters('wort',g&(back_>.3),w,u,0.,.064,.052,NIGHT,.0003)
    for a in (.108,.132):mix(g*step(.25,.5,back_)*band(u,a,a+.012,.0015),GREY)
    grip=g*step(.1,.35,-back_)*(lw>1.05);rough=np.where(grip>.5,.8,rough);H+=.0005*np.sin(u*2*np.pi/.005)*np.sin(w*2*np.pi/.005)*grip
    # ---- boot and sole ----
    b=part==ID['boot'];mix(b*1.,lin('171b21'));rough=np.where(b,.5,rough)
    heel=b*step(-.055,-.062,y);mix(heel,LIME);H+=.001*heel
    mix(b*band(z-.55*(y+.02),.045,.062)*(np.abs(N[...,0])>.35),LIME);mix(b*band(z-.55*(y+.02),.066,.071)*(np.abs(N[...,0])>.35),WHITE)
    lace=b*(N[...,2]>.25)*(np.abs(ax-.184-(y+.045)*.18)<.026)*(y<.085);mix(lace*.9,NIGHT);H+=.0017*lace*np.sin((y-z)*2*np.pi/.0155)
    mix(b*band(z,.172,.19),GREY)
    o=part==ID['sole'];mix(o*1.,NIGHT*.9);mix(o*band(z,.0095,.020,.0006),WHITE*.9);rough=np.where(o,.83,rough);H+=.0012*o*np.sin(y*2*np.pi/.011)*(N[...,2]<-.5)
    # ---- helmet ----
    h=part==ID['helmet'];c=P-np.array((0,.062,1.668));d=c/np.maximum(1e-6,np.linalg.norm(c,axis=2))[...,None]
    el=np.degrees(np.arcsin(np.clip(d[...,2],-1,1)));az=np.degrees(np.arctan2(np.abs(d[...,0]),d[...,1]))
    mix(h*1.,LIME);sw=el-(-4+.27*(az-90)*(az>60)+(az<60)*-8.1)
    deg=.55
    mix(h*step(deg,-deg,sw),NAVY);mix(h*band(sw,0.,4.2,deg),WHITE);mix(h*band(sw,6.5,8.2,deg),NAVY)
    top=np.abs(c[...,0]);mix(h*band(top,0.,.016,.0008)*(el>30),NAVY);mix(h*band(top,.0195,.0235,.0006)*(el>30),WHITE)
    inside=h&(np.einsum('ijk,ijk->ij',N,d)<.25);col[inside]=NIGHT*.5
    under=h&(c[...,2]<-.1265);col[under]=NIGHT*.5
    letters('wort',h&(az>35),c[...,1]*sx,c[...,2],.055,-.068,.115,WHITE,0.)
    letters('zeichen',h&(az>110)&(np.abs(c[...,0])<.06),c[...,0],c[...,2],0.,.032,.055,NAVY,0.)
    rough=np.where(h,.2,rough);rough=np.where(inside|under,.8,rough)
    # ---- wear, dirt and weave ----
    from numpy.fft import rfft2,irfft2,fftfreq,rfftfreq
    def noise(scale):
        r=rfft2(rng.normal(size=(S,S)));f=np.hypot(fftfreq(S)[:,None],rfftfreq(S)[None]);r*=np.exp(-(f*scale)**2);q=irfft2(r,s=(S,S));return (q/q.std()).astype(np.float32)
    n1,n2=noise(60*mm),noise(9*mm);cloth=s|k
    dirt=cloth*np.clip(.10*step(.6,.12,z)+.035+.035*n1*step(1.2,.3,z),0,.3)
    col=col*(1-dirt[...,None])+lin('5c5245')*dirt[...,None]
    shade=1+.022*n2+.018*n1;col*=np.where(h,1.,shade)[...,None]
    rough+=.035*n1*~h;H+=cloth*.00016*noise(2.2*mm)+(g|b)*.0003*noise(5*mm)
    O2=np.clip(O,0,1);col*=(.52+.48*O2**1.15)[...,None]
    # fill the gaps so that mip maps stay clean
    void=part==0
    full=np.concatenate([col,rough[...,None],metal[...,None],O2[...,None]],-1);full[void]=0;wgt=(~void).astype(np.float32)
    lev=[(full,wgt)]
    while lev[-1][1].shape[0]>4:
        a,b_=lev[-1];n=a.shape[0]//2
        a=(a*1).reshape(n,2,n,2,-1).sum((1,3));b_=b_.reshape(n,2,n,2).sum((1,3));lev.append((a,b_))
    fill=lev[-1][0]/np.maximum(1e-6,lev[-1][1])[...,None]
    for a,b_ in reversed(lev[:-1]):
        fill=fill.repeat(2,0).repeat(2,1);m=b_>0;fill[m]=a[m]/b_[m][:,None]
    col,rough,metal,O2=fill[...,:3],fill[...,3],fill[...,4],fill[...,5]
    # height to tangent space normals, texel size from neighbouring positions
    dx=np.linalg.norm(np.roll(P,-1,1)-P,axis=2);tex=np.median(dx[(~void)&(np.roll(part,-1,1)==part)&(dx<.01)]);print('TEXEL %.5f m'%tex)
    def grad(ax_):
        a,b_=np.roll(H,-1,ax_),np.roll(H,1,ax_);ok=(np.roll(part,-1,ax_)==part)&(np.roll(part,1,ax_)==part)&~void
        far=np.linalg.norm(np.roll(P,-1,ax_)-np.roll(P,1,ax_),axis=2)>tex*6
        return np.where(ok&~far,(a-b_)/(2*tex),0)
    gu,gv=grad(1),grad(0);nn=np.stack([-gu,-gv,np.ones_like(gu)],-1);nn/=np.linalg.norm(nn,axis=2)[...,None]
    def save(name,rgb):
        im=bpy.data.images.new(name,S,S,alpha=False,float_buffer=False);im.colorspace_settings.name='Non-Color'
        a=np.ones((S,S,4),np.float32);a[...,:3]=np.clip(rgb,0,1);im.pixels.foreach_set(a.ravel())
        im.filepath_raw=str(folder/(name+'.jpg'));im.file_format='JPEG'
        bpy.context.scene.render.image_settings.quality=93;im.save(quality=93);bpy.data.images.remove(im)
    save('crew_farbe',col);save('crew_orm',np.stack([O2,rough,metal],-1));save('crew_normal',nn*.5+.5)
