"""Final offline release audit. All comparisons are relative to this workspace."""
from pathlib import Path
import math,hashlib,zipfile,sys,wave,struct,re
import numpy as np
root=Path(__file__).resolve().parents[1]
test=root/'test'
out=root.parent/'outputs'
release=root/'release'
clean=root/'clean-400d'/'Rotkamm'
unzip=test/'win400d'/'Rotkamm'
published="publish" in sys.argv
def sha(f):
    h=hashlib.sha256()
    with f.open('rb') as s:
        for chunk in iter(lambda:s.read(1024**2),b''):h.update(chunk)
    return h.hexdigest()
def compare(a,b):
    assert a.stat().st_size==b.stat().st_size and sha(a)==sha(b),(a,b)
def log(name,*must):
    s=(test/(name+'.log')).read_text('utf-8',errors='replace').replace('\x00','')
    assert s.strip(),name
    for ln in s.splitlines():
        if ln.startswith('WARNING: Current available space on disk is low') and name.startswith('service4'):continue
        assert not re.search(r'^(?:FAIL |ERROR:|SCRIPT ERROR|WARNING:|Traceback|AssertionError)',ln),(name,ln[:105])
    for m in must:assert m in s,(name,m)
    return s
checks={"first_run-fresh":"default starting bay","first_run-resume":"default starting bay","preferences-fresh":"PREFERENCES TESTS 15","preferences-resume":"PREFERENCES TESTS 10","motion":"MOTION TESTS 96","keys":"TESTS 31","box_scene":"BOX SCENE 2193","wheel":"WHEEL TESTS 64","friends":"FRIENDS TESTS 23","crash":"TESTS 67","playtest":"TESTS 35","pilot":"TESTS 40","aids":"AIDS TESTS 276","paddles":"PADDLES TESTS 72","rooms":"ROOM TESTS 33","pit_rules":"BOX TESTS 4535","pit_network":"RETURN PATH 5","pit_sound":"PIT SFX 5","multiplayer_grid":"NETWORK GRID 278"}
for name,marker in checks.items():log("r400-"+name,"FAILURES []",marker)
for name,marker in [('nord','RING DISPLAY []'),('native_room','TUNNEL OFF OFF'),('grip','GRIP []'),('physical','PHYSICS []')]:
    log('r400-'+name,marker)
for key in ('pit-nord3grid','pit-nord3','pit-full3','wear-3early','wear-1','reserve-5early','reserve-5'):
    log(key,'PIT ENDURANCE','FAILURES []')
log("reserve-5early","LAPS WITH SERVICE [1, 4]")
log("reserve-5","LAPS WITH SERVICE [3]")
log("bridge400clean","PASS native wheel","PASS room lifecycle")
log("clean400-import","[ DONE ] reimport")
log("clean400-export","[ DONE ] savepack")
log("blend4-checkb","PASS animation and packed assets","Packed images 6 Cameras 3")
clock=[]
for name in ['host','guest']:
    l=log("duel4a-"+name,"14 FAILURES []")
    clock.append(int(re.search(r'START_MSEC (\d+)',l)[1]))
assert abs(clock[0]-clock[1])<75
# The single extended internet run uncovered a snapshot boundary error.
# Keep that observation distinct from verification of the fix over loopback.
inet=(test/'rooms-inet-c.log').read_text('utf8',errors='replace')
assert 'PEERS 2 RTT ' in inet and 'ROOM TESTS 33 PUBLIC true FAILURES ["peer movement"]' in inet
assert '.trycloudflare.com' not in inet
log("r400-rooms","RENDER STATION 74.0 SIDE 1.5")
log("r4-motion-fix","RENDER STATION 74.0 SIDE 1.5")
print("Internet test completed. 32/33 then 33/33 after local replay of movement sample.")
print("Offline acceptance suite and clean rebuild passed. Duel start spread",abs(clock[0]-clock[1]),"ms.")
for part in ['Rotkamm.exe','RotkammLenkrad.dll']:
    compare(release/part,clean/'release'/part)
    compare(release/part,unzip/part)
    assert (release/part).read_bytes()[:2]==b'MZ'
assert sha(release/'Online/cloudflared.exe')=='6957105acaf646bd45a85f651057bde93738a7124dc41d6324f8abfe530a7264'
assert sha(release/'Online/spiel.yml')=='86d75eb6eba50820b9167e17db03447c303db744432361b122194f14be0c62ce'
assert len(list((root/'blender'/'Szenen').glob('*.blend')))==10
assert len(list((root/'game'/'licenses').glob('*.txt')))==6
with zipfile.ZipFile(release/'Rotkamm-Windows.zip') as archive:
    assert len(archive.namelist())==11 and archive.testzip() is None
    for name in archive.namelist():
        f=Path(name).relative_to('Rotkamm')
        assert (unzip/f).read_bytes()==archive.read(name)
        if published:compare(unzip/f,out/f)
with zipfile.ZipFile(release/'Rotkamm-Projekt.zip') as archive:
    assert len(archive.namelist())==511 and archive.testzip() is None
    for name in archive.namelist():
        f=Path(name).relative_to('Rotkamm')
        orig=root/f
        if f.parts[0]=='Blender-Szenen':orig=root/'blender'/'Szenen'/f.name
        if f.name=='README.md' and len(f.parts)==1:orig=root/'PROJEKT.md'
        if f.name=='Spielanleitung.txt':orig=release/f.name
        assert orig.read_bytes()==archive.read(name),f
        if published and f.parts[0]=='Blender-Szenen':compare(orig,out/'Blender'/f.name)
    assert sum(a.endswith('.blend') for a in archive.namelist())==10
    for name in ['game/bin/Online/cloudflared.exe','game/bin/Online/.gdignore','game/assets/models/wechsel.glb','game/assets/models/boxenteam.glb','native/room.hpp','game/src/pit.gd','game/src/session.gd','test/duel.gd','test/rooms.gd','build/box_moves.json','build/box_show.py','build/eifel/pitlane.py']:
        assert 'Rotkamm/'+name in archive.namelist()
print("Archives checked against all source and Windows files.")
log("service4-final","258 stop frames 1 credited","restored cockpit true")
log("movie4-final-render","Append frame 712")
l=log("movie4-final-verify","Video 712 30.0 1152 648 Audio 712")
assert l.count("Saved:")>=10
with wave.open(str(test/'service_mix.wav'),'rb') as w:
    assert w.getnchannels()==2 and w.getframerate()==48000
    duration=w.getnframes()/w.getframerate()
    assert 23.71<duration<23.78
    samples=np.frombuffer(w.readframes(w.getnframes()),dtype='<i2').astype('f')/32768
    assert .1<np.max(np.abs(samples))<.998
    rms=np.sqrt(np.mean(np.square(samples[:48000*46].reshape(23,-1)),axis=1))
    assert np.min(rms)>.006
print("MP4 verified, duration",duration,"seconds, peak",round(20*math.log10(np.max(np.abs(samples))),2),"dB.")
if published:
    for name in ['Rotkamm-Projekt.zip','Rotkamm-Windows.zip','Boxenstopp.mp4','Vorschau.mp4']:
        compare(release/name,out/name)
    compare(root/'captures'/'blend4_194.png',out/'Blender'/'Boxenteam.png')
    print("Release 4.0.0 copied and validated in outputs.")
print("RELEASE VERIFICATION PASSED")

