"""Make a cache-free, relocatable source package and check all CRCs."""
from pathlib import Path
import getpass,zipfile,sys
root=Path(__file__).resolve().parent
output=root/'release'
archive=root/'release'/'Rotkamm-Projekt.zip'
base=Path('Rotkamm')
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
    def add(src,dest):
        z.write(src,(base/dest).as_posix())
    add(root/'PROJEKT.md','README.md')
    add(output/'Spielanleitung.txt','Spielanleitung.txt')
    for f in (root/'game').rglob('*'):
        if f.is_file() and '.godot' not in f.parts and not f.name.endswith('.ttf.import') and f.name!='override.cfg' and not f.name.startswith('~'):add(f,f.relative_to(root))
    for f in (root/'build').glob('*.py'):
        add(f,f.relative_to(root))
    add(root/'build'/'gras.gd','build/gras.gd')
    add(root/'build'/'scans_packen.gd','build/scans_packen.gd')
    add(root/'build'/'neutral.cjs','build/neutral.cjs')
    for f in (root/'build'/'lcgt3').glob('*'):
        if f.is_file():add(f,f.relative_to(root))
    for f in (root/'build'/'eklasse').glob('*.py'):add(f,f.relative_to(root))
    for f in (root/'build'/'motor').glob('*'):add(f,f.relative_to(root))
    for f in (root/'build'/'anzeigen').glob('*.png'):add(f,f.relative_to(root))
    for f in (root/'build'/'eifel').glob('*'):
        if f.is_file() and f.suffix.lower() in ['.py','.json']:add(f,f.relative_to(root))
    for f in (root/'native').glob('*'):
        if f.is_file() and f.suffix.lower() in ['.hpp','.h','.cpp','.cmd']:add(f,f.relative_to(root))
    add(root/'build'/'box_moves.json','build/box_moves.json')
    add(root/'test'/'crew_blend.py','test/crew_blend.py')
    add(root/'test'/'suite.py','test/suite.py')
    add(root/'test'/'update_live.py','test/update_live.py')
    add(root/'test'/'update_auto.py','test/update_auto.py')
    add(root/'build'/'silbersee.npz','build/silbersee.npz')
    for f in (root/'build'/'source').rglob('*'):
        if f.is_file() and f.suffix.lower() in ['.py','.md','.txt','.jpg','.png','.npz','.gltf','.bin']:add(f,f.relative_to(root))
    for name in ('pack.py','player_pack.py','veroeffentlichen.py','teil_update.py','pck_teile.py'):add(root/name,name)
    for f in (root/'test').glob('*.gd'):
        if f.stem in ('sim','playtest','benchmark','preview','crash','keys','pilot','traction','physical','body','aids','grip','native','wheel','paddles','ring','nord','first_run','preferences','motion','endurance','pit_endurance','pit_sound','box_scene','box_movie','rooms','friends','pit_rules','native_room','pit_network','multiplayer_grid','duel','trail_braking','brake_controls','traffic','bot_grid','latency','relay','league','race_clip','gt3','arms','hand_show','garage','resolution','update','crew_show','pit_cost','update_live','update_auto','handling','crew_motion','look','perf','saloon','schaerfe','distant','strahlen','strahlen_bild','strahlen_probe','umgebung','parkplatz','wald','silbersee','fsr'):add(f,f.relative_to(root))
    # Blender stores the full folder in every scene, the user name must not leave this computer
    import subprocess
    scenes=sorted((root/'blender'/'Szenen').glob('*.blend'))
    for again in (False,True):
        said=subprocess.run(['node',str(root/'build'/'neutral.cjs'),*map(str,scenes)],check=True,capture_output=True,text=True).stdout.splitlines()
        assert len(said)==len(scenes) and (not again or all(s.endswith(' 0 paths') for s in said)),said
    for f in scenes:
        add(f,Path('Blender-Szenen')/f.name)
with zipfile.ZipFile(archive) as z:
    assert not z.testzip()
    assert len(set(z.namelist()))==len(z.namelist())
    for name in z.namelist():
        assert name.startswith('Rotkamm/') and '..' not in name
        assert 'godot-data' not in name
        if name.endswith(('.md','.txt','.gd','.py','.tscn','.cfg','.godot','.import','.json','.h','.hpp','.cpp','.cmd','.patch','.gdextension','.gltf')):
            data=z.read(name)
            user=getpass.getuser().encode()
            assert b'Users/'+user not in data and b'Users\\'+user not in data,name
    print(len(z.namelist()),'files;',archive.stat().st_size,'bytes; CRC ok')
    dst=root/('clean-'+sys.argv[-1])
    dst.mkdir(exist_ok=False)
    z.extractall(dst)
