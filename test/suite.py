"""Run the headless acceptance tests side by side against an exported build.
Usage: suite.py TAG EXE TESTDIR [quick|long|all|name ...]
Games exported with Godot 4.8 ignore --script. The engine in tools/pruefer loads the
package inside EXE instead and needs a copy of the wheel library beside it.
Every test gets its own profile folder. Ordered steps share one profile."""
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor
import os,re,subprocess,sys,time
tag,exe,tests=sys.argv[1],Path(sys.argv[2]).resolve(),Path(sys.argv[3]).resolve()
out=Path(__file__).resolve().parent
engine=out.parent/'tools'/'pruefer'/'Pruefer.exe'
# Our own test engine is built without link time optimisation and runs scripts at half speed.
# The sound test measures script time, so it uses the official one. The exported game is not affected.
official=engine.with_name('Pruefer-godot.exe')
QUICK=[[(n,)] for n in "trail_braking bot_grid latency friends multiplayer_grid traffic relay native_room pit_network brake_controls aids traction grip physical motion wheel paddles crash pit_rules pit_sound sound box_scene nord playtest keys pilot gt3 arms resolution update handling crew_motion umgebung fsr".split()]
QUICK+=[[('rooms','motion')],[('first_run',),('first_run','resume')],[('preferences',),('preferences','resume')],['duel']]
LONG=[[('league',)],[('pit_endurance','1','3','party')]]
LONG+=[[('ring',str(i),'grid','levels')] for i in range(6)]+[[('ring',str(i),'wheel','manual')] for i in (3,4,5)]+[[('sim',str(i))] for i in range(6)]
want=sys.argv[4:] or ['all']
jobs=[]
if 'long' in want or 'all' in want:jobs+=LONG
if 'quick' in want or 'all' in want:jobs+=QUICK
jobs+=[j for j in QUICK+LONG if (j[0] if isinstance(j[0],str) else j[0][0]) in want and j not in jobs]
def label(c):
    n='-'.join(c)
    return n+'-fresh' if c in [('first_run',),('preferences',)] else n
def start(c,name,env):
    args=[str(official if c[0]=='sound' and official.exists() else engine),'--main-pack',str(exe),'--headless','--log-file',str(out/f'{tag}-{name}.log'),'--script',str(tests/(c[0]+'.gd'))]
    if len(c)>1:args+=['--',*c[1:]]
    return subprocess.Popen(args,env=env,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,creationflags=subprocess.BELOW_NORMAL_PRIORITY_CLASS|subprocess.CREATE_NO_WINDOW)
def verdict(name,code,t):
    s=(out/f'{tag}-{name}.log').read_text('utf-8',errors='replace').replace('\x00','')
    bad=[l[:150] for l in s.splitlines() if re.match(r'(FAIL |ERROR:|SCRIPT ERROR|WARNING:)',l) and 'available space on disk is low' not in l]
    last=([l for l in s.splitlines() if l.strip()] or ['empty log'])[-1][:110]
    ok=code==0 and not bad and last.rstrip().endswith(('[]','OFF')) 
    print('OK  ' if ok else 'BAD ',f'{name:28} {t:6.0f}s exit {code}  {last}',flush=True)
    for b in bad[:6]:print('       ',b,flush=True)
    return ok
def run(job):
    key='duel' if job==['duel'] else label(job[0])
    profile=out/f'fresh-profile-{tag}-{key}'
    # The saved-settings part of the key test only runs below godot-data.
    if key=='keys':profile=out.parent/'godot-data'/f'keys-{tag}'
    profile.mkdir(parents=True,exist_ok=False)
    env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile))
    t=time.time()
    if job==['duel']:
        h=start(('duel','host'),'duel-host',env)
        for _ in range(600):
            if list(profile.rglob('test_duel_port.txt')):break
            time.sleep(.1)
        g=start(('duel','guest'),'duel-guest',env)
        codes=[p.wait(600) for p in (h,g)]
        return all([verdict(n,c,time.time()-t) for n,c in zip(('duel-host','duel-guest'),codes)])
    good=True
    for c in job:
        t=time.time()
        code=start(c,label(c),env).wait(2400)
        good=verdict(label(c),code,time.time()-t) and good
    return good
with ThreadPoolExecutor(6) as pool:results=list(pool.map(run,jobs))
print('SUITE',len(results),'jobs,',results.count(False),'bad')
sys.exit(0 if all(results) else 1)
