"""Two starts of a real copy of the game: the first loads the small package and
installs it on leaving, the second is the new version.
Usage: update_auto.py OLD_ZIP NEW_ZIP PART_ZIP NEW_VERSION NEW_EMPTY_FOLDER"""
import hashlib,http.server,json,os,subprocess,sys,threading,zipfile
from pathlib import Path
old,new,part=(Path(a).resolve() for a in sys.argv[1:4]);version=sys.argv[4];base=Path(sys.argv[5]).resolve();base.mkdir()
here=Path(__file__).resolve().parent
with zipfile.ZipFile(old) as z:z.extractall(base)
game=base/'Rotkamm';profile=base/'profile';profile.mkdir()
env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile));asked=[]
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self,*a):pass
    def do_GET(self):
        asked.append(self.path);root=f'http://127.0.0.1:{self.server.server_port}/a/b/releases/download/v{version}/'
        def item(name,f):return {'name':name,'size':f.stat().st_size,'digest':'sha256:'+hashlib.sha256(f.read_bytes()).hexdigest(),'browser_download_url':root+name}
        if self.path.startswith('/repos/'):body=json.dumps({'tag_name':'v'+version,'assets':[item('Rotkamm-Windows.zip',new),item(part.name,part)]}).encode()
        else:body=(part if self.path.endswith(part.name) else new).read_bytes()
        self.send_response(200);self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),H);threading.Thread(target=srv.serve_forever,daemon=True).start()
def start(n):
    # Games exported with Godot 4.8 ignore --script: the engine in tools/pruefer loads their package.
    tester=here.parent/'tools'/'pruefer'/'Pruefer.exe';modern=tester.exists()
    if modern and n>1:
        real=base/'echt.log';r=subprocess.run([str(game/'Rotkamm.exe'),'--headless','--quit-after','200','--log-file',str(real)],env=env,cwd=base,timeout=100,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
        print('real start exit',r.returncode,[l for l in real.read_text('utf-8','replace').splitlines() if l.startswith(('Godot','ERROR','SCRIPT'))][:5])
    log=base/f'{n}.log';p=subprocess.run([*([str(tester),'--main-pack',str(game/'Rotkamm.exe')] if modern else [str(game/'Rotkamm.exe')]),'--headless','--log-file',str(log),'--script',str(here/'update_auto.gd'),'--',str(srv.server_port),str(game)],env=env,cwd=base,timeout=100,stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL)
    print('exit',p.returncode,[l for l in log.read_text('utf-8','replace').splitlines() if l.startswith(('RUN','ERROR','SCRIPT'))])
start(1)
with zipfile.ZipFile(new) as z:print('identical',all((game/n.removeprefix('Rotkamm/')).read_bytes()==z.read(n) for n in z.namelist()))
start(2)
print('asked for',asked)
print('leftovers',[str(f.relative_to(game)) for f in game.rglob('*') if f.name.endswith('.alt') or 'Update' in f.parts])
