"""Blender deformation fields. Body, optics, cowl, running gear and glass can
be posed independently or linked by the controls in a finished studio file.
"""
import numpy as np
from math import pi
NAMES=('Front_L','Front_R','Seite_L','Seite_R','Heck_L','Heck_R','Bug','Diffusor','Haube','Heckklappe','Kotfluegel_L','Kotfluegel_R','Schulter_L','Schulter_R','Scheibe_L','Scheibe_R','Fenster_L','Fenster_R','Spiegel_L','Spiegel_R','Fluegel','Heckglas','RadVL','RadVR','RadHL','RadHR','Schweller_L','Schweller_R','LichtVL','LichtVR','LichtHL','LichtHR')

AMOUNT=.74
def ramp(a,b,t):
    t=np.clip((t-a)/(b-a),0,1)
    return t*t*(3-2*t)
def gauss(d):
    return np.exp(-np.square(d))
def dent(v,i,car=0,name=''):
    # Coordinates are local metres, Y forward. The same field is evaluated
    # on neighbouring panels and trim, independently of tessellation.
    L=[2.2865,2.4275,2.154,2.416,2.25,2.47][car]
    A=[1.383,1.4285,1.312,1.475,1.35,1.31][car]
    x,y,z=v.T
    if car==3 and not (22<=i<=25):
        # The supplied prototype's axle midpoint is 125 mm behind the body origin.
        A=1.35 if i in (0,1,6,8,10,11,28,29) else 1.60
    if car==5 and i in (0,1,6,8,10,11,28,29):A=1.65   # axles of the saloon, 170 mm ahead of the middle
    sign=1 if i%2 else -1
    u=x*sign
    side=ramp(-.42,.545,u)
    low=1-ramp(.214,.55,z)
    upper=ramp(.318,.61,z)
    lamp=ramp(.31,.543,z)*(1-ramp(.732,.965,z))
    # Sheet metal buckles in a few broad folds. Short waves looked like cloth,
    # most of all along free edges such as sills, grilles and splitters.
    crease=.55*np.sin(5.3*x+1.3*y+.9*np.sin(3.1*z)+.4)
    fold=.55*np.sin(4.1*y+1.9*x+1.1*np.cos(2.9*z))
    wave=.4*np.sin(7.1*u+3.3*z+.9*np.cos(2.3*y))
    dx,dy,dz=(np.zeros_like(x) for k in range(3))
    if i in (0,1,4,5):
        e=1 if i<2 else -1
        d=y*e
        # The bumper collapses longitudinally. The folded line travels away from
        # the contact corner. Its length stays finite near the panel joints.
        crush=side*ramp(A+.043,L-.063,d+.169*ramp(.45,.973,u))
        bend=gauss((d-(L-.482+.074*u))/.234)*side*upper
        outside=ramp(.39,.983,u)
        dx=-sign*(crush*(.061+.013*crease+.026*outside)+.015*bend*wave)
        dy=-e*(crush*(.266+.011*crease+.009*wave+.029*upper)+.033*bend)
        dz=crush*(.013*crease+.009*wave-.03*low-.026*outside)+bend*(.036+.016*fold+.009*wave)
        if name.startswith('Traeger'):
            dx*=.36;dy*=.57;dz*=.412
        if name=='Fluegel':
            dx*=.22;dy*=.29;dz=-.076*side*(.8+.35*x)
        if name.startswith('Licht'):
            dy*=.963;dz*=.821;dx*=.791
    elif i in (2,3):
        door=ramp(.32,.649,u)*ramp(-1.19,-.776,y)*(1-ramp(.691,1.16,y))
        bowl=gauss((y+.124)/.573)*gauss((z-.504)/.246)
        stamp=gauss((z-.521-.056*y)/.053)
        bend=door*(1.-ramp(.638,.932,z))
        dx=-sign*bend*(.037+.1*bowl+.04*stamp+.006*fold)
        dy=bend*(.028*crease-.026-.028*y)
        dz=bend*(.017*fold-.025*low-.028*bowl)
    elif i in (6,7):
        e=1 if i==6 else -1
        d=ramp(A+.15,L-.056,e*y)*(1.-ramp(.312,.963,np.abs(x)))
        dy=-e*d*(.215+.027*wave+.031*fold)
        dx=-d*(.035*x+.012*crease)
        dz=d*(.055*crease+.023*fold-.054*low+.017)
    elif i in (8,9):
        e=1 if i==8 else -1
        d=e*y
        support=ramp(.916,L-.081,d)*(1.-ramp(.59,.964,np.abs(x)))*upper
        hood=gauss((d-L+.60+.05*np.sin(2.1*x))/.27)*upper*(1.-ramp(.52,.98,np.abs(x)))
        sharp=gauss((d-L+.60+.05*np.sin(2.1*x))/.13)
        dz=support*(.024+.009*crease+.004*wave)+hood*(.085+.012*sharp+.018*fold)
        if e<0:dz*=.758
        dx=-support*(.052*x+.012*fold)
        dy=-e*(support*(.056+.014*wave)+.026*hood)
        if name=='Fluegel':dz*=.31
    elif 10<=i<=13:
        e=1 if i<=11 else -1
        d=e*y
        f=ramp(.562,.877,u)*gauss((d-A)/.487)
        top=gauss((z-.693)/.188)
        ridge=.6*gauss((d-A+.08-.213*z)/.15)
        dx=-sign*f*(.034+.093*top+.014*fold-.067*ridge)
        dy=-e*f*(.084+.017*fold+.026*top)
        dz=f*(.014*wave+.009*fold-.021*lamp+.067*ridge)
    elif i in (14,15,16,17,21):
        # Shallow inward flex of the laminated panes. Fracture lines are
        # applied separately in the glass material at runtime.
        f=gauss((z-1.026)/.182)
        if i<16:
            f*=gauss((u-.371)/.346)
            dy=-.041*f;dz=-.06*f
        elif i==21:
            dy=.052*f;dz=-.033*f
        else:
            dx=-sign*.05*f*gauss((y+.18)/.533)
    elif i in (18,19):
        hinge=ramp(.552,.689,u) if car==3 else ramp(.74,1.122,u)
        dx=-sign*(.063+.18*hinge)
        dy=-.185*hinge-.046
        dz=-.061-.115*hinge
    elif i==20:
        # Tilt both span and incidence as the supports bend.
        dx=.046-.024*(y+2.)
        dy=.097+.061*x+.09*(z-1.)
        dz=-.084-.118*x-.19*(y+[2.123,2.342,1.825,2.107,2.13,2.13][car])
        if car==1:dz*=.24;dy*=.459;dx*=.3
    elif 22<=i<=25:
        r=np.sqrt(y*y+z*z)
        f=ramp(.136,.287,r)*gauss((z-.183)/.112)*ramp(.09,.236,y)
        dx=-sign*f*.038
        dy=-f*.025
        dz=-f*.021
    elif i in (26,27):
        f=ramp(.38,.655,u)*ramp(.386,.131,z)*gauss((y-.131)/.912)
        dx=-sign*f*(.060+.010*fold)
        dy=-f*.012
        dz=f*(-.010+.006*fold)
    elif i>=28:
        e=1 if i<30 else -1
        dx=-sign*(.028+.017*crease)
        dy=-e*(.034+.016*wave)
        dz=-.015-.063*(u-.462)
    # Glass, mirrors and wheels keep their range, the body gives way less.
    k=AMOUNT if i<14 or i>=26 else 1.
    return np.stack((dx*k,dy*k,dz*k),axis=-1).astype('f')

def install(obj,keys=range(6),car=0):
    count=len(obj.data.vertices)
    v=np.empty(count*3,dtype='f')
    obj.data.vertices.foreach_get('co',v)
    v=v.reshape((-1,3))
    for k in keys:
        d=dent(v,k,car,obj.name)
        maximum=np.max(np.linalg.norm(d,axis=1))
        if maximum<.00048:continue
        if not obj.data.shape_keys:obj.shape_key_add(name='Basis',from_mix=False)
        sk=obj.shape_key_add(name=NAMES[k],from_mix=False)
        sk.data.foreach_set("co",(v+d).ravel())
        sk.value=0.
        sk.slider_min=0.;sk.slider_max=1.
        print("DAMAGE",obj.name,NAMES[k],round(float(maximum),4))
    obj["Verformung"]="Relative Formschlüssel von 0 bis 1"
    obj.data.update()
