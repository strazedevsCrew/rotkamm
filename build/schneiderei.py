"""Tailoring for the pit crew. Starts from the CC0 body in source/mensch, lets
Blender's cloth solver drop a race suit on it and shapes gloves and boots.
Result: build/source/mensch/anzug.npz, read by mechaniker.py.
Metres, +Y is the way the mechanic looks, +X the right hand."""
import bpy,bmesh,sys,math,time
import numpy as np
from pathlib import Path
from mathutils import Vector,Matrix
from mathutils.bvhtree import BVHTree
HERE=Path(__file__).resolve().parent
SRC=HERE/'source'/'mensch'
JOINTS=dict(hip=(.093,.004,.905),knee=(.138,-.012,.48),ankle=(.184,-.045,.09),shoulder=(.182,-.024,1.398),elbow=(.289,-.009,1.173),wrist=(.394,.07,.922))
bpy.ops.wm.read_factory_settings(use_empty=True)
scn=bpy.context.scene
def obj(name,v,f):
    me=bpy.data.meshes.new(name);me.from_pydata([tuple(p) for p in v],[],f);me.update()
    o=bpy.data.objects.new(name,me);scn.collection.objects.link(o)
    for p in me.polygons:p.use_smooth=True
    return o
def solo(o):
    bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
def apply(o,kind,**kw):
    solo(o);m=o.modifiers.new('x',kind)
    for k,x in kw.items():setattr(m,k,x)
    bpy.ops.object.modifier_apply(modifier=m.name)
def co(o):
    a=np.empty(len(o.data.vertices)*3);o.data.vertices.foreach_get('co',a);return a.reshape(-1,3)
def put(o,a):
    o.data.vertices.foreach_set('co',a.ravel());o.data.update()
def normals(o):
    a=np.empty(len(o.data.vertices)*3,np.float32);o.data.vertex_normals.foreach_get('vector',a);return a.reshape(-1,3)
def faces(o):return [list(p.vertices) for p in o.data.polygons]
def keep(o,test):
    bm=bmesh.new();bm.from_mesh(o.data)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not test(v.co)],context='VERTS')
    # the largest piece only
    left=set(bm.verts);best=[]
    while left:
        stack=[left.pop()];part=[stack[0]]
        while stack:
            for e in stack.pop().link_edges:
                for w in e.verts:
                    if w in left:left.remove(w);stack.append(w);part.append(w)
        if len(part)>len(best):best=part
    best=set(best)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if v not in best],context='VERTS')
    bm.to_mesh(o.data);bm.free();o.data.update()
def smooth(o,n,factor=.5):apply(o,'SMOOTH',factor=factor,iterations=n)
def step(a,b,x):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
raw=np.load(SRC/'koerper.npz')
V=raw['v'].astype(float);F=[[i for i in q if i>=0] for q in raw['f'].tolist()]
J={k:np.array(v) for k,v in JOINTS.items()}
side=lambda p,s:np.array([p[0]*s,p[1],p[2]])
def along(p,a,b):
    d=b-a;return (p-a)@d/(d@d)

