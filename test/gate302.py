from pathlib import Path
import math,hashlib,zipfile,sys,wave
import numpy as np
root=Path(__file__).resolve().parents[1]
output=root.parent/'outputs'
def digest(p):
    return hashlib.sha256(p.read_bytes()).digest()
def identical(a,b):
    assert digest(a)==digest(b),(a,b)
    print(a.name, a.stat().st_size,"identical")
exe=output/'Rotkamm.exe'
assert exe.read_bytes()[:2]==b'MZ'
identical(exe,root/'release'/'Rotkamm.exe')
identical(exe,root/'clean-302'/'Rotkamm'/'release'/'Rotkamm.exe')
for p in (output/'Blender').glob('*.blend'):
    identical(p,root/'blender'/'Szenen'/p.name)
    s=(root/'test'/('check_'+p.stem+'_render.log')).read_text('utf-8',errors='ignore').replace('\x00','')
    assert 'EXTERNAL set()' in s and 'PACKED' in s and 'Saved:' in s and 'AssertionError' not in s
for p in (output/'Lizenzen').glob('*.txt'):
    identical(p,(root/'build'/'source' if p.name=='MIXAR-VANTA-63.txt' else root/'game'/'licenses')/p.name)
assert len(list((output/'Blender').glob('*.blend')))==9
assert len(list((output/'Lizenzen').glob('*.txt')))==5
for name in ['RotkammLenkrad.dll','Spielanleitung.txt','Rotkamm-Windows.zip']:
    identical(output/name,root/'release'/name)
identical(output/'RotkammLenkrad.dll',root/'clean-302'/'Rotkamm'/'release'/'RotkammLenkrad.dll')
identical(output/'RotkammLenkrad.dll',root/'game'/'bin'/'RotkammLenkrad.dll')
with zipfile.ZipFile(output/'Rotkamm-Windows.zip') as z:
    assert z.testzip() is None
    expected=['Rotkamm.exe','RotkammLenkrad.dll','Spielanleitung.txt']+['Lizenzen/'+p.name for p in (output/'Lizenzen').glob('*.txt')]
    assert len(set(z.namelist()))==len(z.namelist())==len(expected)
    for name in expected:
        assert z.read('Rotkamm/'+name)==(output/name).read_bytes(),name
print('Player ZIP verified.')
def validlog(key):
    log=(root/'test'/(key+'.log')).read_text('utf8',errors='ignore').replace('\x00','')
    assert log.strip(),key
    for line in log.splitlines():
        # Movie Maker emits a disk watermark before capture. The actual frame count,
        # container metadata, decoded images and mixed audio are checked separately.
        if key=='release_v3_preview-gpu' and line.startswith('WARNING: Current available space on disk is low'):continue
        assert all(x not in line for x in ('WARNING:','ERROR:','FAIL ','Traceback','AssertionError')),(key,line[:145])
    return log
assert 'Verified 134 LVermGeoRP files 1843028704 bytes' in validlog('eifel-fetch')
assert 'PASS native wheel' in validlog('wheel-fresh-302')
assert 'PASS foreground search' in validlog('wheel-fresh-302') and 'PASS foreground search' in validlog('wheel-fast')
assert 'DONE PACING' in validlog('p-b302-gpu')
assert 'ENDURANCE Nordschleife' in validlog('r302-endurance-ring') and 'FAILURES []' in validlog('r302-endurance-ring')
assert 'ENDURANCE Silbersee' in validlog('r302-endurance-alps') and 'FAILURES []' in validlog('r302-endurance-alps')
assert 'STATIC true true' in validlog('r302-native')
assert 'savepack' in validlog('export-r302')
assert 'savepack' in validlog('export-fresh-302')
assert 'loading_editor_layout' in validlog('fresh-302')
assert 'RING DISPLAY []' in validlog('rel302_nord-gpu')
assert validlog('rel302_nord-gpu').count('VIEW ')==12
for kind in ['first','resume']:
    assert 'PROFILE FAILURES []' in validlog('profiles-302-first_run-'+kind)
    assert 'FAILURES []' in validlog('profiles-302-preferences-'+kind)
for model in range(4):
    alp=validlog('alps-done302-'+str(model))
    assert 'GRID []' in alp and alp.count('walls [0, 0, 0, 0, 0, 0]')==6
    assert alp.count('hits [0, 0, 0, 0, 0, 0]')==6 and alp.count('resets [0, 0, 0, 0, 0, 0]')==6
    for label,rounds in [('done302',6),('r302auto',2),('r302gear',2)]:
        track=validlog('ring-'+label+'-'+str(model))
        assert 'EIFEL []' in track and track.count('] s 20832 time ')==rounds
        for field in ('rails','contacts'):
            assert track.count(field+' [0, 0, 0, 0, 0, 0]')==rounds
        assert 'CONTACT ' not in track
        if label!='done302':assert track.count('WHEEL MOTION true')==rounds
        if label=='r302gear':assert track.count('paddle shifts 0')==0
