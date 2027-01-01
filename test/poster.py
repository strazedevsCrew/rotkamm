"""Convert the Godot Movie Maker capture into H.264/AAC using Blender's sequencer."""
import sys,bpy
from pathlib import Path
p=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
v=sc.sequence_editor_create()
sc.render.fps=60
sc.render.fps_base=1.
path=p/'captures'/'rotkamm2.avi'
out=p/'release'/'Vorschau.mp4'
mode=sys.argv[-1]
if mode=='verify':path=out
mov=v.strips.new_movie("Rotkamm",str(path),2,1)
snd=v.strips.new_sound("Motor und Wetter",str(path),1,1)
print("Video",mov.frame_duration,mov.fps,mov.elements[0].orig_width,mov.elements[0].orig_height,"Audio",snd.frame_duration,snd.sound.name,flush=True)
sc.frame_start=1
sc.frame_end=min(2820,mov.frame_duration)
sc.render.resolution_x=1920
sc.render.resolution_y=1080
sc.render.resolution_percentage=100
sc.render.use_sequencer=True
sc.render.use_file_extension=True
sc.view_settings.view_transform="Standard"
sc.view_settings.look="None"
sc.render.use_stamp=False
v.use_cache_raw=False;v.use_cache_final=False
if mode in ('verify','test'):
    for idx in [1509,1056,51]:
        sc.frame_set(idx)
        sc.render.resolution_percentage=100
        sc.render.image_settings.file_format='PNG'
        sc.render.filepath=str(p/'captures'/('poster_%d.png'%idx))
        bpy.ops.render.render(write_still=True)

