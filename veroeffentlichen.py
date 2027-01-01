"""Push the sources and publish the two finished archives as a GitHub release.
Usage: python veroeffentlichen.py "What is new"
Needs git and the GitHub CLI (gh) with a signed-in account."""
from pathlib import Path
import hashlib,json,re,shutil,subprocess,sys,zipfile
root=Path(__file__).resolve().parent
release=root/'release'
text=(root/'game'/'project.godot').read_text('utf-8')
version=re.search(r'config/version="(\d+\.\d+\.\d+)"',text)[1]
repository=re.search(r'config/repository="([\w.-]+/[\w.-]+)"',text)
assert repository,'config/repository is empty in game/project.godot'
repository=repository[1]
notes=next((a for a in sys.argv[1:] if not a.startswith('--')),'')
assert notes,'describe what is new'
tag='v'+version
gh=shutil.which('gh')
assert gh,'GitHub CLI not found'
def run(*args,ok=False):
    p=subprocess.run(args,cwd=root,capture_output=True,text=True,encoding='utf-8')
    if p.returncode and not ok:raise SystemExit(' '.join(args[:3])+': '+p.stderr.strip())
    return p
# Players only get what was exported for exactly this version and repository.
files=[release/'Rotkamm-Windows.zip',release/'Rotkamm-Projekt.zip']
with zipfile.ZipFile(files[0]) as z:
    assert z.read('Rotkamm/Rotkamm.exe')==(release/'Rotkamm.exe').read_bytes(),'run player_pack.py first'
    assert z.read('Rotkamm/Spielanleitung.txt').decode('utf-8-sig').split()[1]==version
with zipfile.ZipFile(files[1]) as z:
    assert z.read('Rotkamm/game/project.godot')==(root/'game'/'project.godot').read_bytes(),'run pack.py first'
if run(gh,'repo','view',repository,ok=True).returncode:raise SystemExit('Repository '+repository+' does not exist yet.')
assert run(gh,'release','view',tag,'--repo',repository,ok=True).returncode,'release '+tag+' exists already'
# Players of the last versions load only the difference. The game can do so since 4.5.0.
def order(v):return tuple(map(int,v.split('.')))
tags=[r['tagName'].lstrip('v') for r in json.loads(run(gh,'release','list','--repo',repository,'--exclude-drafts','--json','tagName','--limit','20').stdout)]
import teil_update
for old in sorted((v for v in tags if re.fullmatch(r'\d+\.\d+\.\d+',v) and (4,5,0)<=order(v)<order(version)),key=order)[-4:]:
    store=release/'alt'/old
    if not (store/'Rotkamm-Windows.zip').exists():
        store.mkdir(parents=True,exist_ok=True);run(gh,'release','download','v'+old,'--repo',repository,'--pattern','Rotkamm-Windows.zip','--dir',str(store))
    files.append(teil_update.build(old))
shutil.copyfile(release/'Spielanleitung.txt',root/'Spielanleitung.txt')
run('git','add','-A')
big=[f for f in run('git','-c','core.quotepath=false','ls-files').stdout.splitlines() if (root/f).is_file() and (root/f).stat().st_size>=100_000_000]
assert not big,big
if run('git','status','--porcelain').stdout.strip():run('git','commit','-m',f'ROTKAMM {version}: {notes}')
run('git','push','-u','origin','HEAD')
# A draft stays invisible until both archives are complete.
run(gh,'release','create',tag,*map(str,files),'--repo',repository,'--draft','--title','ROTKAMM '+version,'--notes',notes,'--target',run('git','rev-parse','HEAD').stdout.strip())
assets=json.loads(run(gh,'release','view',tag,'--repo',repository,'--json','assets').stdout)['assets']
for f in files:
    a=next(a for a in assets if a['name']==f.name)
    assert a['size']==f.stat().st_size and a.get('digest')=='sha256:'+hashlib.sha256(f.read_bytes()).hexdigest(),f.name
run(gh,'release','edit',tag,'--repo',repository,'--draft=false','--latest')
(release/'alt'/version).mkdir(parents=True,exist_ok=True);shutil.copyfile(files[0],release/'alt'/version/'Rotkamm-Windows.zip')
print('Published',tag,'https://github.com/'+repository+'/releases/tag/'+tag)
