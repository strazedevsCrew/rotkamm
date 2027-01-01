"""Fit a closed 3D centreline and signed surface profile to the surveys."""
from base import *
from scipy.interpolate import CubicHermiteSpline
from scipy.ndimage import maximum_filter1d
import struct
def interpolate_bridge(data,mask):
    # The bare earth survey cuts through elevated bridge decks. Extend the
    # actual grade from both carriageways instead of following the valley.
    out=data.copy()
    ed=np.flatnonzero(np.diff(np.r_[False,mask,False])).reshape(-1,2)
    for a,b in ed:
        a-=30;b+=30
        l=np.polyfit(np.arange(-25,1),data[a-25:a+1],1)
        r=np.polyfit(np.arange(26),data[b:b+26],1)
        bridge=CubicHermiteSpline([a,b],[out[a],out[b]],[l[0],r[0]])
        out[a:b]=bridge(np.arange(a,b))
    return out

def edge_data(xy,side,width):
    # Track paint is brighter than the local asphalt. Look for an opposing
    # pair of edges, favouring the mapped width and longitudinal continuity.
    d=np.arange(2.42,7.625,.10)
    edges=[];reliability=[];kerbs=[]
    for sig in (-1,1):
        p=xy[:,None]+side[:,None]*sig*d[None,:,None]
        red,green,blue=sample_rgb(*p.transpose(2,0,1)).transpose(2,0,1).astype('f')
        intensity=(red+green+blue)/3
        loc=gf(intensity,5,axis=1)
        white=(intensity-loc)*smooth((blue-green+22)/30.)
        mark=filt(white,5)
        score=mark-7.5*(d[None,:]-.48*width[:,None])**2
        k=np.argmax(score,axis=1)
        signal=np.take_along_axis(score,k[:,None],axis=1)[:,0]
        good=smooth((signal-2.)/17.)
        edges.append(d[k]+.134)
        reliability.append(good)
        close=np.abs(d[None,:]-width[:,None]*.5)<1.76
        redpart=(red-green>26)&(red-blue>25)&(red>72)&close
        kerbs.append(filt(maximum_filter1d(np.max(redpart,axis=1).astype(float),size=11,mode='wrap'),4))
    trust=np.sqrt(reliability[0]*reliability[1])
    center=filt(.5*(edges[1]-edges[0])*trust,22)/(.23+filt(trust,22))
    hw=width*.5+filt(.5*(edges[0]+edges[1]-width)*trust,27)/(.45+filt(trust,27))
    return np.clip(center,-.82,.82),np.clip(hw,3.54,6.1),np.transpose(kerbs)

