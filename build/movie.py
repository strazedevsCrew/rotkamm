"""Convert the Godot Movie Maker capture into H.264/AAC using Blender's sequencer."""
import sys,bpy
from pathlib import Path
p=Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene
v=sc.sequence_editor_create()
sc.render.fps=60
sc.render.fps_base=1.
path=p/'captures'/'rotkamm3.avi'
out=p/'release'/'Vorschau.mp4'
mode=sys.argv[-1]
if mode=='verify':path=out
mov=v.strips.new_movie("Rotkamm",str(path),2,1)
snd=v.strips.new_sound("Motor und Wetter",str(path),1,1)
print("Video",mov.frame_duration,mov.fps,mov.elements[0].orig_width,mov.elements[0].orig_height,"Audio",snd.frame_duration,snd.sound.name,flush=True)
sc.frame_start=1
sc.frame_end=min(3900,mov.frame_duration)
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
    for idx in [51,126,185,243,302,395,472,692,795,949,1147,1310,1423,1627,1718,1877,2118,2307,2422,2565,2653,2774,2876,2939,2992,3032,3106,3229,3316,3414,3472,3611,3687,3802]:
        sc.frame_set(idx)
        sc.render.resolution_percentage=40
        sc.render.image_settings.file_format='PNG'
        sc.render.filepath=str(p/'captures'/('vid_%d.png'%idx))
        bpy.ops.render.render(write_still=True)
    if mode=='verify':
        bpy.ops.sound.mixdown(filepath=str(p/'test'/'movie_track.wav'),container='WAV',codec='PCM',format='S16',split_channels=False)
else:
    sc.render.image_settings.file_format='FFMPEG'
    sc.render.ffmpeg.format='MPEG4'
    sc.render.ffmpeg.codec='H264'
    sc.render.ffmpeg.constant_rate_factor='HIGH'
    sc.render.ffmpeg.ffmpeg_preset='GOOD'
    sc.render.ffmpeg.gopsize=60
    sc.render.ffmpeg.use_max_b_frames=True
    sc.render.ffmpeg.max_b_frames=2
    sc.render.ffmpeg.audio_codec='AAC'
    sc.render.ffmpeg.audio_bitrate=192
    sc.render.ffmpeg.audio_channels='STEREO'
    sc.render.ffmpeg.audio_mixrate=48000
    sc.render.filepath=str(out)
    bpy.ops.render.render(animation=True)
    print("SAVED",out,flush=True)