def suit():
    body=obj('Koerper',V,F)
    # the pattern: a smoothed and widened body, without toes, fingers and face
    cut=obj('Anzug',V,F)
    wr,el=J['wrist'],J['elbow']
    def inside(p):
        q=np.array((abs(p.x),p.y,p.z))
        if q[0]>.33 and along(q,el,wr)>1.05:return False
        return .05<p.z<1.60
    keep(cut,inside)
    solo(cut)
    bm=bmesh.new();bm.from_mesh(cut.data);bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary]);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(cut.data);bm.free()
    p=co(cut);n=normals(cut)
    ease=.009+.004*step(.55,.85,p[:,2])*step(1.5,1.3,p[:,2])*(abs(p[:,0])<.2)+.004*step(.5,.2,p[:,2])
    put(cut,p+n*ease[:,None])
    cut.data.remesh_voxel_size=.0105;cut.data.remesh_voxel_adaptivity=0
    bpy.ops.object.voxel_remesh()
    smooth(cut,14)
    p=co(cut)
    # open the cuffs, hems and the collar
    def cloth(p):
        q=np.array((abs(p.x),p.y,p.z))
        if q[0]>.33 and along(q,el,wr)>.985:return False
        return p.z>.098 and (p.z<1.512+.14*p.y*(1 if p.y<0 else -.3))
    keep(cut,cloth)
    p=co(cut);q=np.abs(p[:,0]);qq=np.stack([q,p[:,1],p[:,2]],1)
    arm=(q>.33)*np.clip(along(qq,el,wr),0,1)
    hold=np.maximum.reduce([step(1.455,1.5,p[:,2]),step(.945,.97,arm),step(.135,.105,p[:,2]),.72*step(.03,.0,abs(p[:,2]-1.045))*(q<.22)])
    g=cut.vertex_groups.new(name='Halt')
    for i,w in enumerate(hold):
        if w>0:g.add([i],float(w),'REPLACE')
    body.modifiers.new('Kollision','COLLISION')
    body.collision.thickness_outer=.0045;body.collision.cloth_friction=14
    solo(cut);m=cut.modifiers.new('Stoff','CLOTH');s=m.settings
    s.quality=7;s.mass=.34;s.tension_stiffness=s.compression_stiffness=32;s.shear_stiffness=11;s.bending_stiffness=2.6
    s.tension_damping=s.compression_damping=9;s.air_damping=2.4
    s.vertex_group_mass='Halt';s.pin_stiffness=1.
    s.shrink_min=-.05;s.effector_weights.gravity=.55
    m.collision_settings.distance_min=.0035;m.collision_settings.collision_quality=3
    m.collision_settings.use_self_collision=False
    m.point_cache.frame_start=1;m.point_cache.frame_end=46
    scn.frame_start=1;scn.frame_end=46
    t=time.time()
    for f in range(1,47):scn.frame_set(f)
    bpy.ops.object.modifier_apply(modifier='Stoff')
    print('CLOTH %.1f s'%(time.time()-t),len(cut.data.vertices))
    smooth(cut,2,.35)
    # nothing may cut into the body
    tree=BVHTree.FromPolygons([Vector(v) for v in V],F)
    p=co(cut)
    for i,v in enumerate(p):
        loc,nn,_,d=tree.find_nearest(Vector(v))
        if loc and (Vector(v)-loc).dot(nn)<.004:p[i]=np.array(loc+nn*.004)
    put(cut,p);smooth(cut,1,.3)
    return cut

