"""Blender construction helpers. Coordinates are in metres, +Y points forward, Z up."""
import bpy, bmesh, math, sys, os, random
from math import sin, cos, pi, sqrt, atan2, radians, exp
from mathutils import Vector, Matrix
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
ASSET=ROOT/'game'/'assets'
SURF=ASSET/'surface'
OUT=ASSET/'models'
BLEND=ROOT/'blender'
BLEND.mkdir(exist_ok=True,parents=True)
OUT.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
scn=bpy.context.scene
scn.unit_settings.system='METRIC'
bpy.context.preferences.filepaths.save_version=0
bpy.context.preferences.filepaths.use_file_compression=True
materials={}
groups={}
grp="Shell"
def lin(h):
    x=tuple(int(h[i:i+2],16)/255 for i in [0,2,4])
    return tuple(c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4 for c in x)+(1,)
def material(key,h,metal=0.,rough=.45,glow=0.,coat=0.,norm='',texture='',ns=1.):
    m=bpy.data.materials.new(name=key)
    m.diffuse_color=lin(h)
    m.use_nodes=True
    nd=m.node_tree.nodes
    bs=nd.get("Principled BSDF")
    bs.inputs['Base Color'].default_value=lin(h)
    bs.inputs['Metallic'].default_value=metal
    bs.inputs['Roughness'].default_value=rough
    bs.inputs['Coat Weight'].default_value=coat
    bs.inputs['Coat Roughness'].default_value=.095
    if glow:
        bs.inputs['Emission Color'].default_value=lin(h)
        bs.inputs['Emission Strength'].default_value=glow
    if texture:
        tx=nd.new('ShaderNodeTexImage'); tx.location=(-700,420)
        tx.image=bpy.data.images.load(str(SURF/(texture+'.png')),check_existing=True)
        m.node_tree.links.new(tx.outputs[0],bs.inputs['Base Color'])
    if norm:
        tx=nd.new('ShaderNodeTexImage'); tx.location=(-850,-220)
        tx.image=bpy.data.images.load(str(SURF/(norm+'_n.png')),check_existing=True)
        tx.image.colorspace_settings.name='Non-Color'
        n=nd.new('ShaderNodeNormalMap');n.location=(-490,-150)
        n.inputs[0].default_value=ns
        m.node_tree.links.new(tx.outputs[0],n.inputs[1]);m.node_tree.links.new(n.outputs[0],bs.inputs['Normal'])
    materials[key]=m
    return key
def group(name):
    global grp
    grp=name;groups.setdefault(grp,[])
def attach(obj,m):
    obj.data.materials.append(materials[m])
    groups.setdefault(grp,[]).append(obj)
    return obj
def geo(name,vs,fs,m,smooth=False,flip=False,align=False,uv=None):
    me=bpy.data.meshes.new(name)
    me.from_pydata(vs,[],[f[::-1] for f in fs] if flip else fs)
    me.update()
    if align:
        bm=bmesh.new();bm.from_mesh(me);bmesh.ops.recalc_face_normals(bm,faces=bm.faces[:]);bm.to_mesh(me);bm.free()
    if smooth:
        for f in me.polygons:f.use_smooth=True
    o=bpy.data.objects.new(name,me);scn.collection.objects.link(o)
    attach(o,m)
    if uv:
        lay=me.uv_layers.new(name='UVMap')
        for l in me.loops:lay.data[l.index].uv=uv[l.vertex_index]
    return o
def grid(name,rows,m,smooth=True,closed=False,flip=False):
    n=len(rows[0]);vs=[v for row in rows for v in row];fs=[]
    for i in range(len(rows)-1):
        for j in range(n if closed else n-1):
            a=i*n+j;b=i*n+(j+1)%n
            fs.append((a,b,b+n,a+n))
    return geo(name,vs,fs,m,smooth,flip)
def solid(name,outline,shift,m,bev=0,steps=2):
    vs=list(outline)+[Vector(v)+Vector(shift) for v in outline];n=len(outline)
    fs=[list(range(n-1,-1,-1)),list(range(n,2*n))]
    fs.extend((j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n))
    o=geo(name,vs,fs,m,align=True)
    return bevel(o,bev,steps)
