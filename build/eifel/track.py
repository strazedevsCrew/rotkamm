"""Course, rumble strips, concrete lanes, triple guardrails and catch fencing."""
from streams import *
t=Track()
out=Writer('surface')
def emit(kind,step,offsets,heights,reverse=False,road=False):
    # Include the seam at the same vertex twice with discontinuous arc UVs.
    # Place it before the starting grid and never inside a bend.
    s0=np.arange(-160,t.n-160,step)
    s=np.r_[s0,t.n-160]
    idx=s%t.n
    count=len(idx)
    width=len(offsets)
    x=np.broadcast_arrays(*offsets)
    x=np.broadcast_to(np.stack(x,axis=-1),(t.n,width))[idx]
    h=np.broadcast_arrays(*heights)
    h=np.broadcast_to(np.stack(h,axis=-1),(t.n,width))[idx]
    xyz=t.at(idx[:,None],x,h)
    col=np.arange(width)
    across=unit(xyz[:,np.minimum(col+1,width-1)]-xyz[:,np.maximum(col-1,0)])
    if reverse:across=-across
    y=(roll(xyz[:-1],-1)-roll(xyz[:-1],1))
    normal=unit(np.cross(across,np.concatenate((y,y[:1]))))
    along=np.broadcast_to((s*t.step)[:,None],x.shape)
    uv=np.stack([x if road else h,along],axis=-1)
    if road:
        extra=np.broadcast_to(t.ex[idx][:,None,[0,6]],(count,width,2))
        color=np.stack([np.where(x<0,t.ex[idx,3,None],t.ex[idx,4,None]),np.broadcast_to(t.ex[idx,5,None],x.shape),np.zeros_like(x),np.ones_like(x)],axis=-1)
    n=256//step
    for start in range(0,count-1,n):
        end=min(start+n,count-1)
        a=np.arange((end-start)*width).reshape(-1,width)[:,:-1].ravel()
        tri=np.r_[np.c_[a,a+1,a+width],np.c_[a+1,a+width+1,a+width]]
        if reverse:tri=tri[:,::-1]
        def flat(a):return a[start:end+1].reshape(-1,a.shape[-1])
        out.add(kind,flat(xyz),tri,flat(normal),flat(uv),
            flat(extra) if road else None,flat(across) if road else None,flat(color) if road else None)
hw=t.ex[:,0]
l=t.ex[:,1];r=t.ex[:,2]
kl=t.ex[:,3];kr=t.ex[:,4]
slab=t.ex[:,5]
neg=np.minimum(3.8,hw*.828+slab*.15)
offsets=[-l-.26,-l+.05,-hw-.94,-hw-.79,-hw-.17,-hw,-neg,-.62*hw,-.31*hw,0.,.61*hw,hw,hw+.17,hw+.79,hw+.94,r-.05,r+.26]
# The verge merges under the terrain just beyond the beam.
heights=[-.195,-.036,0.,.051*kl,.024*kl,0.,0.,0.,0.,0.,0.,0.,.024*kr,.051*kr,0.,-.036,-.195]
emit(1,1,offsets,heights,road=True)
for sig,edge in [(-1,l),(1,r)]:
    profile=[(.15,.128),(.011,.176),(.0,.229),(.155,.308),(.158,.343),(.0,.411),(.0,.484),(.156,.554),(.157,.589),(.0,.674),(.0,.74),(.159,.816),(.188,.821)]
    emit(2,3,[(edge+d)*sig for d,h in profile],[h for d,h in profile],sig<0)
# Catch fences only where the survey found one, standing on the real ground.
fence=np.load(CACHE/'zaun.npy')
for side,sig in((0,-1),(1,1)):
    on=fence[:,side,1]>0;edge=np.flatnonzero(np.diff(np.r_[False,on,False].astype(int))).reshape(-1,2)
    for a,b in edge:
        for start in range(a,b-1,256):
            idx=np.unique(np.r_[np.arange(start,min(start+256,b-1),4),min(start+256,b-1)])
            o=t.ex[idx,1+side]+fence[idx,side,0];high=fence[idx,side,1];lean=np.where(high>3,.57,.0)
            p=t.at(idx,sig*o,0.);p[:,2]=np.maximum(t.land(p[:,:2])-.1,p[:,2]-6);top=p+np.c_[np.zeros((len(idx),2)),high]
            tip=t.at(idx,sig*(o-lean),0.);tip[:,2]=top[:,2]+np.where(high>3,.7,.02)
            xyz=np.stack([p,top,tip],axis=1).reshape(-1,3);n=-sig*np.repeat(t.path[idx,6:9],3,axis=0)
            uv=np.c_[np.stack([np.full(len(idx),.05),high,high+.9],axis=1).ravel(),np.repeat(idx*t.step,3)]
            q=np.arange((len(idx)-1)*3).reshape(-1,3)[:,:2].ravel();tri=np.r_[np.c_[q,q+1,q+3],np.c_[q+1,q+4,q+3]]
            if sig<0:tri=tri[:,::-1]
            out.add(3,xyz,tri,n,uv)
out.finish()