def hand():
    """Right hand, fingers bent to hold a tool, then thickened to a glove."""
    wr,el=J['wrist'],J['elbow']
    h=obj('Handschuh',V,F)
    keep(h,lambda p:p.x>.33 and along(np.array(p),el,wr)>.80)
    p=co(h);ax=(wr-el)/np.linalg.norm(wr-el)
    bm=bmesh.new();bm.from_mesh(h.data);bm.verts.ensure_lookup_table()
    def comps(test):
        left={v.index for v in bm.verts if test(v)};r=[]
        while left:
            st=[left.pop()];c=[st[0]]
            while st:
                for e in bm.verts[st.pop()].link_edges:
                    for w in e.verts:
                        if w.index in left:left.remove(w.index);st.append(w.index);c.append(w.index)
            if len(c)>12:r.append(c)
        return sorted(r,key=len)
    # Walk over the skin from the wrist. Every finger becomes its own island,
    # the thumb much earlier than the other four.
    import heapq
    dist=np.where(along(p,el,wr)<.95,0.,1e9);heap=[(0.,i) for i in np.flatnonzero(dist==0)]
    while heap:
        x,i=heapq.heappop(heap)
        if x>dist[i]:continue
        for e in bm.verts[i].link_edges:
            j=e.other_vert(bm.verts[i]).index;y=x+e.calc_length()
            if y<dist[j]:dist[j]=y;heapq.heappush(heap,(y,j))
    tc=None;found=None
    for t in np.arange(.08,.18,.002):
        c=comps(lambda v:dist[v.index]>t)
        if len(c)==2 and tc is None:tc=c[0]
        if tc:
            c=[x for x in c if not set(x)&set(tc)]
            if len(c)==4:found=(t,[tc]+c);break
    assert found,'fingers'
    t,c=found
    fingers=[]
    for s in c:
        q=p[s];cen=q.mean(0);_,_,vt=np.linalg.svd(q-cen);d=vt[0]
        if (cen-wr)@d<0:d=-d
        u=(q-cen)@d;root=q[u<u.min()+.012].mean(0);tip=q[u>u.max()-.008].mean(0)
        fingers.append([s,root,tip])
    thumb=fingers.pop(0)
    roots=np.array([f[1] for f in fingers]);across=np.linalg.svd(roots-roots.mean(0))[2][0]
    if (thumb[1]-roots.mean(0))@across<0:across=-across   # towards the thumb
    fore=roots.mean(0)-wr;fore/=np.linalg.norm(fore)
    palm=np.cross(across,fore);palm/=np.linalg.norm(palm)
    if (thumb[2]-wr)@palm<0:palm=-palm
    print('HAND split',round(float(t),4),'fore',fore.round(3),'palm',palm.round(3),'across',across.round(3))
    arm=bpy.data.armatures.new('Finger');rig=bpy.data.objects.new('Finger',arm);scn.collection.objects.link(rig);solo(rig)
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(n,a,b):
        e=arm.edit_bones.new(n);e.head=a;e.tail=b;e.align_roll(Vector(palm))
        if n!='H':e.parent=arm.edit_bones['H' if n[-1]=='0' else n[:-1]+str(int(n[-1])-1)]
        return n
    bone('H',wr-ax*.03,wr+fore*.075)
    names=[]
    for i,(s,root,tip) in enumerate(sorted(fingers,key=lambda f:-(f[1]@across))):
        d=tip-root;a=root-d/np.linalg.norm(d)*.016;L=tip-a
        pts=[a,a+L*.47,a+L*.75,tip+L*.03]
        names.append([bone('F%d%d'%(i,j),pts[j],pts[j+1]) for j in range(3)])
    d=thumb[2]-thumb[1];a=thumb[1]-d*.55;L=thumb[2]-a
    names.append([bone('T%d'%j,a+L*x,a+L*y) for j,(x,y) in enumerate([(0,.42),(.42,.72),(.72,1.03)])])
    bpy.ops.object.mode_set(mode='OBJECT')
    bpy.ops.object.select_all(action='DESELECT');h.select_set(True);rig.select_set(True);bpy.context.view_layer.objects.active=rig
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
    solo(rig);bpy.ops.object.mode_set(mode='POSE')
    def curl(name,axis,deg):
        b=rig.pose.bones[name];bpy.context.view_layer.update()
        M=b.matrix.copy();o=M.to_translation()
        b.matrix=Matrix.Translation(o)@Matrix.Rotation(math.radians(deg),4,Vector(axis))@Matrix.Translation(-o)@M
    bend=np.cross(fore,palm)  # turns fore towards palm
    for i,ns in enumerate(names[:4]):
        spread=(i-1.5)*-7.5
        curl(ns[0],palm,spread)
        for n,deg in zip(ns,(30+4*i,46+2*i,26)):curl(n,bend,deg)
    for n,deg in zip(names[4],(20,16,24)):curl(n,np.cross(d/np.linalg.norm(d),across*-.75+palm*.65),deg)
    bpy.ops.object.mode_set(mode='OBJECT')
    solo(h);bpy.ops.object.modifier_apply(modifier=h.modifiers[0].name)
    mw=h.matrix_world.copy();h.parent=None;h.matrix_world=mw
    apply(h,'SUBSURF',levels=1,render_levels=1)
    p=co(h);n=normals(h);q=along(p,el,wr)
    # Wide gauntlet over the sleeve, thin leather at the fingers
    grow=.0022+.0165*step(1.06,.96,q)
    put(h,p+n*grow[:,None]);smooth(h,2,.4)
    keep(h,lambda v:along(np.array(v),el,wr)>.845)
    bpy.data.objects.remove(rig)
    return h,fore,palm