def bevel(o,bev,steps=3):
    if bev>0:
        mod=o.modifiers.new('Rundung','BEVEL');mod.width=bev;mod.segments=steps;mod.harden_normals=True
        mod=o.modifiers.new('Flächennormalen','WEIGHTED_NORMAL');mod.keep_sharp=True
    return o
def box(p,d,m,bev=0,rot=(0,0,0),name='Körper',steps=3):
    x,y,z=[i/2 for i in d]
    v=[(a*x,b*y,c*z) for c in (-1,1) for b in (-1,1) for a in (-1,1)]
    f=[(3,2,0,1),(4,6,7,5),(0,2,6,4),(1,5,7,3),(0,4,5,1),(2,3,7,6)]
    o=geo(name,v,f,m,flip=True)
    o.location=p;o.rotation_euler=rot
    return bevel(o,bev,steps)
def basis(axis):
    W=Vector(axis).normalized();U=Vector((0,0,1) if abs(W.z)<.92 else (0,1,0)).cross(W).normalized()
    return U,W.cross(U),W
def beam(a,b,r,m,n=10,r2=None,caps=True,sm=True):
    a=Vector(a);b=Vector(b);r2=r if r2==None else r2
    u,v,w=basis(b-a)
    dirs=[u*cos(2*pi*i/n)+v*sin(2*pi*i/n) for i in range(n)]
    vs=[a+r*d for d in dirs]+[b+r2*d for d in dirs]
    fs=[(j,(j+1)%n,(j+1)%n+n,j+n) for j in range(n)]
    if caps:fs.extend([list(range(n-1,-1,-1)),list(range(n,2*n))])
    o=geo('Profil',vs,fs,m,sm)
    if caps:o.data.polygons[-1].use_smooth=False;o.data.polygons[-2].use_smooth=False
    return o
def rod(a,b,d,m,bevel=0):
    a=Vector(a);b=Vector(b)
    o=box((a+b)*.5,(d[0],d[1],(a-b).length),m,bevel)
    o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler()
    return o
def pipe(path,r,m,n=7,closed=False):
    rows=[]
    for i,p in enumerate(path):
        a=Vector(path[(i-1)%len(path)] if i or closed else p)
        b=Vector(path[(i+1)%len(path)] if (i<len(path)-1 or closed) else p)
        w=(b-a).normalized()
        if i==0:u,v,w=basis(w)
        else:
            v=w.cross(u).normalized()
            u=v.cross(w).normalized()
        rows.append([Vector(p)+r*(u*cos(2*pi*j/n)+v*sin(2*pi*j/n)) for j in range(n)])
    if closed:rows.append(rows[0])
    return grid('Kante',rows,m,True,True)
def bulb(p,rad,m,steps=12,sides=20):
    rows=[]
    for i in range(steps+1):
        a=-pi/2+pi*i/steps
        rows.append([(p[0]+rad[0]*cos(a)*cos(j*2*pi/sides),p[1]+rad[1]*cos(a)*sin(j*2*pi/sides),p[2]+rad[2]*sin(a)) for j in range(sides)])
    return grid('Kappe',rows,m,True,True)
def caption(t,p,s,m,axes,scale=1.,idx=0):
    fn=['Barlow-BlackItalic.ttf','BarlowCondensed-BlackItalic.ttf','Barlow-Bold.ttf','BarlowCondensed-SemiBold.ttf'][idx]
    f=bpy.data.fonts.get(fn)
    if not f:
        f=bpy.data.fonts.load(str(ASSET/'fonts'/fn),check_existing=True);f.name=fn
    cu=bpy.data.curves.new('Beschriftung','FONT');cu.body=t;cu.font=f;cu.size=s;cu.align_x='CENTER';cu.align_y='CENTER'
    cu.resolution_u=3;cu.extrude=.00035
    o=bpy.data.objects.new(t,cu);scn.collection.objects.link(o)
    o.matrix_world=Matrix.Translation(Vector(p)) @ Matrix(axes).transposed().to_4x4()
    o.scale.x=scale
    return attach(o,m)
