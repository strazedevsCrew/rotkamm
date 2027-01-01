"""Update a real copy of the game from a local server and check the restarted copy.
Usage: update_live.py WINDOWS_ZIP NEW_EMPTY_FOLDER"""
import functools,hashlib,http.server,json,os,subprocess,sys,threading,time,zipfile
from pathlib import Path
archive,base=Path(sys.argv[1]).resolve(),Path(sys.argv[2]).resolve()
here=Path(__file__).resolve().parent
base.mkdir()
with zipfile.ZipFile(archive) as z:z.extractall(base)
game=base/'Rotkamm';exe=game/'Rotkamm.exe'
(game/'Spielanleitung.txt').write_text('old guide')
profile=base/'profile';(profile/'Rotkamm').mkdir(parents=True)
(profile/'Rotkamm'/'rotkamm.cfg').write_text('[spiel]\nvollbild=false\nstumm=true\n')
env=dict(os.environ,APPDATA=str(profile),LOCALAPPDATA=str(profile))
data=archive.read_bytes()
class H(http.server.BaseHTTPRequestHandler):
    def log_message(self,*a):pass
    def do_GET(self):
        url=f'http://127.0.0.1:{self.server.server_port}/a/b/releases/download/v99.0.0/Rotkamm-Windows.zip'
        body=json.dumps({'tag_name':'v99.0.0','assets':[{'name':'Rotkamm-Windows.zip','size':len(data),'digest':'sha256:'+hashlib.sha256(data).hexdigest(),'browser_download_url':url}]}).encode() if self.path.startswith('/repos/') else data
        self.send_response(200);self.send_header('Content-Length',str(len(body)));self.end_headers();self.wfile.write(body)
srv=http.server.ThreadingHTTPServer(('127.0.0.1',0),H)
threading.Thread(target=srv.serve_forever,daemon=True).start()
p=subprocess.Popen([str(exe),'--windowed','--resolution','960x540','--log-file',str(base/'first.log'),'--script',str(here/'update_live.gd'),'--',str(srv.server_port)],env=env,cwd=base)
p.wait(80)
print((base/'first.log').read_text('utf-8','replace').split('forward_plus')[-1].strip())
def new():
    q="Get-CimInstance Win32_Process -Filter \"Name='Rotkamm.exe'\" | Where-Object {$_.ExecutablePath -eq '%s'} | ForEach-Object {$_.ProcessId}"%exe
    return [int(x) for x in subprocess.run(['powershell','-NoProfile','-Command',q],capture_output=True,text=True).stdout.split()]
time.sleep(14)
ids=new()
print('restarted copy',len(ids))
with zipfile.ZipFile(archive) as z:
    for n in z.namelist():assert (base/n).read_bytes()==z.read(n),n
left=[str(f.relative_to(game)) for f in game.rglob('*') if f.name.endswith('.alt') or 'Update' in f.parts]
print('leftovers',left)
# Only the copy started by this test, found by its full path.
for i in ids:subprocess.run(['taskkill','/PID',str(i)]+([] if True else ['/F']),capture_output=True)
time.sleep(4)
print('still running',new())
