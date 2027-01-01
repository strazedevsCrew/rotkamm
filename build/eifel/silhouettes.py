"""Generate reduced detail forest silhouettes from the same branch meshes."""
import bpy,math
from pathlib import Path
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
bpy.ops.wm.read_factory_settings(use_empty=True)
scn=bpy.context.scene
scn.render.engine='CYCLES'
scn.cycles.samples=10
scn.cycles.use_denoising=True
scn.cycles.max_bounces=2
scn.cycles.transparent_max_bounces=20
scn.render.film_transparent=True
scn.render.resolution_x=448
scn.render.resolution_y=512
scn.render.resolution_percentage=100
scn.render.image_settings.file_format='PNG'
scn.render.image_settings.color_mode='RGBA'
scn.world=bpy.data.worlds.new("Studiolicht")
scn.world.use_nodes=True
scn.world.node_tree.nodes["Background"].inputs[0].default_value=(1,1,1,1)
scn.world.node_tree.nodes["Background"].inputs[1].default_value=.817
scn.view_settings.view_transform="Standard"
bpy.ops.object.light_add(type='SUN',location=(0,-6,16))
light=bpy.context.object
light.rotation_euler=Vector((.37,.35,-.84)).to_track_quat('-Z','Y').to_euler()
light.data.energy=2.15
light.data.angle=.36
bpy.ops.object.camera_add(location=(0,-45,7))
camera=bpy.context.object
scn.camera=camera
camera.rotation_euler=(math.pi/2,0,0)
camera.data.type='ORTHO'
camera.data.ortho_scale=16.5
for name,out,lib in [('BucheDetail','ring_baum','Eifel_Module'),('FichteDetail','ring_tanne','Silbersee_Module')]:
    with bpy.data.libraries.load(str(ROOT/'blender'/(lib+'.blend')),link=False) as (src,dst):
        assert name in src.objects
        dst.objects=[name]
    obj=dst.objects[0]
    obj.location=(0,0,0)
    scn.collection.objects.link(obj)
    scn.render.filepath=str(ROOT/'game'/'assets'/'surface'/(out+'.png'))
    bpy.ops.render.render(write_still=True)
    obj.hide_render=True
    print(name,obj.dimensions)