def make():
    xy,u,L,start,w,bridge,idx,m=loadline()
    width=filt(w,33)
    xy=filt(xy,4.2)
    print("Survey",len(xy),len(m),u[start])
    shift,hw,kerbs=edge_data(xy,lateral(forward(xy)),width)
    print("Centre correction, half width, kerbs",np.percentile(shift,[0,20,50,80,100]),hw.min(),hw.max(),(kerbs>.5).mean(axis=0))
    xy+=lateral(forward(xy))*shift[:,None]
    right=lateral(forward(xy))
    across=np.arange(-3,3.01,.5)
    pts=xy[:,None]+right[:,None]*across[None,:,None]
    h=ground_at(*pts.transpose(2,0,1))-H
    h=interpolate_bridge(h,bridge)
    def slab(a,b,blend=12.):return smooth((u-a+blend)/blend)*smooth((b+blend-u)/blend)
    bowl=slab(14164.,14276.,24.)+.74*slab(19123.,19180.,21.)
    hw=np.maximum(hw,5.08*bowl+3.99*(1.-bowl))
    slope=np.sum(h*across,axis=1)/np.sum(across**2)
    outside=(h[:,-1]-h[:,6])/3.
    grade=filt(slope*(1.-bowl)+outside*bowl,11)
    grade=np.clip(grade,-.124,.193)
    grade=grade*(1.-bowl)+np.maximum(.097,grade)*bowl
    z=filt(np.mean(h[:,5:8],axis=1),5.4)
    # Match the timing distance by a single small horizontal correction.
    # All surrounding terrain, trees and buildings get the same scale.
    def distance(scale):
        p=np.column_stack([xy*scale,z])
        return np.r_[0,np.cumsum(norm(np.diff(np.vstack([p,p[:1]]),axis=0)))]
    scale=1.
    for i in range(3):scale*=TARGET/distance(scale)[-1]
    arc=distance(scale)
    origin=arc[start]
    n=int(TARGET/.75)
    s=np.arange(n)*TARGET/n
    old=(s+origin)%TARGET
    def interp(arr):
        if arr.ndim==1:return np.interp(old,arc,np.r_[arr,arr[:1]])
        return np.stack([interp(col) for col in arr.T],axis=1)
    center=interp(np.column_stack([xy*scale,z]))
    fwd=forward(center)
    right0=np.c_[lateral(unit(fwd[:,:2])),np.zeros(n)]
    up0=np.cross(right0,fwd)
    bank=np.arctan(interp(grade))
    right=right0*np.cos(bank)[:,None]+up0*np.sin(bank)[:,None]
    curvature=np.sum(right0*(roll(fwd,-2)-roll(fwd,2)),axis=1)/3.
    bend=filt(curvature,3.35)
    hw=interp(hw);bowl=interp(bowl)
    # Account for reduced edge visibility in deep shadow, using curvature
    # and paint detections together. Inside kerbs are deliberately intermittent.
    dual=interp(kerbs)
    for j,sig in enumerate([-1,1]):
        inner=smooth((sig*filt(bend,8)-.003)/.006)
        outer=smooth((-sig*roll(filt(bend,11),19)-.009)/.012)
        dual[:,j]=filt(np.maximum(dual[:,j],np.maximum(inner,outer*.84)),3.3)*(1.-bowl)
    pit=smooth((175.-np.minimum(s,TARGET-s))/41.)
    hw=np.maximum(hw,4.82*pit)
    dual*=1.-pit[:,None]
    mean_bend=filt(bend,11)
    rail=[]
    for j,sig in enumerate([-1,1]):
        # A wider grass verge on the outside of fast bends. Narrower at
        # bridges and inside the two carousels, always clear of the kerbs.
        edge=1.87+.31*np.sin(s*.024+sig)+.19*np.sin(s*.049)
        edge+=smooth((-sig*mean_bend-.0027)/.009)*1.62
        edge+=1.02*smooth((.003-np.abs(mean_bend))/.003)
        edge=edge*(1.-bowl)+1.4*bowl
        rail.append(filt(hw+np.maximum(1.47,edge),9)*(1.-pit)+7.34*pit)
    rail=np.stack(rail,axis=1)
    guide=np.clip((412*bend-181*roll(bend,-50)-126*roll(bend,45))*.52,-1.,1.)*(hw-1.42)
    guide=guide*(1.-bowl)-bowl*2.08
    guide=filt(guide,11.)
    areas=[('T13',0)]
    for j,(_,way) in enumerate(m):
        name=way['name'].replace('Hatzenbogen','Hatzenbach').replace('Mini-Karussell','Kleines Karussell')
        if not name or name in ('Nürburgring Nordschleife','T13'):continue
        station=float((arc[np.flatnonzero(idx==j)[0]]-origin)%TARGET)
        if name=='Döttinger Höhe':continue
        areas.append((name,round(station)))
    areas+=[('Döttinger Höhe',round((arc[np.flatnonzero(u>20010)[0]]-origin)%TARGET)),('T13',20768)]
    areas=sorted(areas,key=lambda k:k[1])
    areas=[(n,t) for i,(n,t) in enumerate(areas) if not i or areas[i-1][0]!=n]
    names='\n'.join(str(t)+'|'+n for n,t in areas)+'\n'
    (OUT/'sectors.dat').write_text(names,encoding='utf8')
    path=np.c_[center,fwd,right,bend]
    extra=np.c_[hw,rail,dual,bowl,guide]
    with (OUT/'course.dat').open('wb') as f:
        f.write(struct.pack('<If',n,TARGET))
        np.c_[godot(center),godot(fwd),godot(right),bend].astype('<f4').tofile(f)
        extra.astype('<f4').tofile(f)
    np.savez(CACHE/'profile.npz',path=path,extra=extra,scale=scale,s=s)
    print('Route',areas)
    print('3D length',norm(center-roll(center,1)).sum(),'scale',scale)
    print('h min/max',np.min(center[:,2])+H,np.max(center[:,2])+H,'delta',np.ptp(center[:,2]),'positions',s[np.argmin(center[:,2])],s[np.argmax(center[:,2])])
    print('Grade',fwd[:,2].min(),fwd[:,2].max(),'bank',bank.min(),bank.max(),'curvature',bend.min(),bend.max())
    print('Karussell',s[bowl>.5].min(),s[bowl>.5].max())
    assert abs(np.linalg.norm(center-roll(center,1),axis=1).sum()-TARGET)<.5
    assert np.abs(fwd[:,2]).max()<.24 and np.abs(bend).max()<.07
if __name__=='__main__':make()
