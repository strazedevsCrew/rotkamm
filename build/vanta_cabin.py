"""Vanta canopy, original cockpit cell and the shared carbon GT controls."""
import bpy,sys,re
from math import sin,cos,pi,exp
from mathutils import Vector
import meshlib as m
from damage import install
from gt_station import station,weave,WHEEL_PARTS,STATION
from meshlib import group,box,geo,beam,bulb,pipe,caption,rod,grid,solid
from mathutils import Matrix

def inside(c,n,mid):
    low=n.lower()
    if c=='Interior':
        if low.startswith('front cage diagonal'):return None
        if low.startswith(('service switchboard','switchboard legends','toggle bezel','toggle paddle')):return None
        if low.startswith(('wheel','suede wheel','map selector','selector index','knurled control','paddle','steering column','dash repeater')):return None
        return 'Cockpit'
    if c=='Body':
        if re.search('pillar|roof dome|bonded canopy land|quarter window sill|cockpit gorge|door outer',low):return 'Cockpit'
        return None
    if c=='Glass':
        if low.endswith('windscreen'):return 'Frontglas'
        if re.search('monoblade|pantograph',low):return 'Einarmwischer'
        if re.search('rear quarter glass|side window|rearview|aft facing|seam',low):return None
        if 'mirror' in low:return 'Spiegelrahmen'+('R' if mid.x>0 else '')
        return 'Cockpit'
    return None

def new_details(src):
    # Re-route forward cage braces along the edges of the screen. In the
    # original still model these crossed the driver's central line of sight.
    group('Instrumententraeger')
    for s in (-1,1):
        rail=[]
        for y,t in [(-.32,.36),(.01,.38),(.294,.423),(.419,.492),(.561,.678),(.659,.934)]:
            x,yy,z=src.cab(s,y,t)
            rail.append((x-s*.01,yy,z-.011))
        pipe(rail,.011,'Matt',14)
    # Reinforced wiper base between the cowl and the spindle on the screen.
    spindle=src.cab(-1,1.104,.06)
    rod((-.014,1.108,.572),spindle,(.023,.022),'Matt',.0036)
    bulb(spindle,(.014,.016,.013),'Eloxal',10,16)
    # Physical side mirrors on the factory mounting shoes.
    for sign,label in [(-1,''),(1,'R')]:
        pt=src.top_point(sign*.552,.706)
        mx,my,mz=pt[0]+sign*.06,pt[1]-.074,pt[2]+.053
        ring=[]
        uv=[]
        for i in range(48):
            a=2*pi*i/48.
            ring.append((mx+sign*.079*cos(a),my+.012*cos(a),mz+.022*sin(a)))
            uv.append((.5+.5*sign*cos(a),.5+.5*sin(a)))
        group('Spiegelflaeche'+label)
        geo('Reflex',ring,[list(range(48))],'Spiegelchrom',flip=sign<0,uv=uv)

def wiper_motion(ob,src):
    # A rigid pivot would leave the strongly domed screen. Eight keyed poses
    # keep the pressure strip near the actual cabin profile throughout the wipe.
    ob.shape_key_add(name='Basis',from_mix=False)
    for i in [-4,-3,-2,-1,1,2,3,4]:
        pose=ob.shape_key_add(name='Bogen_%d'%i,from_mix=False)
        t=i/4.
        for j,v in enumerate(ob.data.vertices):
            x,y,z=v.co
            progress=min(1.,max(0.,(1.104-y)/.707))
            yy=y+(.16*progress+.011)*t*t
            tt=.043+.052*progress
            rest=src.cab(-1,y,tt)
            # Sweep towards the broadest part of the bubble screen. At
            # rest the blade parks beside the lower coaming, below eye level.
            angle=-tt+t*(1.-exp(-5.3*progress))*(1.015-.287*progress)
            angle=max(-.842,min(.857,angle))
            new=src.cab(-1 if angle<0 else 1,yy,abs(angle))
            pose.data[j].co=(new[0]+x-rest[0],yy,new[2]+z-rest[2]+.003*t*t)
    ob['Wischfeld']='Gebogene Verbundscheibe • interpolierte Zwischenstellungen'

def complete(combine,src,eye,wheel):
    new_details(src)
    m.groups['Cockpit'].append(m.merge('Instrumententraeger'))
    del m.groups['Instrumententraeger']
    obs={name:combine(name) for name in m.groups}
    station(wheel,True)
    for name in STATION+WHEEL_PARTS:
        if name not in m.groups:continue
        obs[name]=m.merge(name,wheel if name in WHEEL_PARTS else (0,0,0))
        weave(obs[name])
    m.prepare_morphs()
    for name in ['Spiegelrahmen','Spiegelflaeche']:
        for k in [0,1]:
            ob=obs[name+('R' if k else '')]
            install(ob,[18+k],3)
    wiper_motion(obs['Einarmwischer'],src)
    obs['Lenkrad']['Drehpunkt']=list(wheel)
    obs['Lenkrad']['Augenpunkt']=list(eye)
    bpy.ops.object.select_all(action='DESELECT')
    m.save('Vanta_Cockpit')
    m.export('vanta_cockpit')

