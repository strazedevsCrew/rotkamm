"""Reopen the independent Blender scene and sample the service."""
from pathlib import Path
import math,bpy,sys
root=Path(__file__).resolve().parents[1]
src=root/'blender'/'Szenen'/'Boxenteam.blend'
if not src.exists():src=root/'Blender-Szenen'/'Boxenteam.blend'
bpy.ops.wm.open_mainfile(filepath=str(src),load_ui=False)
sc=bpy.context.scene
assert sc.frame_start==1 and sc.frame_end==258 and sc.render.fps==30 and sc.camera
assert len(sc.timeline_markers)==7
missing=[i.name for i in bpy.data.images if i.source=='FILE' and not i.packed_file]
assert not missing,missing
print('Packed images',sum(1 for i in bpy.data.images if i.packed_file),'Cameras',len(bpy.data.cameras),flush=True)
tracker=sc.objects['Fahrzeughöhe']
old=sc.objects['HL  Altes Rad']
fresh=sc.objects['HL  Neues Rad']
rotor=sc.objects['HL  Bremsscheibe']
vals=[]
for f in [1,39,103,143,214,258]:
    sc.frame_set(f)
    vals.append((tracker.location.z,(old.location-rotor.location).length,(fresh.location-rotor.location).length))
    print("Sample",f,"height old-spare distances",vals[-1],flush=True)
assert vals[0][1]<.002 and vals[0][0]<.006
assert vals[2][1]>.71 and vals[2][2]>.73 and vals[2][0]>.18
assert vals[-1][1]>.71 and vals[-1][2]<.002 and vals[-1][0]<.01
print('PASS animation and packed assets',flush=True)
if "sample" in sys.argv or "cover" in sys.argv:
    (root/"captures").mkdir(exist_ok=True)
    sc.render.engine="CYCLES"
    sc.render.threads_mode="FIXED"
    sc.render.threads=2
    sc.cycles.device="CPU"
    cover="cover" in sys.argv
    sc.cycles.samples=14 if cover else 6
    sc.cycles.max_bounces=4
    sc.cycles.use_denoising=cover
    sc.render.resolution_percentage=68 if cover else 42
    for f in ((194,) if cover else (41,112,198)):
        sc.frame_set(f)
        sc.render.image_settings.file_format='PNG'
        sc.render.filepath=str(root/"captures"/("blend4_%d.png"%f))
        bpy.ops.render.render(write_still=True)
