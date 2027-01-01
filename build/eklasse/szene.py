"""Turns a saved model file into a tidy scene with a camera, lights and damage controls.
blender -b roh.blend --python build/eklasse/szene.py -- blender/Szenen/E_Klasse.blend
blender -b innen.blend --python build/eklasse/szene.py -- blender/Szenen/E_Klasse_Cockpit.blend cockpit"""
import bpy,sys,os
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:];inside='cockpit' in a;scn=bpy.context.scene
for o in list(bpy.data.objects):
    if o.type in ('CAMERA','LIGHT'):bpy.data.objects.remove(o,do_unlink=True)
def look(o,at):o.rotation_euler=(Vector(at)-o.location).to_track_quat('-Z','Y').to_euler()
def light(name,pos,at,size,power):
    d=bpy.data.lights.new(name,'AREA');d.size=size;d.energy=power;o=bpy.data.objects.new(name,d);scn.collection.objects.link(o);o.location=pos;look(o,at)
d=bpy.data.cameras.new('Kamera');cam=bpy.data.objects.new('Kamera',d);scn.collection.objects.link(cam);scn.camera=cam
if inside:
    d.lens=19;d.clip_start=.02;cam.location=(-.24,-.2,1.19);look(cam,(-.1,.6,.86))
    light('Himmel',(0,.1,1.3),(0,.35,.8),.5,5.5);light('Scheibe',(0,1.9,2.1),(0,.3,.8),2.,70)
    bpy.data.objects['Frontglas'].hide_render=True  # only carries the rain in the game
else:
    d.lens=52;cam.location=(-4.9,6.6,1.75);look(cam,(0,.15,.62))
    light('Decke',(0,0,5),(0,0,0),6,620);light('Streifen',(-5,2.5,2.6),(0,0,.6),3,300);light('Front',(2.5,7,2.2),(0,1,.6),2.5,190)
    me=bpy.data.meshes.new('Boden Studio');me.from_pydata([(-12,-12,0),(12,-12,0),(12,12,0),(-12,12,0)],[],[(0,1,2,3)]);f=bpy.data.objects.new('Boden Studio',me);scn.collection.objects.link(f)
    m=bpy.data.materials.new('Studio');m.use_nodes=True;s=m.node_tree.nodes['Principled BSDF'];s.inputs['Base Color'].default_value=(.13,.14,.155,1);s.inputs['Roughness'].default_value=.55;me.materials.append(m)
w=scn.world or bpy.data.worlds.new('Welt');scn.world=w;w.use_nodes=True;w.node_tree.nodes['Background'].inputs[0].default_value=(.32,.36,.42,1);w.node_tree.nodes['Background'].inputs[1].default_value=.5
keys=[]
for o in bpy.data.objects:
    if o.type=='MESH' and o.data.shape_keys:keys+=[k.name for k in o.data.shape_keys.key_blocks[1:] if k.name not in keys]
if keys and not inside:
    c=bpy.data.objects.new('Schadensregler',None);c.empty_display_type='SPHERE';c.empty_display_size=.165;c.location=(0,0,1.75);scn.collection.objects.link(c)
    for k in keys:c[k]=0.;c.id_properties_ui(k).update(min=0.,max=1.,soft_min=0.,soft_max=1.,precision=2,description='0 = unbeschädigt, 1 = stärkste Verformung')
    c['Bedienung']='Eigenschaften > Objekt > Benutzerdefinierte Eigenschaften'
    for o in bpy.data.objects:
        if o.type!='MESH' or not o.data.shape_keys:continue
        for k in o.data.shape_keys.key_blocks[1:]:
            r=k.driver_add('value').driver;r.type='AVERAGE';v=r.variables.new();v.name='Schaden';v.type='SINGLE_PROP';t=v.targets[0];t.id_type='OBJECT';t.id=c;t.data_path='["'+k.name+'"]'
r=scn.render;r.engine='CYCLES';scn.cycles.samples=96;scn.cycles.use_denoising=True;r.resolution_x=1920;r.resolution_y=1080;r.resolution_percentage=100;scn.view_settings.view_transform='AgX'
out=os.path.abspath(a[0]);r.filepath='//'+os.path.splitext(os.path.basename(out))[0]+'_Render.png'
for im in bpy.data.images:
    if im.source=='FILE' and im.size[0]:
        if not im.packed_file:im.pack()
        im.filepath='//Texturen/'+os.path.basename(im.filepath.replace('\\','/'))
bpy.ops.outliner.orphans_purge(do_recursive=True);bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=out,compress=True);print('SAVED',out,len(bpy.data.objects),'objects',len(keys),'shapes')
if 'bild' in a:
    scn.cycles.samples=24;r.resolution_percentage=50;r.filepath=a[-1];bpy.ops.render.render(write_still=True)
