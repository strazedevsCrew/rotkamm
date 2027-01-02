"""Bundle the embedded Godot executable with its DirectInput extension and German guide."""
import zipfile,hashlib
from pathlib import Path
root=Path(__file__).resolve().parent
release=root/'release'
archive=release/'Rotkamm-Windows.zip'
LC=('LICENSE','ADDITIONAL-TERMS.md','meshopt-LICENSE.md','lc-gt3-web.glb','unpack.cjs','source.py','adapt.py','meshopt_decoder.cjs')
files=[(release/name, name) for name in ('Rotkamm.exe','RotkammLenkrad.dll','amd_fidelityfx_loader_vk.dll','amd_fidelityfx_upscaler_vk.dll','Spielanleitung.txt')]
for src in sorted((root/'game'/'licenses').glob('*.txt')):
    files.append((src,'Lizenzen/'+src.name))
# The LC-GT3 is AGPL. Its licence, source model and adaptation travel with every copy.
for name in LC:files.append((root/'build'/'lcgt3'/name,'Lizenzen/LC-GT3/'+name))
assert (root/'game'/'bin'/'RotkammLenkrad.dll').read_bytes()==(release/'RotkammLenkrad.dll').read_bytes()
for name in ('amd_fidelityfx_loader_vk.dll','amd_fidelityfx_upscaler_vk.dll'):
    assert (root/'game'/'bin'/'FSR'/name).read_bytes()==(release/name).read_bytes()
for name in ('cloudflared.exe','spiel.yml'):
    src=release/'Online'/name
    assert (root/'game'/'bin'/'Online'/name).read_bytes()==src.read_bytes()
    files.append((src,'Online/'+name))
assert len(files)==25
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED,compresslevel=5) as z:
    for source,name in files:z.write(source,'Rotkamm/'+name)
with zipfile.ZipFile(archive) as z:
    assert z.testzip() is None
    assert len(set(z.namelist()))==len(files)
    for source,name in files:
        assert z.read('Rotkamm/'+name)==source.read_bytes()
print(len(files),'files,',archive.stat().st_size,'bytes, SHA-256',hashlib.sha256(archive.read_bytes()).hexdigest())