def boot():
    an=J['ankle']
    b=obj('Stiefel',V,F);keep(b,lambda p:p.x>.03 and p.z<.25)
    bm=bmesh.new();bm.from_mesh(b.data);bmesh.ops.holes_fill(bm,edges=[e for e in bm.edges if e.is_boundary]);bm.to_mesh(b.data);bm.free()
    p=co(b);p[:,2]=np.maximum(p[:,2],.012)
    put(b,p+normals(b)*.0095)
    solo(b);b.data.remesh_voxel_size=.0062;bpy.ops.object.voxel_remesh();smooth(b,22)
    p=co(b);toe=step(.07,.17,p[:,1]);p[:,2]+=.024*toe*step(.012,.04,p[:,2]);p[:,2]=np.maximum(p[:,2],.019);put(b,p);smooth(b,3)
    p=co(b);p+=normals(b)*(.0065*step(.075,.05,p[:,2]))[:,None];p[:,2]=np.maximum(p[:,2],.019);put(b,p);smooth(b,2)
    keep(b,lambda v:v.z<.198)
    # Sole: outline of the foot from below, offset and given a heel
    q=co(b);q=q[q[:,2]<.06][:,:2];c=q.mean(0);ring=[]
    for a in np.linspace(0,2*math.pi,49)[:-1]:
        d=np.array((math.cos(a),math.sin(a)));ring.append(d)
    from mathutils.geometry import convex_hull_2d
    hull=[q[i] for i in convex_hull_2d([Vector(x) for x in q])]
    # resample the hull evenly
    hull=np.array(hull);L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(np.r_[hull,hull[:1]],axis=0),axis=1))]
    u=np.linspace(0,L[-1],57)[:-1];hh=np.r_[hull,hull[:1]]
    o=np.stack([np.interp(u,L,hh[:,i]) for i in (0,1)],1)
    # slight waist on the inside of the foot
    yy=(o[:,1]-o[:,1].min())/np.ptp(o[:,1])
    o[:,0]+=.009*np.exp(-((yy-.42)/.17)**2)*(o[:,0]<c[0])
    d=o-c;d/=np.linalg.norm(d,axis=1)[:,None]
    rows=[]
    for z,g in ((.0,-.004),(.0015,.0005),(.008,.0035),(.021,.0035),(.0245,.0015),(.0245,-.008)):
        lift=.013*step(.72,1.,yy)
        arch=.008*np.exp(-((yy-.36)/.07)**2)*(z<.005)
        rows.append(np.c_[o+d*g,z+lift+arch])
    v=np.concatenate(rows);n=len(o);f=[]
    for i in range(len(rows)-1):
        for j in range(n):f.append([i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n,(i+1)*n+j])
    f.append(list(range(n))[::-1]);f.append([(len(rows)-1)*n+j for j in range(n)])
    return b,obj('Sohle',v,f)

def pack(o):
    f=np.full((len(o.data.polygons),4),-1,np.int32)
    tri=[]
    for p in o.data.polygons:
        t=list(p.vertices)
        if len(t)<=4:tri.append(t+[-1]*(4-len(t)))
        else:tri+=[[t[0],t[i],t[i+1],-1] for i in range(1,len(t)-1)]
    return co(o).astype(np.float32),np.array(tri,np.int32)

if __name__=='__main__':
    out={}
    s=suit() if 'rest' not in sys.argv else obj('Anzug',*(lambda z:(z['suit_v'],[[i for i in q if i>=0] for q in z['suit_f'].tolist()]))(np.load(SRC/'anzug.npz')))
    h,fore,palm=hand();b,sole=boot()
    for k,o in (('suit',s),('glove',h),('boot',b),('sole',sole)):out[k+'_v'],out[k+'_f']=pack(o);print(k,len(out[k+'_v']))
    out['fore']=fore;out['palm']=palm
    for k,v in J.items():out['j_'+k]=v
    np.savez_compressed(SRC/'anzug.npz',**out)
    if '--' in sys.argv:
        pic=sys.argv[sys.argv.index('--')+1]
        if 'Koerper' in bpy.data.objects:bpy.data.objects['Koerper'].hide_render=True
        for o in (h,b,sole):
            m=o.modifiers.new('m','MIRROR')
        scn.render.engine='BLENDER_WORKBENCH';scn.display.shading.show_cavity=True;scn.display.shading.light='STUDIO'
        scn.render.resolution_x=800;scn.render.resolution_y=1000
        c=bpy.data.objects.new('c',bpy.data.cameras.new('c'));scn.collection.objects.link(c);scn.camera=c;c.data.type='ORTHO';c.data.clip_start=.01
        for n,d,t,z in (('v',(.35,3,.3),(0,0,.9),1.95),('h',(-1.2,-3,.3),(0,0,.9),1.95),('g',(-1,.25,.1),(.42,.1,.85),.3),('s',(3,.6,.9),(.19,.03,.1),.42)):
            c.data.ortho_scale=z;t=Vector(t);c.location=t+Vector(d);c.rotation_euler=(t-c.location).to_track_quat('-Z','Y').to_euler()
            scn.render.filepath=pic+'_'+n+'.png';bpy.ops.render.render(write_still=True)
