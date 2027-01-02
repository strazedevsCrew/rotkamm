"""Guardrails and catch fences where the survey sees them: both stand out as thin ridges
in the 1 m surface model. Replaces the rail columns of course.dat and profile.npz and
writes geo/cache/zaun.npy (per station and side: distance behind the rail, height; 0 = none).
Run after survey.py. The fitted rails stay in profile.npz as rail0."""
from streams import *
OFF=np.arange(1.15,13.01,.25)
def profile_heights(t,rail_side,hw):
    sig=-1 if rail_side==0 else 1
    wide=np.arange(-1.6,24.01,.25);p=t.path[:,None,:2]+t.path[:,None,6:8]*(sig*(hw[:,None]+wide))[...,None]
    return wide,ground_at(*(p/t.scale).transpose(2,0,1),'canopy')
def trace(score):
    # Best continuous line along the whole side: dynamic programming, step 1.5 m.
    n,m=score.shape;cost=np.zeros(m,'f');back=np.zeros((n,m),np.int8)
    for k in range(n):
        choice=np.stack([np.r_[-9e9,cost[:-1]]-.09,cost,np.r_[cost[1:],-9e9]-.09]);b=choice.argmax(axis=0)
        back[k]=b-1;cost=choice[b,np.arange(m)]+score[k];cost-=cost.max()
    path=np.zeros(n,int);j=int(cost.argmax())
    for k in range(n-1,-1,-1):path[k]=j;j=int(np.clip(j+back[k,j],0,m-1))
    return path
def main():
    t=Track();d=dict(np.load(CACHE/'profile.npz'))
    rail0=d.get('rail0',d['extra'][:,1:3].copy());hw=t.ex[:,0];fence=np.zeros((t.n,2,2),'f');rails=[]
    ids=np.arange(0,t.n,2)
    special=smooth((232.-np.minimum(t.s,TARGET-t.s))/35.)
    for side in(0,1):
        wide,h=profile_heights(t,side,hw)
        col=lambda o:np.searchsorted(wide,o-1e-6)
        at=lambda shift:h[:,[col(round((o+shift)*4)/4) for o in OFF]]
        low=np.minimum(at(0),4.)
        ridge=low-np.maximum(np.minimum(at(-1.25),4),np.minimum(at(1.25),4))
        # A rail is knee to hip high. Where a fence stands behind it, the inner line is the rail.
        BIAS=.006
        r=np.clip(filt(np.clip(ridge,-.25,.45),5.),0,.17)-BIAS*OFF
        path=trace(r[ids]);got=np.interp(np.arange(t.n),ids,OFF[path])
        seen=np.interp(np.arange(t.n),ids,np.clip(r[ids,path]+BIAS*OFF[path],0,1))
        trust=smooth((filt(seen,16.)-.055)/.06)*(1-special)
        base=rail0[:,side]-hw
        new=base+(filt(got,4)-base)*trust
        # No sudden funnels: at most 1 m sideways on 6 m of road.
        new=filt(np.clip(new,1.3,12.5),4.)
        rails.append(hw+new)
        print('Seite',side,'gemessen auf',(trust>.5).mean().round(3),'Abstand vorher/nachher',np.percentile(base,[10,50,90]).round(2),np.percentile(new,[10,50,90]).round(2))
        # Fences stand on their own line, 0 to 8 m behind the rail: a ridge of 2 m and more.
        FO=np.arange(.25,8.01,.25)
        def beyond(shift):
            j=np.clip(np.round((new[:,None]+FO+shift+1.6)*4).astype(int),0,len(wide)-1);return np.take_along_axis(h,j,axis=1)
        high=beyond(0);thin=np.minimum(high,5)-np.maximum(np.minimum(beyond(-1.5),5),np.minimum(beyond(1.5),5))
        good=np.where((high>1.5)&(high<6.5),np.clip(thin,0,1.5),0);g=filt(good,5.)-.006*FO
        line=trace(g[ids]);at_line=np.interp(np.arange(t.n),ids,FO[line]);seen=np.interp(np.arange(t.n),ids,g[ids,line])
        tall=np.interp(np.arange(t.n),ids,np.max([high[ids,np.clip(line+q,0,len(FO)-1)] for q in(-2,-1,0,1,2)],axis=0))
        on=filt((filt(seen,12.)>.28).astype('f'),8.)>.5
        on=np.where(t.s>TARGET-250,True,np.where(t.s<250,True,on))
        edge=np.flatnonzero(np.diff(np.r_[False,on,False].astype(int))).reshape(-1,2);count=0
        for a,b in edge:
            if b-a<32:on[a:b]=False;continue
            count+=1;pit=np.minimum(t.s[a:b],TARGET-t.s[a:b])<250
            fence[a:b,side,0]=np.where(pit,.44,np.clip(gf(at_line[a:b],6.,mode='nearest'),.4,8))
            fence[a:b,side,1]=np.where(pit,3.54,np.clip(np.percentile(tall[a:b],70)+.2,2.2,4.6))
        print('  Zaun auf',on.mean().round(3),'Abschnitte',count,'Hoehe',np.percentile(fence[on,side,1],[10,50,90]).round(1),'Abstand',np.percentile(fence[on,side,0],[10,50,90]).round(1))
    d['rail0']=rail0;d['extra'][:,1]=rails[0];d['extra'][:,2]=rails[1]
    np.savez(CACHE/'profile.npz',**d);np.save(CACHE/'zaun.npy',fence)
    f=(OUT/'course.dat');raw=bytearray(f.read_bytes());n=struct.unpack_from('<I',raw)[0]
    raw[8+n*40:]=d['extra'].astype('<f4').tobytes();f.write_bytes(raw)
if __name__=='__main__':main()