def merge(name,origin=(0,0,0),keep=True):
    obs=groups[name]
    if not obs:return
    bpy.context.view_layer.update()
    deps=bpy.context.evaluated_depsgraph_get()
    conv=[]
    for o in obs:
        ev=o.evaluated_get(deps)
        me=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=deps)
        me.transform(o.matrix_world)
        c=bpy.data.objects.new('Part',me);scn.collection.objects.link(c);conv.append(c)
    for o in obs:bpy.data.objects.remove(o,do_unlink=True)
    bpy.ops.object.select_all(action='DESELECT')
    for o in conv:o.select_set(True)
    bpy.context.view_layer.objects.active=conv[0]
    if len(conv)>1:bpy.ops.object.join()
    obj=conv[0];obj.name=name;obj.data.name=name
    mesh=obj.data
    # Parts without own coordinates get them from their place, also when a neighbour in the group has
    # some. A new layer starts with every face filling the picture, so there nothing counts as set.
    fresh=not mesh.uv_layers;uv=mesh.uv_layers.new(name='UVMap') if fresh else mesh.uv_layers[0]
    if uv:
        for f in mesh.polygons:
            if not fresh and any(uv.data[i].uv.length_squared>0 for i in f.loop_indices):continue
            a,b,c=map(abs,f.normal)
            for i in f.loop_indices:
                x,y,z=mesh.vertices[mesh.loops[i].vertex_index].co
                uv.data[i].uv=((y*2,z*2) if a>max(b,c) else ((x*2,z*2) if b>c else (x*2,y*2)))
    mesh.transform(Matrix.Translation(-Vector(origin)));obj.location=origin
    groups[name]=[obj]
    print('BATCH',name,len(mesh.vertices),len(mesh.polygons),len(mesh.materials))
    return obj
def save(name):
    bpy.ops.file.pack_all()
    for a in bpy.context.screen.areas:
        if a.type=='VIEW_3D':
            a.spaces.active.region_3d.view_distance=6.9
            a.spaces.active.region_3d.view_rotation=Vector((4,-6,-2.5)).to_track_quat('-Z','Y')
            a.spaces.active.region_3d.view_location=(0,0,.62)
            a.spaces.active.shading.color_type='MATERIAL'
            a.spaces.active.shading.light='STUDIO'
            a.spaces.active.shading.show_cavity=True
    bpy.ops.wm.save_as_mainfile(filepath=str(BLEND/(name+'.blend')),compress=True)
def prepare_morphs():
    # Apply triangulation before creating shape keys. Keep the quad strips editable.
    bpy.ops.object.select_all(action="DESELECT")
    for obj in scn.objects:
        if obj.type!='MESH' or obj.data.shape_keys or not any(len(p.vertices)>4 for p in obj.data.polygons):continue
        bpy.context.view_layer.objects.active=obj
        obj.select_set(True)
        tri=obj.modifiers.new('Triangulation','TRIANGULATE')
        tri.min_vertices=5
        tri.keep_custom_normals=True
        bpy.ops.object.modifier_apply(modifier=tri.name)
        obj.select_set(False)
def export(name):
    shapes=any(o.type=='MESH' and o.data.shape_keys for o in scn.objects)
    for obj in scn.objects:
        if not shapes and obj.type=='MESH' and any(len(p.vertices)>4 for p in obj.data.polygons):
            tri=obj.modifiers.new('GLB Dreiecke','TRIANGULATE')
            tri.min_vertices=5
            tri.keep_custom_normals=True
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',export_apply=not shapes,export_morph=True,export_morph_normal=True,export_morph_tangent=False,export_yup=True,export_cameras=False,export_lights=False,export_extras=False,export_texcoords=True,export_normals=True,export_tangents=True,export_materials='EXPORT',export_animations=False,export_image_format='AUTO')
def points(a,b,n):
    return [a+(b-a)*i/(n-1) for i in range(n)]
def interp(k,x):
    if x<=k[0][0]:return k[0][1]
    if x>=k[-1][0]:return k[-1][1]
    for i in range(len(k)-1):
        x1,y1=k[i];x2,y2=k[i+1]
        if x1<=x<=x2:
            x0,y0=k[max(0,i-1)];x3,y3=k[min(len(k)-1,i+2)]
            t=(x-x1)/(x2-x1);h=x2-x1
            d1=(y2-y0)*h/(x2-x0);d2=(y3-y1)*h/(x3-x1)
            return y1+(d1+t*(3*(y2-y1)-2*d1-d2+t*(2*(y1-y2)+d1+d2)))*t