print("48 races + 16 wheel laps OK")
runs=[('rel302_playtest-gpu',62),('rel302_crash-gpu',70),('rel302_pilot-gpu',48),('rel302_keys-gpu',31),('rel302_wheel-gpu',60),('release_v3_preview-gpu',0)]
for build in ('r302-','fresh-302-'):
    for test,count in [('playtest',35),('crash',67),('pilot',40),('wheel',60),('paddles',72),('aids',276),('motion',96),('grip',0),('physical',0),('traction',0),('nord',0)]:
        runs.append((build+test,count))
for logname,count in runs:
    log=validlog(logname)
    if 'grip' in logname:assert log.count("TEST ")==56 and 'GRIP []' in log
    if 'nord' in logname:assert 'RING DISPLAY []' in log
    if count:assert ('TESTS %d FAILURES []'%count) in log, logname
    if 'preview' in logname:assert 'END DEMO 3900 crash 2932 service 0.0' in log
    if 'physical' in logname:assert 'PHYSICS []' in log and log.count('walls 0')==8
    if 'traction' in logname:assert 'TRACTION []' in log and log.count('draft gain')==4
    if 'preview' in logname:assert '3913 frames at 60 FPS' in log
    print(logname,count or 'OK')
identical(output/'Rotkamm-Projekt.zip',root/'release'/'Rotkamm-Projekt.zip')
with zipfile.ZipFile(output/'Rotkamm-Projekt.zip') as z:
    assert z.testzip()==None
    assert len(set(z.namelist()))==len(z.namelist())
    for name in z.namelist():
        assert name.startswith('Rotkamm/') and '..' not in name
        assert 'godot-data' not in name and '/.godot/' not in name
        rel=name.split('/',1)[1]
        path=root/rel
        if rel=='Spielanleitung.txt':path=output/rel
        elif rel=='README.md':path=root/'PROJEKT.md'
        elif rel.startswith('Blender-Szenen/'):path=output/'Blender'/path.name
        assert path.is_file() and z.read(name)==path.read_bytes(),name
    for part in ['game/project.godot','game/src/main.gd','game/src/cockpit.gd','game/src/damage.gd','game/src/vehicle.gd','game/src/dash.gd','game/assets/models/cockpit.glb','game/assets/models/vela.glb','build/cockpit.py','build/damage.py','test/crash.gd','test/pilot.gd','game/src/head.gd','game/src/air.gd','game/src/dynamics.gd','game/src/contact.gd','game/src/spec.gd','game/assets/models/vanta.glb','game/assets/models/vanta_lod.glb','game/assets/models/vanta_cockpit.glb','game/assets/models/suit.glb','build/source/car.py','build/source/README.md','build/source/MIXAR-VANTA-63.txt','build/source/images/volt.jpg','build/silbersee.npz','build/vanta.py','build/suit.py','game/shaders/lake_mist.gdshader','game/src/wheel.gd','game/bin/RotkammLenkrad.dll','game/bin/lenkrad.gdextension','game/assets/eifel/course.dat','game/assets/eifel/sectors.dat','game/assets/eifel/stands.dat','game/assets/eifel/surface.dat','game/assets/eifel/terrain.dat','game/assets/eifel/buildings.dat','game/assets/models/eifel.glb','game/src/eifel.gd','native/build.cmd','test/motion.gd','test/endurance.gd','native/checks.cpp','native/discovery_test.cpp','native/wheel.cpp','native/gdextension_interface.h','native/wheel.hpp','build/eifel/fetch.py','build/eifel/tiles.json','build/eifel/route.json','build/eifel/scene.py','test/wheel.gd','test/ring.gd','test/paddles.gd','test/nord.gd','test/grip.gd','game/licenses/Nordschleife.txt','Blender-Szenen/Nordschleife.blend']:
        assert 'Rotkamm/'+part in z.namelist(),part
    print('Archive complete',len(z.namelist()),'files')
if 'movie' in sys.argv:
    identical(output/'Vorschau.mp4',root/'release'/'Vorschau.mp4')
    log=(root/'test'/'movie_verify.log').read_text('utf-8',errors='replace').replace('\x00','')
    print(log.splitlines()[0])
    assert 'Video 3900 60.0 1920 1080 Audio 3900' in log
    assert log.count("Saved:")>=34
    assert 'Append frame 3900' in validlog('movie_convert')
    with wave.open(str(root/'test'/'movie_track.wav'),'rb') as w:
        dur=w.getnframes()/w.getframerate()
        channels=w.getnchannels()
        assert 64.99<=dur<=65.04 and channels==2
        samples=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype('f')/32768
        amp=float(abs(samples).max())
        print('Video audio',dur,'s',channels,'channels',round(20*math.log10(amp),2),'dB peak')
        assert .05<amp<1.
        rms=np.sqrt(np.mean(np.square(samples[:w.getframerate()*130].reshape(65,-1)),axis=1))
        assert np.min(rms[5:-2])>.0001
print("RELEASE VERIFICATION PASSED")
